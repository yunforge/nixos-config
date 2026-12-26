# Ghostty 终端配置
#
# 跨平台共享边界：这是用户配置层。
#   Linux：程序由 HM 的 programs.ghostty 安装
#   macOS：程序由 modules/darwin/gui.nix 的 Homebrew cask 安装，本模块只生成配置。
#
# 主题固定 Catppuccin Frappe；Noctalia 模板为空，终端配色只由这里决定。
# 运行中的窗口不重读配置，改完按 ctrl+shift+, 或新开窗口。
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.myHome.gui.apps.ghostty;
  guiCfg = config.myHome.gui;

  # 仅 KDE 会话换成 GTK 暗色客户端标题栏（WhiteSur-opaque 窗饰 SVG 写死白色），
  # 并保留一行 CSS 维持直角（GTK4 也会加载全局 square-corners.css）。其他会话不注入。
  kdeSquareCorners = pkgs.writeText "ghostty-kde-square-corners.css" ''
    window.background.csd { border-radius: 0; }
  '';

  ghosttyKdeDark = pkgs.symlinkJoin {
    pname = "${pkgs.ghostty.pname}-kde-dark";
    inherit (pkgs.ghostty) version meta;
    paths = [ pkgs.ghostty ];
    postBuild = ''
      rm -f "$out/bin/ghostty"
      install -m755 ${wrapperScript} "$out/bin/ghostty"

      # D-Bus 与 systemd 服务文件里是原包的绝对路径，改为指向包装器入口。
      for rel in \
        share/dbus-1/services/com.mitchellh.ghostty.service \
        share/systemd/user/app-com.mitchellh.ghostty.service; do
        rm -f "$out/$rel"
        substitute "${pkgs.ghostty}/$rel" "$out/$rel" \
          --replace-fail "${pkgs.ghostty}/bin/ghostty" "$out/bin/ghostty"
      done
    '';
  };

  wrapperScript = pkgs.writeShellScript "ghostty-kde-dark-wrapper" ''
    case ":''${XDG_CURRENT_DESKTOP:-}:" in
      *:KDE:*) ;;
      *) exec ${lib.getExe pkgs.ghostty} "$@" ;;
    esac

    for arg in "$@"; do
      case "$arg" in
        +* | --help | --version) exec ${lib.getExe pkgs.ghostty} "$@" ;;
        -e | --) break ;;
      esac
    done

    set -- \
      --window-decoration=client \
      --gtk-titlebar=true \
      --window-theme=dark \
      --gtk-custom-css=${kdeSquareCorners} \
      "$@"
    exec ${lib.getExe pkgs.ghostty} "$@"
  '';
