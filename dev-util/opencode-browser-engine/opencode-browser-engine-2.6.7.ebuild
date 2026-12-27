# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# The desktop app's embedded browser runs as a sidecar process built
# from packages/desktop/apps/browser-engine, a CEF host. Upstream's
# desktop lazily downloads a prebuilt engine from its update API; this
# package builds the same code from the release tag against the
# dev-libs/libcef-bin distribution, so nothing downloads at runtime.
# cef-dll-sys reads the CEF distribution through CEF_PATH and would
# download one itself when the path check fails, which the network
# sandbox turns into a hard error instead.

EAPI=8

inherit cargo

# Dependency tarballs live as release assets on the overlay repository,
# one release per opencode version, tagged opencode-v<version>.
OPENCODE_DISTFILES="https://git.ipnmod.org/packages/local-ai-overlay/releases/download/opencode-v${PV}"

# The CEF pin of the cef crates in this tag's lock (cef 158.1.0+158.0.7).
CEF_SLOT="158.0.7"

DESCRIPTION="OpenCode desktop's embedded browser engine (CEF host sidecar)"
HOMEPAGE="https://opencode.ai https://github.com/anomalyco/opencode"
SRC_URI="
	https://github.com/anomalyco/opencode/archive/refs/tags/v${PV}.tar.gz -> opencode-${PV}.tar.gz
	${OPENCODE_DISTFILES}/opencode-${PV}-crates.tar.xz
"
S="${WORKDIR}/opencode-${PV}/packages/desktop/apps/browser-engine"

LICENSE="MIT"
# Dependent crate licenses
LICENSE+="
	Apache-2.0 BSD CDLA-Permissive-2.0 ISC MIT Unicode-3.0 ZLIB BZIP2
"
SLOT="0"
KEYWORDS="-* ~amd64"

BDEPEND="dev-build/cmake"
DEPEND="dev-libs/libcef-bin:${CEF_SLOT}"
RDEPEND="dev-libs/libcef-bin:${CEF_SLOT}"

src_unpack() {
	unpack "opencode-${PV}.tar.gz"
	# The family's merged registry crates, pre-vendored in the eclass layout.
	unpack "opencode-${PV}-crates.tar.xz"
	cargo_gen_config
}

src_configure() {
	# The flattened CEF distribution; cef-dll-sys compiles the
	# libcef_dll_wrapper from it with cmake and links libcef from it.
	export CEF_PATH="${EPREFIX}/usr/$(get_libdir)/libcef-bin/${CEF_SLOT}"
	# libcef.so and the CEF resources resolve from there at runtime too.
	export RUSTFLAGS="${RUSTFLAGS} -C link-arg=-Wl,-rpath,${EPREFIX}/usr/$(get_libdir)/libcef-bin/${CEF_SLOT}"
	cargo_src_configure
}

src_install() {
	exeinto /usr/libexec/${PN}
	doexe target/release/opencode-browser-engine target/release/opencode-browser-engine-helper
}
