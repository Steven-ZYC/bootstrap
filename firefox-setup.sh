#!/bin/zsh
set -eu
dir="$(cd "$(dirname "$0")" && pwd)"
profiles_dir="$HOME/Library/Application Support/Firefox/Profiles"
setopt NULL_GLOB
profiles=("$profiles_dir"/*/)
if [ "${#profiles[@]}" -eq 0 ]; then
    open -a Firefox
    echo "Open Firefox once; press Enter to apply preferences or Ctrl-C to stop."
    read -r confirmation < /dev/tty
    profiles=("$profiles_dir"/*/)
fi
[ "${#profiles[@]}" -gt 0 ] || { echo "No Firefox profiles; re-run this script later." >&2; exit 1; }
failed=0
for profile in "${profiles[@]}"; do
    target="$profile/user.js"
    if [ -L "$target" ]; then
        echo "Skipping symlink $target; migrate it manually." >&2
        failed=1
        continue
    fi
    if [ -f "$target" ] && [ ! -e "$target.bootstrap-backup" ]; then
        cp -p "$target" "$target.bootstrap-backup"
    fi
    tmp="$(mktemp "$profile/.bootstrap-user.XXXXXX")"
    if [ -f "$target" ]; then
        awk '/^\/\/ BEGIN BOOTSTRAP MANAGED$/ {skip=1; next} /^\/\/ END BOOTSTRAP MANAGED$/ {skip=0; next} !skip {print} END {if(skip) exit 1}' "$target" > "$tmp" || { rm -f "$tmp"; exit 1; }
    fi
    {
        printf '\n// BEGIN BOOTSTRAP MANAGED\n'
        cat "$dir/firefox/user.js"
        printf '// END BOOTSTRAP MANAGED\n'
    } >> "$tmp"
    mv "$tmp" "$target"
done
echo "Restart Firefox to apply vertical tabs and AI preferences."
exit "$failed"
