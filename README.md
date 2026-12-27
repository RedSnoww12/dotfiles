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

On an Apple Silicon Mac:

```bash
git clone https://github.com/RedSnoww12/dotfiles.git ~/dotfiles
~/dotfiles/install.sh
```

On a brand new Mac, `git` first offers to install the Xcode Command Line Tools:
accept, then run the command again.

`install.sh`:

1. installs what is missing: Homebrew, git, curl, tmux, Starship, ripgrep, fd,
   Neovim, tree-sitter CLI, nvm + Node.js LTS, Kitty, JetBrainsMono Nerd Font,
   Oh My Zsh, TPM and Catppuccin for tmux;
2. symlinks each config into `$HOME`. Whatever already exists there is backed up
   to `<name>.bak` (or `.bak1`, `.bak2`… if a backup already exists);
3. installs the Neovim plugins (versions from `lazy-lock.json`), syntax parsers
   and language servers.

Running it again is safe. To only create the symlinks: `~/dotfiles/install.sh --links-only`.

The Neovim config needs version 0.12 or later (tested with 0.13).

## After install

1. Create `~/.zshrc.local` for tokens/API keys if needed
2. Quit and reopen your terminal
3. For Copilot, run `:Copilot auth` in Neovim
4. For Java (optional), install [SDKMAN](https://sdkman.io), then a Java 21 for your
   projects and a Java 25 for the language server, and run `:MasonInstall jdtls` in Neovim

Since the configs are symlinks, editing them edits this repo: commit and push to share a change.
