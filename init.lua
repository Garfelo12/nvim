-- ════════════════════════════════════════════════════════
--  Neovim config — targets Nvim >= 0.12
--
--  Minimalist RTL-first IDE. Core: dvt + snippets + treesitter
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

-- Copy to system clipboard
local osc52 = require('vim.ui.clipboard.osc52')
vim.g.clipboard = {
  name = 'OSC 52',
  copy = {
    ['+'] = osc52.copy('+'),
    ['*'] = osc52.copy('*'),
  },
  paste = {
    -- terminals almost never allow clipboard *reads*; fall back to the
    -- unnamed register so "+p still does something sane inside nvim
    ['+'] = function() return vim.split(vim.fn.getreg('"'), '\n') end,
    ['*'] = function() return vim.split(vim.fn.getreg('"'), '\n') end,
  },
}
o.clipboard = 'unnamedplus'

-- Put the bundled formatter/ dir on PATH so null-ls finds the local
-- formatters (vhdl-beautify, verible-verilog-format, …) without relying on
-- the shell PATH. Drop any formatter binary/script into formatter/ and it
-- just works.
do
  local sep     = vim.fn.has("win32") == 1 and ";" or ":"
  local fmt_dir = vim.fn.stdpath("config") .. "/formatter"
  vim.env.PATH  = fmt_dir .. sep .. (vim.env.PATH or "")
end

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
o.laststatus     = 2                     -- per-window statusline
o.winborder      = "rounded"             -- default border for floats (hover, etc.)
o.arabicshape    = true                  -- proper Arabic glyph shaping
-- o.wrap           = false
o.shortmess:append("I")                  -- skip the intro splash screen

-- Error / warning count for the statusline (Verilog/SV buffers only). Counts
-- every diagnostic in the buffer (verilator + LSP), i.e. the gutter dots.
function _G.StatuslineLint()
  local ft = vim.bo.filetype
  if ft ~= "systemverilog" and ft ~= "verilog" then return "" end
  local sev   = vim.diagnostic.severity
  local count = vim.diagnostic.count(0)
  local e, w  = count[sev.ERROR] or 0, count[sev.WARN] or 0
  return ("%sE:%d%%* %sW:%d%%*  "):format(
    e > 0 and "%#DiagnosticError#" or "", e,
    w > 0 and "%#DiagnosticWarn#"  or "", w)
end
vim.api.nvim_create_autocmd("DiagnosticChanged", { command = "redrawstatus!" })

