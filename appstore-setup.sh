#!/usr/bin/env bash

# Install Mac App Store apps you already own, from appstore-apps.txt.
# Needs you signed in to the App Store app with the Apple ID that bought them.
# mas can only re-download purchases, it cannot buy anything.

set -eu
export PATH="/opt/homebrew/bin:$PATH"
dir="$(cd "$(dirname "$0")" && pwd)"

if ! command -v mas > /dev/null 2>&1; then
    brew install mas
fi

failed=()
while IFS='|' read -r id name _; do
    case "$id" in ""|"#"*) continue ;; esac
    name="${name:-$id}"
    if mas list | awk '{print $1}' | grep -qx "$id"; then
        echo "$name is already installed"
        continue
    fi
    echo "Installing $name from the Mac App Store"
    if ! mas install "$id"; then
        failed+=("$name")
    fi
done < "$dir/appstore-apps.txt"

if [ "${#failed[@]}" -gt 0 ]; then
    echo "These did not install: ${failed[*]}" >&2
    echo "Sign in to the App Store app first. For iPhone and iPad apps, open the" >&2
    echo "App Store, go to your account's Purchased list (or search the name and use" >&2
    echo "the iPhone & iPad Apps filter), install by hand, then re-run this script." >&2
    exit 1
fi
