# 角色配置：NixOS 服务器（用户层）
#
# 只要 CLI/TUI 与（可选的）开发工具链；明确不启用 GUI 与桌面会话。
# 语言工具链默认仍提供（便于在服务器上直接排查/构建代码）；只跑服务的服务器
# 可在主机文件里 mkForce 关掉 myHome.dev.enable。
{ myLib, ... }:
{
  imports = [
    (myLib.homeProfile {
      platform = ../platform/linux.nix;
      modules = [ ../dev ];
    })
  ];

  myHome.cli.tools.tmux.persistence.loginTarget = "default.target";
}
