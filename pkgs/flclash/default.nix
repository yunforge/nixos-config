# flclash —— 基于 ClashMeta 的多平台代理客户端（上游 concord-net/FlClash）
#
# nixpkgs 已移除 flclash 并留下 throw，本仓库的 nixpkgs 跟 master，故自维护。
# 上游每个版本发预编译 deb 与 SHA256SUMS，这里只取 Linux 的两个 deb，升级只改
# 版本 + 两个哈希。
#
# 目录布局不能改：上游 lib/common/path.dart 用
#   dirname(Platform.resolvedExecutable) 拼出 FlClashCore 与 FlClashHelperService，
# 即 GUI 与 core 必须在同一目录，且 lib/、data/ 相对该目录（二进制的 RUNPATH 是
# $ORIGIN/lib）。故整包放 $out/libexec/flclash/，$out/bin/FlClash 是 wrapper：
# wrapper 里的 exec 换掉进程映像，/proc/self/exe 于是指向真 ELF，Dart 的
# Platform.resolvedExecutable 才对。若入口直接是软链或解释器，resolvedExecutable
# 会落到它身上，core 就找不到了。
#
# 已知限制（详见 docs/quirks.md）：
#   - TUN 模式依赖 FlClashHelperService 提权（上游 Linux 包装给 setuid root），
#     Nix store 不允许 setuid，故只有「系统代理」模式可用。本仓库客户机的透明
#     转发走 redsocks + mihomo，不依赖 TUN，不受影响。
#   - FlClash 的 mixed-port 是 7897、DNS 监听 0.0.0.0:1053，与仓库 proxy*.nix
#     的默认值一致，不要改动这两个端口。
#
# 升级步骤：
#   1. 改 version；
#   2. 取上游 SHA256SUMS（<release>/SHA256SUMS）里对应 deb 的十六进制哈希，转 SRI：
#      nix hash convert --hash-algo sha256 --to sri <hex>
{
  lib,
  stdenvNoCC,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  atk,
  cairo,
  fontconfig,
  glib,
  gtk3,
  libX11,
  libayatana-appindicator,
  libepoxy,
  pango,
}:
let
  version = "0.9.5";

  # 上游每个版本只发这两个平台的 deb，资产名见 release 页
  sources = (import ../lib).linuxReleaseSources {
    amd64 = "sha256-Ng/ujhLTQ00Znnc/o0lNBkaVu7a2bz0QvsUDAXMj/9g=";
    arm64 = "sha256-292D2F0VDUT77Yzh65RumXTctdC4Tq061P5hZG3Dsw8=";
  };

  source =
    sources.${stdenvNoCC.hostPlatform.system} or (throw ''
      flclash: 上游未发布 ${stdenvNoCC.hostPlatform.system} 的预编译包
      可用平台：linux-x86_64 / linux-aarch64
      见 https://github.com/concord-net/FlClash/releases
    '');
in
stdenvNoCC.mkDerivation {
  pname = "flclash";
  version = version;

  src = fetchurl {
    url = "https://github.com/concord-net/FlClash/releases/download/v${version}/FlClash-${version}-linux-${source.asset}.deb";
    hash = source.hash;
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    copyDesktopItems
    makeWrapper
  ];

  # bundle 里直接链接的库（DT_NEEDED），其余靠 autoPatchelf 沿 RUNPATH 递归找
  buildInputs = [
    atk
    cairo
    fontconfig
    glib
    gtk3
    libX11
    libayatana-appindicator
    libepoxy
    pango
  ];

  # 预编译产物：不 configure / 不 build。strip 对 Flutter 的 AOT 快照
  #（libapp.so）没有收益，还会毁掉上游的构建信息。
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  # 上游二进制靠 $ORIGIN/lib 找 Flutter 引擎与插件 .so。nixpkgs 的 autoPatchelf
  # 默认把 RUNPATH 换成绝对 store 路径，那样 $ORIGIN/lib 就没了；--preserve-origin
  # 保留 $ORIGIN 条目（nixpkgs 自己的 pkgs/test/auto-patchelf-hook-preserve-origin
  # 就是这个用例）。
  autoPatchelfFlags = [
    "--preserve-origin"
  ];

  # libdartjni.so 是 JVM 互操作用的（Android 侧），FlClash 走不通它，
  # 且上游没发 JVM。它 NEEDED 的 libjvm.so 找不到，属预期。
  autoPatchelfIgnoreMissingDeps = [
    "libjvm.so"
  ];

  installPhase = ''
    runHook preInstall

    # 解包用 dpkg-deb --fsys-tarfile | tar，而不是 dpkg-deb -x：后者遇到带
    # setuid 位的文件会直接报错（上游哪天给 FlClashHelperService 加 setuid
    # 就炸），--fsys-tarfile 只吐 tar 流，setuid 位由 tar 自己处理。
    # （nixpkgs 的 dpkg 包自带 unpack setup hook，也是这么解的。）
    mkdir -p deb $out/libexec/flclash
    dpkg-deb --fsys-tarfile $src | tar --extract --directory=deb

    cp -r deb/opt/FlClash/. $out/libexec/flclash/

    install -Dm644 deb/usr/share/icons/hicolor/256x256/apps/FlClash.png \
      $out/share/icons/hicolor/256x256/apps/flclash.png

    # wrapper 要在 fixup 阶段之前建好：fixup 的 patchShebangs 会把它的 #! 换成
    # store 里的 bash。wrapper 里的 exec 会换掉进程映像，/proc/self/exe 于是
    # 指向真 ELF，Dart 的 Platform.resolvedExecutable 才对——软链会指错，
    # core 就找不到了（见文件头）。
    makeWrapper $out/libexec/flclash/FlClash $out/bin/FlClash \
      --prefix LD_LIBRARY_PATH : $out/libexec/flclash/lib

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "flclash";
      exec = "FlClash %U";
      icon = "flclash";
      desktopName = "FlClash";
      genericName = "FlClash";
      comment = "Proxy client based on ClashMeta";
      categories = [ "Network" ];
      keywords = [
        "FlClash"
        "Clash"
        "ClashMeta"
        "Proxy"
      ];
      mimeTypes = [
        "x-scheme-handler/clash"
        "x-scheme-handler/clashmeta"
        "x-scheme-handler/flclash"
      ];
      startupNotify = true;
      startupWMClass = "com.follow.clash";
    })
  ];

  meta = {
    description = "Proxy client based on ClashMeta, simple and easy to use";
    homepage = "https://github.com/concord-net/FlClash";
    changelog = "https://github.com/concord-net/FlClash/releases/tag/v${version}";
    license = lib.licenses.gpl3Plus;
    mainProgram = "FlClash";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
