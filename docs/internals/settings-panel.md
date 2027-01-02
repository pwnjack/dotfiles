# Settings panel

`CLAUDE.md` keeps the rules that must hold on every edit; this file has the reasoning and the traps. How to use it: [settings-panel.md](../features/settings-panel.md).

`quickshell/settings-panel/shell.qml` starts on demand through `scripts/hyprland/settings-panel.sh` (Super+I and Waybar) and exits once pending saves finish. There is no login autostart, and nothing runs while it is closed.
`catalog.json` is the only list of settings, categories and sections; `pages.mjs` validates it and `test/catalog.mjs` freezes the row-id set, because ids are API. The frame appears before values arrive: a short-lived GTK-free GJS helper (`request.js`, serialised by `scripts/settings/panel-request.sh`) reads them outside the UI thread.

## Persistence

- `persist.js` serialises Hyprland apply/save operations into the untracked `${XDG_STATE_HOME:-~/.local/state}/hypr/overrides.lua`, so panel use never dirties the repo. It waits for an `ok` reply before saving, reloads the saved configuration if a write fails, and passes the failure to the panel's status message. Its regression tests exercise that implementation directly.
- A Hyprland reset removes only the selected override and reloads the Lua configuration. An option row resets to its tracked file in `defaults/options/` (`defaultOf`). Every other row with a Reset names its `default` in the catalogue, and `test/catalog.mjs` fails when that is not the value the repo ships. A failed reset tries to restore the previous file and reload it. `hyprctl configerrors -j` may report `[""]` when healthy.
- `backend.js` preserves custom hypridle and hyprsunset content and rolls file changes back on reload failure. Night light state still goes through `nightlight.sh`. Writes to overlay-rendered files run `overlay.sh sync` afterwards (`state.md`).
- The Notifications rows write `swaync/config.json`. `quickshell/notifications` follows the file by itself; the rest of this line applies while SwayNC runs. SwayNC reads its config again with `swaync-client -R`; `-rs` reloads the style alone. It uses the notification width only when it starts, so that row restarts it, which empties the notification list.
- The cursor size lives in `gtk-cursor-theme-size`. Hyprland takes its size from `XCURSOR_SIZE` and `HYPRCURSOR_SIZE` at login and writes it over the desktop's own setting, so `envvars.lua` reads the saved size from there. A cursor save also reloads Hyprland, so apps started later get the new theme and size.

## Colours

