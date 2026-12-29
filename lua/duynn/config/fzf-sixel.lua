-- Draw fzf-lua image previews with sixel where ueberzug can't work (Wayland, SSH)
local api = vim.api
local ffi = require("ffi")
local Previewer = require("fzf-lua.previewer.builtin").buffer_or_file

ffi.cdef([[
  struct fzf_winsize { unsigned short row, col, xpixel, ypixel; };
  int open(const char *path, int flags, ...);
  int close(int fd);
  int ioctl(int fd, unsigned long request, ...);
]])

-- tmux drops sequences longer than its input-buffer-size (1MB by default)
local MAX_BYTES = 1000000

local function cell_size()
  local ws = ffi.new("struct fzf_winsize")
  -- the terminal belongs to the parent (TUI) process, O_NOCTTY = 256
  local fd = ffi.C.open(("/proc/%d/fd/1"):format(vim.uv.os_getppid()), 256)
  if fd >= 0 then
    ffi.C.ioctl(fd, 0x5413, ws) -- TIOCGWINSZ
    ffi.C.close(fd)
  end
  if ws.xpixel == 0 or ws.ypixel == 0 then return 8, 16 end
  return math.floor(ws.xpixel / ws.col), math.floor(ws.ypixel / ws.row)
end

-- a tmux pane doesn't inherit SSH_CONNECTION from the client viewing it
local function over_ssh()
  if not vim.env.TMUX then return vim.env.SSH_CONNECTION ~= nil end
  local out = vim.system({ "tmux", "display", "-p", "#{client_pid}" }):wait()
  local file = io.open(("/proc/%s/environ"):format(vim.trim(out.stdout or "")), "rb")
  if not file then return false end
  local environ = file:read("*a")
  file:close()
  return environ:find("SSH_CONNECTION=", 1, true) ~= nil
end

local generation = 0
local shown = false

local function render(file, width, height, colors, done)
  local cmd = { "magick", file .. "[0]", "-resize", ("%dx%d>"):format(width, height) }
  -- dithering adds bytes, so skip it on reduced palettes
  if colors < 256 then table.insert(cmd, "+dither") end
  vim.list_extend(cmd, { "-colors", tostring(colors), "sixel:-" })
  vim.system(
    cmd,
    { text = false },
    vim.schedule_wrap(function(out)
      if out.code == 0 and #out.stdout > MAX_BYTES and width > 100 then
        render(file, math.floor(width * 0.75), math.floor(height * 0.75), 64, done)
      else
        done(out)
      end
    end)
  )
end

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
  local cell_w, cell_h = cell_size()
  local config = api.nvim_win_get_config(win)
  local current = generation

  render(file, (config.width - 1) * cell_w, (config.height - 1) * cell_h, over_ssh() and 64 or 256, function(out)
    if current ~= generation or not api.nvim_win_is_valid(win) then return end
    if out.code ~= 0 then
      api.nvim_buf_set_lines(tmpbuf, 0, -1, false, vim.split(out.stderr or "magick failed", "\n"))
      return
    end
    -- let neovim paint first, or it would draw over the image
    vim.cmd.redraw()
    local pos = api.nvim_win_get_position(win)
    api.nvim_ui_send(("\0277\027[%d;%dH%s\0278"):format(pos[1] + 2, pos[2] + 2, out.stdout))
    shown = true
  end)
  return true
end

-- fzf-lua calls this before each new preview and on close
function Previewer:stop_ueberzug()
  generation = generation + 1
  if shown then
    shown = false
    vim.cmd.mode() -- full repaint, erases the image
  end
end
