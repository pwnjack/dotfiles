# Capture bar

Screenshots, screen recording, and copying text or QR codes off the screen.

![The capture strip on Screenshot](../../screenshots/capture.webp)

| Keys | Does |
|---|---|
| `Super + Shift + S` | Open the capture strip on Screenshot |
| `Super + Shift + R` | Open it on Record; while recording, stop and save |
| `Super + S` | Screenshot a region, saved to a file |
| `Super + Alt + S` | Screenshot a region and annotate it |
| `Super + Shift + T` | Copy the text or QR code in a region |

In the strip, `Tab` moves between Screenshot, Text and Record.

## Screenshots

Pick a region, a window or the whole screen, with an optional delay. **Freeze**
holds the picture still while you select. Files go to `~/Pictures/Screenshots`,
and the notification can open the file or show it in its folder.

**Annotate** opens the shot in swappy; the result is saved with an `_annotated`
suffix. swappy reports success by closing, so you can save *or* copy one
annotation, not both.

## Copying text or a QR code

Drag over it. A QR code or barcode is read first, then text, in English and
Italian. The result goes to the clipboard, and a single link also gets an Open
button.

## Recording

Record a region, a window or the whole screen, with desktop audio, the
microphone or both. A red timer on the bar shows it is running: click it, or
press `Super + Shift + R`, to stop. During a delay the timer is amber, and a
click cancels. Files go to `~/Videos/Recordings`.

- A window recording keeps the window's position at the start; it does not
  follow the window if you move it.
- A very small region can fail to record.
- Locking, suspending, logging out or shutting down (from the power menu) saves
  a running recording.

The strip remembers your choices on this machine. How it works, and each option
file, is in [how it is built](../internals/capture-bar.md).
