# CLAUDE.md

## What this is

Hyprland dotfiles for Arch Linux / CachyOS, self-contained at `~/.config`. matugen derives a palette from the wallpaper and fans it out to every themed component.

## Key commands

```bash
./install.sh [--dry-run] [--no-backup]   # Fresh install
./doctor.sh                              # Validate live system (exit 1 only on ERROR)
./test.sh [--list]                       # Run every suite

scripts/theming/generate-palette.sh /path/to/wallpaper.jpg # New scheme...
~/.config/scripts/theming/apply-wal.sh   # ...fan out to every component
~/.config/hypr/apply_wal_colors.sh       # Re-render Hyprland/Hyprlock palette
hyprctl reload                           # Reload Hyprland config
~/.config/scripts/waybar/waybar.sh       # Reload Waybar (Super+Shift+B)

echo "firefox" > ~/.config/options/browser   # Preferences are plain text files
```

## Architecture

`docs/features/` is for people using the desktop (what a feature does, how to use it); `docs/internals/` is how it is built. **Read the matching internals file before changing a component**, and update its feature page when what the user sees changes.

### Hyprland config (Lua, loaded from `hypr/hyprland.lua`)

`hypr/config/`: `colors.lua`, `colors.conf`, `apptype.lua`, `hardware/{monitor,input}.lua`, `hardware/primary.conf`, `looks/{decor,animations}.lua`, `setup/{envvars,autostart}.lua`, `software/{keybinds,general,rules,workspace_step,overview_tab}.lua`. `colors.conf` and `primary.conf` are Hyprlock-only symlinks to generated state. `hyprland.lua` loads the panel's per-machine `~/.local/state/hypr/overrides.lua` last. Hyprlock, Hypridle and Hyprsunset are separate programs and keep their Hyprlang `.conf` files.

### Colour flow (matugen)

`scripts/theming/generate-palette.sh <img>` -> `scripts/theming/apply-wal.sh`; `scripts/hyprland/wall.sh` triggers it on wallpaper change. Generated state lives under `~/.cache`; the repo tracks only symlinks to it. Components needing more than a plain include own `<component>/apply_wal_colors.sh`. The driver **globs** for them: adding one is one new file, with no edit to the driver, `wall.sh` or `install.sh`. Every one must:

1. Render into `~/.cache/wal/` and never write a tracked file.
2. **Always leave its output existing**, falling back to defaults when palette input is missing (a dangling tracked symlink is a doctor ERROR).
3. Be idempotent, and a no-op when its component is not installed.
4. Reload its own running consumer if possible; the driver knows nothing about `swaync-client` or `SIGUSR2`.

Use `scripts/theming/palette.sh` (`wal_begin`, the first call of every component script; `wal_role`, `wal_readable_on`, `wal_oklch`; `wal_write` and `wal_render`, the only writers of an output; `wal_publish`, the only publisher of a palette), never re-parse matugen output. Never reload Waybar for a palette. Cava, starship, Vesktop and Zen are templated (`<component>/<name>.in`): **edit the `.in` file, never the symlink.** Read `docs/internals/theming.md` before touching a themed component or `wall.sh`.

### Components

Doc named per item is in `docs/internals/`.

