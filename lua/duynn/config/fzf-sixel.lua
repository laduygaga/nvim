-- Draw fzf-lua image previews with sixel where ueberzug can't work (Wayland, SSH)
local api = vim.api
local sixel = require("duynn.sixel")
local Previewer = require("fzf-lua.previewer.builtin").buffer_or_file

function Previewer:populate_terminal_cmd(tmpbuf, entry)
  if not entry._is_ueberzug then return end
  entry.do_not_cache = true
  entry.no_scrollbar = true
  self.clear_on_redraw = true
  self:set_preview_buf(tmpbuf, true)
  self:preview_buf_post(entry, true)

  local win = self.win.preview_winid
  local file = entry.path:match("^/") and entry.path
    or vim.fs.joinpath(self.opts.cwd or vim.uv.cwd(), entry.path)
  local pos = api.nvim_win_get_position(win)
  local config = api.nvim_win_get_config(win)
  sixel.draw(file, pos[1] + 1, pos[2] + 1, config.width - 1, config.height - 1, {
    valid = function() return api.nvim_win_is_valid(win) end,
    on_error = function(err) api.nvim_buf_set_lines(tmpbuf, 0, -1, false, vim.split(err, "\n")) end,
  })
  return true
end

-- fzf-lua calls this before each new preview and on close
function Previewer:stop_ueberzug()
  sixel.clear()
end
