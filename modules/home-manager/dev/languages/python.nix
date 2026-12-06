{
  myLib,
  config,
  pkgs,
  ...
}:
myLib.languageModule config "python" "启用 Python 开发环境" {
  # pip 可执行文件已随 uv 工作流移除；此配置只对 venv / pre-commit hook 环境
  # 内嵌的 pip 生效（uv 不读 pip.conf，uv 的源见下方 uv.toml）。
  xdg.configFile."pip/pip.conf".text = ''
    [global]
    index-url = https://mirrors.ustc.edu.cn/pypi/simple
  '';

  xdg.configFile."uv/uv.toml".text = ''
    [[index]]
    name = "ustc"
    url = "https://mirrors.ustc.edu.cn/pypi/simple"
    default = true
  '';

  # HuggingFace 国内镜像。hf-mirror 不代理 Xet 存储：xet 仓库的文件会 302 到
  # cas-bridge.xethub.hf.co（官方 CAS），无代理主机不可达，故禁用 Xet 走普通 HTTP。
  home.sessionVariables = {
    HF_ENDPOINT = "https://hf-mirror.com";
    HF_HUB_DISABLE_XET = "1";
  };

  # Python 环境
  home.packages = with pkgs; [
    python3 # SDK
    uv # 版本与解释器管理
    ruff # Lint + 格式化
    pyright # 类型检查
    pre-commit # 提交前检查

    # 测试工具
    python3Packages.pytest # 测试框架
    python3Packages.pytest-cov # 覆盖率
    python3Packages.pytest-asyncio # 异步测试

    # 其它
    python3Packages.ipdb # 增强的 Python 调试器
    python3Packages.huggingface-hub # Huggingface 下载工具
  ];
}
