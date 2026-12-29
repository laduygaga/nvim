local actions = require("fzf-lua").actions
local path = require("fzf-lua.path")

-- ueberzug only on a local Xorg session, sixel everywhere else
if not vim.env.DISPLAY or vim.env.WAYLAND_DISPLAY or vim.env.SSH_CONNECTION then
  require("duynn.config.fzf-sixel")
end

require('fzf-lua').setup({
  -- 1. Window layout (Floating)
  winopts = {
    height     = 0.85,      -- window height (85% of screen)
    width      = 0.80,      -- window width (80% of screen)
    row        = 0.35,      -- vertical position
    col        = 0.50,      -- horizontal position
    border     = 'rounded', -- options: 'single', 'double', 'rounded', 'none'
    preview = {
      delay = 100,              -- don't render images while still scrolling
      layout = 'horizontal',  -- preview on top, list on bottom
      horizontal = 'right:60%',    -- preview on left, list on right
    },
  },
  previewers = {
    builtin = {
      -- This allows the builtin previewer to handle images
      extensions = {
        ["png"] = { "ueberzug", "{file}" },
        ["jpg"] = { "ueberzug", "{file}" },
        ["jpeg"] = { "ueberzug", "{file}" },
        ["gif"] = { "ueberzug", "{file}" },
      },
    },
  },
  -- 2. Internal FZF behavior (Input at bottom)
  fzf_opts = {
    ['--layout'] = 'default', -- results grow UP from the bottom input
  },
  grep = {
    -- We append '--fixed-strings' (or '-F') to the default ripgrep options
    rg_opts = "--column --line-number --no-heading --color=always --smart-case --max-columns=4096 --fixed-strings",
  },
  files = {
    -- 1. Added --no-ignore to see .env even if it's in .gitignore
    -- 2. Kept --hidden to see files starting with a dot
    cmd = "fd --type f --hidden --no-ignore --follow --exclude .git",
    actions = {
      ["default"] = actions.file_edit,
      ["ctrl-y"] = function(selected, opts)
        -- path.entry_to_file strips icons and handles multi-selection
        local entry = path.entry_to_file(selected[1], opts)
        -- Copy the clean path to the + register
        vim.fn.setreg("+", entry.path)
        print("Copied clean path: " .. entry.path)
      end,
      -- smart open file
      ["ctrl-o"] = function(selected, opts)
        local entry = path.entry_to_file(selected[1], opts)
        local file_path = entry.path
        -- Optional: Fallback to system default for non-images
        -- Use "open" for macOS or "xdg-open" for Linux
        vim.fn.jobstart({ "xdg-open", file_path },
          {
            detach = true,
            stdout_buffered = true,
            on_stdout = function() end,
            on_stderr = function() end,
          }
        )
        print("Opening with system default: " .. file_path)
      end,
    }
  }
})
