 -- If using Telescope as backend:
 local jumper = require("telescope").extensions.jumper

 -- Configure bindings to launch the pickers:
 vim.keymap.set('n', '<leader>zd',      jumper.jump_to_directory)
 vim.keymap.set('n', '<leader>zf',      jumper.jump_to_file)
 vim.keymap.set('n', '<leader>zu',      jumper.find_in_files)
