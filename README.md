# 💤 LazyVim

## 一、备份配置

配置在 `~/.config/nvim`，是独立的 git 仓库（`palemoky/nvim-config`）。
其余 dotfiles（zsh、git、lazygit、ghostty 等）由 chezmoi 统一管理，并把本仓库作为 external 引用，新机器上 `chezmoi init --apply` 会自动 clone 到这里。



## 二、快速上手文档

- [Vim](./docs/vim.md)

- [Vim 练习题](./docs/vim-drill.md)：`:VimDrill`，在 Neovim 里做题，自动判题

- [LazyVim](./docs/lazyvim.md)

- LazyGit / LazyDocker / Yazi / fzf：见 dotfiles 仓库的 `docs/`（`chezmoi cd` 进入）

## 三、终端字体

使用 Ghostty 时，终端的中文默认使用 Pingfang，但兼容性并不好，可以使用专门针对终端优化的 [Maple Font](https://github.com/subframe7536/maple-font/releases)，该字体的含义说明如下：
- NF：Nerd Font，兼容终端的图标
- Normal：没有手写字体，默认包含
- Ligature：自动转换连字符，比如`!=`转换为`≠`
因此，应该选择 NF-CN 行，Normal-Ligature 或 Normal-No-Ligature 列的字体

Ghostty 不错的主题：
| Dark           | Light                   |
| -------------- | ----------------------- |
| Adventure      | Belafonte Day           |
| Apple Classic  | Builtin Solarized Light |
| **Arthur**     | GruvboxLight            |
| **Atom**       | iTerm2 Solarized Light  |
| **Ayu Mirage** | Man Page                |
| Desert         | Novel                   |
| NvimDark       | Vimbones                |
| Teerb          | Violet Light            |
| Wombat         |                         |

