return {
  {
    "lukas-reineke/indent-blankline.nvim",
    tag = "v2.20.8",
    config = function()
      vim.g.indent_blankline_char = "│"
      require("indent_blankline").setup({ show_current_context = true })
    end
  },

  {
    "junegunn/vim-easy-align",
  },

  {
    "ntpeters/vim-better-whitespace",
  },
  {
    'nvim-mini/mini.nvim',
    version = '*',
    config = function()
      require('mini.ai').setup()
    end,
  },
  {
    'tpope/vim-repeat',
  },
  {
    'justinmk/vim-sneak',
  },
  {
    "roobert/search-replace.nvim",
    config = function()
      require("search-replace").setup({
        -- optionally override defaults
        default_replace_single_buffer_options = "gcI",
        default_replace_multi_buffer_options = "egcI",
      })
    end,
  },
  {
    "nvimtools/none-ls.nvim",
    opts = function(_, opts)
      local null_ls = require("null-ls")
      local h = require("null-ls.helpers")

      opts.sources = opts.sources or {}

      local script = "vhdl-beautify"

       local vhdl_beautify = h.make_builtin({
        name = "vhdl_beautify",
        method = null_ls.methods.FORMATTING,
        filetypes = { "vhdl", "vhd" },
        generator = h.formatter_factory({
          command = script,
          args = {},
          to_stdin = true,
        }),
      })
      table.insert(opts.sources, vhdl_beautify)
      return opts
    end,
  },
}
