-- ════════════════════════════════════════════════════════
--  Neovim config — targets Nvim >= 0.12
--
--  Minimalist RTL-first IDE. Core: vhdl_ls + snippets + treesitter
--  for VHDL / Verilog / SystemVerilog. Everything else is kept lean:
--  lazy.nvim + nvim-lspconfig (the portable, version-agnostic stack),
--  built-in statusline, netrw as the file explorer. No dashboard,
--  no fancy UI, no extra bloat.
-- ════════════════════════════════════════════════════════

-- Workaround for a packaging bug in some 0.12 nightly builds: vim.deprecate
-- tries to require 'vim.deprecated.health', which is missing, so ANY
-- deprecation warning crashes startup — including ones emitted by Neovim's
-- own runtime (e.g. vim.diagnostic uses the deprecated vim.validate form).
-- Neutralise it; deprecation notices are informational only.
vim.deprecate = function() end

-- ╭──────────────────────────────────────────────────────╮
-- │                      Options                          │
-- ╰──────────────────────────────────────────────────────╯
local o = vim.opt

o.termguicolors  = true
o.number         = true
o.relativenumber = true
o.signcolumn     = "yes"
o.updatetime     = 200
o.timeoutlen     = 400
o.scrolloff      = 6
o.expandtab      = true
o.shiftwidth     = 2
o.tabstop        = 2
o.ignorecase     = true
o.smartcase      = true
o.inccommand     = "split"
o.laststatus     = 2          -- per-window statusline
o.winborder      = "rounded"  -- default border for floats (hover, etc.)
o.arabicshape    = true       -- proper Arabic glyph shaping
o.shortmess:append("I")       -- skip the intro splash screen

-- Built-in statusline (replaces lualine): file, flags, branch, ft, position
o.statusline = " %f %m%r%=%{get(b:,'gitsigns_head','')}  %y  %l:%c  %P "

vim.diagnostic.config({
  virtual_text     = true,
  signs            = true,
  underline        = true,
  update_in_insert = false,
  severity_sort    = true,
})

vim.g.mapleader = " "  -- must be set before plugins load

-- ╭──────────────────────────────────────────────────────╮
-- │                     Autocmds                          │
-- ╰──────────────────────────────────────────────────────╯
local au = vim.api.nvim_create_autocmd

au("TextYankPost", {
  callback = function() vim.highlight.on_yank({ higroup = "IncSearch", timeout = 120 }) end,
})

