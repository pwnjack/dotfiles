# Search bar

How to use it: [search.md](../features/search.md).

| Piece | Job |
|---|---|
| `scripts/hyprland/search-bar.sh [section]` | Toggles the bar; has `resident.sh` start it when it is not running; falls back to Rofi |
| `scripts/hyprland/resident.sh` | Starts and renews `quickshell/resident`, the hidden process of this bar and the overview |
| `quickshell/search/SearchRoot.qml` | Asks the sources, runs the chosen row, owns the window |
| `quickshell/search/model.mjs` | Decides everything: matching, ranking, groups, what is a sum |
| `quickshell/search/SearchView.qml`, `ResultRow.qml` | Draw it and report keys and clicks |
| `scripts/search/search.sh` | The only thing that runs fd, qalc, cliphist, `wl-copy` and the browser for it |

## It stays running

Every other Quickshell surface here starts on demand and exits on close, except
the [workspace overview](workspace-overview.md). This one does not, because
people type straight after the shortcut. A cold start
took about 220 ms before the bar could take a key (measured with software
rendering), and until then letters and `Enter` go to the window underneath,
which may be a terminal. Rofi opens fast enough, but it cannot show results from
several sources that answer at different speeds, nor a preview beside its list.

Staying warm shortens that gap, it does not remove it: a new window cannot take
keys before its first frame. Typing without a pause across the shortcut lost
about 70 ms of letters to the window underneath, and 140 to 180 ms on the first
opening after login (same software rendering). Measure that again before adding
anything to the first frame.

So `autostart.lua` starts it with `resident.sh`: no window, no timers, and no
processor time while hidden (0 ticks over 5 s). The window exists only while the
bar is open, and closing drops the query, the results and the clipboard text.
The cost is memory: about 50 MB for this bar and the
[workspace overview](workspace-overview.md) together. It was 117 MB until
`resident.sh` set `MALLOC_CONF` (`qs_lean` in `scripts/lib/qs-launch.sh`): Arch
gives every program 2 MB memory pages, and Quickshell's allocator, jemalloc,
left most of each one empty. A test outside Arch may not show this, since the
kernel there often has `/sys/kernel/mm/transparent_hugepage/enabled` on
`madvise`. `SearchRoot.qml` starts programs without the variable.

Most of a hidden one is Quickshell itself, so both live in one process,
`quickshell/resident`, with the [volume display](volume-display.md) beside them:
apart they took more. An opening leaves memory behind that Qt does not give back
(11 MB with software rendering; 80 MB or more with a graphics context, measured
before `MALLOC_CONF`), so 20 s after the last window closed the process asks
`resident.sh renew` for a fresh one. That takes a quarter of a second of
processor time; a press meanwhile waits for the new one. A press
is one IPC call, made before the launcher loads anything else. A bar that
crashed or was never started is started by the next press, so nothing
supervises it.

Being resident, it watches what the cards read at start:
`~/.cache/wal/search.json` (rendered by `quickshell/apply_wal_colors.sh`),
`options/font`, `keybinds.lua`, the settings catalog and the desktop entries.

## Sources

- **Apps**: Quickshell's `DesktopEntries`. It leaves `Terminal=true` to the
  caller, so those run through `xdg-terminal-exec`.
- **Windows**: `hyprctl clients -j` on each open, latest focus first and the
  current window last. An address that is not `0x` and hex digits is dropped,
  since it ends up in a Lua expression.
- **Actions**: `keybinds-sheet.sh --json`, whose `run` field is the bind's own
  dispatcher, so a new bind is an action with no edit here. The parser leaves
  `run` out for binds that need their key: mouse drags, directions, workspaces,
  Lua variables, and `hl.dsp.exit()`, which would end the session with no
  question (no bind runs it directly today). Dispatch waits 90 ms after closing: a window action needs the focus
  back, and a screenshot needs the bar gone (`noanim-search-bar` in `rules.lua`).
- **Settings**: the panel's `catalog.json`; a row opens its page.
- **Files**: `fd`, 90 ms after typing stops, over `~` and `~/.config`. The second
  root is explicit because fd skips hidden folders; the repo's whitelist
  `.gitignore` then keeps app state out. The search stops at 4000 matches.
- **Clipboard**: `cliphist list` on open. Entries reach the helper on stdin,
  never in argv. An image preview is decoded to one private file in
  `$XDG_RUNTIME_DIR`, removed on close.
- **Emoji**: `quickshell/search/emoji.txt`, our copy of the table from
  [rofi-emoji](https://github.com/Mange/rofi-emoji) (MIT, `emoji.LICENSE`), less
  the skin tones and repeats `emojiRows()` skips anyway: a quarter of the size,
  read in half the time. To renew it, with that package installed, keep the first
  line and replace the rest with
  `awk -F'\t' '$4 != "" && $4 !~ /skin tone/ && !seen[$4]++' /usr/share/rofi-emoji/all_emojis.txt`.
- **Sums**: `qalc`, only for text `isSum()` accepts, because qalc finds a
  meaning in almost anything ("10 things to do" is a length times a mass).
  `sumText()` rewrites `% of`, which qalc reads as a remainder, and decimal
  commas. "to -mi" asks for miles alone rather than miles, yards and feet.
  A sum naming a currency runs `qalc -e` at most once a day.

## Rules that keep Enter safe

- Until the selection is moved it stays on the best match; after that it follows
  its row through refreshes.
- Files and sums arrive late. Files are listed under good matches and above weak
  ones, and `Enter` waits for the answer when it could still change the top row.
- The list moving under a still pointer does not change the selection.
- `~/.local/state/search-bar/usage.json` counts opened apps, actions and settings
  (never queries, files or clipboard entries). It settles ties: at most 20 points
  of 100, fading over three months.

## Traps

- QML's JavaScript engine is not Node's: its `sort` is not stable and
  `Object.fromEntries` throws. `tst_Search.qml` runs the whole model there too.
- `SearchView` sets `focus: true` itself; without it the `Loader` holds the focus
  and typing goes nowhere, while everything looks right.

## Checks

- `bash quickshell/search/test/run-tests.sh`, `bash scripts/search/test-search.sh`,
  `bash scripts/hyprland/test-resident.sh`
- `qs -p ~/.config/quickshell/resident/shell.qml ipc call search status`: counts per
  source and `readyMs`, the time from the call to the first frame. It never
  prints what is typed or copied.
