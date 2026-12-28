# Wallpaper carousel

`Super + Ctrl + W` opens your wallpapers full-screen. Pick one, and it goes on
every monitor and [recolours the desktop](theming.md).

## Controls

| Input | Action |
| --- | --- |
| Super+Ctrl+W | Open or close on the focused monitor |
| Left / Right, mouse wheel anywhere on the overlay, bottom arrow buttons | Browse |
| Click another card | Select it without applying |
| Enter, click selected card, Apply wallpaper | Apply to all monitors |
| Ctrl+F or Search | Search filenames |
| Enter / Down inside search | Return keyboard focus to the cards |
| Escape or Close | Close; browsing alone never changes the wallpaper |
| Super+Shift+W | Existing random wallpaper action |

Pictures come from the folder set in Waypaper, `~/Pictures/Wallpapers` after a
fresh install. Run `waypaper` for its own picker and to change the folder. A
file with `%` in its name has to be renamed first.

[How it is built](../internals/wallpaper-carousel.md)
