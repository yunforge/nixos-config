# Tmux 终端复用器

配置位置：`modules/home-manager/common/tools/tmux.nix` + `tmux/tmux.conf`（按键布局取自 Omarchy；快照插件 tmux-resurrect / tmux-continuum 由 `tmux.nix` 的 `programs.tmux.plugins` 加载，不在 tmux.conf 里）。

前缀键：`Ctrl` + `b`。无前缀的 `Alt` / `Ctrl`+`Alt` 组合可直接操作窗口与面板，无需先按前缀。

## 面板 (Pane)

| 按键 | 功能 |
| --- | --- |
| `Prefix` + `h` / `Alt` + `Enter` | 上下分割 |
| `Prefix` + `v` / `Alt` + `Shift` + `Enter` | 左右分割 |
| `Prefix` + `x` / `Alt` + `Esc` | 关闭当前面板 |
| `Ctrl` + `Alt` + `←/→/↑/↓` | 左 / 右 / 上 / 下 切换面板焦点 |
| `Ctrl` + `Alt` + `Shift` + `←/→/↑/↓` | 左 / 右 / 上 / 下 调整面板大小（步进 5） |

## 窗口 (Window)

| 按键 | 功能 |
| --- | --- |
| `Prefix` + `c` | 新建窗口（继承当前路径） |
| `Prefix` + `r` | 重命名窗口 |
| `Prefix` + `k` | 关闭窗口 |
| `Alt` + `1`…`9` | 切换到第 N 个窗口 |
| `Alt` + `←` / `→` | 上一个 / 下一个窗口 |
| `Alt` + `Shift` + `←` / `→` | 向左 / 向右移动窗口 |

## 会话 (Session)

| 按键 | 功能 |
| --- | --- |
| `Prefix` + `C` | 新建会话 |
| `Prefix` + `R` | 重命名会话 |
| `Prefix` + `K` | 关闭会话 |
| `Prefix` + `P` / `N` | 上一个 / 下一个会话 |
| `Alt` + `↑` / `↓` | 上一个 / 下一个会话 |
| `Prefix` + `d` | 分离（detach）当前会话 |

## 复制模式

| 按键 | 功能 |
| --- | --- |
| `Prefix` + `[` | 进入复制模式 |
| `v` | 开始选择 |
| `y` | 复制并退出 |

## 其他

| 按键 | 功能 |
| --- | --- |
| `Prefix` + `q` | 重载配置 |
| `Prefix` + `?` | 弹出全部快捷键列表 |
| `Prefix` + `z` | 最大化 / 还原当前面板 |

重新连接会话：`tmux attach -t <会话名>`（或 `tmux ls` 查看后附加）。

---

# 会话持久化

Linux 上重启（或注销）后把会话原样带回来：会话 / 窗口 / 面板 / 精确布局 / 每个面板的
cwd / 窗口名，可选连**面板滚动历史**和**白名单程序**（默认 `nvim` `vim` `ssh` `tio`）。

开关与参数（定义在 `modules/home-manager/common/tools/tmux.nix`，默认开启）：

```nix
myHome.cli.tools.tmux.persistence = {
  enable = true;                 # 总开关
  autoRestore = true;            # 手工启动 server 时也让 continuum 尽力恢复
  restoreProcesses = [           # 覆盖默认白名单（写法见下）
    "~nvim->nvim *"
    "~vim->vim *"
    "~ssh->ssh *"
    "~tio->tio *"
  ];
  capturePaneContents = false;   # 是否连滚动历史一起存（快照会随 history-limit 变大）
  saveInterval = 15;             # 定时保存间隔（分钟）
  directory = "${config.home.homeDirectory}/.local/state/tmux/resurrect";
  loginTarget = "graphical-session.target"; # 无图形会话主机（WSL / server）覆盖为 default.target，见下
};
```

## 什么时候会存、什么时候会恢复

```
覆盖              ①登录(tmux-persist.service)  ②定时(tmux-persist-save.timer)
                 ③注销/关机(ExecStop)
存  ──►  <快照目录>/last（纯文本）+ 可选 pane_contents.tar.gz
恢复 ◄──  ①登录时【显式】调用 resurrect 恢复   ②手工启动 server 时 continuum 尽力恢复
```

以上 systemd 路径仅 Linux 适用；macOS 没有这些用户单元，只在手动启动 tmux server 时
由 continuum 尽力恢复。

