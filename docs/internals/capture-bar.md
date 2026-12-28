# Capture bar, recording and locking

Contract (full behaviour, options, lock rules and troubleshooting: [capture.md](../capture.md)):

- `quickshell/capture/shell.qml` is the strip, started by `scripts/hyprland/capture-bar.sh`; `model.mjs` is the pure model. Modes are `screenshot`, `text`, `record`, cycled by `Tab` and `Backtab` in the model; the bar launcher accepts `text` as a mode too. [The strip](../capture.md#the-strip).
- `scripts/capture/record.sh` is the only driver of gpu-screen-recorder; it identifies its process by pid plus `/proc` start time (`since` in `recording.json`) and serialises stops with a flock. `scripts/hyprland/screenshot.sh` is the only screenshot command.
- Since Hyprland 0.57 a named or special workspace has an `address` but no `id` in `hyprctl -j`. `record.sh` matches windows to visible workspaces by address; hyprshot's window picker still filters by id and fails on the first one missing, so `screenshot.sh window` hands it a `hyprctl` function that fills the ids in. Drop that function once hyprshot copes.
- `scripts/hyprland/lock.sh` is the only lock path, and it locks first: hyprlock starts at once and `record.sh stop` runs detached, because logind's `InhibitDelayMaxSec` is 5 s. Its guard fails closed (`flock -w 1`; only a running same-user hyprlock skips locking), and hypridle needs `inhibit_sleep = 3` because lock.sh's path lacks the string "hyprlock". [Pieces](../capture.md#pieces), [Recording](../capture.md#recording), [Lock and suspend](../capture.md#lock-and-suspend).
- `scripts/capture/read-text.sh` is the only place that decodes (zbarimg, then tesseract). [Copying text or a QR code](../capture.md#copying-text-or-a-qr-code).
- The strip writes only `options/capture-*`, synchronously (`blockWrites`). [Options](../capture.md#options).
- `scripts/capture/toast.sh` holds the shared saved toast and `open_toast`, the detached Open-only toast `read-text.sh` uses for a copied link. [Recording](../capture.md#recording).

## Test timing overrides

Recording subprocess tests can override `CAPTURE_START_WAIT` (0.5 s),
`CAPTURE_TICK_WAIT` and `CAPTURE_COUNTDOWN_WAIT` (1 s each), and
`CAPTURE_STOP_POLL_WAIT` and `CAPTURE_DISCARD_POLL_WAIT` (0.1 s each).
These defaults preserve production timing; the countdown still uses its
wall-clock deadline. The existing `CAPTURE_STOP_WAIT` controls the stop loop's
budget (10 s with the default poll interval). Tests shorten polling and fake
save delays, and wait for stop markers to be consumed before counting toasts.
