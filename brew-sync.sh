#!/usr/bin/env bash
#
# brew-sync.sh — install everything in the Brewfile, then interactively
# reconcile anything installed that the Brewfile doesn't declare.
#
# For each installed package (formula leaf or cask) not in the Brewfile you are
# prompted [y/N/a]:
#   y  zap-uninstall it
#   N  keep it installed, leave it out of the Brewfile (default)
#   a  keep it AND append it to the Brewfile so it's tracked going forward
#
# Usage: ./brew-sync.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BREWFILE="${BREWFILE:-$SCRIPT_DIR/Brewfile}"

if ! command -v brew >/dev/null 2>&1; then
  echo "!! Homebrew not found on PATH. Install it first (see setup.sh)." >&2
  exit 1
fi
if [[ ! -f "$BREWFILE" ]]; then
  echo "!! Brewfile not found at $BREWFILE" >&2
  exit 1
fi

#-----------------------------------------------------------------------------
# 1. Install everything declared.
#-----------------------------------------------------------------------------
echo "==> brew bundle install"
brew bundle install --file "$BREWFILE"

#-----------------------------------------------------------------------------
# 2. Find installed packages the Brewfile doesn't declare.
#    Names are normalized to their basename so tap-qualified Brewfile entries
#    (e.g. koekeishiya/formulae/yabai, smchunn/tap/font-iosevka-sc) match the
#    short names that `brew leaves` / `brew list --cask` report.
#-----------------------------------------------------------------------------
declared_formulae="$(sed -n 's/^[[:space:]]*brew "\([^"]*\)".*/\1/p' "$BREWFILE" | sed 's#.*/##' | sort -u)"
declared_casks="$(sed -n 's/^[[:space:]]*cask "\([^"]*\)".*/\1/p' "$BREWFILE" | sed 's#.*/##' | sort -u)"

# `brew leaves` = manually-installed formulae that nothing else depends on, so we
# don't prompt about transitive dependencies.
extra_formulae="$(comm -23 <(brew leaves | sort -u) <(echo "$declared_formulae"))"
extra_casks="$(comm -23 <(brew list --cask 2>/dev/null | sort -u) <(echo "$declared_casks"))"

if [[ -z "$extra_formulae$extra_casks" ]]; then
  echo "==> Nothing to reconcile — installed packages match the Brewfile."
  exit 0
fi

if [[ ! -t 0 ]]; then
  echo "==> Not an interactive terminal; skipping cleanup. The following are installed but not in the Brewfile:"
  [[ -n "$extra_formulae" ]] && echo "    formulae: $(echo "$extra_formulae" | tr '\n' ' ')"
  [[ -n "$extra_casks" ]] && echo "    casks:    $(echo "$extra_casks" | tr '\n' ' ')"
  exit 0
fi

#-----------------------------------------------------------------------------
# 3. Prompt per package.
#-----------------------------------------------------------------------------
reconcile() {
  local kind="$1" pkg="$2" ans
  [[ -z "$pkg" ]] && return 0
  read -r -p "[$kind] \"$pkg\" is not in the Brewfile — zap? [y/N/a] " ans </dev/tty
  case "$ans" in
    y | Y)
      echo "    uninstalling $pkg"
      if [[ "$kind" == cask ]]; then
        brew uninstall --cask --zap "$pkg"
      else
        brew uninstall "$pkg"
      fi
      ;;
    a | A)
      if [[ "$kind" == cask ]]; then
        echo "cask \"$pkg\"" >>"$BREWFILE"
      else
        echo "brew \"$pkg\"" >>"$BREWFILE"
      fi
      echo "    added \"$pkg\" to Brewfile"
      ;;
    *)
      echo "    keeping $pkg (untracked)"
      ;;
  esac
}

echo "==> Reconciling packages not in the Brewfile"
while IFS= read -r pkg; do reconcile formula "$pkg"; done <<<"$extra_formulae"
while IFS= read -r pkg; do reconcile cask "$pkg"; done <<<"$extra_casks"

echo "==> Done. (Tip: run 'brew autoremove' to drop dependencies orphaned by any removals.)"
