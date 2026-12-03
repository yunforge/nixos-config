# Moonlight 远程串流客户端（Linux 桌面工作站）
#
# 装的是 pkgs/moonlight-qt 的补丁变体 moonlight-qt-video-input：绝对鼠标模式下
# 只在视频区域内抓取/转发键盘，避免鼠标落在 letterbox 黑边时键盘仍被远端吞掉。
# 补丁与 QSettings 默认值（绝对鼠标、CSK_ALWAYS、窗口化、4K/80Mbps）都在
# overlays/default.nix；用户已有配置与凭据不会被改写。见 docs/quirks.md。
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.myHome.gui.apps.moonlight;
  guiCfg = config.myHome.gui;
in
{
  options.myHome.gui.apps.moonlight.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "启用 Moonlight 远程串流客户端（带视频区域键盘输入补丁）";
  };

  config = lib.mkIf (cfg.enable && guiCfg.enable) {
    home.packages = [ pkgs.moonlight-qt-video-input ];
  };
}
