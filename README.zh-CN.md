# Bootstrap

[English](README.md) | 简体中文

面向 Apple Silicon Mac 的开发、科研工作站初始化。

## 安装

全新的 Apple Silicon Mac 可将下面整段复制到终端。脚本先检查 Apple Command Line Tools，缺失时启动苹果官方图形安装界面，并等待你确认安装完成，再克隆最新 `main` 分支。取消后可重新运行。下载完成后只显示当前 commit，不直接执行安装器。

```bash
/bin/bash -c '
set -e
if [ "$(uname -s)" != Darwin ] || [ "$(uname -m)" != arm64 ]; then
  printf "%s\n" "Run this in a native Apple Silicon macOS terminal." >&2
  exit 1
fi
if ! xcode-select -p >/dev/null 2>&1 || ! xcrun --find git >/dev/null 2>&1; then
  xcode-select --install || true
  until xcode-select -p >/dev/null 2>&1 && xcrun --find git >/dev/null 2>&1; do
    printf "%s\n" "Complete the Command Line Tools installation, then press Enter (Ctrl-C to cancel)."
    read -r _ </dev/tty || exit 1
  done
fi
repo="$HOME/git/bootstrap"
if [ -e "$repo" ] || [ -L "$repo" ]; then
  printf "%s\n" "Destination already exists: $repo. Review the existing checkout; nothing was changed." >&2
  exit 1
fi
mkdir -p "$HOME/git"
git clone --branch main https://github.com/Steven-ZYC/bootstrap.git "$repo"
git -C "$repo" rev-parse HEAD
'
```

审阅已下载的脚本后，再执行安装：

```bash
cd ~/git/bootstrap && bash install.sh
```

目标目录已存在时，下载流程会停止，不会修改现有文件。请先通过 `git -C ~/git/bootstrap status -sb` 核对分支和工作区，再重复运行安装器或手动更新。可检出已审阅的完整 commit 固定脚本版本；安装器使用本地检出文件，不会切换分支或自动拉取另一个版本。软件版本本身不锁定。

- Homebrew / App Store：Brewfile（含 balenaEtcher、Zoom）；App Store 需手动登录。
- 嘉立创 EDA 国内专业版：引导至官网下载 Apple Silicon 客户端，手动安装并确认，激活由用户完成。不使用已停用的国际版 EasyEDA Cask。
- Codex CLI：默认通过 OpenAI 官方 Homebrew cask 安装。设置 `CODEX_METHOD=installer` 可改用 OpenAI 官方独立安装脚本（安装在用户主目录，可能会把 `~/.local/bin` 加入 shell 配置），或设置 `CODEX_METHOD=npm`。已安装 Codex 时不会重复安装；登录需手动完成。
- npm：Pi Coding Agent；不自动认证。
- Ice（菜单栏管理工具）已加入 Brewfile，首次启动时 macOS 会请求相应权限。
- Brewfile 已包含 Bambu Studio 和 Blip。Shadowrocket 通过 `appstore-setup.sh` 从 Mac App Store 安装（列表见 `appstore-apps.txt`）；需要先在 App Store 登录购买它的 Apple ID。如果 `mas` 无法下载，脚本会提示你到“已购项目”里手动安装。
- 社交软件为可选项：安装时会询问是否安装微信、WhatsApp、Discord、Telegram、Signal、Slack、QQ、飞书；也可设置 `SOCIAL_APPS=all`、`none` 或 `wechat,discord`。它们都是 Homebrew cask，直接从各厂商自己的服务器下载；可编辑 `social-apps.txt` 调整列表，也可随时运行 `bash social-setup.sh`。
- ArtCraft Launcher：官方 GitHub 最新正式 DMG，优先 ARM64，支持 Universal 回退，验证 SHA256、签名和架构。
- 科研：MacTeX No GUI、Noto 多语言字体、Zotero、LaTeX Workshop。
- macOS：仅开启触控板轻点（另含主机名和可选 SSH 设置）；Dock 只改固定应用。
- Firefox：仅垂直标签及关闭 AI；保留其他已有设置。
- [Neovim 速查](docs/NEOVIM-QUICKSTART.md)；安装后运行 `bash verify.sh`。

## 安全与旧设备

默认不开启免密码 sudo：脚本开始时输入一次密码，运行期间自动保持（只有 macOS 丢失授权时才会再次询问）。默认不主动开启或关闭已有远程登录；USE_SSH=1 时配置密钥认证。SSH 密钥请设置非空口令。GitHub 密钥管理权限用完撤销；异常退出时按提示处理。默认开启 Git 提交签名，已有 GitHub 登录会被复用，请确认账号。FileVault 和系统防火墙只检测、不改动。不绕过 Gatekeeper。个人仓库由 github-repos.txt 管理，home 安装器仅在 RUN_HOME_INSTALL=1 时运行。

Dock 与已有 Firefox user.js 修改前备份；旧版安装过的应用和偏好不会自动卸载或复原，旧 Firefox 软链接需要手动迁移。可选步骤（Dock、Firefox、npm、LaTeX、ArtCraft、嘉立创 EDA）失败时只会在最后提示，不会中断安装；嘉立创 EDA 只询问一次，之后会记住（设置 SKIP_LCEDA=1 可跳过）。真实 Mac 上仍需验收应用启动、字体、Agent 登录等。
