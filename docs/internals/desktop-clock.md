# Desktop clock

The time in large bold type with the date beneath it, at the bottom right of the wallpaper, in the palette foreground at 0.8 opacity.

- `quickshell/desktop-clock/shell.qml` is a small process of its own on the `bottom` layer: over the wallpaper, under every window, with an empty input region so clicks reach what is behind it. It wakes once a minute. The processor draws it (`QT_QUICK_BACKEND=software`): a graphics context took about 120 MB more for two lines of text. `MALLOC_CONF` keeps the rest small, as for the [search bar](search-bar.md#it-stays-running).
- `scripts/desktop-clock/desktop-clock.sh` is the only thing that starts or stops it: `start` at login (from `startup.sh`), `apply` after the panel changed the switch, `hide` and `show` while the lock screen draws the clock itself. It does nothing without Quickshell.
- It follows its files by itself, so a changed font, format, monitor or palette needs no restart: `options/desktop-clock-font`, `options/clock` (`12h`, else 24 h), `options/mainmonitor` (a connector; empty or unplugged means Hyprland's monitor 0) and `~/.cache/wal/search.json` for the colour.

## Shared with the lock screen

The clock of the [lock screen](lock-login.md) starts from this one and lands on it. Both draw `quickshell/greet/Clock.qml`, at `Style.text.desktop`, at the place `SPOT` in `quickshell/greet/model.mjs` gives (120 px from the right, clear of the bar, whichever edge it has). Change either there, never in one of the two.

## Traps

- **A missing option is its tracked default.** At the first login `overlay.sh sync` renders `options/` in the background, possibly after `startup.sh` has run the owner script, so the script reads `defaults/options/desktop-clock` when the live file is absent.
- **It must not hold what it was given.** The clock outlives the script, so it is started without the caller's pipes (the settings panel waits for them to close) and without the script's lock.
- **It was an eww widget until January 2027.** The script stops one that is still running from before the update.

`scripts/desktop-clock/test-desktop-clock.sh` runs the script against a stub `qs`.
