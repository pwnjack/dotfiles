# Overview

What the desktop is made of, and how the repository is laid out.

## Core stack

| Component | Application |
|-----------|-------------|
| Window manager | Hyprland |
| Status bar | Waybar |
| Launcher | Quickshell search bar |
| Power menu | Quickshell |
| When Quickshell cannot start | Rofi, for the search bar and the power menu; SwayNC and mate-polkit, for notifications and the password prompt |
| Settings panel and overlays | Quickshell (started on demand, exit when closed; the search bar, the workspace overview and the notifications stay) |
| Terminal | Ghostty (`options/terminal`) |
| Notifications, password prompt | Quickshell, or SwayNC and mate-polkit (`options/quickshell-notifications`) |
| Lock screen | Hyprlock, or Quickshell with Hyprlock behind it (`options/quickshell-lock`) |
| File manager | Strata / Yazi (`options/filemanager`) |
| Browser | Zen Browser (`options/browser`) |
| Editor | Neovim (LazyVim) |
| Shell | Fish + Starship |
| Colours | matugen, derived from the wallpaper |
| Desktop clock | Quickshell (`options/desktop-clock`) |

Strata is the default file manager. `Super + E` follows `options/filemanager`,
and so does “Show in folder” when that file manager ships a D-Bus service
(see [default-apps.md](default-apps.md)).

## Structure

`CLAUDE.md` carries the detailed `hypr/config/` breakdown and the rules that
hold on every edit; the rest of this folder has the design
notes behind each piece. Files ending in `.in` are templates rendered into
`~/.cache/wal/`; what reads the result is a symlink to it — edit the template.

## Idle efficiency

The settings panel, wallpaper carousel, keybindings overlay, power menu, capture bar,
calendar card, media card, sound popover, update card, weather card and AI
sidebar are launched on demand and exit when closed (the sidebar once a reply
that is still arriving is saved), so none keeps a UI runtime resident. The search
bar and the [workspace overview](workspace-overview.md) are the exceptions: they
wait hidden in one shared process, which also shows the [volume](volume-display.md), because a cold start would lose typed letters in one and show
before the other moves ([more](search-bar.md#it-stays-running)). The
[notifications](notifications.md) and the password prompt are one more process
that stays, in place of SwayNC and mate-polkit. The desktop
clock's process runs only while the clock is on, and wakes once a minute. The workspace dots are a native
Waybar module that listens to Hyprland's event socket instead of polling.
The media module follows playerctl's change reports. Night-light, recording,
next-event and update modules refresh on a Waybar signal when something
changes; their intervals are safety fallbacks rather than the primary refresh
path. The GPU module makes one `nvidia-smi`
call per five-second poll, and none while the settings panel's Bar page hides
it.
