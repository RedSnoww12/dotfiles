#!/usr/bin/env bash
# Set up a Mac (Apple Silicon) from this repo:
#   1. install the missing tools (whatever is already there is left alone);
#   2. symlink every config into $HOME, backing up what it replaces;
#   3. install the Neovim plugins and language servers.
#
# Usage:
#   ./install.sh                full setup
#   ./install.sh --links-only   only the symlinks (step 2)
#
# Idempotent: re-running it is safe.
#   - a destination that already links to this repo is left alone;
#   - anything else already there (file, dir or foreign symlink) is moved
#     to <name>.bak, or <name>.bak1, <name>.bak2... if a backup already exists.

set -euo pipefail

# tree-sitter-cli compiles the Neovim syntax parsers
BREW_PACKAGES=(git curl tmux starship ripgrep fd nvm neovim tree-sitter-cli)

# Mason packages: the servers enabled in lsp-config.lua + the none-ls formatters.
MASON_PACKAGES=(
  typescript-language-server pyright html-lsp css-lsp json-lsp
  yaml-language-server dockerfile-language-server
  docker-compose-language-service bash-language-server
  lua-language-server gradle-language-server stylua prettier
)

LINKS_ONLY=0
case "${1:-}" in
  "") ;;
  --links-only) LINKS_ONLY=1 ;;
  -h | --help) sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit 0 ;;
  *) echo "Unknown option: $1 (see --help)" >&2; exit 2 ;;
esac

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Paths relative to both $DOTFILES_DIR and $HOME.
TARGETS=(
  .zshrc
  .zprofile
  .zshenv
  .p10k.zsh
  .tmux.conf
  .config/starship.toml
  .config/nvim
  .config/kitty
)

# Returns the first free backup name: X.bak, X.bak1, X.bak2...
backup_name() {
  local dest="$1" candidate="$1.bak" n=1
  while [ -e "$candidate" ] || [ -L "$candidate" ]; do
    candidate="$dest.bak$n"
    n=$((n + 1))
  done
  printf '%s' "$candidate"
}

link() {
  local src="$DOTFILES_DIR/$1"
  local dest="$HOME/$1"

  if [ ! -e "$src" ]; then
    echo "  skip    $1 (missing from repo)"
    return
  fi

  # Already linked to this repo: nothing to do.
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    echo "  ok      ~/$1"
    return
  fi

  mkdir -p "$(dirname "$dest")"

  if [ -e "$dest" ] || [ -L "$dest" ]; then
    local bak
    bak="$(backup_name "$dest")"
    mv "$dest" "$bak"
    echo "  backup  ~/$1 -> ${bak/#$HOME/~}"
  fi

  # -n: never descend into an existing symlinked directory.
  ln -sn "$src" "$dest"
  echo "  linked  ~/$1 -> $src"
}

have() { command -v "$1" >/dev/null 2>&1; }

install_homebrew() {
  if ! have brew && [ -x /opt/homebrew/bin/brew ]; then
    PATH="/opt/homebrew/bin:$PATH"
  fi
  if have brew; then
    echo "  ok      Homebrew"
    return
  fi
  echo "  install Homebrew (asks for your password)"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  PATH="/opt/homebrew/bin:$PATH"
}

install_brew_packages() {
  local p
  for p in "${BREW_PACKAGES[@]}"; do
    if brew list --formula "$p" >/dev/null 2>&1; then
      echo "  ok      $p"
    else
      echo "  install $p"
      brew install "$p"
    fi
  done

  if [ -d /Applications/kitty.app ] || brew list --cask kitty >/dev/null 2>&1; then
    echo "  ok      kitty"
  else
    echo "  install kitty"
    brew install --cask kitty
  fi

  if compgen -G "$HOME/Library/Fonts/JetBrainsMonoNerdFont*" >/dev/null ||
    compgen -G "/Library/Fonts/JetBrainsMonoNerdFont*" >/dev/null; then
    echo "  ok      JetBrainsMono Nerd Font"
  else
    echo "  install JetBrainsMono Nerd Font"
    brew install --cask font-jetbrains-mono-nerd-font
  fi
}

# clone <name> <url> <dest> [branch or tag]
clone() {
  if [ -d "$3" ]; then
    echo "  ok      $1"
    return
  fi
  echo "  install $1"
  git -c advice.detachedHead=false clone -q --depth=1 ${4:+--branch "$4"} "$2" "$3"
}

