# NixOS 台式机（KDE Plasma 桌面）— workstation 角色
#
# 系统能力（硬件 / 桌面 / 虚拟化 / 代理）与用户环境（CLI/TUI / 工具链 /
# GUI 应用 / 桌面会话）都由 workstation 角色模块给出默认值；
# 本文件只声明这台主机的真实差异：硬件、显示器与主机专属修复。
{
  config,
  pkgs,
  lib,
  ...
}:
{
  imports = [
    ./hardware.nix
    ./nvidia.nix
    ./edid-reprobe.nix
    ./sunshine.nix
  ];

  networking.hostName = "desktop";
  services.openssh.openFirewall = false;
  networking.firewall.interfaces.eno1.allowedTCPPorts = config.services.openssh.ports;
  nix.settings = {
    max-jobs = 4;
    cores = 5;
  };
  # Moonlight 远程串流（补丁变体，见 pkgs/moonlight-qt 与 docs/quirks.md）
  home-manager.users.${config.mySystem.primaryUser}.myHome.gui = {
    apps.moonlight.enable = true;
    omarchy.enable = config.mySystem.virtualization.enable;
  };
  hardware.i2c.enable = true;
  # NVIDIA open 模块（620.85.02）下 PowerDevil 的 libddcutil 会常驻 watch_displays
  # 线程，经 NVIDIA i2c 适配器轮询 DDC/CI；显示器休眠/断开瞬间该传输会卡在 GSP
  # RPC 并一直持有 RM 全局写锁，KWin 的 modeset 随之阻塞、整屏黑（nvidia-smi 也
  # 卡死）。Plasma 会话禁用 PowerDevil 的 DDC/CI 亮度控制；niri/Noctalia 按需
  # 启动的 ddcutil 进程不受影响。见 docs/quirks.md。
  systemd.user.services."plasma-powerdevil" = {
    overrideStrategy = "asDropin";
    environment.POWERDEVIL_NO_DDCUTIL = "1";
  };

  mySystem = {
    # 两台外接屏：4K 的 ICD GX288UR 接在 DP-2，24" 1080p 的华为 SSN-24 接在 DP-3。
    # 接口名以 `niri msg outputs` / `kwinoutputconfig.json` 实测为准。
    # niri 对未配位置的输出自动排布，这里不钉 position。
    desktop.monitors = [
      {
        # 4K@150Hz 主力屏，分数缩放 1.5（desktop.scale 由此派生，无需重复声明）。
        # EDID 首选模式是 4K60，须显式钉 150Hz。冷启动 EDID 自愈见 edid-reprobe.nix
        name = "DP-2";
        mode = "3840x2160@150.000";
        scale = 1.5;
        # 外接显示器走 DDC/CI 调亮度（本机 hardware.i2c.enable = true）
        ddc = true;
      }
      {
        # Sunshine/Moonlight 的虚拟平板输出：DP-1 没有物理面板，由
        # sunshine.nix 配合成 EDID，并在 Sunshine 服务启动时写 sysfs 强制连接、
        # 停止时断开（平时不常驻）。EDID 首选模式即 2800x1752@120，这里显式
        # 钉住以免 niri 自动挑到别的模式。
        # scale 2.0：2800x1752 按 2x 缩放后逻辑面积约 1400x876，界面大小与平板
        # 握持距离相称。xwayland-satellite 按所有输出里最小的 scale 给 X11 应用，
        # 最小值由 DP-3 的 1.2 决定，DP-1 取 2.0 不影响它。wlr 捕获的是输出缓冲
        # 的完整 2800x1752 物理像素，niri 的逻辑缩放不影响串流分辨率。
        # 流屏不显示状态栏。
        name = "DP-1";
        mode = "2800x1752@120.000";
        scale = 2.0;
        bar = false;
      }
      {
        # 24" 1080p（92 PPI），scale 1.2 而非 1.0：xwayland-satellite 在混合
        # 缩放时按最小 scale 给所有 X11 应用（日志原文 "choosing to give apps
        # the smallest detected scale"），DP-3 若留 1.0 会把 Xft.dpi 压到 96，
        # 微信/Logisim 在 4K 屏上全按 1x 渲染（字号 UI 明显偏小）。取 1.2 是
        # 有意的折中：比 1.5 多出可用空间（本屏 1600x900），4K 屏上的 X11
        # 应用按 1.2 渲染，字号略小于 1.5 但仍远大于 1.0。
        # EDID 首选即 1920x1080@60，无需钉模式（另有 75Hz 模式可用，未钉）。
        # 本屏同样会冷上电读不到真 EDID（stub → 只剩 640x480），自愈见 edid-reprobe.nix
        name = "DP-3";
        scale = 1.2;
        ddc = true;
        # 这块屏不显示状态栏：Noctalia 的 bar 默认每块连着的屏都生成一份，
        # 这里关掉它，状态栏只留在 4K 主力屏（DP-2）。
        # 派生见 modules/home-manager/gui/desktop/linux/niri/noctalia.nix
        bar = false;
      }
    ];
    # 额外注册 niri 会话到 SDDM（programs.niri 会把 niri 加进
    # sessionPackages）。默认会话仍是 Plasma：plasma.nix 用普通赋值
    # 覆盖了 niri 模块与自己各自的 mkDefault "niri"/"plasma"。
    desktop.niri.enable = true;
    # 与 laptop 的真实差异：这台是游戏机，开 Steam 与原神启动器
    desktop.steam.enable = true;
    desktop.animeGames.enable = true;
    # NVIDIA 由主机显式开启（hardware 域的聚合默认值不含它）
    hardware.nvidia.enable = true;
    # WCH USB Single Serial（1a86:55d4，宿主 /dev/ttyACM0）：RDPWindows 启动时
    # 自动直通给 Windows，关闭后自动归还 Linux。见 docs/winapps.md「USB 设备直通」。
    virtualization.usbPassthrough = [
      {
        vmName = "RDPWindows";
        vendorId = "1a86";
        productId = "55d4";
      }
    ];
  };

  # S4 使用 platform 写盘后无人操作会自行唤醒，暂未定位到具体设备，改用 shutdown（写盘后关机，保留原会话恢复）。
  systemd.sleep.settings.Sleep.HibernateMode = "shutdown";

  # Plasma6 模块以 mkDefault 打开了 geoclue2，但本机不使用定位：
  # 系统 geoclue.service 从未被激活，只剩 geoclue-agent 用户单元空转。
  # 普通赋值覆盖上游 mkDefault；代价是依赖定位的部件（如天气）不可用。
  services.geoclue2.enable = false;

  environment.systemPackages = lib.mkIf config.mySystem.virtualization.enable [
    pkgs.windows-vm-media
  ];
}
