#!/bin/bash
# Generates the offline-install tarball for dev-util/worca:
# - worca-<version>-node_modules.tar.xz: the production dependencies of
#   @worca/app, resolved from the npm-shrinkwrap.json the npm tarball
#   ships. Install scripts are not run: node-pty is compiled by the
#   ebuild, ffmpeg-static only downloads a binary and is removed.
# Run on a machine with network access, net-libs/nodejs[npm] and xz;
# upload the result as an asset of a release tagged worca-v<version> on
# this repository.
set -euo pipefail

VERSION="${1:?usage: gen-worca-distfiles.sh <version>}"
WORK=$(mktemp -d /tmp/worca-distfiles.XXXXXX)
OUT="$PWD"
trap 'rm -rf "$WORK"' EXIT

cd "$WORK"
curl -fsSL "https://registry.npmjs.org/@worca/app/-/app-${VERSION}.tgz" | tar -xz
cd package
npm ci --omit=dev --ignore-scripts --no-audit --no-fund
rm -rf node_modules/ffmpeg-static
# The ebuild rebuilds the keyring native module from source; ship its
# platform package without npm's prebuilt cdylib.
rm -f node_modules/@napi-rs/keyring-linux-x64-gnu/*.node
echo ">>> packing node_modules"
tar -cJf "$OUT/worca-${VERSION}-node_modules.tar.xz" node_modules

# The keyring build inputs: the pinned source tag's locked crate graph,
# vendored into the cargo eclass's crate-tarball layout (cargo vendor
# writes the .cargo-checksum.json files the eclass needs).
KEYRING_VERSION=2.1.2
cd "$WORK"
echo ">>> fetching keyring-node v${KEYRING_VERSION}"
curl -fsSL "https://github.com/Brooooooklyn/keyring-node/archive/refs/tags/v${KEYRING_VERSION}.tar.gz" | tar -xz
cd "keyring-node-${KEYRING_VERSION}"
cargo vendor --locked "$WORK/cargo_home/gentoo"
echo ">>> packing the keyring crates"
XZ_OPT='-T0 -9' tar -C "$WORK" -acf "$OUT/keyring-node-${KEYRING_VERSION}-crates.tar.xz" cargo_home

echo "Created in $OUT:"
ls -lh "$OUT/worca-${VERSION}"-* "$OUT/keyring-node-${KEYRING_VERSION}"-*
