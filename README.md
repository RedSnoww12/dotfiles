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
git clone git@github.com:redsnoww/dotfiles.git ~/dotfiles
~/dotfiles/install.sh
```

`install.sh` symlinks each config into `$HOME`. Whatever already exists there is
backed up to `<name>.bak` (or `.bak1`, `.bak2`… if a backup already exists).
Running it again is safe. The dependencies to install (Oh My Zsh, Starship,
Powerlevel10k, TPM, Neovim, Kitty, a Nerd Font) are listed at the top of the script.

Install Oh My Zsh **before** running the script, because its installer overwrites `~/.zshrc`.

## After install

1. Create `~/.zshrc.local` for tokens/API keys if needed
2. Restart your terminal or `source ~/.zshrc`
3. Open Neovim: lazy.nvim installs the plugins
4. In tmux, press `prefix + I` to install plugins via TPM
