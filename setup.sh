#!/usr/bin/env bash
#
# setup.sh — bootstrap a fresh macOS (Apple Silicon) machine.
#
# Replaces the old nix-darwin config: installs Homebrew + packages, applies
# macOS defaults, registers fish, starts the window-management services, and
# deploys dotfiles. Idempotent — safe to re-run; each step is guarded.
#
# Prerequisites (see README.md): signed into the App Store, an SSH key set up
# for GitHub, and the syscfg/dotfiles/towboat repos cloned under ~/dev.
#
# Usage: ./setup.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEV_DIR="$HOME/dev"
FISH_BIN="/opt/homebrew/bin/fish"

log() { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }

#-----------------------------------------------------------------------------
preflight() {
  [[ "$(uname -s)" == "Darwin" ]] || { warn "This script is macOS-only."; exit 1; }
  [[ "$(uname -m)" == "arm64" ]] || { warn "This script targets Apple Silicon (arm64)."; exit 1; }
  log "Bootstrapping macOS. You may be prompted for your password (sudo)."
  sudo -v
}

#-----------------------------------------------------------------------------
install_xcode_clt() {
  if xcode-select -p >/dev/null 2>&1; then
    log "Xcode Command Line Tools already installed."
    return
  fi
  log "Installing Xcode Command Line Tools (a GUI dialog will open)…"
  xcode-select --install || true
  until xcode-select -p >/dev/null 2>&1; do
    read -r -p "    Finish the Command Line Tools install, then press Enter… " _ </dev/tty
  done
}

#-----------------------------------------------------------------------------
install_rosetta() {
  if /usr/bin/pgrep -q oahd; then
    log "Rosetta already installed."
    return
  fi
  log "Installing Rosetta 2…"
  sudo softwareupdate --install-rosetta --agree-to-license || warn "Rosetta install skipped/failed."
}

#-----------------------------------------------------------------------------
install_homebrew() {
  if command -v brew >/dev/null 2>&1; then
    log "Homebrew already installed."
  else
    log "Installing Homebrew…"
    NONINTERACTIVE=1 /bin/bash -c \
      "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
  eval "$(/opt/homebrew/bin/brew shellenv)"
}

#-----------------------------------------------------------------------------
install_packages() {
  log "Installing packages (Brewfile)…"
  "$SCRIPT_DIR/brew-sync.sh"
}

#-----------------------------------------------------------------------------
# Register fish in /etc/shells but do NOT chsh — fish is launched by the
# terminal (kitty's `shell` directive), the login shell stays zsh. Registering
# here is harmless and lets you `chsh -s "$FISH_BIN"` later if you change your mind.
register_fish() {
  if [[ ! -x "$FISH_BIN" ]]; then
    warn "fish not found at $FISH_BIN — skipping /etc/shells registration."
    return
  fi
  if grep -qxF "$FISH_BIN" /etc/shells; then
    log "fish already registered in /etc/shells."
  else
    log "Registering fish in /etc/shells…"
    echo "$FISH_BIN" | sudo tee -a /etc/shells >/dev/null
  fi
}

#-----------------------------------------------------------------------------
apply_defaults() {
  log "Applying macOS defaults…"
  "$SCRIPT_DIR/macos-defaults.sh"
}

#-----------------------------------------------------------------------------
start_services() {
  if command -v yabai >/dev/null 2>&1; then
    log "Starting yabai service…"
    yabai --start-service || warn "yabai --start-service failed."
    warn "yabai's scripting addition needs a manual step: partially disable SIP and add a sudoers entry. See README.md."
  fi
  if command -v skhd >/dev/null 2>&1; then
    log "Starting skhd service…"
    skhd --start-service || warn "skhd --start-service failed."
  fi
}

#-----------------------------------------------------------------------------
ensure_repo() {
  local dir="$1" url="$2"
  if [[ -d "$dir/.git" ]]; then
    return 0
  fi
  log "Cloning $url → $dir"
  if ! git clone "$url" "$dir"; then
    warn "Could not clone $url (SSH key set up for GitHub?). Skipping."
    return 1
  fi
}

ensure_rust() {
  if command -v cargo >/dev/null 2>&1; then
    return 0
  fi
  if [[ -x "$HOME/.cargo/bin/cargo" ]]; then
    # shellcheck disable=SC1091
    source "$HOME/.cargo/env"
    return 0
  fi
  log "Installing Rust toolchain (needed to build towboat)…"
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
  # shellcheck disable=SC1091
  source "$HOME/.cargo/env"
}

deploy_dotfiles() {
  log "Deploying dotfiles (final step)…"
  mkdir -p "$DEV_DIR"
  ensure_repo "$DEV_DIR/towboat" "git@github.com:smchunn/towboat.git" || return 0
  ensure_repo "$DEV_DIR/dotfiles" "git@github.com:smchunn/dotfiles.git" || return 0

  ensure_rust
  export PATH="$HOME/.cargo/bin:$PATH"

  log "Building & installing towboat…"
  cargo install --path "$DEV_DIR/towboat"

  log "Syncing dotfiles with towboat…"
  towboat sync -d "$DEV_DIR/dotfiles" --force
}

#-----------------------------------------------------------------------------
print_followups() {
  cat <<'EOF'

============================================================
 Setup complete. Manual follow-ups (cannot be scripted):
============================================================
  1. kitty: confirm ~/.config/kitty/kitty.conf points `shell` at
     /opt/homebrew/bin/fish (not the old nix path).
  2. yabai scripting addition: partially disable SIP, then add the sudoers
     entry per https://github.com/koekeishiya/yabai/wiki — required for gaps,
     opacity, and some window ops. Run `yabai --restart-service` afterward.
  3. Grant macOS permissions in System Settings → Privacy & Security:
     Accessibility + Input Monitoring for yabai, skhd, karabiner-elements.
  4. Log out and back in for the keyboard repeat rate to take full effect.
  5. Open a new kitty window — fish should launch automatically.
============================================================
EOF
}

#-----------------------------------------------------------------------------
main() {
  preflight
  install_xcode_clt
  install_rosetta
  install_homebrew
  install_packages
  register_fish
  apply_defaults
  start_services
  deploy_dotfiles
  print_followups
}

main "$@"
