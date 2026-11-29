# Bootstrap

[English](README.md) | **简体中文**

从零开始，自动配置一台全新的 Mac。

## 快速开始：运行安装脚本

```
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Steven-ZYC/bootstrap/main/install.sh)"
```

安装过程中会两次打开浏览器，进行 GitHub 设备码验证：第一次用于登录并上传这台电脑的
SSH 密钥；第二次用于交还密钥管理权限，这样日常使用的令牌（token）只保留默认权限。

脚本是幂等的，安装完成后可以随时重复运行。

安装开始时会要求输入一次密码，然后写入一条临时规则
`/etc/sudoers.d/bootstrap-nopasswd`，之后整个过程无需再输入密码。这条规则存在期间，
脚本运行的所有程序都可能获得 root 权限；如果你不希望这样，请把 `install.sh` 开头的
`PASSWORDLESS_SUDO` 设为 `0`。

## 安全说明

- 一行命令运行的是 `main` 分支上的最新内容。如果想固定版本，请把链接中的 `main`
  换成你已审阅过的完整 commit SHA。
- SSH 密钥会带口令（passphrase）创建，并保存在 macOS 钥匙串中。
- 远程登录（sshd）默认保持关闭，只有设置 `USE_SSH=1` 才会开启。开启后只允许密钥登录，
  所以请先把你的公钥加入 `~/.ssh/authorized_keys`。
- GitHub 令牌只在上传密钥期间拥有密钥管理权限。每次运行都会检查，如果权限还在就会移除。
- `github-repos.txt` 中列出的仓库会被克隆，其中名为 `home` 且带有 `install.sh` 的仓库
  会被直接执行。请只列出你自己掌控的仓库。
- FileVault 和 macOS 防火墙需要你手动开启，安装脚本不会替你开启。

## 自定义

建议根据自己的需要修改以下文件：

- `Brewfile`：公式（formulae）末尾有一些推荐的软件，另外还有被注释掉的 cask 可按需启用
- `install.sh` 开头的设置项
- `spaces-items.txt`：哪个应用放在哪个桌面（桌面编号、Bundle ID）
- `firefox/user.js` 和 `firefox/userChrome.css`：由 `firefox-setup.sh` 链接到每个
  Firefox 配置文件中（修改后需重启 Firefox 才能生效）
