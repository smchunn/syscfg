# syscfg

macOS system setup for this machine (Apple Silicon). Replaces a previous
nix-darwin config with a plain bootstrap script + a Homebrew `Brewfile`.

It does three things and then hands off to the dotfiles repo:

1. installs Homebrew and everything in the `Brewfile`,
2. applies macOS `defaults` (dock, Finder, keyboard, trackpad, screenshots),
3. registers `fish` and starts the `yabai`/`skhd` services,
4. deploys dotfiles from `~/dev/dotfiles` via [`towboat`](https://github.com/smchunn/towboat).

## Files

| File                | Purpose                                                             |
| ------------------- | ------------------------------------------------------------------- |
| `Brewfile`          | Package manifest (taps, brews, casks). Source of truth.             |
| `setup.sh`          | Full fresh-machine bootstrap. Idempotent — safe to re-run.          |
| `brew-sync.sh`      | `brew bundle install` + interactive reconcile of stray packages.    |
| `macos-defaults.sh` | All `defaults write` settings. Standalone-runnable.                 |

## Fresh machine

1. Sign into iCloud / the App Store.
2. Set up an SSH key for GitHub (e.g. via 1Password) so the repos can be cloned.
3. Clone the three repos under `~/dev`:
   ```sh
   mkdir -p ~/dev && cd ~/dev
   git clone git@github.com:smchunn/syscfg.git
   git clone git@github.com:smchunn/dotfiles.git
   git clone git@github.com:smchunn/towboat.git
   ```
4. Run the bootstrap:
   ```sh
   ~/dev/syscfg/setup.sh
   ```

`setup.sh` installs the Xcode Command Line Tools, Rosetta 2, and Homebrew if
missing, then runs `brew-sync.sh`, registers fish, applies `macos-defaults.sh`,
starts yabai/skhd, and deploys dotfiles (building towboat with Rust if needed).

## Day-to-day

- **Add/remove a package:** edit `Brewfile`, then `./brew-sync.sh`.
- **Reconcile drift:** `./brew-sync.sh` prompts `[y/N/a]` for anything installed
  but not in the `Brewfile` — `y` zaps it, `N` (default) keeps it untracked,
  `a` appends it to the `Brewfile`.
- **Re-apply system settings:** `./macos-defaults.sh`.

## Shell

`fish` is **terminal-spawned, not the login shell**. The login shell stays
`zsh`; kitty launches fish via its `shell` directive. `setup.sh` registers
`/opt/homebrew/bin/fish` in `/etc/shells` (harmless, and lets you `chsh` to it
later) but does not run `chsh`.

## Manual follow-ups (cannot be scripted)

- **kitty / fish path:** `~/.config/kitty/kitty.conf` must point `shell` at
  `/opt/homebrew/bin/fish` (the old config hardcoded a nix path).
- **yabai scripting addition:** partially disable SIP and add the sudoers entry
  per the [yabai wiki](https://github.com/koekeishiya/yabai/wiki); then
  `yabai --restart-service`. Required for gaps/opacity/some window ops.
- **Permissions:** grant Accessibility + Input Monitoring to yabai, skhd, and
  karabiner-elements in System Settings → Privacy & Security.
- **Keyboard repeat:** log out and back in for the repeat rate to take effect.

## Notes vs. the old nix config

- `fish` is now a Homebrew package (it used to come from nix).
- `dockutil` is added solely to set the dock layout reliably.
- `alejandra` (a nix formatter) is dropped — it's no longer relevant.
