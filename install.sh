#!/bin/bash
#
# Dotfiles Installation Script
# Self-contained deployment for fresh Hyprland installations on CachyOS/Arch
#
# Usage: ./install.sh [options]
#   --dry-run    Show what would be done without making changes
#   --yes        Answer yes to the package and shell prompts (unattended install)
#   --no-backup  Skip creating backups of existing configs
#   --help       Show this help message
#

set -e  # Exit on error

# Color output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$HOME/.config"
BACKUP_DIR="$HOME/.config-backup-$(date +%Y%m%d-%H%M%S)"
DRY_RUN=false
ASSUME_YES=false
NO_BACKUP=false

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --dry-run) DRY_RUN=true; shift ;;
        --yes) ASSUME_YES=true; shift ;;
        --no-backup) NO_BACKUP=true; shift ;;
        -h|--help)
            sed -n '3,10p' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *) echo "install: unknown option '$1'" >&2; exit 2 ;;
    esac
done

# Helper functions
info() { echo -e "${BLUE}==>${NC} $1"; }
success() { echo -e "${GREEN}✓${NC} $1"; }
warning() { echo -e "${YELLOW}⚠${NC} $1"; }

execute() {
    if [ "$DRY_RUN" = true ]; then
        echo "[DRY RUN] $*"
    else
        "$@"
    fi
}

# confirm QUESTION -> 0 when the answer is y. --yes answers by itself; no
# terminal and no answer means no.
confirm() {
    if [ "$ASSUME_YES" = true ]; then
        echo "$1 (y/N) y"
        return 0
    fi
    read -p "$1 (y/N) " -n 1 -r || true
    echo
    [[ $REPLY =~ ^[Yy]$ ]]
}

# run_script PROBLEM SCRIPT [args...] -- runs one of the deployed scripts. A
# failure is a warning that says how to retry, never the end of the install.
run_script() {
    local problem=$1
    shift
    execute bash "$@" || warning "$problem; run ${*#"$CONFIG_DIR"/} to retry"
}

check_dependency() {
    if ! command -v "$1" >/dev/null 2>&1; then
        warning "$1 not found - some features may not work"
        return 1
    fi
    return 0
}

# Banner
echo -e "${BLUE}"
cat << "EOF"
╔═══════════════════════════════════════════════════════════╗
║                                                           ║
║   Hyprland Dotfiles Installation                          ║
║   CachyOS/Arch Edition                                    ║
║                                                           ║
╚═══════════════════════════════════════════════════════════╝
EOF
echo -e "${NC}"

# Check if running on Arch-based system
if [ ! -f /etc/arch-release ]; then
    warning "This script is designed for Arch-based systems"
    confirm "Continue anyway?" || exit 0
fi

# makepkg and the AUR helpers refuse root, and root's ~/.config is not the
# desktop user's.
if [ "$(id -u)" -eq 0 ]; then
    echo "install: run this as your own user, not root (it asks for sudo itself)" >&2
    exit 1
fi