-- Tab pages live in the statusline instead of a top bar. Only drawn in the
-- active window, and only when there is more than one tab. Clickable.
o.showtabline = 0
function _G.StatuslineTabs()
  local tabs = vim.api.nvim_list_tabpages()
  if #tabs < 2 or tonumber(vim.g.actual_curwin) ~= vim.api.nvim_get_current_win() then
    return ""
  end
  local current, out = vim.api.nvim_get_current_tabpage(), {}
  for i, tab in ipairs(tabs) do
    local hl = tab == current and "TabLineSel" or "TabLine"
    out[#out + 1] = ("%%%dT%%#%s# %d %%*%%T"):format(i, hl, i)
  end
  return table.concat(out) .. "  "
end

-- Built-in statusline (replaces lualine): file, flags, lint, branch, ft, position
o.statusline = "%{%v:lua.StatuslineTabs()%} %f %m%r%=%{%v:lua.StatuslineLint()%}%{get(b:,'gitsigns_head','')}  %y  %l:%c  %P "

vim.g.mapleader = " "  -- must be set before plugins load

-- ╭──────────────────────────────────────────────────────╮
-- │                     Diagnotic                          │
-- ╰──────────────────────────────────────────────────────╯
-- Diagnostics: rely on a floating box rather than inline squiggles
vim.diagnostic.config({
  underline     = { severity = vim.diagnostic.severity.ERROR },  -- errors only; false = none
  signs = {                  -- gutter dots, coloured by severity
    text = {
      [vim.diagnostic.severity.ERROR] = "●",
      [vim.diagnostic.severity.WARN]  = "●",
      [vim.diagnostic.severity.INFO]  = "·",
      [vim.diagnostic.severity.HINT]  = "·",
    },
  },
  severity_sort = true,
  virtual_text  = false,     -- no inline text; the float carries the message
  float = {
    focusable = false,
    border    = "rounded",
    source    = true,        -- show which server (dvt/null-ls) emitted it
    header    = "",
    prefix    = "",
  },
})

-- ╭──────────────────────────────────────────────────────╮
-- │                     Autocmds                          │
-- ╰──────────────────────────────────────────────────────╯
local au = vim.api.nvim_create_autocmd

au("TextYankPost", {
  callback = function() vim.highlight.on_yank({ higroup = "IncSearch", timeout = 120 }) end,
})

au("BufWritePre", {
  pattern  = "*",
  callback = function() vim.cmd([[%s/\s\+$//e]]) end,
})

-- LSP keymaps, buffer-local, only once a server attaches
au("LspAttach", {
  callback = function(ev)
    local m = function(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { buffer = ev.buf, silent = true, desc = desc })
    end
    -- Navigation
    m("gD",         vim.lsp.buf.declaration,        "Declaration")
    m("gd",         vim.lsp.buf.definition,         "Go to definition")
    m("gy",         vim.lsp.buf.type_definition,    "Type definition")
    m("gr",         vim.lsp.buf.references,         "References")
    -- Diagnostics
    m("K",          vim.lsp.buf.hover,              "Hover docs")
    -- Call hierarchy
    m("<leader>ci", vim.lsp.buf.incoming_calls,     "Incoming calls")
    m("<leader>co", vim.lsp.buf.outgoing_calls,     "Outgoing calls")
    -- Magnify
    m("<leader>ma", function() vim.lsp.buf.format({ name = "null-ls" }) end, "Format (null-ls)")
  end,
})

-- Pop the diagnostic box when the cursor sits on a line for `updatetime` ms
au("CursorHold", {
  callback = function()
    vim.diagnostic.open_float(nil, { focus = false, scope = "line" })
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
--map("n", "<leader>e",   ":Ex<CR>",   opts)
map("n", "<leader>e",   ":Oil<CR>",   opts)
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

-- Tab pages (<leader>t prefix; th/tt/tv/te are terminals)
map("n", "<leader>tn", "<cmd>tabnew<CR>",      { desc = "Tab: new" })
map("n", "<leader>tc", "<cmd>tabclose<CR>",    { desc = "Tab: close" })
map("n", "<leader>to", "<cmd>tabonly<CR>",     { desc = "Tab: close others" })
map("n", "<leader>tl", "<cmd>tabnext<CR>",     { desc = "Tab: next" })
map("n", "<leader>tp", "<cmd>tabprevious<CR>", { desc = "Tab: previous" })
map("n", "<leader>t>", "<cmd>+tabmove<CR>",    { desc = "Tab: move right" })
map("n", "<leader>t<", "<cmd>-tabmove<CR>",    { desc = "Tab: move left" })
map("n", "<leader>ts", "<cmd>tab split<CR>",   { desc = "Tab: open current file" })
-- <leader> + number row (unshifted AZERTY) jumps to that tab
for i, key in ipairs({ "&", "é", '"', "'", "(", "-", "è", "_", "ç" }) do
  map("n", "<leader>" .. key, "<cmd>tabnext " .. i .. "<CR>", { desc = "Tab: go to " .. i })
end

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

-- Treesitter
map("n", "<leader>fs", "<cmd>Telescope treesitter<CR>", { desc = "Symbols (treesitter)" })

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

-- Cd to current directory
map("n", "<leader>cd", function()
  local dir
  if vim.bo.filetype == "oil" then
    dir = require("oil").get_current_dir()      -- the folder Oil is showing
  else
    dir = vim.fn.expand("%:p:h")                -- the current file's folder
  end
  if dir and dir ~= "" then
    vim.cmd.cd(vim.fn.fnameescape(dir))
    vim.notify("cwd → " .. vim.fn.getcwd())
  end
end, { desc = "cd to current dir (file or Oil)" })

-- Grep in dir
map("n", "<leader>fG", function()
  vim.ui.input({ prompt = "Grep in dir: ", default = vim.fn.getcwd(), completion = "dir" }, function(dir)
    if dir and dir ~= "" then
      require("telescope.builtin").live_grep({ cwd = dir })
    end
  end)
end, { desc = "Grep in a specific dir" })

-- ╭──────────────────────────────────────────────────────╮
-- │                  lazy.nvim bootstrap                  │
-- ╰──────────────────────────────────────────────────────╯
-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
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

  -- ── Git UI (Magit-like status, commit, rebase, log) ──
  {
    "NeogitOrg/neogit",
    dependencies = {
      "nvim-lua/plenary.nvim",
      "sindrets/diffview.nvim",
      "nvim-telescope/telescope.nvim",
    },
    cmd = "Neogit",
    keys = {
      { "<leader>gg", "<cmd>Neogit<cr>", desc = "Git status (Neogit)" },
    },
    opts = {},
  },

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

  -- ──File system navigation ─────────────────────────────────────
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
  -- ── Treesitter (main — required for Neovim 0.12) ────────
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "master",
    build = ":TSUpdate",
    event = { "BufReadPost", "BufNewFile" },
    config = function()
      require("nvim-treesitter.configs").setup({
        -- The `verilog` parser (gmlarumbe/tree-sitter-systemverilog) is
        -- auto-aliased to the `systemverilog` filetype by nvim-treesitter,
        -- so it drives highlight/indent for both .v/.vh and .sv/.svh.
        ensure_installed = {
          "lua", "vim", "vimdoc", "bash", "python",
          "c", "cpp", "vhdl", "verilog",
        },
        auto_install = true,
        highlight = { enable = true },
        indent = { enable = true },
      })
    end,
  },

-- ── Text objects (main) ─────────────────────────────────
  {
    "nvim-treesitter/nvim-treesitter-textobjects",
    branch = "main",
    dependencies = { "nvim-treesitter/nvim-treesitter" },
    config = function()
      require("nvim-treesitter-textobjects").setup({ move = { set_jumps = true } })

      local move = require("nvim-treesitter-textobjects.move")
      local sel  = require("nvim-treesitter-textobjects.select")
      local ok, rep = pcall(require, "nvim-treesitter-textobjects.repeatable_move")

      -- ── Navigation: key -> { capture, description } ──────
      -- Every capture is real: standard ones from the official query,
      -- granular ones from the custom block you appended to textobjects.scm.
      local nav = {
        c = { "@class.outer",       "process/arch/entity" },
        f = { "@function.outer",    "subprogram" },
        i = { "@conditional.outer", "if/case" },
        l = { "@loop.outer",        "loop" },
        b = { "@block.outer",       "instantiation/generate" },
        s = { "@signal.outer",      "signal" },
        k = { "@constant.outer",    "constant" },
        v = { "@variable.outer",    "variable" },
        y = { "@type.outer",        "type" },
        d = { "@component.outer",   "component" },
        u = { "@instance.outer",    "instantiation" },
        p = { "@process.outer",     "process" },
        r = { "@subprogram.outer",  "subprogram" },
        g = { "@generate.outer",    "generate" },
        e = { "@entity.outer",      "entity" },
      }

      -- AZERTY-friendly: `ù`+letter = next, `ù`+SHIFT+letter = previous.
      -- `ù` is one unshifted key; `[` / `]` would need AltGr.
      for key, spec in pairs(nav) do
        local q, desc = spec[1], spec[2]
        local nxt = function() move.goto_next_start(q, "textobjects") end
        local prv = function() move.goto_previous_start(q, "textobjects") end
        if ok and rep.make_repeatable_move_pair then          -- make ; / , repeat them
          nxt, prv = rep.make_repeatable_move_pair(nxt, prv)
        end
        vim.keymap.set({ "n","x","o" }, "ù"..key,         nxt, { desc = "Next "..desc })
        vim.keymap.set({ "n","x","o" }, "!"..key, prv, { desc = "Prev "..desc })
      end

      -- Repeat the last jump: ; = same direction, , = opposite (both easy on AZERTY)
      if ok and rep.repeat_last_move then
        vim.keymap.set({ "n","x","o" }, ";", rep.repeat_last_move)
        vim.keymap.set({ "n","x","o" }, ",", rep.repeat_last_move_opposite)
      end

      -- ── Select text objects (plain letters — already AZERTY-fine) ──
      for lhs, q in pairs({
        ["af"] = "@function.outer",    ["if"] = "@function.inner",
        ["ac"] = "@class.outer",       ["ic"] = "@class.inner",
        ["ai"] = "@conditional.outer", ["ii"] = "@conditional.inner",
        ["al"] = "@loop.outer",        ["il"] = "@loop.inner",
        ["ab"] = "@block.outer",       ["ib"] = "@block.inner",
        ["ap"] = "@parameter.outer",   ["ip"] = "@parameter.inner",
      }) do
        vim.keymap.set({ "x","o" }, lhs, function() sel.select_textobject(q, "textobjects") end,
          { desc = "Select "..q })
      end
    end,
  },

  -- ── LSP ──────────────────────────────────────────────
  {
    "neovim/nvim-lspconfig",
    dependencies = { "hrsh7th/cmp-nvim-lsp" },
    config = function()
      local lspconfig = require("lspconfig")

      -- Advertise nvim-cmp's completion capabilities to whatever server runs
      local ok_cmp, cmp_lsp = pcall(require, "cmp_nvim_lsp")
      local capabilities = ok_cmp and cmp_lsp.default_capabilities() or nil

      -- ── LSP backend selector ─────────────────────────────────────────
      -- "dvt" : AMIQ DVT — one commercial server, mixed-language.
      -- "oss" : open source — vhdl_ls (VHDL) + verible-verilog-ls (V/SV).
      -- Default is "oss". Pick at launch:   NVIM_LSP_BACKEND=dvt nvim
      local backend = vim.env.NVIM_LSP_BACKEND or "oss"

      if backend == "oss" then
        -- VHDL: rust_hdl / VHDL-LS  (github.com/VHDL-LS/rust_hdl)
        -- vhdl_ls panics at startup if it can't find its std/ieee libraries,
        -- and it only searches next to its own binary, so pass them explicitly.
        local vhdl_cmd = { "vhdl_ls" }
        for _, dir in ipairs({ "~/.vhdl_ls/vhdl_libraries", "~/.cargo/vhdl_libraries" }) do
          dir = vim.fs.normalize(dir)
          if vim.fn.isdirectory(dir) == 1 then
            vim.list_extend(vhdl_cmd, { "--libraries", dir })
            break
          end
        end
        vim.lsp.config("vhdl_ls", {
          cmd          = vhdl_cmd,
          capabilities = capabilities,
          -- Project root: nearest vhdl_ls.toml, else the git repo, else cwd.
          root_dir     = function(bufnr, on_dir)
            on_dir(vim.fs.root(bufnr, "vhdl_ls.toml") or vim.fs.root(bufnr, ".git") or vim.fn.getcwd())
          end,
        })
        vim.lsp.enable("vhdl_ls")
        -- Verilog / SystemVerilog: verible-verilog-ls  (part of Verible)
        lspconfig.verible.setup({ capabilities = capabilities })
      else
        -- DVT (AMIQ) — one server, mixed-language: one -lang per nature
        -- (vhdl + vlog), exactly like DVT's own VS Code extension does for
        -- mixed projects. `vlog` covers both Verilog and SystemVerilog.
        -- Native vim.lsp.config (nvim 0.11+); the lspconfig framework is deprecated.
        local noop = function() return {} end

        -- DVT project root for a path. Anything inside $MPPA_FE uses the
        -- curated $MPPA_FE/.dvt (hand-maintained default.build), even if a
        -- subdir has its own auto-generated .dvt. Elsewhere: nearest .dvt.
        local function realpath(p) return p and (vim.uv.fs_realpath(p) or vim.fs.normalize(p)) end
        local function dvt_root(path)
          path = realpath(path)
          if not path then return nil end
          local fe = realpath(vim.env.MPPA_FE)
          if fe and vim.fn.isdirectory(fe .. "/.dvt") == 1
            and (path == fe or vim.startswith(path, fe .. "/")) then
            return fe
          end
          -- ~/.dvt is a stray auto-project (DVT creates one wherever it's
          -- started without a .dvt), never a real root.
          local root = vim.fs.root(path, ".dvt")
          if root and root == realpath(vim.env.HOME) then return nil end
          return root
        end

        vim.lsp.config("dvt", {
          -- Build the resolved project root, never nvim's cwd: `start .` from a
          -- subdir makes DVT create a fresh auto-discovered .dvt there.
          cmd = function(dispatchers, config)
            local root = config.root_dir or vim.fn.getcwd()
            return vim.lsp.rpc.start(
              { "dvt_ls-stdio", "start", root, "-lang", "vhdl", "-lang", "vlog" },
              dispatchers, { cwd = root })
          end,
          filetypes    = { "vhdl", "verilog", "systemverilog" },
          root_dir     = function(bufnr, on_dir)
            on_dir(dvt_root(vim.api.nvim_buf_get_name(bufnr)))
          end,
          capabilities = capabilities,
          handlers     = {
            ["dvt/server/ping"]              = noop,
            ["dvt/diagrams/refreshDiagrams"] = noop,
          },
          -- Share the session among files of the same project; a lone file
          -- outside any project (no root) joins whatever session is running.
          reuse_client = function(client, config)
            return client.name == config.name and not client:is_stopped()
              and (config.root_dir == nil or client.root_dir == config.root_dir)
          end,
        })
        vim.lsp.enable("dvt")

        -- Eager start: `nvim .` opens Oil, which has no HDL filetype, so DVT
        -- would only launch (and begin its slow project build) on the first
        -- .vhd/.sv file. If cwd belongs to a DVT project, start it now,
        -- detached from any buffer; files opened later reuse this client.
        local function dvt_eager_start()
          local root = dvt_root(vim.fn.getcwd())
          if not root or #vim.lsp.get_clients({ name = "dvt", _uninitialized = true }) > 0 then return end
          local cfg = vim.deepcopy(vim.lsp.config.dvt)
          cfg.name, cfg.root_dir = "dvt", root
          vim.lsp.start(cfg, { attach = false })
        end
        if vim.v.vim_did_enter == 1 then
          dvt_eager_start()
        else
          vim.api.nvim_create_autocmd("VimEnter", { once = true, callback = dvt_eager_start })
        end
      end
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
      -- Module name -> full instantiation (lua/sv_inst.lua)
      cmp.register_source("sv_inst", require("sv_inst").new())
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
          { { name = "sv_inst" }, { name = "nvim_lsp" }, { name = "luasnip" } },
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

      -- Verilog / SystemVerilog formatter: formatter/sv-beautify. It runs
      -- Verible, falls back to a tolerant indenter when the file has syntax
      -- errors, then aligns declarations and assignments. Args go to Verible.
      --   --indentation_spaces=2   2-space indent, spaces only
      local sv_beautify = h.make_builtin({
        name      = "sv_beautify",
        method    = null_ls.methods.FORMATTING,
        filetypes = { "verilog", "systemverilog" },
        generator = h.formatter_factory({
          command  = "sv-beautify",
          args     = {
            "--stdin_name=$FILENAME",
            "--indentation_spaces=2",
            -- instance ports/params & module port headers default to "wrap"
            -- (uses --wrap_spaces=4); force plain 2-space indentation instead
            "--named_port_indentation=indent",
            "--named_parameter_indentation=indent",
            "--port_declarations_indentation=indent",
          },
          to_stdin = true,
        }),
      })

      -- Verilog / SystemVerilog linter: verilator --lint-only -Wall, on open and
      -- on save. Verible only checks syntax/style; Verilator elaborates the
      -- design, so it finds width mismatches, undriven/unused signals, latches…
      -- Packages (*_pkg.sv) and submodules are looked up in the file's own dir.
      local verilator_lint = h.make_builtin({
        name      = "verilator",
        method    = null_ls.methods.DIAGNOSTICS_ON_SAVE,
        filetypes = { "verilog", "systemverilog" },
        generator = h.generator_factory({
          command         = "verilator",
          args            = function(params)
            local file = params.bufname
            local dir  = vim.fs.dirname(file)
            local args = {
              "--lint-only", "-Wall", "-Wno-fatal", "--timing",
              "-Wno-UNUSEDPARAM", -- fires on every package constant a module skips
              "+libext+.sv+.v", "-y", dir, "+incdir+" .. dir,
            }
            -- Packages must be compiled before the files that import them
            for _, pkg in ipairs(vim.fn.glob(dir .. "/*_pkg.sv", true, true)) do
              if pkg ~= file then table.insert(args, pkg) end
            end
            table.insert(args, file)
            return args
          end,
          format          = "raw",
          from_stderr     = true,
          timeout         = 15000,
          check_exit_code = function() return true end, -- non-zero on lint errors
          on_output       = function(params, done)
            local diags = {}
            for line in (params.output or ""):gmatch("[^\r\n]+") do
              -- %Warning-CODE: file:row:col: message   (CODE is optional)
              local kind, code, file, row, col, msg =
                line:match("^%%(%a+)%-?([%w_]*): (.-):(%d+):(%d+): (.*)$")
              if kind then
                local sev = vim.diagnostic.severity[kind == "Error" and "ERROR" or "WARN"]
                local d = { row = row, col = col, severity = sev, message = msg,
                            code = code ~= "" and code or nil }
                if file == params.bufname then
                  table.insert(diags, d)
                elseif kind == "Error" then
                  -- A broken package/submodule stops the lint: say so on line 1
                  d.row, d.col = 1, 1
                  d.message = ("%s:%s: %s"):format(vim.fs.basename(file), row, msg)
                  table.insert(diags, d)
                end
              end
            end
            done(diags)
          end,
        }),
      })

      local sources = { vhdl_beautify, sv_beautify }
      -- DVT does its own semantic checks, so only lint with the oss backend
      if (vim.env.NVIM_LSP_BACKEND or "oss") == "oss" and vim.fn.executable("verilator") == 1 then
        table.insert(sources, verilator_lint)
      end
      null_ls.setup({ sources = sources })
    end,
  },

  -- ── Show indent lines   ──────────────────────────────
  {
    "lukas-reineke/indent-blankline.nvim",
    main = "ibl",
    ---@module "ibl"
    ---@type ibl.config
    opts = {},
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
    config  = function()
      require("mini.ai").setup()

      -- Auto-close ( [ { " ' ` in insert mode; typing the closer steps over it,
      -- <BS> inside an empty pair deletes both, <CR> opens an indented block.
      require("mini.pairs").setup({
        mappings = {
          -- No pairing after a letter/digit: VHDL clk'event, English don't
          ["'"] = { action = "closeopen", pair = "''", neigh_pattern = "[^%w_\\].", register = { cr = false } },
        },
      })
      -- Verilog/SV use ' and ` unpaired: 8'hFF, '0, '{...}, `define
      vim.api.nvim_create_autocmd("FileType", {
        pattern  = { "verilog", "systemverilog" },
        callback = function(ev)
          for _, c in ipairs({ "'", "`" }) do
            vim.keymap.set("i", c, c, { buffer = ev.buf })
          end
        end,
      })
    end,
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

  -- ── Oil file explorer
  {
    'stevearc/oil.nvim',
    dependencies = {
      { "nvim-mini/mini.icons",
          opts = {
            extension = {
              vhd  = { glyph = "", hl = "MiniIconsBlue"  },
              vhdl = { glyph = "", hl = "MiniIconsBlue"  },
              v    = { glyph = "", hl = "MiniIconsGreen" },
              vh   = { glyph = "", hl = "MiniIconsGreen" },
              sv   = { glyph = "", hl = "MiniIconsCyan"  },
              svh  = { glyph = "", hl = "MiniIconsCyan"  },
            }
          }
      },
      { "MagicDuck/grug-far.nvim" },
    },
    lazy = false,
    opts = {
      view_options = { show_hidden = true },
      keymaps = {
        ["gs"] = {
          desc = "grug-far on entry",
          mode = "n",
          callback = function()
            local oil = require("oil")
            local entry, dir = oil.get_cursor_entry(), oil.get_current_dir()
            if not entry or not dir then return end
            require("grug-far").open({
              transient = true,
              prefills = { paths = (dir .. entry.name):gsub(" ", "\\ ") },
            })
          end,
        },
      },
    },
  },

  -- Search and replace
  {
    "MagicDuck/grug-far.nvim",
    cmd = "GrugFar",
    opts = {},
  },

  -- ── CSV viewer (aligned columns, sticky header)
  {
    "hat0uma/csvview.nvim",
    cmd  = { "CsvViewEnable", "CsvViewDisable", "CsvViewToggle" },
    opts = {
      parser = { comments = { "#", "//" } },
      view   = { display_mode = "border" },
      keymaps = {
        textobject_field_inner = { "if", mode = { "o", "x" } },
        textobject_field_outer = { "af", mode = { "o", "x" } },
        jump_next_field_end    = { "<Tab>",   mode = { "n", "v" } },
        jump_prev_field_end    = { "<S-Tab>", mode = { "n", "v" } },
        jump_next_row          = { "<Enter>",   mode = { "n", "v" } },
        jump_prev_row          = { "<S-Enter>", mode = { "n", "v" } },
      },
    },
    keys = {
      -- ';'-separated, first line is the header (EDA tool / RAM-compiler CSV template)
      {
        "<leader>cv",
        function()
          require("csvview").toggle(0, {
            parser = { delimiter = ";" },
            view   = { header_lnum = 1 },
          })
        end,
        desc = "CSV view (';' delimited, header on line 1)",
      },
      -- same, for plain ','-separated files
      {
        "<leader>cV",
        function()
          require("csvview").toggle(0, {
            parser = { delimiter = "," },
            view   = { header_lnum = 1 },
          })
        end,
        desc = "CSV view (',' delimited, header on line 1)",
      },
    },
  },

  -- ── Surround
  {
    "kylechui/nvim-surround",
    version = "^4.0.0", -- Use for stability; omit to use `main` branch for the latest features
    event = "VeryLazy",
    -- Optional: See `:h nvim-surround.configuration` and `:h nvim-surround.setup` for details
    -- config = function()
    --     require("nvim-surround").setup({
    --         -- Put your configuration here
    --     })
    -- end
  },

-- ╭──────────────────────────────────────────────────────╮
-- │                  Copilot integration                 │
-- ╰──────────────────────────────────────────────────────╯
  {
    "CopilotC-Nvim/CopilotChat.nvim",
    cmd = { "CopilotChat", "CopilotChatToggle", "CopilotChatModels" },
    dependencies = {
      "github/copilot.vim",       -- your official plugin as the auth backend
      "nvim-lua/plenary.nvim",    -- you already have this
    },
    opts = {
      window = {
        layout = "vertical",      -- embedded side panel ("float" for a popup, "horizontal" for a bottom split)
        width  = 0.35,            -- 35% of the editor width
      },
    },
    keys = {
      { "<leader>cc", "<cmd>CopilotChatToggle<cr>", mode = { "n", "v" }, desc = "Copilot Chat (toggle)" },
      { "<leader>cm", "<cmd>CopilotChatModels<cr>",                      desc = "Copilot: pick model" },
      { "<leader>cq", ":CopilotChat ",              mode = { "n", "v" }, desc = "Copilot: quick ask" },
    },
  },

-- ╭──────────────────────────────────────────────────────╮
-- │                Claude Code integration               │
-- ╰──────────────────────────────────────────────────────╯
  -- Runs the `claude` CLI in a side split and exposes the same IDE protocol
  -- as the VS Code extension: Claude sees your selection/open file, and its
  -- edits open as native Neovim diffs you can accept or reject.
  {
    "coder/claudecode.nvim",
    cmd = { "ClaudeCode", "ClaudeCodeFocus", "ClaudeCodeSend", "ClaudeCodeAdd", "ClaudeCodeTreeAdd" },
    opts = {
      terminal = {
        provider               = "native",  -- built-in :terminal, no snacks.nvim needed
        split_side             = "right",
        split_width_percentage = 0.35,      -- matches the CopilotChat panel width
      },
    },
    keys = {
      { "<leader>a",  nil,                                desc = "AI / Claude Code" },
      { "<leader>ac", "<cmd>ClaudeCode<cr>",              desc = "Claude: toggle" },
      { "<leader>af", "<cmd>ClaudeCodeFocus<cr>",         desc = "Claude: focus" },
      { "<leader>ar", "<cmd>ClaudeCode --resume<cr>",     desc = "Claude: resume session" },
      { "<leader>aC", "<cmd>ClaudeCode --continue<cr>",   desc = "Claude: continue last" },
      { "<leader>am", "<cmd>ClaudeCodeSelectModel<cr>",   desc = "Claude: select model" },
      { "<leader>ab", "<cmd>ClaudeCodeAdd %<cr>",         desc = "Claude: add buffer" },
      { "<leader>as", "<cmd>ClaudeCodeSend<cr>",          mode = "v", desc = "Claude: send selection" },
      { "<leader>as", "<cmd>ClaudeCodeTreeAdd<cr>",       desc = "Claude: add file", ft = { "oil", "netrw" } },
      { "<leader>aa", "<cmd>ClaudeCodeDiffAccept<cr>",    desc = "Claude: accept diff" },
      { "<leader>ad", "<cmd>ClaudeCodeDiffDeny<cr>",      desc = "Claude: reject diff" },
    },
  },

-- ╭──────────────────────────────────────────────────────╮
-- │                  Embedded terminal                   │
-- ╰──────────────────────────────────────────────────────╯
  {
    "akinsho/toggleterm.nvim",
    version = "*",
    cmd = { "ToggleTerm", "ToggleTermToggleAll" },
    keys = {
      { "<leader>tt", "<cmd>ToggleTerm direction=float<cr>",      desc = "Terminal (float)" },
      { "<leader>th", "<cmd>ToggleTerm direction=horizontal<cr>", desc = "Terminal (horizontal)" },
      { "<leader>tv", "<cmd>ToggleTerm direction=vertical<cr>",   desc = "Terminal (vertical)" },
    },
    opts = {
      open_mapping = [[<c-t>]],          -- Ctrl-t toggles from normal AND terminal mode
      direction    = "float",
      float_opts   = { border = "rounded" },
      size = function(term)
        if term.direction == "horizontal" then return 15 end
        if term.direction == "vertical"   then return math.floor(vim.o.columns * 0.4) end
      end,
      start_in_insert = true,
      shade_terminals = true,
    },
    config = function(_, opts)
      require("toggleterm").setup(opts)
      -- terminal-mode conveniences (buffer-local to toggleterm terminals)
      vim.api.nvim_create_autocmd("TermOpen", {
        pattern = "term://*toggleterm#*",
        callback = function()
          local o = { buffer = 0, silent = true }
          vim.keymap.set("t", "jk",    [[<C-\><C-n>]],      o)  -- exit term mode (matches your insert-mode jk)
          vim.keymap.set("t", "<C-h>", [[<C-\><C-n><C-w>h]], o) -- window nav from terminal
          vim.keymap.set("t", "<C-j>", [[<C-\><C-n><C-w>j]], o)
          vim.keymap.set("t", "<C-k>", [[<C-\><C-n><C-w>k]], o)
          vim.keymap.set("t", "<C-l>", [[<C-\><C-n><C-w>l]], o)
        end,
      })
    end,
  },
}, {
  lockfile         = vim.fn.stdpath("config") .. "/lazy-lock.json",
  change_detection = { notify = false },
})
