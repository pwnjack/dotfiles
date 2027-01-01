# Maintenance

## Checking the setup

```bash
./doctor.sh          # validate the live system
./doctor.sh --help   # usage
```

`doctor.sh` reports and never modifies anything. Every check derives its
targets from tracked files — git's symlink modes, Lua `require()` calls,
`hl.exec_cmd()` targets in keybinds and autostart, and the package arrays in
`install.sh` — so adding a keybind or an autostart entry extends coverage
automatically. There is no list to keep in sync.

| Severity | Meaning | Exit code |
|----------|---------|-----------|
| `ERROR` | The session is broken or will break on next login | exits 1 |
| `WARN` | Degraded — a keybind does nothing, a daemon did not start | exits 0 |
| `INFO` | Tidiness — orphaned config, package drift | exits 0 |

[doctor.md](internals/doctor.md) lists what each check module covers.

The pre-commit hook (`scripts/hooks/pre-commit`, activated by `install.sh` via
`core.hooksPath`) runs `shellcheck` and the suites covering the staged files;
bypass it with `git commit --no-verify`. `./test.sh` runs every suite and
`./test.sh --list` prints them. The Quickshell suites need Qt's
`qmltestrunner`, the model suites Node.js (built-in TypeScript support and
module hooks) and the install, hook and theming fixtures Python 3; a missing
one prints `skip:`, which `TEST_STRICT=1` fails. How suites are discovered and
how the hook builds its snapshot are in
[conventions.md](internals/conventions.md).

GitHub Actions runs the same checks on every push to `main` and every pull
request (`.github/workflows/tests.yml`): `shellcheck -S warning` on every
shell script, then `TEST_STRICT=1 ./test.sh` in an Arch Linux container, from
a copy of the repo at `~/.config` and as an unprivileged user. `.shellcheckrc`
makes shellcheck follow every `# shellcheck source=` line, so a variable a
sourced helper sets needs no disable comment. The doctor stays local, since
it inspects the running desktop.

A second workflow, `.github/workflows/install.yml`, runs `install.sh` as a new
user would, in an Arch container with only git and sudo, and fails on an
unexpected warning, a dangling symlink, a config Hyprland rejects, a doctor
ERROR or a second run that changes anything. It skips changes that only touch
docs or screenshots. To run it here (it downloads several GB):

```bash
docker run --rm -v "$PWD:/src:ro" archlinux:latest \
    bash /src/scripts/ci/clean-install.sh /src
```

Add `-e CLEAN_INSTALL_AUR=1` before the image name to install the AUR packages
too, which takes much longer. The graphical session itself is not covered.

Arch moves whether or not this repo does, so `.github/workflows/upstream.yml`
runs those checks every Monday against that day's packages, with the AUR
packages included in the clean install, and
`scripts/upstream/check-packages.sh`, which looks up every package `install.sh`
asks for in the Arch repos and then the AUR. When a weekly run fails it opens
an issue titled "Weekly upstream check failed", or comments on the open one.
A pull request that touches the package list runs the package check too. To
start a run by hand, use **Run workflow** on the workflow's Actions page. GitHub
switches off scheduled runs in a public repository after 60 days without
activity; the same page turns them back on.

## Troubleshooting

**Colours not updating after `generate-palette.sh`:** the generator writes
the palette inputs; components update when the palette is fanned out.
Changing the wallpaper with the carousel or `Super + Shift + W` does this for
you; after generating a palette manually, run:

```bash
~/.config/scripts/theming/apply-wal.sh
```

**Colours look wrong everywhere:** rebuild the palette from the current
wallpaper and apply it everywhere:

```bash
~/.config/scripts/hyprland/wall.sh
```

Running Ghostty and btop windows reload the new palette by themselves.

**Palette symlink broken:** `./doctor.sh` names the missing palette or component
output. A missing Hyprland palette (`~/.cache/wal/colors-hyprland.conf` or
`.lua`) is an ERROR; a missing `~/.cache/wal/colors` or `roles` is a WARN,
because components fall back to the built-in palette. Change the wallpaper
(`Super + Ctrl + W`), or run `generate-palette.sh` on any wallpaper and then
`apply-wal.sh` as above.

**Waybar issues:** press `Super + Shift + B`, which reloads the bar and starts
it if it is not running.

**Notifications or the password prompt stopped:** run
`~/.config/scripts/hyprland/notifications.sh apply`. To use SwayNC instead, see
[going back to SwayNC](features/notifications.md#going-back-to-swaync).

**Screen does not lock when idle:** the session daemons are supervised by `respawn.sh`, so restart them through it rather than
by hand (a hand-started copy is unsupervised). Stop the old copy first, since
the wrapper bows out while one is running, and detach the wrapper so closing
the terminal does not end it:

```bash
pkill -x hypridle; setsid -f ~/.config/scripts/hyprland/respawn.sh hypridle
```

**Logs:**

```bash
# Hyprland log
cat "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.log"

# User services (ssh-agent, PipeWire, …) this boot
journalctl --user -b
```

More help: the [Hyprland wiki](https://wiki.hyprland.org).
