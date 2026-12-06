# Distrobox + Podman 容器工具（系统级）
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.mySystem.desktop;
in
{
  options.mySystem.desktop.distrobox.enable = lib.mkEnableOption "Distrobox + Podman 容器工具";

  config = lib.mkIf (cfg.enable && cfg.distrobox.enable) {
    environment.systemPackages = with pkgs; [
      distrobox
      podman
    ];

    # Docker Hub 中国镜像站：华为 SWR 的 ddn-k8s
    virtualisation.containers.registries.settings = {
      registry = [
        {
          prefix = "docker.io";
          location = "docker.io";
          mirror = [
            {
              location = "swr.cn-north-4.myhuaweicloud.com/ddn-k8s/docker.io";
            }
          ];
        }
      ];
    };

    virtualisation.podman = {
      enable = true;
      dockerCompat = true;
    };
  };
}
