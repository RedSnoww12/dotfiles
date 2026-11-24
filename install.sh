#!/usr/bin/env bash
# Install dotfiles: symlink every config from this repo into $HOME.
#
# Idempotent: re-running it is safe.
#   - a destination that already links to this repo is left alone;
#   - anything else already there (file, dir or foreign symlink) is moved
#     to <name>.bak, or <name>.bak1, <name>.bak2... if a backup already exists.
#
# Dependencies to install on a new machine (not done by this script):
#   - Homebrew          https://brew.sh
#   - zsh + Oh My Zsh   sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
#                       (the Oh My Zsh installer replaces ~/.zshrc: install it BEFORE running this script)
#   - Starship          brew install starship        (prompt currently used by .zshrc)
#   - Powerlevel10k     git clone --depth=1 https://github.com/romkatv/powerlevel10k.git \
#                         "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k"
#                       (.p10k.zsh is kept, but .zshrc does not enable it at the moment)
#   - tmux + TPM        brew install tmux
#                       git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
#                       then inside tmux: prefix + I
#   - Neovim            brew install neovim  (lazy.nvim installs itself on first launch)
#   - Kitty             brew install --cask kitty
#   - A Nerd Font       brew install --cask font-jetbrains-mono-nerd-font
#   - Optional, used by .zshrc/.zshenv if present: nvm, sdkman, rustup (cargo), ghcup

set -euo pipefail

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

echo "Installing dotfiles from $DOTFILES_DIR"
for t in "${TARGETS[@]}"; do
  link "$t"
done

echo
echo "Done. Put machine-specific secrets in ~/.zshrc.local (not versioned),"
echo "then restart your terminal or run: source ~/.zshrc"
