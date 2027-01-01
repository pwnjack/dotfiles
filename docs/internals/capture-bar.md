# Capture bar, recording and locking

How to use it: [capture.md](../features/capture.md). The contract, with the
details in the sections below:

- `quickshell/capture/shell.qml` is the strip, started by `scripts/hyprland/capture-bar.sh`; `model.mjs` is the pure model. Modes are `screenshot`, `text`, `record`, cycled by `Tab` and `Backtab` in the model; the bar launcher accepts `text` as a mode too. [The strip](#the-strip).
- `scripts/capture/record.sh` is the only driver of gpu-screen-recorder; it identifies its process by pid plus `/proc` start time (`since` in `recording.json`) and serialises stops with a flock. `scripts/hyprland/screenshot.sh` is the only screenshot command.
- Since Hyprland 0.57 a named or special workspace has an `address` but no `id` in `hyprctl -j`. `record.sh` matches windows to visible workspaces by address; hyprshot's window picker still filters by id and fails on the first one missing, so `screenshot.sh window` hands it a `hyprctl` function that fills the ids in. Drop that function once hyprshot copes.
- `scripts/hyprland/lock.sh` is the only lock path, and it locks first: hyprlock starts at once and `record.sh stop` runs detached, because logind's `InhibitDelayMaxSec` is 5 s. Its guard fails closed (`flock -w 1`; only a running same-user hyprlock skips locking), and hypridle needs `inhibit_sleep = 3` because lock.sh's path lacks the string "hyprlock". [Pieces](#pieces), [Recording](#recording), [Lock and suspend](#lock-and-suspend).
- `scripts/capture/read-text.sh` is the only place that decodes (zbarimg, then tesseract). [Copying text or a QR code](#copying-text-or-a-qr-code).
- The strip writes only `options/capture-*`, synchronously (`blockWrites`). [Options](#options).
- `scripts/capture/toast.sh` holds the shared saved toast and `open_toast`, the detached Open-only toast `read-text.sh` uses for a copied link. [Recording](#recording).

## Pieces

| Piece | Job |
|---|---|
| `quickshell/capture/` | The strip. `model.mjs` is the pure model; `Strip.qml` draws it; `shell.qml` owns the window, IPC and the option files. Exits on close. |
| `scripts/hyprland/capture-bar.sh` | Launcher. `record` while recording stops instead. |
| `scripts/capture/record.sh` | Drives gpu-screen-recorder. State in `$XDG_RUNTIME_DIR/capture/recording.json`, recorder log in `gsr.log` beside it. |
| `scripts/hyprland/screenshot.sh` | The screenshot command (hyprshot): `screen`, `window`, `region`; `--annotate` opens swappy, `--text` reads the shot. |
| `scripts/capture/read-text.sh` | Reads a PNG on stdin: a QR code or barcode first, otherwise text. Copies the result and posts the toast. |
| `scripts/hyprland/lock.sh` | Locks, then saves a recording in a detached process. The autologin lock in `startup.sh` goes through it too. |
| Waybar `custom/recording` | Hidden when idle; `interval: once` plus signal 11; click stops (or cancels a countdown). |

## Copying text or a QR code

Super+Shift+T, or the Text tab's Copy text button, runs
`screenshot.sh region --text`: drag a rectangle and hyprshot's raw capture goes
to `read-text.sh`, which tries two decoders in order and stops at the first
that finds something.

1. `zbarimg --raw` reads QR codes and barcodes. Every symbol found is copied
   as encoded, one payload per line with trailing line breaks dropped, and the
   toast says "Code copied";
   a lone `http(s)` link adds an Open action. `--raw` is what keeps a payload
   whole: zbarimg's default `TYPE:payload` lines cannot be told apart from a
   payload line that itself starts with `QR-Code:`.
2. `tesseract`, with English and Italian, reads text. The result is copied with
   trailing whitespace removed, and the toast says "Text copied". If the
   Italian data is not installed, it reads again with English alone.

Every toast shows the first line, cut to 80 characters. A selection with
nothing readable gives "No text found", and a copy that fails (no `wl-copy`, or
no compositor to reach) says "Could not copy to the clipboard" instead of
claiming success; without `tesseract` and without a code
it says "Text recognition needs tesseract" rather than failing silently. A
cancelled selection posts nothing. The image lives in a private temporary file
under `$XDG_RUNTIME_DIR`, removed on exit, and the recognised text only ever
reaches `wl-copy` on stdin and the toast body; the one exception is a lone
link, which the toast's Open action hands to `xdg-open` as an argument.
`--text` and `--annotate` cannot
be combined. Packages: `zbar`, `tesseract`, `tesseract-data-eng` and
`tesseract-data-ita` (`install.sh` declares them).

## The strip

The tabs run Screenshot, Text, Record. Tab steps forward and Shift+Tab back,
both wrapping round. The Text tab always takes a region, so its target buttons
and Annotate are hidden (their space stays, so nothing moves) and Left and Right
do nothing; its controls are the delay and Freeze.

IPC target `capture`: `ping`, `toggle <mode>`, `close`,
`status`, and `run`, a seam for scripted checks that presses the action button
and acts only while the strip is open. Option writes are synchronous
(`blockWrites`), so the script the strip starts reads exactly what it shows.

The capture is started detached, stdio closed, after Hyprland reports the
`capture-bar` layer closed (400 ms fallback if no event arrives). The layer
rules are blur and `no_anim`, so the strip is gone from the screen before the
shot and never appears in it. Button widths are set so that no label is ever
elided, which the offscreen QML test enforces; Annotate is 60 px wide for that
reason.

## Options

One value per file in `options/`, written by the strip the moment a control
changes. `record.sh` reads `capture-rec-target`, `capture-delay`,
`capture-audio` and `capture-mic`, so the keybind and the strip never record
differently; `screenshot.sh` reads `capture-freeze`. `capture-shot-target` and
`capture-annotate` are read only by the strip, which passes target, annotate
and delay to `screenshot.sh` as argv; the Text tab passes `region --text` and
the delay, and shares the Freeze file with Screenshot. The Freeze toggle
(`capture-freeze`) applies to every region or window screenshot, including
Super+S and Super+Alt+S, which ignore the strip's other options by design; a
whole-screen shot has nothing to select and never freezes. The files:
`capture-shot-target`, `capture-rec-target` (`screen|window|region`),
`capture-delay` (decimal seconds, `0` = off, so `08` is 8 s), `capture-freeze`,
`capture-annotate`, `capture-audio`, `capture-mic` (`true|false`).

They are per-machine state, gitignored rather than tracked, so using the strip
never dirties the repo. A missing or invalid file is the default: region
screenshots, full-screen recordings, and every toggle off. The defaults live
in `model.mjs` (`DEFAULTS`) and in the scripts' fallbacks, and the strip
creates a file the first time its control changes.

## Recording

`gpu-screen-recorder -w <monitor> | -w WxH+X+Y -c mp4 -k h264 -ac aac -f 60
-q very_high -cursor yes [-a <audio>] -v no
-o ~/Videos/Recordings/Recording_YYYY-MM-DD_HH-MM-SS.mp4`. Region and window
recordings use `-w WxH+X+Y` because gpu-screen-recorder 6.1.3 deprecates
`-w region -region`. `<audio>` is `default_output` (desktop audio),
`default_input` (the microphone) or both joined by `|`, mixed into one track.
Capture is KMS through `gsr-kms-server`, which needs `cap_sys_admin` (the
package sets it; `doctor.sh` warns if it is lost). No portal dialog.

- **Window** recording records the window's rectangle at the moment you click
  it. Moving the window afterwards is not followed.
- **Region coordinates** are passed exactly as slurp prints them. Untested on a
  scaled monitor (only scale 1 has been tried).
- **Very small regions fail.** NVENC rejected 64x64 and accepted 256x256;
  a tiny selection ends in a "Recording failed" toast.
- **Identity.** A recycled pid is never mistaken for the recorder, and stops
  are serialised. A click that lands on the countdown boundary
  cancels and discards. If the recorder dies mid-recording, a "Recording
  stopped" toast says so and the bar clears; the partial file stays in
  `~/Videos/Recordings` and the toast names it. The same holds for a stop that
  times out and is killed ("Recording not saved", partial file kept). While the file is finalised the
  module reads "saving".
- **Power menu.** Log out, Restart and Shut down (once confirmed) run
  `record.sh stop` first (`session.sh`), bounded to 12 s, so a running recording is saved.
- **Stop** sends SIGINT and waits up to 10 s for the file; the toast offers
  Open and Show in folder. Nothing goes to the clipboard.
- **Saved toasts.** Recordings and screenshots post the same toast
  (`scripts/capture/toast.sh`): Open, and Show in folder, which selects the file
  through D-Bus `FileManager1` (see
  [default-apps.md](default-apps.md)). hyprshot runs with `-s`, since
  its own toast has no actions; a cancelled selection writes no file and posts
  nothing.
- **Waybar.** The module runs once and on signal 11; record.sh sends it on each
  change and once a second while recording, so an idle bar runs nothing. The
  glyph is in `<span size='large'>`, the module carries its own 15 px edges, red
  pill while recording, amber while counting down.

## Lock and suspend

The lock comes first, the save second (a failed or missing save never prevents
the lock), so a clip may end with about a second of the lock screen. A stale
hyprlock of the same user still counts as locked. Which screen it shows, and how
hyprlock backs up the new one, is in [lock-login.md](lock-login.md).
hypridle's `lock_cmd` is `lock.sh --at-once`, and `before_sleep_cmd` runs `loginctl lock-session`, so suspend saves the recording
too. The idle listener (`$lock_timeout`, 30 minutes by default) runs
`lock.sh --grace 5` directly, so the same save happens, and for five seconds a
key press or a mouse move dismisses that lock without a password. Super+L, the
power menu and before-sleep ask for the password at once. hyprlock times the
grace by wall clock, so a suspend inside the window ends it. Sleep waits until
the session is locked. When hypridle is not running nothing would lock before
sleep, so the power menu's Sleep then runs `lock.sh` itself first.

## Testing

- `scripts/capture/test-record.sh`: record.sh against fakes in `scripts/capture/fakes/`.
- `scripts/capture/test-read-text.sh`: read-text.sh against fake `zbarimg`,
  `tesseract`, `wl-copy`, `notify-send` and `xdg-open`, including each missing tool.
- `scripts/hyprland/test-lock.sh`, `test-screenshot.sh`, `test-capture-bar.sh`.
- `quickshell/capture/test/run-tests.sh`: node model tests and offscreen QML tests.
- Live: `record.sh start region 640x360+100+100`, wait, `record.sh stop`, then
  `ffprobe -v error -show_entries stream=codec_name:format=duration -of compact <file>`.

## Test timing overrides

Recording subprocess tests can override `CAPTURE_START_WAIT` (0.5 s),
`CAPTURE_TICK_WAIT` and `CAPTURE_COUNTDOWN_WAIT` (1 s each), and
`CAPTURE_STOP_POLL_WAIT` and `CAPTURE_DISCARD_POLL_WAIT` (0.1 s each).
These defaults preserve production timing; the countdown still uses its
wall-clock deadline. The existing `CAPTURE_STOP_WAIT` controls the stop loop's
budget (10 s with the default poll interval). Tests shorten polling and fake
save delays, and wait for stop markers to be consumed before counting toasts.
