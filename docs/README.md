# Documentation

New here? Install from the [main README](../README.md#install), then press
`Super + H` on the desktop for every shortcut.

## Using the desktop

- [Guide](guide.md): everyday use,
  [configuration](guide.md#configuration),
  [maintenance](guide.md#maintenance),
  [installation details](guide.md#installation-details) and
  [troubleshooting](guide.md#troubleshooting)
- [Keybindings](keybindings.md): every shortcut, by section

## Features

| Feature | Open it with |
|---|---|
| [Settings panel](settings-panel.md) | `Super + I` |
| [Keybindings overlay](keybinds-overlay.md) | `Super + H` |
| [Wallpaper carousel](wallpaper-carousel.md) | `Super + Ctrl + W` |
| [Capture bar](capture.md): screenshots, text and recording | `Super + Shift + S` |
| [Calendar](calendar.md): iCloud events | The bar's clock or next event |
| [Weather card](internals/weather-card.md) | The bar's weather |
| [Media card](internals/media-card.md) | The bar's track title |
| [Sound popover](internals/sound-popover.md) | The bar's volume icon |
| [Update card](updates.md) | The bar's pending updates |
| [Night light](internals/night-light.md) | `Super + Shift + D` |
| [Desktop clock](internals/desktop-clock.md) | On the wallpaper; set on the panel's Appearance page |
| [Spotify](spotify.md): ad-blocking and the wallpaper theme | |
| [Virtual surround](virtual-surround.md): 7.1 for headphones | |
| [Login screen](../sddm/README.md): follows the wallpaper | |
| [WoW / Battle.net](gaming-wow.md): gaming setup notes | |

## How it is built

Design notes, rules and traps, for changing the code rather than using it.
`CLAUDE.md` has the short version of the rules.

**Across the desktop**

- [Theming](internals/theming.md): from wallpaper to every component's colours
- [Machine state](internals/state.md): tracked defaults and per-machine overrides
- [Options](internals/options.md): the preference files
- [Default applications](internals/default-apps.md)
- [Scripts](internals/scripts.md): what each directory holds
- [Conventions](internals/conventions.md) and the [doctor](internals/doctor.md)

**Per component**

- [Settings panel](internals/settings-panel.md)
- [Keybindings overlay](internals/keybinds-overlay.md)
- [Wallpaper carousel](internals/wallpaper-carousel.md)
- [Capture bar](internals/capture-bar.md)
- [Calendar](internals/calendar.md)
- [Update card](internals/update-card.md) and the window every bar card shares
- Workspace dots: [the native module](workspaces-native.md) and
  [its rules](internals/workspaces.md)
- [Spotify](internals/spotify.md)
- [SDDM](internals/sddm.md)
- [SSH agent](internals/ssh-agent.md)
