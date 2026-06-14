return {
  {
    "folke/lazy.nvim",
    version = "*",
  },
  {
    "lewis6991/gitsigns.nvim",
    tag = "v0.6",
    config = function()
      require("gitsigns").setup()
    end
  },

  {
    "tpope/vim-fugitive",
  },

  {
    "nvim-telescope/telescope.nvim",
    tag = "0.1.8",
    dependencies =
    {
      "nvim-lua/plenary.nvim"
    },
    config = function()
      require("config.plugins.telescope")
    end,
  },
  {
    "nvim-treesitter/nvim-treesitter",
    tag = "v0.8.5.2",
    build = ":TSUpdate",
    config = function()
      require("config.plugins.treesitter")
    end,
  },

  {
    "neovim/nvim-lspconfig",
    tag = "v1.0.0",
    config = function()
      -- Select only one LSP
      --require("config.plugins.lspconfig.vhdl_ls")
      require("config.plugins.lspconfig.dvt")
    end,
  },

  {
    "hrsh7th/nvim-cmp",
    commit = "5dce1b778b85c717f6614e3f4da45e9f19f54435",
    event = "InsertEnter",
    dependencies = {
      {
        "hrsh7th/cmp-nvim-lsp",
        commit = "44b16d11215dce86f253ce0c30949813c0a90765"
      },
      "hrsh7th/cmp-buffer",
      "hrsh7th/cmp-path",
      "saadparwaiz1/cmp_luasnip",
      {
      	"L3MON4D3/LuaSnip",
      	version = "v2.4.1",
        config = function()
          -- For personnal snippets
          require("luasnip.loaders.from_vscode").lazy_load({
            paths = { "./snippets" },
            --paths = { vim.fn.stdpath("config") .. "/snippets" },
          })
        end,
      },
    },
    config = function()
      require("config.plugins.cmp")
    end,
  },
  {
    "folke/snacks.nvim",
    priority = 1000,
    lazy = false,
    ---@type snacks.Config
    opts = {
      -- your configuration comes here
      -- or leave it empty to use the default settings
      -- refer to the configuration section below
      bigfile = { enabled = true },
      dashboard = { enabled = true },
      explorer = { enabled = true },
      indent = { enabled = true },
      input = { enabled = true },
      picker = { enabled = true },
      notifier = { enabled = true },
      quickfile = { enabled = true },
      scope = { enabled = true },
      scroll = { enabled = true },
      statuscolumn = { enabled = true },
      words = { enabled = true },
    },
  },
  {
    "coder/claudecode.nvim",
    dependencies = { "folke/snacks.nvim" },
    config = true,
    -- `cmd` lets lazy.nvim create command stubs that load the plugin on first use,
    -- so `:ClaudeCode` and friends work on a fresh start. Without it, a keys-only
    -- spec defers loading until a <leader>a* mapping is pressed and the commands
    -- would not exist yet.
    cmd = {
      "ClaudeCode",
      "ClaudeCodeFocus",
      "ClaudeCodeSelectModel",
      "ClaudeCodeAdd",
      "ClaudeCodeSend",
      "ClaudeCodeTreeAdd",
      "ClaudeCodeStatus",
      "ClaudeCodeStart",
      "ClaudeCodeStop",
      "ClaudeCodeOpen",
      "ClaudeCodeClose",
      "ClaudeCodeDiffAccept",
      "ClaudeCodeDiffDeny",
      "ClaudeCodeCloseAllDiffs",
    },
    keys = {
      { "<leader>a", nil, desc = "AI/Claude Code" },
      { "<leader>ac", "<cmd>ClaudeCode<cr>", desc = "Toggle Claude" },
      { "<leader>af", "<cmd>ClaudeCodeFocus<cr>", desc = "Focus Claude" },
      { "<leader>ar", "<cmd>ClaudeCode --resume<cr>", desc = "Resume Claude" },
      { "<leader>aC", "<cmd>ClaudeCode --continue<cr>", desc = "Continue Claude" },
      { "<leader>am", "<cmd>ClaudeCodeSelectModel<cr>", desc = "Select Claude model" },
      { "<leader>ab", "<cmd>ClaudeCodeAdd %<cr>", desc = "Add current buffer" },
      { "<leader>as", "<cmd>ClaudeCodeSend<cr>", mode = "v", desc = "Send to Claude" },
      {
        "<leader>as",
        "<cmd>ClaudeCodeTreeAdd<cr>",
        desc = "Add file",
        ft = { "NvimTree", "neo-tree", "oil", "minifiles", "netrw", "snacks_picker_list" },
      },
      -- Diff management
      { "<leader>aa", "<cmd>ClaudeCodeDiffAccept<cr>", desc = "Accept diff" },
      { "<leader>ad", "<cmd>ClaudeCodeDiffDeny<cr>", desc = "Deny diff" },
    },
  },
  {
   "folke/trouble.nvim",
   tag = "v2.10.0",
   dependencies = { "nvim-tree/nvim-web-devicons" },
   opts = {},
  },

  {
    "rmagatti/goto-preview",
    tag = "v1.1.0",
    config = function()
      require("config.plugins.goto")
    end,
  },
  {
  "homerours/jumper.nvim",
   dependencies = {
       'nvim-telescope/telescope.nvim', -- for Telescope backend
   },
   config = function()
     require("config.plugins.jumper")
   end,
  },
}
