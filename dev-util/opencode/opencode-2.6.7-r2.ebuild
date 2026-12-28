# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# opencode is an AI coding agent (terminal UI + web UI) written in
# TypeScript and compiled with Bun into a single self-contained binary.
# Prebuilt components: Bun itself (dev-lang/bun-bin; `bun build --compile`
# embeds its runtime into the binary) and @parcel/watcher-linux-x64-glibc,
# a native npm package the build copies in from node_modules.
# The 2.x tree builds the CLI from packages/cli; the web UI
# (packages/app, vite) is built in the same step and embedded.
#
# The persistent PTY daemon (packages/process-daemon, Rust) builds here
# too: since 2.3.x its wire protocol moves with the CLI (protocol 9 at
# 2.3.2) and upstream stopped tagging the standalone opencode-pty repo,
# so building both from one tag is the only safe pairing. The CLI
# resolves `opencode-pty` on PATH at runtime (--skip-install keeps the
# prebuilt pty asset out of the binary), so the daemon installs as
# /usr/bin/opencode-pty. Upstream's build.rs clones Ghostty and runs zig
# on it for libghostty-vt.a; the patch makes it take the archive from
# dev-libs/libghostty-vt instead (same pinned revision).

EAPI=8

CRATES="
	anyhow@1.0.104
	base64@0.22.1
	bitflags@1.3.2
	bitflags@2.13.1
	block-buffer@0.10.4
	cfg-if@1.0.4
	cfg_aliases@0.1.1
	cpufeatures@0.2.17
	crossbeam-channel@0.5.16
	crossbeam-utils@0.8.22
	crypto-common@0.1.7
	digest@0.10.7
	downcast-rs@1.2.1
	filedescriptor@0.8.3
	fs2@0.4.3
	generic-array@0.14.7
	getrandom@0.3.4
	itoa@1.0.18
	lazy_static@1.5.0
	libc@0.2.189
	log@0.4.33
	memchr@2.8.3
	nix@0.28.0
	portable-pty@0.9.0
	ppv-lite86@0.2.21
	proc-macro2@1.0.107
	quote@1.0.47
	r-efi@5.3.0
	rand@0.9.5
	rand_chacha@0.9.0
	rand_core@0.9.5
	serde@1.0.229
	serde_core@1.0.229
	serde_derive@1.0.229
	serde_json@1.0.157
	serial2@0.2.38
	sha2@0.10.9
	shared_library@0.1.9
	shell-words@1.1.1
	syn@2.0.119
	syn@3.0.3
	thiserror-impl@1.0.69
	thiserror@1.0.69
	typenum@1.20.1
	unicode-ident@1.0.24
	version_check@0.9.5
	wasip2@1.0.4+wasi-0.2.12
	winapi-i686-pc-windows-gnu@0.4.0
	winapi-x86_64-pc-windows-gnu@0.4.0
	winapi@0.3.9
	windows-link@0.2.1
	windows-sys@0.61.2
	winreg@0.10.1
	wit-bindgen@0.57.1
	zerocopy-derive@0.8.56
	zerocopy@0.8.56
	zmij@1.0.23
"

RUST_MIN_VER="1.90.0"

