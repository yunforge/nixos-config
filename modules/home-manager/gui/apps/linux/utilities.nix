# 系统工具 / 实用程序
{
  lib,
  config,
  osConfig,
  pkgs,
  myLib,
  ...
}:
let

  eudic-fixed = myLib.wrapQtXWayland {
    inherit pkgs;
    pkg = pkgs.eudic;
    # 窗口 WM_CLASS 为 eudic，而桌面文件 ID 是 eusoft-eudic，需补充
    # StartupWMClass 让 KDE / niri 的任务栏正确显示应用图标
    startupWMClass = "eudic";
    extraWrapArgs = ''
      --unset QT_STYLE_OVERRIDE \
      --set XKB_CONFIG_ROOT "${pkgs.xkeyboard_config}/share/X11/xkb" \
      --set GST_PLUGIN_SYSTEM_PATH_1_0 ""
    '';
  };

  # Pulse 的「App 内存 / CPU」按 /proc/<pid>/exe 的 basename 匹配桌面条目，
  # 不看窗口 app_id，也没有按进程名找图标的回退。Nix 包装会改可执行名，
  # 导致 niri / Noctalia / FlClash / magpie 及若干包装过的应用显示齿轮图标。
  #
  # 修法：为每个运行时 exe 补一条 NoDisplay 别名条目（不进启动器），Exec 用
  # basename、Icon 指向应用图标。升级后包装改名会静默失配，照
  # `readlink -f /proc/<pid>/exe` 修正即可。见 docs/quirks.md 的 Pulse 条目。
  niri-icon = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/YaLTeR/niri/v26.04/docs/wiki/logo/niri-icon.svg";
    # niri 仓库只在文档目录里放 logo，nixpkgs 的 niri 包不带图标
    hash = "sha256-0RUtBQ1QkUPpfUUva0iJVQIXR0QzQZ39Zd5L7hPLp5A=";
  };
in
myLib.guiAppModule config "utilities" "启用系统工具和实用程序" {
  home.packages = with pkgs; [
    ddcutil
    file-roller
    papers
    gnome-text-editor
    pulse # 系统活动监视器（进程 / CPU / 内存 / GPU / 磁盘 / 网络 / 能耗）
    foliate # eBook阅读器
    misterdownloadmanager # 下载管理器（Rust，自维护包，见 pkgs/misterdownloadmanager）
    qview # 图片查看
    disktree # 磁盘使用情况树状图（自维护 1.5.0，见 pkgs/disktree）
    tty7 # 终端工作台（自维护预编译包，见 pkgs/tty7）
    transel # 划词翻译 / 截图 OCR（自维护包，见 pkgs/transel）
    xunlei-uos # 迅雷 UOS 版（nixpkgs 包）
    logisim-evolution
    localsend
    eudic-fixed
    magpie # 各 AI agent 的模型选择器（托盘/窗口版；终端版见 hosts/wsl）
  ];

  # `note <文件>`：用 GNOME 文本编辑器打开；无参数时直接开一个空文档。
  # 只在本模块（Linux 桌面工作站）里定义，server / wsl / macbook 不会继承。
  home.shellAliases.note = "${pkgs.gnome-text-editor}/bin/gnome-text-editor";

  # Pulse 的图标别名条目（为什么需要见上方 let 块注释）：
  # 键 = 运行时 exe 的 basename，值 = 该应用自己的图标名（绝对路径亦可）。
  # 全是 NoDisplay，不进启动器、不被点开，只供 Pulse 查表。
  xdg.desktopEntries =
    lib.mapAttrs'
      (
        exe: icon:
        lib.nameValuePair "pulse-alias-${lib.replaceStrings [ "." ] [ "dot-" ] exe}" {
          name = exe;
          exec = exe;
          inherit icon;
          noDisplay = true;
        }
      )
      (
        {
          FlClashCore = "flclash"; # FlClash 内核，没有自己的条目
          magpie-bun = "magpie"; # magpie 的 bun 插件宿主
          ".clion-wrapped" = "clion";
          zen = "zen-browser"; # 条目 Exec=zen-beta，运行时是 zen
          typora-beta = "typora"; # Typora 2.0 的 exe 叫 typora-beta，条目 Exec=typora
          wemeetapp = "wemeet"; # 条目 Exec=wemeet
          ".ghostty-wrapped" = "com.mitchellh.ghostty";
        }
        // lib.optionalAttrs osConfig.programs.niri.enable { niri = "${niri-icon}"; }
        // lib.optionalAttrs config.programs.noctalia.enable { ".noctalia-wrapped" = "noctalia"; }
      );

  # magpie 首次运行会往 ~/.local/share/applications/magpie.desktop 写入绝对
  # store 路径抢占 magpie:// 协议，升级后该文件仍指向旧版本。这里由 HM 托管
  # 同一路径，每次 rebuild 重写 Exec=。
  #
  # 不能用 xdg.desktopEntries：它写 XDG_DATA_DIRS，而 XDG_DATA_HOME 里的旧文件
  # 优先（GLib 实测）。
  xdg.dataFile."applications/magpie.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=magpie
    Comment=Every agent's model. One place.
    Exec=${pkgs.magpie}/bin/magpie %u
    Icon=magpie
    Categories=Development;Utility;
    MimeType=x-scheme-handler/magpie;
    Terminal=false
  '';

  # magpie 开机自启（托盘常驻，网关要在登录时就位）。不用 `magpie autostart on`：
  # 它把绝对 store 路径写进 ~/.config/autostart，升级被 GC 后开机就起不来。
  # 这里由 HM 声明 autostart 条目，Exec=magpie tray 走 PATH，恒指向当前版本。
  xdg.autostart = {
    enable = true;
    entries = [
      (pkgs.writeTextFile {
        name = "magpie.desktop";
        text = ''
          [Desktop Entry]
          Type=Application
          Name=magpie
          Comment=Every agent's model. One place.
          Exec=magpie tray
          Icon=magpie
          Terminal=false
          X-GNOME-Autostart-enabled=true
        '';
      })
    ];
  };

}
