# Hyprland dotfiles

A complete, ready-to-use Hyprland desktop for Arch Linux and CachyOS. Its
colours follow your wallpaper: change the wallpaper and the bar, launcher,
notifications, terminal, lock screen and apps all re-theme themselves.

![Arch](https://img.shields.io/badge/Arch_Linux-CachyOS-1793D1)
![Hyprland](https://img.shields.io/badge/Hyprland-0.55+-blue)
![License](https://img.shields.io/badge/License-GPL--3.0--or--later-blue)

## Highlights

- **[Automatic theming](docs/features/theming.md).** One palette, drawn from
  the wallpaper, colours the whole desktop, down to Neovim, Discord, Spotify
  and the browser.
- **[One search bar](docs/features/search.md).** Apps, open windows, files, the
  clipboard, emoji, sums and every shortcut, from `Super + Space`.
- **[Workspace overview](docs/features/overview.md).** Hold `Super + Tab` to see every
  window, find one by typing, and drag it to another workspace.
- **A bar that opens up.** Click it for the
  [calendar](docs/features/calendar.md), [weather](docs/features/weather.md),
  [media](docs/features/media.md), [sound](docs/features/sound.md)
  and [updates](docs/features/updates.md) cards.
- **[Notifications](docs/features/notifications.md).** Popups, a grouped list and the
  password prompt, in the same style as everything else.
- **[Settings panel](docs/features/settings-panel.md).** Displays, network, sound, looks
  and default apps in one searchable place, with no config files to edit.
- **[Shortcuts overlay](docs/features/keybinds-overlay.md).** Every keybinding on one
  screen; type to filter.
- **[Wallpaper carousel](docs/features/wallpaper-carousel.md).** Browse full-screen,
  press Enter, and the colours follow.
- **[Lock and login screens](docs/features/lock-login.md).** Drawn alike, in
  your colours, with an on-screen keyboard; the desktop clock grows into theirs.
- **[AI sidebar](docs/features/ai-sidebar.md).** Chat with the model you choose,
  from a provider you have a key for or on your own computer.
- **[Capture bar](docs/features/capture.md).** Screenshots, screen recording, and copying
  text or QR codes straight off the screen.
- **[Checks itself](docs/maintenance.md).** `./doctor.sh` finds what is
  broken on the live desktop, and the test suites run on every pull request.

## Screenshots

Each wallpaper re-themes the whole desktop: bar, borders and terminals.

| | |
|---|---|
| ![Cosy retreat](screenshots/cosy-1.webp) | ![Cosy retreat, terminals](screenshots/cosy-2.webp) |
| ![Northern lights](screenshots/aurora-1.webp) | ![Northern lights, terminals](screenshots/aurora-2.webp) |
| ![Synthwave](screenshots/synthwave-1.webp) | ![Synthwave, terminals](screenshots/synthwave-2.webp) |
| ![Lakeside knight](screenshots/lake-1.webp) | ![Lakeside knight, terminals](screenshots/lake-2.webp) |

The desktop itself, with the bar and the desktop clock:

![Desktop](screenshots/desktop.webp)

What opens on top of it: the search bar, the settings panel, notifications, the
bar's cards, the shortcuts overlay, the workspace overview, the AI sidebar, the
wallpaper carousel and the lock screen. The [feature pages](docs/README.md)
show the rest.

![Search bar](screenshots/search.webp)

| | |
|---|---|
| ![Settings panel](screenshots/settings.webp) | ![Notifications](screenshots/notifications.webp) |
| ![Calendar card under the bar](screenshots/calendar.webp) | ![Shortcuts overlay](screenshots/shortcuts.webp) |
| ![Media card under the bar](screenshots/media.webp) | ![Weather card under the bar](screenshots/weather.webp) |
| ![Workspace overview](screenshots/overview.webp) | ![AI sidebar](screenshots/ai-sidebar.webp) |
| ![Wallpaper carousel](screenshots/carousel.webp) | ![Lock screen](screenshots/lock.webp) |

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
| `Super + Space` | Search apps, files, windows, clipboard, and do sums |
| `Super + Ctrl + W` | Pick a wallpaper — colours follow |
| `Super + I` | Settings |
| `Super + H` | Every shortcut, searchable |

## Documentation

Everything else is in **[docs/](docs/README.md)**: each feature in detail,
customisation, maintenance and troubleshooting.

## License

Copyright © 2026 pwnjack. Licensed under the GNU General Public License,
version 3 or any later version; see [LICENSE](LICENSE).
Vendored third-party files keep their own notices.
