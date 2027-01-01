# The shared style

Every Quickshell panel takes its corners, text sizes, glyph sizes, durations and
curves from one folder, `quickshell/style/`. Before it, eleven panels used 18
animation lengths, 7 ways to ease them and about 20 corner sizes.

- `style.mjs` holds the numbers and one line on what each is for. That file is
  the reference; this page is about using it.
- `Theme.qml` holds the colours and the fixed-width font, and follows them while a panel
  is open.
- `Glide`, `Fade`, `Quick`, `Tint` and `Settle` are the animations. Write
  `Behavior on x { Glide {} }`, not a duration.

## Reaching it

Quickshell loads QML only from a config's own folder, so each panel has a tracked
link `quickshell/<panel>/style` to the folder. Edit the files in
`quickshell/style/`, never through a link. A new panel needs:

```bash
ln -s ../style quickshell/<panel>/style
```

```qml
import "style"                        // Theme, Glide, Fade, Quick, Tint, Settle
import "style/style.mjs" as Style     // Style.radius.control, Style.text.body
```

The numbers are lengths at 1080p. A panel that scales with the screen wraps them
in its own `px()`.

## Choosing

- **Corners** nest from the outside in: `panel`, `group`, `control`, `mark`. A
  shape that is round at any size says `height / 2`.
- **Something moves, grows or opens:** `Glide`. It has the curve and length of
  the bar's workspace dots.
- **Something appears:** `Fade`. **Something leaves, or answers the pointer:**
  `Quick`, or `Tint` for a colour. Leaving is quicker than arriving because
  nobody waits for a thing they dismissed.
- **Several windows make room for one another:** `Settle`. Its curve is
  Hyprland's `wind` from `hypr/config/looks/animations.lua`. It covers almost
  half the way in its first frame, so it is wrong for a full-screen move.
- A panel whose content changes height glides, and clips: the new content is
  taller than the frame for a moment.

## Colours

Each panel's `shell.qml` makes one `Theme { id: theme }` and hands its colours
down. It watches three files, so an open panel follows a change:

- `~/.cache/wal/search.json`, the palette ([theming](theming.md)).
- `options/font`, the fixed-width font, for code and key names (`theme.mono`).
- `options/panel-background`, `solid` or `glass`. `theme.surface` is the
  background at the opacity of that choice (`Style.surface`); a panel's own frame
  uses it, never `background` with a number. Hyprland blurs what is behind, from
  `rules.lua`. The workspace overview has no such frame.

`Style.tone` says how much of the text colour a quiet line or a raised surface
takes. Text on the accent is `accentInk`. Glyphs use `Style.iconFont`; other text
names no font and gets the desktop's own.

## Two panels in one process

Quickshell registers the QML types of a real folder once per process. In the
resident process (`quickshell/resident/`) only the first folder that links
`style/` knows `Theme`, `Fade` and the rest: that is the overview. The search bar
and the volume display import `style.mjs` only, and are given the overview's
`theme`. A test that loads one of them alone does not show this; start the
resident process.

`quickshell/style/test-style.sh` fails when a panel writes a radius, a text size
or a duration as a number, or lacks the link. A time that is not motion, like the
three seconds before the update card closes itself, is a named property of its
panel.