declare -A GIT_CRATES=(
	[procwatch]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/procwatch'
	[psychoscript]='https://github.com/anomalyco/psychoscript;8e22e3f360341c831c7483b6fa3589da310fd180;psychoscript-%commit%/rust/crates/psychoscript'
	[rune-a11y]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-a11y'
	[rune-alloc]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-alloc'
	[rune-audio]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-audio'
	[rune-avif-parse]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-avif-parse'
	[rune-brotli]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-brotli'
	[rune-codecs]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-codecs'
	[rune-core]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-core'
	[rune-cpu-boot]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-cpu-boot'
	[rune-dbus]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-dbus'
	[rune-deflate]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-deflate'
	[rune-devtools]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-devtools'
	[rune-edit]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-edit'
	[rune-el]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-el'
	[rune-font]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-font'
	[rune-fs-watch]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-fs-watch'
	[rune-gpu]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-gpu'
	[rune-headless]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-headless'
	[rune-highlights]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-highlights'
	[rune-host]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-host'
	[rune-hunspell]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-hunspell'
	[rune-i18n]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-i18n'
	[rune-image]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-image'
	[rune-jpeg]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-jpeg'
	[rune-json]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-json'
	[rune-justify]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-justify'
	[rune-kit-core]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-kit-core'
	[rune-knobs]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-knobs'
	[rune-layout]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-layout'
	[rune-mac]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-mac'
	[rune-markdown]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-markdown'
	[rune-media-av]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-media-av'
	[rune-media-surface]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-media-surface'
	[rune-mermaid]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-mermaid'
	[rune-motion]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-motion'
	[rune-notify]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-notify'
	[rune-objc]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-objc'
	[rune-paint]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-paint'
	[rune-patch]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-patch'
	[rune-perf-monitor]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-perf-monitor'
	[rune-perf]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-perf'
	[rune-present]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-present'
	[rune-preview]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-preview'
	[rune-psychoscript]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-psychoscript'
	[rune-register]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-register'
	[rune-render-core]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-render-core'
	[rune-render-fx]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-render-fx'
	[rune-runtime-a11y]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-runtime-a11y'
	[rune-runtime-paint]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-runtime-paint'
	[rune-runtime]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-runtime'
	[rune-sha]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-sha'
	[rune-shape]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-shape'
	[rune-shell]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-shell'
	[rune-spell]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-spell'
	[rune-split-macro]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-split-macro'
	[rune-staging]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-staging'
	[rune-svg]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-svg'
	[rune-text-fonts]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-text-fonts'
	[rune-text-raster]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-text-raster'
	[rune-text-types]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-text-types'
	[rune-text]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-text'
	[rune-theme-opencode]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/themes/opencode'
	[rune-time]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-time'
	[rune-toml]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-toml'
	[rune-transfer]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-transfer'
	[rune-unicode]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-unicode'
	[rune-unix]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-unix'
	[rune-update]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-update'
	[rune-vector]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-vector'
	[rune-vk-ffi]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-vk-ffi'
	[rune-wayland]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-wayland'
	[rune-webp]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-webp'
	[rune-wgsl-gpu]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-wgsl-gpu'
	[rune-wgsl]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-wgsl'
	[rune-win-com]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-win-com'
	[rune-win32]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-win32'
	[rune-window]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-window'
	[rune-x11]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-x11'
	[rune-xkb]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-xkb'
	[rune-zstd]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune-zstd'
	[rune]='https://github.com/anomalyco/rune;591bc516d500b169855c176a50eab40f38c11dec;rune-%commit%/crates/rune'
)

