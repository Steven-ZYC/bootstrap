#!/usr/bin/env bash
set -eu
url="https://lceda.cn/page/download"
echo "Install LCEDA Pro (China edition), Apple Silicon (arm64), from:"
echo "$url"
echo "Do not use the international EasyEDA Cask or bypass macOS security checks."
read -r -p "Already installed and verified? [y/N] " answer < /dev/tty
case "$answer" in y|Y|yes|YES) exit 0 ;; esac
open "$url" || true
echo "Download the Pro Apple (arm64) ZIP, follow the vendor's installation instructions and launch the app."
echo "Complete activation/sign-in manually as needed."
read -r -p "Installation completed? [y/N] " answer < /dev/tty
case "$answer" in
    y|Y|yes|YES) echo "LCEDA Pro installation confirmed by user" ;;
    *) echo "LCEDA Pro installation pending. Re-run this script after installation." >&2; exit 1 ;;
esac
