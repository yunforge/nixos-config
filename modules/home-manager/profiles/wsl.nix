# 角色配置：WSL（NixOS-WSL）
#
# 无 Linux 桌面会话，也不装 GUI 应用（WSLg 只承载零星 Windows 侧窗口，
# 本仓库不在 WSL 里跑 Linux GUI 应用）。公共 CLI/TUI 与语言工具链照常。
{ myLib, ... }:
{
  imports = [
    (myLib.homeProfile {
      platform = ../platform/linux.nix;
      modules = [ ../dev ];
    })
  ];

  # WSL 没有图形会话，graphical-session.target 永远不会被激活。tmux 会话持久化
  # 的登录自启/注销保存都挂在 loginTarget 上，若不改就会永不执行（只剩定时快照）。
  # default.target 是用户 systemd 实例启动时必达的 target，WSL 下用它；
  # 用户实例常驻（关终端不停止）由 hosts/wsl/default.nix 的 linger 保证。
  myHome.cli.tools.tmux.persistence.loginTarget = "default.target";
}
