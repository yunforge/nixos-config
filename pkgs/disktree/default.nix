# disktree —— 磁盘占用树状图（上游 tobi/disktree）
#
# 为什么自己打包：nixpkgs master 仍停在 0.11.0，上游已发布 1.5.0。本仓库跟
# nixpkgs master，若不覆盖就只能用旧版；这里从上游 tag 源码构建。
#
# GPUI 在编译期链接 fontconfig / freetype / X11 / Wayland / Vulkan 加载器；
# 运行时同样需要这些库（Vulkan 与 Wayland 客户端是 dlopen），故 buildInputs
# 与 RUNPATH 都要给全。
#
# 版本升级：改 version / rev，按报错重算 cargoHash：
#   nix build --no-link .#disktree   # 用 lib.fakeHash 先跑一次，报告里给出 got:
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  desktop-file-utils,
  makeBinaryWrapper,
  gitMinimal,
  fontconfig,
  freetype,
  libGL,
  libxkbcommon,
  wayland,
  libx11,
  libxcb,
  libxcb-util,
  libxcb-keysyms,
  libxcb-wm,
  libxcb-image,
  libxcb-render-util,
  libxcb-cursor,
  vulkan-loader,
  alsa-lib,
  openssl,
  zstd,
}:
let
  version = "1.5.0";
in
rustPlatform.buildRustPackage {
  pname = "disktree";
  inherit version;

  src = fetchFromGitHub {
    owner = "tobi";
    repo = "disktree";
    tag = "v${version}";
    hash = "sha256-9nwtw2Nho8PbSnClO/FHfRk1KrZq9NWU31pOVBefzxE=";
  };

  cargoHash = "sha256-DtF6JpdkwyqvsnC8WDapMjzRYKlKixr89SFhchnNKe0=";

  nativeBuildInputs = [
    pkg-config
    desktop-file-utils
    makeBinaryWrapper
  ];

  buildInputs = [
    fontconfig
    freetype
    libGL
    libxkbcommon
    wayland
    libx11
    libxcb
    libxcb-util
    libxcb-keysyms
    libxcb-wm
    libxcb-image
    libxcb-render-util
    libxcb-cursor
    vulkan-loader
    alsa-lib
    openssl
    zstd
  ];

  # 上游的窗口测试会真的画一帧，构建沙箱里没有合成器；与本地用户级构建一致，
  # 关闭测试（`cargo test` 仍可在开发 shell 里跑）。
  doCheck = false;

  postInstall = ''
    # 工作区里的 xtask 是开发工具，不进用户 profile。
    rm -f $out/bin/xtask

    install -Dm644 assets/disktree.svg \
      $out/share/icons/hicolor/scalable/apps/disktree.svg

    mkdir -p $out/share/applications
    substitute packaging/disktree.desktop.in \
      $out/share/applications/disktree.desktop \
      --replace-fail "@BINDIR@" "$out/bin" \
      --replace-fail "@VERSION@" "${version}"
    desktop-file-validate $out/share/applications/disktree.desktop
  '';

  # GPUI 运行时用 dlopen 加载 libwayland-client / libvulkan / libGL；这些库
  # 不在 DT_NEEDED 里，stdenv 的 fixup 不会写进 RUNPATH，启动会报
  # `NoWaylandLib`（nixpkgs 0.11.0 的打包也做了同样的补丁）。
  postFixup = ''
    patchelf "$out/bin/disktree" --add-rpath ${
      lib.makeLibraryPath [
        libGL
        vulkan-loader
        wayland
      ]
    }
    wrapProgram "$out/bin/disktree" --prefix PATH : ${lib.makeBinPath [ gitMinimal ]}
  '';

  meta = with lib; {
    description = "GPUI treemap explorer for disk usage";
    homepage = "https://github.com/tobi/disktree";
    license = licenses.mit;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "disktree";
  };
}