ZIG_OPTIONAL=1
ZIG_SLOT="0.17"
# Zig packages of the pinned ghostty tree (build.zig.zon + pkg/*/build.zig.zon)
# plus the git-sourced transitives (aro for translate_c, zigimg for vaxis).
declare -A ZBS_DEPENDENCIES=(
	[N-V-__8AANT61wB--nJ95Gj_ctmzAtcjloZ__hRqNw5lC1Kr.tar.gz]='https://deps.files.ghostty.org/DearBindings_v0.17_ImGui_v1.92.5-docking.tar.gz'
	[N-V-__8AALw2uwF_03u4JRkZwRLc3Y9hakkYV7NKRR9-RIZJ.tar.gz]='https://deps.files.ghostty.org/breakpad-b99f444ba5f6b98cac261cbb391d8766b34a5918.tar.gz'
	[N-V-__8AAOgqbADacob-q2_DMQlmgaG4xKHRuW-6PJ4oJzMZ.tar.xz]='https://deps.files.ghostty.org/N-V-__8AAOgqbADacob-q2_DMQlmgaG4xKHRuW-6PJ4oJzMZ.tar.xz'
	[N-V-__8AAKLKpwC4H27Ps_0iL3bPkQb-z6ZVSrB-x_3EEkub.tar.gz]='https://deps.files.ghostty.org/freetype-1220b81f6ecfb3fd222f76cf9106fecfa6554ab07ec7fdc4124b9bb063ae2adf969d.tar.gz'
	[N-V-__8AADcZkgn4cMhTUpIz6mShCKyqqB-NBtf_S2bHaTC-.tar.gz]='https://deps.files.ghostty.org/gettext-0.24.tar.gz'
	[N-V-__8AABzkUgISeKGgXAzgtutgJsZc0-kkeqBBscJgMkvy.tar.gz]='https://deps.files.ghostty.org/glslang-12201278a1a05c0ce0b6eb6026c65cd3e9247aa041b1c260324bf29cee559dd23ba1.tar.gz'
	[gobject-0.3.2-Skun7LuIogBbEh-6WrLeEzMaRCnOMB3eOf__RaPYSMCZ.tar.zst]='https://deps.files.ghostty.org/gobject-2026-10-02-38-1.tar.zst'
	[N-V-__8AALiNBAA-_0gprYr92CjrMj1I5bqNu0TSJOnjFNSr.tar.gz]='https://deps.files.ghostty.org/gtk4-layer-shell-1.1.0.tar.gz'
	[N-V-__8AAG02ugUcWec-Ndp-i7JTsJ0dgF8nnJRUInkGLG7G.tar.xz]='https://deps.files.ghostty.org/harfbuzz-11.0.0.tar.xz'
	[N-V-__8AAGmZhABbsPJLfbqrh6JTHsXhY6qCaLAQyx25e0XE.tar.gz]='https://deps.files.ghostty.org/highway-66486a10623fa0d72fe91260f96c892e41aceb06.tar.gz'
	[N-V-__8AAEbOfQBnvcFcCX2W5z7tDaN8vaNZGamEQtNOe0UI.tar.gz]='https://deps.files.ghostty.org/N-V-__8AAEbOfQBnvcFcCX2W5z7tDaN8vaNZGamEQtNOe0UI.tar.gz'
	[N-V-__8AAJ3vBQAq1fLMh5J8uWLkeDLS6WAdR2x5KcrmEyz6.tgz]='https://deps.files.ghostty.org/ghostty-themes-release-20261019-151001-86a776d.tgz'
	[N-V-__8AAIC5lwAVPJJzxnCAahSvZTIlG-HhtOvnM1uh-66x.tar.gz]='https://deps.files.ghostty.org/JetBrainsMono-2.304.tar.gz'
	[N-V-__8AAJrvXQCqAT8Mg9o_tk6m0yf5Fz-gCNEOKLyTSerD.tar.gz]='https://deps.files.ghostty.org/libpng-1220aa013f0c83da3fb64ea6d327f9173fa008d10e28bc9349eac3463457723b1c66.tar.gz'
	[libxev-0.0.0-86vtc8QQFACz0sVc7U-VDiDIgH-XfBuEY5JpABLjHNpn.tar.gz]='https://deps.files.ghostty.org/libxev-819ffa180ca20e31c7eded74e2e1aceb1eab557f.tar.gz'
	[N-V-__8AAG3RoQEyRC2Vw7Qoro5SYBf62IHn3HjqtNVY6aWK.tar.gz]='https://deps.files.ghostty.org/libxml2-2.11.5.tar.gz'
	[N-V-__8AAMVLTABmYkLqhZPLXnMl-KyN38R8UVYqGrxqO26s.tar.gz]='https://deps.files.ghostty.org/NerdFontsSymbolsOnly-3.4.0.tar.gz'
	[N-V-__8AAHjwMQDBXnLq3Q2QhaivE0kE2aD138vtX2Bq1g7c.tar.gz]='https://deps.files.ghostty.org/oniguruma-1220c15e72eadd0d9085a8af134904d9a0f5dfcbed5f606ad60edc60ebeccd9706bb.tar.gz'
	[N-V-__8AADYiAAB_80AWnH1AxXC0tql9thT-R-DYO1gBqTLc.tar.gz]='https://deps.files.ghostty.org/pixels-12207ff340169c7d40c570b4b6a97db614fe47e0d83b5801a932dcd44917424c8806.tar.gz'
	[N-V-__8AAKYZBAB-CFHBKs3u4JkeiT4BMvyHu3Y5aaWF3Bbs.tar.gz]='https://deps.files.ghostty.org/plasma_wayland_protocols-12207e0851c12acdeee0991e893e0132fc87bb763969a585dc16ecca33e88334c566.tar.gz'
	[N-V-__8AAPlZGwBEa-gxrcypGBZ2R8Bse4JYSfo_ul8i2jlG.tar.gz]='https://deps.files.ghostty.org/sentry-1220446be831adcca918167647c06c7b825849fa3fba5f22da394667974537a9c77e.tar.gz'
	[N-V-__8AANb6pwD7O1WG6L5nvD_rNMvnSc9Cpg1ijSlTYywv.tar.gz]='https://deps.files.ghostty.org/spirv_cross-1220fb3b5586e8be67bc3feb34cbe749cf42a60d628d2953632c2f8141302748c8da.tar.gz'
	[translate_c-2.0.0-Q_BUWltOBwBYABF84EUL208pIFeUIwbBs29FmVBaafN5.tar.gz]='https://deps.files.ghostty.org/translate_c-02ff0c523fb92a38939b04d0145c4a9602a74d56.tar.gz'
	[uucode-0.2.0-ZZjBPoGFVgCiflJNFc6Io8xzC67B6PA5bUkk4LT0kCxg.tar.gz]='https://deps.files.ghostty.org/uucode-ea62149739404a73c202b48a33bf6dd2af4bd9b0.tar.gz'
	[vaxis-0.6.0-BWNV_MafDAAEzkVUvrW9NFUqnnMUoeHqrs2mecnD6D7w.tar.gz]='https://deps.files.ghostty.org/vaxis-6fd944a27fb3d6f596e981076381a3131f2448b4.tar.gz'
	[N-V-__8AAKrHGAAs2shYq8UkE6bGcR1QJtLTyOE_lcosMn6t.tar.gz]='https://deps.files.ghostty.org/wayland-9cb3d7aa9dc995ffafdbdef7ab86a949d0fb0e7d.tar.gz'
	[N-V-__8AAFdWDwA0ktbNUi9pFBHCRN4weXIgIfCrVjfGxqgA.tar.gz]='https://deps.files.ghostty.org/N-V-__8AAFdWDwA0ktbNUi9pFBHCRN4weXIgIfCrVjfGxqgA.tar.gz'
	[N-V-__8AAKw-DAAaV8bOAAGqA0-oD7o-HNIlPFYKRXSPT03S.tar.gz]='https://deps.files.ghostty.org/wayland-protocols-258d8f88f2c8c25a830c6316f87d23ce1a0f12d9.tar.gz'
	[N-V-__8AAP5JWgCGP_AD0teWpa4krRvE9VPZzvviGdbmN4jI.tar.gz]='https://deps.files.ghostty.org/wuffs-7411f488fe2e2c205c3d3b3d28638b7356522930.tar.gz'
	[z2d-0.13.0-j5P_HgsRFABzZDH54gI35P0OSrg7HFyJwS2bXX5uBdU4.tar.gz]='https://deps.files.ghostty.org/z2d-40af3e84a4e15a9f31d126b3f281f23ce6a3dae5.tar.gz'
	[zf-0.11.0-OIRy8XCRAAB6FiMwIrtD6FqlagnFwpI6YyOu7bXeYH5J.tar.gz]='https://deps.files.ghostty.org/zf-87153bb86b75d21fbac897b738f316d449f5d0c9.tar.gz'
	[zig_js-0.0.0-rjCAV7-GAADvMTBL7lPMuvDk7xgS9PCMIZWiOUXLZSlj.tar.gz]='https://deps.files.ghostty.org/zig_js-3c23860e47fdcdc5af805efb7fd0bdac5fd3e9bc.tar.gz'
	[zig_objc-0.0.0-Ir_Sp_4tAQDXtPi51nW_jD9LOEzBvU9lofwO9Pzi6IB4.tar.gz]='https://deps.files.ghostty.org/zig_objc-3352c12a868f8787ab71bf2ca6eab9fcfb635c52.tar.gz'
	[wayland-0.7.0-dev-lQa1klz9AQB87V0pMKMdm8JvyOx32XR9FxcWnw9wh6XZ.tar.gz]='https://deps.files.ghostty.org/zig_wayland-27dda01712ddf3cb46ebd93380d88b01a7c828f8.tar.gz'
	[N-V-__8AAB0eQwD-0MdOEBmz7intriBReIsIDNlukNVoNu6o.tar.gz]='https://deps.files.ghostty.org/zlib-1220fed0c74e1019b3ee29edae2051788b080cd96e90d56836eea857b0b966742efb.tar.gz'
	[aro-0.0.0-JSD1QtuBNwCASyBtNF3pqTl_W3oAJQGEVyFAtrBSE_Pa.tar.gz]='https://codeberg.org/ziglang/arocc/archive/d0c8c4d9c55daa7ef6e40cf0f630a5b5e900989b.tar.gz'
	[zigimg-0.1.0-8_eo2ri_FwBqF5UYiggLz4IGjHJO_n9-B6gT9Ayqg8G4.tar.gz]='https://github.com/sergot/zigimg/archive/c701c9f99779d7ddf594dcc6da8f858fd277d61f.tar.gz'
)

