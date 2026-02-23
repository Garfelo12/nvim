local map = vim.keymap.set

map("n","<Space>","",{})
vim.g.mapleader = " "

map("n", "à", "0", { noremap = true, silent = true})
map("n", "&", "1", { noremap = true, silent = true})
map("n", "é", "2", { noremap = true, silent = true})
map("n", "\"", "3", { noremap = true, silent = true})
map("n", "'", "4", { noremap = true, silent = true})
map("n", "(", "5", { noremap = true, silent = true})
map("n", "-", "6", { noremap = true, silent = true})
map("n", "è", "7", { noremap = true, silent = true})
map("n", "_", "8", { noremap = true, silent = true})
map("n", "ç", "9", { noremap = true, silent = true})
map("n", "0", "à", { noremap = true, silent = true})
map("n", "1", "&", { noremap = true, silent = true})
map("n", "2", "é", { noremap = true, silent = true})
map("n", "3", "\"", { noremap = true, silent = true})
map("n", "4", "'", { noremap = true, silent = true})
map("n", "5", "(", { noremap = true, silent = true})
map("n", "6", "-", { noremap = true, silent = true})
map("n", "7", "è", { noremap = true, silent = true})
map("n", "8", "_", { noremap = true, silent = true})
map("n", "9", "ç", { noremap = true, silent = true})

map("i", "jk",          "<Esc>",    { noremap = true, silent = true })
map("x", "jk",          "<Esc>",    { noremap = true, silent = true })
map("n", "<leader>e",   ":Ex<CR>",  { noremap = true, silent = true })
map("n", "<leader>w",   ":w<CR>",   { noremap = true, silent = true })
map("n", "<leader>wq",  ":wq<CR>",  { noremap = true, silent = true })
map("n", "<leader>wqa", ":wqa<CR>", { noremap = true, silent = true })
map("n", "<leader>q",   ":q<CR>",   { noremap = true, silent = true })
map("n", "<leader>qq",  ":q!<CR>",  { noremap = true, silent = true })
map("n", "<leader>qqa", ":qa!<CR>", { noremap = true, silent = true })

-- Terminal
map('t', '<Leader><ESC>', '<C-\\><C-n>', opts)
map('n', '<leader>te', ':terminal<CR>',  opts)

-- Goto
map("n", "gd", "<cmd>lua vim.lsp.buf.definition()<cr>", opts)

-- AZERTY -> chiffres
map({"n","x","v"}, "&", "1", opts)
map({"n","x","v"}, "é", "2", opts)
map({"n","x","v"}, '"', "3", opts)
map({"n","x","v"}, "'", "4", opts)
map({"n","x","v"}, "(", "5", opts)
map({"n","x","v"}, "-", "6", opts)
map({"n","x","v"}, "è", "7", opts)
map({"n","x","v"}, "_", "8", opts)
map({"n","x","v"}, "ç", "9", opts)
map({"n","x","v"}, "à", "0", opts)

-- chiffres -> AZERTY
map({"n","x","v"}, "1", "&", opts)
map({"n","x","v"}, "2", "é", opts)
map({"n","x","v"}, "3", '"', opts)
map({"n","x","v"}, "4", "'", opts)
map({"n","x","v"}, "5", "(", opts)
map({"n","x","v"}, "6", "-", opts)
map({"n","x","v"}, "7", "è", opts)
map({"n","x","v"}, "8", "_", opts)
map({"n","x","v"}, "9", "ç", opts)
map({"n","x","v"}, "0", "à", opts)

map("i", "jk",          "<Esc>",    opts)
map("x", "jk",          "<Esc>",    opts)
map("n", "<leader>e",   ":Ex<CR>",  opts)
map("n", "<leader>w",   ":w<CR>",   opts)
map("n", "<leader>wq",  ":wq<CR>",  opts)
map("n", "<leader>wqa", ":wqa<CR>", opts)
map("n", "<leader>q",   ":q<CR>",   opts)
map("n", "<leader>qq",  ":q!<CR>",  opts)
map("n", "<leader>qqa", ":qa!<CR>", opts)

