-- Go specific settings
vim.keymap.set('n', '<leader>2', ':w<CR>:%w !go run %<CR>', { buffer = true })
vim.keymap.set('n', '<leader>f', ':%!gofmt<cr>', { buffer = true })

-- Comment mappings
vim.keymap.set('v', 'g//', ':norm 0i// <esc>', { buffer = true, silent = true })
vim.keymap.set('v', 'g/', ':norm 0xxx<esc>', { buffer = true, silent = true })

-- DAP mappings
vim.keymap.set('n', '<leader>b', function() require('dap').toggle_breakpoint() end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>B', function() require('dap').set_breakpoint(vim.fn.input('Breakpoint Condition: ')) end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>dl', function() require('dap').set_breakpoint(nil, nil, vim.fn.input('Log point message: ')) end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>dv', function() require('dapui').eval() end, { buffer = true, desc = 'Evaluate expression under cursor' })
vim.keymap.set('x', '<CR>', function() require('dapui').eval() end, { buffer = true, desc = 'Evaluate selection' })
vim.keymap.set('n', '<leader>dT', '<cmd>DapVirtualTextToggle<CR>', { buffer = true, desc = 'Toggle DAP virtual text' })
vim.keymap.set('n', '<leader>dc', function() require('dap').continue() end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>ds', function() require('dap').terminate() end, { buffer = true, silent = true })
vim.keymap.set('n', '<F8>', function() require('dap').step_over() end, { buffer = true, silent = true })
vim.keymap.set('n', '<F9>', function() require('dap').step_into() end, { buffer = true, silent = true })
vim.keymap.set('n', '<F10>', function() require('dap').step_out() end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>dr', function() require('dap').repl.toggle() end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>du', function() require("dapui").toggle() end, { buffer = true, silent = true })

-- LSP configuration for Go
vim.lsp.config('gopls', {
  cmd = { 'gopls' },
  cmd_env = {
    GOMEMLIMIT = "2GiB",
    GOGC = "100",
  },
  filetypes = { 'go', 'gomod', 'gowork', 'gotmpl' },
  root_dir = function(bufnr, on_dir)
    local fname = vim.api.nvim_buf_get_name(bufnr)
    if not vim.g._go_env_paths then
      local out = vim.fn.systemlist({ 'go', 'env', 'GOMODCACHE', 'GOROOT' })
      vim.g._go_env_paths = {
        mod_cache = out[1] or '',
        std_lib = out[2] or '',
      }
    end
    local paths = vim.g._go_env_paths
    if (paths.std_lib ~= '' and fname:sub(1, #paths.std_lib) == paths.std_lib)
      or (paths.mod_cache ~= '' and fname:sub(1, #paths.mod_cache) == paths.mod_cache) then
      local clients = vim.lsp.get_clients({ name = 'gopls' })
      if #clients > 0 then
        on_dir(clients[#clients].config.root_dir)
      end
      return
    end
    on_dir(vim.fs.root(fname, { 'go.work', 'go.mod', '.git' }))
  end,
  single_file_support = true,
  capabilities = require("duynn.lsp").get_capabilities(),
  flags = { debounce_text_changes = 200 },
  settings = {
    gopls = {
      analyses = {
        staticcheck = false,
        unusedparams = false,
        nilness = false,
        shadow = false,
        unusedwrite = false,
        unreachable = false,
      },
      staticcheck = false,
      directoryFilters = {
        '-**/vendor',
        '-**/testdata',
        '-**/node_modules',
      },
      expandWorkspaceToModule = false,
    },
  },
})
vim.lsp.enable('gopls')
