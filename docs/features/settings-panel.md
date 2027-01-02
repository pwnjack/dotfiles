# Settings panel

`Super + I`, or the gear on the bar, opens one panel for the whole desktop:
looks, bar, displays, network, sound, power, default apps and more. Type to
search every setting and every page; `Return` opens the first page found.

![The settings panel on its Appearance page](../../screenshots/settings.webp)

- Appearance, Bar and Windows keep a small desktop on top. It shows what a
  slider does while you drag it, before anything is saved.
- Most changes apply at once. They stay on this machine: the panel never edits a
  file the repository tracks.
- Text fields apply with `Return` or their Apply button, sliders when you let go.
- A changed row shows a small arrow that puts its default back, wherever the
  desktop ships one.
- X11 apps changes at the next login. With SwayNC, changing the notification width
  clears the notification list.
- Fonts are picked from the ones installed, and times from a list.
- Removing something (a saved Wi-Fi network, a login app, the calendar account)
  asks for a second press.
- A new display layout has to be kept within 15 seconds, or it reverts, so a bad
  mode cannot leave you with a dark screen.
- `Esc`, a click outside or `Super + I` closes it. During a search the first
  `Esc` clears the search.

## Pages

| Page | Group | Sections |
| --- | --- | --- |
| Appearance | look | Wallpaper, Wallpaper folder, Palette, Themes (with Panel background), Fonts, Cursor, Desktop clock |
| Bar | look | Layout, Clock & workspaces, Modules (see [Bar](../internals/settings-panel.md#bar)) |
| Windows | look | Window style (rounding, border, gaps), Transparency & effects, Tiling, Focus, Advanced |
| Animations | look | Animations, Speed |
| Notifications | look | Style ([new ones or SwayNC](notifications.md#going-back-to-swaync)), Position, Timing, Size |
| Network | connectivity | Its own view: Wi-Fi, Wired, VPN (see [Network](../internals/settings-panel.md#network)) |
| Bluetooth | connectivity | Its own view: on and off, your devices, nearby ones (see [Bluetooth](../internals/settings-panel.md#bluetooth)) |
| Devices | connectivity | Its own view: wireless peripherals (see [Devices](../internals/settings-panel.md#devices)) |
| Displays | hardware | Arrangement, the display you picked on it, Gaming & video, Night light, Advanced (see [Displays](../internals/settings-panel.md#displays)) |
| Sound | hardware | Output, Input, then its own Names & visibility list (see [Sound](../internals/settings-panel.md#sound)) |
| Power | hardware | Power mode, Lock & sleep, Wake the screen |
| Keyboard & Mouse | input | Keyboard, Mouse, Touchpad, Pointer |
| Accessibility | input | Vision |
| Date & Region | system | Date & time, Language & formats (see [Date & Region](../internals/settings-panel.md#date--region)) |
| Calendar | system | Its own view (account, sync, calendars), then Events and New events (see [Calendar](../internals/settings-panel.md#calendar)) |
| Startup | system | At login, then the autostart lists (see [Startup](../internals/settings-panel.md#startup)) |
| Default Apps | system | Applications, File types, Launcher & updates |
| About this machine | system | Opened from the account card under the sidebar |

## Wallpaper and palette

Appearance shows your first ten wallpapers; click one to use it, or Browse… for
all of them in the [carousel](wallpaper-carousel.md). Under it, every palette
style shows the background, text and accent colours it would take from the
wallpaper. Point at one to see it on the small desktop, click to use it. The
panel itself changes colour with the rest.

## Solid or glass

Panel background, under Themes, sets one look for every panel: the search bar, the
settings panel, the cards that open from the bar, the AI sidebar and the rest.
Solid (the default) is nearly opaque. Glass lets the windows behind show through;
Hyprland blurs them, so keep Blur on in Windows. An open panel changes at once.

## Bluetooth

Turn Bluetooth on or off, connect, disconnect or forget your devices, and look for
new ones. Forgetting asks for a second press. A device that wants a code typed is
paired in the Bluetooth manager, which the page opens for you.

## Arranging displays

Displays draws your monitors as they stand on the desk. Drag one, or select it
and press an arrow key; an outline shows where it will snap. Apply moves it, and
you then have 15 seconds to keep it. Click a monitor to see its resolution,
scale and rotation below. One that is off waits in the corner of the map.

## Default apps

Each app is picked from the installed ones of its kind, with their icons. Choose
Other command… to type any other command.

## What lives elsewhere

- Output, input and volume per app: the [sound popover](sound.md)
- Running updates with a progress bar: the [update card](updates.md)
- Screenshot and recording options: the [capture bar](capture.md)
- Do not disturb: the [notification list](notifications.md)
- The list of shortcuts: the [overlay](keybinds-overlay.md)

[How it is built](../internals/settings-panel.md)
