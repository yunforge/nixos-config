{
  description = "NixOS 个人开发计算机配置";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/master";

    nur.url = "github:nix-community/NUR";

    # WinApps：Windows 虚拟机应用以独立窗口接入桌面；上游只有包，
    # 接入层在 modules/home-manager/gui/desktop/linux/winapps.nix。
    winapps = {
      url = "github:winapps-org/winapps";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # 跟踪 master：HM release 分支与 nixpkgs master 存在 API 错位。
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # 分支须与 nixpkgs 一致（master），否则 darwinSystem 的 release check 会拒绝求值。
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # 水杉输入法（MSIME）的 Fcitx5 插件须与系统 Fcitx5 同源，
    # 经 overlay 注入（见 modules/nixos/core/default.nix）。
    msime = {
      url = "github:metasequoiaime/msime";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # zen 浏览器：二次打包（下载程序 + Firefox 封装脚本），复用 HM 的火狐模块。
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # 动漫游戏启动器（原神等，an-anime-team 套件）：仅 NixOS，接入层在
    # modules/nixos/desktop/anime-games.nix。跟踪 main：本仓库 nixpkgs 跟
    # master，超前于上游最新的 release 分支。
    aagl = {
      url = "github:ezKEa/aagl-gtk-on-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      nix-darwin,
      ...
    }@inputs:
    let
      lib = nixpkgs.lib;
      myLib = import ./lib { inherit lib; };

      # Home Manager 共享接线：useGlobalPkgs 复用系统 nixpkgs（含
      # modules/shared/nix.nix 注入的 NUR 与自定义 overlay）；profile 决定角色，
      # 用户名默认取 mySystem.primaryUser，darwin 侧由调用方改为 system.primaryUser。
      mkHomeManager =
        {
          profile,
          primaryUser ? (cfg: cfg.mySystem.primaryUser),
        }:
        { config, ... }:
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "hm-bak";
          home-manager.extraSpecialArgs = { inherit inputs myLib; };
          home-manager.users.${primaryUser config}.imports = [
            ./modules/home-manager
            profile
          ];
        };

      # 所有 NixOS 主机共享的核心模块
      nixosCore = [
        ./modules/nixos/core
        home-manager.nixosModules.home-manager
        # nixos-rebuild-ng 不再自动注入 revision；不声明则启动菜单显示 Unknown。
        { system.configurationRevision = self.rev or "dirty"; }
      ];

      # 主机套用系统角色后追加硬件差异。
      mkNixosHost =
        host: role:
        lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs myLib; };
          modules = nixosCore ++ [
            (./modules/nixos/profiles + "/${role}.nix")
            (./hosts + "/${host}")
            (mkHomeManager { profile = ./modules/home-manager/profiles + "/${role}.nix"; })
          ];
        };

      # 自维护包 overlay：overlays.default 与 packages.* 共用同一实例
      customOverlay = import ./overlays { inherit inputs; };
    in
    {
      # NixOS 配置
      nixosConfigurations = lib.mapAttrs mkNixosHost {
        desktop = "workstation";
        laptop = "workstation";
        server = "server";
        wsl = "wsl";
      };

      # macOS 配置
      darwinConfigurations = {
        # MacBook — macbook 角色（HM 侧导入 common + dev + 跨平台 GUI 应用配置）
        macbook = nix-darwin.lib.darwinSystem {
          system = "aarch64-darwin";
          specialArgs = { inherit inputs myLib; };
          modules = [
            # macOS 共享层统一收口在 modules/darwin
            ./modules/darwin
            ./hosts/macbook

            home-manager.darwinModules.home-manager
            (mkHomeManager {
              profile = ./modules/home-manager/profiles/macbook.nix;
              primaryUser = cfg: cfg.system.primaryUser;
            })
          ];
        };
      };

      # 自定义包与 overlay
      # packages 供 nix flake check 与单包构建，overlays 供外部复用；
      # 系统级注入在 modules/shared/nix.nix。源码哈希与构建仍需实际构建验证。
      overlays.default = customOverlay;

      packages =
        let
          # 只取 overlay 定义的属性名；不要对整个 pkgs 做 filterAttrs，
          # 那会强制求值 nixpkgs 全部包（含求值即报错的 pseudo-package）。
          customNames =
            system:
            let
              pkgs = nixpkgs.legacyPackages.${system};
            in
            builtins.attrNames (customOverlay pkgs pkgs);

          # 裸 nixpkgs 实例没有系统级 allowUnfree；dalibre 上游无 LICENSE，
          # 不放行会让 nix flake check 与 nix build .#dalibre 求值失败。
          # xunlei-uos 依赖被 nixpkgs 标 broken 的 gtk+，同
          # modules/nixos/core/default.nix 只放行该项（见 docs/quirks.md）。
          importPkgs =
            system:
            import nixpkgs {
              inherit system;
              config = {
                allowUnfree = true;
                problems.handlers."gtk+".broken = "ignore";
              };
              overlays = [ customOverlay ];
            };
        in
        myLib.forAllSystems (
          system:
          let
            pkgs = importPkgs system;
            custom = lib.genAttrs (customNames system) (name: pkgs.${name});
          in
          # 按 meta.platforms 过滤，避免在不支持的平台上评估必败的包
          lib.filterAttrs (_: pkg: lib.meta.availableOn pkgs.stdenv.hostPlatform pkg) custom
        );

      # 检查（nix flake check / CI 会逐一执行）
      # niri 配置经 mkOutOfStoreSymlink 直连工作树，改坏要到下次登录才暴露；
      # 这里按真实布局拼装静态与生成配置后跑 niri validate，拦在提交阶段。
      checks =
        let
          # niri 校验只在 linux 桌面主机上有意义（niri 为 linux-only 包）
          pkgs = nixpkgs.legacyPackages.x86_64-linux;
          niriHosts = lib.filterAttrs (
            _:
            { config, ... }:
            config.programs.niri.enable
            && config.home-manager.users.${config.mySystem.primaryUser}.myHome.desktop.enable
          ) self.nixosConfigurations;
          mkNiriValidate =
            host:
            let
              hostCfg = self.nixosConfigurations.${host}.config;
              hmUser = hostCfg.home-manager.users.${hostCfg.mySystem.primaryUser};
              # include 对 ~ 展开到 $HOME，相对路径以 config.kdl 为基准。
              mkKdl = name: pkgs.writeText (baseNameOf name) hmUser.xdg.configFile.${name}.text;
            in
            pkgs.runCommand "niri-validate-${host}"
              {
                nativeBuildInputs = [ pkgs.niri ];
              }
              ''
                set -eu
                export HOME="$PWD/home"
                mkdir -p "$HOME/.config/niri-colors" "$HOME/.config/niri-outputs"
                cp ${mkKdl "niri-colors/layout.kdl"}   "$HOME/.config/niri-colors/layout.kdl"
                cp ${mkKdl "niri-colors/overview.kdl"} "$HOME/.config/niri-colors/overview.kdl"
                cp ${mkKdl "niri-colors/environment.kdl"} "$HOME/.config/niri-colors/environment.kdl"
                cp ${mkKdl "niri-outputs/outputs.kdl"} "$HOME/.config/niri-outputs/outputs.kdl"
                cp -r ${./modules/home-manager/gui/desktop/linux/niri/config} conf
                chmod -R u+w conf
                niri validate -c conf/config.kdl
                touch "$out"
              '';
        in
        {
          x86_64-linux =
            lib.mapAttrs' (host: _: lib.nameValuePair "niri-validate-${host}" (mkNiriValidate host)) niriHosts
            // {
              # deadnix：扫描 flake 源树，发现未使用的绑定即失败。
              deadnix =
                pkgs.runCommand "deadnix-check"
                  {
                    nativeBuildInputs = [ pkgs.deadnix ];
                  }
                  ''
                    deadnix --fail --no-lambda-pattern-names ${self}
                    touch "$out"
                  '';

              # 测试脚本与文档链接的静态检查
              shellcheck =
                pkgs.runCommand "shellcheck-tests"
                  {
                    nativeBuildInputs = [ pkgs.shellcheck ];
                  }
                  ''
                    shellcheck ${self}/tests/tmux-persistence.sh
                    touch "$out"
                  '';
              doc-links =
                pkgs.runCommand "doc-links-check"
                  {
                    nativeBuildInputs = [ pkgs.python3 ];
                  }
                  ''
                    python3 ${self}/tests/check-doc-links.py ${self}
                    touch "$out"
                  '';
            };
        };

      # 开发 Shell
      devShells = myLib.forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            packages = [
              pkgs.git
              # 整树/目录格式化（nix fmt 走的就是它）
              pkgs.nixfmt-tree
              # 单文件场景（stdin 模式）
              pkgs.nixfmt
            ];
          };
        }
      );

      # 格式化：nixfmt（RFC 166）。裸 nixfmt 1.5+ 无参数只读 stdin，
      # 故用 nixfmt-tree：裸调用即递归格式化当前目录的 .nix 文件。
      formatter = myLib.forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);
    };
}