map("n", "<C-j>", "10j", opts)
map("n", "<C-j>", "10j", opts)
map("v", "<C-j>", "10j", opts)
map("v", "<C-k>", "10k", opts)
map("x", "<C-k>", "10k", opts)
map("x", "<C-k>", "10k", opts)

-- Training
map("n", "<Esc>", "<Nop>", opts)

map({ "n", "i", "v" }, "<Up>", "<Nop>", opts)
map({ "n", "i", "v" }, "<Down>", "<Nop>", opts)
map({ "n", "i", "v" }, "<Left>", "<Nop>", opts)
map({ "n", "i", "v" }, "<Right>", "<Nop>", opts)

-- Trouble
map("n", "<leader>xx", function() require("trouble").toggle() end)
map("n", "<leader>xw", function() require("trouble").toggle("workspace_diagnostics") end)
map("n", "<leader>xd", function() require("trouble").toggle("document_diagnostics") end)
map("n", "<leader>xq", function() require("trouble").toggle("quickfix") end)
map("n", "<leader>xl", function() require("trouble").toggle("loclist") end)

-- LuaSnip
map({"i"}, "<C-K>",      function() require("luasnip").expand() end, {silent = true})
map({"i", "s"}, "<C-L>", function() require("luasnip").jump( 1) end, {silent = true})
map({"i", "s"}, "<C-J>", function() require("luasnip").jump(-1) end, {silent = true})
map({"i", "s"}, "<C-E>", function()
	if require("luasnip").choice_active() then
		require("luasnip").change_choice(1)
	end
end, {silent = true})

-- Telescope
map("n", "<leader>ff", "<cmd>Telescope find_files<CR>",      { desc = "Find files" })
map("n", "<leader>fg", "<cmd>Telescope live_grep<CR>",       { desc = "Grep text" })
map("n", "<leader>fb", "<cmd>Telescope buffers<CR>",         { desc = "List buffers" })
map("n", "<leader>fh", "<cmd>Telescope help_tags<CR>",       { desc = "Help tags" })

-- Window layout
map("n", "<C-w><C-t>", "<Cmd>VentanaTranspose<CR>")
map("n", "<C-w><C-f>", "<Cmd>VentanaShift<CR>")
map("n", "<C-w>f",     "<Cmd>VentanaShiftMaintainLinear<CR>")

-- Align
map("x", "ga", "<Plug>(EasyAlign)", { noremap = false })
map("n", "ga", "<Plug>(EasyAlign)", { noremap = false })

-- Format
map("n", "<leader>ma", "<CMD>:lua vim.lsp.buf.format({name = 'null-ls'})<CR>", opts)

-- Seach and replace
local opts = {}
map("n", "<leader>rs",  "<CMD>SearchReplaceSingleBufferSelections<CR>",      opts)
map("n", "<leader>ro",  "<CMD>SearchReplaceSingleBufferOpen<CR>",            opts)
map("n", "<leader>ra",  "<CMD>SearchReplaceSingleBufferCWord<CR>",           opts)
map("n", "<leader>rA",  "<CMD>SearchReplaceSingleBufferCWORD<CR>",           opts)
map("n", "<leader>re",  "<CMD>SearchReplaceSingleBufferCExpr<CR>",           opts)
map("n", "<leader>rf",  "<CMD>SearchReplaceSingleBufferCFile<CR>",           opts)
map("n", "<leader>rbs", "<CMD>SearchReplaceMultiBufferSelections<CR>",       opts)
map("n", "<leader>rbo", "<CMD>SearchReplaceMultiBufferOpen<CR>",             opts)
map("n", "<leader>rbw", "<CMD>SearchReplaceMultiBufferCWord<CR>",            opts)
map("n", "<leader>rbW", "<CMD>SearchReplaceMultiBufferCWORD<CR>",            opts)
map("n", "<leader>rbe", "<CMD>SearchReplaceMultiBufferCExpr<CR>",            opts)
map("n", "<leader>rbf", "<CMD>SearchReplaceMultiBufferCFile<CR>",            opts)

-- show the effects of a search / replace in a live preview window
vim.o.inccommand = "split"