# ------------------------------------------------------------------
# Packages
# ------------------------------------------------------------------
# Everything the configs, keybinds, and scripts reference.
# Availability is checked at runtime: packages found in the configured
# pacman repos are installed with pacman, the rest go to the AUR helper.
PACKAGES=(
    # Hyprland ecosystem
    "hyprland" "hyprlock" "hypridle"
    "hyprpicker" "hyprsunset" "swappy"
    # Super+Shift+T reads QR codes (zbar) and text, English and Italian (tesseract)
    "zbar" "tesseract" "tesseract-data-eng" "tesseract-data-ita"
    # The password prompt (polkit agent) when Quickshell's is off or cannot start
    "mate-polkit"
    # Session manager; XDG autostart (the panel's Startup page) runs through it
    "uwsm"
    # Portals named in xdg-desktop-portal/hyprland-portals.conf
    "xdg-desktop-portal-hyprland" "xdg-desktop-portal-gtk"
    # Bar, wallpaper, every panel and the notifications; SwayNC when those are off
    # or cannot start; notify-send, which the scripts here send with
    "waybar" "awww" "quickshell" "swaync" "libnotify"
    # The menus when Quickshell cannot start, and the search bar's calculator (qalc)
    "rofi" "rofi-emoji" "libqalculate"
    # Terminals, shell, editors
    "ghostty" "fish" "starship" "fzf" "fd" "neovim" "zed"
    # Notes, on Super+T
    "obsidian"
    # fzf.fish previews (bat/config is themed); LazyVim's grep, git UI and parsers
    "bat" "eza" "ripgrep" "lazygit" "tree-sitter-cli"
    # File managers and system tools
    "yazi" "btop" "resources" "fastfetch" "cava"
    # Terminal toys the fish aliases run in the accent (scripts/theming/accent-run.sh)
    "cmatrix"
    # checkupdates, for the waybar updates module
    "pacman-contrib"
    # Opens Terminal=true desktop entries in options/terminal (scripts/settings/terminal.sh)
    "xdg-terminal-exec"
    # Clipboard, screenshots, screen recording, media
    "cliphist" "wl-clipboard" "gpu-screen-recorder" "grim" "slurp" "playerctl"
    # Theming
    "matugen" "qt5ct" "qt6ct"
    # Qt style and icon theme that defaults/ name
    "kvantum" "kvantum-qt5" "papirus-icon-theme"
    # Applets and controls
    "pavucontrol" "blueman" "nm-connection-editor"
    # wpctl (volume keys, sound popover) and pactl (scripts/sound/sound.sh)
    "wireplumber" "pipewire-pulse"
    # nmcli and powerprofilesctl, read by the settings panel
    "networkmanager" "power-profiles-daemon"
    # Secret Service: the calendar's passwords live in the keyring
    "gnome-keyring"
    # Calendar sync (scripts/calendar, docs/internals/calendar.md)
    "khal" "vdirsyncer"
    # Headset battery, for scripts/devices/devices.sh
    "headsetcontrol"
    # Script dependencies. base brings neither diffutils (cmp) nor less,
    # the pager of git, delta and bat
    "diffutils" "less" "jq" "ffmpeg" "inotify-tools" "zoxide" "git-delta" "shellcheck"
    # Palette tests render a real image (scripts/theming/test); the AI sidebar
    # shrinks the pictures you attach
    "imagemagick"
    # SpotX repacks Spotify's xpui.spa (scripts/spotify/launch.sh)
    "zip" "unzip"
    # Native Waybar workspace module (scripts/waybar/build-workspaces.sh)
    "gcc" "make" "pkgconf" "gtk3" "json-glib"
    # Isolated deployment/hook fixtures, panel persistence tests, the settings overlay
    # (scripts/state) and the AI sidebar (scripts/ai-chat)
    "python" "nodejs" "gjs"
    # Fonts (configs default to FiraCode Nerd Font)
    "ttf-firacode-nerd" "ttf-cascadia-mono-nerd" "ttf-nerd-fonts-symbols"
    "noto-fonts" "noto-fonts-emoji"
)

AUR_PACKAGES=(
    "strata-bin"             # GTK4 file manager
    "zen-browser-bin"
    "vesktop"
    "tty-clock"              # terminal toy, beside cmatrix
    "waybar-weather"
    "bibata-cursor-theme"    # default cursor (defaults/options/cursortheme)
    "kripton-theme-git"      # default GTK theme (defaults/gtk-*/settings.ini)
)

# --yes also has to reach the package managers, which ask their own questions.
PACMAN_FLAGS=(--needed)
[ "$ASSUME_YES" = false ] || PACMAN_FLAGS+=(--noconfirm)

info "Checking system dependencies..."
# Without a sync database (a system that never ran pacman -Sy) pacman -Si knows
# no package at all, and every name would be taken for an AUR one.
if ! pacman -Si pacman >/dev/null 2>&1; then
    warning "pacman has no package database yet"
    if [ "$DRY_RUN" = true ]; then
        execute sudo pacman -Sy
        warning "Without it this preview lists repo packages as AUR ones"
    elif confirm "Download it now (sudo pacman -Sy)?"; then
        sudo pacman -Sy
    else
        echo "install: run 'sudo pacman -Syu' first, then start again" >&2
        exit 1
    fi
fi
MISSING_PACMAN=()
MISSING_AUR=("${AUR_PACKAGES[@]}")
# One call each for the whole list: pacman -Slq prints every name the configured
# repos have, pacman -T the ones not installed (a providing package counts).
declare -A IN_REPO=()
while read -r pkg; do
    [ -z "$pkg" ] || IN_REPO[$pkg]=1
done < <(pacman -Slq 2>/dev/null || true)
while read -r pkg; do
    [ -n "$pkg" ] || continue
    if [ -n "${IN_REPO[$pkg]:-}" ]; then
        MISSING_PACMAN+=("$pkg")
    else
        # Not in any configured repo - try the AUR instead
        MISSING_AUR+=("$pkg")
    fi
done < <(pacman -T -- "${PACKAGES[@]}" || true)