install_shell_and_tmux_plugins() {
  # Cloned rather than installed with its script, which would overwrite ~/.zshrc
  clone "Oh My Zsh" https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
  clone "TPM" https://github.com/tmux-plugins/tpm.git "$HOME/.tmux/plugins/tpm"

  local tag
  tag="$(sed -n "s|^set -g @plugin 'catppuccin/tmux#\([^']*\)'.*|\1|p" "$DOTFILES_DIR/.tmux.conf")"
  clone "Catppuccin for tmux" https://github.com/catppuccin/tmux.git "$HOME/.tmux/plugins/tmux" "$tag"
}

# Needed by Copilot and by most language servers
install_node() {
  export NVM_DIR="$HOME/.nvm"
  mkdir -p "$NVM_DIR"
  local nvm_sh
  nvm_sh="$(brew --prefix nvm)/nvm.sh"
  # nvm does not support `set -eu`
  set +eu
  # shellcheck disable=SC1090
  . "$nvm_sh"
  if ! have node; then
    echo "  install Node.js LTS"
    nvm install --lts
  fi
  set -eu
  if ! have node; then
    echo "Node.js could not be installed" >&2
    return 1
  fi
  echo "  ok      Node.js $(node --version)"
}

# nvim-treesitter needs Neovim 0.12+
check_neovim() {
  # Same lookup order as .zshrc
  PATH="$HOME/.local/bin:$PATH"
  hash -r
  if ! nvim --clean --headless "+lua vim.cmd(vim.fn.has('nvim-0.12') == 1 and 'qa' or 'cq')" 2>/dev/null; then
    echo "$(command -v nvim) is too old, 0.12+ is needed: remove it or run 'brew upgrade neovim'" >&2
    return 1
  fi
}

setup_neovim() {
  mkdir -p "$HOME/.vim/undodir" # 'undodir' in vim-options.lua

  # Parsers built by the old nvim-treesitter ("master") would clash with the new ones
  local old_ts="$HOME/.local/share/nvim/lazy/nvim-treesitter"
  if [ -d "$old_ts/parser" ]; then
    mv "$old_ts" "$(backup_name "$HOME/.local/share/nvim/nvim-treesitter")"
  fi

  echo "  plugins (versions from lazy-lock.json)"
  # Starting Neovim installs the missing plugins, then rewrites the lockfile with
  # the versions of the ones already there: put it back before restoring from it.
  local lock="$DOTFILES_DIR/.config/nvim/lazy-lock.json" saved_lock
  saved_lock="$(mktemp)"
  cp "$lock" "$saved_lock"
  nvim --headless +qa >/dev/null 2>&1 </dev/null || true
  cp "$saved_lock" "$lock"
  nvim --headless "+Lazy! restore" +qa >/dev/null 2>&1 </dev/null || true
  cp "$saved_lock" "$lock"
  rm -f "$saved_lock"

  echo "  syntax parsers"
  nvim --headless \
    "+lua require('nvim-treesitter').install(vim.g.treesitter_languages):wait(600000)" \
    +qa >/dev/null 2>&1 </dev/null || true

  local p missing=() mason="$HOME/.local/share/nvim/mason/packages"
  for p in "${MASON_PACKAGES[@]}"; do
    [ -d "$mason/$p" ] || missing+=("$p")
  done
  if [ ${#missing[@]} -gt 0 ]; then
    echo "  language servers: ${missing[*]}"
    nvim --headless "+MasonInstall ${missing[*]}" +qa >/dev/null 2>&1 </dev/null || true
  fi

  local failed=()
  if ! compgen -G "$HOME/.local/share/nvim/site/parser/lua.so" >/dev/null; then
    failed+=("syntax parsers")
  fi
  for p in "${MASON_PACKAGES[@]}"; do
    [ -d "$mason/$p" ] || failed+=("$p")
  done
  if [ ${#failed[@]} -gt 0 ]; then
    echo "  FAILED  ${failed[*]} (run this script again to retry)" >&2
    return 1
  fi
  echo "  ok      Neovim plugins and language servers"
}

if [ "$LINKS_ONLY" = 0 ]; then
  if [ "$(uname -s)-$(uname -m)" != "Darwin-arm64" ]; then
    echo "The full setup only supports Apple Silicon Macs. Use --links-only." >&2
    exit 1
  fi
  echo "Installing missing tools"
  install_homebrew
  install_brew_packages
  install_shell_and_tmux_plugins
  install_node
  check_neovim
  echo
fi

echo "Linking dotfiles from $DOTFILES_DIR"
for t in "${TARGETS[@]}"; do
  link "$t"
done

if [ "$LINKS_ONLY" = 0 ]; then
  echo
  echo "Setting up Neovim (can take a few minutes)"
  setup_neovim
fi

echo
echo "Done. Put machine-specific secrets in ~/.zshrc.local (not versioned),"
echo "then quit and reopen your terminal."
echo "Optional: ':Copilot auth' in Neovim; for Java, see the README."
