# tty7 —— 带持久会话与 agent 支持的终端工作台（上游 l0ng-ai/tty7）
#
# 上游同时提供源码与预编译的 Linux 产物。这里取预编译包：GUI 用 GPUI
# （Rust + Zed UI 栈），静态链接的 `tty7-server` 是 CLI 客户端共用的服务端，
# 官方已按 musl 构建好；源码构建会引入整套 Rust 工具链与 vendor 哈希，
# 对维护没有收益。
#
# 版本/哈希由上游 nightly.json 与 release 资产决定，升级步骤见
# docs/packages.md（本仓库维护版）。
#
# 注意：`completions/*.json` 由二进制按相对可执行文件的位置加载，必须和
# `tty7-app` 同目录；`tty7-server` 也要在 PATH 里，CLI 客户端才连得上。
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  dbus,
  fontconfig,
  freetype,
  krb5,
  libGL,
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
  channel = "nightly";
  tag = "nightly";
  version = "26.10.1-nightly.202611202336";

  base = "https://github.com/l0ng-ai/tty7/releases/download/${tag}";

  appSrc = fetchurl {
    url = "${base}/tty7-${version}-linux-x86_64.tar.gz";
    hash = "sha256-m2/ehxwyhL8wV38QJBuIDv4mMZYTGqaT4R1XdyitH4U=";
  };

  serverSrc = fetchurl {
    url = "${base}/tty7-server-linux-x86_64-musl";
    hash = "sha256-56M63omHt48rcFG6WSjZnY8ioOY4EIYbvDteOd5xp2M=";
  };

  libraries = [
    dbus
    fontconfig
    freetype
    krb5
    libGL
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
  pname = "tty7";
  inherit version;

  src = appSrc;

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = libraries;

  # gpui 用 dlopen 取 Wayland 客户端与 Vulkan 加载器，它们不在 DT_NEEDED 里，
  # 所以显式把整套库目录追加进 RUNPATH。
  appendRunpaths = lib.makeLibraryPath libraries;

  installPhase = ''
    runHook preInstall

    install -Dm755 tty7-app $out/bin/tty7-app
    install -Dm755 tty7 $out/bin/tty7

    # 由 tty7-app 在运行时按可执行文件相对路径加载。
    install -d $out/bin/completions
    install -m644 completions/*.json $out/bin/completions/

    install -Dm755 ${serverSrc} $out/bin/tty7-server

    install -Dm644 ${./tty7.desktop} $out/share/applications/tty7.desktop
    # KDE 只扫描标准 hicolor 尺寸，1024x1024 以下的图标不可见。
    install -Dm644 ${./app-icon.png} $out/share/icons/hicolor/512x512/apps/tty7.png

    runHook postInstall
  '';

  meta = with lib; {
    description = "Terminal workbench with persistent sessions and agent support";
    homepage = "https://github.com/l0ng-ai/tty7";
    license = licenses.asl20;
    platforms = [ "x86_64-linux" ];
    mainProgram = "tty7-app";
  };
}
