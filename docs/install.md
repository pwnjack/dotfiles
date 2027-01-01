# Install

The short version is in the [main README](../README.md#install). This page has
the details: what the installer does, how to do it by hand, and how to go back.

## What the installer does

The install script checks/installs all dependencies, deploys the configs to
`~/.config`, renders this machine's settings from `defaults/`, generates the
matugen palette, and wires up all symlinks.
Deployment copies only tracked files and backs up exactly the existing files it will replace,
including symlinks. Untracked application data stays out of deployment;
directory symlinks and file/directory conflicts are rejected before copying:

```bash
# Clone anywhere (a fresh ~/.config is never empty, so use a staging dir)
git clone https://github.com/pwnjack/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh            # interactive; use --dry-run to preview
```

Installing the missing packages also upgrades the system (`pacman -Syu`), since
Arch does not support adding packages to a half-updated one. `--yes` answers
yes to every question except the optional agent harness; `sudo` and `chsh` can
still ask for your password. If an AUR package fails to build, the rest of the
setup continues, and running the installer again retries it.

Running it again on a machine that is already set up keeps the current
wallpaper and its colours. The default wallpaper is only for a first install,
or when the current image no longer exists.

Log out and select Hyprland from your display manager.

To keep `~/.config` itself under git afterwards (this repo is designed to
live there):

```bash
cd ~/.config
git init -b main
git remote add origin https://github.com/pwnjack/dotfiles.git
git fetch origin
git reset origin/main   # marks repo files as tracked without touching them
git restore .github     # the installer leaves the repo's CI files out
git config core.hooksPath scripts/hooks   # install.sh sets this only when .git already exists
```

## Manual

```bash
# The package list is the PACKAGES and AUR_PACKAGES arrays at the top of
# install.sh: install them with pacman and your AUR helper, or let install.sh
# do it (it sends any name your repos lack to the AUR helper).

# Render this machine's settings (options/, GTK and Qt settings, mimeapps.list,
# swaync, hyprsunset and btop config) from defaults/
~/.config/scripts/state/overlay.sh sync

# Wallpapers, Waypaper's settings (its post-command is wall.sh) and the first
# wallpaper as the current one
mkdir -p ~/.cache/awww ~/Pictures/Wallpapers ~/Pictures/Screenshots
cp -n ~/.config/wallpapers/* ~/Pictures/Wallpapers/
[ -f ~/.cache/waypaper-config.ini ] || cp ~/.config/waypaper/config.ini.template ~/.cache/waypaper-config.ini
bash -c '. ~/.config/scripts/lib/wallpaper.sh && wallpaper_record ~/.config/wallpapers/wall1.jpg'

# Generate the palette and render every component's cache file
~/.config/scripts/theming/generate-palette.sh ~/.config/wallpapers/wall1.jpg
~/.config/scripts/theming/apply-wal.sh

# Wire the configured file manager and portal file chooser
~/.config/scripts/settings/file-manager.sh
~/.config/scripts/settings/file-chooser.sh

# Open Terminal=true apps (nvim, yazi, btop) in options/terminal
~/.config/scripts/settings/terminal.sh

# Render Waybar's generated includes and build the workspace module
~/.config/scripts/waybar/clock-format.sh --no-reload
~/.config/scripts/waybar/bar-modes.sh --no-reload
~/.config/scripts/waybar/build-workspaces.sh

# The login screen (SDDM only; asks for your password)
~/.config/sddm/setup-theme.sh auto

# Calendar sync timer, the patching Spotify launcher and its palette theme
# (optional; each skips what is not installed or set up)
~/.config/scripts/calendar/setup.sh
~/.config/scripts/spotify/setup.sh
~/.config/scripts/spotify/spicetify-theme.sh

# SSH agent: the agent socket and the Include in ~/.ssh/config (backed up first)
~/.config/scripts/ssh/setup.sh

# Set fish as default shell (optional)
chsh -s $(which fish)
```

## Keeping your changes in git

```bash
cd ~/.config
git add -A && git commit -m "Describe your change"
git pull   # pick up updates; the post-merge hook re-renders your settings
```

## Undoing an update

Right after a `git pull` that broke something, go back to the version before it:

```bash
cd ~/.config
git reset --keep ORIG_HEAD      # refuses rather than overwrite uncommitted edits
bash scripts/state/overlay.sh sync
bash scripts/waybar/build-workspaces.sh
```

Then press `Super + Shift + B`, or log out and in. If the desktop does not
start, the same commands work from a console (`Ctrl + Alt + F3`). The next
`git pull` brings the update back. The login screen helper in `/usr/local/bin`
is a separate copy, which this leaves as it is. Before going back to a version
older than the [new login screen](features/lock-login.md#the-login-screen), run
`~/.config/sddm/setup-theme.sh remove --for-now`, since the older one cannot.

## Backup and restore

```bash
# Backup current config
cp -a ~/.config/hypr ~/hypr-backup-$(date +%Y%m%d)

# Restore
cp -a --remove-destination ~/hypr-backup-DATE/. ~/.config/hypr/
```

Installer backups mirror the relative paths of files it replaces, with two
subtrees of their own: `overlay/` holds the settings files the machine-state
overlay replaced, at their `~/.config` paths, and `.ssh/config` the SSH config
from before the Include. To restore one, copy each part back to where it came
from:

```bash
B=~/.config-backup-YYYYMMDD-HHMMSS
# The deployed configs: everything but the two subtrees
(cd "$B" && find . -mindepth 1 -maxdepth 1 ! -name overlay ! -name .ssh \
    -exec cp -a --remove-destination -t ~/.config/ {} +)
# The settings the overlay replaced, then the SSH config (each if present)
cp -a --remove-destination "$B/overlay/." ~/.config/
cp -a "$B/.ssh/config" ~/.ssh/config
```

This restores backed-up files; it does not remove files first introduced by
installation. Existing destination directories should be real directories,
not symlinks to another configuration tree.

## AI agent harness (optional)

The Claude Code and Codex harness (global instructions, skills, curated
settings) lives in its own repository,
[agent-harness](https://github.com/pwnjack/agent-harness), so it also works on
machines without these dotfiles. `install.sh` offers it (default No) when
Claude Code or Codex is installed and the harness is cloned:

```bash
git clone https://github.com/pwnjack/agent-harness.git ~/Developer/agent-harness
~/Developer/agent-harness/setup.sh            # or --dry-run to preview
```

Its own documentation covers what it installs and how to remove it.
