#!/bin/bash
#
# Run install.sh the way a new machine does, and check what it leaves behind.
#
# For a THROWAWAY Arch container only: it runs as root, creates a user with
# passwordless sudo and installs the full package list.
#
#   docker run --rm -v "$PWD:/src:ro" archlinux:latest \
#       bash /src/scripts/ci/clean-install.sh /src
#
# With CLEAN_INSTALL_AUR=1 (docker run -e) it installs paru first, so the AUR
# list is installed too. That compiles packages and takes much longer.
#
# Steps: preview on the untouched system (must write nothing), install over one
# existing config, check the result, install again (must change nothing).
# There is no Hyprland session or systemd user instance in here;
# what needs those is checked on a real desktop (./doctor.sh).
set -uo pipefail

src=${1:?usage: clean-install.sh <repo>}
aur=${CLEAN_INSTALL_AUR:-0}
user=dots
home=/home/$user
log=/tmp/clean-install
failed=0

if [ "$(id -u)" -ne 0 ] || { [ ! -e /.dockerenv ] && [ ! -e /run/.containerenv ] && [ -z "${CI:-}" ]; }; then
    echo "clean-install: only runs as root in a throwaway container" >&2
    exit 2
fi

step() { printf '\n=== %s\n' "$1"; }
ok() { printf 'ok: %s\n' "$1"; }
bad() { printf 'FAIL: %s\n' "$1"; failed=1; }
as_user() { runuser -l "$user" -c "$1"; }
# Every path, mode, link target and content hash under ~/.config, so a run that
# should change nothing can be compared.
fingerprint() {
    (cd "$home" && find .config -path .config/.git -prune -o -printf '%p %y %m %l\n' | LC_ALL=C sort
        find .config -path .config/.git -prune -o -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum)
}

mkdir -p "$log"

step "Base system"
# What a user has before cloning: sudo and git. Nothing else is added, so a
# dependency install.sh forgets to declare shows up as a failure here.
pacman -Syu --noconfirm --needed git sudo >"$log/base" 2>&1 || { tail -n 30 "$log/base"; exit 1; }
useradd -m "$user"
printf '%s ALL=(ALL) NOPASSWD: ALL\n' "$user" >/etc/sudoers.d/clean-install
git config --global --add safe.directory "$src"
git config --global --add safe.directory "$src/.git"
git clone -q --no-hardlinks "$src" "$home/dotfiles" || exit 1
chown -R "$user:$user" "$home/dotfiles"
if [ "$aur" = 1 ]; then
    pacman -S --noconfirm --needed base-devel >"$log/aur" 2>&1 \
        && as_user 'git clone -q https://aur.archlinux.org/paru-bin.git && cd paru-bin && makepkg -si --noconfirm' >>"$log/aur" 2>&1 \
        && as_user 'paru --version' \
        || { tail -n 30 "$log/aur"; echo "clean-install: could not install paru" >&2; exit 1; }
fi
# And a pacman that has never synced, which the installer has to notice.
rm -f /var/lib/pacman/sync/*
# A config that is already there has to end up in the backup.
as_user 'mkdir -p ~/.config/fish && echo "# mine" > ~/.config/fish/config.fish'

step "Preview"
before=$(cd "$home" && find . | LC_ALL=C sort)
if as_user 'bash ~/dotfiles/install.sh --dry-run --yes' >"$log/dry" 2>&1 </dev/null; then
    ok "--dry-run succeeds"
else
    tail -n 30 "$log/dry"; bad "--dry-run exits non-zero"
fi
if [ "$before" = "$(cd "$home" && find . | LC_ALL=C sort)" ]; then
    ok "--dry-run writes nothing in the home directory"
else
    diff <(echo "$before") <(cd "$home" && find . | LC_ALL=C sort); bad "--dry-run wrote files"
fi

step "Install"
if as_user 'bash ~/dotfiles/install.sh --yes' 2>&1 </dev/null | tee "$log/install"; then
    ok "install.sh succeeds"
else
    bad "install.sh exits non-zero"
    exit 1
fi

step "Result"
# Every warning is a defect unless this container is the reason for it: the
# user has no password for chsh and, without CLEAN_INSTALL_AUR, no AUR helper.
expected='no package database yet|Missing (AUR )?packages:|Default shell not changed'
[ "$aur" = 1 ] || expected+='|No AUR helper found'
if grep '⚠' "$log/install" | grep -vE "$expected"; then
    bad "install.sh printed the warnings above"
else
    ok "no unexpected warnings"
fi
missing=$(sed -n '/^PACKAGES=(/,/^)/p' "$src/install.sh" | sed 's/#.*//' | grep -o '"[^"]*"' | tr -d '"' | xargs pacman -T)
if [ -z "$missing" ]; then
    ok "every entry of PACKAGES is installed"
