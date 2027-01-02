# Native workspace module

The workspace dots are one native Waybar module, `waybar/workspaces/` (C,
GTK3/cairo, Waybar CFFI ABI 2), drawn on one canvas from one animation clock.

- `model.c` (state, parsers), `anim.c` (groups, curves, layout) and `render.c` are pure and tested headless; `hypr.c` speaks Hyprland's sockets directly and is tested against fake sockets, connecting and writing each command synchronously and reading only the reply async ([Things learned the hard way](#things-learned-the-hard-way)); `module.c` is the GTK glue and must export all five `wbcffi_*` functions, because Waybar calls `update` and `refresh` unconditionally.
- `scripts/waybar/build-workspaces.sh` builds out of tree (never inside the repo) into `~/.local/lib/waybar/workspaces.so` and renders `~/.local/state/waybar/workspaces.jsonc` with the absolute `module_path`, because Waybar `dlopen`s that string verbatim. A content stamp beside the library (`<lib>.sha256`, a hash of the sources, Makefile and script) decides whether a rebuild is needed; `--check` compares only and exits 0 current / 1 stale or missing, which is what `doctor.sh` uses. [How it gets built](#how-it-gets-built).
- Colours and insets stay in `style.css` (`#workspaces`, `.active`, `.numbers`); sizes live in `anim.c`.
- `scripts/hooks/post-merge` (`post-checkout` links to it) runs the build in the main worktree only, so a pull never leaves a stale library. The way back to the CSS dots (tags `workspaces-css` and `workspaces-native`, `git revert -m 1`): [The way back](#the-way-back-to-the-css-dots).

## Workspace addresses

Since Hyprland 0.57 a workspace is identified by its address: a numbered one
by its number (its JSON object also carries an integer `id`), a named or
special one by a name that is never a number, with no `id` at all. `model.c`
gives an address that is not a whole number no slot, in `j/workspaces`,
`j/activeworkspace` and the `workspacev2` / `focusedmonv2` events alike. A
`workspacev2` payload with more than one comma cannot be split reliably (either
half may hold one), so it asks for a snapshot instead. A snapshot that Hyprland
does not answer in time is asked for again two seconds later, for as long as the
event connection is up. An
object with neither an `id` nor an `address` is malformed and still rejects
the reply: the module keeps its last state, so a reply rejected for a
legitimate shape leaves stale dots.

## Keyboard stepping

`hypr/config/software/workspace_step.lua` implements Super+Ctrl+arrow stepping and keeps it bounded to the dot row, as scrolling over the module is.

## Why it is native

The workspace dots on the bar are a compiled Waybar CFFI module,
`waybar/workspaces/` (C, GTK3/cairo). It replaced ten CSS-animated custom
modules whose animation could not be made pixel-exact (GTK rounds each
animating `min-width`, so neighbours wobbled by 1 px, and separate processes
landed their updates up to tens of ms apart). The native module draws every dot
on one canvas from one animation clock: the leaving pill contracts while the
arriving dot stretches, both amounts from the same clock, so the row's width is
exactly constant. It is the only compiled
component in the repo, and that has a cost — the next two sections are what
that cost is and how to remove it.

## How it gets built

| When | What runs | Result |
|---|---|---|
| Fresh install | `install.sh` installs `gcc make pkgconf gtk3 json-glib`, then runs `scripts/waybar/build-workspaces.sh` | `~/.local/lib/waybar/workspaces.so` and the `~/.local/state/waybar/workspaces.jsonc` include. A failed build is a warning; the install continues. |
| `git pull`, branch switch | `scripts/hooks/post-merge` (`post-checkout` is a symlink to it) re-renders the machine-state overlay, then runs the build script | A hash check when nothing changed; a rebuild when the sources did. Restart Waybar to load it. |
| Anything else | `./doctor.sh` | Reports a missing or stale library and the command that fixes it. |

The hooks are active because `install.sh` sets `core.hooksPath scripts/hooks`.
They build only in the main worktree: the library path is shared, and a linked
worktree must not replace the live bar's library.

A running Waybar keeps the library it loaded. A rebuild takes effect on the
next start (`killall waybar; scripts/waybar/waybar.sh`, or log in again).

## The way back to the CSS dots

Two tags mark the switch:

- `workspaces-css` — `main` just before the native module was merged: the CSS
  dots, with the 1 px wobble, no compiler needed.
- `workspaces-native` — the merge commit that brought the module in.

To drop the module:

```bash
cd ~/.config
git revert -m 1 workspaces-native   # one commit that undoes the whole merge
```

If later commits touched the same files (`waybar/style.css`,
`waybar/config.jsonc`, `install.sh`, `CLAUDE.md`, `scripts/hooks/post-merge`
are the likely ones), the revert stops on conflicts. Resolve each one by keeping the later change and
restoring the CSS-era workspace parts; `git diff workspaces-css
workspaces-native -- <file>` shows exactly what the merge changed in that file.

Then remove what the build left outside the repo and restart the bar:

```bash
rm -f ~/.local/lib/waybar/workspaces.so ~/.local/lib/waybar/workspaces.so.sha256 \
      ~/.local/state/waybar/workspaces.jsonc
killall waybar; ~/.config/scripts/waybar/waybar.sh
```

Keep `scripts/hooks/post-merge` (it also re-renders the machine-state overlay;
without the build script it skips the build). The revert removes the doctor
check and the five build packages from `install.sh`'s list; the packages
themselves stay installed until removed with pacman.

## Things learned the hard way

- **Write Hyprland commands synchronously.** Hyprland blocks its main loop from
  `accept()` until the request bytes arrive. An asynchronous write deadlocked
  with Waybar's own synchronous Hyprland calls and froze the compositor for 5 s
  on every window close — and, on monitor wake, long enough for Hyprland to
  kill hyprlock. `hypr.c` connects and writes in one step, as `hyprctl` does.
- **Request a height as well as a width.** The drawing area is what holds the
  bar at 40 px when the taskbar and title are empty; the height is the slot
  plus `#workspaces`' vertical margins in `style.css`.
- **Test with real input.** Closes dispatched through `hyprctl` never triggered
  the freeze; Super+Q did. Under the Lua config, legacy `hyprctl dispatch exec
  …` is a syntax error that does nothing — use
  `hyprctl dispatch 'hl.dsp.window.close()'` and check that it took effect.
