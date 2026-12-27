#!/usr/bin/env bash
# Set up a Mac (Apple Silicon) or a Linux machine from this repo:
#   1. install the missing tools (whatever is already there is left alone);
#   2. symlink every config into $HOME, backing up what it replaces;
#   3. install the Neovim plugins and language servers.
#
# Usage: ./install.sh [system] [options]
#
# System (default: detected, then asked for confirmation in a terminal):
#   --mac          macOS, with Homebrew
#   --ubuntu       Ubuntu, Debian and derivatives, with apt
#   --linux        other Linux: Fedora (dnf), Arch (pacman), openSUSE (zypper)
#
# Options:
#   --gui          Linux: also install Kitty, its font and clipboard tools
#   --no-gui       Linux: do not (default: only if a desktop session is running)
#   --links-only   only the symlinks (step 2)
#   -h, --help     this help
#
# Idempotent: re-running it is safe.
#   - a destination that already links to this repo is left alone;
#   - anything else already there (file, dir or foreign symlink) is moved
#     to <name>.bak, or <name>.bak1, <name>.bak2... if a backup already exists.

set -euo pipefail

# macOS. tree-sitter-cli compiles the Neovim syntax parsers.
BREW_PACKAGES=(git curl tmux starship ripgrep fd nvm neovim tree-sitter-cli)

# Linux: base packages come from the distribution. These come from their official
# releases, because distributions ship them too old or not at all.
# To update one: change its version and both checksums (listed on its GitHub release).
NVIM_VERSION="0.13.0"
NVIM_SHA_X64="c5729f72f4e1928b5a986237f6b9e0751471724734389c3d6110dab857a805a0"
NVIM_SHA_ARM64="2b7008f7f7dbf794b5d9e9a21422d629b4e46df98954b67eca1e0700c21f98b8"
TREE_SITTER_VERSION="0.27.3"
TREE_SITTER_SHA_X64="7e2749220beb2aa6cfdde777b71539bd6dfbbcaf6ad5ecf5c2fe19eeeabb2c6e"
TREE_SITTER_SHA_ARM64="e6f441fac912f570d5acb20102207d72ed7dd45ce4f14db6396e1a72efbbb1e5"
STARSHIP_VERSION="1.28.1"
STARSHIP_SHA_X64="e37c84a07c3ed34da273934c2474380ddac1f1c67a6593051e8a938b04e3e168"
STARSHIP_SHA_ARM64="d75976c3c9dc52da148657e7615ac04f7aa93ae0c87e5c67cd938e252812bdb4"
FONT_VERSION="3.5.1"
FONT_SHA="04d5e8f903693f9dd13e16f867e994834e681eb3c72c0d337a770dcda09010cf"
NVM_VERSION="0.42.0"
RUSTUP_VERSION="1.29.4" # only to compile the tree-sitter CLI on older systems
RUSTUP_SHA_X64="dd881cd289f588cae10e098b675fe77e2dc66cba7246a2ef2381f33a0f363c13"
RUSTUP_SHA_ARM64="62688ed6e38d7331725d3d7d6029811188350be85d74f07f6edf22929a8a9125"

# Mason packages: the servers enabled in lsp-config.lua + the none-ls formatters.
MASON_PACKAGES=(
  typescript-language-server pyright html-lsp css-lsp json-lsp
  yaml-language-server dockerfile-language-server
  docker-compose-language-service bash-language-server
  lua-language-server gradle-language-server stylua prettier
)

SYSTEM=""
GUI="auto"
LINKS_ONLY=0
for arg in "$@"; do
  case "$arg" in
    --mac) SYSTEM="mac" ;;
    --ubuntu | --debian) SYSTEM="ubuntu" ;;
    --linux) SYSTEM="linux" ;;
    --gui) GUI="yes" ;;
    --no-gui) GUI="no" ;;
    --links-only) LINKS_ONLY=1 ;;
    -h | --help) sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg (see --help)" >&2; exit 2 ;;
  esac
