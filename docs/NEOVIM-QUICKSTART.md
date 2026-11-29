# Neovim 速查（macOS）

打开 Terminal，运行 `nvim`；远程服务器用 Termius / SSH。工具已安装，但没有自动安装插件或配置 IDE。

| 操作 | 按键或命令 |
|---|---|
| 打开文件 | `nvim main.py` |
| 插入 / 返回普通模式 | `i` / Esc |
| 移动 | `h j k l` |
| 保存 / 退出 | `:w` / `:q` / `:wq` |
| 搜索 | `/word`，`n` 下一个 |
| 撤销 / 重做 | `u` / Ctrl+r |
| 复制 / 粘贴 / 删除行 | `yy` / `p` / `dd` |
| 分屏 | `:split` / `:vsplit`，Ctrl+w 后方向键 |
| 内置教程 | `:Tutor` |

现代功能：LSP 内置客户端，但需安装对应语言服务器并配置；Lua 已有 `lua-language-server`，Tree-sitter 还需语言解析器，CLI 用于生成/测试解析器，不会自动安装插件。配置入口 `~/.config/nvim/init.lua`；用 `:help lsp`、`:help treesitter`、`:checkhealth` 学习。可自行选择 LazyVim 等发行版，Bootstrap 不覆盖个人配置。

相关命令：

- `rg TODO` 搜索内容；`fd -e py` 查找文件；`nvim "$(fzf)"` 交互选文件。
- `lazygit` 管理 Git；`git diff | delta` 美化差异；`gitleaks git . --redact` 查凭证。
- `tmux new -s dev` 新会话；Ctrl+b 后按 `%` 或 `"` 分屏；Ctrl+b 后按 `d` 分离；`tmux attach -t dev` 恢复。远程会话应在服务器上启动 tmux。
- `codex` / `pi` 启动 Agent，认证手动完成。
