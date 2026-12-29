-- Draw images with sixel over neovim's own screen
local M = {}
local api = vim.api
local ffi = require("ffi")

ffi.cdef([[
  struct sixel_winsize { unsigned short row, col, xpixel, ypixel; };
  int open(const char *path, int flags, ...);
  int close(int fd);
  int ioctl(int fd, unsigned long request, ...);
]])

-- tmux drops sequences longer than its input-buffer-size (1MB by default)
local MAX_BYTES = 1000000

local function cell_size()
  local ws = ffi.new("struct sixel_winsize")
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

function M.clear()
  generation = generation + 1
  if shown then
    shown = false
    vim.cmd.mode() -- full repaint, erases the image
  end
end

-- row and col are the 0-based screen cell of the top left corner
function M.draw(file, row, col, cols, rows, opts)
  local cell_w, cell_h = cell_size()
  local current = generation
  local ssh = over_ssh()
  -- smaller image over SSH, to send less data
  local scale = ssh and 0.6 or 1
  local width, height = math.floor(cols * cell_w * scale), math.floor(rows * cell_h * scale)
  render(file, width, height, ssh and 64 or 256, function(out)
    if current ~= generation or not opts.valid() then return end
    if out.code ~= 0 then
      if opts.on_error then opts.on_error(out.stderr or "magick failed") end
      return
    end
    -- let neovim paint first, or it would draw over the image
    vim.cmd.redraw()
    api.nvim_ui_send(("\0277\027[%d;%dH%s\0278"):format(row + 1, col + 1, out.stdout))
    shown = true
  end)
end

local watcher = assert(vim.uv.new_timer())

-- called by ~/.config/lf/scope from a terminal buffer, x/y are lf's own cells
function M.terminal_draw(file, x, y, cols, rows, pid)
  M.clear()
  local win = api.nvim_get_current_win()
  if vim.bo[api.nvim_win_get_buf(win)].buftype ~= "terminal" then return "" end
  local border = api.nvim_win_get_config(win).border
  local offset = (border and border ~= "none") and 1 or 0
  local pos = api.nvim_win_get_position(win)
  local current = generation

  api.nvim_create_autocmd({ "WinLeave", "BufLeave", "WinClosed", "TermClose", "VimResized" }, {
    group = api.nvim_create_augroup("duynn_sixel_terminal", { clear = true }),
    once = true,
    callback = function() vim.schedule(M.clear) end,
  })
  local function alive() return vim.uv.kill(pid, 0) == 0 end
  -- the cleaner can't be relied on when lf quits, so watch the process
  watcher:start(100, 100, vim.schedule_wrap(function()
    if alive() then return end
    watcher:stop()
    M.clear()
  end))
  -- give lf time to finish painting its own screen
  vim.defer_fn(function()
    if current ~= generation then return end
    M.draw(file, pos[1] + offset + y, pos[2] + offset + x, cols, rows, {
      valid = function() return alive() and api.nvim_get_current_win() == win end,
    })
  end, 80)
  return ""
end

return M
