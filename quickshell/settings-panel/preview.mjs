// What the desktop preview shows, worked out from the settings. Pure functions, shared
// by DesktopPreview.qml and the tests; the QML only draws the result.

// The preview is a desktop this many pixels wide, so a 10 px gap stays visible when it is drawn small.
export const WIDTH = 900
const number = (value, fallback) => value === undefined || value === "" || !Number.isFinite(Number(value)) ? fallback : Number(value)
export function scene(values, showcase = false) {
    const v = values || {}
    const opacityActive = number(v["appearance.opacity-active"], 1), opacityInactive = number(v["appearance.opacity-inactive"], 1)
    return {
        showcase,
        rounding: number(v["appearance.rounding"], 18), border: number(v["appearance.border"], 1),
        gapsIn: number(v["appearance.gaps-in"], 4), gapsOut: number(v["appearance.gaps-out"], 10),
        opacityActive, opacityInactive, seeThrough: opacityActive < 1 || opacityInactive < 1,
        blur: v["appearance.blur"] !== false,
        // Drawn this narrow and stretched back, the wallpaper is blurred: the more blur, the fewer pixels.
        blurWidth: Math.max(8, Math.round(160 / (number(v["appearance.blur-size"], 4) * number(v["appearance.blur-passes"], 2)) ** 0.7)),
        shadows: v["appearance.shadows"] === true,
        dim: v["win.dim-inactive"] === true ? number(v["win.dim-strength"], 0.5) : 0,
        master: v["win.layout"] === "master",
        bottom: v["bar.position"] === "bottom", docked: v["bar.style"] === "docked",
        barOpacity: number(v["bar.opacity"], 80) / 100, barBorder: v["bar.border"] !== false,
        numbers: v["bar.workspaces"] === "numbers", seconds: v["bar.clock-seconds"] === true,
        hours12: v["region.clock"] === "12h",
        clock: showcase && v["appearance.desktop-clock"] !== false,
        clockFont: v["appearance.desktop-clock-font"] || "", font: v["appearance.font"] || "",
    }
}
// Object.assign throughout: QML's engine has no object spread.
const at = (rect, change) => Object.assign({}, rect, change)
// Rectangles in preview pixels: the bar, then the windows, the focused one first.
export function layout(s, width, height) {
    const bar = 34, margin = s.docked ? 0 : 8
    const taken = bar + margin
    const place = { x: s.docked ? 0 : 10, y: s.bottom ? height - taken : margin, w: width - (s.docked ? 0 : 20), h: bar }
    const area = { x: s.gapsOut, y: (s.bottom ? 0 : taken) + s.gapsOut, w: width - 2 * s.gapsOut, h: height - taken - 2 * s.gapsOut }
    if (s.showcase) return { bar: place, windows: [{ x: 40, y: (s.bottom ? 0 : taken) + 34, w: width * 0.46, h: height - taken - 68 }] }
    // Hyprland pads both windows of a pair, so the space between them is twice the setting.
    const gap = 2 * s.gapsIn
    const cut = (r, share, down) => {
        const first = down ? at(r, { h: (r.h - gap) * share }) : at(r, { w: (r.w - gap) * share })
        const second = down ? at(r, { y: r.y + first.h + gap, h: r.h - gap - first.h }) : at(r, { x: r.x + first.w + gap, w: r.w - gap - first.w })
        return [first, second]
    }
    if (s.master) {
        const [main, side] = cut(area, 0.55)
        const [top, rest] = cut(side, (side.h - 2 * gap) / 3 / (side.h - gap), true)
        return { bar: place, windows: [main, top, ...cut(rest, 0.5, true)] }
    }
    const [half, side] = cut(area, 0.5)
    const [top, low] = cut(side, 0.5, true)
    return { bar: place, windows: [half, top, ...cut(low, 0.5)] }
}
export function time(now, hours12, seconds) {
    const two = value => String(value).padStart(2, "0")
    const hours = hours12 ? (now.getHours() % 12 || 12) : two(now.getHours())
    return `${hours}:${two(now.getMinutes())}${seconds ? ":" + two(now.getSeconds()) : ""}${hours12 ? (now.getHours() < 12 ? " AM" : " PM") : ""}`
}
