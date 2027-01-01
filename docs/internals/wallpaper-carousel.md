# Wallpaper carousel

`quickshell/wallpaper-carousel/shell.qml` is a separate on-demand Quickshell
application, opened by `scripts/hyprland/wallpaper-carousel.sh` (Super+Ctrl+W).
How to use it: [wallpaper-carousel.md](../features/wallpaper-carousel.md).

- `carousel-apply.sh` is the apply path: it runs `wall.sh` synchronously exactly once, behind a nonblocking submission lock separate from `wall.sh`'s theme lock. It is the only way a wallpaper is put up after login: the carousel, the settings panel, Super+Shift+W and the random wallpaper at login all run it. [Integration](#integration).
- `scripts/lib/wallpaper-ini.py` is the only writer of `waypaper/config.ini`, the folder and the saved wallpaper. [The settings file](#the-settings-file).

## Behaviour

Escape also works with no search results or an empty folder. Once an application
has been submitted, closing the overlay releases focus while the operation
finishes. The button stays disabled during submission and unreadable previews
cannot be confirmed. Application/theme failures use the existing desktop
notifications and a visible retry message; there is no premature success toast.

The backdrop uses native Hyprland blur with a 24% palette tint, keeping the
desktop live and visible behind the cards. Shared blur settings in `decor.lua`
use size 4 and 2 passes; this lighter blur also applies to other blurred panels.
Images keep their natural proportions inside the skewed card edges.

`install.sh` declares `quickshell`;
its package supplies the required Qt runtime dependencies. No DMS or Noctalia is
needed. The implementation is independent: the visual reference was
[motor-dev/wallpaperCarousel](https://github.com/motor-dev/wallpaperCarousel),
but no upstream code was copied because reuse permission was not established.

## Integration

- `scripts/hyprland/wallpaper-carousel.sh` locks startup/toggle requests and
  addresses only this configuration's Quickshell IPC. Quickshell's
  `--no-duplicate` is an additional safeguard. The process starts on demand and
  exits when the carousel closes, so it consumes no RAM between uses. No login
  autostart is configured.
- `scripts/hyprland/carousel-state.sh` reads `waypaper/config.ini` on every open,
  including folders, recursion, hidden files, GIF filtering, and name/date sort.
  It queries awww for the visible image, falling back to the saved choice.
  It respects the live `animations:enabled` setting, including Hyprland's
  boolean JSON field. The palette reaches QML at launch through
  `qs_theme CAROUSEL`, as for the other on-demand surfaces.
- QML calls `carousel-apply.sh` with an argument array. The helper checks the file
  and holds a separate nonblocking submission lock. It runs
  `awww img` with the fill and transition from the settings file, verifies the
  image on every reported output, saves the choice for the next login, then
  runs `wall.sh` synchronously once.
- `carousel-apply.sh --random` takes any picture `carousel-state.sh` lists but
  the one showing. It waits for the submission lock instead of refusing, and
  lets it go before `wall.sh`, so quick presses each change the picture and
  `wall.sh` settles on the newest.
- The submission lock protects submissions only. An `awww img` from elsewhere
  can supersede one;
  `wall.sh` continues to read the latest awww state after taking its theme lock.
- Image delegates exist only around the viewport, with one card-width of extra
  buffer. Decoding is asynchronous and limited to at most 1280×1440 requested
  pixels, adjusted for display scale. Qt's shared image cache is disabled for
  these previews. Closing exits the process and releases its Qt/GPU allocations.

Logs and locks live under `${XDG_CACHE_HOME:-~/.cache}/wallpaper-carousel/`.
Quickshell also maintains its own runtime logs and normal Qt caches. No previews
or selections are written to tracked files.

## The settings file

`waypaper/config.ini` is a tracked symlink to `~/.cache/waypaper-config.ini`,
seeded from `waypaper/config.ini.template`. It is named for Waypaper, which
owned it until the package was dropped. The name and the keys stayed, so a
machine keeps its folder and wallpaper through the update, and a version that
still runs Waypaper finds its own file. `carousel-state.sh`, `wall.sh` and
`restore-wallpaper.sh` read it. `wallpaper-ini.py` replaces one value and keeps
every other line; the panel's Wallpaper folder row writes through it.

```bash
# Open or toggle closed / inspect / close this instance
scripts/hyprland/wallpaper-carousel.sh
qs -p ~/.config/quickshell/wallpaper-carousel/shell.qml ipc call carousel status
qs -p ~/.config/quickshell/wallpaper-carousel/shell.qml ipc call carousel close
qs -p ~/.config/quickshell/wallpaper-carousel/shell.qml log -t 50
```

## Verification

Warm opens were barely faster than cold ones, which was not worth holding a few
hundred MiB while idle, so closing exits the process and leaves no carousel RSS.
Synthetic `wtype` modifier injection does not trigger the global Super+Ctrl+W
shortcut, so that check needs a real keypress. `./test.sh` runs both carousel
suites, `scripts/hyprland/test-carousel.sh` and
`quickshell/wallpaper-carousel/test/run-tests.sh`.

## Limits

- Multi-monitor focus placement and fractional display scaling were not tested
  on physical hardware; only one monitor at scale 1 was available. Apply-to-all
  arguments and two-output verification are covered by fixtures.
- Names with line breaks are rejected before submission, because `awww query`
  and the settings file are line-oriented. Spaces, quotes, `%`, Unicode, and
  shell metacharacters stay arguments.
- Image formats depend on installed Qt decoders; unsupported/corrupt files show
  an unavailable preview. GIF previews display a still frame.
