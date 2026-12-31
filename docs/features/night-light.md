# Night light

The **night-light module** reflects the temperature `hyprsunset` has actually
applied. Left-click (or `Super + Shift + D`) switches between warm and neutral
as a manual override — both are overrides, and the daemon reclaims either at
the next scheduled boundary. Right-click (or `Super + Ctrl + D`) hands control
back to the schedule in `hypr/hyprsunset.conf` (rendered from
`defaults/hypr/hyprsunset.conf`) immediately.

The times and temperatures are on the settings panel's Displays page.

[How it is built](../internals/night-light.md)
