-- Simplified autocmds - filetype-specific moved to ftplugin/
local vim = vim
local api = vim.api

-- Restore cursor position
api.nvim_create_autocmd("BufReadPost", {
	pattern = "*",
	callback = function()
		local line = vim.fn.line("'\"")
		if line > 1 and line <= vim.fn.line("$") then
			vim.cmd("normal! g'\"")
		end
	end,
})

-- Prevent loss of clipboard when leaving buffer
-- Commented out: Running xsel on every BufLeave is very CPU intensive and slow
-- api.nvim_create_autocmd("BufLeave", {
-- 	pattern = "*",
-- 	callback = function()
-- 		vim.fn.system("xsel -ib", vim.fn.getreg('+'))
-- 	end,
-- })

-- Quickfix buffer mapping
api.nvim_create_autocmd("BufReadPost", {
	pattern = "quickfix",
	callback = function()
		vim.keymap.set('n', '<CR>', '<CR>', { buffer = true })
	end,
})

-- Large file handling
local large_file = 2 * 1024 * 1024 -- 2MB
api.nvim_create_autocmd("BufReadPre", {
	pattern = "*",
	callback = function(args)
		local file = vim.fn.expand("<afile>")
		local size = vim.fn.getfsize(file)
		
		-- Special handling for .pb.go files (protobuf generated)
		-- These are large but we still want LSP
		local is_protobuf = file:match("%.pb%.go$") ~= nil
		vim.b[args.buf].large_protobuf = is_protobuf and (size > 1024 * 1024 or size == -2)
		
		if (size > large_file or size == -2) and not is_protobuf then
			vim.b[args.buf].large_file = true
			vim.schedule(function()
				if not api.nvim_buf_is_valid(args.buf) then return end
				vim.opt_local.number = false
				vim.opt_local.relativenumber = false
				vim.opt_local.swapfile = false
				vim.opt_local.bufhidden = "unload"
				vim.opt_local.buftype = "nowrite"
				vim.opt_local.undolevels = -1
			end)
		elseif is_protobuf then
			-- For protobuf files: keep LSP but disable heavy features
			vim.opt_local.swapfile = false
			vim.opt_local.undolevels = 100  -- Limited undo
		end
	end,
})

-- Misc file types
api.nvim_create_autocmd({ "BufNewFile", "BufRead" }, {
	pattern = "*.conf",
	command = "setf dosini",
})
