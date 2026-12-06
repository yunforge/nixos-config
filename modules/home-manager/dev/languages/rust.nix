{
  myLib,
  config,
  pkgs,
  ...
}:
myLib.languageModule config "rust" "启用 Rust 开发环境" {
  home.file.".cargo/config.toml".text = ''
    [source.crates-io]
    replace-with = "ustc"

    [source.ustc]
    registry = "sparse+https://mirrors.ustc.edu.cn/crates.io-index/"
  '';

  home.packages = with pkgs; [
    rustc # 编译器
    cargo # 包管理器和构建
    rustfmt # 代码格式化
    clippy # lint 检查
    rust-analyzer # 语言服务器
    taplo # toml 语言服务器

    # 增强工具
    cargo-nextest # 更快、输出更清晰的测试运行器
    cargo-deny # 检查依赖的许可证、重复版本、安全公告
    cargo-audit # 扫描已知漏洞
    cargo-expand # 查看宏展开结果
    sccache # 编译缓存，多项目或 CI 中效果好
    cargo-edit # 添加 cargo upgrade 等命令
    cargo-watch # 自动重新编译和测试
    cargo-llvm-cov # 测试覆盖率
    cargo-machete # 找出未使用的依赖
    cargo-cross # 交叉编译工具
    cargo-outdated # 依赖更新
    cargo-update # 工具更新
    cargo-flamegraph # 性能火焰图
  ];
}
