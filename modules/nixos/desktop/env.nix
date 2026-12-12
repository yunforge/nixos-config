# Wayland 通用环境变量
{
  lib,
  config,
  ...
}:
let
  cfg = config.mySystem.desktop;
  # AWT 的 sun.java2d.uiScale 只接受整数，分数值会被静默忽略；
  # 按桌面 scale 向上取整：1 → 1，>1 → 2。
  javaUiScale = if cfg.scale > 1 then 2 else 1;
in
{
  config = lib.mkIf cfg.enable {
    environment.sessionVariables = {
      XDG_DATA_HOME = "$HOME/.local/share";
      XDG_SESSION_TYPE = "wayland";
      GDK_BACKEND = "wayland";
      QT_QPA_PLATFORM = "wayland";
      ELECTRON_OZONE_PLATFORM_HINT = "auto";
      _JAVA_AWT_WM_NONREPARENTING = "1";
      _JAVA_OPTIONS = "-Dawt.useSystemAAFontSettings=true -Dswing.aatext=true -Dsun.java2d.uiScale=${toString javaUiScale}";
      RUST_BACKTRACE = "1";
      # XCURSOR_THEME / XCURSOR_SIZE 不在这里全局注入：KWin 在 XCURSOR_THEME
      # 非空时会优先用环境变量覆盖 Plasma 的光标设置。niri 会话由
      # config/visual/cursor.kdl 的 cursor 段导出这两个变量。
    };
  };
}
