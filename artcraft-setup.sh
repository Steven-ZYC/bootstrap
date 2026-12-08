#!/bin/zsh
set -euo pipefail
[ "$(uname -s)" = Darwin ] && [ "$(uname -m)" = arm64 ] || exit 1
export PATH="/opt/homebrew/bin:$PATH"
tmp="$(mktemp -d)"
mount="$tmp/mount"
mounted=0
stage=""
backup=""
dest="/Applications/ArtCraft Launcher.app"
cleanup() {
    if [ -n "$backup" ] && [ -d "$backup" ] && [ ! -e "$dest" ]; then
        if ! mv "$backup" "$dest"; then
            echo "Restore $backup manually; preserving staging directory" >&2
            stage=""
        fi
    fi
    if [ -n "$stage" ] && [ -d "$stage" ]; then rm -rf "$stage"; fi
    if [ "$mounted" = 1 ]; then
        hdiutil detach "$mount" >/dev/null || { echo "Detach $mount manually" >&2; return; }
    fi
    rm -rf "$tmp"
}
trap cleanup EXIT
trap 'exit 1' INT TERM
curl -fLSs --retry 3 --connect-timeout 20 https://api.github.com/repos/storytold/craft-launcher/releases/latest -o "$tmp/release.json"
asset="$(jq -ce '
    if .draft or .prerelease then error("not a stable release") else .assets end
    | map(select(.name | test("^artcraft-launcher-.*-(macos|darwin)-(arm64|aarch64|universal)\\.dmg$"; "i")))
    | sort_by(if (.name | test("(arm64|aarch64)\\.dmg$"; "i")) then 0 else 1 end)
    | first // error("No supported macOS asset")
' "$tmp/release.json")"
url="$(jq -r .browser_download_url <<< "$asset")"
digest="$(jq -r .digest <<< "$asset")"
tag="$(jq -er .tag_name "$tmp/release.json")"
case "$url" in https://github.com/storytold/craft-launcher/releases/download/*) ;; *) exit 1 ;; esac
[[ "$digest" =~ ^sha256:[a-fA-F0-9]{64}$ ]] || { echo "Missing official SHA256 digest" >&2; exit 1; }
if [ -d "$dest" ]; then
    current="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$dest/Contents/Info.plist" 2>/dev/null || true)"
    current_exe="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$dest/Contents/Info.plist" 2>/dev/null || true)"
    if [ "$current" = "${tag#v}" ] && [ -n "$current_exe" ] && lipo -verify_arch arm64 "$dest/Contents/MacOS/$current_exe" && codesign --verify --deep --strict "$dest" && spctl --assess --type execute "$dest"; then
        echo "ArtCraft Launcher $current already installed"
        exit 0
    fi
fi
curl -fL --progress-bar --retry 3 --connect-timeout 20 "$url" -o "$tmp/launcher.dmg"
printf '%s  %s\n' "${digest#sha256:}" "$tmp/launcher.dmg" | shasum -a 256 -c -
mkdir "$mount"
hdiutil attach "$tmp/launcher.dmg" -readonly -nobrowse -mountpoint "$mount" >/dev/null
mounted=1
setopt NULL_GLOB
apps=("$mount"/*.app)
[ "${#apps[@]}" -eq 1 ] || { echo "Unexpected DMG layout" >&2; exit 1; }
app="${apps[1]}"
codesign --verify --deep --strict "$app"
spctl --assess --type execute "$app"
exe="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")"
lipo -verify_arch arm64 "$app/Contents/MacOS/$exe"
stage="$(mktemp -d /Applications/.bootstrap-artcraft.XXXXXX)"
ditto "$app" "$stage/ArtCraft Launcher.app"
codesign --verify --deep --strict "$stage/ArtCraft Launcher.app"
if [ -e "$dest" ]; then
    backup="$stage/previous.app"
    mv "$dest" "$backup"
fi
mv "$stage/ArtCraft Launcher.app" "$dest"
echo "Installed ArtCraft Launcher $tag"
