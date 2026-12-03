# Qt/GTK 主题配置
{
  lib,
  config,
  osConfig,
  pkgs,
  myLib,
  ...
}:
let
  cfg = config.myHome.gui.themes;
  desktopCfg = config.myHome.desktop;
in
{
  # 亮/暗两套变体与切换入口（真源：Noctalia 的 theme mode）
  imports = [ ./variants.nix ];

  options.myHome.gui.themes.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "启用 Qt/GTK 主题配置";
  };

  config = lib.mkIf (cfg.enable && desktopCfg.enable) {
    # 下面写的是**初始值**，即亮色那一套：rebuild 后 HM 的 store 软链
    # 就是它，登录时 theme-apply 再按 Noctalia 当前的 theme mode 覆盖（见 variants.nix）。
    # GTK 用 WhiteSur-gtk-theme（与 KDE 侧的 WhiteSur 同源），Dark/Light 由
    # variants.nix 按 Noctalia 的 theme mode 切换。
    # 图标独立于 GTK 主题：统一用 WhiteSur-light（亮暗不变），见 variants.nix。
    gtk = {
      enable = true;
      # Plasma 的 GTK 同步服务会替换 ~/.gtkrc-2.0，交给它管理以免 HM 激活时冲突。
      gtk2.enable = !osConfig.services.desktopManager.plasma6.enable;
      theme = {
        package = pkgs.whitesur-gtk-theme;
        name = "WhiteSur-Light";
      };
      iconTheme = {
        package = pkgs.whitesur-icon-theme;
        name = "WhiteSur-light";
      };
      cursorTheme = {
        package = pkgs.bibata-cursors;
        name = myLib.theme.cursor;
        # 24：Bibata 的箭头比 macOS 原版更撑满画布。切回 1.5 倍缩放前的取值
        # （2 倍缩放下曾降到 20）。改这一个数不够 —— 光标的尺寸是**多处各写一份**
        # （niri 的 cursor.kdl、GTK 的 variants.nix、niri 的 environment.kdl（XWayland
        # 物理像素）、SDDM 的 sddm.nix、KDE 的 kde-appearance.nix），改就一起改。
        size = 24;
      };
      font = {
        name = myLib.theme.fontSans;
        size = 12;
      };

      # GTK4/libadwaita 不认 gtk-theme-name，只认 color-scheme：
      # gtk3 侧会写 dconf 的 org.gnome.desktop.interface color-scheme=prefer-light，
      # gtk4 侧会写 settings.ini 的 gtk-interface-color-scheme=1。
      # 不设则 libadwaita 按 "default"（浅色）渲染，且 GNOME 系应用不跟随桌面。
      colorScheme = "light";

      # 不再设 gtk.gtk4.theme：~/.config/gtk-4.0/gtk.css 由 gui/desktop/linux/themes/variants.nix 拥有
      # （模式无关的单一文件，亮/暗在同一份里用 @media 切；两个模块同时写该文件会冲突）。
      # color-scheme 仍从顶层继承（见上），libadwaita 靠它决定明暗。
    };

    # 这 4 个路径都加 force 才能让 HM 跳过碰撞检查 —— 否则下一次 rebuild 时
    # 那几个软链指向变体（不在本 generation 里），HM 会判「would be clobbered」
    # 直接中断激活。其中前 3 个软链归 theme-apply 运行时接管（按 Noctalia 的
    # mode 指到亮/暗变体）；gtk-4.0/gtk.css 是模式无关的单一文件，不随 mode 切换。
    # 不能用 xdg.configFile.… 重写（会和 gtk/qt 模块的同名目标冲突），
    # 故各设一个独立的 force 标记项（force 项只贡献本路径，不重复铺设）。
    #
    # ~/.config/plasma-workspace/env/ 下的脚本（XCURSOR_SIZE、GTK_CSD、
    # XwaylandClientsScale）已全部移除：KDE 的 X11 缩放选项归 Plasma 系统设置，
    # 光标则由 kde-appearance.nix 在 rebuild 激活时直接写 kcminputrc，不走登录脚本。
    xdg.configFile = {
      "gtk-3.0/settings.ini".force = true;
      "gtk-4.0/settings.ini".force = true;
      "gtk-4.0/gtk.css".force = true;
      "Kvantum/kvantum.kvconfig".force = true;
    };

    # XWayland 应用（Steam 等）的光标查找路径是 ~/.local/share/icons，
    # gtk.cursorTheme 只写 gsettings、不落地主题文件到该路径，
    # 导致 libXcursor（xwayland-satellite）加载不到 Bibata、回退默认光标。
    # 这里将主题目录软链到搜索路径上（recursive=false 即目录软链）。
    xdg.dataFile."icons/${myLib.theme.cursor}" = {
      source = "${pkgs.bibata-cursors}/share/icons/${myLib.theme.cursor}";
      recursive = false;
    };

    # `default` 主题别名：微信（XWayland 上的 Qt 5）窗口内光标退回原始箭头的原因。
    # xwayland-satellite 的 XSETTINGS 只写 3 个整型键、没有 `Gtk/CursorThemeName`，
    # Qt5 的 QXcbCursor 于是把**空字符串**交给 XcursorSetTheme()，这条 X 连接的主题名
    # 被清空，libXcursor 回落到字面量 `default`；XCURSOR_PATH 里没有目录提供 default/
    # → 全部 ENOENT → Qt 用 X 核心字体光标（10×16 单色）。XCURSOR_THEME 对它无效
    # （那条路径只认 XSETTINGS / Xcursor.theme / default 三档）。
    # 整目录软链成 default 即可闭合这条链；根因与实测见 docs/quirks.md。
    xdg.dataFile."icons/default" = {
      source = "${pkgs.bibata-cursors}/share/icons/${myLib.theme.cursor}";
      recursive = false;
    };

    qt = {
      enable = true;
      # Qt 平台主题只在 niri 会话里生效：QT_QPA_PLATFORMTHEME=adwaita 由 niri 的
      # environment 段注入（niri/default.nix 的 environment.kdl）。这里不设 name，
      # 是为了不把该变量写进 HM 的全局 environment.d —— 否则 Plasma 里的 Qt 应用
      # 会绕开 KDE 的「应用程序风格」，等于由 NixOS 改写 KDE 设置。
      # 依赖包仍显式装上，等价于原先 name = "adwaita" 自动带的平台包。
      #
      # 注意：qadwaitadecorations(-qt6) 是**窗口装饰**插件
      # （wayland-decoration-client/），不是平台主题。平台主题由 niri 的
      # environment.kdl 注入 QT_QPA_PLATFORMTHEME=gtk3，使用 qtbase 自带的
      # platformthemes/libqgtk3.so（读取 GTK 的 12pt 字体与 WhiteSur-GTK）。
      # 不要改成 adwaita：nixpkgs 的 adwaita-qt 只提供 QStyle
      # （plugins/styles/adwaita.so），没有 platformthemes/libqadwaita.so，
      # Qt 找不到时会静默回退默认主题（Sans Serif 9pt），字体与 UI 偏小。
      platformTheme = {
        name = null;
        package = with pkgs; [
          qadwaitadecorations
          qadwaitadecorations-qt6
        ];
      };
      # 停用 Kvantum：不设 qt.style.name，HM 就不会导出全局 QT_STYLE_OVERRIDE=kvantum。
      # 该变量经 systemd 用户环境被所有会话继承，而 Kvantum 的 SVG 样式会把 Kirigami/QML
      # 应用（如 Spectacle）渲成白字压白底、文字不可读（QtWidgets 的 Dolphin 则正常）。
      # niri 会话走 platformTheme=adwaita 的原生主题；Plasma 会话用 KDE 自己的设置。
      style.name = null;
      kvantum = {
        enable = true;
        # 主题包不用 qt.kvantum.themes 安装：那个选项会把 ~/.config/Kvantum
        # 整个做成指向 store 的软链，而 kvantum.kvconfig 又要写在同一目录下，
        # 两者会打架。改为进 home.packages（落到 XDG_DATA_DIRS，Kvantum 同样会
        # 在那里搜主题，上游自己的 install.sh 就是装到 share/Kvantum）。
        # 主题名是 WhiteSur 而不是 WhiteSurDark：Kvantum 的解析规则是
        # 「主题 T → T.kvconfig，应用偏暗且存在 TDark.kvconfig 时改用后者」，
        # 上游把两者都放在 share/Kvantum/WhiteSur/ 下。Plasma 用 kvantum
        # 应用风格 + WhiteSur 浅色配色，故实际命中 WhiteSur.kvconfig；
        # niri 不用 Kvantum 样式。
        settings.General.theme = "WhiteSur";
      };
    };

  };
}
