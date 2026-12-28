# Hyprland dotfiles

A complete, ready-to-use Hyprland desktop for Arch Linux and CachyOS. Its
colours follow your wallpaper: change the wallpaper and the bar, launcher,
notifications, terminal, lock screen and apps all re-theme themselves.

![Arch](https://img.shields.io/badge/Arch_Linux-CachyOS-1793D1)
![Hyprland](https://img.shields.io/badge/Hyprland-0.55+-blue)
![License](https://img.shields.io/badge/License-GPL--3.0--or--later-blue)

## Install

On a fresh Arch Linux or CachyOS system, logged in as your normal user:

```bash
sudo pacman -S --needed git
git clone https://github.com/pwnjack/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

The installer asks before installing packages and backs up any file it
replaces; `./install.sh --dry-run` previews everything first. It also enables
an SSH agent, so your key's passphrase is asked once per login. CachyOS ships the
`paru` AUR helper it uses; on plain Arch, install `paru` or `yay` first.

When it finishes, log out and choose **Hyprland** at your login screen — or, if
you have no login manager, type `start-hyprland` in the console.

## First steps

| Keys | Does |
|---|---|
| `Super + Enter` | Terminal |
| `Super + Space` | App launcher |
| `Super + Ctrl + W` | Pick a wallpaper — colours follow |
| `Super + I` | Settings |
| `Super + H` | Every shortcut, searchable |

## Cards on the bar

Click one of these on the bar to open its card; a click outside closes it.

| Click | Card |
|---|---|
| Clock or next event | [Calendar](docs/calendar.md): your iCloud events by month, week or day; add, edit and delete them |
| Weather | [Weather](docs/internals/weather-card.md): the next 21 hours and up to seven days |
| Track title | [Media](docs/internals/media-card.md): album art, seek bar and playback controls, with a switch between players |
| Volume icon | [Sound](docs/internals/sound-popover.md): output and input devices, volume per app, and which output each app plays on |
| Pending updates | [Updates](docs/updates.md): what is waiting, and a button that installs repository and Flatpak updates |

Two need a one-time setup: the calendar an
[iCloud sign-in](docs/calendar.md#setup), and the update button
[permission to run](docs/updates.md#setting-it-up).

## Screenshots

Each wallpaper re-themes the whole desktop: bar, borders and terminals.

| | |
|---|---|
| ![Cosy retreat](screenshots/cosy-1.webp) | ![Cosy retreat, terminals](screenshots/cosy-2.webp) |
| ![Northern lights](screenshots/aurora-1.webp) | ![Northern lights, terminals](screenshots/aurora-2.webp) |
| ![Synthwave](screenshots/synthwave-1.webp) | ![Synthwave, terminals](screenshots/synthwave-2.webp) |
| ![Lakeside knight](screenshots/lake-1.webp) | ![Lakeside knight, terminals](screenshots/lake-2.webp) |

## More

- [Guide](docs/guide.md) — every feature, customisation, troubleshooting,
  maintenance, and links to a deep dive for each component
- [All keybindings](docs/keybindings.md)

## License

Copyright © 2026 pwnjack. Licensed under the GNU General Public License,
version 3 or any later version; see [LICENSE](LICENSE).
Vendored third-party files keep their own notices.