done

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

die() { echo "$*" >&2; exit 1; }

detect_system() {
  case "$(uname -s)" in
    Darwin) echo mac ;;
    Linux) if have apt-get; then echo ubuntu; else echo linux; fi ;;
    *) die "Unsupported system: $(uname -s). Use --links-only." ;;
  esac
}

# Sets SYSTEM from the options, or asks when run in a terminal.
choose_system() {
  local detected default answer
  detected="$(detect_system)"
  if [ -z "$SYSTEM" ]; then
    SYSTEM="$detected"
    if [ -t 0 ]; then
      case "$detected" in mac) default=1 ;; ubuntu) default=2 ;; *) default=3 ;; esac
      echo "Which system is this?"
      echo "  1) macOS"
      echo "  2) Ubuntu / Debian"
      echo "  3) Other Linux (Fedora, Arch, openSUSE)"
      read -r -p "Choice [$default, detected]: " answer
      case "${answer:-$default}" in
        1) SYSTEM="mac" ;;
        2) SYSTEM="ubuntu" ;;
        3) SYSTEM="linux" ;;
        *) die "Invalid choice: $answer" ;;
      esac
    fi
  fi

  case "$SYSTEM-$(uname -s)" in
    mac-Darwin | ubuntu-Linux | linux-Linux) ;;
    *) die "'$SYSTEM' was chosen, but this machine runs $(uname -s)." ;;
  esac
  case "$SYSTEM-$(uname -m)" in
    mac-arm64) ARCH="arm64" ;;
    mac-*) die "Only Apple Silicon Macs are supported. Use --links-only." ;;
    *-x86_64) ARCH="x64" ;;
    *-aarch64 | *-arm64) ARCH="arm64" ;;
    *) die "Unsupported processor: $(uname -m). Use --links-only." ;;
  esac
  if [ "$SYSTEM" != mac ] && [ "$GUI" = auto ]; then
    GUI="no"
    if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}${XDG_CURRENT_DESKTOP:-}" ]; then GUI="yes"; fi
  fi
}

as_root() {
  if [ "$(id -u)" = 0 ]; then
    "$@"
  elif have sudo; then
    sudo "$@"
  else
    die "Administrator rights are needed to run: $* (sudo not found)"
  fi
}

install_linux_packages() {
  local pm p packages missing=()
  if [ "$SYSTEM" = ubuntu ]; then
    have apt-get || die "'ubuntu' was chosen, but apt was not found. Try --linux."
    pm="apt-get"
  else
    for p in apt-get dnf pacman zypper; do
      if have "$p"; then pm="$p"; break; fi
    done
    [ -n "${pm:-}" ] || die "No supported package manager (apt, dnf, pacman, zypper). Use --links-only."
  fi

  packages=(git curl zsh tmux ripgrep unzip fontconfig tar gzip diffutils findutils)
  case "$pm" in
    apt-get) packages+=(ca-certificates fd-find build-essential xz-utils procps ncurses-term) ;;
    dnf) packages+=(fd-find gcc gcc-c++ make gawk xz procps-ng ncurses-term) ;;
    pacman) packages+=(fd base-devel xz procps-ng) ;;
    zypper) packages+=(fd gcc gcc-c++ make xz procps terminfo) ;;
  esac
  if [ "$GUI" = yes ]; then packages+=(kitty wl-clipboard xclip); fi

  for p in "${packages[@]}"; do
    case "$pm" in
      apt-get) [[ "$(dpkg-query -W -f '${Status}' "$p" 2>/dev/null)" == *"ok installed"* ]] ;;
      pacman) pacman -Qq "$p" >/dev/null 2>&1 ;;
      *) rpm -q --whatprovides "$p" >/dev/null 2>&1 ;;
    esac || missing+=("$p")
  done
  if [ ${#missing[@]} -eq 0 ]; then
    echo "  ok      system packages"
    return
  fi

  echo "  install ${missing[*]} (with $pm, may ask for your password)"
  case "$pm" in
    apt-get)
      as_root apt-get update -qq
      as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${missing[@]}" >/dev/null
      ;;
    dnf) as_root dnf install -y -q "${missing[@]}" ;;
    pacman) as_root pacman -S --needed --noconfirm "${missing[@]}" ;;
    zypper) as_root zypper --non-interactive --quiet install "${missing[@]}" ;;
  esac
}

