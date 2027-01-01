// What the volume display says and when it appears. No QML here: node tests it
// directly.
//
// A reading is { output: { id, percent, muted }, input: { id, muted } }, either
// null while there is no such device or PipeWire has not described it yet.

export const LINGER = 1400     // milliseconds on screen after the last change
// A device that just appeared gets its remembered volume a moment later. That
// is not someone turning it.
export const SETTLE = 500

export function reading(sink, source) {
    const ready = node => !!(node && node.ready && node.audio)
    return {
        output: ready(sink) ? { id: sink.id, percent: Math.round(sink.audio.volume * 100), muted: sink.audio.muted } : null,
        input: ready(source) ? { id: source.id, muted: source.audio.muted } : null,
    }
}

// What changed between two readings of the same device: "output", "input" or "".
// The microphone counts only when it is switched: calls move its level by themselves.
export function changed(before, now) {
    const was = before.output, is = now.output
    if (was && is && was.id === is.id && (was.percent !== is.percent || was.muted !== is.muted)) return "output"
    const heard = before.input, hears = now.input
    if (heard && hears && heard.id === hears.id && heard.muted !== hears.muted) return "input"
    return ""
}

// True when either device is another one than before, or came or went.
export function swapped(before, now) {
    const id = device => device ? device.id : -1
    return id(before.output) !== id(now.output) || id(before.input) !== id(now.input)
}

const OUTPUT = [0xf057f, 0xf0580, 0xf057e]   // low, medium, high

// { glyph, words, level }: a level (0 to 1) draws the track, -1 leaves it out.
export function face(what, now) {
    if (what === "input" && now.input)
        return now.input.muted ? { glyph: 0xf036d, words: "Microphone off", level: -1 } : { glyph: 0xf036c, words: "Microphone on", level: -1 }
    const output = now.output
    if (what !== "output" || !output) return { glyph: 0, words: "", level: -1 }
    const level = Math.min(1, output.percent / 100)
    if (output.muted) return { glyph: 0xf0581, words: "Muted", level }
    return { glyph: OUTPUT[Math.min(2, Math.floor(level * 3))], words: output.percent + " %", level }
}
