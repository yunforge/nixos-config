# 动漫游戏启动器（原神等）— an-anime-team 套件，经 aagl-gtk-on-nix 打包
#
# 包与 NixOS 选项由第三方 flake 输入 `aagl` 提供（flake.nix）：
# programs.anime-game-launcher 会安装启动器并屏蔽米哈游遥测域名。
# 启动器在 FHS 环境内自带 Wine/Proton 与补丁，不依赖 Steam。
{
  lib,
  config,
  inputs,
  ...
}:
let
  cfg = config.mySystem.desktop.animeGames;
in
{
  options.mySystem.desktop.animeGames.enable = lib.mkEnableOption "动漫游戏启动器（原神等）";

  imports = [ inputs.aagl.nixosModules.default ];

  config = lib.mkIf cfg.enable {
    programs.anime-game-launcher.enable = true;

    # 上游按 Nixpkgs release 分支校验版本；本仓库 nixpkgs 跟踪 master
    # （超前于上游 release 分支），检查必然告警，故关闭（见 docs/quirks.md）。
    aagl.enableNixpkgsReleaseBranchCheck = false;

    # 上游 Cachix 缓存，避免本地编译 Rust 启动器
    nix.settings = inputs.aagl.nixConfig;
  };
}
