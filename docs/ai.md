# AI Agent 用户环境

`modules/home-manager/common/ai/` 聚合 AI / Agent 用户环境，与普通 CLI/TUI 工具
（`common/tools/`）分层；由 `common/default.nix` 导入，所有主机共享。

## 目录与职责

| 文件 | 职责 |
|------|------|
| `common/ai/default.nix` | 定义 `myHome.ai.enable`，导入 `tools.nix` |
| `common/ai/tools.nix` | 安装 AI CLI，追加 fish shell 集成 |

## 门控

`myHome.ai.enable` 默认 `true`，与 `myHome.cli.enable` 解耦；可在单机用
`lib.mkForce false` 关闭。

## 本层内容

- **CLI**：`claude-code`（`claude`）、`pi-coding-agent`、`codex`、`herdr`。
- **fish 集成**：
  - `cc` = `claude --dangerously-skip-permissions`，**跳过 Claude Code 的全部权限确认**。
    只应在可信目录、受控任务中使用，不要当默认 `claude`。
  - 每个交互式 fish 启动时，若 `~/.config/atria/env.fish` 存在则 source（Agent API 密钥；
    文件在 git 外，不入库）。

`claude-cli://` 深链的 MIME 默认程序不写死在仓库里，由桌面「默认应用」设置管理。

## 不在本层管理

- MCP 服务器（仓库根 `.mcp.json`）与 skill（`~/.agents/skills/`、`~/.claude/skills/`）
  由各工具自行读取，不走 `myHome.ai.enable`。
- `agent-browser` / Playwright 的 Chrome 共享库属系统级 nix-ld 补齐，见
  `modules/nixos/core/default.nix` 的 `programs.nix-ld.libraries`。
