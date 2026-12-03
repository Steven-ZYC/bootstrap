#!/usr/bin/env bash
set -eu
dir="$(cd "$(dirname "$0")" && pwd)"
export PATH="/Library/TeX/texbin:/opt/homebrew/bin:$HOME/.local/bin:$PATH"
failed=0
warn_check() {
    if "$@"; then echo "PASS: $*"; else echo "WARN (optional): $*" >&2; fi
}
check() {
    if "$@"; then echo "PASS: $*"; else echo "FAIL: $*" >&2; failed=1; fi
}
check brew bundle check --file "$dir/Brewfile"
check gtimeout 30 codex --version
check gtimeout 30 pi --version
check nmap --version
check nvim --version
for app in "/Applications/balenaEtcher.app" "/Applications/Zotero.app" "/Applications/Termius.app" "/Applications/Royal TSX.app"; do
    check test -d "$app"
done
warn_check test -d "/Applications/ArtCraft Launcher.app"
for cmd in pdflatex xelatex lualatex latexmk biber tlmgr; do
    check "$cmd" --version
done
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/test.tex" <<'TEX'
\documentclass{article}
\usepackage{fontspec}
\usepackage{xeCJK}
\setCJKmainfont{PingFang SC}
\newCJKfontfamily\jp{Hiragino Sans}
\begin{document}
English, 简体中文，繁體中文。{\jp 日本語。}
\textbf{Bold text.}
\end{document}
TEX
if ! (cd "$tmp" && xelatex -halt-on-error -interaction=nonstopmode test.tex && test -s test.pdf); then
    echo "FAIL: multilingual XeLaTeX smoke test" >&2
    failed=1
fi
cat > "$tmp/noto.tex" <<'TEX'
\documentclass{article}
\usepackage{fontspec}
\setmainfont{Noto Sans}
\newfontfamily\serifnoto{Noto Serif}
\newfontfamily\scnoto{Noto Sans SC}
\newfontfamily\tcnoto{Noto Sans TC}
\newfontfamily\jpnoto{Noto Sans JP}
\begin{document}
English {\serifnoto Serif} {\scnoto 简体中文} {\tcnoto 繁體中文} {\jpnoto 日本語}
\end{document}
TEX
if ! (cd "$tmp" && lualatex -halt-on-error -interaction=nonstopmode noto.tex && test -s noto.pdf); then
    echo "FAIL: Noto font LuaLaTeX smoke test" >&2
    failed=1
fi
echo "LCEDA Pro (China edition): manually verify the installed ARM64 client launches and signs in; not covered by automated checks."
# Report security settings without changing them.
fdesetup status || true
/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate || true
exit "$failed"
