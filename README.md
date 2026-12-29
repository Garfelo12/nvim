# NVIM RTL

A minimalist, single-file Neovim config for RTL design in **VHDL**, **Verilog**
and **SystemVerilog**. Same feature set across all three languages.

## Quick start
```bash
./install.sh
```
Checks core tools, installs the formatters and your chosen LSP backend, and
offers to sync plugins. See [Requirements](#requirements) for what it does.

## Features
- LSP (completion, diagnostics, hover, go-to-definition, references, call
  hierarchy). Two selectable backends:
  - **DVT** — one AMIQ server, mixed-language (`-lang vhdl -lang vlog`),
    enabled with `NVIM_LSP_BACKEND=dvt`
  - **open source** (default) — `vhdl_ls` (VHDL) + `verible-verilog-ls` (Verilog/SV)
- Treesitter highlighting / indent / text-object navigation for VHDL and
  Verilog/SystemVerilog
- Snippets for VHDL, Verilog and SystemVerilog
- Formatting: `vhdl-beautify` (VHDL) and `verible-verilog-format`
  (Verilog/SystemVerilog), both on `<leader>ma`
- Linting: `verilator --lint-only -Wall` (Verilog/SystemVerilog) on open and on save,
  with the open source backend and `verilator` on `PATH`
- Telescope + Oil file navigation, jumper, git signs

## Language coverage
| Filetype                       | LSP | Highlight | Snippets | Format |
|--------------------------------|-----|-----------|----------|--------|
| `vhdl` (`.vhd`, `.vhdl`)       | ✓   | ✓         | ✓        | vhdl-beautify |
| `verilog` (`.v`, `.vh`)        | ✓   | ✓         | ✓        | verible |
| `systemverilog` (`.sv`,`.svh`) | ✓   | ✓         | ✓        | verible |

## Requirements
Run `./install.sh` to set these up (it installs the downloadable ones into
`~/.local/bin` and only checks the core build tools). Pinned tool versions live
at the top of the script — edit them to change what gets installed.

**Core (checked, install via your package manager):**
- `nvim` >= 0.12
- `git`, a C compiler (treesitter parsers), `node` (bundled VHDL formatter)
- `rg` ([ripgrep](https://github.com/BurntSushi/ripgrep)); `fd` optional
- `jumper` ([link](https://github.com/homerours/jumper))

**LSP backend (choose one, the installer sets it up):**
- **DVT**: `dvt_ls-stdio` on `PATH` — AMIQ commercial server (you provide it);
  select with `export NVIM_LSP_BACKEND=dvt`
- **open source**: `vhdl_ls` ([rust_hdl](https://github.com/VHDL-LS/rust_hdl))
  + `verible-verilog-ls` ([Verible](https://github.com/chipsalliance/verible)), used by default

**Formatters (optional, `<leader>ma`):**
- `vhdl-beautify` — VHDL, bundled in `formatter/` (needs `node`)
- `sv-beautify` — Verilog/SystemVerilog, bundled in `formatter/` (needs `node`). Runs
  `verible-verilog-format`, falls back to a tolerant indenter on syntax errors,
  then aligns declarations and assignments (`=`, `<=`)

### Installing the formatters
`init.lua` prepends the bundled `formatter/` directory to `PATH`, so the
formatters are found without any shell configuration. Two ways to install one:
1. Put its binary/script anywhere on your shell `PATH`, **or**
2. Drop it straight into `formatter/` (this is how `vhdl-beautify` ships).

For Verible, grab a prebuilt static release and extract just the formatter
binary into `formatter/` (check the releases page for the current version):
```bash
# Linux x86_64 static build — run from the nvim config dir
V=v0.0-4148-g1ea007ec
curl -L "https://github.com/chipsalliance/verible/releases/download/$V/verible-$V-linux-static-x86_64.tar.gz" \
  | tar -xz --strip-components=2 -C formatter "verible-$V/bin/verible-verilog-format"
chmod +x formatter/verible-verilog-format
```
Releases: https://github.com/chipsalliance/verible/releases

Formatting degrades gracefully: if a formatter binary is absent, `<leader>ma`
simply does nothing for that filetype.
