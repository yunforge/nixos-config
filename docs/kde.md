# KDE 桌面：Niri 风格自动平铺

`desktop` / `laptop` 默认登录 KDE Plasma。仓库用 **Polonium**（KWin 自动平铺
脚本）把 KDE 的窗口行为拉近 niri：新窗口默认平铺、单窗口半宽居中、方向键焦点
与 niri 同构。

入口：`modules/home-manager/gui/desktop/linux/kwin-tiling.nix`（HM 模块，仅
Plasma 主机启用）。间距沿用同目录的 `kwin-tile-gaps.nix`。

## 为什么不是 Karousel

Karousel 的滚动列布局最像 niri，但其 README 明确「不支持多屏幕」；desktop 是
DP-3 + DP-2 双屏。Polonium 按「桌面 + 输出」维护布局，并直接使用 KWin 6 原生
tile，因此：

- 多屏各自平铺；
- 仓库已有的 `kwin-tile-gaps.nix` 直接生效（它改的就是原生 tile 的 padding）；
- 窗口规则/浮动清单走 Polonium 自己的 `IgnoreWindowClasses`。

## 布局

- 引擎 `BTree` + `Shallow` 插入：广度优先拆分，2 个窗口正好左右各半。
- 单窗口启用 `Ultrawide*`（名字带 ultrawide，代码只判断 root tile 窗口数 == 1）：
  宽度 50%、居中 —— 对应 niri 的 `always-center-single-column` 与
  `default-column-width 0.5`。
- `Borders = 1`（Border Floating Only）：平铺窗口无边框（niri 的
  `border { off }`，焦点指示交给窗饰）；`Mod+T` 把窗口切成 KDE 默认窗口
  （Polonium 的 untiled/floating）后恢复窗饰边框。
- `IgnoreWindowClasses`：上游默认 + `niri/config/windowrules.kdl` 的浮动清单
  （输入法 / 图床 / 看图 / 传文件 / 消息 / 查词 / Anki / 代理 / bilibili …）
  + WinApps 整机会话。Polonium 的逗号分段是**锚定且区分大小写**的正则，所以
  `wechat|WeChat`、`qq|QQ` 两种写法都列了。

## 键位映射

| niri | KDE 实现 |
|------|----------|
| `Mod` + 方向键 | Polonium `Activate Above/Below/Left/Right` |
| `Mod` + `Shift` + 方向键 | Polonium `Place Window Above/Below/Left/Right` |
| `Mod` + `-` / `=` | Polonium `Resize Tile Left/Right`（宽度 -/+） |
| `Mod` + `Shift` + `-` / `=` | Polonium `Resize Tile Down/Up`（高度 -/+） |
| `Mod` + `[` / `]` | Polonium `Place Window Left/Right`（窗口移到左 / 右相邻 tile） |
| `Mod` + `Shift` + `Return` | 自定义命令快捷键，启动 Brave（`~/Apps/Brave/launch.sh`） |
| `Mod` + `T` | Polonium `Toggle Tiling on Active Window`（平铺 ↔ KDE 默认窗口） |
| `Mod` + `F` | KWin 原生 `Window Maximize`（KDE 无「列」概念；`Mod+M` 已解绑，不再触发最大化） |
| `Mod` + `Ctrl` + `F` | KWin 原生 `Window Fullscreen` |
| `Mod` + `Q` | KWin 原生 `Window Close`（原本就是 Meta+Q） |
| `Mod` + `U` / `I` | KWin 原生 `Switch to Next/Previous Desktop` |
| `Mod` + `Ctrl` + `U` / `I` | KWin 原生 `Window to Next/Previous Desktop` |
| `Mod` + `Ctrl` + `1..9` | KWin 原生 `Window to Desktop 1..9` |
| `Mod` + `1..9` | KWin 原生 `Switch to Desktop 1..9`（默认已是 Meta+1..9） |
| `Mod` + `O` | KWin **Overview 概览**（原生默认 Meta+W，这里加绑 Meta+O；网格视图是 Meta+G） |

