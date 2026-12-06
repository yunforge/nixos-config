-- 让 LazyVim 用 Nix 装在 PATH 上的 LSP，而不是让 mason 在运行时联网下载。
--
-- LazyVim 默认把每个语言服务器都挂在 mason.nvim 名下（lsp/init.lua 里对能装的
-- server 调 mason-lspconfig.setup，由它 vim.lsp.enable）。mason 只会启用自己装进
-- ~/.local/share/nvim/mason 的二进制，PATH 上的（gopls/clangd/nil/…）被跳过，
-- 于是「语言不支持」——实际是 mason 拿不到、又没回退到 Nix 提供的那份。
-- servers.*.mason=false 让 LazyVim 走 else 分支直接 vim.lsp.enable，用 PATH 上的。
-- 连 * 一起关，避免任何 server 再进 mason 的运行时下载。对应命令由各 lang extra
-- 声明、二进制由 dev/languages/*.nix 提供，两边各自独立、都需要在。
--
-- 系统级装齐了配套二进制：vtsls、pyright/ruff、
-- gopls、clangd、nil、marksman、docker-compose-language-service、taplo、
-- vscode-langservers-extracted→jsonls/yamlls。缺的话补进对应的 dev/languages 模块。
return {
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      -- LazyVim 允许 servers.<name> = true 作为简写（内部同样按 true → {} 处理）；
      -- 先归一成 table，下面的赋值与深合并才安全。
      for name, server in pairs(opts.servers) do
        if server == true then
          opts.servers[name] = {}
        end
      end
      for name, server in pairs(opts.servers) do
        if name ~= "*" and type(server) == "table" then
          server.mason = false
        end
      end
      -- lang.typescript 默认走 vtsls；Nix 侧 dev/languages/node.nix 已提供
      -- vtsls 包，这里显式保持它启用，并关掉旧 typescript-language-server
      -- 的 ts_ls/tsserver，避免 PATH 上找不到二进制却被启用。
      if opts.servers.vtsls then
        opts.servers.vtsls.enabled = true
      end
      for _, name in ipairs({ "ts_ls", "tsserver" }) do
        if opts.servers[name] then
          opts.servers[name].enabled = false
        end
      end
      -- Astro / Svelte / Angular：不启用 LazyVim 对应的 lang extra——它们用
      -- get_pkg_path 查找 Mason 目录里的 tsserver 插件，Nix 包不在那里，会弹
      -- 警告且插件路径失效。直接声明 server，让 nvim-lspconfig 的默认
      -- cmd/root/filetypes 走 PATH 上的二进制。
      for _, name in ipairs({ "astro", "svelte", "angularls" }) do
        opts.servers[name] = vim.tbl_deep_extend("force", opts.servers[name] or {}, { mason = false })
      end
    end,
  },
}
