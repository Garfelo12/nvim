#!/usr/bin/env bash
# ============================================================================
#  install.sh — dependency installer for this Neovim RTL config
#
#  Installs the tools this config needs and lets you choose the LSP backend:
#    • DVT           — AMIQ's commercial VHDL/Verilog/SV language server
#    • open source   — vhdl_ls (VHDL) + verible-verilog-ls (Verilog/SV)
#
#  Downloadable tools go to $INSTALL_DIR (default ~/.local/bin). Core build
#  tools (git, a C compiler, node, nvim) are only checked — install those with
#  your system package manager. Targets Linux x86_64 / aarch64.
#
#  Bump a version below to change what gets installed.
# ============================================================================
set -euo pipefail

# ── Pinned versions (edit these to change) ─────────────────────────────────
VERIBLE_VERSION="v0.0-4148-g1ea007ec"     # https://github.com/chipsalliance/verible/releases
VHDL_LS_VERSION="v0.88.0"                  # https://github.com/VHDL-LS/rust_hdl/releases
VHDL_LS_LIBC="musl"                        # musl (static, portable) | gnu

# ── Where downloaded binaries land ─────────────────────────────────────────
INSTALL_DIR="${INSTALL_DIR:-$HOME/.local/bin}"

# Config dir = wherever this script lives.
CONFIG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FORMATTER_DIR="$CONFIG_DIR/formatter"

# ── Pretty output ──────────────────────────────────────────────────────────
if [ -t 1 ]; then B="\033[1m"; G="\033[32m"; Y="\033[33m"; R="\033[31m"; C="\033[36m"; N="\033[0m"
else B=""; G=""; Y=""; R=""; C=""; N=""; fi
msg()  { printf "${C}==>${N} %s\n" "$*"; }
ok()   { printf "  ${G}ok${N}  %s\n" "$*"; }
warn() { printf "  ${Y}!!${N}  %s\n" "$*"; }
err()  { printf "${R}error:${N} %s\n" "$*" >&2; exit 1; }
ask()  { local a; read -r -p "$(printf "${B}%s${N} " "$*")" a; printf '%s' "$a"; }

have() { command -v "$1" >/dev/null 2>&1; }

dl() { # dl <url> <dest>
  if   have curl; then curl -fL --progress-bar "$1" -o "$2"
  elif have wget; then wget -q --show-progress "$1" -O "$2"
  else err "need curl or wget to download files"; fi
}

# ── Platform detection ─────────────────────────────────────────────────────
[ "$(uname -s)" = "Linux" ] || warn "this script targets Linux; on other OSes edit the asset URLs below"
case "$(uname -m)" in
  x86_64|amd64)  VERIBLE_ARCH="x86_64"; RUST_ARCH="x86_64"  ;;
  aarch64|arm64) VERIBLE_ARCH="arm64";  RUST_ARCH="aarch64" ;;
  *) err "unsupported CPU arch: $(uname -m)" ;;
esac

mkdir -p "$INSTALL_DIR"

# ============================================================================
#  1. Core tools — checked, not installed (use your package manager)
# ============================================================================
pkg_hint() {
  if   have apt-get; then echo "sudo apt-get install $1"
  elif have dnf;     then echo "sudo dnf install $1"
  elif have yum;     then echo "sudo yum install $1"
  elif have pacman;  then echo "sudo pacman -S $1"
  elif have brew;    then echo "brew install $1"
  else echo "install '$1' with your package manager"; fi
}

msg "Checking core tools"
CORE_OK=1
check_core() { # check_core <cmd> <pkg> <required?>
  if have "$1"; then ok "$1"; else
    if [ "${3:-yes}" = "yes" ]; then CORE_OK=0; printf "  ${R}missing${N} %s  → %s\n" "$1" "$(pkg_hint "$2")"
    else warn "$1 not found (optional) → $(pkg_hint "$2")"; fi
  fi
}
check_core git       git          yes
check_core node      nodejs       yes     # runs the bundled vhdl-beautify formatter
check_core rg        ripgrep      yes     # telescope live_grep
check_core fd        fd-find      no      # telescope (optional)
# A C compiler for treesitter parser builds
if have cc || have gcc || have clang; then ok "C compiler"; else
  CORE_OK=0; printf "  ${R}missing${N} C compiler → %s\n" "$(pkg_hint gcc)"; fi
# Neovim >= 0.12
if have nvim; then
  NV="$(nvim --version | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)"
  if [ "$(printf '%s\n0.12.0\n' "$NV" | sort -V | head -1)" = "0.12.0" ]; then ok "nvim $NV"
  else CORE_OK=0; printf "  ${R}too old${N} nvim %s (need >= 0.12) → https://github.com/neovim/neovim/releases\n" "$NV"; fi
else CORE_OK=0; printf "  ${R}missing${N} nvim → https://github.com/neovim/neovim/releases\n"; fi
[ "$CORE_OK" = 1 ] || warn "install the missing core tools above, then re-run"

