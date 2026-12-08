#!/bin/zsh
# Install the repository's declarative, single-line Brewfile entries in order.
set -euo pipefail
manifest="${1:-$(cd "$(dirname "$0")" && pwd)/Brewfile}"
entries=()
while IFS= read -r line || [[ -n "$line" ]]; do
    case "$line" in
        ""|"#"*) continue ;;
        brew\ \"*|cask\ \"*|mas\ \"*) entries+=("$line") ;;
        *) printf "Unsupported Brewfile entry: %s\n" "$line" >&2; exit 1 ;;
    esac
done < "$manifest"
total=${#entries[@]}
(( total > 0 )) || { echo "Empty Brewfile" >&2; exit 1; }
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
processed=0; succeeded=0; failed=()
progress() {
    local filled=$((processed * 20 / total)) bar='' i
    for ((i=0; i<20; i++)); do
        if (( i < filled )); then bar+='#'; else bar+='-'; fi
    done
    printf "[%s] %d/%d processed | %d OK | %d failed\n" "$bar" "$processed" "$total" "$succeeded" "${#failed[@]}"
}
progress
for entry in "${entries[@]}"; do
    printf "\n[%d/%d] %s\n" "$((processed + 1))" "$total" "$entry"
    printf "%s\n" "$entry" > "$tmp/Brewfile"
    if HOMEBREW_NO_AUTO_UPDATE=1 brew bundle --no-upgrade --verbose --file "$tmp/Brewfile"; then
        succeeded=$((succeeded + 1))
        printf "OK (installed or already present): %s\n" "$entry"
    else
        failed+=("$entry")
        printf "FAILED: %s\n" "$entry" >&2
    fi
    processed=$((processed + 1))
    progress
done
if (( ${#failed[@]} > 0 )); then
    printf "\nFailed entries:\n" >&2
    printf "  %s\n" "${failed[@]}" >&2
    exit 1
fi