if [ ${#MISSING_PACMAN[@]} -gt 0 ]; then
    warning "Missing packages: ${MISSING_PACMAN[*]}"
    # -Syu, not -S: a stale database names package files the mirrors no longer
    # have, and Arch does not support installing against a half-updated system.
    if confirm "Update the system and install missing packages?"; then
        if ! execute sudo pacman -Syu "${PACMAN_FLAGS[@]}" "${MISSING_PACMAN[@]}"; then
            echo "install: pacman failed (see above); no configs were changed. Fix it and start again" >&2
            exit 1
        fi
        success "Packages installed"
    else
        warning "Skipping package installation - some features may not work"
    fi
fi

info "Checking AUR packages..."
STILL_MISSING_AUR=()
for pkg in "${MISSING_AUR[@]}"; do
    # Accept either the package itself or its non -bin/-git variant
    if ! pacman -Qq "$pkg" >/dev/null 2>&1 \
        && ! pacman -Qq "${pkg%-bin}" >/dev/null 2>&1 \
        && ! pacman -Qq "${pkg}-git" >/dev/null 2>&1; then
        STILL_MISSING_AUR+=("$pkg")
    fi
done

if [ ${#STILL_MISSING_AUR[@]} -gt 0 ]; then
    warning "Missing AUR packages: ${STILL_MISSING_AUR[*]}"
    if command -v paru >/dev/null 2>&1 || command -v yay >/dev/null 2>&1; then
        if confirm "Install missing AUR packages?"; then
            AUR_HELPER=$(command -v paru || command -v yay)
            # One package that no longer builds must not cost the whole setup.
            if execute "$AUR_HELPER" -S "${PACMAN_FLAGS[@]}" "${STILL_MISSING_AUR[@]}"; then
                success "AUR packages installed"
            else
                warning "Some AUR packages did not install - run ./install.sh again to retry"
            fi
        fi
    else
        warning "No AUR helper found (paru/yay). Install manually: ${STILL_MISSING_AUR[*]}"
    fi
fi

# ------------------------------------------------------------------
# Back up and deploy the same tracked-file plan
# ------------------------------------------------------------------
if [ "$DOTFILES_DIR" != "$CONFIG_DIR" ]; then
    info "Deploying tracked dotfiles to $CONFIG_DIR..."
    # shellcheck source=scripts/lib/deploy.sh
    source "$DOTFILES_DIR/scripts/lib/deploy.sh"
    deploy_dotfiles "$DOTFILES_DIR" "$CONFIG_DIR" "$BACKUP_DIR" "$DRY_RUN" "$NO_BACKUP"
    success "Tracked dotfiles deployed"
    [ "$NO_BACKUP" = true ] || info "Backup saved to: $BACKUP_DIR"
else
    info "Repo already lives at $CONFIG_DIR - no deployment needed"
fi

# Render this machine's settings: tracked defaults/ plus per-machine overrides
# (scripts/state/overlay.sh). A live file that predates the overlay is backed up
# and replaced, as the deploy step replaces a config, so a fresh install starts
# from the repo's defaults.
overlay_backup=""
[ "$NO_BACKUP" = true ] || overlay_backup="$BACKUP_DIR/overlay"
if ! execute bash "$CONFIG_DIR/scripts/state/overlay.sh" sync --replace "$overlay_backup"; then
    warning "Some settings could not be rendered; run scripts/state/overlay.sh sync to retry"
fi

# ------------------------------------------------------------------
# Directories and wallpapers
# ------------------------------------------------------------------
info "Setting up directory structure..."
execute mkdir -p "$HOME/.cache/awww"
execute mkdir -p "$HOME/Pictures/Wallpapers"
execute mkdir -p "$HOME/Pictures/Screenshots"
success "Directories created"

info "Copying wallpapers..."
if [ -d "$CONFIG_DIR/wallpapers" ]; then
    execute cp -n "$CONFIG_DIR/wallpapers/"* "$HOME/Pictures/Wallpapers/" 2>/dev/null || true
    success "Wallpapers copied"
fi

# ------------------------------------------------------------------
# Palette initialization
# ------------------------------------------------------------------
info "Initializing color palette..."
# shellcheck source=scripts/lib/wallpaper.sh
. "$DOTFILES_DIR/scripts/lib/wallpaper.sh"
# Running the installer again keeps the wallpaper in use; the default is for a
# first install, or when that image is gone.
WALLPAPER=$(wallpaper_recorded)
if [ -n "$WALLPAPER" ]; then
    info "Keeping the current wallpaper: $WALLPAPER"
else
    WALLPAPER="$CONFIG_DIR/wallpapers/wall1.jpg"
fi
if [ ! -f "$WALLPAPER" ]; then
    WALLPAPER=$(find "$HOME/Pictures/Wallpapers" -type f \( -iname "*.jpg" -o -iname "*.png" \) 2>/dev/null | head -n 1)
fi
if [ -n "$WALLPAPER" ] && check_dependency "matugen" \
        && execute "$CONFIG_DIR/scripts/theming/generate-palette.sh" "$WALLPAPER"; then
    success "Palette initialized"
else
    warning "Could not generate a palette - change the wallpaper (Super+Ctrl+W) to retry"
fi

# Current-wallpaper state (cache-backed, symlinked from the repo), through the
# same helper wall.sh uses.
if [ -n "$WALLPAPER" ]; then
    if [ "$DRY_RUN" = false ]; then
        wallpaper_record "$WALLPAPER"
    else
        echo "[DRY RUN] record $WALLPAPER as the current wallpaper"
    fi
    success "Wallpaper state initialized"
fi

# Render every themed component's colors (cache-backed, reached from tracked
# configs by symlink or include). The driver globs for the per-component
# scripts, and each one produces its output even before palette generation, so
# no component needs a fallback here.
run_script "Some theme components failed" "$CONFIG_DIR/scripts/theming/apply-wal.sh"

# "Show in folder" everywhere goes through D-Bus; several file managers claim
# that service, so point it at the one in options/filemanager.
run_script "\"Show in folder\" not set up" "$CONFIG_DIR/scripts/settings/file-manager.sh"
# Register Strata as the portal file chooser, with GTK as the fallback.
run_script "File chooser not set up" "$CONFIG_DIR/scripts/settings/file-chooser.sh"

# Desktop entries with Terminal=true (nvim, yazi, btop) open through
# xdg-terminal-exec; point it at options/terminal.
run_script "Default terminal not set up" "$CONFIG_DIR/scripts/settings/terminal.sh"

# Spotify (if spotify-launcher is installed) starts through a wrapper that
# keeps SpotX applied across client updates; this points its desktop entry there.
run_script "Spotify desktop entry not set up" "$CONFIG_DIR/scripts/spotify/setup.sh"

# With Spicetify set up, select the palette-coloured theme and its live-recolour
# extension (Spicetify's own config is per-machine and untracked).
run_script "Spicetify theme not selected" "$CONFIG_DIR/scripts/spotify/spicetify-theme.sh"

# Waybar: what options/ says about the clock and the modules, and the native
# workspace module.
run_script "Could not render the Waybar clock format" "$CONFIG_DIR/scripts/waybar/clock-format.sh" --no-reload
run_script "Could not render the Waybar module modes" "$CONFIG_DIR/scripts/waybar/bar-modes.sh" --no-reload
run_script "The Waybar workspace module did not build" "$CONFIG_DIR/scripts/waybar/build-workspaces.sh"

# The login screen (SDDM only). It is tested first and SDDM keeps the old one
# when it does not load; removing it later is remembered.
run_script "The login screen was not installed, the one you had stays" "$CONFIG_DIR/sddm/setup-theme.sh" auto

# Seed the wallpaper settings (scripts/lib/wallpaper-ini.py)
if [ ! -f "$HOME/.cache/waypaper-config.ini" ]; then
    execute cp "$CONFIG_DIR/waypaper/config.ini.template" "$HOME/.cache/waypaper-config.ini"
fi

# ------------------------------------------------------------------
# Git hooks
# ------------------------------------------------------------------
# Tracked hooks live in scripts/hooks and are activated by pointing git at
# them, so they update with a pull instead of rotting in .git/hooks.
if [ -d "$CONFIG_DIR/.git" ]; then
    info "Activating tracked git hooks..."
    execute git -C "$CONFIG_DIR" config core.hooksPath scripts/hooks
    success "Pre-commit gate active (shellcheck + test suites)"
fi

# ------------------------------------------------------------------
# SSH agent
# ------------------------------------------------------------------
# Passphrase once per login: OpenSSH's socket-activated agent plus the tracked
# ssh/config, included from ~/.ssh/config. Not a prompt: ~/.ssh/config is
# backed up before it changes, like every config the deploy step replaces.
# This MUST stay after deploy_dotfiles: that refuses a $BACKUP_DIR which
# already exists, and this step creates $BACKUP_DIR/.ssh.
info "Setting up the SSH agent..."
ssh_setup_args=()
if [ "$DRY_RUN" = true ]; then
    ssh_setup_args+=(--dry-run)
fi
if [ "$NO_BACKUP" = true ]; then
    ssh_setup_args+=(--no-backup)
else
    ssh_setup_args+=(--backup-dir "$BACKUP_DIR")
fi
# A dry run previews from the clone, since nothing has been deployed yet.
ssh_setup_root="$CONFIG_DIR"
if [ "$DRY_RUN" = true ]; then
    ssh_setup_root="$DOTFILES_DIR"
fi
bash "$ssh_setup_root/scripts/ssh/setup.sh" "${ssh_setup_args[@]}" \
    || warning "SSH agent setup reported a problem (see above)"

# ------------------------------------------------------------------
# Final wiring
# ------------------------------------------------------------------
# Script modes need no fixing here: git tracks the executable bit, and the
# deployment copies preserve it.

# AI agent harness (Claude Code / Codex / Herdr) lives in its own repository.
# It installs the repo owner's personal agent instructions, skills and
# plugins, so it is opt-in (default No) and only offered when one of those
# tools is installed and the harness has been cloned.
if command -v claude >/dev/null 2>&1 || command -v codex >/dev/null 2>&1; then
    HARNESS_DIR="$HOME/Developer/agent-harness"
    if [ ! -x "$HARNESS_DIR/setup.sh" ]; then
        info "AI agent harness (optional): git clone https://github.com/pwnjack/agent-harness.git ~/Developer/agent-harness, then run its setup.sh"
    elif [ "$DRY_RUN" = true ]; then
        info "AI agent harness (opt-in) would do:"
        bash "$HARNESS_DIR/setup.sh" --dry-run || warning "Agent harness dry run reported a problem (see above)"
    else
        # Not confirm: --yes must not accept the owner's personal harness.
        REPLY=
        [ "$ASSUME_YES" = true ] || read -p "Install the AI agent harness (Claude Code/Codex skills, instructions, plugins)? (y/N) " -n 1 -r || true
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            bash "$HARNESS_DIR/setup.sh" || warning "Agent harness setup reported a problem (see above)"
        fi
    fi
fi

# iCloud calendar: never prompts. Enables the sync timer when an account is
# already stored; otherwise points at Settings > Calendar.
run_script "Calendar sync timer not enabled" "$CONFIG_DIR/scripts/calendar/setup.sh"

# API keys template
if [ ! -f "$CONFIG_DIR/.env" ] && [ -f "$CONFIG_DIR/.env.example" ]; then
    execute install -m 600 "$CONFIG_DIR/.env.example" "$CONFIG_DIR/.env"
    success "Created $CONFIG_DIR/.env from template (add your API keys there)"
fi

# It holds keys, so nobody else reads it; earlier installs created it world-readable.
if [ -f "$CONFIG_DIR/.env" ] && [ ! -L "$CONFIG_DIR/.env" ]; then
    execute chmod go-rwx "$CONFIG_DIR/.env"
fi

# Set fish as default shell
if check_dependency "fish"; then
    if [ "$SHELL" != "$(command -v fish)" ]; then
        if confirm "Set fish as default shell?"; then
            # chsh asks for the password; a wrong one is no reason to stop here.
            if execute chsh -s "$(command -v fish)"; then
                success "Fish set as default shell (logout to apply)"
            else
                warning "Default shell not changed; run: chsh -s $(command -v fish)"
            fi
        fi
    else
        success "Fish is already default shell"
    fi
fi

# Print summary
echo ""
echo -e "${GREEN}╔═══════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║                                                           ║${NC}"
echo -e "${GREEN}║   Installation Complete!                                  ║${NC}"
echo -e "${GREEN}║                                                           ║${NC}"
echo -e "${GREEN}╚═══════════════════════════════════════════════════════════╝${NC}"
echo ""
info "Next steps:"
echo "  1. Log out and log back in (or reboot)"
echo "  2. Select Hyprland from your login manager"
echo "  3. Press SUPER+ENTER to open terminal (ghostty)"
echo "  4. Press SUPER+CTRL+W to pick a wallpaper (colors follow automatically)"
echo ""
info "SUPER+H shows every key binding; docs/keybindings.md is the same list."
echo ""
if [ "$NO_BACKUP" = false ] && { [ "$DOTFILES_DIR" != "$CONFIG_DIR" ] || [ -d "$BACKUP_DIR" ]; }; then
    info "Backup location: $BACKUP_DIR"
fi
echo ""
success "Enjoy your new Hyprland setup!"