inherit cargo desktop xdg zig

# Dependency tarballs live as release assets on the overlay repository,
# one release per opencode version, tagged opencode-v<version>.
OPENCODE_DISTFILES="https://git.ipnmod.org/packages/local-ai-overlay/releases/download/opencode-v${PV}"

DESCRIPTION="The open source AI coding agent"
HOMEPAGE="https://opencode.ai https://github.com/anomalyco/opencode"
SRC_URI="
	https://github.com/anomalyco/opencode/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz
	${OPENCODE_DISTFILES}/${P}-node_modules.tar.xz
	webui? (
		${OPENCODE_DISTFILES}/${PN}-${PV}-crates.tar.xz
		https://github.com/ghostty-org/ghostty/archive/83fb95624b0439ee660c2679b43b38c8b63769cd.tar.gz -> ghostty-83fb95624b0439ee660c2679b43b38c8b63769cd.tar.gz
		${ZBS_DEPENDENCIES_SRC_URI}
	)
	desktop? ( ${OPENCODE_DISTFILES}/${PN}-${PV}-crates.tar.xz )
	${CARGO_CRATE_URIS}
"
S="${WORKDIR}/opencode-${PV}"

LICENSE="MIT"
# Crates, and the libghostty-vt archive linked into the pty daemon
# (Ghostty MIT, simdutf and highway Apache-2.0).
LICENSE+=" Apache-2.0 Unicode-3.0"
# One slot per major: 2.x owns /usr/bin/opencode, since the desktop
# sidecar resolves the service CLI by that name on PATH. 1.x moved to
# /usr/bin/opencode1.
SLOT="2"
KEYWORDS="~amd64"
IUSE="+desktop office-view +optimize-size +webui"
REQUIRED_USE="office-view? ( desktop )"

