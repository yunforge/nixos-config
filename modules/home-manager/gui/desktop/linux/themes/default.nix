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
  plasmaEnabled = osConfig.services.desktopManager.plasma6.enable;

  # WhiteSur-GTK 的窗口是客户端装饰，圆角写在其 gtk-3.0 入口 CSS 导入的
  # gresource 里；KWin 窗饰只影响服务端装饰窗口。这里在主题包的 gtk.css /
  # gtk-dark.css 末尾追加 square-corners.css 覆盖窗口圆角（GTK4 的同一份覆盖
  # 由 variants.nix 的 gtk4UserCss 追加）。
  whitesurGtk = pkgs.whitesur-gtk-theme.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      for f in $out/share/themes/*/gtk-3.0/gtk.css $out/share/themes/*/gtk-3.0/gtk-dark.css; do
        [ -e "$f" ] || continue
        # jdupes --link-soft 会让部分变体互为 symlink；指向已修补文件的路径跳过，
        # 否则会读到刚追加过的内容再追加一次（_solid 变体曾因此出现两份覆盖）。
        if grep -qF '仓库补丁：KDE 下所有窗口四角直角' "$f"; then
          continue
        fi
        cp "$f" "$f.square-corners"
        cat ${./square-corners.css} >> "$f.square-corners"
        mv "$f.square-corners" "$f"
      done
    '';
  });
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
    # 下面写的是初始值（亮色那一套）：rebuild 后 HM 铺 store 软链，登录时
    # theme-apply 再按 Noctalia 当前的 theme mode 覆盖（见 variants.nix）。
    # GTK 用 WhiteSur-gtk-theme，亮暗由 variants.nix 切换；图标固定 WhiteSur-light。
    gtk = {
      enable = true;
      # Plasma 的 GTK 同步服务会替换 ~/.gtkrc-2.0，交给它管理以免 HM 激活时冲突。
      gtk2.enable = !osConfig.services.desktopManager.plasma6.enable;
      theme = {
        package = whitesurGtk;
        name = "WhiteSur-Light";
      };
      iconTheme = {
        package = pkgs.whitesur-icon-theme;
        name = "WhiteSur-light";
      };
      cursorTheme = {
        package = pkgs.bibata-cursors;
        name = myLib.theme.cursor;
        # 24：Bibata 的箭头较撑满画布。光标尺寸多处各写一份（cursor.kdl、
        # variants.nix、environment.kdl、sddm.nix、kde-appearance.nix），改就一起改。
        size = 24;
      };
      font = {
        name = myLib.theme.fontSans;
        size = 12;
      };

      # GTK4/libadwaita 不认 gtk-theme-name，只认 color-scheme。不设则 libadwaita
      # 按 "default"（浅色）渲染，且 GNOME 系应用不跟随桌面。
      colorScheme = "light";

      # 不设 gtk.gtk4.theme：~/.config/gtk-4.0/gtk.css 由 variants.nix 拥有（模式无关的
      # 单一文件，亮/暗在同一份里用 @media 切；两个模块同时写该文件会冲突）。
    };

    # GTK 经 dconf 对齐系统 fontconfig，跨会话生效。
    dconf.settings."org/gnome/desktop/interface" = lib.mkIf osConfig.programs.niri.enable {
      font-hinting = "none";
      font-antialiasing = "grayscale";
    };

    # 这几个路径归 theme-apply 运行时接管，软链可能不指向本 generation；force
    # 跳过 HM 的碰撞检查，否则激活会报 would be clobbered。gtk-4.0/gtk.css 是
    # 模式无关的单一文件，不随 mode 切换。不能改用 xdg.configFile.… 重写（会和
    # gtk/qt 模块的同名目标冲突），故各设一个独立的 force 标记项。
    xdg.configFile = {
      "gtk-3.0/settings.ini".force = true;
      "gtk-4.0/settings.ini".force = true;
      "gtk-4.0/gtk.css".force = true;
      "Kvantum/kvantum.kvconfig".force = true;
    };

    # Plasma 下 Zen / Zotero 自绘窗口上角，仅主题包 CSS 覆盖不到；把它们也要
    # 用的 square-corners.css 放到用户 GTK3 目录，并在激活时向用户 gtk.css
    # 末尾追加导入。不把 gtk.css 交给 HM 接管（原文件内容与归属不变）。
    xdg.configFile."gtk-3.0/square-corners.css" = lib.mkIf plasmaEnabled {
      source = ./square-corners.css;
    };

    home.activation.gtk3SquareCorners = lib.mkIf plasmaEnabled (
      lib.hm.dag.entryAfter [ "linkGeneration" "kdeAppearance" ] ''
        gtkCss=${lib.escapeShellArg "${config.xdg.configHome}/gtk-3.0/gtk.css"}
        importLine='@import "square-corners.css";'

        # 不跟随符号链接（包括悬空链接）追加，避免写到别处或经悬空链接新建目标。
        if [ -L "$gtkCss" ] || [ -d "$gtkCss" ]; then
          echo "gtk3-square-corners: $gtkCss 是符号链接或目录，跳过追加" >&2
        elif grep -qxF "$importLine" "$gtkCss" 2>/dev/null; then
          :
        elif [[ -v DRY_RUN ]]; then
          echo "would append $importLine to $gtkCss"
        else
          mkdir -p "$(dirname "$gtkCss")"
          if [ -s "$gtkCss" ] && [ -n "$(tail -c 1 "$gtkCss")" ]; then
            printf '\n' >> "$gtkCss"
          fi
          printf '%s\n' "$importLine" >> "$gtkCss"
        fi
      ''
    );

    # XWayland 应用（Steam 等）的光标查找路径是 ~/.local/share/icons，
    # gtk.cursorTheme 只写 gsettings、不落地主题文件到该路径，
    # 导致 libXcursor（xwayland-satellite）加载不到 Bibata、回退默认光标。
    # 这里将主题目录软链到搜索路径上（recursive=false 即目录软链）。
    xdg.dataFile."icons/${myLib.theme.cursor}" = {
      source = "${pkgs.bibata-cursors}/share/icons/${myLib.theme.cursor}";
      recursive = false;
    };

    # `default` 主题别名：微信（XWayland 上的 Qt 5）窗口内光标退回原始箭头的原因。
    # 根因与实测见 docs/quirks.md 的「微信窗口内光标退回原始箭头」条目。
    xdg.dataFile."icons/default" = {
      source = "${pkgs.bibata-cursors}/share/icons/${myLib.theme.cursor}";
      recursive = false;
    };

    qt = {
      enable = true;
      # Qt 平台主题只在 niri 会话里生效：QT_QPA_PLATFORMTHEME 由 niri 的 environment
      # 段注入（niri/default.nix 的 environment.kdl）。这里不设 name，是为了不把该
      # 变量写进 HM 的全局 environment.d —— 否则 Plasma 里的 Qt 应用会绕开 KDE 的
      # 「应用程序风格」，等于由 NixOS 改写 KDE 设置。依赖包仍显式装上。
      #
      # 注意：qadwaitadecorations(-qt6) 是**窗口装饰**插件，不是平台主题。平台主题
      # 用 qtbase 自带的 platformthemes/libqgtk3.so（读 GTK 的 12pt 字体与
      # WhiteSur-GTK）。不要改成 adwaita：nixpkgs 的 adwaita-qt 只提供 QStyle，
      # 没有 platformthemes/libqadwaita.so，Qt 找不到时会静默回退默认主题
      # （Sans Serif 9pt），字体与 UI 偏小。
      platformTheme = {
        name = null;
        package = with pkgs; [
          qadwaitadecorations
          qadwaitadecorations-qt6
        ];
      };
      # 停用 Kvantum 样式：不设 qt.style.name，避免全局导出 QT_STYLE_OVERRIDE=kvantum。
      # 该变量会被所有会话继承，Kvantum 的 SVG 样式会让 Kirigami/QML 应用白字压白底。
      # niri 用 environment.kdl 注入的 gtk3 平台主题，Plasma 用 KDE 自己的设置。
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
