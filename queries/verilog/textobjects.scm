;-------------------------------------------------------------------------------
; Verilog / SystemVerilog text objects
; Parser: gmlarumbe/tree-sitter-systemverilog (nvim-treesitter `verilog`,
; aliased to the `systemverilog` filetype — this one file serves both).
;
; Mirrors queries/vhdl/textobjects.scm: it reuses the SAME capture names so the
; existing nav keymaps (ù<key> / !<key>) and select keymaps (af/ac/ai/al/ab/ap …)
; in init.lua light up in .v/.vh and .sv/.svh buffers with no keymap changes.
;
; VHDL concept  ->  SystemVerilog analog
;   entity/architecture -> module/interface/...   process -> always/initial/final
;   subprogram          -> function/task          instantiation -> module_instantiation
;   signal              -> net/data decl          generate -> generate constructs
; (VHDL `component` has no SystemVerilog analog, so @component is intentionally
;  left undefined — the `d` nav key is simply a no-op here.)
;-------------------------------------------------------------------------------

; ── Comments ──────────────────────────────────────────────────────────────
(one_line_comment) @comment.outer @comment.inner
(block_comment)    @comment.outer @comment.inner

; ── Design units -> @class (architecture/entity analog) ───────────────────
[
  (module_declaration)
  (interface_declaration)
  (program_declaration)
  (package_declaration)
  (class_declaration)
] @class.outer @class.inner

; A module is also the closest thing to a VHDL entity (the `e` nav key)
(module_declaration)    @entity.outer @entity.inner
(interface_declaration) @entity.outer @entity.inner

; ── Behavioral processes -> @process ──────────────────────────────────────
[
  (always_construct)
  (initial_construct)
  (final_construct)
] @process.outer @process.inner

; ── Subprograms -> @function / @subprogram ────────────────────────────────
[
  (function_declaration)
  (task_declaration)
] @function.outer @function.inner @subprogram.outer @subprogram.inner

; ── Conditionals -> @conditional ──────────────────────────────────────────
[
  (conditional_statement)
  (case_statement)
] @conditional.outer @conditional.inner

; ── Loops -> @loop (for / foreach / while / repeat / forever / do) ─────────
(loop_statement) @loop.outer @loop.inner

; ── begin..end blocks are the natural @block.inner ────────────────────────
(seq_block) @block.inner

; ── Instantiation + generate -> @block ────────────────────────────────────
[
  (module_instantiation)
  (generate_region)
  (if_generate_construct)
  (loop_generate_construct)
  (case_generate_construct)
] @block.outer

; ── Instantiation -> @instance ────────────────────────────────────────────
(module_instantiation
  (hierarchical_instance) @instance.inner) @instance.outer

; ── Generate -> @generate ─────────────────────────────────────────────────
[
  (generate_region)
  (if_generate_construct)
  (loop_generate_construct)
  (case_generate_construct)
] @generate.outer @generate.inner

; ── Nets / variables -> @signal, @variable ────────────────────────────────
[
  (net_declaration)
  (data_declaration)
] @signal.outer @signal.inner

(data_declaration) @variable.outer @variable.inner

; ── Parameters / constants -> @constant ───────────────────────────────────
[
  (parameter_declaration)
  (local_parameter_declaration)
] @constant.outer @constant.inner

; ── Types -> @type ────────────────────────────────────────────────────────
(type_declaration) @type.outer @type.inner

; ── Ports / parameter lists -> @parameter ─────────────────────────────────
; A single port/parameter matches the standard @parameter meaning; the whole
; parameter-port list is the coarser fallback.
(ansi_port_declaration) @parameter.outer @parameter.inner
(parameter_port_list)   @parameter.outer @parameter.inner
