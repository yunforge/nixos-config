# 启动日志配置 — 安静模式
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.mySystem.desktop;
in
{
  config = lib.mkIf cfg.enable {
    boot = {
      consoleLogLevel = 3;
      # nvidia_drm.fbdev=1 仅 NVIDIA 主机需要（DRM KMS 提前接管控制台），
      # 随 mySystem.hardware.nvidia.enable 门控，避免带进 AMD/Intel 桌面
      kernelParams = [
        "fbcon=nodefer"
        "console=tty1"
      ]
      ++ lib.optionals config.mySystem.hardware.nvidia.enable [ "nvidia_drm.fbdev=1" ];

      # 硬冻结（桌面无响应、只能按电源键）现场捕获，不自动重启。
      # 根因疑为 NVIDIA 专有驱动挂死，但默认 hung_task_panic=0、panic_on_oops=0
      # 导致卡死时内核只警告不抓 trace，日志又因硬断电损坏 → 无从诊断。
      # 这里保留全 CPU 栈但显式关闭 hung_task_panic：卡顿可能是可恢复的慢 I/O
      # （USB 盘、网络文件系统、FUSE），panic 会把它升级成整机重启并丢失未保存数据，
      # 卡在启动路径时还会变成重启循环。
      # hung_task_warnings 必须显式设为 -1：默认 10 次后内核静默，反而丢掉后续现场。
      # 全部值已在本机内核（7.3.7）确认存在。
      kernel.sysctl = {
        # sysrq=1（当前仅 16）：卡死时可用 Alt+SysRq+REISUB 软重启，避免硬断电损坏 BTRFS/journal
        "kernel.sysrq" = 1;
        "kernel.hung_task_timeout_secs" = 60;
        # 任务挂起时打印全 CPU 栈，但不 panic、不自动重启；由人工按 SysRq/电源键处理
        # （SysRq+W 列 D 状态任务，SysRq+L 抓全 CPU backtrace）
        "kernel.hung_task_panic" = 0;
        "kernel.hung_task_warnings" = -1;
        "kernel.hung_task_all_cpu_backtrace" = 1;
        "kernel.softlockup_all_cpu_backtrace" = 1;
        # 其他原因触发 panic 时 30s 后自动重启（与 hung task 无关）
        "kernel.panic" = 30;
      };
    };

    # TTY 控制台字体 — Terminus 32px 粗体，适配高分屏
    # console.packages 确保字体在 initrd 早期阶段可用
    console = {
      font = "ter-i32b";
      packages = [ pkgs.terminus_font ];
      earlySetup = true;
    };
  };
}
