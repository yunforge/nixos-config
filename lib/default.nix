# 自定义函数库
# 提供跨模块共享的工具函数，避免重复代码
{ lib }:
let
  # 包装 Qt 应用以在 XWayland 下正确运行（带输入法）
  # 许多国产 Qt 应用（微信、欧陆词典等）在 Wayland 原生模式下存在
  # 渲染异常或输入法无法调起的问题，因此统一走 XWayland 回退路径。
  #
  # extraWrapArgs 用于注入应用专属的附加参数（如欧陆词典需要
  # 额外设置 XKB_CONFIG_ROOT 和清理 GST 插件路径）。
  wrapQtXWayland =
    {
      pkgs,
      pkg,
      binary ? null,
      # 一个包内提供多个可执行命令时传 binaries= 逐个 wrap；
      # 单入口应用维持 binary= 用法不变。
      binaries ? [ ],
      # 可选：若应用运行窗口的 WM_CLASS 与桌面文件 ID 不一致（如欧陆词典窗口类为
      # eudic 而桌面文件是 eusoft-eudic.desktop），KDE / niri 的任务栏会
      # 无法把窗口与桌面文件关联，导致任务栏显示成通用图标。传入该窗口类名可为
      # 桌面文件补充 StartupWMClass 解决。
      startupWMClass ? null,
      # 需补充 StartupWMClass 的桌面文件名；null 时对包内所有 desktop 文件生效。
      desktopFile ? null,
      extraWrapArgs ? "",
    }:
    let
      # binary 未显式传入时，依次尝试包的 pname 与 meta.mainProgram；
      # 两者皆无则直接报错，避免 baseNameOf 取到 store hash 名（如
      # n8x2...-wechat-4.0.3.3）导致 wrapProgram 找不到可执行文件。
      bin =
        if binary != null then
          binary
        else
          pkg.pname or pkg.meta.mainProgram or (throw "wrapQtXWayland: 无法确定主程序名，请显式传入 binary=...");
      bins = if binaries != [ ] then binaries else [ bin ];

      # 每个入口一段相同的 wrapProgram，供 map 拼接
      wrapOne = b: ''
        wrapProgram $out/bin/${b} \
          --unset WAYLAND_DISPLAY \
          --set QT_QPA_PLATFORM "xcb" \
          --set GTK_IM_MODULE "fcitx" \
          --set QT_IM_MODULE "fcitx" \
          --set XMODIFIERS "@im=fcitx" \
          ${extraWrapArgs}
      '';

      # 用数组而非空格拼接的文件名列表：find 的输出按空白拆词，
      # 文件名含空格时会被拆成两个不存在的路径。
      # 显式 desktopFile 走单元素数组；未指定时用 glob 收集（nullglob 让
      # 无匹配时得到空数组，而非把字面量当成文件名）。
      desktopFileCollect =
        if desktopFile != null then
          ''files=("$out/share/applications/${desktopFile}")''
        else
          ''
            shopt -s nullglob
            files=("$out/share/applications"/*.desktop)
            shopt -u nullglob
          '';

      desktopFilePatch = lib.optionalString (startupWMClass != null) ''
        ${desktopFileCollect}
        for f in "''${files[@]}"; do
          # 显式指定的文件缺失说明上游改名或该包本就没有桌面文件。
          # 此时若继续 echo 追加，会在父目录存在时凭空造出一个只有
          # StartupWMClass= 的假 .desktop，把真正的问题掩盖到运行时。
          if [ ! -f "$f" ]; then
            echo "wrapQtXWayland: 桌面文件不存在：$f" >&2
            exit 1
          fi
          if [ -L "$f" ]; then
            # 打破符号链接，改为真实文件后再追加内容，避免写入只读的 nix store
            target=$(readlink -f "$f")
            rm -f "$f"
            cp "$target" "$f"
            chmod +w "$f"
          fi
          if ! grep -q '^StartupWMClass=' "$f"; then
            echo "StartupWMClass=${startupWMClass}" >> "$f"
          fi
        done
      '';
    in
    pkgs.symlinkJoin {
      name = "${bin}-wrapped";
      paths = [ pkg ];
      buildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        ${lib.concatStringsSep "\n" (map wrapOne bins)}
        ${desktopFilePatch}
      '';
    };
  enabledOption =
    description:
    lib.mkOption {
      type = lib.types.bool;
      default = true;
      inherit description;
    };
in
{
  inherit wrapQtXWayland enabledOption;

  languageModule = config: name: description: settings: {
    options.myHome.dev.languages.${name}.enable = enabledOption description;
    config = lib.mkIf (config.myHome.dev.languages.${name}.enable && config.myHome.dev.enable) settings;
  };

  guiAppModule = config: name: description: settings: {
    options.myHome.gui.apps.${name}.enable = enabledOption description;
    config = lib.mkIf (config.myHome.gui.apps.${name}.enable && config.myHome.gui.enable) settings;
  };

  # 角色配置的公共接线：profile 只声明模块组合与域开关。
  # platform 为 null 时不导入平台适配层。
  homeProfile =
    {
      platform ? null,
      modules ? [ ],
      gui ? false,
      desktop ? false,
    }:
    {
      imports = modules ++ lib.optional (platform != null) platform;
      myHome = lib.mapAttrs (_: value: { enable = lib.mkDefault value; }) {
        cli = true;
        dev = true;
        inherit gui desktop;
      };
    };

  # 外观主题的家族名常量：同一批字体/光标主题被系统层（fontconfig 回退链、
  # SDDM greeter）与用户层（GTK settings.ini、Qt、Noctalia）按名解析。
  # 注意：niri 的 cursor.kdl 是 git 内静态文件（mkOutOfStoreSymlink 直连工作树），
  # 无法吃 Nix 插值，改名时它需要手动同步。
  theme = {
    cursor = "Bibata-Modern-Ice";
    # 界面主字体：苹果苹方（pkgs/pingfang-sc，见 docs/packages.md）。
    # 缺字（谚文、罕用汉字等）由 locale.nix 的 localConf 追加 Noto Sans CJK SC 兜底。
    fontSans = "PingFang SC";
  };

  # 为所有支持的平台生成属性集
  # 用法: forAllSystems (system: ...)
  forAllSystems = lib.genAttrs [
    "x86_64-linux"
    "aarch64-darwin"
  ];
}
