# Niri 窗口管理器 — 用户级配置文件部署
{
  lib,
  config,
  osConfig,
  pkgs,
  inputs,
  ...
}:
let
  desktopCfg = config.myHome.desktop;
  niriConfigPath = "${osConfig.mySystem.configDir}/modules/home-manager/gui/desktop/linux/niri/config";

  # 助手脚本必须用会话实际运行的二进制：`niri msg` 走 IPC，协议以运行中的版本为准。
  niriBin = osConfig.programs.niri.package;

  # Niri 从 cursor.kdl 导出 XCURSOR_THEME / XCURSOR_SIZE，并按输出缩放 satellite
  # 转发的 X11 光标。Qt 平台主题用 qtbase 自带的 gtk3（platformthemes/libqgtk3.so），
  # 从 GTK 读取字体与图标。不要改成 adwaita：nixpkgs 的 adwaita-qt 没有
  # platformthemes/libqadwaita.so，Qt 会静默回退 9pt 默认主题。
  environmentKdl = ''
    // niri 会话专有的环境变量（HM 生成；KDE 会话不读）
    environment {
        QT_QPA_PLATFORMTHEME "gtk3"
    }
  ''
  + lib.optionalString (config.myHome.gui.enable && config.myHome.gui.apps.utilities.enable) ''
    // Transel 0.3.1 的内置全局热键只支持 X11，故走本地动作接口（wayland-actions.patch）。
    spawn-at-startup "${lib.getExe pkgs.transel}"
    binds {
        Alt+D repeat=false hotkey-overlay-title="Transel 划词翻译" { spawn "${lib.getExe pkgs.transel}" "--action" "translate"; }
        Alt+I repeat=false hotkey-overlay-title="Transel 输入翻译" { spawn "${lib.getExe pkgs.transel}" "--action" "input"; }
        Alt+S repeat=false hotkey-overlay-title="Transel 截图翻译" { spawn "${lib.getExe pkgs.transel}" "--action" "ocr"; }
        Mod+Alt+S repeat=false hotkey-overlay-title="Transel 设置" { spawn "${lib.getExe pkgs.transel}" "--action" "settings"; }
    }
  '';

  # 概览底色（niri 忽略 alpha，只能给不透明色）。niri 装饰色默认用内置值；
  # 运行时若存在被 .gitignore 忽略的 config/noctalia.kdl，则经 optional include 覆盖。
  shell = {
    backdrop = "#242424";
  };
  shellLight = {
    backdrop = "#FFFFFF";
  };

  # 生成的 layout.kdl：结构（间距、焦点环宽度、标签指示器几何、阴影参数）
  # + 固定工作区底色。底色复用 shell.backdrop（暗色 #242424）而不随亮暗切换：
  # 登录后 niri 先出画面，Noctalia 壁纸 layer 创建前透明底会露出黑/白空窗；
  # 亮暗切换仍只翻 overview.kdl。
  mkLayout = ''
    // niri 窗口布局配置
    // https://niri-wm.github.io/niri/Configuration%3A-Layout.html
    layout {
        // 窗口间距 8（逻辑像素），与 windowrules.kdl 的窗口圆角 8 同档：
        // 间距小于圆角半径时，相邻窗口的圆角看起来会被“掐住”。
        gaps 8
        background-color "${shell.backdrop}"  // 固定工作区底色，垫在 Noctalia 壁纸层前
        center-focused-column "never"   // 无特殊居中效果
        // 单列工作区居中：有意为之的“专注模式”；要铺满用 Mod+Alt+F。
        always-center-single-column
        // 新窗口的默认列宽。
        default-column-width { proportion 0.5; }

        // 焦点环宽度 1（发丝线）。
        focus-ring {
            on
            width 1
        }

        // 边框与焦点环作用重叠，保持关闭。
        border {
            off
        }

        // 标签指示器：仅在列进入 tabbed 显示模式（Mod+W）时出现。
        tab-indicator {
            on
            place-within-column
            gap 5
            width 3
            length total-proportion=1.0
            position "right"
            gaps-between-tabs 2
            // 3px 宽、半径 2 → 胶囊形，且不超过窗口圆角 8。
            corner-radius 2
        }

        // 窗口插入提示。
        insert-hint {
            on
        }

        // 阴影由合成器统一提供：设置 geometry-corner-radius 后 CSD 自绘阴影会被
        // clip-to-geometry 裁掉，这里是唯一一层。draw-behind-window 保持默认 false，
        // 避免半透明窗口边缘透出暗圈。
        shadow {
            on
            softness 32
            spread 0
            offset x=0 y=7
            color "#00000059"
        }
    }
  '';

  # 生成的 overview.kdl；概览底色仍按亮/暗两态生成。
  mkOverview = backdrop: ''
    // 概览
    overview {
        // 0.50：文字可读，兼顾全局视野。
        zoom 0.50
        // niri 忽略 backdrop-color 的 alpha 通道，只能写不透明色。
        backdrop-color "${backdrop}"
    }

    // 带缩略图的 Super+Tab 窗口切换器
    recent-windows {
        debounce-ms 750
        open-delay-ms 150

        highlight {
            // 焦点预览高亮框。
            padding 30
            // 8：与窗口圆角同档（按阶梯取 ≤ 窗口圆角）
            corner-radius 8
        }

        previews {
            max-height 480
            max-scale 0.2
        }

        binds {
            Mod+Tab         { next-window scope="workspace"; }
            Mod+Shift+Tab   { previous-window scope="workspace"; }
            Mod+grave       { next-window     filter="app-id"; }
            Mod+Shift+grave { previous-window filter="app-id"; }
        }
    }
  '';

  # 生成的 outputs.kdl，由主机声明的 mySystem.desktop.monitors 驱动。
  # niri 按物理输出名匹配，未连接的条目会静默失效，故主机只声明实际连接的屏幕。
  outputsKdl =
    let
      monitors = osConfig.mySystem.desktop.monitors;
      monitorKdl =
        m:
        let
          # toJSON 给最短浮点表示（toString 会固定输出 6 位小数）。
          scaleStr = builtins.toJSON m.scale;
        in
        lib.concatStringsSep "\n" (
          [ "output \"${m.name}\" {" ]
          ++ lib.optionals (m.mode != null) [ "    mode \"${m.mode}\"" ]
          ++ [ "    scale ${scaleStr}" ]
          ++ [ "}" ]
        );
    in
    if monitors == [ ] then
      throw "myHome.gui.wm: 主机未声明 mySystem.desktop.monitors，无法生成 niri outputs.kdl"
    else
      lib.concatMapStringsSep "\n" monitorKdl monitors;

  # Ctrl+Alt+Del 关闭所有窗口：快照窗口 id 后逐个 focus + close，让应用走
  # 自己的关闭流程；只遍历一次，卡在确认框时停止。
  niriCloseAll = pkgs.writeShellScriptBin "niri-close-all" ''
    set -u
    ${pkgs.jq}/bin/jq -r '.[].id' \
      < <(${niriBin}/bin/niri msg -j windows 2>/dev/null) \
      | while read -r id; do
          ${niriBin}/bin/niri msg action focus-window "$id" >/dev/null 2>&1 || continue
          ${niriBin}/bin/niri msg action close-window    >/dev/null 2>&1
        done
  '';

  # Mod+Shift+P 窗口截图：niri 截窗口 → Noctalia 标注器。
  # niri 的 screenshot-window 先写临时文件，再交给 `noctalia msg annotate`；
  # 后续标注、存盘、复制与区域截图一致。
  #
  # niri 截图是异步的：轮询文件大小稳定，再校验 PNG 末尾 IEND，避免把半个文件
  # 交给标注器。annotate 返回前已读入内存，临时目录可在退出时删除。
  niriScreenshotWindow = pkgs.writeShellScriptBin "niri-screenshot-window" ''
    set -u
    tmpdir="$(${pkgs.coreutils}/bin/mktemp -d)"
    trap '${pkgs.coreutils}/bin/rm -rf "$tmpdir"' EXIT
    shot="$tmpdir/window.png"

    ${niriBin}/bin/niri msg action screenshot-window \
      --write-to-disk true --path "$shot" >/dev/null 2>&1 || {
        ${pkgs.libnotify}/bin/notify-send -u critical "截图失败" "niri 未能执行窗口截图"
        exit 1
      }

    stable=0
    prev=-1
    for _ in $(${pkgs.coreutils}/bin/seq 100); do
      cur="$(${pkgs.coreutils}/bin/stat -c %s "$shot" 2>/dev/null || echo 0)"
      if [ "$cur" -gt 0 ] && [ "$cur" = "$prev" ]; then
        stable=1
        break
      fi
      prev="$cur"
      ${pkgs.coreutils}/bin/sleep 0.05
    done

    if [ ! -s "$shot" ]; then
      ${pkgs.libnotify}/bin/notify-send -u critical "截图失败" "窗口截图文件未生成"
      exit 1
    fi
    if [ "$stable" -ne 1 ]; then
      ${pkgs.libnotify}/bin/notify-send -u critical "截图失败" "窗口截图超时（文件仍在写入）"
      exit 1
    fi

    # PNG 末尾 12 字节 = 长度 0 + "IEND" + 固定 CRC 0xAE426082
    pngTail="$(${pkgs.coreutils}/bin/tail -c 12 "$shot" \
      | ${pkgs.coreutils}/bin/od -An -v -tx1 \
      | ${pkgs.coreutils}/bin/tr -d ' \n')"
    if [ "$pngTail" != "0000000049454e44ae426082" ]; then
      ${pkgs.libnotify}/bin/notify-send -u critical "截图失败" "窗口截图文件不完整"
      exit 1
    fi

    ${pkgs.noctalia}/bin/noctalia msg annotate "$shot" >/dev/null 2>&1 || {
      ${pkgs.libnotify}/bin/notify-send -u critical "截图失败" "Noctalia 标注器未能打开"
      exit 1
    }
  '';