`Mod+O`（niri 的 `toggle-overview`）落到 KDE 的 **Overview** 效果：把当前桌面
的窗口铺成实时缩略图，顶部有虚拟桌面条，可点击聚焦、拖动窗口到其他桌面、按
名称过滤。它与「网格视图」（`Grid View`，Meta+G，只列当前桌面窗口）不同。KDE
没有单独的 Desktop Grid 效果（已被 Overview 取代），所以 Overview 是最接近
niri overview 的原生实现。实现方式与其它原生动作相同：激活脚本经 KGlobalAccel
把 `Overview` 动作的快捷键设为 `Meta+O`（同时保留原生 `Meta+W`）。

未迁移：`Mod+W`（分列的标签页显示）、`Mod+Ctrl+O`（恢复不透明度）。
Polonium 的布局模型没有「列」的概念，这些键没有一一对应的动作，留待后续按
实际使用取舍。

`Mod+F`（niri 的 `maximize-column`）在 KDE 没有列可最大化，落到 KWin 原生
`Window Maximize`。`Mod+M`（niri 的 `maximize-window-to-edges`）已按要求解绑，
不再触发最大化——`Window Maximize` 只保留 `Meta+F`。

`Mod+[ / ]`（niri 的 consume/expel）没有一对一映射：Polonium 把窗口推进
相邻位置靠 BTree 的 Place，所以这两个键绑定到 `Place Window Left/Right`，
并与 `Mod+Shift+方向键` 共用同一动作（桌面主机同时保留两套键位）。

`Mod+Shift+Return` 在 niri 里启动 Zen；KDE 里同一键位改为启动 Brave。

## Brave 启动快捷键

`Mod+Shift+Return` 执行 `~/Apps/Brave/launch.sh`。Brave 不在仓库声明
（`~/Apps` 自维护，见 `docs/quirks.md`），因此不走 `home.packages`，而是用
KDE 6 的「自定义命令快捷键」：

- `home.file` 声明 `~/.local/share/applications/brave-launch.desktop`，带
  `X-KDE-GlobalAccel-CommandShortcut=true`，`Exec` 指向 `launch.sh`；
- kglobalacceld 把这类 desktop 解析成组件（组件名 = desktop 文件名），
  动作名固定为 `_launch`；
- 但 kglobalacceld **不会在启动时自动扫描**这类 desktop（源码里只在
  `doRegister` / `getComponent` 时创建 `KServiceActionComponent`）。所以激活
  脚本先 `kbuildsycoca6`，再照 KCM 新建命令的做法 `doRegister` 一个哑动作并
  `unregister` 触发解析，最后 `setShortcut` 绑定 `Meta+Shift+Return`。

## 为什么激活脚本要动 KGlobalAccel

两处冲突靠 KWin 脚本自己解决不了：

1. **原生快速铺放**（`Window Quick Tile Left/Right/Top/Bottom`）默认占着
   Meta+方向键，和 Polonium 的焦点快捷键同键。脚本只能注册新动作，不能解绑
   KWin 原生动作，必须在 KGlobalAccel 层清空。
2. **KWin 缩放**（`view_zoom_in/out`、`view_actual_size`）默认占着 Meta+- / = / 0，
   与 niri 的列宽/高度键冲突，模块把它们挪到 Meta+Alt+- / = / 0。

`Window to Next/Previous Screen` 原本占 Meta+Shift+方向键（与 Polonium 的
`Place` 冲突），改到 Meta+Shift+Alt+方向键；`Edit Tiles` 的 Meta+T 让给
Polonium 的平铺/KDE 默认窗口切换。

写入方式：

- 普通 KDE 会话（KGlobalAccel 在跑）：用 `gdbus` 调
  `org.kde.KGlobalAccel.setShortcut`，flags = `SetPresent | NoAutoloading`（6），
  直接改运行中的快捷键并让守护进程写回 `kglobalshortcutsrc`。
- niri 会话里 rebuild（没有 KGlobalAccel）：退化为直接写
  `kglobalshortcutsrc`，下一次 Plasma 登录读取；此时也不会有守护进程用旧内存
  值覆盖它。

## 生效时机与迭代

- **原生快捷键**：模块激活时立即生效。HM activation 若早于 KWin
  （KGlobalAccel 尚未就绪），脚本会退化写 `kglobalshortcutsrc`，由 KWin 启动
  时读取；随后 KDE autostart（`~/.config/autostart/kwin-tiling-shortcuts.desktop`）
  会再跑一次同一脚本（幂等），补上运行中的 `setShortcut`。