# The compiled binary carries Bun's runtime with an appended bundle;
# stripping would corrupt it.
RESTRICT="strip"
QA_PREBUILT="usr/bin/opencode"

BDEPEND="
	>=dev-lang/bun-bin-1.4.4
	webui? (
		virtual/pwsh
		dev-lang/rust[rust_sysroots_wasm]
		|| (
			dev-lang/zig:0.17
			dev-lang/zig-bin:0.17
		)
		dev-util/binaryen
		dev-util/wasm-bindgen-cli:0.2.129
	)
"

DEPEND=">=dev-libs/libghostty-vt-1.4.0_pre20261027"

# GURU's dev-util/opencode-bin installs the same /usr/bin/opencode, the
# retired dev-util/opencode-pty the same /usr/bin/opencode-pty.
RDEPEND="
	!dev-util/opencode-bin
	!dev-util/opencode-pty
	!<dev-util/opencode-1.19.5-r2:1
	sys-apps/ripgrep
	desktop? (
		dev-libs/glib
		dev-libs/wayland
		dev-util/opencode-browser-engine
		media-libs/fontconfig
		media-libs/freetype
		media-libs/vulkan-loader
		x11-libs/libX11
		x11-libs/libxcb
		x11-libs/libxkbcommon[X]
	)
	office-view? ( dev-util/opencode-office-engine )
"

pkg_setup() {
	# `inherit cargo zig` leaves linux-info (via zig-utils) as the
	# last eclass exporting pkg_setup, displacing rust_pkg_setup and
	# its CARGO/RUSTC exports. Run both.
	linux-info_pkg_setup
	rust_pkg_setup
}

