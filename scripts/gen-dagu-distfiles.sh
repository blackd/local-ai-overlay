#!/bin/bash
# Generates the offline-build tarballs for sys-process/dagu:
# - dagu-<version>-deps.tar.xz: the Go module cache from go.sum
# - dagu-<version>-ui-node_modules.tar.xz: pnpm dependencies of the web UI
# Upload the results as assets of a release tagged dagu-v<version> on this
# repository.

set -euo pipefail

VERSION="${1:?usage: gen-dagu-distfiles.sh <version>}"
WORK=$(mktemp -d /tmp/dagu-distfiles.XXXXXX)
OUT="$PWD"
trap 'rm -rf "$WORK"' EXIT

HERE=$(dirname "$(realpath "$0")")

cd "$WORK"
echo ">>> fetching dagu v${VERSION}"
curl -fsSL "https://github.com/dagucloud/dagu/archive/refs/tags/v${VERSION}.tar.gz" | tar -xz
cd "dagu-${VERSION}"

bash "${HERE}/gen-go-deps.sh" "$WORK/dagu-${VERSION}" "$WORK" "$OUT/dagu-${VERSION}-deps.tar.xz"

# The UI pins its package manager in package.json; npx runs that exact
# pnpm without a global install. pnpm's node_modules is a farm of
# relative symlinks into node_modules/.pnpm and tars fine. The tarball
# carries the source-tree prefix so it unpacks straight into place.
cd ui
echo ">>> installing the UI node_modules with pnpm"
PNPM=$(sed -n 's/.*"packageManager": "\(pnpm@[0-9.]*\).*/\1/p' package.json)
npx -y "${PNPM}" install --frozen-lockfile
cd "$WORK"
echo ">>> packing ui/node_modules"
tar -cJf "$OUT/dagu-${VERSION}-ui-node_modules.tar.xz" "dagu-${VERSION}/ui/node_modules"

echo "Created in $OUT:"
ls -lh "$OUT/dagu-${VERSION}"-*
