# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# Worca orchestrates coding agents through a workflow graph: clarify,
# plan, implement, review, each run on its own git branch, driven from
# a web UI, the CLI or chat. The agents run on a harness CLI picked per
# run: Claude Code by default, or OpenCode 1.x (dev-util/opencode:1),
# Codex, Copilot, Cursor, Gemini, Goose or Qwen Code; none is packaged
# here except OpenCode, and mock mode runs without any. The npm tarball is
# upstream's release build (CLI, server, prebuilt UI, agents, skills),
# installed with its production dependencies from the shrinkwrap.
#
# Three optional dependencies are special: node-pty ships prebuilt addons
# for macOS and Windows only, so it is compiled here against the system
# node headers; ffmpeg-static exists to download an ffmpeg binary at
# install time and is left out, worca falls through to ffmpeg on PATH;
# @napi-rs/keyring ships only prebuilt napi cdylibs, so it is rebuilt
# from its pinned Rust source (KEYRING_PV below).

EAPI=8

# The crate graph comes as a vendor tarball under cargo_home/gentoo
# (the eclass's crate-tarball form), not as individual CRATES.
CRATES=""
RUST_MIN_VER="1.85.0"

PYTHON_COMPAT=( python3_{12..14} )

inherit cargo optfeature python-any-r1

# The production node_modules live as a release asset on this
# repository, tagged worca-v<version>.
WORCA_DISTFILES="https://git.ipnmod.org/packages/local-ai-overlay/releases/download/worca-v${PV}"

# The @napi-rs/keyring version worca's shrinkwrap pins. Its npm packages
# carry only prebuilt .node cdylibs; the source lives in its own repo.
KEYRING_PV="2.1.2"

DESCRIPTION="Workflow orchestration for coding agents, each run on its own git branch"
HOMEPAGE="https://github.com/worca-org/worca https://www.npmjs.com/package/@worca/app"
SRC_URI="
	https://registry.npmjs.org/@worca/app/-/app-${PV}.tgz -> ${P}.npm.tgz
	${WORCA_DISTFILES}/${P}-node_modules.tar.xz
	https://github.com/Brooooooklyn/keyring-node/archive/refs/tags/v${KEYRING_PV}.tar.gz -> keyring-node-${KEYRING_PV}.tar.gz
	${WORCA_DISTFILES}/keyring-node-${KEYRING_PV}-crates.tar.xz
"
S="${WORKDIR}/package"

LICENSE="MIT"
# The keyring cdylib's crate graph (Apache/MIT duals, unicode-ident),
# and the libdbus copy its libdbus-sys crate compiles in unless the
# system one is linked (libdbus is AFL-2.1 or GPL-2 dual-licensed).
LICENSE+=" Apache-2.0 Unicode-3.0 !system-libdbus? ( || ( AFL-2.1 GPL-2 ) )"
SLOT="0"
KEYWORDS="~amd64"
IUSE="system-libdbus"

RDEPEND="
	>=net-libs/nodejs-22.19
	dev-vcs/git
	system-libdbus? ( sys-apps/dbus )
"
DEPEND="system-libdbus? ( sys-apps/dbus )"
# npm for the node-pty rebuild (node-gyp ships with it), python for node-gyp.
# The cargo eclass brings the rust toolchain for the keyring cdylib.
BDEPEND="
	${PYTHON_DEPS}
	net-libs/nodejs[npm]
	system-libdbus? ( virtual/pkgconfig )
"

WORCA_DIR="/usr/lib/node_modules/@worca/app"

# cargo's rust.eclass and python-any-r1 both export pkg_setup and only
# the last inherited one runs; rust_pkg_setup is what sets CARGO.
pkg_setup() {
	rust_pkg_setup
	python-any-r1_pkg_setup
}

src_unpack() {
	unpack "${P}.npm.tgz"
	# The dependency tree unpacks into the package itself.
	cd "${S}" || die
	unpack "${P}-node_modules.tar.xz"
	# The keyring source, its crates into ${ECARGO_VENDOR}, and the
	# cargo config pointing at them.
	cd "${WORKDIR}" || die
	unpack "keyring-node-${KEYRING_PV}.tar.gz"
	unpack "keyring-node-${KEYRING_PV}-crates.tar.xz"
	cargo_gen_config
}

