# bennu —— Rust + Iced 编写的多栏文件管理器（上游 nsjsv/Bennu）
#
# 上游同时发布 .deb / .rpm / .tar.xz，三者的文件列表由同一个
# packaging/common/install-payload.sh 生成。这里取官方 .deb：它在 ubuntu:24.04
# 容器里构建（glibc 2.39），比 Arch 容器构建的 tar.xz 更保守。源码构建要完整
# Rust + Iced 工具链，升级代价高，预编译包已覆盖同样的文件。
#
# 安装布局不能压平：主程序按 current_exe 的前缀查找
# `lib/bennu/{bennu-searchd,bennu-decoder,bennu-confine}`，所以辅助程序必须留在
# `$out/lib/bennu`。wrapProgram 只改文件名不改目录，查找不受影响。
#
# `bennu-decoder` 链接 libjpeg-turbo 的旧 ABI `libjpeg.so.8`；当前 nixpkgs 的
# libjpeg_turbo 只提供 libjpeg.so.62，故用 `libjpeg8`（同一包的 .8 ABI 变体）。
#
# 升级步骤：
#   1. 改 tag / version（deb 文件名里的 `-1` 是 Debian revision，若上游变了同步改 URL）；
#   2. nix store prefetch-file --json --hash-type sha256 \
#        https://github.com/nsjsv/Bennu/releases/download/<tag>/bennu_<version>-1_amd64.deb
#   3. 用 GitHub Release 资产的 sha256 摘要核对（与 prefetch 结果一致再写入）。
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  acl,
  alsa-lib,
  dav1d,
  fontconfig,
  glib,
  libjpeg8,
  libnotify,
  libsecret,
  libX11,
  libxcb,
  libXcursor,
  libXi,
  libXrandr,
  libxkbcommon,
  libGL,
  vulkan-loader,
  wayland,
  wl-clipboard,
  xdg-utils,
}:
let
  tag = "v0.6.1";
  version = "0.6.1";

  # DT_NEEDED 能解析到的库；autoPatchelfHook 用它们改 RPATH。
  libraries = [
    acl
    alsa-lib
    dav1d
    fontconfig
    glib
    libjpeg8
    libnotify
    libsecret
    libX11
    libxcb
    libXcursor
    libXi
    libXrandr
    libxkbcommon
    libGL
    stdenv.cc.cc.lib
    vulkan-loader
    wayland
  ];

  # winit/wgpu 在运行时用 dlopen 打开，不在 DT_NEEDED 里，需显式追加 RUNPATH。
  runtimeLibraries = [
    libGL
    libxkbcommon
    vulkan-loader
    wayland
    libX11
    libxcb
    libXcursor
    libXi
    libXrandr
  ];

  # 应用会按 PATH 调用的外部命令。7z、ffmpeg、poppler、LibreOffice、git、gvfs、
  # udisks2 等属于可选预览/集成能力，由用户自行加入系统环境。
  runtimeTools = [
    fontconfig
    glib
    libnotify
    libsecret
    wl-clipboard
    xdg-utils
  ];
in
stdenv.mkDerivation {
  pname = "bennu";
  inherit version;

  src = fetchurl {
    url = "https://github.com/nsjsv/Bennu/releases/download/${tag}/bennu_${version}-1_amd64.deb";
    hash = "sha256-s+JGGF9P6lcCZAxYz2+CK/vz7HFaJiMY01dsacL/XpM=";
  };

  # 没有源码可解包，deb 在 buildPhase 里展开。
  dontUnpack = true;

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
    makeWrapper
  ];
  buildInputs = libraries;

  appendRunpaths = lib.makeLibraryPath runtimeLibraries;

  buildPhase = ''
    runHook preBuild
    mkdir -p extracted
    dpkg-deb -x $src extracted
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    # 保留上游的 /usr 布局，只把前缀换成 $out。
    mkdir -p $out
    cp -r extracted/usr/. $out/

    # D-Bus 与 systemd 单元里写死了 /usr 路径，改成 store 路径；残留即失败。
    substituteInPlace $out/share/dbus-1/services/io.github.nsjsv.Bennu.service \
      --replace-fail /usr/bin/bennu $out/bin/bennu
    substituteInPlace \
      $out/share/dbus-1/services/org.freedesktop.impl.portal.desktop.bennu.service \
      $out/lib/systemd/user/bennu-portal.service \
      --replace-fail /usr/bin/bennu-portal $out/bin/bennu-portal
    substituteInPlace $out/lib/systemd/user/bennu-search.service \
      --replace-fail /usr/lib/bennu/bennu-searchd $out/lib/bennu/bennu-searchd

    if grep -rn /usr/ $out/share/dbus-1 $out/lib/systemd; then
      echo "service files still point into /usr" >&2
      exit 1
    fi

    runHook postInstall
  '';

  # 用 PATH 而非 LD_LIBRARY_PATH，避免把库路径泄漏给 Bennu 启动的外部程序。
  postFixup = ''
    for program in bennu bennu-portal; do
      wrapProgram $out/bin/$program \
        --suffix PATH : ${lib.makeLibraryPath runtimeTools}
    done
  '';

  meta = with lib; {
    description = "Multi-column file manager for Linux written in Rust";
    homepage = "https://github.com/nsjsv/Bennu";
    license = with licenses; [
      gpl3Plus
      mit
      isc
    ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "bennu";
  };
}
