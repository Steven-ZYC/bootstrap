#!/usr/bin/env bash
set -eu
defaults write com.apple.AppleMultitouchTrackpad Clicking -bool true
defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking -bool true
defaults -currentHost write NSGlobalDomain com.apple.mouse.tapBehavior -int 1

# Show all file extensions, so "invoice.pdf.app" can't pass as a PDF
defaults write NSGlobalDomain AppleShowAllExtensions -bool true

# Apply without logging out (best effort, the tool is not always present)
/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u 2> /dev/null || true
killall Finder 2> /dev/null || true
