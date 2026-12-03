# Sunshine + Moonlight 虚拟平板输出（仅 desktop）
#
# Niri 26.04 没有原生虚拟输出，这里用一块不接线的 DP-1 顶替：
#   - drm.edid_firmware=DP-1:edid/sunshine-tablet.bin 给连接器一份合成 EDID
#     （2800x1752@120，CVT-RBv2，641.09 MHz；生成器见 sunshine-edid.py）；
#   - video=DP-1:e 强制启用该连接器，使 niri 能看到它；
#   - Sunshine 固定 capture=wlr、encoder=nvenc、output_name=DP-1。
# 物理屏 DP-2/DP-3 不受影响：本文件只给 DP-1 配 EDID/video，nvidia.nix 里
# 不覆盖物理屏 EDID 的约束仍然成立。
#
# wlr 捕获走 niri 的 Wayland 会话（wlr-screencopy），不需要 CAP_SYS_ADMIN。
# NVENC 需要 libcuda.so.1：NixOS 的 NVIDIA 驱动在 /run/opengl-driver/lib，
# 不在默认 loader 路径里，因此只给 Sunshine 用户服务注入该目录。
#
# 防误捕：启动前用 ExecStartPre 要求 NIRI_SOCKET 可用的 Niri IPC 报告 DP-1
# 已启用且当前模式为 2800x1752@120，不满足就让服务失败；Desktop 应用在每次
# 开流前用同一脚本再检查一次。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  edid =
    pkgs.runCommand "sunshine-tablet-edid"
      {
        nativeBuildInputs = [
          pkgs.python3
          pkgs.v4l-utils
        ];
      }
      ''
        mkdir -p "$out/lib/firmware/edid"
        python3 ${./sunshine-edid.py} > "$out/lib/firmware/edid/sunshine-tablet.bin"
        edid-decode --check "$out/lib/firmware/edid/sunshine-tablet.bin"
      '';

  # ExecStartPre / prep-cmd 在用户服务里运行，而 Sunshine 模块把 PATH 设为 null，
  # 所以这里全部用绝对路径。
  #
  # wlr 捕获依赖正在运行的 Niri，因此只接受可用的 active Niri IPC：DP-1 必须
  # 已启用且当前模式是目标模式。没有 NIRI_SOCKET 或 niri msg 不可达时直接失败，
  # 不再回退到 sysfs（sysfs 看不到“当前模式”，也不代表 wlr 后端可用）。
  requireDp1 = pkgs.writeShellScript "sunshine-require-dp1" ''
    set -eu
    niri=${config.programs.niri.package}/bin/niri
    jq=${pkgs.jq}/bin/jq

    if [ -z "''${NIRI_SOCKET:-}" ]; then
      echo "sunshine: no active Niri session (NIRI_SOCKET unset); wlr capture requires Niri" >&2
      exit 1
    fi
    if ! outputs=$("$niri" msg -j outputs 2>/dev/null); then
      echo "sunshine: cannot query active Niri via NIRI_SOCKET=$NIRI_SOCKET" >&2
      exit 1
    fi
    if printf '%s' "$outputs" | "$jq" -e '
      .["DP-1"] as $o
      | select($o != null and $o.current_mode != null)
      | $o.modes[$o.current_mode] as $m
      | select($m.width == 2800 and $m.height == 1752 and $m.refresh_rate == 120000)
      | true
    ' >/dev/null; then
      exit 0
    fi
    echo "sunshine: active Niri has no enabled DP-1 at 2800x1752@120000; refusing to start" >&2
    exit 1
  '';

  # 把 Niri 焦点切到指定输出。Niri 的新窗口开在当前聚焦的输出上，而串流只
  # 捕获 DP-1：启动 Steam 前必须先把焦点挪到 DP-1，否则 Steam 与游戏的窗口会
  # 落在物理屏上，平板端只能看到空桌面。输出不存在或 IPC 不可达时非零退出
  # （prep-cmd 非零会中止本次启动）。
  focusOutput = pkgs.writeShellScript "sunshine-focus-output" ''
    set -eu
    ${config.programs.niri.package}/bin/niri msg action focus-monitor "$1"
  '';

  # 记住开流前聚焦的输出，再把焦点挪到 DP-1。串流结束时 focus-restore 读回
  # 该记录并把焦点还回去。Sunshine 的 undo 是独立命令，拿不到 do 阶段的 shell
  # 变量，只能落到运行目录下的临时文件；记录不到时 restore 什么都不做。
  # Sunshine 服务 PATH 为 null，这里全部用绝对路径。
  stateFile = "\"\${XDG_RUNTIME_DIR:-/tmp}/sunshine-steam-prev-output\"";
  focusTablet = pkgs.writeShellScript "sunshine-steam-focus-tablet" ''
    set -eu
    prev=$(${config.programs.niri.package}/bin/niri msg -j focused-output | ${pkgs.jq}/bin/jq -r '.name')
    ${focusOutput} DP-1
    printf '%s' "$prev" > ${stateFile}
  '';
  focusRestore = pkgs.writeShellScript "sunshine-steam-focus-restore" ''
    prev=$(${pkgs.coreutils}/bin/cat ${stateFile} 2>/dev/null || true)
    if [ -n "$prev" ] && [ "$prev" != "DP-1" ]; then ${focusOutput} "$prev"; fi
    ${pkgs.coreutils}/bin/rm -f ${stateFile}
  '';

  # Sunshine 用户服务的 PATH 为 null，Steam 只能用绝对路径。Steam 走 XWayland，
  # 服务环境里的 DISPLAY 继承自用户会话管理器。大屏模式由 steam:// 协议唤起。
  steam = "${config.programs.steam.package}/bin/steam steam://open/bigpicture";
