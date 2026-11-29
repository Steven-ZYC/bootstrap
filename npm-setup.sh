#!/usr/bin/env bash
set -eu
dir="$(cd "$(dirname "$0")" && pwd)"
export PATH="/opt/homebrew/bin:$PATH"
prefix="$(npm config get prefix)"
[ -w "$prefix" ] || { echo "npm prefix not writable: $prefix; use a user-owned prefix (not sudo)." >&2; exit 1; }
if brew list --cask codex >/dev/null 2>&1; then
    echo "Existing Homebrew Codex found; uninstall it manually before npm installation." >&2
    exit 1
fi
while IFS= read -r package; do
    [ -n "$package" ] || continue
    npm install --global "$package"
done < "$dir/npm-packages.txt"
