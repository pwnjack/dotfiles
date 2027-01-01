import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import * as M from "../model.mjs"

// Matching: a better hit on the title always ranks higher.
const order = [["fire", "Fire"], ["fire", "Firefox"], ["fire", "Mozilla Firefox"], ["vsc", "Visual Studio Code"], ["fox", "Firefox"]]
    .map(([query, title]) => M.score(query, title))
assert.deepEqual(order, [...order].sort((a, b) => b - a))
assert.equal(new Set(order).size, order.length)
assert.ok(M.score("browser", "Zen", "web browser") > 0)
assert.equal(M.score("zen mail", "Zen", "web browser"), 0)
assert.ok(M.score("perche", "Perché.md") > 0, "accents do not matter")
assert.equal(M.score("", "anything"), 1)

// Habit settles ties, fades, and never beats a clearly better match.
const now = 1e12, day = 86400000
assert.ok(M.habit({ a: { count: 500, last: now } }, "a", now) <= 20)
assert.ok(M.habit({ a: { count: 5, last: now - 40 * day } }, "a", now) < M.habit({ a: { count: 5, last: now } }, "a", now))
let usage = {}
for (let i = 0; i < 205; i++) usage = M.remember(usage, "app:" + i, now + i)
assert.equal(Object.keys(usage).length, 200)
assert.ok(!usage["app:0"] && usage["app:204"])
assert.deepEqual(M.parseUsage("{broken"), {})
assert.deepEqual(M.parseUsage('{"a":{"count":2,"last":5},"b":{"count":"x"}}'), { a: { count: 2, last: 5 } })

// Sources.
const entry = (id, name, more = {}) => ({ id, name, genericName: "", comment: "", keywords: [], actions: [], icon: id, ...more })
const apps = M.appRows([entry("zen", "Zen Browser", { actions: [{ id: "private", name: "New Private Window" }] }), entry("ghostty", "Ghostty", { genericName: "Terminal" })])
assert.deepEqual(apps.map(row => row.title), ["Ghostty", "New Private Window", "Zen Browser"])
assert.equal(apps[1].parent.id, "zen")

const windows = M.windowRows(JSON.stringify([
    { address: "0xa1", title: "here", class: "a", focusHistoryID: 0, mapped: true, workspace: { name: "1" } },
    { address: "0xb2", title: "last", class: "b", focusHistoryID: 1, mapped: true, workspace: { name: "2" } },
    { address: "0xc3", title: "", class: "aichat", focusHistoryID: 2, mapped: true, workspace: { name: "special:aichat" } },
    { address: '0x" }) evil', title: "bad", class: "x", focusHistoryID: 3, mapped: true, workspace: { name: "1" } },
]))
assert.deepEqual(windows.map(row => row.address), ["0xb2", "0xc3", "0xa1"], "the focused window last, a malformed address never")
assert.equal(windows[1].title, "aichat")
assert.match(windows[1].detail, /hidden/)
assert.deepEqual(M.windowRows("Couldn't connect"), [])

const sheet = { sections: [{ name: "Apps", rows: [
    { keys: ["Super", "L"], label: "Lock screen", run: 'hl.dsp.exec_cmd("lock.sh")' },
    { keys: ["Super", "1"], label: "Switch to workspace" },
    { keys: ["Super", "Space"], label: "Search bar", run: 'hl.dsp.exec_cmd("~/.config/scripts/hyprland/search-bar.sh")' },
    { keys: ["Super", "Shift", "L"], label: "Power menu", run: "p" },
    { keys: ["Calculator"], label: "Lock screen", run: "again" }] }] }
const catalog = { categories: [{ id: "sound", title: "Sound", icon: "f057e" }], rows: [{ id: "s.x", title: "Balance", category: "sound", keywords: ["left"] }, { id: "y", title: "Lost", category: "gone" }] }
const actions = M.actionRows(sheet, catalog)
assert.deepEqual(actions.map(row => row.title), ["Lock screen", "Power menu", "Sound settings", "Balance"])
assert.equal(M.rank(actions, "reboot", {}, now)[0].row.title, "Power menu")

const files = M.fileRows("/home/u/Documents/cv.pdf\0/home/u/a/b/c/d/cv.pdf\0/home/u/cv/\0", "/home/u")
assert.deepEqual(files.map(row => [row.title, row.detail]), [["cv.pdf", "~/Documents"], ["cv.pdf", "~/a/b/c/d"], ["cv", "~"]])
assert.equal(files[2].folder, true)
assert.deepEqual(M.rankFiles(files.slice(0, 2).reverse(), "cv").map(item => item.row.detail), ["~/Documents", "~/a/b/c/d"])
assert.equal(M.fileRows("/home/u/a\nb\0", "/home/u")[0].title, "a\nb", "a newline is part of a name")

