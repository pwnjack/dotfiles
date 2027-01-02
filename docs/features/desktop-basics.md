# Desktop basics

The small things that have no page of their own. Every shortcut is in
[keybindings.md](../keybindings.md), or press `Super + H`.

![The desktop with its bar and clock](../../screenshots/desktop.webp)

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

`Super + C` opens the [search bar](search.md) on what you copied.

## Idle lock

The lock screen itself is on [its own page](lock-login.md).

The **idle lock** engages after 30 minutes without input and the displays turn
off after an hour (the Power page changes both). For five seconds after an idle
lock, a key press or a mouse move dismisses it without a password; `Super + L`,
the [power menu](power-menu.md) and suspend ask at once.

## The bar

`Super + Shift + B` reloads Waybar (and starts it if it is not running);
`Super + Alt + B` shows and hides it.