src_prepare() {
	default

	pushd "${WORKDIR}/keyring-node-${KEYRING_PV}" >/dev/null || die
	# Portage strips and keeps the debug info; cargo must not pre-empt it.
	grep -q '^strip *= *"symbols"$' Cargo.toml || die "strip setting not found in Cargo.toml"
	sed -i '/^strip *= *"symbols"$/d' Cargo.toml || die
	if use system-libdbus; then
		# Drop the feature that compiles libdbus-sys' bundled libdbus
		# into the module; the crate then links the system one.
		grep -q '"crypto-rust", "vendored"' Cargo.toml || die "vendored feature not found in Cargo.toml"
		sed -i 's/"crypto-rust", "vendored"/"crypto-rust"/' Cargo.toml || die
	fi
	popd >/dev/null || die
}

src_compile() {
	# node-gyp takes the headers from nodedir instead of downloading a
	# headers tarball; the install script tries the prebuilds first and
	# falls back to the rebuild, which is the Linux path.
	local -x npm_config_nodedir="${EPREFIX}/usr"
	local -x NODE_GYP_FORCE_PYTHON="${PYTHON}"
	# npm skips dependency install scripts unless allow-listed, and the
	# --allow-scripts flag is refused at project scope (EALLOWSCRIPTS):
	# the allowlist must live in package.json, which npm's own tool
	# writes. node-pty's gyp build is the one script we need; protobufjs'
	# postinstall, the only other install script in the tree, is a
	# version-scheme warning printer and stays skipped.
	npm install-scripts approve node-pty || die "install-scripts approve failed"
	npm --offline --no-audit --no-fund --foreground-scripts rebuild node-pty || die "node-pty build failed"
	# Keep the addon and its spawn helper, drop the objects.
	local build=node_modules/node-pty/build
	find "${build}" -mindepth 1 -maxdepth 1 ! -name Release -exec rm -r {} + || die
	find "${build}"/Release -mindepth 1 -maxdepth 1 ! -name '*.node' ! -name spawn-helper -exec rm -r {} + || die

	# The keyring cdylib: upstream's napi build step is cargo plus the
	# rename below. The node_modules tarball ships the platform package
	# without npm's prebuilt .node; this build provides it.
	pushd "${WORKDIR}/keyring-node-${KEYRING_PV}" >/dev/null || die
	cargo_src_configure
	cargo_src_compile
	popd >/dev/null || die
	cp "${WORKDIR}/keyring-node-${KEYRING_PV}/target/release/libnapi_keyring.so" node_modules/@napi-rs/keyring-linux-x64-gnu/keyring.linux-x64-gnu.node || die
}

src_install() {
	# The npm -g layout, by hand: npm would re-resolve the dependencies.
	dodir "${WORCA_DIR%/*}"
	cp -a "${S}" "${ED}${WORCA_DIR}" || die
	rm -r "${ED}${WORCA_DIR}"/{docker,npm-shrinkwrap.json} || die
	fperms 0755 "${WORCA_DIR}"/src/cli/worca-cc.mjs
	dosym -r "${WORCA_DIR}"/src/cli/worca-cc.mjs /usr/bin/worca
	dodoc README.md
}

pkg_postinst() {
	elog "worca ui serves http://127.0.0.1:4317 and keeps its state under"
	elog "~/.worca-cc. Real runs need a signed-in harness CLI: Claude Code by"
	elog "default (not packaged), or OpenCode 1.x found as opencode on PATH or"
	elog "through WORCA_OPENCODE_BIN; 1.18.0 refuses OpenCode 2. Mock mode"
	elog "(WORCA_MOCK=1 or the UI switch) runs the pipeline without any."
	elog
	elog "Worca has no login and answers loopback requests only. To reach it"
	elog "through a proxy: WORCA_HOST for the bind address, WORCA_ALLOWED_HOSTS"
	elog "for the names it may be called by, and an identity check, Cloudflare"
	elog "Access (WORCA_CF_ACCESS_*), a JWT issuer (WORCA_IDENTITY_ISSUER), or"
	elog "WORCA_INSECURE_NO_IDENTITY_CHECK=1 when the proxy alone is trusted."
	optfeature "running the agents on OpenCode" dev-util/opencode:1
	optfeature "the media kits (promo and deck rendering)" media-video/ffmpeg
}
