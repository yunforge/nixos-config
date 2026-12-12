# NixOS 服务器（无桌面）— server 角色
#
# 系统层：最小基础（core）+ 服务器安全策略（SSH 密钥认证、无桌面）；
# 用户环境由 HM 的 server profile 提供。
#
# hardware-configuration.nix 需在目标机器上运行
# `nixos-generate-config --root /mnt` 生成并导入。
{
  config,
  ...
}:
{
  networking.hostName = "server";

  users.users.${config.mySystem.primaryUser}.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEk2eNUcSiMJu0UFIyuvgRMUIYcvpmKNx+iNjP5vWssG"
  ];

  # 与 core 默认值一致；BIOS 机器改用 grub。
  boot.loader.systemd-boot.enable = true;

  # 根文件系统占位，让 flake 可求值（dry-build / CI 检查需要）；
  # 真实分区布局由 hardware-configuration.nix 给出。
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };
}
