# 存储健康维护：Btrfs 定期校验（scrub）与 S.M.A.R.T. 磁盘监测
{ lib, config, ... }:
let
  cfg = config.mySystem.hardware;
in
{
  options.mySystem.hardware.storage.enable = lib.mkEnableOption "存储健康维护（Btrfs scrub + smartd）";

  config = lib.mkIf cfg.storage.enable {
    # 单盘 Btrfs 无法像 RAID1 那样自动修复损坏，但定期 scrub 仍能发现
    # 静默损坏并重置 csum 状态；上游 btrfs.nix 模块对 fileSystems 默认
    # 按设备去重，这里显式写 "/" 表达「同一文件系统只校验一次」。
    services.btrfs.autoScrub = {
      enable = true;
      interval = "monthly";
      fileSystems = [ "/" ];
    };

    # 开机自动发现全部磁盘并监测；告警经 D-Bus 桌面通知送达
    # （默认的 wall/X11 在 Wayland 会话下不易看到）。
    services.smartd = {
      enable = true;
      notifications.systembus-notify.enable = true;
    };
  };
}
