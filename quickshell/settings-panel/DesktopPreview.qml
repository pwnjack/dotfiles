import QtQuick
import "preview.mjs" as Preview
import "style/style.mjs" as Style

// A small desktop drawn from the settings on screen: wallpaper, bar and tiled windows. It
// follows a slider while it is dragged, before anything is saved. One Canvas, because rounded,
// see-through windows need clipping, and it draws the same without a graphics card.
Item {
    id: preview
    required property var theme
    // Setting id -> value, with the edits in progress on top.
    property var values: ({})
    // The palette drawn: the one in use, or the one a palette tile is offering.
    property var palette: null
    property string wallpaper: ""
    // One floating window and the desktop clock, rather than a full tiled screen.
    property bool showcase: false
    readonly property var scene: Preview.scene(values, showcase)
    readonly property var colours: palette || ({ background: String(theme.background), foreground: String(theme.foreground), accent: String(theme.accent), accentText: String(theme.accentText) })
    onSceneChanged: canvas.requestPaint()
    onColoursChanged: canvas.requestPaint()
    Accessible.role: Accessible.Graphic
    Accessible.name: "Preview of the desktop with these settings"
    Rectangle { anchors.fill: parent; radius: Style.radius.group; color: Qt.tint(preview.colours.accent, canvas.tint(preview.colours.background, 0.7)) }
    // The blur behind see-through windows, both canvases hidden under the wallpaper: the picture
    // a few pixels wide, then stretched back with its steps averaged away. A Canvas scales
    // without smoothing, and a blur effect would need a graphics card to be drawn at all.
    Canvas {
        id: tiny
        width: preview.scene.blurWidth
        height: Math.max(4, Math.round(width * preview.height / Math.max(1, preview.width)))
        readonly property string picture: preview.scene.blur && preview.scene.seeThrough ? preview.wallpaper : ""
        onPictureChanged: { soft.painted = false; if (picture) loadImage(picture); requestPaint(); }
        Component.onCompleted: if (picture) loadImage(picture)
        onImageLoaded: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            if (!picture || !isImageLoaded(picture) || !sharp.implicitWidth) return;
            const scale = Math.max(width / sharp.implicitWidth, height / sharp.implicitHeight);
            const w = sharp.implicitWidth * scale, h = sharp.implicitHeight * scale;
            getContext("2d").drawImage(picture, (width - w) / 2, (height - h) / 2, w, h);
            soft.ready = true;
        }
        onPainted: soft.requestPaint()
    }
    Canvas {
        id: soft
        property bool ready: false
        property bool painted: false
        width: Math.round(preview.width / 2)
        height: Math.round(preview.height / 2)
        onPaint: {
            if (!ready) return;
            const ctx = getContext("2d");
            const x = width / tiny.width, y = height / tiny.height, steps = 12;
            ctx.reset();
            for (let i = 0; i < steps * steps; i++) {
                ctx.globalAlpha = 1 / (i + 1);
                // One step wider on every side, so an offset never bares an edge.
                ctx.drawImage(tiny, x * ((i % steps) / (steps - 1) - 1.5), y * (Math.floor(i / steps) / (steps - 1) - 1.5), width + 2 * x, height + 2 * y);
            }
            painted = true;
        }
        onPainted: canvas.requestPaint()
    }
    Image {
        id: sharp
        anchors.fill: parent
        source: preview.wallpaper
        asynchronous: true
        autoTransform: true
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 1600
        onStatusChanged: tiny.requestPaint()
    }
    Canvas {
        id: canvas
        objectName: "desktopCanvas"
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        function box(ctx, r, radius) {
            const c = Math.max(0, Math.min(radius, r.w / 2, r.h / 2));
            ctx.beginPath();
            ctx.roundedRect(r.x, r.y, r.w, r.h, c, c);
        }
        function tint(colour, alpha) { const c = Qt.color(colour); return Qt.rgba(c.r, c.g, c.b, alpha); }
        function inset(r, by) { return { x: r.x + by, y: r.y + by, w: r.w - 2 * by, h: r.h - 2 * by }; }
        function text(ctx, string, x, y, size, colour, weight, align, family) {
            ctx.font = weight + " " + Math.max(1, Math.round(size)) + "px \"" + family + "\"";
            ctx.fillStyle = colour;
            ctx.textAlign = align;
            ctx.fillText(string, x, y);
        }
        onPaint: {
            const ctx = getContext("2d");
            const s = preview.scene, p = preview.colours;
            const u = width / Preview.WIDTH;
            const font = s.font || preview.theme.fontFamily || "monospace";
            ctx.reset();
            ctx.textBaseline = "middle";
            const layout = Preview.layout(s, width / u, height / u);
            const scaled = r => ({ x: r.x * u, y: r.y * u, w: r.w * u, h: r.h * u });
            if (s.clock) {
                const now = new Date();
                const right = width - 26 * u, base = height - 52 * u;
                text(ctx, Preview.time(now, s.hours12, false), right, base, 44 * u, "#ffffff", "600", "right", s.clockFont || font);
                text(ctx, Qt.formatDate(now, "dddd, d MMMM"), right, base + 32 * u, 14 * u, "#ffffff", "500", "right", s.clockFont || font);
            }
            layout.windows.forEach((place, index) => {
                const r = scaled(place), focused = index === 0;
                const radius = s.rounding * u, border = s.border * u;
                const opacity = focused ? s.opacityActive : s.opacityInactive;
                if (s.shadows) for (let ring = 6; ring > 0; ring--) {
                    box(ctx, inset(r, -ring * u), radius + ring * u);
                    ctx.fillStyle = Qt.rgba(0, 0, 0, 0.04);
                    ctx.fill();
                }
                ctx.save();
                box(ctx, r, radius);
                ctx.clip();
                // The shadow must not show through the window that casts it.
                ctx.clearRect(r.x, r.y, r.w, r.h);
                if (opacity < 1 && s.blur && soft.painted) ctx.drawImage(soft, 0, 0, width, height);
                ctx.fillStyle = tint(p.background, opacity);
                ctx.fillRect(r.x, r.y, r.w, r.h);
                ctx.globalAlpha = opacity;
                const left = r.x + (14 + s.border) * u, top = r.y + (20 + s.border) * u;
                if (focused) {
                    const prompt = "~/dotfiles";
                    [["git status", true], ["On branch main", false], ["nothing to commit", false], ["", true]].forEach(([words, typed], line) => {
                        const y = top + line * 21 * u;
                        if (typed) text(ctx, prompt, left, y, 13 * u, tint(p.accent, 1), "700", "left", font);
                        const at = typed ? left + ctx.measureText(prompt + " ").width : left;
                        if (words) text(ctx, words, at, y, 13 * u, tint(p.foreground, 1), "400", "left", font);
                        else { ctx.fillStyle = tint(p.foreground, 1); ctx.fillRect(at, y - 8 * u, 7 * u, 16 * u); }
                    });
                } else {
                    text(ctx, ["", "Files", "Music", "Notes"][index], left, top, 13 * u, tint(p.foreground, 1), "600", "left", font);
                    // A few lines of content, so transparency and dimming have something to act on.
                    const wide = [0.62, 0.44, 0.53];
                    for (let line = 0; line < 3 && top + (30 + line * 20) * u < r.y + r.h - 12 * u; line++) {
                        box(ctx, { x: left, y: top + (18 + line * 20) * u, w: (r.w - 28 * u) * wide[line], h: 8 * u }, 4 * u);
                        ctx.fillStyle = tint(line === index - 1 ? p.accent : p.foreground, line === index - 1 ? 0.7 : 0.22);
                        ctx.fill();
                    }
                }
                ctx.globalAlpha = 1;
                if (!focused && s.dim > 0) { ctx.fillStyle = Qt.rgba(0, 0, 0, s.dim); ctx.fillRect(r.x, r.y, r.w, r.h); }
                ctx.restore();
                if (border > 0) {
                    box(ctx, inset(r, border / 2), radius - border / 2);
                    ctx.lineWidth = border;
                    ctx.strokeStyle = focused ? tint(p.foreground, 1) : Qt.rgba(0.35, 0.35, 0.35, 0.67);
                    ctx.stroke();
                }
            });
            const bar = scaled(layout.bar), round = s.docked ? 0 : 14 * u;
            box(ctx, bar, round);
            ctx.fillStyle = tint(p.background, s.barOpacity);
            ctx.fill();
            if (s.barBorder) {
                ctx.strokeStyle = tint(p.foreground, 1);
                ctx.lineWidth = Math.max(1, u);
                if (s.docked) {
                    const edge = s.bottom ? bar.y + 0.5 : bar.y + bar.h - 0.5;
                    ctx.beginPath(); ctx.moveTo(0, edge); ctx.lineTo(width, edge); ctx.stroke();
                } else { box(ctx, inset(bar, 0.5), round); ctx.stroke(); }
            }
            const middle = bar.y + bar.h / 2, start = bar.x + 14 * u;
            if (s.numbers) ["1", "2", "3"].forEach((digit, index) =>
                text(ctx, digit, start + (4 + index * 20) * u, middle, 14 * u, tint(index ? p.foreground : p.accent, index ? 0.6 : 1), index ? "400" : "700", "center", font));
            else [0, 33, 48].forEach((x, index) => {
                box(ctx, { x: start + x * u, y: middle - 4.5 * u, w: (index ? 9 : 26) * u, h: 9 * u }, 4.5 * u);
                ctx.fillStyle = tint(index ? p.foreground : p.accent, index ? 0.5 : 1);
                ctx.fill();
            });
            text(ctx, Preview.time(new Date(), s.hours12, s.seconds), width / 2, middle, 14 * u, tint(p.foreground, 1), "600", "center", font);
            // md-wifi, md-volume_high, md-power
            ["f05a9", "f057e", "f0425"].forEach((icon, index) =>
                text(ctx, String.fromCodePoint(parseInt(icon, 16)), bar.x + bar.w - (22 + (2 - index) * 28) * u, middle, 16 * u, tint(p.foreground, 1), "400", "center", preview.theme.iconFont));
        }
    }
    // Rounds the desktop's corners: a frame in the panel's colour, over them.
    Rectangle { anchors.fill: parent; anchors.margins: -6; radius: Style.radius.panel; color: "transparent"; border.width: 6; border.color: preview.theme.background }
    Rectangle { anchors.fill: parent; radius: Style.radius.group; color: "transparent"; border.color: preview.theme.line }
}
