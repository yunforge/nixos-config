# 自维护应用共用的图形运行时库。各包传入自己的额外依赖。
{
  # Chromium 沙箱的 setuid 位不能在构建沙箱中恢复。
  mkDebPayload =
    { stdenvNoCC, dpkg, ... }:
    args:
    stdenvNoCC.mkDerivation (
      args
      // {
        pname = "${args.pname}-unwrapped";
        nativeBuildInputs = [ dpkg ];
        unpackPhase = ''
          runHook preUnpack
          # dpkg-deb -x 会尝试恢复 setuid（chrome-sandbox 是 rwsr-xr-x），
          # 在构建沙箱里必失败；走 fsys-tarfile 并让 tar 忽略同权限位。
          dpkg-deb --fsys-tarfile $src | tar -x --no-same-permissions
          runHook postUnpack
        '';
      }
    );

  linuxReleaseSources = { amd64, arm64 }: {
    x86_64-linux = {
      asset = "amd64";
      hash = amd64;
    };
    aarch64-linux = {
      asset = "arm64";
      hash = arm64;
    };
  };

  # MyGo 的预编译 tarball 平铺在根目录，GTK 库只通过 dlopen 加载。
  mkMygoBinary =
    deps:
    {
      pname,
      repo,
      version,
      source,
      runtimeLibs,
      desktopItem,
      meta,
      ...
    }@args:
    deps.stdenvNoCC.mkDerivation (
      (removeAttrs args [
        "repo"
        "source"
        "runtimeLibs"
        "desktopItem"
      ])
      // {
        src = deps.fetchurl {
          url = "https://github.com/${repo}/releases/download/v${version}/${pname}-${version}-linux-${source.asset}.tar.gz";
          inherit (source) hash;
        };
        nativeBuildInputs = with deps; [
          autoPatchelfHook
          patchelfUnstable
          copyDesktopItems
          imagemagick
        ];
        buildInputs = [ deps.glib ];
        runtimeDependencies = runtimeLibs;
        sourceRoot = ".";
        dontConfigure = true;
        dontBuild = true;
        dontStrip = true;
        desktopItems = [
          (deps.makeDesktopItem (
            {
              name = pname;
              icon = pname;
              startupNotify = true;
              startupWMClass = pname;
            }
            // desktopItem
          ))
        ];
        meta = meta // {
          mainProgram = pname;
          changelog = "https://github.com/${repo}/releases/tag/v${version}";
          license = deps.lib.licenses.unfree;
          platforms = [
            "x86_64-linux"
            "aarch64-linux"
          ];
          sourceProvenance = [ deps.lib.sourceTypes.binaryNativeCode ];
        };
      }
    );

  libSets =
    deps: with deps; {
      winit = [
        fontconfig
        freetype
        libGL
        libxkbcommon
        wayland
        libx11
        libxcb
        libxcb-util
        libxcb-keysyms
        libxcb-wm
        libxcb-image
        libxcb-render-util
        libxcb-cursor
        vulkan-loader
      ];

      # GPUI（Rust + Zed UI 栈）应用的完整依赖：X11 + Wayland + GL + 字体 + 数据
      #
      # 各包的专用库保持原有的加载顺序。
      gpui =
        {
          beforeGL ? [ ],
          afterGL ? [ ],
        }:
        [
          dbus
          fontconfig
          freetype
        ]
        ++ beforeGL
        ++ [ libGL ]
        ++ afterGL
        ++ [
          libdrm
          libgbm
          libxkbcommon
          openssl
          sqlite
          vulkan-headers
          vulkan-loader
          wayland
          wayland-protocols
          xkeyboard-config
          libx11
          libxcb
          libxcb-cursor
          libxcb-errors
          libxcb-image
          libxcb-keysyms
          libxcb-render-util
          libxcb-util
          libxcb-wm
          libxcursor
          libxext
          libxfixes
          libxi
          libxinerama
          libxrandr
          libxrender
          zstd
        ];
    };
}
