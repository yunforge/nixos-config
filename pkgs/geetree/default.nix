# geetree —— 面向超大仓库的专业 Git 客户端（上游 cmzy/geetree）
#
# 上游闭源、只发预编译 deb（没有源码），故这里取官方 deb 重新打包。
# GPUI（Rust + Zed UI 栈）的 DT_NEEDED 很少，Wayland / X11 / EGL / Vulkan
# 加载器都是运行时 dlopen，autoPatchelfHook 发现不了，因此把整套库目录
# 追加进 RUNPATH。
#
# 两个二进制必须同目录：GUI 会以同级路径调用 `geetree-proxy`
# （askpass / 凭据助手）。
#
# 升级步骤：
#   1. 改 tag / version；
#   2. nix store prefetch-file --json --hash-type sha256 \
#        https://github.com/cmzy/geetree/releases/download/<tag>/GeeTree_amd64.deb
#   3. 用上游 SHA256SUMS 交叉核对（updateScript 里也是这么做的）。
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  dbus,
  fontconfig,
  freetype,
  libGL,
  libglvnd,
  libdrm,
  libgbm,
  libxkbcommon,
  openssl,
  sqlite,
  vulkan-headers,
  vulkan-loader,
  wayland,
  wayland-protocols,
  xkeyboard-config,
  libx11,
  libxcb,
  libxcb-cursor,
  libxcb-errors,
  libxcb-image,
  libxcb-keysyms,
  libxcb-render-util,
  libxcb-util,
  libxcb-wm,
  libxcursor,
  libxext,
  libxfixes,
  libxi,
  libxinerama,
  libxrandr,
  libxrender,
  zstd,
}:
let
  tag = "v0.8.3";
  version = "0.8.3";

  libraries = [
    dbus
    fontconfig
    freetype
    libGL
    libglvnd
    libdrm
    libgbm
    libxkbcommon
    openssl
    sqlite
    vulkan-headers
    vulkan-loader
    wayland
    wayland-protocols
    xkeyboard-config
    libx11
    libxcb
    libxcb-cursor
    libxcb-errors
    libxcb-image
    libxcb-keysyms
    libxcb-render-util
    libxcb-util
    libxcb-wm
    libxcursor
    libxext
    libxfixes
    libxi
    libxinerama
    libxrandr
    libxrender
    zstd
  ];
in
stdenv.mkDerivation {
  pname = "geetree";
  inherit version;

  src = fetchurl {
    url = "https://github.com/cmzy/geetree/releases/download/${tag}/GeeTree_amd64.deb";
    hash = "sha256-EPBe+Dxc8Yi2IYovW3yLT3hS3Dur7s8PusZdW37VOec=";
  };

  # 没有源码可解包，deb 在 buildPhase 里展开。
  dontUnpack = true;

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
  ];
  buildInputs = libraries;

  # dlopen 的库不在 DT_NEEDED 里，autoPatchelfHook 找不到，手动追加 RUNPATH。
  appendRunpaths = lib.makeLibraryPath libraries;

  buildPhase = ''
    runHook preBuild
    mkdir -p extracted
    dpkg-deb -x $src extracted
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 extracted/usr/bin/geetree $out/bin/geetree
    install -Dm755 extracted/usr/bin/geetree-proxy $out/bin/geetree-proxy

    install -Dm644 extracted/usr/share/applications/geetree.desktop \
      $out/share/applications/geetree.desktop

    for size in 32 128 256 512; do
      install -Dm644 "extracted/usr/share/icons/hicolor/''${size}x''${size}/apps/geetree.png" \
        "$out/share/icons/hicolor/''${size}x''${size}/apps/geetree.png"
    done

    runHook postInstall
  '';

  meta = with lib; {
    description = "Professional Git client for very large repositories";
    homepage = "https://geetree.app";
    # 上游闭源，未发布 OSS 许可证。
    license = licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "geetree";
  };
}
