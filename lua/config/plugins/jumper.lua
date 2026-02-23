 -- If using Telescope as backend:
 local jumper = require("telescope").extensions.jumper

 -- Configure bindings to launch the pickers:
 vim.keymap.set('n', '<c-y>',      jumper.jump_to_directory)
 vim.keymap.set('n', '<c-u>',      jumper.jump_to_file)
 vim.keymap.set('n', '<leader>fu', jumper.find_in_files)
