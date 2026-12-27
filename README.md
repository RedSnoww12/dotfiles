# dotfiles

My personal dev environment configuration (Catppuccin Mocha everywhere).

## What's included

Files mirror their location in `$HOME`.

| Tool | Config | Notes |
|------|--------|-------|
| **Zsh** | `.zshrc`, `.zprofile`, `.zshenv` | Oh My Zsh, Starship prompt, nvm/sdkman if present |
| **Powerlevel10k** | `.p10k.zsh` | P10k config, kept but not enabled in `.zshrc` |
| **Starship** | `.config/starship.toml` | Prompt |
| **Tmux** | `.tmux.conf` | TPM + Catppuccin |
| **Kitty** | `.config/kitty/` | Terminal, Catppuccin Mocha theme |
| **Neovim** | `.config/nvim/` | lazy.nvim, LSP, Treesitter, Telescope |

Not versioned: plugins (`~/.tmux/plugins`, `~/.local/share/nvim`), and
`~/.zshrc.local` for secrets and machine-specific settings (sourced by `.zshrc`).

## Installation

```bash
git clone https://github.com/RedSnoww12/dotfiles.git ~/dotfiles
~/dotfiles/install.sh
```

The script detects the system and asks you to confirm it:

| Choice | Option | Systems |
|--------|--------|---------|
| macOS | `--mac` | Apple Silicon, with Homebrew |
| Ubuntu / Debian | `--ubuntu` | Ubuntu 22.04+, Debian 12+ and derivatives, with apt |
| Other Linux | `--linux` | Fedora (dnf), Arch (pacman), openSUSE (zypper) |

Pass the option to skip the question, for example `~/dotfiles/install.sh --ubuntu`.
Linux works on both x86_64 and arm64.

Other options (`--help` lists them all):

- `--gui` / `--no-gui`: on Linux, install or skip Kitty, its font and the clipboard
  tools. By default they are installed only when a desktop session is running, so a
  server stays clean;
- `--links-only`: only create the symlinks, on any system.

Before you start:

- **macOS**: on a brand new Mac, `git` first offers to install the Xcode Command Line
  Tools: accept, then run the command again.
- **Linux**: `git` must be installed, and your user needs `sudo`.
- **Arch**: update first with `sudo pacman -Syu`.

### What it does

1. Installs what is missing: git, curl, zsh, tmux, Starship, ripgrep, fd, Neovim,
   tree-sitter CLI, nvm + Node.js LTS, Oh My Zsh, TPM and Catppuccin for tmux, plus
   Kitty and JetBrainsMono Nerd Font on a desktop.
2. Symlinks each config into `$HOME`. Whatever already exists there is backed up to
   `<name>.bak` (or `.bak1`, `.bak2`… if a backup already exists).
3. Installs the Neovim plugins (versions from `lazy-lock.json`), syntax parsers and
   language servers.

Running it again is safe.

The Neovim config needs version 0.12 or later (tested with 0.13). Linux distributions
often ship an older one, so there Neovim, the tree-sitter CLI and Starship come from their
official releases, into `~/.local`. On systems older than glibc 2.39 (Ubuntu 22.04,
Debian 12), the tree-sitter CLI is compiled, which takes a few more minutes.

## After install

1. Create `~/.zshrc.local` for tokens/API keys if needed
2. On Linux, make zsh your default shell: `chsh -s "$(command -v zsh)"`
3. Log out and back in, or reopen your terminal
4. For Copilot, run `:Copilot auth` in Neovim
5. For Java (optional), install [SDKMAN](https://sdkman.io), then a Java 21 for your
   projects and a Java 25 for the language server, and run `:MasonInstall jdtls` in Neovim

On a server, the icons are drawn by the terminal you connect from: the Nerd Font has to be
installed on that computer, not on the server.

Since the configs are symlinks, editing them edits this repo: commit and push to share a change.
