#!/bin/zsh

# Optional social and chat apps from social-apps.txt, installed as Homebrew
# casks, which download from each vendor's own servers.
#
# Skip the question with SOCIAL_APPS:
#   SOCIAL_APPS=all                 install everything in the list
#   SOCIAL_APPS=none                install nothing
#   SOCIAL_APPS=wechat,discord      install these (cask names or menu numbers)

set -eu
export PATH="/opt/homebrew/bin:$PATH"
dir="$(cd "$(dirname "$0")" && pwd)"

tokens=()
names=()
while IFS='|' read -r token name extra; do
    case "$token" in ""|"#"*) continue ;; esac
    tokens+=("$token")
    names+=("${name:-$token}")
done < "$dir/social-apps.txt"

if [ "${#tokens[@]}" -eq 0 ]; then
    echo "social-apps.txt is empty, nothing to offer"
    exit 0
fi

installed() {
    brew list --cask "$1" > /dev/null 2>&1
}

choice="${SOCIAL_APPS:-}"
if [ -z "$choice" ]; then
    if ! ( : < /dev/tty ) 2> /dev/null; then
        echo "No terminal to ask on, skipping social apps (SOCIAL_APPS=all installs them)"
        exit 0
    fi
    echo "Optional social and chat apps (official downloads through Homebrew):"
    i=0
    for token in "${tokens[@]}"; do
        mark=""
        if installed "$token"; then
            mark="  (installed)"
        fi
        echo "  $((i + 1))) ${names[$((i + 1))]}$mark"
        i=$((i + 1))
    done
    read -r "choice?Numbers to install (e.g. 1 3), a = all, Enter = none: " < /dev/tty
fi

selected=()
add_selected() {
    local wanted="$1" token
    for token in "${tokens[@]}"; do
        if [ "$token" = "$wanted" ]; then
            selected+=("$token")
            return 0
        fi
    done
    echo "Ignoring unknown app: $wanted" >&2
}

case "$choice" in
    ""|none|n|N) ;;
    all|a|A) selected=("${tokens[@]}") ;;
    *)
        choice="${choice//,/ }"
        for item in ${=choice}; do
            case "$item" in
                *[!0-9]*) add_selected "$item" ;;
                *)
                    if [ "$item" -ge 1 ] && [ "$item" -le "${#tokens[@]}" ]; then
                        add_selected "${tokens[$item]}"
                    else
                        echo "Ignoring unknown number: $item" >&2
                    fi
                    ;;
            esac
        done
        ;;
esac

if [ "${#selected[@]}" -eq 0 ]; then
    echo "No social apps selected"
    exit 0
fi

failed=()
for token in "${selected[@]}"; do
    if installed "$token"; then
        echo "$token is already installed"
        continue
    fi
    host="$(brew info --cask --json=v2 "$token" 2> /dev/null \
        | jq -r '.casks[0].url // empty' 2> /dev/null | awk -F/ '{print $3}')"
    echo "Installing $token (downloads from ${host:-the vendor})"
    if ! brew install --verbose --cask "$token"; then
        failed+=("$token")
    fi
done

if [ "${#failed[@]}" -gt 0 ]; then
    echo "These did not install: ${failed[*]}" >&2
    echo "Re-run social-setup.sh to try again" >&2
    exit 1
fi