# fetch <url> <sha256> <destination file>
fetch() {
  curl -fsSL --retry 3 -o "$3" "$1"
  echo "$2  $3" | sha256sum --strict -c - >/dev/null 2>&1 || die "Wrong checksum for $1"
}

# put_in_path <file> <command name>: symlink into ~/.local/bin, keeping what was there
put_in_path() {
  local dest="$HOME/.local/bin/$2"
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$1" ]; then return; fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then mv "$dest" "$(backup_name "$dest")"; fi
  ln -s "$1" "$dest"
  hash -r
}

nvim_ok() {
  have nvim &&
    nvim --clean --headless "+lua vim.cmd(vim.fn.has('nvim-0.12') == 1 and 'qa' or 'cq')" >/dev/null 2>&1
}

# build_tree_sitter <temporary dir>: the official binary needs glibc 2.39, so older
# systems (Ubuntu 22.04, Debian 12) compile it, with a Rust toolchain that is not kept.
build_tree_sitter() {
  local target url sha="$RUSTUP_SHA_ARM64"
  if [ "$ARCH" = x64 ]; then sha="$RUSTUP_SHA_X64"; fi
  target="$(uname -m)-unknown-linux-gnu"
  url="https://static.rust-lang.org/rustup/archive/$RUSTUP_VERSION/$target/rustup-init"
  echo "          the official binary is too recent for this system: compiling it (a few minutes)"
  fetch "$url" "$sha" "$1/rustup-init"
  chmod +x "$1/rustup-init"
  (
    export CARGO_HOME="$1/cargo" RUSTUP_HOME="$1/rustup"
    "$1/rustup-init" -y -q --no-modify-path --profile minimal >/dev/null 2>&1
    "$CARGO_HOME/bin/cargo" install -q --locked --root "$1/built" \
      tree-sitter-cli --version "$TREE_SITTER_VERSION"
  ) || die "Could not compile the tree-sitter CLI"
  mv "$1/built/bin/tree-sitter" "$1/tree-sitter"
}

