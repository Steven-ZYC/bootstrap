#!/usr/bin/env bash
set -eu
url="https://lceda.cn/page/download"
marker="$HOME/Library/Application Support/bootstrap/lceda-confirmed"

# Asked once: after you confirm, later runs skip this step quietly.
# Skip it entirely with SKIP_LCEDA=1
if [ "${SKIP_LCEDA:-0}" = 1 ] || [ -f "$marker" ]; then
    echo "LCEDA Pro: skipping (already confirmed or SKIP_LCEDA=1)"
    exit 0
fi

echo "Install LCEDA Pro (China edition), Apple Silicon (arm64), from:"
echo "$url"
echo "Do not use the international EasyEDA Cask or bypass macOS security checks."
read -r -p "Already installed? [y/N] " answer < /dev/tty
case "$answer" in
    y|Y|yes|YES) ;;
    *)
        open "$url" || true
        echo "Download the Pro Apple (arm64) ZIP, follow the vendor's installation instructions and launch the app."
        echo "Complete activation/sign-in manually as needed."
        read -r -p "Installation completed? [y/N] " answer < /dev/tty
        case "$answer" in
            y|Y|yes|YES) ;;
            *) echo "LCEDA Pro is still pending. Re-run this script later, or set SKIP_LCEDA=1." >&2; exit 1 ;;
        esac
        ;;
esac
mkdir -p "$(dirname "$marker")"
touch "$marker"
echo "LCEDA Pro confirmed, this step won't ask again"