Theme colours come from the shared `Theme` ([style](style.md#colours)), which follows the palette file, so the panel recolours with everything else. Panel background (`appearance.panel-background`, `options/panel-background`) is read by every panel the same way; nothing is restarted.

A `theme-scheme`, `theme-contrast` or `theme-prefer` save or reset resolves `${XDG_CACHE_HOME:-~/.cache}/current_wallpaper` first, then runs `scripts/theming/generate-palette.sh <image>` with its default output directory and `scripts/theming/apply-wal.sh`. Only generation failure rolls the option back and regenerates the previous choice. Applying components is best effort: its failure keeps the new option and palette and the save succeeds, and the panel has no way to show a non-fatal message, so it swallows that. This bypasses `wall.sh` on purpose: its transition delay, unbounded lock wait and failure toast belong to wallpaper changes. The generator has its own bounded publication lock and a timeout for each matugen pass.

## Traps

- **Sound page error.** `soundError` is the Sound page's own, not the shared `problem` banner; `SoundView.qml` shows it with a Retry button (`retrySound`) and keeps the list already shown. The next good read clears it. The one `pactl subscribe` (`audioEvents`) feeds two 300 ms debounces while the page is shown, the tagged rows' live read and the Sound devices read, so there is no second subscription.
- **Sound name fields.** `SoundView.qml` draws a copy of the `soundDevices` reply that it keeps while a name field has focus, because replacing a Repeater's array rebuilds its delegates and wipes typed text.

## Behaviour

Super+I and Waybar's settings button open `quickshell/settings-panel/shell.qml`.
The panel starts a fresh process, renders its frame, then reads all settings
asynchronously into a small session snapshot. Tab switches and search use those
values immediately, without starting another helper. Edits refresh the snapshot;
closing discards it, so reopening always reads current values. Close,
clicking outside, or Super+I closes it; so does Escape, after it has cleared a search.
Once pending saves finish, the process exits. Failed saves keep the error visible
by reopening the panel. Text fields apply with Return or their Apply button, which appears while the text differs from the saved value; sliders save on release.

`catalog.json` is the only list of settings, with search, editable display
cards and per-row resets. Pages sit in five sidebar groups, and rows sit in titled sections inside each
page, one line each: label on the left, control on the right. Reload Hyprland,
Restart bar and Update system… live in the title bar's ⋯ menu; Restart bar is
also a row in the Bar page's Layout section, and Update system one in Default
Apps' Launcher & updates section.

## Implementation

- Layout is data. Each category has a `group` (`look`, `connectivity`,
  `hardware`, `input` or `system`, in that sidebar order; the categories array
  is the sidebar order, a gap opens where the group changes, and the panel
  opens on Appearance, the top entry) and ordered `sections`
  (`{id, title, footer?, actions?}`, where each action is a row,
  `{label, action, title, description?}`, and the action is `reload`, `waybar` or `update`). Each row names its `section`.
  A slider may add `ends` (two end labels shown instead of the value) and
  `invert` (drawn mirrored, so right means faster for Hyprland's animation
  durations; stored values are unchanged). Any row may add `dependsOn`, the id
  of a toggle on the same page; the row is dimmed and disabled while that
  toggle is off. `format` names a slider's unit, and `formatValue` is the one
  place that writes a value with it. `stops` lists a slider's useful values and
  turns it into a dropdown (Lock after), as `"format": "clock"` does with every
  step (Night light): dragging cannot land on ten minutes across two hours. It
  stays a slider to the backend, so any value in range is legal and one set by
  hand joins the list. `"control": "segments"` draws a select with two or three
  fixed `items` side by side, `"control": "palette"` draws one as colour tiles
  (`PalettePicker.qml`, under its row), and `"control": "app"` a command text row
  as a list of installed apps (`AppPicker.qml`). `placeholder` is a text row's empty hint.
  `pages.mjs` turns the catalogue into sidebar entries and drawn
  sections, and its `validateCatalog` enforces every rule above.
  `test/catalog.mjs` runs that check on the real file and freezes the set of
  row ids, because ids are API; `test/search.mjs` evaluates the real
  `visibleRows` binding, which the QML tests stub. Search matches section
  titles too, and lists pages by title or category `keywords` first
  (`matchPages`), because a page with its own view has no rows to find, and a title made plainer keeps its old wording in `keywords`.
  `backend.js` ignores all of these keys but `choices` and `apps`.
- A category with `"placement": "footer"` (only `about`) has no sidebar entry;
  the account card pinned under the list opens it. The card shows the avatar
  (`~/.face`, else AccountsService's icon file; files only, no D-Bus, so the
  every-open read cannot start or wait on accounts-daemon), the name, the host
  and two quiet summary lines (OS and kernel, Hyprland and uptime). That
  summary is part of every read; the About page asks for `about: "full"`, which
  adds the install date (first line of `pacman.log`, which survives snapper
  rollbacks, falling back to the root filesystem's creation time), the last
  completed full upgrade (from the log's last 256 KiB), CPU, GPUs (`lspci`),
  memory, root storage in decimal GB (GIO `filesystem::used`, as `df`) and the
  board or laptop model. Parsing and formatting live in the pure `about.mjs`,
  shared by the backend, QML and Node; every field is optional and a missing one
  hides its row.
- `catalog.json` owns setting metadata, accepted ranges and dropdown choices.
  Each category's `icon` is a hex codepoint of a Material Design glyph in
  Symbols Nerd Font (`ttf-nerd-fonts-symbols`), drawn in the nav rail. It is
  text, so it follows the selection and palette colours — the Papirus symbolic
  icons would not (see the night light notes). Look names up in the font's cmap
  (`md-<name>`) rather than retyping glyphs.
- `SettingsView.qml` and `SettingControl.qml` build only visible category/search
  rows. Reads and writes never run synchronously on the QML thread. The first
  rows appear with their real values; loading never inserts/removes a layout row.
  Dropdown popups, option rows and selection highlights use the panel palette.
- Every page is built from the same parts: `PanelRow` (46 px, `compact` for lists
  only read), `RowLabel` (title and quiet line), `IconTile`, and the `Panel*`
  controls. Fields are 200 px wide and dropdowns at least that
  (260 at most), right-aligned so their edges line up. A control waiting for a save is disabled but not faded (`dimmed`), so a page
  does not blink on every change; focus rings follow `visualFocus`, so a mouse
  click leaves none. `ConfirmButton` asks before removing; in a list that live
  reads rebuild, the question lives on the page instead (`NetworkView.forgetting`).
- `request.js` runs the GTK-free GJS backend for one JSON request and exits.
  `panel-request.sh` holds a lock across the complete request. Arguments stay
  argument arrays, including text containing quotes or shell metacharacters.
- Hyprland rows write per-machine overrides to
  `${XDG_STATE_HOME:-~/.local/state}/hypr/overrides.lua`, never a tracked file;
  `hyprland.lua` loads it last if present and skips it, with a notification, if
  it fails to run. hypridle's timeouts go to `~/.local/state/hypr/hypridle.conf`
  and the night-light `$variables` to the rendered `hypr/hyprsunset.conf`. How
  saves, resets and failed writes behave is under [Persistence](#persistence).
- Rows whose value lives in a file the machine-state overlay renders (`options/`,
  GTK and Qt settings, `mimeapps.list`, `swaync/config.json`, the night-light
  variables) write the live file and then run `scripts/state/overlay.sh sync`, so
  the change is recorded as this machine's override and never reaches a tracked
  file (see `docs/internals/state.md`).
- Rows may declare `choices` instead of fixed `items`. An enumerator in
  `backend.js` lists what is installed now (GTK, icon, cursor and Kvantum
  themes, font families from `fc-list`, power profiles, apps per MIME type); every read returns the list with
  the value and every write is validated against the same enumerator, so the
  dropdown and validation cannot disagree and no list of names is tracked.
  GTK's built-in themes (Adwaita, HighContrast, HighContrastInverse) are
  libgtk resources with no directory and are added explicitly.
- Text rows may declare `check`: `xkb-layout`/`xkb-variant`/`xkb-options`
  (checked against `localectl list-x11-keymap-*`, because a rejected keymap
  leaves Hyprland on the old one with only a log line) and
  `command` (on `PATH`). `optional` rows accept an empty value; app rows with
  `reload` reload Hyprland, which reads `options/` at parse time (and exports
  `BROWSER`, `TERMINAL`, `EDITOR` and `VISUAL` from them). The File manager row
  also runs `scripts/settings/file-manager.sh` and the Terminal row
  `scripts/settings/terminal.sh` (xdg-terminal-exec's list). A layout
  reset is refused while a variant override exists.
- Sources: `gtk` writes gsettings, and for rows that declare an `ini` key also
  both `settings.ini` files (GTK 3 on Wayland reads some keys from
  each; Text Size is gsettings-only). A new account has no gsettings values, and
  GTK on Wayland would open every app light with Adwaita icons, so
  `scripts/settings/gtk-defaults.sh` runs at login and copies the theme, icon
  theme and dark preference from `settings.ini` into the keys nobody has set
  (`dconf read` prints nothing for those); `kvantum` edits `theme=` under
  `[General]`; `mime` writes `xdg-mime default` into
  `mimeapps.list`, only for the row's types the chosen app declares or declares a
  parent of (never via `application/octet-stream`, which everything is),
  falling back to the row's first type when it declares none, and restores
  the file byte-for-byte on failure; `powerprofile` drives
  `powerprofilesctl`; the `idle` source adds, retimes and removes only the
  suspend listener it marked, and refuses to change a hand-written one;
  `pulse` (`pulse.js`) serves the three Sound rows from four `pactl -f json`
  reads (`info`, `list sinks/sources/cards`) made once per request in
  parallel. PipeWire's pulse server reports `card: null` on every sink, so a
  sink's card is the one whose name equals `properties["device.name"]`. Sink
  monitors are sources too and are left out when finding the default input;
  unplugged ports and profiles without a sink (`off`, input-only) are left out
  of the choices. With no valid default, the rows report the error.
- Live refresh: rows tagged `"live": "audio"`, and the unsearched Displays
  page, are re-read while they are on screen and nothing else is.
  `shell.qml` runs `pactl subscribe` only while an audio row is visible and
  counts only `sink`/`source`/`card`/`server` events (`sink-input` and
  `client` fire for every stream and notification); Displays listens to
  `Hyprland.rawEvent` monitor and reload events. While the Sound page is
  shown, the one subscription feeds two debounced reads: the tagged rows and
  the Sound devices list. Each read path is debounced (300 ms) and
  single-flight on its own and is dropped while a write runs; the tagged rows'
  read is also limited to those rows, dropped while a full read runs, and never
  overwrites the control being dragged or opened. Waking a suspended sink is a
  real `change on sink`, so the first sound after silence costs one or two
  reads while the Sound page is shown.
  The IPC call that switches page is `page`, not `show`: qs parses `show` as
  its own `ipc show` subcommand even inside `ipc call`.
- All Hyprland rows are read in one `hyprctl --batch` (`keywordReplies`): a process per
  row left some empty on a busy machine.
- `hyprctl getoption -j` names the value field after its type (`bool`, `int`,
  `float`, `str`, `css`, `custom`); `set` only says whether the config assigns the
  option and is never a value. The Lua provider rejects legacy hyphenated
  names: use `input:touchpad:tap_to_click`, not `tap-to-click`.
- `gjs` is an explicit dependency of the backend: `settings-panel.sh` refuses
  to start without `qs`, `gjs` and `flock`.

## Desktop preview

`DesktopPreview.qml` sits above the scrolling rows on Appearance, Bar and
Windows. `preview.mjs` turns setting values into a scene and window rectangles;
the QML only draws them, on a desktop 900 px wide so small gaps stay visible.
Its values are the last read with `SettingsView.live` on top: `SettingControl`
emits `previewed` while a slider is held and on every change, and the next read
replaces everything but the slider still in hand. It is a `Canvas`, since
rounded see-through windows need clipping. A Canvas scales pictures without
smoothing and loads each at full size, so the wallpaper itself is an `Image`,
and the blur is the picture drawn a few pixels wide, then averaged back up on a
second canvas, painted only when the wallpaper or the blur changes.

`scripts/settings/look.sh` reads what these pages draw and nothing else reads
it: the wallpapers and the one showing (`carousel-state.sh`), and a preview of
every palette style. It runs beside the settings
backend, not through `panel-request.sh`, so it never holds the write lock; it
runs when one of the pages is first shown, and after a write that changes the
wallpaper, its folder or a `theme-*` option. Its `theme` replaces the colours the launcher
exported, so an open panel turns with the desktop. The previews come from
`generate-palette.sh --previews`, which reads the image once for its source
colour and asks matugen for each scheme from that: about 0.3 s for all nine, and
`test-generate.sh` checks that one equals the palette it stands for.

A wallpaper tile sends `{"op": "wallpaper", "path": …}`, which runs
`carousel-apply.sh`: one apply path, whoever asks. Browse… opens the carousel
and closes the panel, because both take the whole screen. The Wallpaper folder
row has a source of its own, `wallpaper`: it writes through
`scripts/lib/wallpaper-ini.py`, which refuses a folder it cannot read.

## Default Apps

The five app rows are text, since their option files hold a command, with
`"choices": "commands"` and `apps` (desktop categories, and `terminal` for
`Terminal=true` or not). The `commands` enumerator lists the visible desktop
entries of that kind by the command the option would hold: the program's name
when it is on the `PATH`, the whole line for a wrapper such as flatpak, or a
program named like the app when the entry points outside the `PATH`. The list is a
suggestion and `check: command` still decides. A command in use that is no
listed app is listed as itself. Icons are icon-theme names, looked up by
`iconSource` in `shell.qml`; an app without one gets a glyph.

## Displays

Per-machine display rules live outside the repo in
`${XDG_STATE_HOME:-~/.local/state}/hypr/monitors.lua`, one `hl.monitor()` per
output, written only by the Displays page. Edit file opens it in
`options/editor`; Hyprland does not watch it, so run Reload Hyprland after a
hand edit. The tracked `hypr/config/hardware/monitor.lua` keeps its
host-neutral catch-all and loads that file if present, in an environment that
can only record `hl.monitor()` calls; every value must be plain data (keys
are Hyprland's to judge, so a hand-added `vrr` or `bitdepth` applies), and
rules are applied only once the whole file has run, so a broken file leaves
the catch-all and shows a notification. A missing file means all automatic. A line the panel did not
write, or a second line for the same output, locks that output ("edited by
hand"). The main display cannot be turned off (hyprlock draws its password
field there); choose another main display first. While Hyprland loads its config,
`hl.monitor()` does not raise for a value it rejects (transform 9, a mode it
cannot parse): it records a config error and skips that one rule, so such a
hand edit shows in Hyprland's error banner instead.

The map (`DisplayMap.qml`) never stores a coordinate. Positions stay Hyprland's
`auto-*` and `auto-center-*` keywords, which do not go stale when a mode or a
scale changes. `arrange()` in `displays.mjs` is Hyprland's own placement
(`src/state/MonitorPositionController.cpp`, checked against 0.57.2), so the map
can draw the layout any keyword gives. A drop is compared with every layout that
changing one display's keyword can make, in units of screen size, and the
nearest is staged. The display changed is not always the one dragged: Hyprland
places displays in turn, so the first cannot be right of anything, and the other
one goes left of it instead. That order is not in `hyprctl`'s contract, so
`placed()` tries the possible ones and keeps the one that explains where the
displays are now. A display edited by hand is drawn where it is and never
changed. With nothing staged the map shows what Hyprland reports. One output is
applied at a time, so a second drop replaces the first.

Edits are staged on each card and one Apply sends them together. Apply arms
`systemd-run --user --collect --unit=settings-display-revert --on-active=20
… hyprctl reload`, then `hyprctl eval`s the new line, confirms the guard is
still armed, and only then records the pending change in
`$XDG_RUNTIME_DIR/settings-panel/display-pending.json`. The panel's banner
counts down 15 s; Revert, timeout, Escape and Close reload Hyprland (the
state file only changes on Keep, so a reload restores the last kept layout)
before disarming the guard. Keep writes the evaluated line while the guard is
still armed, stops it, and reloads so the live layout always equals the saved
file. If the panel dies or its screen goes dark, the guard reverts at 20 s.
While a change is pending every other setting and button waits, and the backend refuses every request but reads and the
display operations, since a reset or reload would silently undo it.

Hyprland silently substitutes a nearby scale when the logical size is not
whole, so the panel offers only `k/120` scales that divide the staged mode. The
guard inherits `HYPRLAND_INSTANCE_SIGNATURE` from the UWSM session's systemd
user manager when a request has none.

## Network

Reads: libnm through `nm.js` (`NM.Client.new(null)`, about 7.5 ms) for devices, access
points, saved profiles and VPN connections; `network.mjs` is pure and turns that
snapshot into the view (security grouping is under "Network: security rules").
Writes: connect/disconnect, forget, Wi-Fi radio, and new connections. **Advanced…**
opens `nm-connection-editor`; hidden SSIDs, enterprise Wi-Fi, WEP, hotspots and IP/DNS
editing are out of scope.

Live behaviour: while the page is on screen, exactly one `nmcli monitor` runs
(`/usr/bin/nmcli monitor`; pattern `^(/usr/bin/)?nmcli monitor$`) and a 20 s rescan timer
runs. Leaving the page or closing stops both. The monitor prints only a startup banner
and nothing on scans, so the list refresh after a rescan comes from the follow-up read.

Traps:

- **The PSK only travels on stdin.** Panel writes reach `panel-request.sh -` as one JSON
  line on the helper's stdin, never in argv, so a password cannot show in `ps` or a log.
  A `Process` with `stdinEnabled: true` must `write()` in `onStarted`.
- **A failed new connection is deleted.** A wrong password leaves no half-made profile.
- **Proton is the app's.** The Proton app deletes its WireGuard profile and kill-switch
  dummy on disconnect, leaving traffic on the real IP unless the kill switch is permanent,
  and creates a new profile per server. So every Proton profile (`isProton` in
  `network.mjs`) is shown and opens the app; the panel never brings one up or down.
- **Nothing runs when closed:** no `nmcli monitor`, no timer, no panel process.
- `pgrep -f '^nmcli monitor$'` finds nothing: the real command line is
  `/usr/bin/nmcli monitor`.

## Date & Region

Reads the time zone from the `/etc/localtime` link, language and formats from
`/etc/locale.conf`, and `NTP` and `NTPSynchronized` from `timedated` over D-Bus (Gio, in
`dbus.js`). The time zone choices come from `timedated`'s `ListTimezones` and the locale
choices from `localectl list-locales`. Writes time zone, NTP, language and formats
through `timedated` and `localed` over D-Bus (`dbus.js`), authorised by polkit. Clock
format is not system-wide: `options/clock` (`12h` or `24h`) is rendered by
`scripts/waybar/clock-format.sh` into
`~/.local/state/waybar/clock.jsonc`, which Waybar merges through `include`; hyprlock and
the desktop clock (`docs/internals/desktop-clock.md`) read the option too.

Traps:

- **Waybar's clock is English unless its format says `L`.** It ignores both
  `LC_TIME` and its own `locale` option for `{:%a}`-style names; `{:L%a}` is what
  makes the Formats row reach the bar, the way `date` already makes it reach hyprlock.

- **Polkit focus and visibility.** `authHidesPanel` is true in `shell.qml`: a panel-shaped Overlay hid the agent's dialog completely, so the
  panel hides while `authPending` is set and comes back after the answer. A dismissed
  dialog returns `org.freedesktop.DBus.Error.AccessDenied: Permission denied`, shown as
  "Authentication was cancelled; nothing changed."
- **`timedated` cold start.** A first call after idle costs tens of ms more; the zone
  list (598 zones) is read once per full read.
- **The Waybar include** merges key by key and the main file's `clock` has no `format`,
  so the include's format wins; the include path is fixed (`~/.local/state/waybar/`).
- **Formats use `SetLocale`** (system-wide, polkit): a per-user `locale.conf` is not
  effective because the systemd user manager already exports `LANG`/`LC_TIME`.

## Startup

Three sections, in this order: the catalogue's **At login** switches (Lock after automatic login,
Random wallpaper, Proton VPN), the XDG autostart **Apps**, and **Started by Hyprland**,
which lists what `autostart.lua` starts (parsed, read-only, with **Edit file**). The apps
follow uwsm's generator rules (`autostart.mjs` is pure): later `Show-In` lists win, condition keys parse strictly, and `TryExec` is verbatim.
Changes take effect at the next login; nothing is started or stopped immediately.
The Proton VPN switch only starts the app. Its package also enables a system daemon at boot,
and re-enables it on every upgrade, although it serves only split tunnelling (about 150 MB
of Python); `bash ~/.config/scripts/proton/setup.sh` takes it off boot for good, so with the
switch off nothing of Proton runs. The VPN and its kill switch work without the daemon; the
app then reports split tunnelling as unavailable.
`~/.config/autostart` is per-machine and gitignored.

Traps:

- **Generator rules and the minimal override.** Disabling a system entry writes only a
  minimal `Hidden=true` override with the same file name; removing a stub restores the entry.
- **Hand-edited overrides are never deleted.** Only stubs the panel wrote and apps it
  added are removable; a customised override is left alone and a broken one names its file.
- **Never write through symlinks;** a symlinked entry is not edited or replaced.
- **`arch-update-tray` was silently skipped:** its `TryExec` names a program that is
  not installed, so the generator drops it without a message. The page says "Not installed"
  and `doctor.sh`'s `check_autostart` warns about it.

## Bluetooth

`bluetooth.mjs` decides what the page says and what a press does,
`BluetoothLink.qml` talks to BlueZ through Quickshell's own service, and
`BluetoothView.qml` draws it. There is no `bluetoothctl` and no helper.

- The link is loaded only while the page is shown, so leaving the page also stops
  a search it started. A search stops by itself too.
- BlueZ reports no error through the service. An attempt that was seen running and
  ended without the result, or that never ends, is a failure, and the row says so.
- Quickshell has no pairing agent. Headphones, mice and other devices that need no
  code pair here; one that asks for a code needs the Bluetooth manager, which the
  page offers. Waybar's Bluetooth icon still opens that manager.
- Checked against `python-dbusmock`'s `bluez5` template on a private bus: no
  adapter, pair, connect, disconnect, search, off and on, forget.

## Devices

Lists wireless peripherals (mouse, keyboard, gamepad, headset) with their battery and connection,
rendered from `scripts/devices/devices.sh`, the one reader shared with the Waybar battery
module and the low-battery toast. `shell.qml` runs it when the page opens and every 10 s
only while `opened && !closing && category === "devices"` with no search query; nothing
runs otherwise: hiding the page stops a read in flight and discards a late result
(`deviceRead.mjs` `fresh`). `alert` (low/critical) comes from the script, not the page, and draws the
value in the error colour, semi-bold. An asleep device shows its last reading; a USB input device
with no readable battery (a dongle or a wired keyboard) shows "Connected" and "No battery info".
A USB headset's battery comes from `headsetcontrol` (optional; without it the headset has no
battery row), and a headset switched off behind its dongle shows "Asleep".
`scripts/hyprland/settings-panel.sh devices` opens it.

## Sound

The catalogue holds three rows, all for the current default device: the output's
Connector and Channels (port and profile in PipeWire's words), and the input's Connector. Their section headings follow the
default (`titleFrom`: "Output · Speakers"). Choosing the device, its
volume and mute, and per-app volume and routing belong to the sound popover on
the bar's volume icon, which the Output section's footer says.

Below those rows a Names & visibility list shows every output and input: a text field for
a custom name and a switch for whether the popover shows it. Names save to
`options/sound-names` (one `node.name`, a tab, the label per line) and hidden
devices to `options/sound-hidden` (one `node.name` per line); both are
untracked machine state that the popover watches, so a change shows there at
once. A name is at most 40 characters with no line breaks or tabs, and an empty
one restores the derived label. The switch of the current default device is
disabled, because the popover always shows it. Nothing is disabled in the
system: hiding only leaves a device out of the popover's lists. The page reads
`soundDevices` when it opens, after a write and on audio events while it is
shown. A failed read keeps the list already shown and puts the error above it,
adding that the list may be out of date (`SoundView.qml`). See
`docs/internals/sound-popover.md`.

## Calendar

Signs in to iCloud and chooses what the calendar card and the bar show. The view draws
**Account** first: signed out, the Apple ID and app-specific password fields (the password
reaches `scripts/calendar/setup.sh --sign-in --stdin` on stdin, never argv; `calendar.mjs`);
signed in, the account, the sync line (`status.json`) with **Sync now** (every 15 minutes
and whenever the card opens) and a two-press **Sign out**. **Calendars** follows, one
switch per calendar (read-only ones are labelled), stored in `options/calendar-hidden`.
The catalogue sections then add **Events** (`calendar-declined`, show declined invitations)
and **New events** (`calendar-default`, `calendar-alert`, `calendar-duration`, used by the
card's new-event sheet). `shell.qml` reads `calendarStatus` every 5 s only while the page
is shown; a stale read is dropped (`deviceRead.mjs` `fresh`). A save of `bar-agenda` or any
`calendar-*` option runs `scripts/calendar/sync.sh --render`, and a failed render rolls
the option back. The calendar itself is `docs/internals/calendar.md`.

## Bar

One select row per Waybar module that can come and go: CPU, Memory, GPU and Disk
(Always · Only when high · Hidden), Network (During traffic · Always · Offline only) and
Updates (When pending · Hidden). Next event (`bar-agenda`: Within 12 hours · Today only ·
Always · Hidden, default Within 12 hours) sets how far ahead the next-event pill beside
the clock looks (`scripts/waybar/agenda-bar.sh`). Each is a plain `options/bar-*` file; a
missing or unknown value means the first choice, which is also the default, so the bar looks the same
until something is changed. "High" is the amber threshold: 70%, disk 80%.
`scripts/hyprland/settings-panel.sh bar` opens it.

Above them sit the Layout and Clock & workspaces sections: Position (Top · Bottom), Style
(Floating: the inset, rounded, fully bordered bar · Docked: edge to edge, square, one border
line facing the windows), Show on (All monitors, or one connected output — an empty
`options/bar-output` means all, so the tracked default names no connector), Background
opacity (0–100 %), Border, Show seconds (bar only; the lock screen keeps its hour/minute
layout) and Workspace indicator (Dots · Numbers). Their files are `bar-position`,
`bar-style`, `bar-output`, `bar-opacity`, `bar-border`, `clock-seconds` and
`bar-workspaces`.

Whoever renders a module applies its mode:

- **cpu, memory, disk** are Waybar built-ins, reachable only through config. A save runs
  `scripts/waybar/bar-modes.sh`, which renders `~/.local/state/waybar/bar.jsonc` and reloads
  Waybar. The include blanks per-state formats: `format-normal` for "high" (config.jsonc
  gives each a `"normal": 0` state below warning), all three for "hidden". An empty format
  hides the module. Disk's `tooltip-format` is rendered there too, blank whenever a format
  is: Waybar 0.16 keeps a disk box on screen while its tooltip renders. So is the CPU's,
  with one entry for each core this machine has: Waybar drops the whole tooltip and logs an
  error on every update when it names a core that is not there.
- **gpu.sh, network.sh, updates.sh** read their own option when Waybar (re)starts them,
  which the same reload does. A hidden GPU never calls `nvidia-smi` and hidden updates never
  run `checkupdates`, so hiding a module also stops its polling.

- **Layout** is rendered by the same `bar-modes.sh`: `position`, the four `margin-*` keys
  and `output` go into `bar.jsonc`, and background, border and radius into
  `~/.local/state/waybar/bar.css`, which the tracked symlink `waybar/bar.css` exposes to
  `style.css`'s `@import`. Those keys are gone from `config.jsonc` and `style.css`: the
  main config wins over an include, and a later `style.css` rule over an import.
- **Clock seconds** belong to `clock-format.sh`, which adds `:%S` and `"interval": 1` to
  `clock.jsonc`; `config.jsonc` must set neither `clock.format` nor `clock.interval`.
- **Workspaces** are drawn by the native module `cffi/workspaces` (`waybar/workspaces/`),
  which reads `bar-workspaces` once when it starts, so the `bar-modes.sh` reload is what
  applies a save. Anything but `numbers` keeps the dots: ring, disc, and the accent pill the
  current dot stretches into. Numbers mode draws the workspace number instead, dims empty
  ones since a number has no hollow form, and puts the active one in the same pill with the
  same motion; the module adds a `numbers` class so `style.css` can set its insets.
- **Position and Style reload Hyprland** after saving: `hypr/config/apptype.lua` reads both,
  and `rules.lua` places the picture-in-picture window clear of the bar with them.
- **Monitors** are enumerated from `hyprctl monitors -j` on every read; a saved output that
  is not connected stays listed as "(disconnected)" rather than breaking the row.

The four resources are one `group/resources`. Its outer padding lives on whichever member
is first or last while visible (`#resources > :first-child > *`): padding on the group box
itself left a 10 px gap behind when all four were hidden, measured.

Traps:

- **The main config wins over an include key by key.** `waybar/config.jsonc` must never set
  `format-normal`, `format-warning` or `format-critical` on cpu/memory/disk, nor
  `tooltip-format` on cpu or disk, or a mode silently stops working; `test-bar-modes.sh` fails if
  it does. The same reason puts the GPU
  mode in its script: an include cannot override the `exec` the main config sets.
- **Unknown values read as the default; a missing file does not.** The backend shows an
  unrecognised `bar-*` value as the row's first choice, matching the renderers. A deleted
  option file disables its row, as it does for every slider and for select and toggle rows
  without a catalogue default (the Next event row has one, so it reads its default), while the
  bar itself falls back to the default; the next overlay sync restores the default from
  `defaults/options/`.
- **Blur follows the opacity.** Hyprland's `blur-waybar` rule ignores pixels at 50 % alpha
  or less, so the background is blurred only above 50 % opacity, which the default 80 % is.
  Layer rules apply when a surface maps, so a changed threshold shows only on a bar started
  after it.
- **A missing `bar.css` stops Waybar.** A missing JSON include is tolerated, a missing CSS
  import is a stylesheet error Waybar exits on — the same as a missing palette `colors-waybar.css`. So
  `install.sh` renders it, `waybar.sh` renders both includes before every start (the
  Restart Waybar button and the visibility toggle's start path both go through it), and
  `doctor.sh` reports the dangling `waybar/bar.css` symlink as an ERROR. Login starts
  Waybar under `respawn.sh` without rendering, and the doctor reads the daemon's name
  through the wrapper to check it is alive.
- **Tests must not read the live options.** The network and updates suites point
  `BAR_OPTIONS` at an empty directory; otherwise a user's own "hidden" breaks them, and the
  pre-commit hook with them.

## Network: security rules

`network.mjs`'s `groupSecurity` groups every BSS sharing an SSID and picks the
security **fail-closed**: any 802.1X-only/WEP BSS wins outright (unsupported
here); otherwise any SAE-capable BSS (a PSK+SAE transition BSS included) beats
plain PSK, which beats OWE, which beats open. A weaker BSS sharing the SSID can
therefore never downgrade what the panel offers to connect to, and `nm.js`'s
`addAndActivate` re-derives this from the *live* access points immediately
before connecting — refusing with "The network changed; try again" if a scan
landed in between and the group's security no longer matches the plan.

A **saved profile activates as saved** regardless of this grouping: its own
key management was the user's trust decision when it was created (including
through *Advanced…*), and NetworkManager autoconnects it the same way. The
grouping only governs new connections.

A lone WPA2/WPA3 **transition-mode** AP (advertising both PSK and SAE)
connects with SAE, the stronger of the two — a device whose Wi-Fi hardware
lacks SAE support must use `nm-connection-editor` to force PSK instead.

Display SSIDs are libnm's UTF-8 rendering of the AP's raw bytes
(`NM.utils_ssid_to_utf8`); two different non-UTF-8 byte sequences that render
to the same escaped string are indistinguishable in the network list. This is
an accepted limitation, not a bug: the panel only ever compares and connects
by display SSID.

## Performance

The panel exits on close instead of staying resident: the saving at idle comes
from exiting, and with it closed there is no `pactl subscribe`, no
`settings-display-*` unit, no `nmcli monitor` and no panel process. The frame
is drawn before values arrive, so a slow backend read delays values, not the
panel.

## Verification

`./test.sh` runs this suite. `bash quickshell/settings-panel/test/live-smoke.sh`
is the opt-in desktop check: it opens and closes the panel and reads every
setting without changing one.

Only a single physical monitor at scale 1 has been tested; multiple monitors
and fractional scaling have not.

Logs and launch/request locks live in `~/.cache/settings-panel/`. Quickshell's
own session logs can be read with:

```bash
qs -p ~/.config/quickshell/settings-panel/shell.qml log -t 50
qs -p ~/.config/quickshell/settings-panel/shell.qml ipc call settings status
```
