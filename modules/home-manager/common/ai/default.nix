# AI Agent 能力聚合入口（所有主机共享）
#
# 集中 AI 编程 CLI 工具与 shell 集成，与普通 CLI/TUI 工具分层。
#
# 门控：myHome.ai.enable（与 myHome.cli.enable 解耦，默认 true）；在单台机器
# 关闭 Agent 能力用 lib.mkForce false。
#
# 不在本层：agent-browser / Playwright 的 Chrome 共享库属系统级 nix-ld 补齐，
# 见 modules/nixos/core/default.nix 的 programs.nix-ld.libraries。
{
  lib,
  ...
}:
{
  options.myHome.ai.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = ''
      启用 AI Agent 用户环境（AI 编程 CLI 工具与 shell 集成）。
      与 myHome.cli.enable 解耦：可在保留普通 CLI 工具的同时单独关闭 Agent 能力。
    '';
  };

  imports = [
    ./tools.nix
  ];
}
