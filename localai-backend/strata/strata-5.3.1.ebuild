# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# LocalAI text-generation backend (experimental upstream): a pure-Go gRPC
# wrapper that drives the Strata inference engine as a child process over
# its line protocol. Upstream's backend image downloads prebuilt engine
# packages; this package builds the engines from the Strata source at the
# same tags the packages were built from (strata and strata-inkling from
# v0.2.25, strata-hy4 from v0.2.21), keeping the image layout: the
# per-variant engines/ directories, the strata-engine launcher (with the
# variant forced, so its per-card mapping never runs), and the Strata
# python modules (strata-src) at the backend Makefile's STRATA_COMMIT.
# The bundled portable CPython is replaced by the system python with the
# five modules requirements.txt pins. SYCL is the one prebuilt target not
# covered (no oneAPI toolchain in the overlay stack).

EAPI=8

PYTHON_COMPAT=( python3_{12..14} )
inherit cmake go-module local-ai-backend local-ai-rocm python-single-r1

# Pins. Source of truth: backend/go/strata/Makefile at the LocalAI tag.
STRATA_ENGINE_TAG="v0.2.25"
STRATA_HY4_TAG="v0.2.21"
STRATA_COMMIT="117c554a849ee34b46be7055de552d32fb1aa2b1"
# llama.cpp for gguf-py only (the pack tool dequantizes with it).
LLAMA_CPP_COMMIT="3cf03257f219afbe7334045ff7c6a06ac68c627d"

DESCRIPTION="LocalAI text generation backend (Strata engine gRPC server)"
HOMEPAGE="https://localai.io https://github.com/Niko1221/Strata"
SRC_URI="
	${LOCAL_AI_GO_SRC_URI}
	https://github.com/Niko1221/Strata/archive/refs/tags/${STRATA_ENGINE_TAG}.tar.gz -> strata-${STRATA_ENGINE_TAG}.tar.gz
	https://github.com/Niko1221/Strata/archive/refs/tags/${STRATA_HY4_TAG}.tar.gz -> strata-${STRATA_HY4_TAG}.tar.gz
	https://github.com/Niko1221/Strata/archive/${STRATA_COMMIT}.tar.gz -> strata-${STRATA_COMMIT}.tar.gz
	https://github.com/ggml-org/llama.cpp/archive/${LLAMA_CPP_COMMIT}.tar.gz -> llama.cpp-${LLAMA_CPP_COMMIT}.tar.gz
"
S="${WORKDIR}/LocalAI-${PV}/backend/go/strata"

LICENSE="MIT"
SLOT="0"
KEYWORDS="~amd64"

# Upstream ships no CPU-only engine: the build is CUDA or HIP (wave32:
# gfx1100/gfx1201 validated, gfx1012/gfx1030 unvalidated upstream).
IUSE="cuda rocm"
REQUIRED_USE="
	^^ ( cuda rocm )
	rocm? ( ${ROCM_REQUIRED_USE} )
	${PYTHON_REQUIRED_USE}
"

