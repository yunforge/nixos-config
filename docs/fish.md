# Fish Shell

配置位置：`modules/home-manager/common/shell/fish.nix`。

交互式 fish 中设置 `LC_ALL=en_US.UTF-8` 与 `EDITOR=nvim`；PATH 由 `shellInit` 补充（见下）。

## 系统部署别名

| 别名 | 功能 |
|------|--------|
| `updatedp` | 重建 desktop 主机 |
| `updatedplog` | 重建 desktop 并输出详细构建日志 |
| `updatelp` | 重建 laptop 主机 |
| `updatelplog` | 重建 laptop 并输出详细构建日志 |
| `updatewsl` | 重建 WSL 主机 |

## 文件与目录

`ls` / `ll` / `la` / `lla` / `lt` 的参数（icons / colors / git / 排序）来自 `programs.eza`，
配置在 `modules/home-manager/common/shell/default.nix`。模块生成的别名体调 `eza`，参数挂在
`eza` 这条别名上，所以改参数去那里，不要在 `fish.nix` 重写整条别名。

| 别名 | 功能 |
|------|--------|
| `..` / `...` | 上级 / 上上级目录 |
| `ls` / `ll` / `la` / `lla` | eza 增强列表 |
| `lt` | 目录树 |
| `fd` | fd 带 `--hidden`（点文件默认可见，由 `programs.fd.hidden` 生成） |

> `bat` / `cat` 不设别名：bat 的行为由 `programs.bat.config` 决定（见
> `modules/home-manager/common/shell/default.nix`），`cat` 保持系统命令。

## Git

| 别名 | 功能 |
|------|--------|
| `gs` | git status |
| `ga` | git add |
| `gc` | git commit |
| `gp` | git push |
| `gl` | git log 图形化 |

## 磁盘

| 别名 | 功能 |
|------|--------|
| `df` | duf 仅本地磁盘 |
| `duf` | duf 按用量排序 |
| `dufall` | duf 全部磁盘 |
| `dufjson` | duf JSON 输出 |

## 其他

| 别名 / 命令 | 功能 |
|------|--------|
| `cc` | Claude Code，`--dangerously-skip-permissions`（跳过全部权限确认，风险见 `docs/ai.md`） |
| `arch` / `ubuntu` | distrobox 进入对应发行版容器 |
| `cd` / `cdi` | zoxide 跳转 / 交互式选择（由 `programs.zoxide` 的 `--cmd cd` 接管内置 `cd`） |
| `zquery` | zoxide 查询历史目录 |
| `Ctrl` + `o` | 命令选择器（fzf 模糊选择常用命令） |
| `Ctrl` + `g` / `rgf [rg 参数]` | 全文模糊搜索（rg + fzf）：`rgf TODO` 直接搜，`rgf` 不带参数会先提示 pattern；回车用 nvim 跳到命中行，bat 预览高亮该行。按文件名找仍用 `Ctrl` + `t`（fd） |
| `cheat <provider>` | 快捷键速查表（fish / tmux / vim） |
| `lg` | lazygit（由 `programs.lazygit` 的 fish 集成提供，退出时 `cd` 到刚才操作过的目录） |
| `imx` | `picocom -b 115200 --flow n --databits 8 --stopbits 1 --parity n /dev/ttyACM0`（嵌入式模块定义，仅 Linux 工作站） |

## zoxide

`programs.zoxide`（配置在 `modules/home-manager/common/shell/default.nix`）负责装包并注入
shell 集成与补全，无需在 `home.packages` 重复列。

`options = [ "--cmd cd" ]` 让 zoxide **接管内置 `cd`**（不带该选项时才是 `z` / `zi`）：
`cd <真实目录>` / `cd ..` / `cd -` 照常走 fish 原生的 `__zoxide_cd_internal`，只有非目录
参数才交给 zoxide 查库，故 `cd nixos` 这类关键字跳转可用、且 `..` / `...` 别名不受影响。
交互式选择器相应改名 `cdi`。

`_ZO_EXCLUDE_DIRS` 排掉系统目录，免得补全候选混进 `/usr/bin`、`/nix/store`、`/var/log`。
注意两点：该变量是**替换** zoxide 内置的 `$HOME` 默认值而不是追加，故 `$HOME` 要显式
写回；zoxide 只认绝对路径，不展开 `$HOME` / `~`。通配符 `*` 跨越 `/`，`/usr*` 同时覆盖
`/usr` 及其子目录。**没有排 `/etc`**，所以 `/etc/nixos` 能入库；`cd nixos` 通常仍跳去
`~/Projects/nixos-config`，要进 `/etc/nixos` 时直接写绝对路径或看 `cdi` 候选。

`_ZO_FZF_OPTS`（同一模块）给 `cdi` 加目录预览：右侧 50% 用 `eza --tree --level=1`
展开候选目录。zoxide 会把它当作 **FZF_DEFAULT_OPTS 整体替换**，因此配置里抄回了
zoxide 的内置参数（`--exact` / `--no-sort` / `--height=45%` 等），只替换预览；升级
zoxide 后要对照上游默认值。两个易错点：占位符用 `{2..}`（列表每行是
`<score>\t<path>`）；预览的 stdout 是管道，eza 必须用 `--icons=always --color=always`。
另注意预览参数只能用单引号，否则 HM 生成环境变量时会截断。

## PATH 与工具可见性

`programs.fish.shellInit` 用 `fish_add_path` 补入 per-user profile
（`${config.home.profileDirectory}/bin`，见 `modules/home-manager/common/shell/fish.nix`）。
Home Manager 开了 `useUserPackages`，fzf / eza / zoxide / bat / fd 等装在这里，而 fish
**不读 `/etc/profile`**；不补的话，TTY / SSH 等登录式 shell 会报
`fish: Unknown command: fzf`。

Volta 的 `~/.volta/bin` 由 `home.sessionPath` 加入 PATH。Node 不由 Nix 提供：
rebuild 后先 `volta install node@<版本>` 写入全局默认，`node`/`npm` 才会出现在 PATH；
否则 nvim 的 node provider 和直接调用 `node` 的脚本都会失败。Volta 不会在 `cd` 时
自动切换，也不读 `.nvmrc` / `.node-version`；项目版本靠 `package.json` 的 `volta`
字段（`volta pin node@<版本>`），否则用全局默认。`~/.volta/hooks.json` 已把下载源
指向中科大镜像（server 默认不走代理）。

某些启动器用「干净环境 + `fish -l`」起 shell，只传
`/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin`。`shellInit` 在 Linux 上因此补回
`/run/wrappers/bin`、`/run/current-system/sw/bin` 与
`/nix/var/nix/profiles/default/bin`（不存在的目录会被 `fish_add_path` 忽略），
保证 podman / sudo / nix 等系统命令可见。
