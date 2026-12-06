{
  lib,
  myLib,
  config,
  pkgs,
  ...
}:
myLib.languageModule config "cpp" "启用 C/C++ 开发环境" {
  # C/C++ 开发环境
  home.packages =
    with pkgs;
    [
      gcc # 编译器
      lldb # 调试器
      gdb # 调试器
      # clangd：语言服务器
      # clang-format：格式化
      # clang-tidy：静态分析
      clang-tools # clangd + clang-format + clang-tidy
      cppcheck # C++ 静态分析工具
      gnumake # Makefile
      lld # LLVM 链接器
      cmake # 跨平台构建系统生成器
      cmake-language-server # cmake lsp
      ninja # 快速构建工具
      bear # 生成 compile_commands.json
      pkg-config # 编译时依赖配置工具
      ccache # 编译缓存，加速重复编译

      # C++23 模块优先的构建/包/工具链管理器（首次运行会联网初始化 ~/.mcpp）。
      # 仓库自打包，经 overlays/default.nix 注入（预编译 bundle + MCPP_HOME
      # wrapper，理由见 pkgs/mcpp-m 顶部）。
      mcpp-m
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux (
      with pkgs;
      [
        # Linux 专属性能分析工具
        valgrind # 内存泄漏和性能分析
        linuxPackages.perf # Linux 性能分析工具
        flamegraph # 火焰图
        hotspot # 图形化界面
        strace # 系统调用追踪
        ltrace # 库调用追踪
      ]
    );
}
