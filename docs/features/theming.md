# Automatic theming

Change the wallpaper and the desktop recolours itself. Pick one with the
[carousel](wallpaper-carousel.md) (`Super + Ctrl + W`), or press
`Super + Shift + W` for a random one.

The same desktop and the same media card with two wallpapers:

| | |
|---|---|
| ![A night wallpaper gives pink accents](../../screenshots/theming-1.webp) | ![A sunset wallpaper gives blue accents](../../screenshots/theming-2.webp) |

## What it colours

Colours apply to Hyprland, Hyprlock, Waybar, Rofi (text and borders), notifications,
Ghostty, Strata, cava, btop, Neovim, the Starship prompt, the desktop clock, the
search bar, the settings panel and the other cards and overlays,
Vesktop (Discord), Zen Browser and Spotify (through Spicetify; see
[Spotify](spotify.md)); fastfetch and bat follow the terminal palette.

## Palette

Appearance's Palette section controls how matugen draws colours from the
current wallpaper. Each style is a tile showing the colours it would give:

- **Palette style:** Tonal spot (default), Vibrant, Expressive, Content, Fidelity,
  Neutral, Monochrome, Rainbow or Fruit salad.
- **Contrast:** Reduced (−0.5), Standard (0, default), Medium (0.5) or High (1).
- **Source colour:** Most saturated (default), Least saturated, Darkest,
  Lightest or Brightest.

These save `options/theme-scheme`, `options/theme-contrast` and
`options/theme-prefer`. Each change regenerates the palette for the current
wallpaper and recolours the desktop, the open panel included. If generation
fails, the panel restores the previous
option and regenerates it, showing the last diagnostic line. Once generation
succeeds, component reload failures keep the new option and palette. If no
current wallpaper is recorded, change the wallpaper once before using these
controls.

Terminal red, green and the other chromatic ANSI colours always use tonal
spot at standard contrast, with the same wallpaper and source-colour choice.
Background, foreground and desktop colour roles follow the selected style
and contrast. Error messages use matugen's error colour.

How see-through the panels are is a separate choice, [Panel
background](settings-panel.md#solid-or-glass).

If the colours look wrong, see
[Troubleshooting](../maintenance.md#troubleshooting). The pipeline, each
component and how to add one are in [how it is built](../internals/theming.md).
