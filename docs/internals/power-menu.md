# Power menu

How to use it: [power-menu.md](../features/power-menu.md).

| Piece | Job |
|---|---|
| `scripts/hyprland/power-menu.sh` | Toggles the menu, `logout` opens it on that question; opens `rofi/powermenu.sh` when Quickshell cannot |
| `quickshell/power-menu/model.mjs` | Decides everything: the choices, the question, what a key or click does |
| `quickshell/power-menu/PowerMenu.qml`, `Tile.qml` | Draw it and report keys and clicks |
| `scripts/hyprland/session.sh` | The only thing that locks, sleeps, logs out, restarts or shuts down for either menu |

- **Nothing stays running.** Like the other overlays it starts on demand and its
  process exits on close.
- **Asking** is the menu's job and never `session.sh`'s, so call that only after
  a yes.
- A question starts on Cancel, a held `Enter` counts once, and clicks are ignored
  for half a second after the question appears: a double click would otherwise
  answer it.
- Cancel and `Esc` lead back to the choices only when the question came from them.
  Opened on a question (`Super+Shift+Q`), the menu closes.
- The tiles do not follow a pointer that is not moving, since the menu may open
  under one.
- The action runs detached and the menu closes at once, without an animation
  (`noanim-power-menu` in `rules.lua`): the lock screen starts from a picture of
  the desktop.
- The glyphs are the lock screen's, `quickshell/greet/icons.mjs`.

## Checks

- `bash quickshell/power-menu/test/run-tests.sh` (model and offscreen view)
- `bash scripts/hyprland/test-power-menu.sh` (launcher, fallback, `session.sh`)
