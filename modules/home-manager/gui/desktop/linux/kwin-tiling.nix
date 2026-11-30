# KDE 桌面的 Niri 风格自动平铺（Polonium + KWin 原生 tile）
#
# 目标：KDE 会话里新窗口默认平铺，并尽量复用 niri 的平铺快捷键。
#
# 为什么是 Polonium，而不是更接近 niri 的 Karousel：
#   Karousel（滚动列布局）在 README 里明确「不支持多屏幕」，桌面主机是 DP-3 + DP-2
#   双屏；Polonium 是 Plasma 6 的自动平铺脚本，按「桌面 + 输出」分别维护布局，
#   且直接使用 KWin 6 的原生 tile。因此仓库里已有的 kwin-tile-gaps.nix
#   （给原生 tile 补 8px 间距）继续生效，不需要第二套间距实现。
#
# 两件事必须分开处理：
#   1. 脚本自身的快捷键：Polonium 的 ShortcutHandler 在首次注册时会把 sequence
#      写进 kglobalshortcutsrc，之后以配置为准。所以这里在构建期把上游默认的
#      H/J/K/L 键位替换成 niri 的方向键，避免「第一次登录是旧键位、以后再也改不掉」。
#   2. KWin 原生快捷键：Meta+方向键被原生「快速铺放」占着，脚本无法解绑，必须
#      通过 KGlobalAccel 的 D-Bus setShortcut 清掉；Meta+- / = 被 KWin 缩放占用，
#      也一并挪走。setShortcut 用 flags=6（SetPresent | NoAutoloading），直接把新值
#      写进运行中的 kglobalacceld，并让它在 500ms 后落到 kglobalshortcutsrc。
#      不在运行中的 KDE 会话（例如在 niri 里 rebuild）则退化为直接写配置文件，
#      下一次 Plasma 登录读取。
#
# ⚠ Polonium 的脚本配置在 KWin 启动时读取，改完需要注销/重新登录 KDE 才生效；
#   原生快捷键的修改在上面的激活脚本里已经即时生效。
#
# 平铺动画：KWin 6.8 原生没有「平铺几何变化」动画（上游 tiling 动画 MR 尚未进版），
# Win+T 浮出、交换位置、平铺重排都是瞬时跳变。这里引入第三方脚本化效果
# Animated Tiling（GPL-3.0-or-later，按 rev 钉住），把「一步到位」的移动/缩放
# 渲染成滑动过渡；开关窗动画仍由 KWin 自带 scale 效果负责。效果在 KWin 启动时
# 发现，首次安装需注销重登。
#
# niri 键位映射（详见 docs/kde.md）：
#   Mod+方向键           → 焦点移动
#   Mod+Shift+方向键     → 把窗口推进相邻 tile
#   Mod+[ / ]            → 把窗口移到左 / 右相邻 tile（Polonium Place）
#   Mod+- / =            → tile 宽度 - / +
#   Mod+Shift+- / =      → tile 高度 - / +
#   Mod+T                → 平铺 / KDE 默认窗口切换（Polonium: Toggle Tiling）
#   Mod+F                → KWin 原生最大化（KDE 无「列」概念；Mod+M 已解绑）
#   Mod+Ctrl+F           → KWin 原生全屏
#   Mod+Q                → KWin 原生关闭（原本就是 Meta+Q）
#   Mod+U / I            → 下一个 / 上一个虚拟桌面
#   Mod+Ctrl+U / I       → 把窗口移到下 / 上一个虚拟桌面
#   Mod+Ctrl+1..9        → 把窗口移到桌面 1..9
#   Mod+O                → KWin 网格视图（默认已是 Meta+O）
#   Mod+Shift+Return     → 启动 Brave（KDE 自定义命令快捷键）
#
# Brave 不在仓库声明（~/Apps 自维护，见 docs/quirks.md）。这里只用 KDE 6 的
# 「自定义命令快捷键」机制：applications 目录里带
# X-KDE-GlobalAccel-CommandShortcut=true 的 desktop 会被 KGlobalAccel 解析成
# 组件，动作为 _launch；激活脚本先触发解析，再用 setShortcut 绑键。
#
# 注意：KWin 的虚拟桌面是跨屏幕的，和 niri 的「每输出一组工作区」语义不同；
# U/I 系列只做最接近的迁移。
{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:
let
  plasmaEnabled = config.myHome.desktop.enable && osConfig.services.desktopManager.plasma6.enable;

  kwriteconfig = "${pkgs.kdePackages.kconfig}/bin/kwriteconfig6";
  kbuildsycoca = "${pkgs.kdePackages.kservice}/bin/kbuildsycoca6";
  gdbus = "${pkgs.glib}/bin/gdbus";
  qdbus = "${pkgs.kdePackages.qttools}/bin/qdbus";

  # KDE 6 自定义命令快捷键的组件名 = desktop 文件名。放在 applications 目录，
  # 由 home.file 声明，激活脚本负责触发解析与绑键。
  braveDesktop = "brave-launch.desktop";
  braveName = "Brave";

  # QKeySequence::toCombined() = key | modifiers，KGlobalAccel 的 D-Bus 接口只收
  # 这个整数。修饰键的高位与 Qt 的 KeyboardModifierMask 一致。
  qtMod = {
    shift = 33554432;
    ctrl = 67108864;
    alt = 134217728;
    meta = 268435456;
  };
  qtKey = {
    left = 16777234;
    up = 16777235;
    right = 16777236;
    down = 16777237;
    minus = 45;
    equal = 61;
    # Qt::Key_Return；Qt 把主键盘回车与数字键盘 Enter 归为同一键。
    return = 16777220;
    bracketleft = 91;
    bracketright = 93;
    "0" = 48;
    "1" = 49;
    "2" = 50;
    "3" = 51;
    "4" = 52;
    "5" = 53;
    "6" = 54;
    "7" = 55;
    "8" = 56;
    "9" = 57;
    f = 70;
    g = 71;
    i = 73;
    o = 79;
    u = 85;
    w = 87;
  };
  combo = mods: key: qtKey.${key} + lib.foldl' (acc: m: acc + qtMod.${m}) 0 mods;

  # 构建期改写 Polonium 的默认键位。只匹配完整的 `sequence: "..."` 行，
  # 避免 "Meta+H" 误伤 "Meta+Shift+H" / "Meta+Ctrl+H"。
  # --replace-fail：上游改了键位名时构建直接失败，提醒重新对照，而不是静默失效。
  polonium = pkgs.polonium.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
            f=$out/share/kwin/scripts/polonium/contents/ui/shortcuts.qml
            substituteInPlace "$f" \
              --replace-fail 'sequence: "Meta+K";' 'sequence: "Meta+Up";' \
              --replace-fail 'sequence: "Meta+J";' 'sequence: "Meta+Down";' \
              --replace-fail 'sequence: "Meta+H";' 'sequence: "Meta+Left";' \
              --replace-fail 'sequence: "Meta+L";' 'sequence: "Meta+Right";' \
              --replace-fail 'sequence: "Meta+Shift+K";' 'sequence: "Meta+Shift+Up";' \
              --replace-fail 'sequence: "Meta+Shift+J";' 'sequence: "Meta+Shift+Down";' \
              --replace-fail 'sequence: "Meta+Shift+H";' 'sequence: "Meta+Shift+Left";' \
              --replace-fail 'sequence: "Meta+Shift+L";' 'sequence: "Meta+Shift+Right";' \
              --replace-fail 'sequence: "Meta+Ctrl+H";' 'sequence: "Meta+-";' \
              --replace-fail 'sequence: "Meta+Ctrl+L";' 'sequence: "Meta+=";' \
              --replace-fail 'sequence: "Meta+Ctrl+K";' 'sequence: "Meta+Shift+=";' \
              --replace-fail 'sequence: "Meta+Ctrl+J";' 'sequence: "Meta+Shift+-";' \
              --replace-fail 'sequence: "Meta+Shift+Space";' 'sequence: "Meta+T";'

            # Polonium 1.2.2 的 toggleActiveTiling 只把窗口从自身的布局树移除，实际
            # 从 KWin tile 摘除、恢复窗饰发生在随后的 buildLayout。当窗口是屏上最后
            # 一个 tile 时，KWin 子 tile 的延迟析构会先把窗口重新塞进根 tile，等到
            # buildLayout 处理 untiled 时它的 tile 已不在 tileMap 里，于是既不
            # unmanage 也不调 setUntiledProps —— 结果就是“浮出后仍是整屏 tile 大小、
            # 没有标题栏”。这里在 toggle 的 untiling 分支里立即 unmanage + 恢复
            # untiled 属性，让 KWin 先还原窗口几何，后续 buildLayout 再走正常路径。
            # 详见 docs/kde.md 与 docs/quirks.md。
            f2=$out/share/kwin/scripts/polonium/contents/code/main.mjs
            substituteInPlace "$f2" \
              --replace-fail \
      '    } else {
            windowHandler.wantsTiled = true;' \
      '      if (window.tile != null) {
              window.tile.unmanage(window);
            }
            setUntiledProps(window);
          } else {
            windowHandler.wantsTiled = true;'
    '';
  });

  # 平铺几何动画效果。KWin 6.8 自身不给 tile 重排加动画（上游 tiling 动画 MR
  # 尚未进版），所以用第三方脚本化效果 Animated Tiling 补足：它监听
  # windowFrameGeometryChanged，用 animate() 的 Translation/Size/Clip 把「一步
  # 到位」的重排渲染成滑动；用户手动拖动（window.move/resize）会跳过。
  #
  # 只装 package/（metadata.json + contents/），不带 tests/tools；源码按 rev 钉住，
  # 升级改 rev 与 hash。许可证 GPL-3.0-or-later，见上游仓库。
  animatedTiling = pkgs.stdenvNoCC.mkDerivation {
    pname = "kwin-effect-animated-tiling";
    version = "1.0.3";
    src = pkgs.fetchFromGitHub {
      owner = "microsoftruinseverything456";
      repo = "KDE-Animated-Tiling";
      rev = "4307693dff0c78bd6f6009246ec006b233068748";
      hash = "sha256-pzTONFxaHOGC4Sa1ifO0vFBTGjsThGAdog7DgerkdDA=";
    };
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      mkdir -p "$out/share/kwin/effects"
      cp -r package "$out/share/kwin/effects/animatedtiling"
      runHook postInstall
    '';
  };

  # Polonium 的长期配置（kwinrc [Script-polonium]）。DefaultEngine=0 是 BTree，
  # BTreeInsertionStyle=0 是 Shallow：新窗口按广度优先插入，2 个窗口时正好左右
  # 各半，最接近 niri 的等宽列观感。单窗口时启用 Ultrawide 规则（与显示器是否
  # 带鱼屏无关，代码只判断 root tile 里窗口数 == 1），取 50% 宽、居中，对应
  # niri 的 always-center-single-column + default-column-width 0.5。
  #
  # IgnoreWindowClasses 沿用上游默认，并补上 niri windowrules.kdl 里的浮动清单：
  # 输入法 / 图床 / 看图 / 传文件 / 消息 / 查词 / AI 选择器 / 代理 / 磁盘图 /
  # bilibili；WinApps 整机会话也不该被平铺。
  # 注意 Polonium 对逗号分段逐段做正则且锚定、区分大小写，所以 WeChat/QQ 两种
  # 大小写都写上。
  scriptConfig = {
    DefaultEngine = "0";
    BTreeInsertionStyle = "0";
    # 平铺窗口不画边框（niri 的 border off，焦点指示交给 WhiteSur 窗饰）；
    # 但 Mod+T 把窗口切成 KDE 默认窗口（Polonium 的 untiled/floating）后要恢复
    # 正常窗饰边框。1 = Border Floating Only 正好是这两种状态的组合：
    # tiled → noBorder，untiled → 恢复边框。
    Borders = "1";
    UltrawideEnabled = "true";
    UltrawideWidth = "0.5";
    UltrawidePosition = "0";
    IgnoreWindowClasses = lib.concatStringsSep ", " [
      "krunner"
      "yakuake"
      "kded"
      "polkit"
      "plasmashell"
      "xwaylandvideobridge"
      "kwin_wayland"
      # niri 的浮动窗口清单
      "fcitx5"
      "picgo"
      "qview"
      "localsend"
      "wechat"
      "WeChat"
      "qq"
      "QQ"
      "telegram"
      "discord"
      "eudic"
      "org.gnome.TextEditor"
      "magpie"
      "anki"
      "com.follow.clash"
      "disktree"
      "bilibili"
      # WinApps 整机会话（RemoteApp 的 wm-class）
      "Microsoft Windows"
    ];
  };

  # 动作的新键位。keys 为空表示清掉；text 是写配置文件时的可读表示。
  # 每个动作都必须给完整 4 元 actionId（组件、动作、组件友好名、动作友好名），
  # kglobalacceld 的 findAction 要求 size == 4；后两个只用于新建动作时的显示名。
  # group 是退化写 kglobalshortcutsrc 时的 KConfig 组层级：KWin 原生动作在
  # [kwin]，自定义命令在 [services][<desktop>]。
  # service = true 表示 KServiceActionComponent：该组只存快捷键本身，不带
  # `active,default,friendly` 三段（见 kglobalacceld 的 loadSettings）。
  mkChange =
    {
      group ? [ "kwin" ],
      component ? "kwin",
      componentFriendly ? "KWin",
      service ? false,
      action,
      label,
      keys,
      text,
    }:
    {
      inherit
        group
        component
        componentFriendly
        service
        action
        label
        keys
        text
        ;
      configValue = if service then text else "${text},${text},${label}";
    };

  nativeChanges = [
    # 原生快速铺放占着 Meta+方向键，Polonium 的焦点快捷键要用同一组键。
    (mkChange {
      action = "Window Quick Tile Left";
      label = "Quick Tile Window to the Left";
      keys = [ ];
      text = "none";
    })
    (mkChange {
      action = "Window Quick Tile Right";
      label = "Quick Tile Window to the Right";
      keys = [ ];
      text = "none";
    })
    (mkChange {
      action = "Window Quick Tile Top";
      label = "Quick Tile Window to the Top";
      keys = [ ];
      text = "none";
    })
    (mkChange {
      action = "Window Quick Tile Bottom";
      label = "Quick Tile Window to the Bottom";
      keys = [ ];
      text = "none";
    })
    # Meta+T 让给 Polonium 的平铺/KDE 默认窗口切换；磁贴编辑器仍可在系统设置里手动指定。
    (mkChange {
      action = "Edit Tiles";
      label = "Edit Tiles";
      keys = [ ];
      text = "none";
    })
    # KWin 的缩放默认占用 Meta+- / = / 0，与 niri 的列宽/高度键冲突，挪到 Meta+Alt。
    (mkChange {
      action = "view_zoom_in";
      label = "Zoom In";
      keys = [ (combo [ "meta" "alt" ] "equal") ];
      text = "Meta+Alt+=";
    })
    (mkChange {
      action = "view_zoom_out";
      label = "Zoom Out";
      keys = [ (combo [ "meta" "alt" ] "minus") ];
      text = "Meta+Alt+-";
    })
    (mkChange {
      action = "view_actual_size";
      label = "Actual Size";
      keys = [ (combo [ "meta" "alt" ] "0") ];
      text = "Meta+Alt+0";
    })
    # niri 的 Mod+F（最大化列）与 Mod+Ctrl+F（全屏）。KDE/Polonium 没有「列」，
    # Mod+F 落到 KWin 原生 Window Maximize；Polonium 不管理最大化的窗口
    # （isTiled 返回 false），所以原生最大化/全屏与自动平铺可共存。
    # Mod+M 不绑定任何动作（按要求移除其 Window Maximize 效果）。
    (mkChange {
      action = "Window Maximize";
      label = "Maximize Window";
      keys = [ (combo [ "meta" ] "f") ];
      text = "Meta+F";
    })
    (mkChange {
      action = "Window Fullscreen";
      label = "Fullscreen Window";
      keys = [ (combo [ "meta" "ctrl" ] "f") ];
      text = "Meta+Ctrl+F";
    })
    # niri 的 Mod+O 是 toggle overview。KDE 最接近的是 Overview 效果（原生默认
    # Meta+W）；这里再加绑 Meta+O（保留 Meta+W）。注意 KDE 的「网格视图」
    # 是 Meta+G，与 Overview 不同：Overview 是跨桌面的空间概览，网格视图只列
    # 当前桌面的窗口。
    (mkChange {
      action = "Overview";
      label = "Toggle Overview";
      keys = [
        (combo [ "meta" ] "o")
        (combo [ "meta" ] "w")
      ];
      text = "Meta+O\tMeta+W";
    })
    # Grid View（网格视图）原生默认 Meta+G；此前被手动改成 Meta+O，会和 Overview
    # 抢同一个键。这里恢复为 Meta+G，把 Meta+O 留给 Overview。
    (mkChange {
      action = "Grid View";
      label = "Toggle Grid View";
      keys = [ (combo [ "meta" ] "g") ];
      text = "Meta+G";
    })
    # Meta+Shift+方向键让给 Polonium Place（窗口推进相邻 tile），原生跨屏移动
    # 改到 Meta+Shift+Alt+方向键。
    #
    # niri 的 Mod+[ / ] 是 consume/expel；Polonium 没有「列」概念，最接近的
    # 语义就是 Place（把窗口移进左/右相邻 tile）。这里给同一个动作追加
    # Meta+[ / ]，保留原有的 Meta+Shift+方向键。
    (mkChange {
      action = "PoloniumPlaceLeft";
      label = "Polonium: Place Window Left";
      keys = [
        (combo [ "meta" "shift" ] "left")
        (combo [ "meta" ] "bracketleft")
      ];
      text = "Meta+Shift+Left\tMeta+[";
    })
    (mkChange {
      action = "PoloniumPlaceRight";
      label = "Polonium: Place Window Right";
      keys = [
        (combo [ "meta" "shift" ] "right")
        (combo [ "meta" ] "bracketright")
      ];
      text = "Meta+Shift+Right\tMeta+]";
    })
    (mkChange {
      action = "Window to Next Screen";
      label = "Move Window to Next Screen";
      keys = [ (combo [ "meta" "shift" "alt" ] "right") ];
      text = "Meta+Shift+Alt+Right";
    })
    (mkChange {
      action = "Window to Previous Screen";
      label = "Move Window to Previous Screen";
      keys = [ (combo [ "meta" "shift" "alt" ] "left") ];
      text = "Meta+Shift+Alt+Left";
    })
    # niri 的 Mod+U/I 与 Mod+Ctrl+U/I。
    (mkChange {
      action = "Switch to Next Desktop";
      label = "Switch to Next Desktop";
      keys = [ (combo [ "meta" ] "u") ];
      text = "Meta+U";
    })
    (mkChange {
      action = "Switch to Previous Desktop";
      label = "Switch to Previous Desktop";
      keys = [ (combo [ "meta" ] "i") ];
      text = "Meta+I";
    })
    (mkChange {
      action = "Window to Next Desktop";
      label = "Move Window to Next Desktop";
      keys = [ (combo [ "meta" "ctrl" ] "u") ];
      text = "Meta+Ctrl+U";
    })
    (mkChange {
      action = "Window to Previous Desktop";
      label = "Move Window to Previous Desktop";
      keys = [ (combo [ "meta" "ctrl" ] "i") ];
      text = "Meta+Ctrl+I";
    })
  ]
  ++ map (
    n:
    mkChange {
      action = "Window to Desktop ${toString n}";
      label = "Move Window to Desktop ${toString n}";
      keys = [ (combo [ "meta" "ctrl" ] (toString n)) ];
      text = "Meta+Ctrl+${toString n}";
    }
  ) (lib.range 1 9);

  # 自定义命令快捷键。KDE 6 把 applications 目录里带
  # X-KDE-GlobalAccel-CommandShortcut=true 的 desktop 解析成组件，动作名固定
  # 为 _launch（desktop 的 Name 同时作为组件/动作友好名）。
  # desktop 本身由下面的 home.file 声明；这里只管键位。
  commandChanges = [
    (mkChange {
      group = [
        "services"
        braveDesktop
      ];
      component = braveDesktop;
      componentFriendly = braveName;
      service = true;
      action = "_launch";
      label = braveName;
      keys = [ (combo [ "meta" "shift" ] "return") ];
      text = "Meta+Shift+Return";
    })
  ];

  allChanges = nativeChanges ++ commandChanges;

  # 清空的键位在 D-Bus 里用一个 QKeySequence(0) 表示（KDE 自带的 stacklet 脚本也
  # 用这个约定）；写配置文件时则用 KConfig 的空序列表示 `none`。
  keysArg = c: if c.keys == [ ] then "0" else lib.concatMapStringsSep ", " toString c.keys;

  applyKwinTiling = pkgs.writeShellScript "kwin-tiling" ''
    set -eu

    ${kwriteconfig} --file "$HOME/.config/kwinrc" --group Plugins --key poloniumEnabled true
    # 平铺几何动画效果（见上方 animatedTiling）。KWin 启动时读取，需注销重登。
    ${kwriteconfig} --file "$HOME/.config/kwinrc" --group Plugins --key animatedtilingEnabled true
    ${lib.concatMapStringsSep "\n"
      (
        w:
        "${kwriteconfig} --file \"$HOME/.config/kwinrc\" --group ${lib.escapeShellArg w.group} --key ${lib.escapeShellArg w.key} ${lib.escapeShellArg w.value}"
      )
      (
        lib.mapAttrsToList (key: value: {
          group = "Script-polonium";
          inherit key value;
        }) scriptConfig
      )
    }

    # KGlobalAccel 在运行（正常 KDE 会话）：直接改运行中的快捷键。
    # flags=6 = SetPresent(2) | NoAutoloading(4)：强制覆盖已保存的值并标记为
    # present；守护进程随后会把结果写回 kglobalshortcutsrc。
    if [ -n "''${DBUS_SESSION_BUS_ADDRESS:-}" ] && ${gdbus} call --session \
         --dest org.kde.kglobalaccel --object-path /kglobalaccel \
         --method org.kde.KGlobalAccel.allComponents >/dev/null 2>&1; then
      set_key() {
        ${gdbus} call --session \
          --dest org.kde.kglobalaccel --object-path /kglobalaccel \
          --method org.kde.KGlobalAccel.setShortcut \
          "['$1', '$2', '$3', '$4']" "[$5]" 6 >/dev/null
      }

      # 自定义命令的 desktop 刚由 home.file 写入，先刷新 KService 缓存；再照
      # KCM 新建命令时的做法：doRegister 一个哑动作再 unregister，触发
      # kglobalaccel 解析 desktop 并生成 _launch 动作。之后 setShortcut 才有
      # 有效的 4 元 actionId。
      ${kbuildsycoca} >/dev/null 2>&1 || true
      ${gdbus} call --session \
        --dest org.kde.kglobalaccel --object-path /kglobalaccel \
        --method org.kde.KGlobalAccel.doRegister \
        "['${braveDesktop}', '${braveName}', \"\", \"\"]" >/dev/null
      ${gdbus} call --session \
        --dest org.kde.kglobalaccel --object-path /kglobalaccel \
        --method org.kde.KGlobalAccel.unregister \
        '${braveDesktop}' "" >/dev/null

      ${lib.concatMapStringsSep "\n" (
        c:
        "set_key ${lib.escapeShellArg c.component} ${lib.escapeShellArg c.action} ${lib.escapeShellArg c.componentFriendly} ${lib.escapeShellArg c.label} ${lib.escapeShellArg (keysArg c)}"
      ) allChanges}
    else
      # 没有可用的 KDE 会话（例如在 niri 里 rebuild）：直接写 kglobalshortcutsrc。
      # 此时没有守护进程会在注销时用旧内存值覆盖它。
      # 原生动作在 [kwin]；自定义命令在 [services][<desktop>]。
      ${lib.concatMapStringsSep "\n" (
        c:
        "${kwriteconfig} --file \"$HOME/.config/kglobalshortcutsrc\" ${
          lib.concatMapStringsSep " " (g: "--group ${lib.escapeShellArg g}") c.group
        } --key ${lib.escapeShellArg c.action} ${lib.escapeShellArg c.configValue}"
      ) allChanges}
    fi

    # KWin 的 reconfigure 不会重新加载脚本，但能让已有的 kwin-tile-gaps 等脚本
    # 重新读取状态；Polonium 本身仍需注销后由 KWin 启动时加载。
    if [ -n "''${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
      ${qdbus} org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
    fi
  '';
in
{
  config = lib.mkIf plasmaEnabled {
    home.packages = [ polonium ];

    # 把动画效果包挂到 KWin 会扫描的用户效果目录（~/.local/share/kwin/effects）。
    # KWin 只在启动时发现新效果，首次安装需要注销重登。
    home.file.".local/share/kwin/effects/animatedtiling".source =
      "${animatedTiling}/share/kwin/effects/animatedtiling";

    # KDE 6 自定义命令快捷键的载体。字段与 KCM「新建命令或脚本」写出的
    # desktop 保持一致；Exec 指向 ~/Apps 自维护的 Brave 启动脚本。
    home.file.".local/share/applications/${braveDesktop}".text = ''
      [Desktop Entry]
      Type=Application
      Name=${braveName}
      Exec=${config.home.homeDirectory}/Apps/Brave/launch.sh
      NoDisplay=true
      StartupNotify=false
      X-KDE-GlobalAccel-CommandShortcut=true
    '';

    # kglobalacceld 不会在启动时扫描 applications 里的自定义命令 desktop，
    # 必须由 KCM 或脚本显式 doRegister 才会创建组件；而 HM activation 可能
    # 早于 KWin（KGlobalAccel 尚未就绪）走退化分支。KDE autostart 在会话
    # 起来后重跑同一脚本（幂等），保证 Brave 与 Polonium 的键位都生效。
    home.file.".config/autostart/kwin-tiling-shortcuts.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=KWin Tiling Shortcuts
      Comment=Apply Polonium and Brave shortcuts after KWin has started
      Exec=${applyKwinTiling}
      NoDisplay=true
      Terminal=false
      X-GNOME-Autostart-enabled=true
    '';

    home.activation.kwinTiling = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      $DRY_RUN_CMD ${applyKwinTiling}
    '';
  };
}
