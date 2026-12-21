-- Rust executor mappings  
vim.keymap.set('n', '<leader>2', ':w<CR>:!clear<CR>:!cargo run<CR>', { buffer = true, silent = true })

-- LSP configuration for Rust
vim.lsp.config('rust_analyzer', {
    cmd = { 'rust-analyzer' },
    filetypes = { 'rust' },
    root_dir = function(bufnr, on_dir)
      local fname = vim.api.nvim_buf_get_name(bufnr)
      on_dir(vim.fs.root(fname, { 'Cargo.toml', 'rust-project.json', '.git' }))
    end,
    single_file_support = true,
    capabilities = require("duynn.lsp").get_capabilities(),
    before_init = function(init_params, config)
      if config.settings and config.settings['rust-analyzer'] then
        init_params.initializationOptions = config.settings['rust-analyzer']
      end
    end,
    settings = {
        ["rust-analyzer"] = {
            lru = { capacity = 128 },
            files = { excludeDirs = { "target", ".git" } },
            cargo = { loadOutDirsFromCheck = false, allFeatures = false },
            procMacro = { enable = true }, -- set to false to save more RAM if macro expansion isn't needed
            checkOnSave = true,
            check = { command = "check" },
        }
    },
})
vim.lsp.enable('rust_analyzer')
