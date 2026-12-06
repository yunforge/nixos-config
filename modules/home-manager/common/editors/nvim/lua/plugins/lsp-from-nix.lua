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
--
-- 本文件同时补齐 LazyVim 默认没接线、但工具链模块已经提供的部分：
--   - bashls / fish_lsp / cmake：不在 LazyVim 默认 server 列表，显式启用
--   - astro / svelte / angular：不启用对应 lang extra（其 get_pkg_path 只查
--     Mason 目录），改为从 PATH 反查 Nix 包里的 tsserver 插件
--   - mason 的 PATH 改为 append：Nix 优先，mason 只兜底 DAP adapter 等

-- 从 PATH 上的可执行文件反查 Nix 包的 lib/node_modules 根目录。
-- 例：astro-ls 的真实路径在 /nix/store/<pkg>/lib/node_modules/astro-language-server/...
-- 返回 "/nix/store/<pkg>/lib/node_modules/"，由调用方拼接包内相对路径。
-- 非 Nix 环境（如 macOS Homebrew）匹配不到，返回 nil，调用方跳过。
local function nix_node_modules(exe)
  local path = vim.fn.exepath(exe)
  if path == "" then
    return nil
  end
  local real = vim.uv.fs_realpath(path) or path
  return real:match("^(.-/lib/node_modules/)")
end

local function exists(path)
  return path ~= nil and vim.uv.fs_stat(path) ~= nil
end

return {
  -- LazyVim 默认解析器不含 fish 和前端/样式语言；这里补上。
  {
    "nvim-treesitter/nvim-treesitter",
    init = function()
      -- *.component.html 默认是 html filetype，treesitter 不会自动选 angular
      -- parser；LazyVim 的 lang.angular extra 也用同样的 autocmd 强制启动。
      vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
        pattern = { "*.component.html", "*.container.html" },
        callback = function()
          pcall(vim.treesitter.start, nil, "angular")
        end,
      })
    end,
    opts = {
      ensure_installed = { "fish", "css", "scss", "astro", "svelte", "angular" },
    },
  },

  -- mason 默认 prepend，会把历史装下的 gopls/nil/pyright 盖到 Nix 版本前面，
  -- 与「用 Nix 的 LSP」相反；但 DAP adapter（codelldb/debugpy/js-debug）和
  -- hadolint/markdownlint-cli2 目前只在 mason 里有，所以不能设 skip。
  {
    "mason-org/mason.nvim",
    opts = { PATH = "append" },
  },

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

      -- 这些 server 不在 LazyVim 的默认 server 表里，显式补键后走下面的
      -- mason=false 处理，由 PATH 上的 bash-language-server / fish-lsp /
      -- cmake-language-server 提供（二进制见 dev/languages/others.nix、cpp.nix）。
      -- bashls 自带 shellcheck 诊断，不再重复接 nvim-lint 的 shellcheck。
      for _, name in ipairs({ "bashls", "fish_lsp", "cmake" }) do
        opts.servers[name] = opts.servers[name] or {}
      end

      for name, server in pairs(opts.servers) do
        if name ~= "*" and type(server) == "table" then
          server.mason = false
        end
      end

      -- lang.cmake extra 用 neocmake（npm 的 neocmakelsp），Nix 侧提供的是
      -- cmake-language-server，所以关掉 neocmake，改用上面的 cmake。
      opts.servers.neocmake = vim.tbl_deep_extend("force", opts.servers.neocmake or {}, { enabled = false })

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
      -- 警告且插件路径失效。这里直接从 PATH 反查 Nix 包内的真实路径，挂给
      -- vtsls 的 globalPlugins；找不到就跳过（非 Nix 环境同样安全）。
      local vtsls = opts.servers.vtsls or {}
      opts.servers.vtsls = vtsls
      vtsls.settings = vtsls.settings or {}
      vtsls.settings.vtsls = vtsls.settings.vtsls or {}
      vtsls.settings.vtsls.tsserver = vtsls.settings.vtsls.tsserver or {}
      local plugins = {}
      local astro_nm = nix_node_modules("astro-ls")
      local astro_ts = astro_nm and (astro_nm .. "astro-language-server/packages/language-tools/ts-plugin")
      if exists(astro_ts) then
        plugins[#plugins + 1] = {
          name = "@astrojs/ts-plugin",
          location = astro_ts,
          enableForWorkspaceTypeScriptVersions = true,
        }
      end
      local svelte_nm = nix_node_modules("svelteserver")
      local svelte_ts = svelte_nm and (svelte_nm .. "svelte-language-server/packages/typescript-plugin")
      if exists(svelte_ts) then
        plugins[#plugins + 1] = {
          name = "typescript-svelte-plugin",
          location = svelte_ts,
          enableForWorkspaceTypeScriptVersions = true,
        }
      end
      local angular_nm = nix_node_modules("ngserver")
      local angular_ls = angular_nm and (angular_nm .. "@angular/language-server")
      if exists(angular_ls) then
        plugins[#plugins + 1] = {
          name = "@angular/language-server",
          location = angular_ls,
          enableForWorkspaceTypeScriptVersions = false,
        }
      end
      if #plugins > 0 then
        vtsls.settings.vtsls.tsserver.globalPlugins = plugins
      end

      -- Astro 的 tsdk 交给 nvim-lspconfig 自带的 before_init 处理
      -- （util.get_typescript_server_path 会优先找项目内的 typescript）。

      -- 显式声明前端三个 server（上面已统一设 mason=false），让
      -- nvim-lspconfig 的默认 cmd/root/filetypes 走 PATH 上的二进制。
      for _, name in ipairs({ "astro", "svelte", "angularls" }) do
        opts.servers[name] = vim.tbl_deep_extend("force", opts.servers[name] or {}, { mason = false })
      end
    end,
  },
}