in
{
  imports = [
    ./noctalia.nix
  ];

  config = lib.mkIf (desktopCfg.enable && osConfig.programs.niri.enable) {
    # 将 Niri 配置目录软链到仓库（保持可编辑性）。
    xdg.configFile."niri".source = config.lib.file.mkOutOfStoreSymlink niriConfigPath;

    # 配色/输出文件部署到独立目录：~/.config/niri 指向仓库，无法直接放生成文件。
    # config.kdl 用绝对路径 include ~/.config/niri-colors 与 niri-outputs，
    # 因为 niri 解析 include 时会跟随软链，相对 .. 会落到仓库父目录。
    # layout / environment 由 HM 持有，不参与亮暗切换。
    # force：软链可能已指向 theme-apply 的变体，跳过 HM 的碰撞检查。
    xdg.configFile."niri-colors/layout.kdl".text = mkLayout;
    xdg.configFile."niri-colors/layout.kdl".force = true;
    # niri 会话专有环境变量（Qt 平台主题）与按需生成的 Transel 绑定，不随亮暗切换；
    # 光标由 config/visual/cursor.kdl 导出。
    xdg.configFile."niri-colors/environment.kdl".text = environmentKdl;
    # overview.kdl 随亮/暗切换，软链由 theme-apply 接管。force 只跳过碰撞检查，
    # HM 仍会先铺好自己那份（初始亮色）。
    xdg.configFile."niri-colors/overview.kdl".text = mkOverview shellLight.backdrop;
    xdg.configFile."niri-colors/overview.kdl".force = true;
    xdg.configFile."niri-outputs/outputs.kdl".text = outputsKdl;

    # overview 的亮/暗两套也生成到 store，运行时由 theme-apply 切换软链。
    xdg.configFile = {
      "theme-variants/niri/overview-dark.kdl".text = mkOverview shell.backdrop;
      "theme-variants/niri/overview-light.kdl".text = mkOverview shellLight.backdrop;
    };

    home.packages = [
      niriCloseAll
      niriScreenshotWindow
    ];
  };
}
