# Search bar

`Super + Space` opens one bar for everything. Type, press `Enter` on the first
result, or move with the arrows.

![The search bar with "wall" typed](../../screenshots/search.webp)

| Section | What it finds | `Enter` |
|---|---|---|
| **Apps** | Installed apps and their shortcuts, such as "New Private Window" | Opens it |
| **Windows** | Open windows, on any workspace | Goes to it |
| **Files** | Files and folders in your home folder, and this setup's own in `~/.config` | Opens it; `Ctrl + Enter` shows it in the file manager |
| **Clipboard** | What you copied, with a preview beside the list | Copies it again; `Shift + Delete` forgets it |
| **Emoji** | Emoji by name or keyword | Copies it |
| **Actions** | Every shortcut that works on its own, and every setting | Runs it, or opens its settings page |

- **All** searches every section at once and ends with a web search in your
  browser. What you open often moves up.
- `Tab` and `Shift + Tab` change section. `Backspace` on an empty field goes back
  to All.
- `Super + C` opens the bar on Clipboard, and `Super + .` on Emoji.
- `Esc`, a click outside or the same shortcut closes it.

## Sums and conversions

Type a sum in All, and `Enter` copies the result: `18% of 240`, `(3 + 4) * 2`,
`sqrt(2)`, `12 km to mi`, `20 C to F`, `100 eur to usd`. Start with `=` when the
bar doesn't take something for a sum. A currency refreshes the exchange rates
over the internet, at most once a day.

## Good to know

- `Super + K` and a keyboard's calculator key open the bar too, ready for a sum.
- **Files** skips hidden files and whatever a `.gitignore` leaves out. With
  nothing typed it lists what changed in the last two weeks.
- **Clear clipboard history** is the last row of Clipboard and asks twice.
- Shutting down, restarting and logging out go through the
  [**Power menu**](power-menu.md), which
  asks first. "Reboot" finds it too.
- If the bar cannot start, the same shortcuts open the older Rofi menus.

[How it is built](../internals/search-bar.md)
