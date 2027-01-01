// The numbers every panel shares. Nothing here depends on a panel, a palette
// or a setting: a panel scales lengths with its own px(). The why of each value
// is in docs/internals/style.md. test-style.sh fails a panel that writes its
// own radius, text size or duration.

// Corners. Nest them from the outside in: a control in a group in a panel.
export const radius = {
    panel: 18,    // a window, as Hyprland's own `rounding`
    group: 12,    // a card, a popup, a picture inside a panel
    control: 8,   // a button, a row, a field
    mark: 4,      // a keycap, a tag, a bar in a timeline
};

export const text = {
    small: 12,    // captions, hints, headings of groups
    body: 13,     // everything else
    reading: 14,  // paragraphs: the AI's answers
    title: 15,    // the name of a panel or of the thing it shows
    heading: 20,  // the one large line of a panel
    display: 26,  // typed text and headlines on a full-screen view
    desktop: 80,  // the time on the wallpaper
    clock: 168,   // and on the lock and login screens
};

// Glyphs of an icon font, and icons drawn at the same optical size.
export const icon = { small: 12, inline: 14, row: 16, large: 20, hero: 34 };

// Milliseconds.
export const time = {
    travel: 300,  // something moves, grows or opens
    cross: 420,   // the clock crosses the whole screen
    settle: 500,  // windows make room; nine tenths of it is over in 160
    interrupted: 300, // a movement that starts from the middle of another
    fade: 140,    // something appears
    quick: 100,   // something leaves, or answers the pointer
    blink: 530,   // a caret
    pulse: 600,   // half of a "working on it" breath
    turn: 1000,   // one turn of a spinner
    shake: 40,    // one step of a refused entry
};

// Cubic Béziers in Qt's form (two control points and the end point).
export const curve = {
    travel: [0.2, 0, 0, 1, 1, 1],          // the bar's dots (waybar/workspaces/anim.c)
    settle: [0.05, 0.9, 0.1, 1, 1, 1],     // `wind` in hypr/config/looks/animations.lua
    interrupted: [0, 0, 0.2, 1, 1, 1],
};

// How much of the text colour a quiet thing keeps, or a surface takes on.
export const tone = {
    dim: 0.72,     // quiet text
    outline: 0.16, // the edge of a panel
    line: 0.1,     // a divider, the edge of a group
    raised: 0.09,  // a button, a row, a group: above the background
    hover: 0.15,   // and the same under the pointer
};

// How much of a panel covers what is behind it: options/panel-background.
export const surface = { solid: 0.93, glass: 0.68 };

// Every glyph. Words use the desktop's own font: leave font.family out.
export const iconFont = "Symbols Nerd Font";
