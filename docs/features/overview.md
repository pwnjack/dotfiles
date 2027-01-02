# Workspace overview

Every workspace and every window at a glance, to find one, go to it, or move
things around.

Hold `Super + Tab`. The desktop shrinks into the middle of the screen, with all
the workspaces in a row above it. A quick tap of `Super + Tab` still steps to
the next window, as before, and `Super + Shift + Tab` to the previous one.

![The overview with the workspaces in a row above the current one](../../screenshots/overview.webp)

| Do this | To |
|---|---|
| `←` `→`, the mouse wheel, or `1` to `0` | Look at another workspace |
| `Tab`, `Shift + Tab`, or `Super + Tab` again | Choose a window |
| `Enter`, or a click | Go to the chosen window or workspace |
| Type | Find a window by its title or program, on every workspace |
| Drag a window onto a workspace above | Move it there |
| Middle click, or `Delete` on the chosen window | Close it |
| `Esc` | Leave the search, then go back to where you were |

A click on a small workspace shows it; a second click goes there. While you hold
a window, the row offers one empty workspace more.

## Live previews

The windows of the workspace in the middle keep moving in the overview. If that
makes it slow, it notices and shows still pictures until the next login. To
always have stills, switch off **Live previews in the overview** on the Windows
page of the [settings panel](settings-panel.md) (`options/overview-live`).

It uses the desktop's own colours, corners and animation switch: with animations
off in the settings, it opens without moving.

[How it is built](../internals/workspace-overview.md)
