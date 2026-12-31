# Workspace overview

`quickshell/overview/`, hidden from login on in the process it shares with the
search bar, which `scripts/hyprland/resident.sh` starts and renews
([why](search-bar.md#it-stays-running)). A fault in one takes the other down
until the next press starts both again. What it does for the user is in
[its feature page](../features/overview.md).

| File | Role |
|---|---|
| `model.mjs` | Decides everything: what `hyprctl` said, where each thing belongs, what is under the pointer. Pure, tested with node |
| `Overview.qml` | Draws it and moves it. One clock for everything on screen |
| `Mover.qml` | Something with a place: drawn between where it was and where it goes |
| `WindowCard.qml`, `SmallDesktop.qml`, `Key.qml` | A window, a workspace of the row, a key hint |
| `OverviewRoot.qml` | The controller: reads Hyprland, takes the pictures, dispatches |

## It starts as the desktop

With `open: false`, `layout()` returns the desktop itself: same places, corners
(`decoration:rounding`), borders and wallpaper. The surface shows that copy
first, so the swap from the real windows is not seen, and only then moves.
Compared on a virtual screen, copy and desktop differed only by the text cursor
of the window that lost the focus.

- It waits for the pictures of the current workspace, 100 ms at most, and for
  its own first painted frame (`drawn`): a movement must not start before it can
  be seen. A window without a picture is a plate with its icon.
- `no_anim` in `rules.lua`: Hyprland's layer fade would show the swap.
- The surface lies beside the bar. A second one on the background layer,
  `overview-backdrop`, fades the same blurred wallpaper in behind the bar.
- Going to another workspace, the copy stays 200 ms longer, until Hyprland's own
  slide has ended behind it.
- A picture holds only the window. Behind a see-through one the wallpaper is
  drawn blurred, as Hyprland does; the match is by eye, not exact.

## Pictures

`ScreencopyView` with a toplevel as its source: a still each, the current
workspace first, the others once the opening has ended. A window that changes
size is taken again. The small desktops copy the large pictures.

With `options/overview-live` the workspace in the middle is live while nothing
moves. `tooSlow()` judges 40 frames at a time: past one and a half refreshes on
average, `previewsStopped` keeps the stills until the next login or until the
switch is set again: `resident.sh renew` hands it on.

The wallpaper stays decoded between openings (the `Instantiator` in
`OverviewRoot.qml`). Qt shares a decoded picture only between images that agree on
source, `sourceSize` **and** `fillMode`: when one differs, each opening decodes
the full picture again.

## Super+Tab

`hypr/config/software/overview_tab.lua`. The press steps at once; a timer asks
`hl.is_key_down("Tab")` after 180 ms, and once more 20 ms later, because after a
slow frame the first timer runs before a release that is already waiting.
`Esc` after it undoes the step (`focusBefore`).

## Changes while it is open

Hyprland's events and every action lead to one more `hyprctl --batch` read, and
what it says replaces what was guessed. A window that refuses to close comes
back that way. While one is dragged, updates wait.

## Checking it

`scripts/hyprland/overview.sh status` says how the last opening went, without
window titles: `readyMs` until it began to move, `slowestMs` for the slowest
frame of `frames`, and whether live previews were stopped. Ask within 20 s of
closing it: a renewed process starts from nothing.

`test/tst_Overview.qml` runs the real view with a stand-in controller;
`hypr/test/test-overview-tab.sh` the key; `scripts/hyprland/test-resident.sh`
the launcher.
