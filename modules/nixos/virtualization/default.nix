# QEMU/KVM + libvirtd 虚拟化模块
#
# 消费者：virt-manager/virt-viewer 手动使用，以及 WinApps（Windows 应用独立窗口接入，
# 见 modules/home-manager/gui/desktop/linux/winapps.nix）。Windows 11 需要 swtpm（TPM 2.0）与
# nixpkgs 默认携带的 OVMF（Secure Boot），二者均已在此模块就位。
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.mySystem.virtualization;

  # virgl 3D 加速下 QEMU 要在宿主 GPU 上建 EGL 上下文，除 libvirt 为 <gl>
  # 动态补的 /dev/dri/renderD* 外还需要 NVIDIA 的字符设备；缺了会 EGL_NOT_INITIALIZED。
  # 注意：本机 cgroup v2 上 libvirt 并未挂 device BPF（scope 的 cgroup.controllers
  # 里没有 device），这份 ACL 实际未被强制执行，属于兜底；SPICE 3D 黑屏的真因见
  # docs/quirks.md「SPICE 3D 在本机 NVIDIA 专有驱动上必然黑屏」。
  nvidiaDeviceAcl = lib.optionalString config.mySystem.hardware.nvidia.enable ''
    , "/dev/nvidiactl", "/dev/nvidia0", "/dev/nvidia-modeset",
      "/dev/nvidia-uvm", "/dev/nvidia-uvm-tools"
  '';
in
{
  options.mySystem.virtualization.usbPassthrough = lib.mkOption {
    type = lib.types.listOf (
      lib.types.submodule {
        options = {
          vmName = lib.mkOption {
            type = lib.types.str;
            description = "libvirt 域名称，须与 `virsh list --all` 一致";
          };
          vendorId = lib.mkOption {
            type = lib.types.strMatching "[0-9a-fA-F]{4}";
            description = "USB 设备厂商 ID（4 位十六进制，如 1a86）";
          };
          productId = lib.mkOption {
            type = lib.types.strMatching "[0-9a-fA-F]{4}";
            description = "USB 设备产品 ID（4 位十六进制，如 55d4）";
          };
        };
      }
    );
    default = [ ];
    description = ''
      随虚拟机启停自动移交的 USB 设备列表（按 vid:pid 匹配）。
      写入域持久配置的 USB hostdev 带 startupPolicy='optional'：VM 启动时设备在就
      从宿主机解绑并直通，设备不在则跳过；VM 关闭时自动还给宿主机。
    '';
  };

  config = lib.mkIf cfg.enable {
    programs.virt-manager.enable = true;

    environment.systemPackages = with pkgs; [
      virt-viewer
      # 主机目录共享给 Windows 客户机（virtiofs）的守护进程
      virtiofsd
    ];

    virtualisation.libvirtd = {
      enable = true;
      # 开机不自动恢复“关机前仍在运行”的虚拟机；关机时改为正常关闭而非挂起，
      # 避免留下 stale 的 managed-save 镜像（NixOS 默认 onBoot=start / onShutdown=suspend）。
      onBoot = "ignore";
      onShutdown = "shutdown";
      qemu = {
        package = pkgs.qemu_kvm;
        swtpm.enable = true;
        # 主机目录共享给 Windows 客户机（virtiofs）需要 vhost-user 后端可执行文件；
        # 否则 virsh/virt-manager 建 virtiofs 共享时报 "virtiofsd not found"
        vhostUserPackages = [ pkgs.virtiofsd ];

        verbatimConfig = ''
          namespaces = []
          cgroup_device_acl = [
            "/dev/null", "/dev/full", "/dev/zero",
            "/dev/random", "/dev/urandom",
            "/dev/ptmx", "/dev/kvm", "/dev/net/tun"${nvidiaDeviceAcl}
          ]
        '';
      };
    };

    virtualisation.spiceUSBRedirection.enable = true;

    networking.firewall.trustedInterfaces = [ "virbr0" ];

    boot.extraModprobeConfig = ''
      options kvm_intel nested=1
    '';

    # 把 usbPassthrough 声明同步进各 VM 的持久域配置。
    #
    # 为什么是同步持久 XML 而不是 libvirt qemu.d hook：官方明确禁止 hook 回调
    # libvirt（daemon 正在等 hook 退出，调用 virsh 会死锁）。把带
    # startupPolicy='optional' 的 hostdev 写进持久 XML 后，启停移交完全由 libvirt
    # 在启动/关闭阶段自己完成：启动时设备存在就解绑宿主驱动并直通（managed='yes'），
    # 不存在就按 optional 丢弃、不阻塞 VM 启动；关闭时自动重新绑定宿主驱动。
    #
    # 只改 --config（不碰运行中的状态）：VM 正在运行时，新配置在下次启动生效。
    systemd.services.libvirt-usb-passthrough = lib.mkIf (cfg.usbPassthrough != [ ]) {
      description = "把配置的 USB 设备持久直通给 libvirt 虚拟机（启动接管、关闭归还）";
      wantedBy = [ "multi-user.target" ];
      after = [ "libvirtd.service" ];
      wants = [ "libvirtd.service" ];

      path = [
        pkgs.coreutils
        pkgs.gawk
      ];

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };

      script = ''
        set -u
        export LIBVIRT_DEFAULT_URI="qemu:///system"
        virsh=${lib.escapeShellArg "${config.virtualisation.libvirtd.package}/bin/virsh"}

        failed=0

        ensure_hostdev() {
          local vm="$1" vid="$2" pid="$3" xml tmp

          if ! xml=$("$virsh" dumpxml --inactive "$vm" 2>/dev/null); then
            echo "libvirt-usb-passthrough: 找不到虚拟机 $vm，跳过 $vid:$pid" >&2
            return 0
          fi

          # 已在持久配置里（同 vid:pid 的 USB hostdev）就不重复添加
          if printf '%s\n' "$xml" | awk -v vid="$vid" -v pid="$pid" '
            /<hostdev[^>]*type=.usb./ { block = $0; next }
            block != "" {
              block = block "\n" $0
              if (/<\/hostdev>/) {
                if (block ~ ("<vendor[^>]*id=.0x" vid "[^>]*/>") &&
                    block ~ ("<product[^>]*id=.0x" pid "[^>]*/>")) found = 1
                block = ""
              }
            }
            END { exit(found ? 0 : 1) }
          '; then
            echo "libvirt-usb-passthrough: $vm 已包含 $vid:$pid，跳过"
            return 0
          fi

          tmp=$(mktemp)
          cat > "$tmp" <<XML
        <hostdev mode='subsystem' type='usb' managed='yes'>
          <source startupPolicy='optional'>
            <vendor id='0x$vid'/>
            <product id='0x$pid'/>
          </source>
        </hostdev>
        XML

          if ! "$virsh" attach-device "$vm" "$tmp" --config; then
            echo "libvirt-usb-passthrough: 把 $vid:$pid 写入 $vm 失败" >&2
            failed=1
          else
            echo "libvirt-usb-passthrough: 已把 $vid:$pid 写入 $vm（下次启动自动直通）"
          fi
          rm -f -- "$tmp"
        }

        ${lib.concatMapStringsSep "\n" (
          d:
          "ensure_hostdev ${lib.escapeShellArg d.vmName} ${lib.escapeShellArg (lib.toLower d.vendorId)} ${lib.escapeShellArg (lib.toLower d.productId)}"
        ) cfg.usbPassthrough}

        exit "$failed"
      '';
    };
  };
}