in
{
  options.myHome.gui.apps.ghostty.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "启用 Ghostty 终端配置（程序本体在 macOS 走 Homebrew cask）";
  };

  config = lib.mkIf (cfg.enable && guiCfg.enable) {
    programs.ghostty = {
      enable = true;
      # nixpkgs 的 ghostty 仅支持 Linux（meta.platforms 全是 linux）。
      # macOS 上程序由 modules/darwin/gui.nix 的 Homebrew cask 安装，
      # package = null 让本模块只生成 ~/.config/ghostty 而不装包——
      # 配置共享，安装方式按平台分开（HM 模块文档推荐的用法）。
      # Linux 用包装器：仅在 KDE 会话加暗色 GTK 标题栏与直角 CSS。
      package = if pkgs.stdenv.hostPlatform.isLinux then ghosttyKdeDark else null;
      settings = {
        # 固定暗色主题，ghostty 自带。与仓库工作区一族（Catppuccin Frappe）同源：
        # Noctalia 调色板的 dark.terminal 色槽填的就是这套 16 色。
        theme = "Catppuccin Frappe";

        # === 字体与度量 ===
        font-family = [
          "Maple Mono Normal NL NF"
          "LXGW WenKai Mono"
        ];
        font-size = 12;
        # 行间距：+2 像素
        adjust-cell-height = 2;

        # Ghostty 用自己的 FreeType 加载标志，**不读 fontconfig 的 hinting 设置**
        # （实测：系统侧 hintstyle=none 时终端字形仍被 hint）。默认值是
        # `hinting,no-force-autohint,no-monochrome,autohint,light`。
        #
        # 这与字体选型直接矛盾：fonts.packages 里的 Maple Mono 特意选了
        # **-unhinted** 构建（见 modules/nixos/core/locale.nix），而 autohint
        # 正是「对没有自带 hinting 的字体生效」的开关 —— 等于把那份刻意不 hinting
        # 的轮廓重新对齐一遍。这里全部关掉，与桌面其余部分对齐。
        #
        # 只影响 Linux：macOS 走 CoreText，该键对 macOS 无效，故不按平台分支。
        freetype-load-flags = "no-hinting,no-force-autohint,no-monochrome,no-autohint,no-light";

        # 背景保持不透明：半透明与模糊交给 niri 的 window-rule，
        # 见 gui/desktop/linux/niri/config/visual/frosted-glass.kdl（含对比度算据）。
        background-opacity = 1.0;
        # 内边距 x=8 y=6
        window-padding-x = 8;
        window-padding-y = 6;

        # === 光标 ===
        cursor-style = "block";
        cursor-style-blink = true;
        cursor-opacity = 0.8;
        # 自定义着色器：单个「最简单的 Kitty 样式光标拖尾」（残影取光标色、随移动淡出，
        # 无彩虹/无粒子），文件在下方 xdg.configFile 里部署。
        # 动画循环保持默认 true（只动画焦点终端）：always 会让每个 surface 空闲时
        # 也按屏幕刷新率持续跑着色器（desktop 4K@150Hz 实测 3 窗口常驻 ~6% 单核 + GPU），
        # 详见 docs/quirks.md。
        custom-shader = [ "~/.config/ghostty/shader/cursor_trail.glsl" ];

        # === 下拉终端（quick terminal）===
        quick-terminal-position = "top";
        quick-terminal-screen = "mouse";
        quick-terminal-autohide = true;
        quick-terminal-animation-duration = 0.15;

        # === 剪贴板 ===
        clipboard-paste-protection = true;
        clipboard-paste-bracketed-safe = true;
        copy-on-select = "clipboard";
        clipboard-read = "allow";
        clipboard-write = "allow";

        # 输入时隐藏鼠标
        mouse-hide-while-typing = true;

        # === fish 集成 ===
        shell-integration = "fish";
        shell-integration-features = [
          "cursor"
          "sudo"
          "title"
        ];

        # === 其它 ===
        scrollback-limit = 25000000;
        working-directory = "inherit";
        window-save-state = "always";
        # 窗口装饰交给 niri：本仓库走 prefer-no-csd + 自绘圆角/阴影（见 docs/themes.md），
        # 故这里不要 GTK 的完整标题栏，否则会多出一条标题栏。
        # KDE 会话由包装器覆盖为暗色 GTK 标题栏并保持直角。
        window-decoration = "auto";
        gtk-titlebar = false;
        term = "xterm-ghostty";
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        # 异步 IO 后端改用 epoll（Linux 默认 auto → io_uring；macOS 只有 kqueue，不能设）。
        # 根因见 docs/quirks.md：io_uring 的 io_cqring_wait 把等 timer/poll 的线程记成
        # in_iowait，于是 /proc/stat 的 iowait、procs_blocked 与 PSI io.pressure 被整体
        # 虚高（实测本机 io.pressure 常年 60%+，而设备 %util=0、该 cgroup io.stat 为空）。
        # 后端只换事件循环实现，ghostty 官方文档称两者性能无统计差异。
        async-backend = "epoll";
      };
    };

    xdg.configFile = {
      "ghostty/shader/cursor_trail.glsl".source = ./ghostty-shader/cursor_trail.glsl;
    };

    # HM 的 programs.ghostty 在 systemd.enable 时把 cfg.package 追加进
    # dbus.packages，HM dbus 模块又会在 ~/.local/share/dbus-1/services 生成
    # 同一包的服务文件，与 profile 的 share/dbus-1/services 重复，导致
    # dbus-broker 报 "Ignoring duplicate name 'com.mitchellh.ghostty'"。
    # 仅当 dbus.packages 只有 Ghostty 时禁用用户侧副本，保留 profile 的
    # dbus 激活文件；以后加入其他服务时自动恢复 HM 生成的目录。
    xdg.dataFile."dbus-1/services".enable = lib.mkIf (
      pkgs.stdenv.hostPlatform.isLinux
      && config.programs.ghostty.package != null
      && config.programs.ghostty.systemd.enable
      && config.dbus.packages == [ config.programs.ghostty.package ]
    ) false;
  };
}
