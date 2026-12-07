# Bootstrap

English | [简体中文](README.zh-CN.md)

Apple Silicon macOS development and research workstation setup.

## Run

On a fresh Apple Silicon Mac, paste the entire block below into Terminal. It checks Apple Command Line Tools before invoking Git, requests Apple's GUI installation if needed, and waits for you to confirm completion. If you cancel, re-run the block later. It clones the current `main` branch and prints the checked-out commit without executing the installer.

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

Review the checked-out files before running the installer:

```bash
cd ~/git/bootstrap && bash install.sh
```

If the destination already exists, the download block stops without modifying it. Review the existing checkout and its branch (`git -C ~/git/bootstrap status -sb`) before re-running the installer or manually updating it. For a reproducible script revision, checkout a reviewed commit before running. The installer uses the local checkout, never pulls or clones a different bootstrap revision. Software versions are not pinned.

- Homebrew: Brewfile (including balenaEtcher and Zoom); App Store login is manual.
- LCEDA Pro (China edition): the installer guides you to the official Apple Silicon download and asks you to confirm manual installation; activation is manual. The disabled international EasyEDA Cask is not used.
- Codex CLI: installed from OpenAI's official Homebrew cask by default. Set `CODEX_METHOD=installer` for OpenAI's standalone installer (installs under your home directory and may add `~/.local/bin` to your shell profile) or `CODEX_METHOD=npm`. An existing Codex is left alone. Sign-in is manual.
- npm: Pi Coding Agent; authentication is manual.
- Ice (menu bar manager) is in the Brewfile; macOS asks for its permissions on first launch.
- Bambu Studio and Blip are in the Brewfile. Shadowrocket comes from the Mac App Store through `appstore-setup.sh` (list in `appstore-apps.txt`); it needs the App Store signed in with the Apple ID that bought it, and if `mas` can't fetch it the script tells you to install it by hand from your Purchased list.
- Social apps are optional: the installer asks which of WeChat, WhatsApp, Discord, Telegram, Signal, Slack, QQ and Feishu you want, or set `SOCIAL_APPS=all`, `none` or `wechat,discord`. They are Homebrew casks that download from each vendor's own servers; edit `social-apps.txt` to change the list, or run `bash social-setup.sh` any time.
- ArtCraft Launcher: latest stable official GitHub DMG, ARM64 preferred, universal fallback, digest/signature/architecture checks.
- MacTeX No GUI, Noto fonts, Zotero and VS Code LaTeX Workshop.
- macOS: tap-to-click only (plus requested hostname and optional SSH setup); only Dock pinned apps are changed. Firefox: vertical tabs and AI opt-out only.
- See [Neovim quickstart](docs/NEOVIM-QUICKSTART.md) and run `bash verify.sh` after installation.

## Security and existing machines

No passwordless sudo by default: you type your password once when the script starts and it is kept alive for the run (it only asks again if macOS drops it). Remote Login is not enabled unless USE_SSH=1 is configured; existing Remote Login state is not changed by default. GitHub key-management scopes are removed after SSH setup; follow the warning if interrupted. Use a nonempty SSH passphrase when prompted. Global Git signing is enabled. Existing GitHub authentication may be reused; check the account. FileVault and firewall are reported, not modified. No Gatekeeper bypass. Other Git repositories in github-repos.txt are cloned; executing a home installer requires RUN_HOME_INSTALL=1. Only trust repositories you control.

Dock and existing Firefox user.js are backed up before changes. Removed packages/settings are not automatically uninstalled or reverted on previously bootstrapped Macs. Old Firefox symlinks must be migrated manually. Optional steps (Dock, Firefox, npm, LaTeX, ArtCraft, LCEDA) are listed at the end if they fail and never stop the run; LCEDA asks once, then remembers (SKIP_LCEDA=1 skips it). Verify actual GUI behavior, fonts and agent sign-in on a real Mac. No automated end-to-end hardware test has been performed.
