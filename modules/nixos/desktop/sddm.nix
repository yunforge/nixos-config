# SDDM 登录管理器（Wayland greeter，WhiteSur 换肤）
#
# Niri / Plasma 会话均在会话菜单里切换。greeter 以 Wayland 运行（不引入 X server）：
# Plasma 主机用 kwin，其余用 weston kiosk。
#
# 登录界面用自打包的 whitesur-sddm-theme（WhiteSur-dark），固定深色，不随会话亮暗切换。
{
  lib,
  config,
  pkgs,
  myLib,
  ...
}:
let
  cfg = config.mySystem.desktop;

  # 登录界面与桌面会话共用一套外观：光标（字体走 greeter 主题体系，图标由
  # 主题自带的 WhiteSur 图标覆盖，只有光标需要显式给全局名 + 尺寸）。
  sddmTheme = "WhiteSur-dark";
in
{
  config = lib.mkIf cfg.enable {
    # 显式启用 Wayland greeter，不启用 X server。greeter 合成器不在此指定：
    # Plasma 主机由 plasma6 模块（mkDefault）设为 kwin，纯 niri 主机回落 weston kiosk。
    services.displayManager.sddm = {
      enable = true;
      wayland.enable = true;

      # 主题在 /run/current-system/sw/share/sddm/themes/WhiteSur-dark
      theme = sddmTheme;

      # SDDM 从 [Theme] 导出 XCURSOR_THEME 和 XCURSOR_SIZE，并按逗号解析额外变量。
      # 给 greeter 和它的 Wayland 合成器直接指定 Bibata 的搜索目录。
      settings.General.GreeterEnvironment = lib.concatStringsSep "," (
        [ "XCURSOR_PATH=${pkgs.bibata-cursors}/share/icons" ]
        ++ lib.optional (
          config.services.displayManager.sddm.wayland.compositor == "kwin"
        ) "QT_WAYLAND_SHELL_INTEGRATION=layer-shell"
      );

      # WhiteSur 主题的 QML 依赖（仿 KDE Breeze 登录主题）：
      #   org.kde.plasma.components / extras            → libplasma
      #   org.kde.breeze.components                     → plasma-workspace
      #   org.kde.plasma.plasma5support                 → plasma5support
      #   org.kde.kirigami                              → kirigami
      #   Qt5Compat.GraphicalEffects                    → qt5compat
      #   assets/*.svgz 电源/重启图标                    → qtsvg
      # 这些包的 lib/qt-6/qml 会被 sddm wrapper 拼进 greeter 的
      # NIXPKGS_QT6_QML_IMPORT_PATH（extraPackages 正是为此设计），否则 greeter
      # 会因为缺 QML 模块黑屏/白屏。
      extraPackages = with pkgs.kdePackages; [
        libplasma
        plasma-workspace
        plasma5support
        kirigami
        qt5compat
        qtsvg
      ];

      # 登录界面光标与桌面一致；主题未自带光标，用系统全局名 + 24 号。
      settings.Theme = {
        CursorTheme = myLib.theme.cursor;
        CursorSize = 24;
      };
    };

    # 主题必须进系统 profile，才会落在 SDDM 的 ThemeDir 下。
    # Bibata 光标已在 desktop/default.nix 的 systemPackages 中，无需重复声明。
    #
    # whitesur-plasma-splash 提供 Plasma 启动画面；注销界面由 HM 的
    # kde-appearance.nix 处理，纯 niri 主机不需要。
    environment.systemPackages = [
      pkgs.whitesur-sddm-theme
    ]
    ++ lib.optional config.mySystem.desktop.plasma.enable pkgs.whitesur-plasma-splash;
  };
}
