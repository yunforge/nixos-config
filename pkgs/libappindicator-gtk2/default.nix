# libappindicator-gtk2 —— 面向 Electron 1.8.6 托盘菜单的 GTK2 libappindicator
#
# nixpkgs 只保留了 GTK3 版 libayatana-appindicator；Electron 1.8.6 的
# AppIndicator 路径 dlopen 的是 GTK2 时代 SONAME（libappindicator.so*），
# 且迅雷运行在 GTK2 托盘中。这里基于 nixpkgs 源码构建 GTK2 变体并补上
# libappindicator.so 兼容软链，让 Electron 走 StatusNotifierItem + DBusMenu，
# 由 Plasma 原生渲染托盘菜单。
{
  gtk2,
  libdbusmenu,
  libayatana-indicator,
  libayatana-appindicator,
}:

let
  libdbusmenu-gtk2 =
    (libdbusmenu.override {
      withGtk3 = true;
      gtk3 = gtk2;
    }).overrideAttrs
      (old: {
        pname = "libdbusmenu-gtk2";
        configureFlags = map (
          flag: if flag == "--with-gtk=3" then "--with-gtk=2" else flag
        ) old.configureFlags;
        meta = old.meta // {
          description = "Library for passing menu structures across DBus (GTK2)";
          pkgConfigModules = [
            "dbusmenu-glib-0.4"
            "dbusmenu-jsonloader-0.4"
            "dbusmenu-gtk-0.4"
          ];
        };
      });

  libayatana-indicator-gtk2 =
    (libayatana-indicator.override {
      gtk3 = gtk2;
    }).overrideAttrs
      (old: {
        pname = "libayatana-indicator-gtk2";
        propagatedBuildInputs = [ ];
        cmakeFlags = (old.cmakeFlags or [ ]) ++ [
          "-DFLAVOUR_GTK2=ON"
          "-DFLAVOUR_GTK3=OFF"
          "-DENABLE_IDO=OFF"
          "-DENABLE_LOADER=OFF"
          "-DENABLE_TESTS=OFF"
        ];
      });
in
(libayatana-appindicator.override {
  gtk3 = gtk2;
  libayatana-indicator = libayatana-indicator-gtk2;
  libdbusmenu-gtk3 = libdbusmenu-gtk2;
}).overrideAttrs
  (old: {
    pname = "libayatana-appindicator-gtk2";
    propagatedBuildInputs = [
      libayatana-indicator-gtk2
      libdbusmenu-gtk2
    ];
    cmakeFlags = (old.cmakeFlags or [ ]) ++ [
      "-DFLAVOUR_GTK2=ON"
      "-DFLAVOUR_GTK3=OFF"
      "-DENABLE_BINDINGS_VALA=OFF"
      "-DENABLE_BINDINGS_MONO=OFF"
      "-DENABLE_GTKDOC=OFF"
    ];
    # GTK2 没有 GIR，跳过 introspection 生成；Electron 只需要动态库。
    postPatch = (old.postPatch or "") + ''
          substituteInPlace src/CMakeLists.txt \
            --replace-fail '# AyatanaAppIndicator{,3}-0.1.gir' 'if (FLAVOUR_GTK3)
      # AyatanaAppIndicator{,3}-0.1.gir' \
            --replace-fail 'add_custom_target(src ALL DEPENDS "''${CMAKE_CURRENT_BINARY_DIR}/''${ayatana_appindicator_girver}-0.1.typelib")' 'add_custom_target(src ALL DEPENDS "''${CMAKE_CURRENT_BINARY_DIR}/''${ayatana_appindicator_girver}-0.1.typelib")
      endif()'
    '';
    postInstall = (old.postInstall or "") + ''
      for name in libappindicator.so libappindicator.so.1 libappindicator.so.0; do
        ln -sf libayatana-appindicator.so.1 "$out/lib/$name"
      done
    '';
    meta = old.meta // {
      description = "Ayatana Application Indicators Shared Library (GTK2, Electron-compatible SONAME)";
    };
    passthru = (old.passthru or { }) // {
      # Electron dlopen 时不会经过 FHS 的 /usr/lib64，需要显式加入库搜索路径。
      runtimeLibs = [
        libayatana-indicator-gtk2
        libdbusmenu-gtk2
      ];
    };
  })