# ============================================================================
#  2. Verible — Verilog/SV formatter (always) + verible-verilog-ls (oss LSP)
# ============================================================================
install_verible() {
  msg "Installing Verible $VERIBLE_VERSION"
  local V="$VERIBLE_VERSION"
  local url="https://github.com/chipsalliance/verible/releases/download/$V/verible-$V-linux-static-$VERIBLE_ARCH.tar.gz"
  local tmp; tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' RETURN
  dl "$url" "$tmp/verible.tar.gz"
  tar -xzf "$tmp/verible.tar.gz" -C "$tmp"
  local fmt ls
  fmt="$(find "$tmp" -type f -name verible-verilog-format | head -1)"
  ls="$(find "$tmp" -type f -name verible-verilog-ls | head -1)"
  [ -n "$fmt" ] || err "verible-verilog-format not found in archive"
  install -m755 "$fmt" "$INSTALL_DIR/verible-verilog-format"
  # Also drop the formatter into formatter/ — init.lua puts that dir on PATH,
  # so <leader>ma works even without $INSTALL_DIR on PATH.
  install -m755 "$fmt" "$FORMATTER_DIR/verible-verilog-format"
  ok "verible-verilog-format → $INSTALL_DIR and $FORMATTER_DIR"
  if [ -n "$ls" ]; then install -m755 "$ls" "$INSTALL_DIR/verible-verilog-ls"; ok "verible-verilog-ls → $INSTALL_DIR"; fi
}
install_verible

# ============================================================================
#  3. LSP backend
# ============================================================================
install_vhdl_ls() {
  msg "Installing vhdl_ls $VHDL_LS_VERSION ($VHDL_LS_LIBC)"
  local url="https://github.com/VHDL-LS/rust_hdl/releases/download/$VHDL_LS_VERSION/vhdl_ls-$RUST_ARCH-unknown-linux-$VHDL_LS_LIBC.zip"
  local tmp; tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' RETURN
  dl "$url" "$tmp/vhdl_ls.zip"
  if   have unzip;   then unzip -q "$tmp/vhdl_ls.zip" -d "$tmp"
  elif have python3; then python3 -m zipfile -e "$tmp/vhdl_ls.zip" "$tmp"
  else err "need 'unzip' or python3 to extract vhdl_ls"; fi
  local bin; bin="$(find "$tmp" -type f -name vhdl_ls | head -1)"
  [ -n "$bin" ] || err "vhdl_ls binary not found in archive"
  install -m755 "$bin" "$INSTALL_DIR/vhdl_ls"
  ok "vhdl_ls → $INSTALL_DIR"
}

echo
msg "Choose the LSP backend for this config:"
echo "    [d] DVT         — AMIQ commercial server (you provide/license it)"
echo "    [o] open source — vhdl_ls + verible-verilog-ls  (installed here)"
CHOICE="$(ask 'Backend [d/o]?')"
case "$CHOICE" in
  o|O|oss|open)
    install_vhdl_ls
    # verible-verilog-ls already installed in step 2.
    have "$INSTALL_DIR/verible-verilog-ls" >/dev/null 2>&1 || true
    echo
    warn "The config defaults to this backend — no NVIM_LSP_BACKEND needed."
    ;;
  d|D|dvt|*)
    msg "DVT backend selected"
    if have dvt_ls-stdio; then
      ok "dvt_ls-stdio found on PATH ($(command -v dvt_ls-stdio))"
    else
      warn "dvt_ls-stdio not on PATH."
      warn "DVT is commercial (AMIQ) and not installable by this script."
      warn "Install DVT, then expose its language server as 'dvt_ls-stdio' on PATH"
      warn "(the config calls: dvt_ls-stdio start . -lang vhdl -lang vlog)."
    fi
    warn "To use this backend, launch nvim with:  NVIM_LSP_BACKEND=dvt nvim"
    warn "Make it permanent by adding to your shell rc:  export NVIM_LSP_BACKEND=dvt"
    ;;
esac

# ============================================================================
#  4. PATH
# ============================================================================
echo
case ":$PATH:" in
  *":$INSTALL_DIR:"*) ok "$INSTALL_DIR is already on PATH" ;;
  *)
    warn "$INSTALL_DIR is not on your PATH."
    LINE="export PATH=\"$INSTALL_DIR:\$PATH\""
    rc=""
    case "${SHELL:-}" in
      *zsh)  rc="$HOME/.zshrc" ;;
      *bash) rc="$HOME/.bashrc" ;;
    esac
    if [ -n "$rc" ]; then
      a="$(ask "Append '$LINE' to $rc? [y/N]")"
      case "$a" in
        y|Y) printf '\n# nvim RTL config tools\n%s\n' "$LINE" >> "$rc"; ok "added to $rc — run: source $rc"
        ;;
        *) echo "    add this line to your shell rc yourself:"; echo "      $LINE" ;;
      esac
    else
      echo "    add this line to your shell rc:"; echo "      $LINE"
    fi
    ;;
esac

# ============================================================================
#  5. Neovim plugins + treesitter parsers
# ============================================================================
echo
if have nvim; then
  a="$(ask 'Sync plugins and treesitter parsers now (nvim --headless)? [y/N]')"
  case "$a" in
    y|Y)
      msg "Syncing lazy.nvim plugins"
      nvim --headless "+Lazy! sync" +qa || warn "Lazy sync reported an issue"
      msg "Updating treesitter parsers"
      nvim --headless "+TSUpdate" +qa || warn "TSUpdate reported an issue"
      ok "plugins + parsers synced"
      ;;
    *) echo "    skip — plugins install on first nvim launch anyway" ;;
  esac
fi

echo
msg "Done. Open a .vhd / .v / .sv file and check :checkhealth vim.lsp"
