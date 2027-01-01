# Documentation

New here? Install from the [main README](../README.md#install), then press
`Super + H` on the desktop for every shortcut.

- [Install](install.md): what the installer does, manual steps, backup and restore
- [Customise](customise.md): defaults, startup apps, window rules, API keys
- [Maintenance](maintenance.md): checking the setup, tests, troubleshooting
- [Keybindings](keybindings.md): every shortcut, by section

## Features

What each one does and how to use it.

| Feature | Open it with |
|---|---|
| [Search bar](features/search.md) | `Super + Space` |
| [Workspace overview](features/overview.md) | Hold `Super + Tab` |
| [Automatic theming](features/theming.md) | Change the wallpaper |
| [Wallpaper carousel](features/wallpaper-carousel.md) | `Super + Ctrl + W` |
| [Settings panel](features/settings-panel.md) | `Super + I` |
| [Shortcuts overlay](features/keybinds-overlay.md) | `Super + H` |
| [Capture bar](features/capture.md) | `Super + Shift + S` |
| [AI sidebar](features/ai-sidebar.md) | `Super + A` |
| [Calendar](features/calendar.md) | The bar's clock or next event |
| [Weather](features/weather.md) | The bar's weather |
| [Media](features/media.md) | The bar's track title |
| [Notifications and the password prompt](features/notifications.md) | `Super + Shift + N` |
| [Sound](features/sound.md) | The bar's volume icon |
| [Updates](features/updates.md) | The bar's update count |
| [Night light](features/night-light.md) | `Super + Shift + D` |
| [Desktop clock](features/desktop-clock.md) | On the wallpaper by default |
| [Desktop basics](features/desktop-basics.md) | Colour picker, idle lock |
| [Spotify](features/spotify.md) | Ad-blocking and the wallpaper theme |
| [Virtual surround](features/virtual-surround.md) | 7.1 for headphones |
| [Power menu](features/power-menu.md) | `Super + Shift + L` |
| [Lock and login screens](features/lock-login.md) | `Super + L` |
| [Login wallpaper sync](../sddm/README.md) | Follows the wallpaper |

## How it is built

Design notes, rules and traps, for changing the code rather than using it.
`CLAUDE.md` has the short version of the rules.

**Across the desktop:** [overview](internals/overview.md) ·
[theming](internals/theming.md) · [shared style](internals/style.md) ·
[machine state](internals/state.md) ·
[options](internals/options.md) ·
[default applications](internals/default-apps.md) ·
[scripts](internals/scripts.md) · [conventions](internals/conventions.md) ·
[doctor](internals/doctor.md)

**The bar and its cards:** [workspaces](internals/workspaces.md) ·
[calendar](internals/calendar.md) · [weather](internals/weather-card.md) ·
[media](internals/media-card.md) · [sound](internals/sound-popover.md) ·
[volume display](internals/volume-display.md) ·
[updates, and the window every card shares](internals/update-card.md)

**Other components:** [settings panel](internals/settings-panel.md) ·
[shortcuts overlay](internals/keybinds-overlay.md) ·
[search bar](internals/search-bar.md) ·
[workspace overview](internals/workspace-overview.md) ·
[wallpaper carousel](internals/wallpaper-carousel.md) ·
[capture bar](internals/capture-bar.md) ·
[AI sidebar](internals/ai-chat.md) ·
[night light](internals/night-light.md) ·
[desktop clock](internals/desktop-clock.md) ·
[lock and login](internals/lock-login.md) ·
[power menu](internals/power-menu.md) ·
[notifications](internals/notifications.md) ·
[Spotify](internals/spotify.md) · [SDDM](internals/sddm.md) ·
[SSH agent](internals/ssh-agent.md) ·
[WoW / Battle.net](internals/gaming-wow.md)