else
    echo "$missing"; bad "packages above are not in the Arch repositories"
fi
if [ "$(stat -c %a "$home/.config/.env")" = 600 ]; then
    ok "the API keys file is private"
else
    bad "the API keys file (.env) is readable by others"
fi
# Hyprland refuses to parse without a runtime directory.
if as_user 'mkdir -m 700 -p /tmp/run && XDG_RUNTIME_DIR=/tmp/run Hyprland --verify-config' >"$log/hyprland" 2>&1; then
    ok "Hyprland accepts the installed config"
else
    tail -n 40 "$log/hyprland"; bad "Hyprland rejects the installed config"
fi
dangling=$(find "$home/.config" -xtype l)
if [ -z "$dangling" ]; then
    ok "no dangling symlinks in ~/.config"
else
    echo "$dangling"; bad "dangling symlinks"
fi
if grep -qx '# mine' "$home"/.config-backup-*/fish/config.fish; then
    ok "the existing config is in the backup"
else
    bad "the existing config was not backed up"
fi
# The doctor reads its targets from git, so ~/.config becomes a checkout the way
# docs/install.md describes.
as_user 'cd ~/.config && git init -q -b main && git fetch -q --update-shallow ~/dotfiles HEAD && git reset -q FETCH_HEAD && git restore .github'
if as_user 'bash ~/.config/doctor.sh' >"$log/doctor" 2>&1; then
    cat "$log/doctor"; ok "the doctor reports no ERROR"
else
    cat "$log/doctor"; bad "the doctor reports an ERROR"
fi
changed=$(as_user 'git -C ~/.config status --porcelain')
if [ -z "$changed" ]; then
    ok "the installed tree matches the repo"
else
    echo "$changed"; bad "installing changed the tracked files above"
fi

step "Second install"
# Someone who has since picked another wallpaper keeps it, and its colours.
picked=$home/Pictures/Wallpapers/wall2.jpg
colors=$home/.cache/wal/colors
default_colors=$(sha256sum <"$colors")
as_user "~/.config/scripts/theming/generate-palette.sh '$picked' && ~/.config/scripts/theming/apply-wal.sh \
    && . ~/.config/scripts/lib/wallpaper.sh && wallpaper_record '$picked'" >"$log/pick" 2>&1 \
    || { cat "$log/pick"; bad "could not switch to another wallpaper"; }
picked_colors=$(sha256sum <"$colors")
[ "$picked_colors" != "$default_colors" ] || bad "both wallpapers give the same palette, so the check below proves nothing"
fingerprint >"$log/first"
if as_user 'bash ~/dotfiles/install.sh --yes --no-backup' >"$log/again" 2>&1 </dev/null; then
    ok "a second run succeeds"
else
    tail -n 30 "$log/again"; bad "a second run exits non-zero"
fi
fingerprint >"$log/second"
if diff "$log/first" "$log/second"; then
    ok "a second run changes nothing in ~/.config"
else
    bad "a second run changed the files above"
fi
if [ "$(readlink "$home/.cache/current_wallpaper")" = "$picked" ] && [ "$(sha256sum <"$colors")" = "$picked_colors" ]; then
    ok "a second run keeps the wallpaper and its colours"
else
    bad "a second run replaced the wallpaper or its colours"
fi

exit "$failed"
