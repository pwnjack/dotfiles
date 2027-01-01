# Volume display

What it does: [sound.md](../features/sound.md).

| Piece | Job |
|---|---|
| `quickshell/volume/model.mjs` | Decides everything: what counts as a change, the glyph and the words |
| `quickshell/volume/VolumeRoot.qml` | Follows PipeWire and owns the window; loaded by `quickshell/resident/shell.qml` |
| `quickshell/volume/Pill.qml` | Draws it |

- **It follows PipeWire, not the keys.** The media keys stay plain `wpctl` binds
  that work without Quickshell, a held key starts nothing extra, and the bar's
  scroll or a headset's own buttons show it too. The price: a key that changes
  nothing, such as volume up at 100 %, shows nothing.
- **It lives in the [search bar's process](search-bar.md#it-stays-running)**,
  which restarts itself 20 s after use. The restart waits for a visible pill.
  A change during it is not shown, nor in the half second after it.
- **Only the two default devices are tracked.** A device that just became the
  default gets its remembered volume back a moment later, so changes in the
  first `SETTLE` ms are ignored.
- **The microphone shows only its switch.** Calls move its level by themselves.
- **The sound popover** is noticed through Hyprland's `openlayer` and
  `closelayer` events for its namespace.
- The window takes no clicks and no keys, and exists only while the pill shows.

## Checks

- `bash quickshell/volume/test/run-tests.sh` (model and offscreen view)
- `qs -p ~/.config/quickshell/resident/shell.qml ipc call volume status`
