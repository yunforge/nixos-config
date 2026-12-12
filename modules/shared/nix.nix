# Nix 与 nixpkgs 的平台无关默认值 —— NixOS 与 macOS 的单一真源
#
# 消费方：modules/nixos/core/default.nix、modules/darwin/base.nix。
# 平台专属部分（如 NixOS 的 GC / trusted-users）留在各自基础模块。
{ inputs, ... }:
{
  # 启用 Flakes 特性以及配套的新 nix 命令行工具
  nix.settings = {
    experimental-features = [
      "flakes"
      "nix-command"
    ];
    # 自动存储优化，定期优化存储以节省空间
    auto-optimise-store = true;
    # 镜像在前（国内加速）；cache.nixos.org 由 nixpkgs 与 nix-darwin 的
    # nix 模块 mkAfter 追加并提供公钥，此处只声明增量，避免合并后重复。
    substituters = [
      "https://mirrors.ustc.edu.cn/nix-channels/store"
      "https://nix-community.cachix.org"
    ];
    # 公钥以 Cachix 缓存的 publicSigningKeys 为准：
    # https://nix-community.cachix.org/api/v1/cache/nix-community
    trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    ];
  };

  # 允许非自由软件
  nixpkgs.config.allowUnfree = true;

  # NUR overlay + 自定义包 overlay（主题 / mcpp 等，清单见 overlays/default.nix）。
  # home-manager useGlobalPkgs=true 复用这份系统级实例，HM 侧无需重复注入。
  nixpkgs.overlays = [
    inputs.nur.overlays.default
    (import ../../overlays { inherit inputs; })
  ];
}
