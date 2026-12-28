# bennu —— Rust + Iced 编写的多栏文件管理器（上游 nsjsv/Bennu）
#
# 上游同时发布 .deb / .rpm / .tar.xz，这里取官方 .deb：它在 ubuntu:24.04 容器里
# 构建（glibc 2.39），比 Arch 容器构建的 tar.xz 更保守；源码构建要完整 Rust + Iced
# 工具链，升级代价高。
#
# 安装布局不能压平：主程序按 current_exe 的前缀查找
# `lib/bennu/{bennu-searchd,bennu-decoder,bennu-confine}`，所以辅助程序必须留在
# `$out/lib/bennu`。wrapProgram 只改文件名不改目录，查找不受影响。
#
# `bennu-decoder` 链接 libjpeg-turbo 的旧 ABI `libjpeg.so.8`；当前 nixpkgs 只提供
# libjpeg.so.62，故用 `libjpeg8`（同一包的 .8 ABI 变体）。
#
# MTP 传输 shim：Bennu 复制完成后用 `filetime::set_file_times` 恢复时间戳，
# `utimensat` 失败即报 `FileError::PreserveTimes` 并中止操作，而 GVfs 的 MTP
# FUSE 挂载对 `utimensat` 返回 ENOTSUP（`touch`/`cp -p` 同样失败）。构建时编译
# `utimens-shim.c`，通过 wrapper 的 `LD_PRELOAD` 仅对 `/gvfs/mtp:host=` 路径把
# ENOTSUP/ENOSYS 视为成功；见 docs/quirks.md。
#
# 升级步骤：
#   1. 改 tag / version（deb 文件名里的 `-1` 是 Debian revision，若上游变了同步改 URL）；
#   2. nix store prefetch-file --json --hash-type sha256 \
#        https://github.com/nsjsv/Bennu/releases/download/<tag>/bennu_<version>-1_amd64.deb
#   3. 用 GitHub Release 资产的 sha256 摘要核对（与 prefetch 结果一致再写入）。
#
# 运行时说明：
#   - 索引搜索是 opt-in，上游预编译包也不自动启用：
#     systemctl --user enable --now bennu-search.service
#   - 接管系统文件选择窗口：在 ~/.config/xdg-desktop-portal/portals.conf 里为
#     org.freedesktop.impl.portal.FileChooser 选 bennu。bennu.portal 没写 UseIn=，
#     不选就不生效；改完须重启 xdg-desktop-portal。
#   - 预览所需的外部工具（poppler、ffmpeg、7zip、LibreOffice、git、gvfs、udisks2）
#     不随包安装，需要时自行加入系统环境。
#   - 数据目录：配置 ~/.config/bennu/config.toml，数据 ~/.local/share/bennu/
#     （state.sqlite 存标签/会话，localsend-identity.pem 用于 LocalSend）。
#   - 排查：报 cannot open shared object 时把对应 nixpkgs 包加进 libraries
#     （同一列表用于 autoPatchelfHook 与 RUNPATH）；白屏/建不出渲染上下文先确认
#     Vulkan ICD 可用，必要时把 mesa 加进 runtimeLibraries 走 EGL/GLES 回退。
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  perl,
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
  tag = "v0.6.2";
  version = "0.6.2";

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
    hash = "sha256-kgv9eBM6cAPkT4EgMhq3ZH2eqjMx5zvvOcFslMxIrXs=";
  };

  # 没有源码可解包，deb 在 buildPhase 里展开。
  dontUnpack = true;

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
    makeWrapper
    perl
  ];
  buildInputs = libraries;

  appendRunpaths = lib.makeLibraryPath runtimeLibraries;

  buildPhase = ''
    runHook preBuild
    mkdir -p extracted
    dpkg-deb -x $src extracted
    $CC -shared -fPIC -O2 -Wall -Wextra -o libbennu-mtp-utimens.so ${./utimens-shim.c}
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    # 保留上游的 /usr 布局，只把前缀换成 $out。
    mkdir -p $out
    cp -r extracted/usr/. $out/
    install -Dm755 libbennu-mtp-utimens.so $out/lib/libbennu-mtp-utimens.so

    # 窗口最小化图标（lucide minus，M5 12h14）在 12 逻辑像素图标、1.5× 缩放下
    # 水平线落在半像素边界，抗锯齿后被摊到两行，显得比方框/叉浅。等长把 y=12
    # 改成 y=11，让线落在整像素行上；未恰好命中一处即失败，避免升级后静默失效。
    # 见 docs/quirks.md。
    # 上游修复 PR：https://github.com/nsjsv/Bennu/pull/62
    # 盯住它：合并后等上游发新版（stable 0.6.x 或 0.7+），升级 Bennu 后即可删掉
    # 这段替换（以及 nativeBuildInputs 里的 perl）和 docs/quirks.md 的对应条目。
    for bin in $out/bin/bennu $out/bin/bennu-portal; do
      chmod u+w "$bin"
      perl -0777 -pi -e '$n = s{<path d="M5 12h14"/></svg>}{<path d="M5 11h14"/></svg>}g; die "minimize icon pattern not found exactly once in $ARGV\n" unless $n == 1;' "$bin"
      chmod 555 "$bin"
    done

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
  # runtimeTools 装的是可执行文件（notify-send / secret-tool / wl-copy / xdg-open），
  # 必须用 makeBinPath 指向各包的 bin 输出：makeLibraryPath 给的是 lib 目录，
  # 里面没有这些命令，应用会找不到它们（上游 packaging/nix/package.nix 同）。
  postFixup = ''
    wrapProgram $out/bin/bennu \
      --suffix PATH : ${lib.makeBinPath runtimeTools} \
      --prefix LD_PRELOAD : $out/lib/libbennu-mtp-utimens.so
    wrapProgram $out/bin/bennu-portal \
      --suffix PATH : ${lib.makeBinPath runtimeTools}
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