- **Brave 自定义命令**：必须等 KGlobalAccel 可用后显式 `doRegister` 才会创建
  组件，所以依赖同一个 autostart 完成注册与绑键；KGlobalAccel 运行中即时
  生效，无需注销。
- **Polonium 自身**（脚本加载、`[Script-polonium]` 配置、补丁后的默认键位）：
  在 KWin 启动时读取，**需要注销后重新登录 KDE**。`qdbus … reconfigure` 只让
  已加载脚本重读状态，不会重新加载 Polonium。
- 修改引擎 / 布局参数：直接改模块里的 `scriptConfig`（写进
  `kwinrc [Script-polonium]`），或在系统设置 → KWin 脚本 → Polonium 的配置页
  里试，确定后再回写仓库。
- Polonium 的默认方向键是在构建期用 `substituteInPlace --replace-fail` 改
  `shortcuts.qml` 的：一旦上游改了键位文本，构建会失败并指出是哪条替换，按新
  文本更新即可，不会静默失效。

## 平铺 ↔ 浮动的已知问题与补丁

Polonium 1.2.2 的 `Toggle Tiling` 只把窗口从自己的布局树移除，真正从 KWin tile
摘除并恢复窗饰是在随后的 `buildLayout` 里做的。当被切换的窗口是**该屏幕最后
一个 tile** 时，KWin 子 tile 的延迟析构会先把它重新塞回根 tile，等 `buildLayout`
处理 untiled 列表时它的 tile 已不在 `tileMap` 中，于是既不 unmanage 也不调用
`setUntiledProps` —— 结果是窗口浮出后仍是整屏 tile 大小、没有标题栏，看起来像
“普通的浮动块”。

`kwin-tiling.nix` 在构建期给编译产物 `main.mjs` 的 toggle untiling 分支加了两行：
立即 `window.tile.unmanage(window)` + `setUntiledProps(window)`，先把窗口从 KWin
tile 里摘出来并恢复 KWin 默认窗饰/层级，随后的 `buildLayout` 再走正常 untiled
路径（几何由 KWin 的 `requestTile(nullptr)` 还原）。根因与移除条件见
`docs/quirks.md`。

## 平铺动画（Animated Tiling 效果）

KWin 6.8 原生只给「最大化/还原」做动画，平铺相关的几何变化（`Mod+T` 浮出、
交换位置、平铺重排）是瞬时跳变；上游的 tiling 动画 MR 尚未进版。因此
`kwin-tiling.nix` 引入第三方脚本化效果 **Animated Tiling** 补足：

- 来源：`microsoftruinseverything456/KDE-Animated-Tiling`，用 `fetchFromGitHub`
  按 rev 钉住，许可证 GPL-3.0-or-later；只装 `package/`（metadata + contents），
  不带 tests/tools。升级改派生里的 `rev` 与 `hash`。
- 机制：监听 `windowFrameGeometryChanged`，用 `animate()` 的
  `Effect.Translation` / `Effect.Size` / `Effect.Clip` 把「一步到位」的移动/缩放
  渲染成滑动；增长边缘用 `Clip` 裁剪避免拉伸，缩放用 `CrossFadePrevious`
  淡化旧内容；用户手动拖动（`window.move/resize`）与离屏变更跳过。
- 只动画渲染层，应用拿到的仍是最终几何，不会触发应用内部重排。
- 安装：挂到 `~/.local/share/kwin/effects/animatedtiling`，并在
  `kwinrc [Plugins] animatedtilingEnabled=true` 启用。KWin 只在启动时发现新
  效果，**首次安装需注销重登**。
- 开/关窗动画仍由 KWin 自带的 `scale` 效果负责（`[Effect-scale]` 可调时长与缩放
  比）；桌面切换沿用 `slide`。动画速度跟随系统设置「常规行为 › 动画速度」，
  选「立即」即关闭。
- 想关掉平铺几何动画：把 `[Plugins] animatedtilingEnabled` 设为 `false` 后注销
  重登（或删掉 `home.file` 里对效果目录的挂载）。
- 上游展望：KWin 的 tiling 几何动画进版后，可移除该效果。