--au("BufWritePre", {
--  pattern  = "*",
--  callback = function() vim.cmd([[%s/\s\+$//e]]) end,
--})

-- LSP keymaps, buffer-local, only once a server attaches
au("LspAttach", {
  callback = function(ev)
    local m = function(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { buffer = ev.buf, silent = true, desc = desc })
    end
    m("gd",         vim.lsp.buf.definition,                                  "Go to definition")
    m("K",          vim.lsp.buf.hover,                                       "Hover docs")
    m("gr",         vim.lsp.buf.references,                                  "References")
    m("<leader>ma", function() vim.lsp.buf.format({ name = "null-ls" }) end, "Format (null-ls)")
  end,
})

-- ClaudeCode: add file from any tree/explorer buffer
au("FileType", {
  pattern  = { "NvimTree", "neo-tree", "oil", "minifiles", "netrw", "snacks_picker_list" },
  callback = function(ev)
    vim.keymap.set("n", "<leader>as", "<cmd>ClaudeCodeTreeAdd<cr>",
      { buffer = ev.buf, silent = true, desc = "Add file to Claude" })
  end,
})

-- ╭──────────────────────────────────────────────────────╮
-- │                     Keymaps                           │
-- ╰──────────────────────────────────────────────────────╯
local map  = vim.keymap.set
local opts = { noremap = true, silent = true }

map("n", "<Space>", "", {})

-- AZERTY: swap number row so digits work as counts
map({ "n", "x", "v" }, "&", "1", opts)
map({ "n", "x", "v" }, "é", "2", opts)
map({ "n", "x", "v" }, '"', "3", opts)
map({ "n", "x", "v" }, "'", "4", opts)
map({ "n", "x", "v" }, "(", "5", opts)
map({ "n", "x", "v" }, "-", "6", opts)
map({ "n", "x", "v" }, "è", "7", opts)
map({ "n", "x", "v" }, "_", "8", opts)
map({ "n", "x", "v" }, "ç", "9", opts)
map({ "n", "x", "v" }, "à", "0", opts)
map({ "n", "x", "v" }, "1", "&", opts)
map({ "n", "x", "v" }, "2", "é", opts)
map({ "n", "x", "v" }, "3", '"', opts)
map({ "n", "x", "v" }, "4", "'", opts)
map({ "n", "x", "v" }, "5", "(", opts)
map({ "n", "x", "v" }, "6", "-", opts)
map({ "n", "x", "v" }, "7", "è", opts)
map({ "n", "x", "v" }, "8", "_", opts)
map({ "n", "x", "v" }, "9", "ç", opts)
map({ "n", "x", "v" }, "0", "à", opts)

-- Escape
map({ "i", "x" }, "jk", "<Esc>", opts)

-- File operations
map("n", "<leader>e",   ":Ex<CR>",   opts)
map("n", "<leader>w",   ":w<CR>",    opts)
map("n", "<leader>wq",  ":wq<CR>",   opts)
map("n", "<leader>wqa", ":wqa<CR>",  opts)
map("n", "<leader>q",   ":q<CR>",    opts)
map("n", "<leader>qq",  ":q!<CR>",   opts)
map("n", "<leader>qqa", ":qa!<CR>",  opts)

-- Navigation
map({ "n", "v", "x" }, "<C-j>", "10j", opts)
map({ "n", "v", "x" }, "<C-k>", "10k", opts)

-- Terminal
map("t", "<Leader><ESC>", "<C-\\><C-n>",  opts)
map("n", "<leader>te",    ":terminal<CR>", opts)

-- Training: disable Escape and arrow keys to enforce hjkl
map("n",               "<Esc>",   "<Nop>", opts)
map({ "n", "i", "v" }, "<Up>",    "<Nop>", opts)
map({ "n", "i", "v" }, "<Down>",  "<Nop>", opts)
map({ "n", "i", "v" }, "<Left>",  "<Nop>", opts)
map({ "n", "i", "v" }, "<Right>", "<Nop>", opts)

-- Telescope
map("n", "<leader>ff", "<cmd>Telescope find_files<CR>", { desc = "Find files" })
map("n", "<leader>fg", "<cmd>Telescope live_grep<CR>",  { desc = "Grep" })
map("n", "<leader>fb", "<cmd>Telescope buffers<CR>",    { desc = "Buffers" })
map("n", "<leader>fh", "<cmd>Telescope help_tags<CR>",  { desc = "Help" })

-- Jumper (via Telescope)
map("n", "<leader>zd", function() require("telescope").extensions.jumper.jump_to_directory() end, opts)
map("n", "<leader>zf", function() require("telescope").extensions.jumper.jump_to_file() end,      opts)
map("n", "<leader>zu", function() require("telescope").extensions.jumper.find_in_files() end,     opts)

-- Trouble
map("n", "<leader>xx", function() require("trouble").toggle() end,                                            opts)
map("n", "<leader>xw", function() require("trouble").toggle({ mode = "diagnostics" }) end,                    opts)
map("n", "<leader>xd", function() require("trouble").toggle({ mode = "diagnostics", filter = { buf = 0 } }) end, opts)
map("n", "<leader>xq", function() require("trouble").toggle({ mode = "qflist" }) end,                         opts)
map("n", "<leader>xl", function() require("trouble").toggle({ mode = "loclist" }) end,                        opts)

-- LuaSnip
map({ "i" },      "<C-K>", function() require("luasnip").expand() end,    { silent = true })
map({ "i", "s" }, "<C-L>", function() require("luasnip").jump(1) end,     { silent = true })
map({ "i", "s" }, "<C-J>", function() require("luasnip").jump(-1) end,    { silent = true })
map({ "i", "s" }, "<C-E>", function()
  if require("luasnip").choice_active() then require("luasnip").change_choice(1) end
end, { silent = true })

-- Alignment
map("x", "ga", "<Plug>(EasyAlign)", { noremap = false })
map("n", "ga", "<Plug>(EasyAlign)", { noremap = false })

-- Search and replace
map("n", "<leader>rs",  "<CMD>SearchReplaceSingleBufferSelections<CR>",  opts)
map("n", "<leader>ro",  "<CMD>SearchReplaceSingleBufferOpen<CR>",        opts)
map("n", "<leader>ra",  "<CMD>SearchReplaceSingleBufferCWord<CR>",       opts)
map("n", "<leader>rA",  "<CMD>SearchReplaceSingleBufferCWORD<CR>",       opts)
map("n", "<leader>re",  "<CMD>SearchReplaceSingleBufferCExpr<CR>",       opts)
map("n", "<leader>rf",  "<CMD>SearchReplaceSingleBufferCFile<CR>",       opts)
map("n", "<leader>rbs", "<CMD>SearchReplaceMultiBufferSelections<CR>",   opts)
map("n", "<leader>rbo", "<CMD>SearchReplaceMultiBufferOpen<CR>",         opts)
map("n", "<leader>rbw", "<CMD>SearchReplaceMultiBufferCWord<CR>",        opts)
map("n", "<leader>rbW", "<CMD>SearchReplaceMultiBufferCWORD<CR>",        opts)
map("n", "<leader>rbe", "<CMD>SearchReplaceMultiBufferCExpr<CR>",        opts)
map("n", "<leader>rbf", "<CMD>SearchReplaceMultiBufferCFile<CR>",        opts)

-- Window layout (ventana.nvim)
map("n", "<C-w><C-t>", "<Cmd>VentanaTranspose<CR>",            opts)
map("n", "<C-w><C-f>", "<Cmd>VentanaShift<CR>",                opts)
map("n", "<C-w>f",     "<Cmd>VentanaShiftMaintainLinear<CR>",  opts)

-- Claude Code
map("n", "<leader>ac", "<cmd>ClaudeCode<cr>",            { desc = "Toggle Claude" })
map("n", "<leader>af", "<cmd>ClaudeCodeFocus<cr>",       { desc = "Focus Claude" })
map("n", "<leader>ar", "<cmd>ClaudeCode --resume<cr>",   { desc = "Resume Claude" })
map("n", "<leader>aC", "<cmd>ClaudeCode --continue<cr>", { desc = "Continue Claude" })
map("n", "<leader>am", "<cmd>ClaudeCodeSelectModel<cr>", { desc = "Select model" })
map("n", "<leader>ab", "<cmd>ClaudeCodeAdd %<cr>",       { desc = "Add buffer" })
map("v", "<leader>as", "<cmd>ClaudeCodeSend<cr>",        { desc = "Send to Claude" })
map("n", "<leader>aa", "<cmd>ClaudeCodeDiffAccept<cr>",  { desc = "Accept diff" })
map("n", "<leader>ad", "<cmd>ClaudeCodeDiffDeny<cr>",    { desc = "Deny diff" })

-- ── RTL / Language layout (<leader>L prefix) ─────────────
map("n", "<leader>Lr", function()                       -- toggle right-to-left
  local rl = vim.opt.rightleft:get()
  vim.opt.rightleft    = not rl
  vim.opt.rightleftcmd = not rl and "search" or ""
end, { desc = "Toggle RTL" })
map("n", "<leader>La", "<cmd>setlocal arabic<CR>",                  { desc = "Arabic mode" })
map("n", "<leader>Lh", "<cmd>setlocal rightleft keymap=hebrew<CR>", { desc = "Hebrew mode" })
map("n", "<leader>Le", "<cmd>setlocal norightleft keymap=<CR>",     { desc = "LTR (reset)" })
-- In insert mode, built-in <C-^> toggles between active keymap and none

-- ╭──────────────────────────────────────────────────────╮
-- │                  lazy.nvim bootstrap                  │
-- ╰──────────────────────────────────────────────────────╯
-- This build of Nvim 0.12 ships without vim.pack, so we use lazy.nvim
-- (the standard, version-agnostic plugin manager).
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable",
    "https://github.com/folke/lazy.nvim.git", lazypath })
  if vim.v.shell_error ~= 0 then
    error("Failed to clone lazy.nvim:\n" .. out)
  end
end
vim.opt.rtp:prepend(lazypath)

-- ╭──────────────────────────────────────────────────────╮
-- │                      Plugins                          │
-- ╰──────────────────────────────────────────────────────╯
require("lazy").setup({

  -- ── Theme (the one UI plugin kept) ───────────────────
  {
    "navarasu/onedark.nvim",
    priority = 1000,
    config = function()
      require("onedark").setup({ style = "darker" })
      require("onedark").load()
    end,
  },

  -- ── Git gutter signs (also feeds the statusline branch)
  { "lewis6991/gitsigns.nvim", opts = {} },

  -- ── Fuzzy finder ─────────────────────────────────────
  {
    "nvim-telescope/telescope.nvim",
    dependencies = { "nvim-lua/plenary.nvim", "nvim-tree/nvim-web-devicons" },
    opts = {
      defaults = {
        sorting_strategy     = "ascending",
        layout_config        = { prompt_position = "top" },
        file_ignore_patterns = { "node_modules", "%.git/" },
      },
      pickers = {
        find_files = { theme = "dropdown" },
        live_grep  = { theme = "dropdown" },
        buffers    = { theme = "dropdown", sort_mru = true, ignore_current_buffer = true },
      },
    },
  },
  {
    "homerours/jumper.nvim",
    dependencies = { "nvim-telescope/telescope.nvim" },
    config = function()
      require("jumper").setup({})
    end,
  },

  -- ── Treesitter (main branch — follows upstream lazy.nvim guide) ─
  -- VHDL / Verilog are the mandated languages (the verilog parser also
  -- covers SystemVerilog); the rest are sensible defaults for editing.
  {
    "nvim-treesitter/nvim-treesitter",
    lazy  = false,
    build = ":TSUpdate",
    config = function()
      -- SystemVerilog buffers use the verilog parser
      vim.treesitter.language.register("verilog", "systemverilog")

      require("nvim-treesitter").install({
        "vhdl", "verilog",
        "lua", "vim", "bash", "json", "yaml", "toml", "markdown",
      })

      vim.api.nvim_create_autocmd("FileType", {
        pattern = {
          "vhdl", "verilog", "systemverilog",
          "lua", "vim", "sh", "bash", "json", "yaml", "toml", "markdown",
        },
        callback = function() pcall(vim.treesitter.start) end,
      })
    end,
  },

  -- ── Diagnostics list ─────────────────────────────────
  {
    "folke/trouble.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    opts = {},
  },

  -- ── LSP ──────────────────────────────────────────────
  {
    "neovim/nvim-lspconfig",
    dependencies = { "hrsh7th/cmp-nvim-lsp" },
    config = function()
      -- rust_hdl VHDL language server (binary: vhdl_ls)
      require("lspconfig").vhdl_ls.setup({
        capabilities = require("cmp_nvim_lsp").default_capabilities(),
      })
    end,
  },

  -- ── Completion + snippets ────────────────────────────
  {
    "hrsh7th/nvim-cmp",
    event = "InsertEnter",
    dependencies = {
      "hrsh7th/cmp-nvim-lsp",
      "hrsh7th/cmp-buffer",
      "hrsh7th/cmp-path",
      "saadparwaiz1/cmp_luasnip",
      {
        "L3MON4D3/LuaSnip",
        version = "v2.*",
        config = function()
          -- Snippets — load vscode-style snippets from ./snippets (unchanged)
          require("luasnip.loaders.from_vscode").lazy_load({
            paths = { vim.fn.stdpath("config") .. "/snippets" },
          })
        end,
      },
    },
    config = function()
      local cmp = require("cmp")
      cmp.setup({
        snippet = {
          expand = function(args) require("luasnip").lsp_expand(args.body) end,
        },
        mapping = cmp.mapping.preset.insert({
          ["<C-b>"]     = cmp.mapping.scroll_docs(-4),
          ["<C-f>"]     = cmp.mapping.scroll_docs(4),
          ["<C-Space>"] = cmp.mapping.complete(),
          ["<C-e>"]     = cmp.mapping.abort(),
          ["<Tab>"]     = cmp.mapping.confirm({ select = true }),
        }),
        sources = cmp.config.sources(
          { { name = "nvim_lsp" }, { name = "luasnip" } },
          { { name = "buffer" } }
        ),
      })
      cmp.setup.cmdline({ "/", "?" }, {
        mapping = cmp.mapping.preset.cmdline(),
        sources = { { name = "buffer" } },
      })
      cmp.setup.cmdline(":", {
        mapping  = cmp.mapping.preset.cmdline(),
        sources  = cmp.config.sources({ { name = "path" } }, { { name = "cmdline" } }),
        matching = { disallow_symbol_nonprefix_matching = false },
      })
    end,
  },

  -- ── Formatter — vhdl-beautify (none-ls), unchanged ───
  -- External `vhdl-beautify` over stdin, triggered by <leader>ma.
  {
    "nvimtools/none-ls.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    config = function()
      local null_ls = require("null-ls")
      local h       = require("null-ls.helpers")

      local vhdl_beautify = h.make_builtin({
        name      = "vhdl_beautify",
        method    = null_ls.methods.FORMATTING,
        filetypes = { "vhdl", "vhd" },
        generator = h.formatter_factory({
          command  = "vhdl-beautify",
          args     = {},
          to_stdin = true,
        }),
      })

      null_ls.setup({ sources = { vhdl_beautify } })
    end,
  },

  -- ── LSP definition peek ──────────────────────────────
  {
    "rmagatti/goto-preview",
    opts = {
      width                          = 120,
      height                         = 15,
      border                         = { "↖", "─", "┐", "│", "┘", "─", "└", "│" },
      default_mappings               = true,
      focus_on_open                  = true,
      dismiss_on_move                = false,
      force_close                    = true,
      bufhidden                      = "wipe",
      stack_floating_preview_windows = true,
      preview_window_title           = { enable = true, position = "left" },
      zindex                         = 1,
    },
  },

  -- ── Editing niceties ─────────────────────────────────
  {
    "echasnovski/mini.nvim",
    version = "*",
    config  = function() require("mini.ai").setup() end,
  },
  { "junegunn/vim-easy-align" },
  { "tpope/vim-repeat" },
  { "justinmk/vim-sneak" },
  {
    "roobert/search-replace.nvim",
    opts = {
      default_replace_single_buffer_options = "gcI",
      default_replace_multi_buffer_options  = "egcI",
    },
  },
  { "jyscao/ventana.nvim" },

  -- ── Claude Code (native terminal, no snacks dependency)
  {
    "coder/claudecode.nvim",
    opts = { terminal = { provider = "native" } },
    cmd = {
      "ClaudeCode", "ClaudeCodeFocus", "ClaudeCodeSelectModel",
      "ClaudeCodeAdd", "ClaudeCodeSend", "ClaudeCodeTreeAdd",
      "ClaudeCodeStatus", "ClaudeCodeStart", "ClaudeCodeStop",
      "ClaudeCodeOpen", "ClaudeCodeClose",
      "ClaudeCodeDiffAccept", "ClaudeCodeDiffDeny", "ClaudeCodeCloseAllDiffs",
    },
  },

  -- ── Oil file explorer
  {
    'stevearc/oil.nvim',
    ---@module 'oil'
    ---@type oil.SetupOpts
    opts = {},
    -- Optional dependencies
    dependencies = { { "nvim-mini/mini.icons", opts = {} } },
    -- dependencies = { "nvim-tree/nvim-web-devicons" }, -- use if you prefer nvim-web-devicons
    -- Lazy loading is not recommended because it is very tricky to make it work correctly in all situations.
    lazy = false,
  },

}, {
  lockfile         = vim.fn.stdpath("config") .. "/lazy-lock.json",
  change_detection = { notify = false },
})
