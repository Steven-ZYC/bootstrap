# Bootstrap

English | [简体中文](README.zh-CN.md)

Apple Silicon macOS development and research workstation setup.

## Run

On a fresh Apple Silicon Mac, first review [bootstrap.sh](bootstrap.sh), then paste the block below into Terminal. The standalone entry point uses only built-in macOS tools, installs Command Line Tools through Software Update when a single matching package is offered, falls back to Apple's graphical installer if necessary, and repairs the developer path only if needed. It then clones `main` and prints the commit. An administrator password or GUI confirmation may be required.

```zsh
bootstrap_start="$(mktemp)" && \
  /usr/bin/curl -fsSL https://raw.githubusercontent.com/Steven-ZYC/bootstrap/main/bootstrap.sh -o "$bootstrap_start" && \
  /bin/zsh "$bootstrap_start"
```

Review the checked-out files before running the main installer:

```zsh
cd ~/git/bootstrap && zsh install.sh
```

If the destination already exists, the download block stops without modifying it. Review the existing checkout and its branch (`git -C ~/git/bootstrap status -sb`) before re-running the installer or manually updating it. For a reproducible script revision, checkout a reviewed commit before running. The installer uses the local checkout, never pulls or clones a different bootstrap revision. Software versions are not pinned.

The installer uses macOS's native zsh and shows stage progress, each Brewfile entry's result, and native download output. Package progress counts processed entries (not download bytes); failed entries are listed and the remaining entries still run. AlDente is no longer installed automatically; existing installations are not removed.

- Homebrew: Brewfile (including balenaEtcher and Zoom); App Store login is manual.
- LCEDA Pro (China edition): the installer guides you to the official Apple Silicon download and asks you to confirm manual installation; activation is manual. The disabled international EasyEDA Cask is not used.
- Codex CLI: installed from OpenAI's official Homebrew cask by default. Set `CODEX_METHOD=installer` for OpenAI's standalone installer (installs under your home directory and may add `~/.local/bin` to your shell profile) or `CODEX_METHOD=npm`. An existing Codex is left alone. Sign-in is manual.
- npm: Pi Coding Agent; authentication is manual.
- Ice (menu bar manager) is in the Brewfile; macOS asks for its permissions on first launch.
- Bambu Studio and Blip are in the Brewfile. Shadowrocket comes from the Mac App Store through `appstore-setup.sh` (list in `appstore-apps.txt`); it needs the App Store signed in with the Apple ID that bought it, and if `mas` can't fetch it the script tells you to install it by hand from your Purchased list.
- Social apps are optional: the installer asks which of WeChat, WhatsApp, Discord, Telegram, Signal, Slack, QQ and Feishu you want, or set `SOCIAL_APPS=all`, `none` or `wechat,discord`. They are Homebrew casks that download from each vendor's own servers; edit `social-apps.txt` to change the list, or run `zsh social-setup.sh` any time.
- ArtCraft Launcher: latest stable official GitHub DMG, ARM64 preferred, universal fallback, digest/signature/architecture checks.
- MacTeX No GUI, Noto fonts, Zotero and VS Code LaTeX Workshop.
- macOS: tap-to-click only (plus requested hostname and optional SSH setup); only Dock pinned apps are changed. Firefox: vertical tabs and AI opt-out only.
- See [Neovim quickstart](docs/NEOVIM-QUICKSTART.md) and run `zsh verify.sh` after installation.

## Security and existing machines

No passwordless sudo by default: you type your password once when the script starts and it is kept alive for the run (it only asks again if macOS drops it). Remote Login is not enabled unless USE_SSH=1 is configured; existing Remote Login state is not changed by default. GitHub key-management scopes are removed after SSH setup; follow the warning if interrupted. Use a nonempty SSH passphrase when prompted. Global Git signing is enabled. Existing GitHub authentication may be reused; check the account. FileVault and firewall are reported, not modified. No Gatekeeper bypass. Other Git repositories in github-repos.txt are cloned; executing a home installer requires RUN_HOME_INSTALL=1. Only trust repositories you control.

Dock and existing Firefox user.js are backed up before changes. Removed packages/settings are not automatically uninstalled or reverted on previously bootstrapped Macs. Old Firefox symlinks must be migrated manually. Optional steps (Dock, Firefox, npm, LaTeX, ArtCraft, LCEDA) are listed at the end if they fail and never stop the run; LCEDA asks once, then remembers (SKIP_LCEDA=1 skips it). Verify actual GUI behavior, fonts and agent sign-in on a real Mac. No automated end-to-end hardware test has been performed.
