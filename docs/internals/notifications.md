# Notifications and the password prompt

How to use them: [notifications.md](../features/notifications.md).

| Piece | Job |
|---|---|
| `scripts/hyprland/notifications.sh` | The one owner: starts the Quickshell pair or SwayNC and mate-polkit, restarts, falls back, feeds the bar's bell |
| `quickshell/notifications/shell.qml` | Owns `org.freedesktop.Notifications` and the polkit agent, the entries and the windows |
| `quickshell/notifications/model.mjs` | Decides what a notification says, how long it stays, how the list groups, the bell's line, the prompt's hint |
| `Popups.qml`, `Popup.qml` | The popups |
| `List.qml`, `Group.qml` | The list |
| `Mark.qml`, `Picture.qml`, `Extras.qml`, `NoticeButton.qml`, `CloseButton.qml` | What popups and the list share |
| `Prompt.qml` | The password prompt, around the lock screen's `greet/PasswordField.qml` |

## Who is in charge

`options/quickshell-notifications` decides: `enabled` (the default) is this one.
Everything that used to call `swaync-client` calls `notifications.sh`.

- **`run`** comes from `autostart.lua` and stays as the supervisor. `respawn.sh`
  cannot do it: it finds a daemon by process name, and every panel is `qs`. A clean
  end is final. After three deaths in 30 seconds it writes
  `$XDG_RUNTIME_DIR/notifications/fell-back`, keeps the last output in
  `failed.log` and starts SwayNC and mate-polkit through `respawn.sh`. That covers a
  Quickshell that cannot start at all, so somebody always answers both.
- **`apply`** switches over in the running session (the settings panel calls it).
  A polkit agent serves the login session it was started in, so `apply` from SSH
  gives a prompt that nobody sees.
- **After an update, before the next login**, SwayNC still runs: `toggle` tries the
  new one first and then `swaync-client`.
- SwayNC's D-Bus activation would start it for a notification sent before ours owns
  the name. `systemd/user/swaync.service.d/respawn.conf` runs `hold`, which waits for
  ours and then skips it; D-Bus keeps the early notification for the new owner.
- Both packages stay installed. They are the way back, and older versions of this
  repo start them directly.

## Rules

- **It follows `swaync/config.json`** (position, times, widths), so the settings
  page has one set of rows. SwayNC's popup width includes its margins: 28 less here.
- **The processor draws it** (`QT_QUICK_BACKEND=software`), for the reason the
  [desktop clock](desktop-clock.md) gives. So no `MultiEffect`, no layers and no
  masks: `Picture.qml` rounds a picture with a thick border over its corners. A
  `Canvas` could clip, but it keeps the file at full size in memory.
- `MALLOC_CONF` also sets both decay times to 0. An idle jemalloc never returns
  freed memory otherwise, and one large screenshot would stay for the day.
- **It never reloads itself** (`Quickshell.watchFiles = false`): an update would
  empty the list. Changes to its code show after the next login, or
  `notifications.sh apply` off and on.
- **Text is plain text.** Apps send markup whether or not it is announced;
  `plain()` drops the tags. Pictures load from this machine only.
- Quickshell hands over `notify-send -i name` as `image://icon/name`, and a path the
  same way. `looks()` sorts that out.
- A popup that times out is not closed on the bus: its buttons must still work from
  the list. Only a `transient` one is.
- A notification an app changes in place shows again, unless it has a progress
  value and was put away.
- Style types come from `greet/style`, not `style`: the
  [second link to a real folder knows no types](style.md#two-panels-in-one-process).
- **Nothing over IPC can answer the prompt.** `status` tells only that one is open.
  The password lives in one property until it is sent, and is never logged.
- The field sends an empty text for `Esc`; on an empty field that means cancel.
- The bell is `tail -F` on a file in the runtime directory, so nothing polls.

## Memory

On the virtual desktop, after login and idle (PSS):

| | MB |
|---|---|
| SwayNC, drawing with the processor | 44 |
| mate-polkit | 10 |
| This one, before anything arrived | 26 to 30 |
| After popups and the list | 38 |
| With two large pictures in the list | 47 |

With a graphics card SwayNC draws through it and takes more; this one does not change.

## Checks

- `bash quickshell/notifications/test/run-tests.sh` (model and offscreen views)
- `bash scripts/hyprland/test-notifications.sh` (who starts, the switch, the fallback)
- `qs -p ~/.config/quickshell/notifications/shell.qml ipc call notifications status`:
  `passwordPrompt` is true when it is the registered polkit agent.
- `pkexec id` in a terminal shows the prompt.
