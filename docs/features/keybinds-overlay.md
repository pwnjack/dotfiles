# Shortcuts overlay

`Super + H` shows every keybinding at once, over the desktop, on the focused
monitor.

![The shortcuts overlay](../../screenshots/shortcuts.webp)

- Type to filter: every word has to match the shortcut or what it does.
- `Backspace` deletes a letter, `Ctrl + Backspace` a word, `Ctrl + U` everything.
- `Esc`, a click or `Super + H` closes it.

It reads the shortcuts from `hypr/config/software/keybinds.lua` each time it
opens, so your own bindings appear there too, named by the comment at the end of
their line. The same list as a page: [keybindings.md](../keybindings.md).

[How it is built](../internals/keybinds-overlay.md)
