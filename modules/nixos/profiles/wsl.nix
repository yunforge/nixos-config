# 角色配置（系统层）：WSL（NixOS-WSL）
#
# 无桌面、无硬件能力（蓝牙 / 音频 / WiFi 由 Windows 宿主管）。
# 保留代理：WSL2 需要探测宿主代理地址（hosts/wsl/proxy.nix），autoUpgrade 才能拉取输入。
{ lib, ... }:
{
  mySystem.proxy.enable = lib.mkDefault true;
}
