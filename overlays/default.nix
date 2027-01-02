# 自定义包 overlay —— pkgs/ 下自维护包的单一注入点
#
# 消费方：modules/shared/nix.nix（系统级）、flake.nix（overlays.default / packages.*）。
# 打包理由与升级步骤见 pkgs/<名字>/ 与 docs/packages.md。
#
# windows-vm-media 需按 flake.lock 的 winapps rev 抓取 oem 脚本，
# overlay 拿不到 flake inputs，故由调用方注入。
{ inputs }:
final: prev:
{
  # Bibata 光标补 36px 档位（KDE 1.5× 缩放下 24 逻辑像素 = 36 物理）。
  # 上游 x11_sizes 没有 36，Xcursor 会吸附到 32px；从 256px 母版重采样。
  bibata-cursors = prev.bibata-cursors.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      for f in configs/normal/x.build.toml configs/right/x.build.toml; do
        sed -i 's/x11_sizes = \[16, 20, 22, 24, 28, 32, 40, 48, 56, 64, 72, 80, 88, 96\]/x11_sizes = [16, 20, 22, 24, 28, 32, 36, 40, 48, 56, 64, 72, 80, 88, 96]/' "$f"
      done
    '';
  });

  # fcitx5：候选窗面板尺寸对齐补丁（sizeHint() 宽高向上对齐到 4 逻辑像素）。
  fcitx5 = prev.fcitx5.overrideAttrs (
    _: previousAttrs: {
      patches = (previousAttrs.patches or [ ]) ++ [ ../pkgs/fcitx5/nine-slice-align.patch ];
    }
  );

  # WhiteSur 图标主题的 preferences-system.svg 引用不存在的
  # radialGradient2005（上游 minify 后无对应定义）；只改单一源码文件，
  # 用 none 去掉该无效填充，不凭空补造颜色，保留其余变体与图标缓存。
  whitesur-icon-theme = prev.whitesur-icon-theme.overrideAttrs (previous: {
    postPatch = (previous.postPatch or "") + ''
      substituteInPlace src/apps/scalable/preferences-system.svg \
        --replace-fail 'fill="url(#radialGradient2005)"' 'fill="none"'
    '';
  });

  # WhiteSur-kde：换用含 Plasma 6 注销界面的源码快照。
  whitesur-kde = prev.callPackage ../pkgs/whitesur-kde {
    whitesur-kde = prev.whitesur-kde;
  };

  # WhiteSur 的 Plasma 启动画面与 SDDM 登录主题
  # （后者补 Plasma 6.8 移除的 VirtualKeyboardLoader）。
  whitesur-plasma-splash = prev.callPackage ../pkgs/whitesur-plasma-splash {
    whitesur-kde = final.whitesur-kde;
  };
  whitesur-sddm-theme = prev.callPackage ../pkgs/whitesur-sddm-theme {
    whitesur-kde = final.whitesur-kde;
  };

  # mcpp-m：C++23 模块优先的构建工具；名字避开 nixpkgs 同名的 C 预处理器。
  mcpp-m = prev.callPackage ../pkgs/mcpp-m { };

  # pingfang-sc：苹方简体（unfree，自用；所有 Linux 主机的界面主字体）。
  pingfang-sc = prev.callPackage ../pkgs/pingfang-sc { };

  # magpie：AI agent 统一模型选择器；GUI 版给桌面，magpie-cli 给无图形会话主机。
  magpie = prev.callPackage ../pkgs/magpie { };
  magpie-cli = prev.callPackage ../pkgs/magpie { gui = false; };

  # dalibre：calibre 书库管理器；Glance 预览依赖的 WebKitGTK 4.0 已移除，功能不可用。
  dalibre = prev.callPackage ../pkgs/dalibre { };

  # misterdownloadmanager：下载管理器；四个可执行文件须同在 $out/bin。
  misterdownloadmanager = prev.callPackage ../pkgs/misterdownloadmanager { };

  # pulse：系统活动监视器；WebKitGTK 4.1 仅用于内嵌说明页。
  pulse = prev.callPackage ../pkgs/pulse { };

  # brave：nixpkgs 已改为硬 throw；字体桥接经同一 overlay 的 pingfang-sc，
  # 必须用 final 取。
  brave = final.callPackage ../pkgs/brave { };

  # folo：AI RSS 阅读器，从 yunforge/Folo fork 的 feat/local-magpie 分支源码构建。
  folo = prev.callPackage ../pkgs/folo { };

  # geetree：闭源 GPUI Git 客户端，官方只发 deb。
  geetree = prev.callPackage ../pkgs/geetree { };

  # giligili：第三方哔哩哔哩客户端（GPUI），官方 Linux 只发 AppImage。
  giligili = prev.callPackage ../pkgs/giligili { };

  # bennu：Rust + Iced 文件管理器，官方只发预编译包。
  bennu = prev.callPackage ../pkgs/bennu { };

  # winc：原生 Rust 代码编辑器，官方只发 deb。
  winc = prev.callPackage ../pkgs/winc { };

  # rscode：Rust 重写的 VS Code（GPUI），上游只发预编译 tarball。
  rscode = prev.callPackage ../pkgs/rscode { };

  # godwit：AI 邮件客户端，官方只发 deb。
  godwit = prev.callPackage ../pkgs/godwit { };

  # tty7：终端工作台，取官方预编译产物。
  tty7 = prev.callPackage ../pkgs/tty7 { };

  # transel：划词翻译 / 截图 OCR，源码构建以支持 Niri 快捷键。
  transel = prev.callPackage ../pkgs/transel { };

  # disktree：磁盘占用树状图，用上游源码构建覆盖 nixpkgs 的版本。
  disktree = prev.callPackage ../pkgs/disktree { };

  # flclash：nixpkgs 已移除并留下 throw，自维护官方预编译 deb。
  flclash = prev.callPackage ../pkgs/flclash { };

  # Windows 客户机装机介质（virtio-win ISO + WinApps oem 脚本）。
  # winappsRev 取自 flake.lock，升级输入后 oem 脚本哈希失配会显式报错。
  windows-vm-media = prev.callPackage ../pkgs/windows-vm-media {
    winappsRev = inputs.winapps.rev;
  };
}