src_unpack() {
	unpack "${P}.tar.gz"
	# node_modules unpacks across the workspace tree (rooted at the repo
	# top level).
	cd "${S}" || die
	unpack "${P}-node_modules.tar.xz"
	cd "${WORKDIR}" || die
	# The web UI's registry crates, pre-vendored in the eclass layout.
	if use webui || use desktop; then
		unpack "${PN}-${PV}-crates.tar.xz"
	fi
	# The GIT_CRATES repo trees: cargo loads the patch table on every
	# run, so the patch paths must exist for all cargo invocations.
	local archive
	for archive in ${A}; do
		case "${archive}" in
			*.gh.tar.gz) unpack "${archive}" ;;
		esac
	done
	if use webui; then
		unpack ghostty-83fb95624b0439ee660c2679b43b38c8b63769cd.tar.gz
		# Stage the zig packages for `zig build --system` the way
		# zig.eclass does, into ${WORKDIR}/zig-pkg.
		zig-utils_setup
		local -x ZIG_LOCAL_PKG_DIR="${WORKDIR}/zig-pkg"
		touch build.zig || die
		local zig_dep
		for zig_dep in "${!ZBS_DEPENDENCIES[@]}"; do
			ezig fetch --save-exact="${zig_dep##-*}" "${DISTDIR}/${zig_dep}" > /dev/null || die
		done
		rm build.zig || die
	fi
	cargo_crate_unpack
	cargo_gen_config
}

src_prepare() {
	# The pty patch was written against the standalone repo whose root is
	# this package dir; build.rs is byte-identical, so it applies from here.
	pushd packages/process-daemon >/dev/null || die
	eapply "${FILESDIR}/${PN}-system-ghostty-vt.patch"
	# Portage strips and keeps the debug info; cargo must not pre-empt it.
	sed -i '/^strip = "symbols"$/d' Cargo.toml || die
	if grep -q '^strip = ' Cargo.toml; then
		die "strip setting still in Cargo.toml"
	fi
	popd >/dev/null || die
	# Release builds compile the engine download source to the empty
	# string (no OPENCODE_RUNE_BUILD_CHANNEL) and only start sidecars
	# from the per-user install dir. These patches make the desktop
	# find the system sidecar packages first, so nothing is ever
	# downloaded or user-installed.
	eapply "${FILESDIR}/${PN}-system-browser-engine.patch"
	eapply "${FILESDIR}/${PN}-system-office-engine.patch"
	default
}

src_configure() {
	# Where the patched build.rs finds libghostty-vt.a.
	export GHOSTTY_VT_LIB_DIR="${EPREFIX}/usr/$(get_libdir)/libghostty-vt-opencode"
	cargo_src_configure
}