in
{
  hardware.display.edid.packages = [ edid ];
  hardware.display.outputs."DP-1" = {
    edid = "sunshine-tablet.bin";
    mode = "e";
  };
  # EDID 在 nvidia-drm 探测连接器时就要可读；同时放进 initrd 与 stage-2
  # firmware 目录，避免早期加载时 firmware_class 还找不到文件。
  boot.initrd.extraFirmwarePaths = [ "edid/sunshine-tablet.bin" ];

  services.sunshine = {
    enable = true;
    # wlr 捕获走 Niri 的 Wayland 协议，不需要 CAP_SYS_ADMIN。
    # openFirewall 会连带放行 TCP 47990（Web UI）；这里改为只开 Moonlight 的
    # 固定端口（base 47989），Web UI 仅本机访问。
    openFirewall = false;
    settings = {
      # 禁用系统托盘，规避 tray_update 在 RTSP 流启动时死锁（upstream #2778）
      system_tray = "disabled";
      capture = "wlr";
      encoder = "nvenc";
      output_name = "DP-1";
      upnp = "disabled";
      # Web UI 仅本机访问；Moonlight 配对仍在局域网内直连流端口
      origin_web_ui_allowed = "pc";
    };
    # Moonlight 的 Desktop 应用：进入串流前再校验一次输出，DP-1 在启动后被
    # niri 禁用/改模式时也会中止本次启动（prep-cmd 非零）。应用列表因此由 Nix
    # 声明，Web UI 里不再增删应用。
    applications.apps = [
      {
        name = "Desktop";
        prep-cmd = [
          { do = "${requireDp1}"; }
        ];
      }
    ]
    # Steam 大屏模式：给平板端一个可直接进入的客厅界面，游戏从这里启动。
    # 仅在 Steam 启用时追加：未启用时 programs.steam.package 是裸的 pkgs.steam，
    # 而非本机装到系统里的那个包。
    ++ lib.optional config.mySystem.desktop.steam.enable {
      name = "Steam";
      cmd = steam;
      # Steam 自身不退出，Sunshine 在开流前启动它后不等待进程结束
      "auto-detach" = "true";
      # prep-cmd 按顺序执行：先校验 DP-1，再把 Niri 焦点挪到 DP-1，这样
      # 随后启动的 Steam（及其启动的游戏）窗口都开在虚拟屏上。
      # undo 逆序执行：串流结束时把焦点还给开流前的那块屏。
      prep-cmd = [
        { do = "${requireDp1}"; }
        {
          do = "${focusTablet}";
          undo = "${focusRestore}";
        }
      ];
    };
  };

  networking.firewall = {
    # TCP：控制/HTTPS/RTSP；不含 47990（Web UI）
    allowedTCPPorts = [
      47984
      47989
      48010
    ];
    # UDP：视频/音频/控制/麦克风/RTSP
    allowedUDPPorts = [
      47998
      47999
      48000
      48002
      48010
    ];
  };

  # NVENC 在 NixOS 上默认找不到 libcuda.so.1；只给 Sunshine 用户服务注入驱动
  # 目录，不污染全局环境。
  systemd.user.services.sunshine = {
    environment.LD_LIBRARY_PATH = "/run/opengl-driver/lib";
    serviceConfig.ExecStartPre = [ "${requireDp1}" ];
  };
}
