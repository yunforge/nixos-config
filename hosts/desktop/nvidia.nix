# NVIDIA 驱动 — RTX 3060Ti
# 公共基础在 modules/nixos/hardware/nvidia-base.nix（经 hardware 域聚合进入
# 所有主机），本文件只写这台主机的差异。
{ config, ... }:

{
  # 物理屏（DP-2/DP-3）不覆盖自定义 EDID 固件（drm.edid_firmware）：固件 EDID
  # 会在显示器断电、真实 EDID 读取失败时顶上，连接器始终显示 connected，驱动
  # 从不登记断开 → 上电后不自动重训练 DP 链路 → 黑屏。不覆盖即可恢复正常的
  # 断开/重连流程，显示器物理断电再上电后自动恢复，150Hz 亦由显示器 EDID 原生
  # 声明正常工作。DP-1 是例外：它是 Sunshine 的虚拟输出，没有物理面板，由
  # sunshine.nix 配合成 EDID，并在 Sunshine 服务启动时写 sysfs 强制连接、
  # 停止时断开。
  boot.kernelParams = [
    # 完全禁用动态电源管理。即使设为 0x01（细粒度模式），显示器断开/
    # 休眠后 DP 链路唤醒时 GPU 仍无法正确重新训练 DP 链路，导致黑屏。
    # 桌面插电平台功耗差异可忽略，稳定性优先。
    # 放在主机级而非 nvidia-base：该参数会覆盖 finegrained 经 modprobe.d 注入的
    # 0x02（内核 cmdline 优先级更高），对 PRIME offload 笔记本是有害的。
    "nvidia.NVreg_DynamicPowerManagement=0x00"
    # 物理屏不用 video= 强制模式：video=DP-2:3840x2160@150 会创建 user-defined
    # 模式，显示器唤醒时被 NVIDIA 拒绝报 "User-defined mode not supported" →
    # 黑屏。显示器 EDID 的 DisplayID 块已原生声明 3840x2160@150Hz(1329MHz)，
    # 无需强制即可使用。物理屏也不使用 e 标志强制输出，否则会阻止连接器热插拔
    # 事件，物理断电再上电后 DP 链路无法重新训练 → 黑屏。DP-1 也不用
    # video= 常开：由 sunshine.nix 在服务启动时写 status on、停止时写 off。
    # 禁止内核 VT 控制台超时熄屏，防止触发不必要的 DPMS 状态切换
    "consoleblank=0"
  ];

  # 桌面平台专属: G-Sync（VRR 的 __GL_VRR_ALLOWED=1 由 nvidia-base 统一设置）
  environment.variables = {
    __GL_GSYNC_ALLOWED = "1";
  };

  hardware.nvidia = {
    # 当前架构可用的最新版本 - 稳定分支（电源管理 base 已开）
    package = config.boot.kernelPackages.nvidiaPackages.stable;
    # 595+ 的内核 suspend notifier 只支持 open 内核模块，开启后取代
    # nvidia-suspend/resume/hibernate 三个 /proc 服务，由内核 notifier 保存/恢复 VRAM。
    # 2026-12-21：620.73.04 open 模块在 S3 唤醒时卡死（nv_pm_notifier →
    # nv_drm_suspend_resume → fbcon_switch → DP InfoFrame → GSP RPC 永不返回），
    # systemd-sleep 持锁无法退出、整屏黑；挂起时还报 _memdescAllocInternal
    # NV_ERR_NO_MEMORY。2026-12-25：620.85.02 仍复现，且发现只设 false 并未真正
    # 关闭——nixpkgs 只在 true 时注入 NVreg_UseKernelSuspendNotifiers=1，false 时
    # 不写任何参数，而驱动默认值仍是 1，内核 notifier 继续生效（表现为
    # /proc/driver/nvidia/suspend 不存在、nvidia-sleep.sh 直接 exit 0）。必须再用
    # moduleParams 显式写 0。改回 /proc + systemd 服务路径，见 docs/quirks.md。
    # nixpkgs 对 open 且 >=595 的默认值就是 true，必须写 false，删行不会关闭。
    # 盯住 NVIDIA 修复：上游修复后同时去掉这两行并实测 S3 唤醒正常，同时删除
    # docs/quirks.md 对应条目。RTX 3060 Ti（Ampere）支持 open。
    open = true;
    powerManagement.kernelSuspendNotifier = false;
    moduleParams.nvidia.NVreg_UseKernelSuspendNotifiers = 0;
  };
}