# Linux 专属：Moonlight「只在视频区域抓键盘」补丁变体。
# 上游在绝对鼠标模式下鼠标位于窗口内即抓系统键（含 letterbox 黑边）；
# 补丁把抓取限制在视频区域（见 pkgs/moonlight-qt/video-keyboard.patch）。
// prev.lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {

  # libappindicator-gtk2：Electron 1.8.6 的 SNI 托盘菜单需要 GTK2 SONAME
  # 的 libappindicator；见 pkgs/libappindicator-gtk2/default.nix。
  libappindicator-gtk2 = prev.callPackage ../pkgs/libappindicator-gtk2 { };

  # xunlei-uos：Linux 托盘的 Electron 1.8.6 不支持 right-click/popUpContextMenu，
  # 改为原生 setContextMenu 菜单并接入 Plasma SNI；见 pkgs/xunlei-uos/default.nix。
  xunlei-uos = final.callPackage ../pkgs/xunlei-uos { };

  # pname 只影响 store 路径；postPatch 只改 QSettings 默认值，不写用户配置。
  moonlight-qt-video-input = prev.moonlight-qt.overrideAttrs (previous: {
    pname = "moonlight-qt-video-input";
    patches = (previous.patches or [ ]) ++ [ ../pkgs/moonlight-qt/video-keyboard.patch ];
    postPatch = (previous.postPatch or "") + ''
      substituteInPlace app/settings/streamingpreferences.cpp \
        --replace-fail 'settings.value(SER_ABSMOUSEMODE, false)' 'settings.value(SER_ABSMOUSEMODE, true)' \
        --replace-fail 'static_cast<int>(CaptureSysKeysMode::CSK_OFF)' 'static_cast<int>(CaptureSysKeysMode::CSK_ALWAYS)' \
        --replace-fail 'settings.value(SER_WIDTH, 1920)' 'settings.value(SER_WIDTH, 3840)' \
        --replace-fail 'settings.value(SER_HEIGHT, 1080)' 'settings.value(SER_HEIGHT, 2160)' \
        --replace-fail 'getDefaultBitrate(width, height, fps, enableYUV444)' '80000' \
        --replace-fail 'settings.value(SER_FULLSCREEN, true)' 'settings.value(SER_FULLSCREEN, false)'
    '';
  });
}
