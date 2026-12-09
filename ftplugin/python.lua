-- Python specific settings
vim.keymap.set('n', '<leader>2', ':%w !python3<CR>', { buffer = true })
vim.keymap.set('v', '<leader>2', '!python3<CR>', { buffer = true })

-- Comment mappings
vim.keymap.set('v', 'g//', ':norm 0i# <esc>', { buffer = true, silent = true })
vim.keymap.set('v', 'g/', ':norm 0xx<esc>', { buffer = true, silent = true })

-- DAP mappings
vim.keymap.set('n', '<leader>b', function() require('dap').toggle_breakpoint() end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>B', function() require('dap').set_breakpoint(vim.fn.input('Breakpoint Condition: ')) end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>dl', function() require('dap').set_breakpoint(nil, nil, vim.fn.input('Log point message: ')) end, { buffer = true, silent = true })
vim.cmd([[vnoremap <buffer> <silent> <CR> :lua require("dapui").eval()<CR>]])
vim.keymap.set('n', '<leader>dc', function() require('dap').continue() end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>ds', function() require('dap').terminate() end, { buffer = true, silent = true })
vim.keymap.set('n', '<F8>', function() require('dap').step_over() end, { buffer = true, silent = true })
vim.keymap.set('n', '<F9>', function() require('dap').step_into() end, { buffer = true, silent = true })
vim.keymap.set('n', '<F10>', function() require('dap').step_out() end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>dr', function() require('dap').repl.toggle() end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>du', function() require("dapui").toggle() end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>df', function() require('dap-python').test_method() end, { buffer = true, silent = true })
vim.keymap.set('n', '<leader>do', function() require('dap-python').test_class() end, { buffer = true, silent = true })

-- LSP configuration for Python
vim.lsp.config('pyright', {
  cmd = { 'pyright-langserver', '--stdio' },
  filetypes = { 'python' },
  root_dir = function(bufnr, on_dir)
    local fname = vim.api.nvim_buf_get_name(bufnr)
    local clients = vim.lsp.get_clients({ name = 'pyright' })

    if fname:match('/site%-packages/')
      or fname:match('/dist%-packages/')
      or fname:match('/lib/python%d*%.?%d*/')
      or fname:match('/typeshed') then
      if #clients > 0 then
        on_dir(clients[#clients].config.root_dir)
      end
      return
    end

    local root = vim.fs.root(fname, {
      'pyproject.toml', 'setup.py', 'setup.cfg', 'requirements.txt',
      'Pipfile', 'pyrightconfig.json', '.git',
    })
    if not root and #clients > 0 then
      root = clients[#clients].config.root_dir
    end
    on_dir(root)
  end,
  single_file_support = true,
  capabilities = require("duynn.lsp").get_capabilities(),
  settings = {
    python = {
      analysis = {
        autoSearchPaths = true,
        useLibraryCodeForTypes = false,
        diagnosticMode = 'openFilesOnly',
      },
    },
  },
})
vim.lsp.enable('pyright')
