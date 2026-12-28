{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.myHome.gui.omarchy;
  desktopCfg = config.myHome.desktop;

  # 官网品牌 Logo（omarchy.org/brand/omarchy-logo.svg），替代 Arch 图标。
  omarchyIcon = pkgs.fetchurl {
    url = "https://omarchy.org/brand/omarchy-logo.svg";
    hash = "sha256-TQBAPqd5bB/NmhV0+AcgP40X+U18f+kARZY88VA0b3A=";
  };

  omarchyVm = pkgs.writeShellApplication {
    name = "omarchy-vm";
    runtimeInputs = with pkgs; [
      coreutils
      util-linux
      jq
      libnotify
      libvirt
      virt-viewer
    ];
    text = ''
      uri="qemu:///system"; vm="omarchy"; app_id="omarchy-vm"
      lock="''${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR 未设置}/omarchy-vm.lock"
      fail() {
        echo "$*" >&2
        timeout 3 notify-send -u critical "Omarchy" "$*" || true
        exit 1
      }
      focus_vm() {
        [ -n "''${NIRI_SOCKET:-}" ] || return 1
        local id
        id=$(niri msg --json windows | jq -r 'first(.[] | select(.app_id == "omarchy-vm") | .id) // empty') || return 1
        [ -n "$id" ] && niri msg action focus-window --id "$id"
      }
      state=$(LC_ALL=C virsh -c "$uri" domstate "$vm" --reason) || fail "无法读取虚拟机状态"
      case "$state" in
        "shut off"*)
          ;;
        "running"*)
          focus_vm && exit 0
          ;;
        "paused (user)")
          virsh -c "$uri" resume "$vm" >/dev/null || fail "无法恢复虚拟机"
          focus_vm && exit 0
          ;;
        *)
          fail "虚拟机状态为 $state，未操作"
          ;;
      esac
      exec 9>>"$lock"
      flock -n -E 75 9 || {
        flock_status=$?
        if [[ "$flock_status" -eq 75 ]]; then
          exit 0
        fi
        fail "另一个 Omarchy 启动流程正在进行"
      }
      if [[ "$state" == "shut off"* ]]; then
        virsh -c "$uri" start "$vm" >/dev/null || fail "无法启动虚拟机"
      fi
      __EGL_VENDOR_LIBRARY_FILENAMES="${pkgs.mesa}/share/glvnd/egl_vendor.d/50_mesa.json" \
        virt-viewer --class="$app_id" --name="$app_id" --connect "$uri" \
        --auto-resize=always --domain-name "$vm" 9>&- || fail "virt-viewer 启动失败"
    '';
  };
in
{
  options.myHome.gui.omarchy.enable = lib.mkEnableOption "Omarchy 虚拟机一键启动";

  config = lib.mkIf (cfg.enable && desktopCfg.enable) {
    home.packages = [ omarchyVm ];

    xdg.desktopEntries.omarchy-vm = {
      name = "Omarchy";
      exec = "${omarchyVm}/bin/omarchy-vm";
      icon = "${omarchyIcon}";
      terminal = false;
      settings.StartupWMClass = "omarchy-vm";
    };
  };
}
