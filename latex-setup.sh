#!/usr/bin/env bash
set -eu
export PATH="/Library/TeX/texbin:/opt/homebrew/bin:$PATH"
for cmd in pdflatex xelatex lualatex latexmk biber tlmgr; do
    command -v "$cmd" >/dev/null
done
code="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
"$code" --install-extension James-Yu.latex-workshop
