# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# LocalAI text-generation backend built on mudler's vllm.cpp — NOT a
# ggml engine: its own C++ runtime with per-file SIMD dispatch (one
# portable CPU library, no -march variant builds), a stable C ABI, and
# opt-in GPU backends, so this ebuild does not use the ggml eclasses.
# Packaged accelerator: Vulkan (headers vendored, the driver is
# dlopened at runtime — no build-time Vulkan dependencies). CUDA is not
# offered: the engine requires the CUDA 13 toolchain and ::gentoo tops
# out at 12.9. ROCm (VLLM_CPP_HIP) exists upstream but is untested by
# LocalAI's own builds. Revisit both at later bumps.
#
# The LocalAI backend dir may carry patches/*.patch for the engine
# (loud-fail git apply in its Makefile); src_prepare replays them
# onto sources/vllm.cpp.

EAPI=8

inherit cmake go-module local-ai-backend

# The vllm.cpp commit this LocalAI release builds against. Source of truth:
# backend/go/vllm-cpp/Makefile (VLLM_CPP_VERSION) at the release tag.
VLLM_COMMIT="7b5a69dd4566677698f2a5158b7c9c4696668a47"

DESCRIPTION="LocalAI text-generation backend (vllm.cpp gRPC server)"
HOMEPAGE="https://localai.io https://github.com/mudler/LocalAI"
SRC_URI="
	${LOCAL_AI_GO_SRC_URI}
	https://github.com/mudler/vllm.cpp/archive/${VLLM_COMMIT}.tar.gz -> vllm.cpp-${VLLM_COMMIT}.tar.gz
"
S="${WORKDIR}/LocalAI-${PV}/backend/go/vllm-cpp"
CMAKE_USE_DIR="${S}/sources/vllm.cpp"

LICENSE="Apache-2.0 MIT"
SLOT="0"
KEYWORDS="~amd64"
IUSE="vulkan video_cards_amdgpu"

RDEPEND="
	vulkan? (
		media-libs/vulkan-loader
		video_cards_amdgpu? ( media-libs/mesa[vulkan,video_cards_radeonsi] )
	)
"
BDEPEND=">=dev-lang/go-1.26.0"

src_unpack() {
	local-ai-backend_go_unpack
	local-ai-backend_engine_unpack "vllm.cpp-${VLLM_COMMIT}.tar.gz" vllm.cpp
}

src_prepare() {
	# Upstream's engine patches, applied the way its Makefile does
	# (first one at 5.2.0: the olala_ops unused-this-capture fix).
	pushd "${CMAKE_USE_DIR}" >/dev/null || die
	eapply "${S}"/patches/*.patch
	popd >/dev/null || die

	# Upstream's abi-check: govllmcpp.go mirrors vllm.h structs by hand;
	# without this a drifted pin surfaces only at runtime, at model load.
	local engine backend
	engine=$(sed -n 's/^#define VLLM_ABI_VERSION \([0-9][0-9]*\).*/\1/p' \
		"${CMAKE_USE_DIR}/include/vllm.h")
	backend=$(sed -n 's/^const abiVersion = \([0-9][0-9]*\).*/\1/p' govllmcpp.go)
	[[ -n ${engine} && ${engine} == "${backend}" ]] || \
		die "vllm.h ABI v${engine:-?} does not match govllmcpp.go v${backend:-?}"

	# Upstream demotes GCC's libstdc++ -Warray-bounds false positives from
	# -Werror on GCC >= 15 (cmake/CompilerWarnings.cmake, with rationale).
	# GCC 16 adds -Wmaybe-uninitialized of the same kind, raised inside
	# std::optional's move path (gemma4.cpp). Demote it alongside; both
	# warnings stay visible.
	sed -i 's/-Wno-error=array-bounds)/-Wno-error=array-bounds -Wno-error=maybe-uninitialized)/' \
		"${CMAKE_USE_DIR}/cmake/CompilerWarnings.cmake" || die
	grep -q 'Wno-error=maybe-uninitialized' \
		"${CMAKE_USE_DIR}/cmake/CompilerWarnings.cmake" || \
		die "maybe-uninitialized demotion sed did not apply"

	cmake_src_prepare
}

src_configure() {
	local mycmakeargs=(
		# The backend consumes only the stable C ABI; the engine's
		# server, examples and tests are never built here.
		-DVLLM_CPP_SERVER=OFF
		-DVLLM_CPP_BUILD_TESTS=OFF
		-DVLLM_CPP_BUILD_EXAMPLES=OFF
		-DVLLM_CPP_VULKAN=$(usex vulkan)
		# Since 5.0.0 the engine can fetch HuggingFace repositories
		# named by --model, with HTTPS via system openssl — both
		# default ON. OFF on both: the server owns model acquisition,
		# and nothing here may link openssl undeclared.
		-DVLLM_CPP_HF_DOWNLOAD=OFF
		-DVLLM_CPP_OPENSSL=OFF
		# Diarization (ABI v30) FetchContents parakeet.cpp at configure
		# time — a network fetch — and builds a second ggml into
		# libvllm, for entry points the Go backend never binds. OFF
		# compiles them as refuse-by-name stubs, keeping the ABI
		# complete. Mirrors upstream's Makefile.
		-DVLLM_CPP_WITH_DIARIZATION=OFF
	)
	cmake_src_configure
}

src_compile() {
	cmake_src_compile vllm_shared

	cd "${S}" || die
	CGO_ENABLED=0 ego build -o vllm-cpp ./
}

src_install() {
	local-ai-backend_gen_run_sh vllm-cpp VLLM_CPP_LIBRARY=libvllm.so
	local-ai-backend_install vllm-cpp "${BUILD_DIR}/libvllm.so" "${S}/vllm-cpp"
}
