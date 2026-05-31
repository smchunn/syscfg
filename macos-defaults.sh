#!/usr/bin/env bash
#
# macos-defaults.sh — apply macOS system preferences.
#
# Translated from the old nix-darwin `system.defaults.*` block. Safe to re-run;
# every `defaults write` is idempotent. The dock layout is driven by `dockutil`
# (installed via the Brewfile) because hand-building the persistent-apps plist
# array is fragile.
#
# Usage: ./macos-defaults.sh

set -euo pipefail

echo "==> Applying macOS defaults"

#-----------------------------------------------------------------------------
# Dock
#-----------------------------------------------------------------------------
defaults write com.apple.dock autohide -bool true
defaults write com.apple.dock tilesize -int 34
defaults write com.apple.dock expose-animation-duration -float 0.15
defaults write com.apple.dock show-recents -bool false

# Persistent apps, in order. Requires dockutil (see Brewfile).
if command -v dockutil >/dev/null 2>&1; then
  echo "==> Setting dock apps"
  dock_apps=(
    "/System/Applications/Apps.app"
    "/System/Cryptexes/App/System/Applications/Safari.app"
    "/System/Applications/System Settings.app"
    "/System/Applications/App Store.app"
    "/System/Applications/Mail.app"
    "/Applications/Microsoft Outlook.app"
    "/Applications/Microsoft Excel.app"
    "/Applications/Microsoft Word.app"
    "/System/Applications/Preview.app"
    "/Applications/Obsidian.app"
    "/Applications/kitty.app"
    "/Applications/ChatGPT.app"
    "/Applications/Claude.app"
    "/Applications/1Password.app"
  )
  dockutil --remove all --no-restart >/dev/null
  for app in "${dock_apps[@]}"; do
    if [[ -e "$app" ]]; then
      dockutil --add "$app" --no-restart >/dev/null
    else
      echo "    skip (not installed yet): $app"
    fi
  done
else
  echo "!! dockutil not found — skipping dock apps. Install it (brew install dockutil) and re-run."
fi

#-----------------------------------------------------------------------------
# Global (NSGlobalDomain)
#-----------------------------------------------------------------------------
defaults write -g NSNavPanelExpandedStateForSaveMode -bool true
defaults write -g PMPrintingExpandedStateForPrint -bool true
defaults write -g NSDocumentSaveNewDocumentsToCloud -bool false
defaults write -g NSAutomaticQuoteSubstitutionEnabled -bool false
defaults write -g NSAutomaticDashSubstitutionEnabled -bool false
defaults write -g NSAutomaticSpellingCorrectionEnabled -bool false
defaults write -g AppleShowAllExtensions -bool true
defaults write -g ApplePressAndHoldEnabled -bool false
defaults write -g InitialKeyRepeat -int 20
defaults write -g KeyRepeat -int 1
defaults write -g com.apple.springing.enabled -bool true
defaults write -g com.apple.springing.delay -float 0.1

#-----------------------------------------------------------------------------
# Trackpad
#-----------------------------------------------------------------------------
defaults write com.apple.AppleMultitouchTrackpad FirstClickThreshold -int 0
defaults write com.apple.AppleMultitouchTrackpad ActuationStrength -int 0

#-----------------------------------------------------------------------------
# Finder
#-----------------------------------------------------------------------------
# NewWindowTarget = "Home" expands to the PfHm code plus an explicit path.
defaults write com.apple.finder NewWindowTarget -string "PfHm"
defaults write com.apple.finder NewWindowTargetPath -string "file://${HOME}/"
defaults write com.apple.finder ShowStatusBar -bool true
defaults write com.apple.finder _FXShowPosixPathInTitle -bool false
defaults write com.apple.finder FXDefaultSearchScope -string "SCcf"
defaults write com.apple.finder ShowExternalHardDrivesOnDesktop -bool true
defaults write com.apple.finder ShowHardDrivesOnDesktop -bool false
defaults write com.apple.finder ShowMountedServersOnDesktop -bool true
defaults write com.apple.finder ShowRemovableMediaOnDesktop -bool true
defaults write com.apple.finder FXEnableExtensionChangeWarning -bool false
defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"

#-----------------------------------------------------------------------------
# Screenshots
#-----------------------------------------------------------------------------
defaults write com.apple.screencapture location -string "${HOME}/Downloads"
defaults write com.apple.screencapture type -string "png"
defaults write com.apple.screencapture disable-shadow -bool true

#-----------------------------------------------------------------------------
# Apply
#-----------------------------------------------------------------------------
killall Dock Finder SystemUIServer 2>/dev/null || true

echo "==> Done. Note: keyboard repeat rate changes take full effect after you log out and back in."
