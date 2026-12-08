#!/bin/zsh

# Install the Codex CLI from one of OpenAI's official channels.
#   CODEX_METHOD=brew        Homebrew cask `codex` (default)
#   CODEX_METHOD=installer   OpenAI's standalone installer: installs under your home
#                            directory and may add ~/.local/bin to your shell profile
#   CODEX_METHOD=npm         npm package @openai/codex
#   CODEX_METHOD=skip        do nothing
# An existing Codex install is left alone, so two copies never fight over the
# `codex` command. Remove the old one first to switch methods.

set -eu
export PATH="/opt/homebrew/bin:$HOME/.local/bin:$PATH"
method="${CODEX_METHOD:-brew}"

if [ "$method" = skip ]; then
    echo "Skipping Codex (CODEX_METHOD=skip)"
    exit 0
fi

if existing="$(command -v codex 2> /dev/null)"; then
    echo "Codex is already installed at $existing, leaving it as it is"
    exit 0
fi

case "$method" in
    brew)
        brew install --verbose --cask codex
        ;;
    installer)
        tmp="$(mktemp -d)"
        trap 'rm -rf "$tmp"' EXIT
        curl -fsSL --retry 3 --connect-timeout 20 \
            https://chatgpt.com/codex/install.sh -o "$tmp/install.sh"
        echo "Downloaded OpenAI's installer, sha256 $(shasum -a 256 "$tmp/install.sh" | cut -d ' ' -f 1)"
        sh "$tmp/install.sh"
        ;;
    npm)
        prefix="$(npm config get prefix)"
        [ -w "$prefix" ] || {
            echo "npm prefix not writable: $prefix; use a user-owned prefix (not sudo)." >&2
            exit 1
        }
        npm install --global @openai/codex
        ;;
    *)
        echo "Unknown CODEX_METHOD '$method', use brew, installer, npm or skip" >&2
        exit 1
        ;;
esac

hash -r
command -v codex > /dev/null || {
    echo "Codex installed but not on PATH yet, open a new terminal" >&2
    exit 0
}
echo "Codex ready: $(command -v codex)"
