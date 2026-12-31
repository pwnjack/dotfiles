# Lock and login screens

One view with two hosts.

| Part | What it is |
|---|---|
| `quickshell/greet/` | The view: clock, password field, on-screen keyboard, strip. Plain Qt Quick, because SDDM loads it too: no Quickshell import. `model.mjs` decides, the QML draws. The comment at the top of `View.qml` lists what a host answers. |
| `quickshell/lock/` | The lock screen: `WlSessionLock`, PAM, players, layouts from Hyprland |
| `sddm/login/` | The SDDM theme: the greeter's `sddm`, `keyboard`, `userModel` and `sessionModel` |
| `scripts/hyprland/lock.sh` | The one lock path, and what watches the lock screen |
| `sddm/setup-theme.sh` | Previews, installs and removes the theme |

## Never locked out

The new lock is used only when `options/quickshell-lock` says `enabled` (the default). `lock.sh`
then stays as its watcher and starts hyprlock when the new screen

- ends with anything but exit code 10, or with 10 while Hyprland still says locked;
- has not covered every monitor after 3 s (`LOCK_DEADLINE_MS`), which with
  hyprlock's own start stays inside logind's 5 s before a suspend;
- misses three calls in a row, 10 s apart (`LOCK_WATCH_SECONDS`): it froze.

It exits with 11 by itself when PAM cannot run or Hyprland takes the lock away.
`misc:allow_session_lock_restore` lets hyprlock take over a lock whose owner
died; the session is never open in between. Hyprland may refuse hyprlock for a
moment until it has noticed, so `lock.sh` tries until the session is open. What
the screen said is in `~/.cache/lock/session.log`.

The guard is process based, like the one for hyprlock: `pgrep` has to match the
whole command line, so an editor with the file open is no lock. The IPC target
has one function, `status`. Never add one that unlocks. `settings.watchFiles` is
off: updating the dotfiles must not reload a screen that is locked.

## The movement

Hyprland normally draws nothing behind a lock surface. `misc:session_lock_xray`
makes it draw the desktop, so the lock's surface starts transparent, blurs in over the real
windows, and does the reverse on the way out. `lock.sh` switches it on before the
start and off at the end, whatever happened; the screen itself switches it off
as soon as it has opened, by a timer and not by a frame, so a monitor that is
off cannot keep it on. Killed in that moment, Hyprland shows its own "lock screen
died" picture, not the desktop.

`--at-once` skips the opening and never switches it on. hypridle's `lock_cmd` uses it,
because it runs before sleep: waking up must not show the desktop first.

The clock starts from the [desktop clock](desktop-clock.md) and lands on it: same
`Clock.qml`, same place (`SPOT`). `landing()` answers null when the clock is off, on another monitor
or under a window, and then it fades. The screen hides the desktop clock while it draws
its own; `lock.sh` shows it again if the screen could not.

It leaves only after Hyprland says the session is open. Closing the connection
right after asking for the unlock reads as a lock screen that died.

## The password

- PAM service `hyprlock`, so the same rules and the same `pam_faillock` count.
- After a refusal `faillock --user` and `faillock.conf` go through
  `blockedUntil()` for the countdown. While it runs they are read again every 5 s, so
  `faillock --user NAME --reset` from another terminal opens the field at once.
- The password goes to PAM only: no argument, file, log or IPC.
- The fingerprint check is a second PAM conversation with its own service file,
  `quickshell/lock/pam/fingerprint`, started only when `fprintd-list` names a finger.
  It has not been tried with a real reader.
- `--grace N` (the idle lock): a key or a real pointer movement opens without a
  password, by wall clock.

The field is on the main monitor, or on all of them without one. Keys typed
while the pointer is on another monitor go to the same password.

## The login theme

`setup-theme.sh install` copies `sddm/login` with its links resolved, loads the copy
offscreen with `sddm-greeter-qt6 --test-mode` and installs it only when the theme
itself says it is ready. SDDM falls back to its built-in screen when `Main.qml`
does not load; that works only for errors it can see, so everything is imported
directly and nothing through a `Loader`. It writes `Current=` in `/etc/sddm.conf`
and keeps the file from before as `/etc/sddm.conf.before-dotfiles-login`.

`install.sh` runs `setup-theme.sh auto`: install or renew. It does nothing without
SDDM, when another theme was picked since, or after `remove`, which leaves
`~/.local/state/dotfiles/login-theme-off` behind (`--for-now` does not).

The greeter cannot read a home. `sddm/apply_wal_colors.sh` renders
`~/.cache/wal/login.conf`, and the root helper of the [wallpaper sync](sddm.md)
copies the lines it knows, each checked against a pattern, to the theme's
`theme.conf.user`. A new setting needs a line in the render script, in
`login_settings` and in `sddm/login/theme.conf`; the test compares the three.

SDDM ends the greeter as soon as the session starts, so the landing is cut off there.

## Tests

`quickshell/greet/test`, `quickshell/lock/test`, `scripts/hyprland/test-lock.sh` (hyprlock),
`scripts/hyprland/test-lock-screen.sh` (every way the new one can fail),
`sddm/test-setup-theme.sh`.
