# Desktop basics

The small things that have no page of their own. Every shortcut is in
[keybindings.md](../keybindings.md), or press `Super + H`.

## Windows and workspaces

`Super + Q` or `Super + W` closes a window and `Super + L` locks the screen.

Navigation follows one rule: **every window and workspace binding carries `Super`**,
so `Alt`/`Ctrl` + arrows always reach the focused app (browser back/forward,
shell word jumps, editor line moves, TUI prompts). On the arrows, `Super` alone
moves focus, `+ Shift` moves the window, `+ Alt` resizes it, and `+ Ctrl`
switches workspace (`+ Ctrl + Shift` takes the window along). Ghostty's own
`Ctrl + Enter` fullscreen is unbound; `Super + F` is the one fullscreen key.

## Colour picker

The **colour picker** (`Super + Shift + C`) copies the selected screen pixel as
a lowercase hex value and sends a notification.

## Clipboard history

`Super + C` opens the clipboard history in Rofi: pick an entry to copy it
again, or **Clear history**. The same from a terminal:

```bash
~/.config/rofi/clipboard.sh
```

## Idle lock

The **idle lock** engages after 30 minutes without input and the displays turn
off after an hour (the Power page changes both). For five seconds after an idle
lock, a key press or a mouse move dismisses it without a password; `Super + L`,
the power menu and suspend ask at once.

## AI sidebar

The **AI sidebar** (`Super + A`) opens aichat in a narrow Ghostty window on its
own special workspace; its API key comes from `~/.config/.env` (see
[API keys](../customise.md#api-keys-and-environment-variables)).

## The bar

`Super + Shift + B` reloads Waybar (and starts it if it is not running);
`Super + Alt + B` shows and hides it.
