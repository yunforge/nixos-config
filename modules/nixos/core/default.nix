# NixOS 核心配置（所有 NixOS 主机共享）
# 定义 mySystem 选项命名空间，导入所有子模块
{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:
let
  # 主用户名（选项定义在 users.nix）：默认仓库路径和 trusted-users 等
  # 均由此派生，避免用户名散落硬编码
  primaryUser = config.mySystem.primaryUser;
in
{
  # mySystem 选项命名空间 — 各主机通过设置这些选项来声明启用的功能
  options.mySystem = {
    hardware.enable = lib.mkEnableOption "硬件支持（蓝牙、音频、网络）";
    desktop.enable = lib.mkEnableOption "桌面环境（SDDM、Niri、Plasma）";
    virtualization.enable = lib.mkEnableOption "QEMU/KVM 虚拟化";
    # 本机 flake 仓库路径（定期重建、git safe.directory 和 Niri 配置共用）。默认假设仓库
    # 在主用户 Projects 目录下（所有主机的既有布局）；机器布局不同时覆盖此项，
    # 不必改共享模块。
    configDir = lib.mkOption {
      type = lib.types.str;
      default = "${config.users.users.${primaryUser}.home}/Projects/nixos-config";
      description = "本机 flake 仓库路径（用于定期重建与 Niri 配置）";
    };
  };

  imports = [
    ./users.nix
    ./locale.nix
    # Nix 设置 / 镜像源 / overlay 注入的平台无关部分（与 darwin 共享）
    ../../shared/nix.nix
    ../hardware
    ../desktop
    ../virtualization
    ../networking
  ];

  config = {
    # ==========================================
    # Boot
    # ==========================================
    boot.loader.systemd-boot.enable = lib.mkIf (!config.boot.isContainer) (lib.mkDefault true);
    boot.loader.systemd-boot.configurationLimit = lib.mkDefault 10;
    # 菜单停留 1 秒：默认 5 秒纯属等待，1 秒仍够按方向键选中旧代际；
    # 各主机可用 lib.mkForce 覆盖。
    boot.loader.timeout = lib.mkDefault 1;
    # 控制台分辨率取固件支持的最高模式。默认的 "keep" 会沿用固件选的低分辨率
    # （本机实测 128x48 网格），该信号被 4K 显示器放大铺满整屏 → 开机日志字极大；
    # nvidia 接管控制台后切到原生 3840x2160，两段观感不一致。
    boot.loader.systemd-boot.consoleMode = lib.mkDefault "max";
    boot.loader.efi.canTouchEfiVariables = lib.mkIf (!config.boot.isContainer) (lib.mkDefault true);
    # WSL2 内核由 Windows 宿主提供，容器内设置此项无功能影响
    boot.kernelPackages = lib.mkIf (!config.boot.isContainer) pkgs.linuxPackages_latest;

    # 每周切换到本机仓库固定 HEAD 提交和 flake.lock 声明的系统。更新输入由维护者手动完成。
    # 必须显式指向本机 flake：未设 flake 时 nixos-rebuild 回退 classic 路径，
    # 而本机 NIX_PATH 无 nixos-config，每周的 timer 只会反复失败。
    # 各主机 networking.hostName 与 flake 输出属性同名，据此自动选择目标主机。
    system.autoUpgrade = {
      enable = true;
      allowReboot = false;
      upgrade = false;
      # 每周日中午触发一次，避开凌晨无人期。
      dates = "Sun 12:00";
      # 跳过定时器停用期间错过的运行（例如关机）；挂起后恢复仍由 OnCalendar 处理。
      persistent = false;
      flake = "\"git+file://$repo?rev=$rev#${config.networking.hostName}\"";
      flags = [ "--no-update-lock-file" ];
    };

    systemd.services = lib.mkIf config.system.autoUpgrade.enable {
      nixos-upgrade.script = lib.mkBefore ''
        repo=${lib.escapeShellArg config.mySystem.configDir}
        rev=$(git -C "$repo" rev-parse HEAD)
        status=$(git --no-optional-locks -C "$repo" status --porcelain --untracked-files=normal)
        if [ -n "$status" ]; then
          echo "nixos-upgrade: $repo 存在未提交改动，跳过本次定时重建" >&2
          exit 0
        fi
      '';
    };

    # 自动将超过一周的垃圾回收，降低磁盘占用
    nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
    };

    # experimental-features / 镜像源 / 公钥 / allowUnfree / overlay 注入：
    # 平台无关部分在共享模块 ../../shared/nix.nix（darwin 同源），此处只留
    # NixOS 专属增量（trusted-users、GC）。nixpkgs 的 config/nix.nix 会 mkAfter
    # 追加官方源并无条件提供 root 用户，故共享模块不写 cache.nixos.org。
    nix.settings = {
      connect-timeout = 5;
      # 充分利用多核 CPU 加速构建
      max-jobs = lib.mkDefault "auto";
      cores = lib.mkDefault 0;
      # 保留 derivations 和 outputs 的依赖关系，避免重复构建
      keep-outputs = true;
      keep-derivations = true;
      # root 由 nixpkgs 提供，此处只加主用户
      trusted-users = [ primaryUser ];
    };

    # FHS 兼容：所有 NixOS 主机的系统基础（服务器也要跑闭源/预编译二进制）
    programs.nix-ld.enable = true;

    # 预编译浏览器的共享库。agent-browser / Playwright 下载的 Chrome for Testing
    # 没有 RPATH，且 NixOS 没有 apt/dnf/yum —— `install --with-deps` 必然失败。
    # 交给 nix-ld 注入 NIX_LD_LIBRARY_PATH 后，下载来的 Chrome 可直接启动。
    # 清单对应 Chrome 的直接依赖；上游新增依赖时在此补一行。
    programs.nix-ld.libraries = with pkgs; [
      alsa-lib
      at-spi2-core
      cairo
      cups
      dbus
      expat
      fontconfig
      freetype
      gdk-pixbuf
      glib
      gtk3
      libdrm
      libgbm
      libx11
      libxcb
      libxcomposite
      libxcursor
      libxdamage
      libxext
      libxfixes
      libxi
      libxinerama
      libxkbcommon
      libxrandr
      libxrender
      libxshmfence
      nspr
      nss
      pango
      systemdLibs
    ];

    # 系统总线
    services.dbus = {
      enable = true;
      implementation = "broker";
    };

    # 日志上限：journald 默认按磁盘 10% 封顶（1.9 TB 盘约 190 GB）。
    # 持久日志限 1 GB、运行时（/run）限 256 MB，保留足够排查历史。
    services.journald.settings.Journal = {
      SystemMaxUse = "1G";
      RuntimeMaxUse = "256M";
    };

    # 允许非自由软件
    nixpkgs.config.allowUnfree = true;

    # SEGGER J-Link 为 unfree 软件；安装即表示接受 SEGGER 的许可条款
    nixpkgs.config.segger-jlink.acceptLicense = true;

    # xunlei-uos（nixpkgs 的 FHS 包装）仍依赖 GTK2，而 nixpkgs master 已给 gtk+
    # 标记 broken。只放行 gtk+ 本身并静默其 broken 警告，不用 allowBroken 全局
    # 放行其它被标记的包（风险见 docs/quirks.md）。
    nixpkgs.config.problems.handlers."gtk+".broken = "ignore";

    # 允许不安全的包（每条须写明被哪个包需要，并定期复核是否仍有效）
    nixpkgs.config.permittedInsecurePackages = [
      # zotero 10 的运行时 Firefox ESR 140 已于 2026-10-13 EOL（nixpkgs 标记 insecure）
      "firefox-esr-140-bin-unwrapped-140.17.0esr"

      # EIDE（VS Code 扩展）的 unify_builder 目标框架为 net6.0；
      # .NET 6 已于 2024-11 EOL，nixpkgs 标记 insecure。
      "dotnet-runtime-6.0.36"

      # segger-jlink 完整包依赖 Qt4 GUI 库（headless 变体不含 JLinkExe），
      # nixpkgs 将 segger-jlink-qt4 标记 insecure。
      "segger-jlink-qt4-970"
    ];

    # NUR overlay 与自定义包 overlay 由共享模块 ../../shared/nix.nix 统一注入
    # （与 darwin 同源）。此处只加水杉输入法的 Fcitx5 插件：插件加载进 fcitx5
    # 进程，必须按本系统的 nixpkgs 构建，才能与系统上的 Fcitx5 出自同一份
    # （消费方见 ../desktop）。
    nixpkgs.overlays = [
      (final: _prev: {
        msime-fcitx5 =
          let
            # Cargo.lock 里的两个 git 依赖（llama-cpp-rs、tauri-nspanel）上游
            # 没给 outputHashes；缺失时 crane 会退回求值期联网的
            # builtins.fetchGit（allRefs + submodules），慢且不可缓存。
            # 升级 msime 改变 rev 后，用 nix-prefetch-git --fetch-submodules
            # 重算；上游在 platforms/linux/nix 补上后整段可删。
            msimeGitOutputHashes = {
              "git+https://github.com/utilityai/llama-cpp-rs.git?rev=0364f5da1c6a6ee37f507031f116ce4a09b28594#0364f5da1c6a6ee37f507031f116ce4a09b28594" =
                "sha256-7jI4+6tJ6s69ojMeqUbDHbbUfmlMbnecpvWrTM7iLEM=";
              "git+https://github.com/ahkohd/tauri-nspanel?rev=c9ec2130422200f0863b23dfdad02b133a529b07#c9ec2130422200f0863b23dfdad02b133a529b07" =
                "sha256-cyv+i5uhtHNO5YmKnT/fmRO7dT3F9+K/js7ToxZh5DA=";
            };
            msimeCrane = inputs.msime.inputs.crane // {
              mkLib =
                p:
                (inputs.msime.inputs.crane.mkLib p).overrideScope (
                  _craneFinal: cranePrev: {
                    vendorCargoDeps =
                      args:
                      cranePrev.vendorCargoDeps (
                        args // { outputHashes = msimeGitOutputHashes // (args.outputHashes or { }); }
                      );
                  }
                );
            };
            # 与 inputs.msime.overlays.default 等价（同一份 platforms/linux/nix
            # 的 packages），只把 crane 换成带 outputHashes 的那份。
            msimePkgs =
              (import (inputs.msime.outPath + "/platforms/linux/nix") {
                pkgs = final;
                crane = msimeCrane;
                rust-overlay = inputs.msime.inputs.rust-overlay;
              }).packages;
          in
          msimePkgs.msime-fcitx5;
      })

      # NixOS 的 dbus 模块把 services.dbus.packages（默认含 system.path，且同一
      # 包常被多个模块重复追加）逐个写成 <servicedir>；会话总线又通过
      # <standard_session_servicedirs/> 扫描同一 system-path / HM profile，
      # 造成启动时大量 "Ignoring duplicate name"（同一文件被多目录发现，非名字
      # 冲突）。仅在包含 system-path 的调用上对 makeDBusConf 产物裁剪/去重
      # <servicedir>；策略 <includedir> 原样保留。见 dbus-conf-cleanup.py 与
      # docs/quirks.md，上游去重后整段可删。
      (_final: prev: {
        makeDBusConf = prev.lib.makeOverridable (
          args:
          let
            base = prev.makeDBusConf.override args;
            dirs = args.serviceDirectories or [ ];
            hasSystemPath = prev.lib.any (d: prev.lib.hasSuffix "-system-path" (toString d)) dirs;
          in
          if hasSystemPath then
            prev.runCommand "dbus-1" { nativeBuildInputs = [ prev.python3Minimal ]; } ''
              mkdir -p "$out"
              python3 ${./dbus-conf-cleanup.py} ${base} "$out"
            ''
          else
            base
        ) { };
      })
    ];

    # nixos-upgrade.service 以 root 运行且 HOME=/root，读不到用户 ~/.gitconfig，
    # libgit2 因仓库属主非 root 而拒绝访问。必须在系统级 /etc/gitconfig 放开
    # safe.directory，否则 autoUpgrade 每周必然失败。
    programs.git.enable = true;
    programs.git.config.safe.directory = [
      config.mySystem.configDir
    ];

    # SSH（所有 NixOS 主机的基础：服务器也要远程管理）
    services.openssh = {
      enable = true;
      settings = {
        # 允许密码登录：有意为之——SSH 仅用于局域网登录，不暴露公网。
        # server 角色面向不可信网络，会用 mkForce 关掉密码认证改走密钥。
        PasswordAuthentication = true;
        # 禁止root登录
        PermitRootLogin = "no";
      };
    };

    # 键盘布局
    services.xserver.xkb = {
      layout = "us";
    };

    # 系统级包
    environment.systemPackages = with pkgs; [
      wget
    ];

    # EIDE 的 unify_builder 在输出 hex 时硬编码调用 /bin/bash；
    # NixOS 只创建 /bin/sh，这里补一个 /bin/bash 符号链接。
    system.activationScripts.binbash = {
      text = ''
        mkdir -p /bin
        ln -sfn ${pkgs.bashInteractive}/bin/bash /bin/bash
      '';
      deps = [ "binsh" ];
    };

    system.stateVersion = "26.05";
  };
}