| 按键 / 命令 | 作用 |
| --- | --- |
| `tmux-persist-save` | 命令行手动保存（没有 server 时安全跳过） |
| `tmux-persist-start` | 手动跑一次"登录恢复"（排错用） |
| `systemctl --user status tmux-persist.service` | 看登录恢复/注销保存的日志 |
| `./tests/tmux-persistence.sh` | 隔离 socket / 快照目录的冒烟测试（需先 switch；覆盖保存、恢复、注销与写入失败） |

恢复后你所在的位置取决于快照里有什么：登录时若快照里存在名为 `main` 的会话，它会被
直接复用；否则恢复完就收掉占位会话。日常建议固定一个主页会话：
`tmux new -A -s main`（不存在就建、存在就接入），重启后能落到同一个会话上。

## 无图形会话主机（WSL / server）的语义差异

WSL 与 server 都没有图形会话，`graphical-session.target` 永远不会激活。因此：

- `modules/home-manager/profiles/wsl.nix` 与 `modules/home-manager/profiles/server.nix`
  把 `loginTarget` 覆盖为 `default.target`，用户 systemd 实例启动时即拉起
  `tmux-persist.service` 并执行登录恢复；用户实例按正常流程停止时执行 ExecStop
  保存并 `kill-server`。
- `hosts/wsl/default.nix` 为默认用户开启 `users.users.<user>.linger`；server 则由
  `modules/nixos/profiles/server.nix` 在 HM 侧 tmux 持久化启用且 `loginTarget` 为
  `default.target` 时开启 linger，让用户实例随系统启动并常驻，不因最后一个登录
  会话结束而停止（否则关掉最后一个终端就会触发 ExecStop，把 tmux server 一并收掉）。

与桌面主机相比有三点不同：

- **关闭终端不等于结束会话**：WSL 终端退出只是 shell 退出；linger 保证用户 systemd
  实例与 tmux server 仍在，重新进入后 `tmux attach` 即可（上游有用户实例被 WSL
  提前终止的已知问题，排查时先看 `systemctl --user is-active tmux-persist`）。
- **`wsl --shutdown` / `wsl --terminate` 不一定走正常停机**：发行版被直接终止时
  ExecStop 可能不执行，只能依赖每 15 分钟的定时快照；重要会话建议关机前手动跑一次
  `tmux-persist-save`。
- **恢复时机是用户实例启动时**，不是每次打开终端。实例常驻期间新开 shell 不会再次
  恢复（server 本来就还在）；需要重放快照用 `tmux-persist-start` 或重启用户实例。

## 维护约束（改这块前先看）

- **登录恢复走显式 `restore.sh`**：continuum 的自动恢复靠本用户 tmux 进程数判断
  "是否还有别的 server"，同时存在的 tmux 客户端会让它静默跳过，不能用于登录路径。
- **进程白名单必须带双引号**：fish 下 `argv[0]` 是解析后的绝对路径，resurrect 默认
  按词匹配不到；`*` 若不经 `eval set` 保留为整项，参数占位符也会失效。模块已为
  `restoreProcesses` 每项自动加引号。
- **不要把 `@resurrect-processes` 设为 `:all:`**：会把当时所有前台进程原样重放
  （包括 `sudo` / `mkfs` 之类），只列白名单。
- **无 server 时禁止保存**：`save.sh` 不检查 server，空 dump 会把空快照写成 `last`；
  `tmux-persist-save` 先用 `list-sessions` 探测并跳过。
- **保存失败要保留 server**：封装脚本用 `bash -e` 传递写入错误；systemd 单元用
  `KillMode = "process"`（`none` 已被弃用），不顺手清掉 cgroup 里的 tmux server。
- **自动保存交给 systemd timer**：HM 把插件排在 `tmux.conf` 之前，状态栏的
  `status-right` 会覆盖 continuum 注入的钩子，故 `@continuum-save-interval = 0`。
- **路径与单元名固定**：快照目录由 `@resurrect-dir` 指向
  `~/.local/state/tmux/resurrect`；单元名用 `tmux-persist.service`，避免 continuum
  去操作 `tmux.service`。resurrect 脚本的 shebang 是 `/usr/bin/env bash`，systemd
  路径一律用 `${pkgs.bash}` 显式调用。
