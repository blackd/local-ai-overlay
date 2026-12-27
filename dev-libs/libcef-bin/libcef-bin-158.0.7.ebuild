# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# The Chromium Embedded Framework binary distribution, as published by
# the CEF project (Spotify's automated builds, stable channel). Nothing
# in the tree builds CEF from source: that would be a Chromium-scale
# build carrying the CEF layer, and the tree has no source chromium.
# This package is the documented prebuilt exception that replaces
# consumers' own download-at-build or download-at-runtime paths.
#
# The "minimal" distribution carries the runtime (Release/), the
# resources (Resources/), the headers and the libcef_dll_wrapper
# sources consumers compile themselves (the cef-dll-sys crate reads
# the layout through its CEF_DIR environment variable).

EAPI=8

CEF_BUILD="158.0.7+g8900448+chromium-158.0.8127.108"

DESCRIPTION="Chromium Embedded Framework, upstream binary distribution"
HOMEPAGE="https://github.com/chromiumembedded/cef"
SRC_URI="https://cef-builds.spotifycdn.com/cef_binary_${CEF_BUILD//+/%2B}_linux64_minimal.tar.bz2 -> ${P}-linux64-minimal.tar.bz2"
S="${WORKDIR}/cef_binary_${CEF_BUILD}_linux64_minimal"

# CEF itself is BSD. The embedded Chromium runtime carries the usual
# Chromium third-party set.
LICENSE="BSD"
SLOT="${PV}"
KEYWORDS="-* ~amd64"

# The runtime set of the embedded Chromium, taken from
# www-client/google-chrome (same Chromium 158 era) minus the
# browser-application extras (xdg-utils, qt, selinux).
RDEPEND="
	>=app-accessibility/at-spi2-core-2.46.0:2
	app-misc/ca-certificates
	dev-libs/expat
	dev-libs/glib:2
	dev-libs/nspr
	>=dev-libs/nss-3.26
	media-fonts/liberation-fonts
	media-libs/alsa-lib
	media-libs/mesa[gbm(+)]
	net-print/cups
	sys-apps/dbus
	sys-libs/glibc
	sys-libs/libcap
	x11-libs/cairo
	x11-libs/gdk-pixbuf:2
	x11-libs/libdrm
	>=x11-libs/libX11-1.5.0
	x11-libs/libXcomposite
	x11-libs/libXdamage
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libXrandr
	x11-libs/libxcb
	x11-libs/libxkbcommon
	x11-libs/libxshmfence
	x11-libs/pango
"

RESTRICT="strip"
QA_PREBUILT="*"

src_install() {
	local cefdir="/usr/$(get_libdir)/${PN}/${PV}"
	dodir "${cefdir}"
	# The flattened layout cef-dll-sys's CEF_PATH consumes: Release/ and
	# Resources/ contents at the root, the build inputs beside them, and
	# the archive.json its version check reads (only .name is parsed).
	cp -pPR Release/. Resources/. "${ED}${cefdir}/" || die
	cp -pPR CMakeLists.txt cmake include libcef_dll CREDITS.html "${ED}${cefdir}/" || die
	cat > "${ED}${cefdir}/archive.json" <<-EOF || die
	{
	  "type": "minimal",
	  "name": "cef_binary_${CEF_BUILD}_linux64_minimal.tar.bz2",
	  "sha1": "8254a68ce46a6eff19c76ad964dcab5f5d50b02d"
	}
	EOF
	fperms 755 "${cefdir}/chrome-sandbox"
}
