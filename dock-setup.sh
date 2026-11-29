#!/usr/bin/env bash
set -eu
dir="$(cd "$(dirname "$0")" && pwd)"
backup="$HOME/Library/Application Support/bootstrap/backups"
mkdir -p "$backup"
chmod 700 "$backup"
if [ ! -f "$backup/dock.plist" ]; then
    defaults export com.apple.dock "$backup/dock.plist"
fi
tiles=()
while IFS= read -r app; do
    [ -n "$app" ] || continue
    if [ ! -d "$app" ]; then
        echo "Missing Dock app: $app" >&2
        continue
    fi
    tiles+=("<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>$app</string><key>_CFURLStringType</key><integer>0</integer></dict></dict></dict>")
done < "$dir/dock-items.txt"
[ "${#tiles[@]}" -gt 0 ] || exit 1
defaults write com.apple.dock persistent-apps -array "${tiles[@]}"
killall Dock 2>/dev/null || true