install_linux_tools() {
  local tmp opt="$HOME/.local/opt" nvim_arch nvim_sha ts_sha star_arch star_sha
  if [ "$ARCH" = x64 ]; then
    nvim_arch="x86_64" nvim_sha="$NVIM_SHA_X64" ts_sha="$TREE_SITTER_SHA_X64"
    star_arch="x86_64" star_sha="$STARSHIP_SHA_X64"
  else
    nvim_arch="arm64" nvim_sha="$NVIM_SHA_ARM64" ts_sha="$TREE_SITTER_SHA_ARM64"
    star_arch="aarch64" star_sha="$STARSHIP_SHA_ARM64"
  fi
  mkdir -p "$HOME/.local/bin" "$opt"
  tmp="$(mktemp -d)"

  # Debian and Ubuntu name it fdfind
  if ! have fd && have fdfind; then put_in_path "$(command -v fdfind)" fd; fi

  if nvim_ok; then
    echo "  ok      Neovim"
  else
    echo "  install Neovim $NVIM_VERSION"
    fetch "https://github.com/neovim/neovim/releases/download/v$NVIM_VERSION/nvim-linux-$nvim_arch.tar.gz" \
      "$nvim_sha" "$tmp/nvim.tar.gz"
    tar -xzf "$tmp/nvim.tar.gz" -C "$tmp"
    rm -rf "$opt/nvim-$NVIM_VERSION"
    mv "$tmp/nvim-linux-$nvim_arch" "$opt/nvim-$NVIM_VERSION"
    put_in_path "$opt/nvim-$NVIM_VERSION/bin/nvim" nvim
  fi

  if have tree-sitter; then
    echo "  ok      tree-sitter CLI"
  else
    echo "  install tree-sitter CLI $TREE_SITTER_VERSION"
    fetch "https://github.com/tree-sitter/tree-sitter/releases/download/v$TREE_SITTER_VERSION/tree-sitter-linux-$ARCH.gz" \
      "$ts_sha" "$tmp/tree-sitter.gz"
    gunzip "$tmp/tree-sitter.gz"
    chmod +x "$tmp/tree-sitter"
    if ! "$tmp/tree-sitter" --version >/dev/null 2>&1; then
      build_tree_sitter "$tmp"
    fi
    mv "$tmp/tree-sitter" "$HOME/.local/bin/tree-sitter"
  fi

  if have starship; then
    echo "  ok      Starship"
  else
    echo "  install Starship $STARSHIP_VERSION"
    fetch "https://github.com/starship/starship/releases/download/v$STARSHIP_VERSION/starship-$star_arch-unknown-linux-musl.tar.gz" \
      "$star_sha" "$tmp/starship.tar.gz"
    tar -xzf "$tmp/starship.tar.gz" -C "$HOME/.local/bin" starship
  fi

  if [ "$GUI" = yes ]; then
    if [[ "$(fc-list)" == *"JetBrainsMono Nerd Font"* ]]; then
      echo "  ok      JetBrainsMono Nerd Font"
    else
      echo "  install JetBrainsMono Nerd Font"
      fetch "https://github.com/ryanoasis/nerd-fonts/releases/download/v$FONT_VERSION/JetBrainsMono.tar.xz" \
        "$FONT_SHA" "$tmp/font.tar.xz"
      mkdir -p "$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
      tar -xJf "$tmp/font.tar.xz" -C "$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
      fc-cache -f
    fi
  fi
  rm -rf "$tmp"

  if [ ! -s "$HOME/.nvm/nvm.sh" ]; then
    clone "nvm" https://github.com/nvm-sh/nvm.git "$HOME/.nvm" "v$NVM_VERSION"
  fi
}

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

# Copilot needs Node.js 22+, and most language servers need Node.js too
node_ok() {
  local v
  v="$(node --version 2>/dev/null)" || return 1
  v="${v#v}"
  [ "${v%%.*}" -ge 22 ]
}

install_node() {
  export NVM_DIR="$HOME/.nvm"
  mkdir -p "$NVM_DIR"
  local nvm_sh="$NVM_DIR/nvm.sh"
  if [ "$SYSTEM" = mac ]; then nvm_sh="$(brew --prefix nvm)/nvm.sh"; fi
  # nvm does not support `set -eu`
  set +eu
  # shellcheck disable=SC1090
  . "$nvm_sh"
  if ! node_ok; then
    echo "  install Node.js LTS"
    nvm install --lts
  fi
  set -eu
  if ! node_ok; then
    echo "Node.js could not be installed" >&2
    return 1
  fi
  echo "  ok      Node.js $(node --version)"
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
  choose_system
  PATH="$HOME/.local/bin:$PATH" # as in .zshrc
  echo "Installing missing tools ($SYSTEM, $ARCH)"
  if [ "$SYSTEM" = mac ]; then
    install_homebrew
    install_brew_packages
  else
    install_linux_packages
    install_linux_tools
  fi
  nvim_ok || die "$(command -v nvim || echo nvim) is missing or too old (0.12+ needed). Update or remove it."
  install_shell_and_tmux_plugins
  install_node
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
if [ "$LINKS_ONLY" = 0 ] && [ "$(basename "${SHELL:-}")" != zsh ]; then
  echo "To make zsh your default shell: chsh -s $(command -v zsh)"
fi
echo "Optional: ':Copilot auth' in Neovim; for Java, see the README."