# The python module set requirements.txt pins for the tokenizer helper
# and the pack tools.
RDEPEND="
	${PYTHON_DEPS}
	$(python_gen_cond_dep '
		dev-python/jinja2[${PYTHON_USEDEP}]
		dev-python/numpy[${PYTHON_USEDEP}]
		dev-python/pyyaml[${PYTHON_USEDEP}]
		dev-python/regex[${PYTHON_USEDEP}]
		dev-python/tqdm[${PYTHON_USEDEP}]
	')
	cuda? ( dev-util/nvidia-cuda-toolkit:= )
	rocm? (
		>=dev-util/hip-${ROCM_VERSION}:=
		>=sci-libs/hipBLAS-${ROCM_VERSION}:=
	)
"
DEPEND="${RDEPEND}"
BDEPEND=">=dev-lang/go-1.27.5"

ENGINE_DIR="${WORKDIR}/Strata-${STRATA_ENGINE_TAG#v}/engine"
HY4_DIR="${WORKDIR}/Strata-${STRATA_HY4_TAG#v}/engine"
# The picture reader is its own CMake project (terminal/tools/vision).
VISION_DIR="${WORKDIR}/Strata-${STRATA_ENGINE_TAG#v}/terminal/tools/vision"
PYSRC_DIR="${WORKDIR}/Strata-${STRATA_COMMIT}"

pkg_setup() {
	python-single-r1_pkg_setup
}

src_unpack() {
	local-ai-backend_go_unpack
	unpack "strata-${STRATA_ENGINE_TAG}.tar.gz"
	unpack "strata-${STRATA_HY4_TAG}.tar.gz"
	unpack "strata-${STRATA_COMMIT}.tar.gz"
	unpack "llama.cpp-${LLAMA_CPP_COMMIT}.tar.gz"
}

strata_cmake_configure() {
	local use_dir=$1 build_dir=$2
	shift 2
	local mycmakeargs=(
		-DSTRATA_ENABLE_CUDA=$(usex cuda)
		-DSTRATA_ENABLE_HIP=$(usex rocm)
		-DSTRATA_BUILD_TESTS=OFF
		"${@}"
	)
	use rocm && mycmakeargs+=( -DCMAKE_HIP_ARCHITECTURES="$(get_amdgpu_flags)" )
	CMAKE_USE_DIR="${use_dir}" BUILD_DIR="${build_dir}" cmake_src_configure
}

src_prepare() {
	# LLVM 23's AMDGPU bf16 WMMA builtins take 16-bit integer vectors
	# and reject __bf16 vectors (llvm-project PR 176033). The fragment
	# vectors only carry raw bits, so the element type swaps to short,
	# the same rewrite ggml took. Applies to both pinned tags.
	pushd "${WORKDIR}/Strata-${STRATA_ENGINE_TAG#v}" >/dev/null || die
	eapply "${FILESDIR}/${PN}-wmma-bf16-llvm23.patch"
	popd >/dev/null || die
	pushd "${WORKDIR}/Strata-${STRATA_HY4_TAG#v}" >/dev/null || die
	eapply "${FILESDIR}/${PN}-wmma-bf16-llvm23.patch"
	popd >/dev/null || die
	CMAKE_USE_DIR="${ENGINE_DIR}" cmake_src_prepare
	CMAKE_USE_DIR="${HY4_DIR}" cmake_src_prepare
	CMAKE_USE_DIR="${VISION_DIR}" cmake_src_prepare
}

vision_cmake_configure() {
	local build_dir=$1
	shift
	local mycmakeargs=( "${@}" )
	CMAKE_USE_DIR="${VISION_DIR}" BUILD_DIR="${build_dir}" cmake_src_configure
}

src_configure() {
	strata_cmake_configure "${ENGINE_DIR}" "${WORKDIR}/build-engine" -DSTRATA_BUILD_INKLING=ON
	strata_cmake_configure "${HY4_DIR}" "${WORKDIR}/build-hy4" -DSTRATA_BUILD_HY4=ON
	# CUDA packages ship one CUDA-enabled reader, HIP packages a CPU
	# reader plus the HIP one, upstream's packaging scripts' shape.
	vision_cmake_configure "${WORKDIR}/build-vision" -DSTRATA_VISION_CUDA=$(usex cuda)
	if use rocm; then
		vision_cmake_configure "${WORKDIR}/build-vision-hip" -DSTRATA_VISION_HIP=ON -DSTRATA_VISION_HIP_ARCHS="$(get_amdgpu_flags)"
	fi
}

src_compile() {
	CMAKE_USE_DIR="${ENGINE_DIR}" BUILD_DIR="${WORKDIR}/build-engine" cmake_src_compile strata strata-inkling
	CMAKE_USE_DIR="${VISION_DIR}" BUILD_DIR="${WORKDIR}/build-vision" cmake_src_compile strata-vision
	use rocm && { CMAKE_USE_DIR="${VISION_DIR}" BUILD_DIR="${WORKDIR}/build-vision-hip" cmake_src_compile strata-vision || die ; }
	CMAKE_USE_DIR="${HY4_DIR}" BUILD_DIR="${WORKDIR}/build-hy4" cmake_src_compile strata-hy4
	CGO_ENABLED=0 ego build -o strata-grpc ./
}

src_install() {
	local variant=$(usex cuda cuda hip)
	local bdir="${LOCAL_AI_BACKENDS_DIR}/${PN}"

	exeinto "${bdir}"
	newexe strata-grpc strata
	doexe strata-engine
	exeinto "${bdir}/engines/${variant}"
	doexe "${WORKDIR}"/build-engine/strata
	doexe "${WORKDIR}"/build-vision/bin/strata-vision
	use rocm && newexe "${WORKDIR}"/build-vision-hip/bin/strata-vision strata-vision-hip
	exeinto "${bdir}/engines-inkling/${variant}"
	doexe "${WORKDIR}"/build-engine/strata-inkling
	exeinto "${bdir}/engines-hy4/${variant}"
	doexe "${WORKDIR}"/build-hy4/strata-hy4

	# The strata-src layout the Makefile's engine-source target builds:
	# the python modules at STRATA_COMMIT (under terminal/ since
	# v0.2.16), the licence, and llama.cpp's gguf-py.
	insinto "${bdir}/strata-src"
	doins "${PYSRC_DIR}/LICENSE"
	insinto "${bdir}/strata-src/tools"
	doins "${PYSRC_DIR}"/terminal/tools/{hy4_tokenizer,inkling_tokenizer,strata_tokenizer,iq_pack,exit_with_parent,gguf_reader,_paths,strata_gguf,strata_gguf_core,strata_quants,strata_quant_tables}.py
	insinto "${bdir}/strata-src/serve"
	doins "${PYSRC_DIR}"/terminal/serve/{__init__,frontend,hy4_dialect,inkling_dialect,qwen4_dialect,ling32_dialect,toolformat}.py
	insinto "${bdir}/strata-src/third_party/llama.cpp"
	doins "${WORKDIR}/llama.cpp-${LLAMA_CPP_COMMIT}/LICENSE"
	insinto "${bdir}/strata-src/third_party/llama.cpp/gguf-py"
	doins -r "${WORKDIR}/llama.cpp-${LLAMA_CPP_COMMIT}/gguf-py/gguf"

	local-ai-backend_gen_run_sh -e STRATA_ENGINE_VARIANT="${variant}" strata \
		STRATA_ENGINE_PATH=strata-engine \
		STRATA_ROOT=strata-src \
		STRATA_VISION_PATH="engines/${variant}/strata-vision"
	local-ai-backend_install_meta "${PN}"
}

pkg_postinst() {
	elog "Experimental upstream backend. The engines are built from the"
	elog "Strata source at the tags upstream's prebuilt packages were"
	elog "built from, instead of downloading those packages."
}