src_compile() {
	if use webui; then
		# The Rune web UI: upstream's own build script, run as CI runs it.
		# wasm-bindgen must match the desktop Cargo.lock pin, wasm-opt on
		# PATH keeps the script's binaryen auto-download path dead.
		local -x PATH="${EPREFIX}/usr/lib/wasm-bindgen-cli/0.2.129/bin:${PATH}"
		# terminal-wasm compiles ghostty-vt from source with zig for
		# the wasm guest. These are build.rs's offline knobs: the
		# pinned source, the slotted zig, and the --system package dir.
		zig-utils_setup
		local -x GHOSTTY_SOURCE_DIR="${WORKDIR}/ghostty-83fb95624b0439ee660c2679b43b38c8b63769cd"
		local -x GHOSTTY_ZIG_SYSTEM_DIR="${WORKDIR}/zig-pkg"
		local -x ZIG="${ZIG_EXE}"
		# web.ps1 sets fat LTO and one codegen unit only when these are
		# absent. Thin LTO and codegen units sized to the CPU count cut
		# the single-core tail, wasm-opt and the .br precompression
		# still run.
		if ! use optimize-size; then
			local -x CARGO_PROFILE_RELEASE_LTO=thin
			local -x CARGO_PROFILE_RELEASE_CODEGEN_UNITS=$(get_nproc)
		fi
		pushd packages/desktop >/dev/null || die
		# The first resolution against the eclass patch table rewrites
		# each lock once: git sources become path patches, and unused
		# patches are recorded as [[patch.unused]]. The script's cargo
		# runs pass --locked, so settle every workspace it resolves:
		# the desktop app and the companion builds (rune-cli,
		# mermaid-wasm, spell-wasm, terminal-wasm).
		local rune_root="${WORKDIR}/rune-591bc516d500b169855c176a50eab40f38c11dec"
		local -a lock_manifests=(
			Cargo.toml
			tools/terminal-wasm/Cargo.toml
			"${rune_root}/Cargo.toml"
			"${rune_root}/tools/mermaid-wasm/Cargo.toml"
			"${rune_root}/tools/spell-wasm/Cargo.toml"
		)
		local manifest
		for manifest in "${lock_manifests[@]}"; do
			cargo metadata --format-version 1 --manifest-path "${manifest}" > /dev/null || die "cargo lock settle failed for ${manifest}"
		done
		pwsh scripts/web.ps1 -NoServe || die "web UI build failed"
		popd >/dev/null || die
	fi

	if use desktop; then
		# The native Rune client. build.rs takes the system ghostty-vt
		# archive through its own offline override, no zig involved.
		local -x GHOSTTY_VT_LIB="${EPREFIX}/usr/$(get_libdir)/libghostty-vt-opencode/libghostty-vt.a"
		# Upstream's default feature set minus office, which carries the
		# Word/Excel/PowerPoint preview sidecar wiring, behind USE=office-view.
		local feats="embed-plugins,knobs,perf-monitor,stories"
		use office-view && feats+=",office"
		pushd packages/desktop >/dev/null || die
		cargo_env "${CARGO}" build --release -p opencode-desktop --no-default-features --features "${feats}" || die "desktop build failed"
		popd >/dev/null || die
	fi

	# The pty daemon first: protocol-matched to the CLI by construction.
	pushd packages/process-daemon >/dev/null || die
	cargo_src_compile
	popd >/dev/null || die

	# Version/channel would otherwise be probed from git, which the
	# tarball lacks. BUN_COMPILE_RELEASE stays unset: the script then
	# compiles onto the running Bun instead of downloading a release.
	local -x OPENCODE_VERSION="${PV}"
	local -x OPENCODE_CHANNEL="latest"
	# vite prints only the final asset table by default; its debug
	# loggers (the --debug flag) are enabled through this variable and
	# show module resolution as the web UI bundles.
	local -x DEBUG="vite:*"
	# Bun honours vite's `#!/usr/bin/env node` shebang and hands the web
	# UI build to a system node when one is installed, so the build ran
	# on node 26 or on Bun depending on the box. node 26's TurboFan loops
	# forever in that build on some CPUs. A node symlink to bun first in
	# PATH keeps vite on Bun's runtime, which is what `bun --bun` does.
	mkdir -p "${T}/bin" || die
	ln -snf "$(type -P bun)" "${T}/bin/node" || die
	local -x PATH="${T}/bin:${PATH}"

	# --single builds only the native target; --skip-install skips the
	# cross-libc native package install used for release packaging.
	# --skip-web-ui leaves the browser UI (packages/app, a vite build)
	# out of the binary; `opencode web` then serves nothing.
	local -a args=( --single --skip-install )
	# Since 2.4.5 the build downloads a prebuilt rg from GitHub and
	# embeds it; this flag is upstream's offline path, the CLI then
	# resolves rg from PATH (the sys-apps/ripgrep dependency).
	args+=( --skip-ripgrep )
	use webui || args+=( --skip-web-ui )
	cd packages/cli || die
	bun run script/build.ts "${args[@]}" || die "bun build failed"
}

src_install() {
	dobin packages/cli/dist/cli-linux-x64/bin/opencode
	dobin packages/process-daemon/target/release/opencode-pty

	if use desktop; then
		dobin packages/desktop/target/release/opencode-desktop
		local size
		for size in 16 22 24 32 48 64 128 256; do
			newicon -s ${size} packages/desktop/apps/desktop/assets/icon/linux/${size}.png opencode-desktop.png
		done
		make_desktop_entry /usr/bin/opencode-desktop "OpenCode Desktop" opencode-desktop "Development;IDE;"
	fi
}

pkg_postinst() {
	einfo "The 2.x CLI now installs as opencode, previously opencode2."
	einfo "The 1.x slot installs its CLI as opencode1."
}
