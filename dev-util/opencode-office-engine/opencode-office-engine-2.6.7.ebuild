# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# The desktop app's Word/Excel/PowerPoint previews run in a sidecar
# process built from packages/desktop/apps/office-engine (BetterOffice
# parsers + Vello/wgpu renderer, pure Rust). Upstream's desktop lazily
# downloads a prebuilt engine from its update API; this package builds
# the same code from the release tag, so nothing downloads at runtime.

EAPI=8

declare -A GIT_CRATES=(
	[betteroffice-base-latin]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/base-latin'
	[betteroffice-docx-edit]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/docx-edit'
	[betteroffice-docx-layout]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/docx-layout'
	[betteroffice-docx-parse]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/docx-parse'
	[betteroffice-docx-raster]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/docx-raster'
	[betteroffice-drawingml]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/ooxml-drawingml'
	[betteroffice-fonts-intl]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/betteroffice-fonts-intl'
	[betteroffice-fonts-latin]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/betteroffice-fonts-latin'
	[betteroffice-fonts]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/betteroffice-fonts'
	[betteroffice-metafile]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/ooxml-metafile'
	[betteroffice-ooxml-diff]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/ooxml-diff'
	[betteroffice-ooxml-raster]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/ooxml-raster'
	[betteroffice-ooxml-text]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/ooxml-text'
	[betteroffice-opc]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/ooxml-opc'
	[betteroffice-pptx-edit]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/pptx-edit'
	[betteroffice-pptx-parse]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/pptx-parse'
	[betteroffice-pptx-raster]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/pptx-raster'
	[betteroffice-pptx-render]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/pptx-render'
	[betteroffice-pptx]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/betteroffice-pptx'
	[betteroffice-xlsx-calc]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/xlsx-calc'
	[betteroffice-xlsx-model]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/xlsx-model'
	[betteroffice-xlsx-ops]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/xlsx-ops'
	[betteroffice-xlsx-parse]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/xlsx-parse'
	[betteroffice-xlsx-raster]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/xlsx-raster'
	[betteroffice-xlsx-render]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/xlsx-render'
	[betteroffice-xlsx]='https://github.com/openooxml/betteroffice;ed0a3cea5bd24119c4f2e144a978849177e06fcd;betteroffice-%commit%/crates/betteroffice-xlsx'
	[yrs]='https://github.com/openooxml/y-crdt;e785c00611ebce79ece115defa25295982cac165;y-crdt-%commit%/yrs'
)

inherit cargo

# Dependency tarballs live as release assets on the overlay repository,
# one release per opencode version, tagged opencode-v<version>.
OPENCODE_DISTFILES="https://git.ipnmod.org/packages/local-ai-overlay/releases/download/opencode-v${PV}"

DESCRIPTION="OpenCode desktop's office preview engine (BetterOffice + Vello sidecar)"
HOMEPAGE="https://opencode.ai https://github.com/anomalyco/opencode"
SRC_URI="
	https://github.com/anomalyco/opencode/archive/refs/tags/v${PV}.tar.gz -> opencode-${PV}.tar.gz
	${OPENCODE_DISTFILES}/opencode-${PV}-crates.tar.xz
	${CARGO_CRATE_URIS}
"
S="${WORKDIR}/opencode-${PV}/packages/desktop/apps/office-engine"

LICENSE="MIT"
# Dependent crate licenses
LICENSE+=" Apache-2.0 BSD-2 BSD ISC MIT Unicode-3.0 ZLIB"
SLOT="0"
KEYWORDS="-* ~amd64"

# The Vello renderer runs on wgpu, which resolves Vulkan at runtime.
RDEPEND="media-libs/vulkan-loader"

src_unpack() {
	unpack "opencode-${PV}.tar.gz"
	# The family's merged registry crates, pre-vendored in the eclass layout.
	unpack "opencode-${PV}-crates.tar.xz"
	# The GIT_CRATES repo trees the patch table points into.
	local archive
	for archive in ${A}; do
		case "${archive}" in
			*.gh.tar.gz) unpack "${archive}" ;;
		esac
	done
	cargo_gen_config
}

src_install() {
	exeinto /usr/libexec/${PN}
	doexe target/release/opencode-office-engine
}