const clips = M.clipRows("4\t[[ binary data 3 KiB png 640x360 ]]\n3\thello\tthere\n\n")
assert.deepEqual(clips.map(row => [row.title, row.image, row.line]), [["Image, 640 × 360", true, "4\t[[ binary data 3 KiB png 640x360 ]]"], ["hello\tthere", false, "3\thello\tthere"]])

const shipped = readFileSync(new URL("../emoji.txt", import.meta.url), "utf8")
assert.equal(M.emojiRows(shipped).length, shipped.trim().split("\n").length - 1, "every line of emoji.txt but its first is an emoji")
assert.ok(M.emojiRows(shipped).length > 1500)
const emoji = M.emojiRows("👍\tPeople\thand\tthumbs up\tyes | ok\n👍🏿\tPeople\thand\tthumbs up: dark skin tone\tyes\n👍\tPeople\thand\tthumbs up\tyes\n")
assert.deepEqual(emoji.map(row => row.title), ["thumbs up"])

// Sums.
for (const query of ["2+2", "18% of 240", "18% di 240", "12 km to mi", "100 usd in eur", "€20 to usd", "sqrt(2)", "5!", "=3", "(1+2)*3", "20 C to F", "-5+3", "5 ft 3 in to cm", "240 - 10%", "2*pi"])
    assert.ok(M.isSum(query), query + " is a sum")
for (const query of ["firefox", "2024", "2024-12-31", "31/12/2026", "192.168.1.1", "3 idiots", "7-zip", "1,000", "covid-19", "", "mp3 to wav"])
    assert.ok(!M.isSum(query), query + " is not a sum")
assert.equal(M.sumText("18% di 240"), "18% * 240")
assert.equal(M.sumText("3,5*2"), "3.5*2")
assert.equal(M.sumText("1,500*2", "."), "1500*2")
assert.equal(M.sumText("1,500*2", ","), "1.500*2")
assert.equal(M.sumText("1.500*2", ","), "1500*2")
assert.equal(M.sumText("1.000,5+1,000.5"), "1000.5+1000.5")
assert.equal(M.sumText("20C to F"), "20 °C to °F")
assert.equal(M.sumRow("2+2", "4\n").title, "4")
assert.equal(M.sumRow("1/0", "1 / 0"), null, "an unsolved sum is no result")
assert.equal(M.sumRow("10 things to do", "1.06 kg²·m³/ms"), null)
assert.equal(M.sumRow("5 km to kg", "5 km"), null)
assert.equal(M.sumRow("12 km to mi", "7.456454307 mi").title, "7.456454307 mi")

// The list.
const state = { query: "", section: "all", usage: {}, now, apps, windows, actions, files: [], clips, emoji, sum: null }
const build = more => M.build({ ...state, ...more })
assert.deepEqual([...new Set(build({}).map(row => row.group))], ["Apps", "Windows"])
assert.ok(!build({}).some(row => row.parent), "app actions wait for a query")
assert.equal(build({ usage: { "app:zen": { count: 3, last: now } } })[0].title, "Zen Browser")
assert.equal(build({ query: "lock" })[0].title, "Lock screen")
assert.equal(build({ query: "zen" }).at(-1).kind, "web")
assert.equal(build({ query: "2+2", sum: M.sumRow("2+2", "4") })[0].kind, "sum")
const late = build({ query: "cv", files })
assert.ok(M.awaitsFiles(build({ query: "cv" })[0]), "Enter waits for files while only the web row is there")
assert.ok(!M.awaitsFiles(build({ query: "zen", files })[0]), "but not above a good match")
const weak = build({ query: "invoices", files: M.fileRows("/home/u/Invoices/\0", "/home/u"), clips: M.clipRows("9\tthe invoices are due") })
assert.deepEqual(weak.map(row => row.kind), ["file", "clip", "web"])
assert.deepEqual(late.map(row => row.kind).slice(-2), ["file", "web"])
const quick = build({ query: "l" }), slow = build({ query: "l", files })
assert.deepEqual(slow, quick, "files never join a one-letter query")
assert.equal(build({ query: "sound" })[0].kind, "setting")
assert.deepEqual(build({ section: "clipboard" }).map(row => row.kind), ["clip", "clip", "wipe"])
assert.equal(build({ section: "clipboard", clips: [] }).length, 0)
assert.deepEqual(build({ section: "files", files }).map(row => row.key), files.map(row => row.key), "recent files keep their order")
assert.deepEqual(build({ section: "actions" }).filter(row => row.header).length, 1)
assert.equal(M.stepSection("all", -1), "actions")
assert.equal(M.sectionId("nonsense"), "all")
assert.equal(new Set(build({ query: "l" }).map(row => row.key)).size, build({ query: "l" }).length)
console.log("search bar model: ok")