- **Session daemons**: `scripts/hyprland/respawn.sh` is the only starter of Waybar, hypridle, hyprsunset and, when they are in charge, SwayNC and mate-polkit (autostart, `waybar.sh`, `notifications.sh`, the settings panel). Packaged systemd user units are not used on purpose (a crash kills their cgroup); a daemon whose package ships D-Bus activation gets a skip drop-in under `systemd/user/<unit>.d/`, like SwayNC's. `scripts.md`.
- **Shared style** (`quickshell/style/`): every panel's corners, text sizes, durations and curves, and its colours (`Theme.qml`, which also reads `options/panel-background`: Solid or Glass), reached through a tracked `style` link in the panel's folder. Never write such a number in a panel: use `Style.*`, `Glide`, `Fade`, `Quick`, `Tint`, `Settle`; `test-style.sh` checks it. `style.md`.
- **Wallpaper carousel** (Super+Ctrl+W): `quickshell/wallpaper-carousel/`, applies through `carousel-apply.sh`, which runs `wall.sh` exactly once and is the only apply path (Super+Shift+W is its `--random`). `scripts/lib/wallpaper-ini.py` is the only writer of `waypaper/config.ini`, the folder and the saved wallpaper; Waypaper itself is gone. `wallpaper-carousel.md`.
- **Keybindings overlay** (Super+H): `quickshell/keybinds-overlay/`, read-only. `keybinds-overlay.md`.
- **Search bar** (Super+Space; Super+C and Super+. open it on a section): `quickshell/search/`, toggled by `scripts/hyprland/search-bar.sh`. It stays running, hidden, in one process with the workspace overview: `quickshell/resident/`, which `scripts/hyprland/resident.sh` alone starts and renews. `model.mjs` decides everything and the QML only draws it; `scripts/search/search.sh` is the only thing that runs fd, qalc, cliphist and `wl-copy` for it, with clipboard text on stdin, never argv. Actions are the binds themselves (`run` in `keybinds-sheet.sh --json`). `search-bar.md`.
- **Power menu** (Super+Shift+L, the bar's power button): `quickshell/power-menu/`, started by `scripts/hyprland/power-menu.sh`, which opens `rofi/powermenu.sh` when Quickshell cannot. `model.mjs` decides everything and the QML only draws it; `scripts/hyprland/session.sh` is the only thing that locks, sleeps, logs out, restarts or shuts down for either menu, and never asks. A question starts on Cancel. `power-menu.md`.
- **Workspace overview** (hold Super+Tab): `quickshell/overview/`, opened by `scripts/hyprland/overview.sh` in the search bar's process; the key is `hypr/config/software/overview_tab.lua`. `model.mjs` decides everything and the QML only draws it; `OverviewRoot.qml` is the only part that talks to Hyprland. Closed, `layout()` is an exact copy of the desktop: keep it so. `options/overview-live` switches live previews. `workspace-overview.md`.
- **Workspaces** (`waybar/workspaces/`, C): native Waybar CFFI module built by `scripts/waybar/build-workspaces.sh`; `module.c` must export all five `wbcffi_*` functions. `workspaces.md`.
- **Update card** (`quickshell/updates/`): runs root helper `/usr/local/bin/system-update`. `update-card.md`.
- **Bar cards** (media, sound, update, weather): one window, `quickshell/popover/BarPopover.qml` (and `Collect.qml` for the update and weather cards), reached through a tracked symlink in each card's folder because Quickshell loads QML only from a config's own folder: edit the file in `quickshell/popover/`, never the symlink. `update-card.md`.
- **Weather card** (Waybar's weather): `quickshell/weather/`, started by `scripts/hyprland/weather-popover.sh`. `model.mjs` decides everything and the QML only draws it; `scripts/weather/forecast.sh` is the only thing that asks Open-Meteo for it, for the `location` that `waybar/waybar-weather-wrapper.sh` keeps in the bar's cache. `waybar/weather.toml` is a copy of the service's default tooltip plus the coordinate line: keep that line last. Fixtures use Berlin, never a real location. `weather-card.md`.
- **Media card** (a left click on Waybar's media): `quickshell/media/`, started by `scripts/hyprland/media-popover.sh`. `model.mjs` decides everything and the QML only draws it; players come from Quickshell's MPRIS service, and `scripts/hyprland/medialib.sh` stays the one rule for which player the bar shows and the card opens on. The chips switch the card's player only; nothing is stored. Art loads from `https:` and `file:` URLs only. SwayNC has no media widget. `media-card.md`.
- **Sound popover** (Waybar's volume icon): `quickshell/sound/`, started by `scripts/hyprland/sound-popover.sh`. `model.mjs` decides everything and the QML only draws it; `scripts/sound/sound.sh` is the only thing that moves a stream (`pactl move-sink-input`) or reads pins (`pw-metadata`). Streams are addressed by `object.serial`, never by the reused object id. Device names and hidden devices are the panel's untracked `options/sound-*`. SwayNC has no volume widget. `sound-popover.md`.
- **Volume display** (volume and mute keys): `quickshell/volume/`, part of the search bar's process. `model.mjs` decides everything and the QML only draws it. It follows PipeWire, not the keys, and hides while the sound popover is open. `volume-display.md`.
- **Notifications and the password prompt** (Super+Shift+N): `quickshell/notifications/`, one process that stays. `scripts/hyprland/notifications.sh` is the only thing that starts it, toggles it or feeds the bar's bell, and it falls back to SwayNC and mate-polkit, which stay installed (`options/quickshell-notifications`, on by default); never call `swaync-client` elsewhere. `model.mjs` decides everything and the QML only draws it, by processor: no effects, layers or masks. It reads `swaync/config.json`. Nothing over IPC may answer the prompt. `notifications.md`.
- **Calendar** (Super+Shift+E): `scripts/calendar/sync.sh` is the normal path to iCloud (`setup.sh --sign-in` and `writable.sh` are the exceptions) and `cal.sh` the only khal reader and writer (edits via `ics-edit.py`, adds via `khal import`, never `khal new`). Passwords live only in the keyring and reach tools on stdin, never argv. `options/calendar-*` is untracked. `calendar.md`.
- **Capture bar** (Super+Shift+S / Super+Shift+R): `quickshell/capture/`. `scripts/capture/record.sh` is the only driver of gpu-screen-recorder, `scripts/hyprland/screenshot.sh` the only screenshot command, `scripts/hyprland/lock.sh` the only lock path (a recording's save never delays it). `capture-bar.md`.
- **AI sidebar** (Super+A): `quickshell/ai-chat/`, started by `scripts/hyprland/ai-chat.sh`. `scripts/ai-chat/chat.mjs` is the only thing that reaches an AI service, reads a key or touches a saved chat; it takes JSON on stdin, never argv. A provider is one row in `providers.mjs`. `Prose.qml` is the only element that draws markup, and only what `markdown.mjs` and `highlight.mjs` escaped; a picture in a reply is a link. `ai-chat.md`.
- **Desktop clock**: `quickshell/desktop-clock/`, started and stopped only by `scripts/desktop-clock/desktop-clock.sh`; options `desktop-clock` and `desktop-clock-font`, Appearance page. `desktop-clock.md`.
- **Lock and login screens**: one view, `quickshell/greet/` (plain Qt Quick, no Quickshell import: SDDM loads it too), hosted by `quickshell/lock/` and by the SDDM theme `sddm/login/`. `model.mjs` decides everything and the QML only draws it. `options/quickshell-lock` (on by default) switches the new lock on; `scripts/hyprland/lock.sh` watches it and hands over to hyprlock unless it exits with 10. Never add a way to unlock from outside, and never import the view through a `Loader` in the theme: SDDM's own fallback needs the error. `sddm/setup-theme.sh` installs the theme; `install.sh` runs its `auto`, which never undoes a `remove`. A layout is one line in `greet/layouts.mjs`. `lock-login.md`.
- **Machine state**: settings a machine changes are not tracked. `defaults/` holds the tracked default; the live file (`options/*`, GTK and Qt settings, `mimeapps.list`, `swaync/config.json`, `hypr/hyprsunset.conf`, `btop/btop.conf`) is rendered and git-ignored; this machine's differences live in `~/.local/state/dotfiles/overrides`. `scripts/state/overlay.sh sync` harvests live edits and re-renders. To change a repo default, edit `defaults/` and commit; never track a live file. Never run the overlay scripts against the real `HOME` from a test or a worktree. `state.md`.
- **Settings panel** (Super+I): `quickshell/settings-panel/`. `catalog.json` is the only list of settings; panel changes land in untracked state, never the repo. Panel writes reach `panel-request.sh -` on stdin, never argv. `preview.mjs` and `displays.mjs` decide what the desktop preview and the display map draw; `scripts/settings/look.sh` is the only reader of wallpapers and palette previews. Positions stay Hyprland's `auto-*` keywords, never coordinates. `settings-panel.md`.
- **Spotify**: `scripts/spotify/launch.sh` re-patches Spotify. SpotX `pkill`s `[sS]potify` by name, so the wrapper's file name must not contain it. `spotify.md`.
- **Night light**: `hypr/hyprsunset.conf` is rendered; edit `defaults/hypr/hyprsunset.conf`, not the live file. `scripts/hyprland/nightlight.sh` is the **only** thing that talks to `hyprctl hyprsunset`; there is no state file. Profiles omit `gamma` (`gamma = 100` makes the daemon exit). `night-light.md`.
- **Virtual surround**: `pipewire/pipewire.conf.d/60-virtual-surround.conf` is the only tracked PipeWire config; not the default output. See `docs/features/virtual-surround.md`.
- **SDDM greeter sync**: `sddm/watch_wallpaper.sh`; the NOPASSWD target is a root-owned copy of `sddm/update_sddm_root.sh` in `/usr/local/bin`. Never point a sudo rule at a user-writable script; review that source before re-running setup. `sddm.md`.
- **SSH agent**: `scripts/ssh/setup.sh` puts `Include ~/.config/ssh/config` as the **first** line of `~/.ssh/config` and never edits a symlinked one. `ssh-agent.md`.
- **Gaming** (WoW / Battle.net): `docs/internals/gaming-wow.md` is the single source; **read it before touching any game rule.** The Hyprland client is *gamescope* or the game's own window, depending on the Lutris toggle, so `rules.lua` applies every game effect to both match tables.
- **Default applications**: `mimeapps.list`, the `BROWSER`/`TERMINAL`/`EDITOR`/`VISUAL` variables exported from `options/` by `envvars.lua`, `xdg-terminal-exec` (`scripts/settings/terminal.sh`), D-Bus `FileManager1` (`scripts/settings/file-manager.sh`) and the file chooser (`scripts/settings/file-chooser.sh`), one source each. `default-apps.md`.
- **User preferences** (`options/`): rendered copy (defaults in `defaults/options/`); one value per file, used as-is. Empty means "no preference" only for `mainmonitor` and `bar-output`; switches are on only when the file says `enabled` (the capture strip's `capture-*` switches say `true`; `bar-border` is on unless it says `disabled`). Nothing guesses a monitor connector name; `hardware/monitor.lua` stays host-neutral. `options.md`.

### AI agent harness

Lives in its own repository, `~/Developer/agent-harness` (github.com/pwnjack/agent-harness); `install.sh` only offers to run its `setup.sh`. Change the harness there, never here.

### Scripts (`scripts/`)

Bash; check for command existence before running; read preferences from `options/` through `scripts/lib/options.sh`. One concern per directory (`docs/internals/scripts.md`).

### API keys

`~/.config/.env` (git-ignored; template `.env.example`), loaded by Fish and `scripts/ai-chat/chat.mjs`. Keys: `GEMINI_`, `OPENAI_`, `ANTHROPIC_`, `GROQ_`, `MISTRAL_`, `XAI_`, `DEEPSEEK_`, `OPENROUTER_API_KEY`; `<ID>_BASE_URL` replaces a provider's address.

## Core stack

| Role | Tool |
|------|------|
| WM | Hyprland (Wayland) |
| Bar | Waybar |
| Launcher, power menu | Quickshell (Rofi: fallback for both) |
| Terminal | Ghostty |
| Notifications, password prompt | Quickshell (SwayNC + mate-polkit: fallback) |
| Shell | Fish + Starship |
| Editor | Neovim (LazyVim) |
| Theming | matugen + GTK3/4 + Qt5/6 + Kvantum |

## Conventions

- Every window and workspace bind carries `Super`. On arrows: `Super` focuses, `+ Shift` moves, `+ Alt` resizes, `+ Ctrl` switches workspace. Keep new nav binds on it.
- `.gitignore` is a whitelist: tracking a new config means adding its `!/<entry>` line. Never track what a program writes itself (app state, lock files, caches).
- `scripts/keybinds/keybinds-sheet.sh` is the one parser of `keybinds.lua`; never hand-write rows. Each one-line `hl.bind(...)` carries a trailing `--` label; `tst_Overlay` fails if the overlay would elide it, so shorten the label.
- `docs/keybindings.md` is **generated** by `scripts/docs/generate-keybindings.sh`: never hand-edit it, and regenerate after touching `keybinds.lua`. `scripts/lib/hypr-vars.sh` derives which variables stay unresolved from `apptype.lua`; never write that list by hand.
- `docs/README.md` is the one index of the docs: a new page under `docs/` gets a line there. A fact lives on one page: use in `features/`, everything else in `internals/`, with a link between them. `test/test-doc-links.sh` fails on an unlisted page or a relative link whose file or heading is gone.
- Doctor checks derive every target from tracked files; never hand-write a list of paths, binaries or packages.
- Check modules never run loops in a pipeline (`cmd | while read`): use `while read ...; do ... done < <(cmd)`. The harness fails the suite on it.
- Use `git ls-files -z` with `while IFS= read -r -d ''`, never plain `git ls-files`.
- `scripts/doctor/` and `docs/` are excluded from the doctor's literal-path scan.
- `./test.sh` discovers suites: a tracked `run-tests.sh`, or a `test-*.sh` in a directory with none, is an entry point; naming a file that way is the whole of adding one. A check whose binary is absent prints `skip: <what> (<why>)`, never `pass`; `test.sh` counts those lines and `TEST_STRICT=1` (CI) fails them.
- Every pointer area (`MouseArea`, `TapHandler`) in a `quickshell/<app>/*.qml` is a named control (`Accessible.role`, `.name` and an `.onPressAction` that checks `enabled`, on the item that owns the action) or opens with `// a11y: not a control` on its line; `quickshell/test-accessible.sh` counts both per file.
- A QML `Text` that shows a value from outside the repo (an event, a network, a device, a player, an error) sets `textFormat: Text.PlainText`; `quickshell/test-plain-text.sh` checks the known fields.
- `test/test-secrets.sh` fails the commit when a tracked file holds something shaped like a credential.
- `scripts/hooks/pre-commit` passes staged paths to `test.sh --for` and runs checks in a snapshot of the staged tree, never against unstaged files.

## Doctor architecture (`scripts/doctor/`)

`doctor.sh` sources `scripts/doctor/lib.sh` and one `checks/<name>.sh` per concern. Each module exposes one public `check_<name>` plus prefixed private helpers, and every host probe sits in its own tiny function so tests can stub it. `ok` is printed only when a check found nothing at all, and every path in a fix hint goes through `doctor_q`. Module tree, helper prefixes and reserved names: `docs/internals/doctor.md`; read it before adding or changing a check.
