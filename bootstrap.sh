#!/bin/zsh
# Stage zero: run with macOS system tools only, before Git or Homebrew.
set -euo pipefail
export LC_ALL=C

die() { printf '%s\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = Darwin ] && [ "$(uname -m)" = arm64 ] ||
    die "Run in a native Apple Silicon macOS terminal."

repo="$HOME/git/bootstrap"
clt="/Library/Developer/CommandLineTools"

if [ -e "$repo" ] || [ -L "$repo" ]; then
    die "Destination already exists: $repo. Review the existing checkout; nothing was changed."
fi

tools_ready() {
    /usr/bin/xcode-select -p >/dev/null 2>&1 &&
    /usr/bin/xcrun --find git >/dev/null 2>&1 &&
    /usr/bin/git --version >/dev/null 2>&1
}

repair_path() {
    if tools_ready; then return 0; fi
    if [ -x "$clt/usr/bin/git" ]; then
        echo "Repairing the active developer directory..."
        sudo /usr/bin/xcode-select --switch "$clt" || return 1
    fi
    tools_ready
}

if ! repair_path; then
    echo "Looking for Apple Command Line Tools in Software Update..."
    updates="$(/usr/sbin/softwareupdate --list)" || updates=""
    labels="$(printf '%s\n' "$updates" |
        awk '/^[[:space:]]*\*[[:space:]]+Label:[[:space:]]+Command Line Tools for Xcode / {sub(/^[[:space:]]*\*[[:space:]]+Label:[[:space:]]+/, ""); print}')"
    if [ -n "$labels" ] && [ "$(printf '%s\n' "$labels" | wc -l | tr -d '[:space:]')" = 1 ]; then
        printf 'Installing %s (not other macOS updates)\n' "$labels"
        if ! sudo /usr/sbin/softwareupdate --install "$labels" --verbose; then
            echo "Terminal installation did not complete; checking again before GUI fallback." >&2
        fi
    fi
    if ! repair_path; then
        echo "Requesting Apple's graphical Command Line Tools installer..."
        /usr/bin/xcode-select --install || true
        until repair_path; do
            echo "Complete the Apple installer, then press Enter (Ctrl-C to cancel)."
            read -r confirmation < /dev/tty || die "Installation not confirmed. Run this script again."
        done
    fi
fi

echo "Developer tools:"
/usr/bin/xcode-select -p
/usr/bin/git --version

mkdir -p "$HOME/git"
/usr/bin/git clone --branch main https://github.com/Steven-ZYC/bootstrap.git "$repo"
printf 'Checked-out commit: '
/usr/bin/git -C "$repo" rev-parse HEAD
printf '\nReview the checkout before running the main installer:\n'
printf '  cd ~/git/bootstrap && zsh install.sh\n'
