-- GitLab-style diff colors and layouts for diffview.nvim

local function set_highlights()
  local dark = vim.o.background == "dark"
  local p
  if dark then
    p = {
      del = { gui = "#4a1e24", cterm = 52 },
      del_text = { gui = "#7a2a33", cterm = 88 },
      add = { gui = "#17372a", cterm = 22 },
      add_text = { gui = "#1f5c3e", cterm = 28 },
      ours = { gui = "#1b3350", cterm = 17 },
      ours_text = { gui = "#25507f", cterm = 24 },
      filler = { gui = "#2a2a2a", cterm = 235 },
    }
  else
    p = {
      del = { gui = "#fbe9eb", cterm = 224 },
      del_text = { gui = "#f9c9d0", cterm = 217 },
      add = { gui = "#ecfdf0", cterm = 194 },
      add_text = { gui = "#c3f0cf", cterm = 157 },
      ours = { gui = "#e9f3fc", cterm = 153 },
      ours_text = { gui = "#c0dcf5", cterm = 117 },
      filler = { gui = "#f5f5f5", cterm = 255 },
    }
  end

  local function hl(name, c)
    vim.api.nvim_set_hl(0, name, { bg = c.gui, ctermbg = c.cterm, fg = "NONE", ctermfg = "NONE" })
  end

  hl("DiffviewGitlabDel", p.del)
  hl("DiffviewGitlabDelText", p.del_text)
  hl("DiffviewGitlabAdd", p.add)
  hl("DiffviewGitlabAddText", p.add_text)
  hl("DiffviewGitlabOurs", p.ours)
  hl("DiffviewGitlabOursText", p.ours_text)
  hl("DiffviewGitlabTheirs", p.add)
  hl("DiffviewGitlabTheirsText", p.add_text)
  hl("DiffviewGitlabFiller", p.filler)
end

set_highlights()
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("DiffviewGitlabColors", { clear = true }),
  callback = set_highlights,
})

local function winhl(add, add_text, del)
  return table.concat({
    "DiffAdd:" .. add,
    "DiffChange:" .. add,
    "DiffText:" .. add_text,
    "DiffDelete:" .. del,
  }, ",")
end

-- Left/old side is red, right/new side is green. In the merge tool,
-- A (ours) is blue and C (theirs) is green; the result buffer is left alone.
local function style_window(winid, ctx)
  local merge = ctx.layout_name:match("^diff[34]") ~= nil
  local value
  if merge then
    if ctx.symbol == "a" then
      value = winhl("DiffviewGitlabOurs", "DiffviewGitlabOursText", "DiffviewGitlabFiller")
    elseif ctx.symbol == "c" then
      value = winhl("DiffviewGitlabTheirs", "DiffviewGitlabTheirsText", "DiffviewGitlabFiller")
    end
  elseif ctx.symbol == "a" then
    value = winhl("DiffviewGitlabDel", "DiffviewGitlabDelText", "DiffviewGitlabFiller")
  elseif ctx.symbol == "b" then
    value = winhl("DiffviewGitlabAdd", "DiffviewGitlabAddText", "DiffviewGitlabFiller")
  end

  if value then
    vim.wo[winid].winhl = value
  end
  vim.wo[winid].fillchars = "diff:╱"
end

local exclude_pathspecs = { ":(exclude)vendor/*" }

-- default_args are prepended, so a "--" there would turn user-supplied revs
-- into paths. Append the excludes after the user's args instead.
local lib = require("diffview.lib")
local diffview_open = lib.diffview_open
lib.diffview_open = function(args)
  args = vim.deepcopy(args or {})
  if not vim.tbl_contains(args, "--") then
    table.insert(args, "--")
  end
  vim.list_extend(args, exclude_pathspecs)
  return diffview_open(args)
end

require("diffview").setup({
  default_args = {
    DiffviewOpen = { "-uno" },
  },
  view = {
    default = { layout = "diff2_horizontal" },
    merge_tool = { layout = "diff3_mixed" },
    file_history = { layout = "diff2_horizontal" },
  },
  hooks = {
    diff_buf_win_enter = function(_, winid, ctx)
      style_window(winid, ctx)
    end,
  },
})
