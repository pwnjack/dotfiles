pragma ComponentBehavior: Bound
import QtQuick
import "style"
import "style/style.mjs" as Style
import "model.mjs" as Model

// The workspace overview. It starts as an exact copy of the desktop, and one
// clock moves everything to where model.mjs says it belongs. shell.qml is the
// controller: it reads Hyprland, takes the pictures and does what is asked.
//   controller  background, foreground, accent, monoFont, uiScale, calm,
//               drawn, previewsStopped, refresh, rounding, border (Hyprland's, in pixels),
//               livePreviews, bar { x, y }, iconSource(app),
//               picture, desktop, backdrop (Components),
//               focusWindow(id), focusWorkspace(ws), closeWindow(id),
//               moveWindow(id, ws), released(), finished(), tooSlow()
Item {
    id: view
    required property var controller

    readonly property color background: controller.background
    readonly property color foreground: controller.foreground
    readonly property color accent: controller.accent
    readonly property string monoFont: controller.monoFont
    function tone(alpha) { return Qt.rgba(foreground.r, foreground.g, foreground.b, alpha); }
    readonly property color dim: tone(Style.tone.dim)
    readonly property color line: tone(Style.tone.outline)
    readonly property color edge: Qt.rgba(0.35, 0.35, 0.35, 0.67)   // inactive_border in looks/decor.lua
    readonly property color plate: Qt.tint(background, tone(0.04))
    readonly property color raised: Qt.tint(background, tone(Style.tone.raised))
    readonly property color raisedMore: Qt.tint(background, tone(0.2))
    function px(size) { return Math.round(size * controller.uiScale); }

    // ---- what is shown

    property var windows: []
    property int current: 1
    property int pick: 1
    property bool open: false
    property bool finding: false
    property string query: ""
    property int chosen: 0
    // The window under the pointer, or the one Tab stopped at.
    property string marked: ""
    property var held: null        // { id, ws, gx, gy, startY, startScale, over, out }
    property point pointer
    property string rising: ""     // goes to the front while it grows back
    property string sinking: ""    // dropped, on its way into a small desktop
    property var leaving: ({})     // closed windows, fading out where they were
    property string undo: ""       // focus this window again on Escape
    property var elsewhere: []     // workspaces other monitors show

    readonly property var snapshot: ({ open: open, find: finding, query: query, current: current, pick: pick, windows: windows, held: held })
    readonly property var usedIds: Model.used(snapshot)
    readonly property var found: finding ? Model.hits(snapshot) : []
    readonly property string lit: finding ? (found[chosen] ? found[chosen].id : "") : marked
    readonly property var landing: held && held.over ? Model.landing(windows, held.over, { w: width, h: height }) : ({ slot: null, shrunk: null })
    property var byId: ({})
    property var pictures: ({})
    property var places: null
    readonly property alias model: rows
    ListModel { id: rows }

    // ---- when

    property bool ready: false      // the copy stands over the desktop
    property bool arrived: false    // the first opening is over: take the other stills
    readonly property bool settled: ready && open && !clock.running
    readonly property bool slow: controller.previewsStopped
    readonly property bool live: controller.livePreviews && settled && arrived && !held && !slow
    readonly property real openness: veil.po
    readonly property bool moving: clock.running
    // The surface can take its final size a moment after it is up.
    onWidthChanged: if (places) change(null, true)
    onHeightChanged: if (places) change(null, true)
    function wanted(ws) { return ws === current || arrived; }

    property real along: 1
    property real frameAlong: 1
    NumberAnimation { id: clock; target: view; property: "along"; from: 0; to: 1; easing.type: Easing.BezierSpline; onFinished: view.arrive() }
    Glide { id: frameClock; target: view; property: "frameAlong"; from: 0; to: 1 }

    function size() { return { w: width, h: height, unit: controller.uiScale, foot: foot.height, bar: controller.bar }; }
    function every(repeater) { const list = []; for (let i = 0; i < repeater.count; i++) list.push(repeater.itemAt(i)); return list; }

    // Every change goes through here: it notes where things are, changes what
    // is asked for, and sends everything to its new place from there.
    function change(edit, jump) {
        const before = open + " " + finding, midway = clock.running && along < 0.97;
        const aside = held && cards(held.id) ? { id: held.id, place: cards(held.id).snapshotHeld() } : null;
        const was = new Map();
        const all = every(desks).concat(every(minis), every(wins), [frame, veil]);
        for (const mover of all) was.set(mover, mover.placed ? mover.snapshot() : null);
        if (aside && cards(aside.id)) was.set(cards(aside.id), aside.place);
        if (edit) edit();
        sync();
        const plan = Model.layout(snapshot, size());
        if (sinking && byId[sinking]) {
            const w = byId[sinking], m = plan.minis[w.ws], r = plan.geometry.miniW / width;
            plan.windows[sinking] = Object.assign({}, plan.windows[sinking], { x: m.x + w.x * r, y: m.y + w.y * r, s: r * w.w / plan.windows[sinking].w, o: 1, q: 0, l: 0 });
        }
        places = plan;
        const travels = before !== open + " " + finding;
        const send = (mover, place, start) => {
            const shown = was.get(mover) || null;
            mover.aim(place, jump ? place : shown || start);
        };
        for (const desk of every(desks)) send(desk, plan.cards[desk.ws] || Object.assign({ x: 0, y: 0, s: 1, r: 0, q: 0 }, desk.to, { o: 0 }));
        for (const mini of every(minis)) {
            const place = plan.minis[mini.ws];
            if (place) {
                // One that was not there grows out of its own middle.
                const absent = !mini.placed || !mini.to.o;
                if (absent && open && ready && before.startsWith("true")) was.set(mini, { x: place.x + plan.geometry.miniW * 0.2, y: place.y + plan.geometry.miniH * 0.2, s: 0.6, o: 0 });
                send(mini, place);
            } else send(mini, Object.assign({ x: 0, y: 0, s: 1 }, mini.to, { o: 0 }));
        }
        for (const card of every(wins)) {
            const gone = leaving[card.wid];
            if (gone) send(card, Object.assign({}, gone, { x: gone.x + gone.w * gone.s * 0.05, y: gone.y + gone.h * gone.s * 0.05, s: gone.s * 0.9, o: 0, l: 0 }));
            else {
                const place = plan.windows[card.wid];
                send(card, place, Object.assign({}, place, { o: 0, l: 0 }));
            }
        }
        send(frame, plan.frame);
        send(veil, { x: 0, y: 0, s: 1, o: plan.back });
        if (jump || controller.calm) {
            clock.stop(); frameClock.stop();
            along = 1; frameAlong = 1;
            if (!jump) arrive();
            return;
        }
        const kind = !travels ? "settle" : midway ? "interrupted" : "travel";
        clock.duration = Style.time[kind];
        clock.easing.bezierCurve = Style.curve[kind];
        along = frameAlong = 0;
        clock.restart();
        frameClock.restart();
    }
    function arrive() {
        const tidy = sinking !== "" || Object.keys(leaving).length > 0;
        sinking = "";
        leaving = ({});
        rising = "";
        if (tidy) change(null, true);
        if (open) arrived = true;
        else if (ready) controller.finished();
    }
    function sync() {
        const map = {};
        for (const w of windows) map[w.id] = w;
        byId = map;
        for (let i = rows.count - 1; i >= 0; i--) {
            const id = rows.get(i).wid;
            if (!map[id] && !leaving[id]) rows.remove(i);
        }
        const kept = new Set();
        for (let i = 0; i < rows.count; i++) kept.add(rows.get(i).wid);
        for (const w of windows) if (!kept.has(w.id)) rows.append({ wid: w.id });
        // Drawn in the order the scene gives.
        for (let i = 0, at = 0; i < windows.length; i++) {
            let from = at;
            while (from < rows.count && rows.get(from).wid !== windows[i].id) from++;
            if (from < rows.count) { if (from !== at) rows.move(from, at, 1); at++; }
        }
        const pics = {};
        for (const id in pictures) if (map[id]) pics[id] = pictures[id];
        pictures = pics;
        if (finding) chosen = Math.max(0, Math.min(found.length - 1, chosen));
        if (marked && !map[marked]) marked = "";
    }
    function cards(id) { for (let i = 0; i < wins.count; i++) if (wins.itemAt(i).wid === id) return wins.itemAt(i); return null; }

    // ---- the controller's side

    // The first scene: a copy of the desktop. begin() then opens it.
    function start(scene, restore) {
        windows = scene.windows;
        current = pick = scene.current;
        elsewhere = scene.elsewhere || [];
        undo = restore || "";
        change(null, true);
        waiting.restart();
        check();
    }
    // It waits a moment for the stills of the desktop you are on, and no longer.
    Timer { id: waiting; interval: Style.time.quick; onTriggered: view.begin() }
    Connections {
        target: view.controller
        function onDrawnChanged() { if (view.controller.drawn && view.places) { if (waiting.running) view.check(); else view.begin(); } }
    }
    function check() {
        if (!ready && places && every(wins).every(card => !card.win || card.win.ws !== current || (card.picture && card.picture.ready))) begin();
    }
    function begin() {
        if (ready || !controller.drawn) return;
        waiting.stop();
        ready = true;
        change(() => { open = true; });
    }
    // Hyprland changed something: its layout replaces what was guessed here.
    function update(scene) {
        if (!ready || !open) return;
        const next = scene.windows.filter(w => !leaving[w.id]);
        const same = JSON.stringify(next) === JSON.stringify(windows) && scene.current === current;
        elsewhere = scene.elsewhere || [];
        if (same || held) return;
        change(() => {
            windows = next;
            if (scene.current !== current) { current = pick = scene.current; marked = ""; }
        });
    }
    function pictured(id, item) {
        pictures = Object.assign({}, pictures, { [id]: item });
        check();
    }

    // ---- what can be done

    function go(ws, id) {
        if (!open) return;
        const away = elsewhere.includes(ws);
        if (id) controller.focusWindow(id);
        else controller.focusWorkspace(ws);
        change(() => {
            open = finding = false;
            query = "";
            held = null;
            rising = id || "";
            // A desktop on another monitor is already on screen there.
            if (away) pick = current;
            else current = pick = ws;
            windows = windows.map(w => Object.assign({}, w, { focus: id ? (w.id === id ? 0 : w.focus + 1) : w.focus }));
        });
    }
    function shut() {
        if (!open) { if (!ready) { waiting.stop(); controller.finished(); } return; }
        if (undo && byId[undo]) return go(byId[undo].ws, undo);
        controller.released();
        change(() => { open = finding = false; query = ""; pick = current; held = null; });
    }
    function show(ws) {
        if (!usedIds.includes(ws) || !open) return;
        change(() => { pick = ws; finding = false; query = ""; marked = ""; undo = ""; });
    }
    function pickOrGo(ws) { if (ws === pick && !finding) go(ws); else show(ws); }
    function step(by) {
        if (finding) { if (found.length) chosen = (chosen + by + found.length) % found.length; return; }
        const next = Model.neighbour(snapshot, by);
        if (next) return show(next);
        if (controller.calm) return;
        // At the end of the row the desktops give a little and come back.
        change();
        for (const mover of every(desks).concat(every(wins))) if (mover.placed) mover.from = Object.assign({}, mover.from, { x: mover.from.x - by * px(26) });
    }
    // Tab, and Super+Tab again, goes round the windows of the desktop.
    function mark(by) {
        if (finding) return step(by);
        const here = windows.filter(w => w.ws === pick).sort((a, b) => a.x - b.x || a.y - b.y);
        if (!here.length) return;
        const at = here.findIndex(w => w.id === (marked || (here.find(w => w.focus === 0) || {}).id));
        marked = here[(at + by + here.length) % here.length].id;
    }
    function enter() {
        if (finding) { const w = found[chosen]; if (w) go(w.ws, w.id); }
        else if (marked && byId[marked]) go(byId[marked].ws, marked);
        else go(pick);
    }
    function find(text) { change(() => { finding = true; query = text; chosen = 0; marked = ""; }); }
    function unfind() { change(() => { finding = false; query = ""; }); }
    function remove(id) {
        const card = cards(id);
        if (!card || !byId[id]) return;
        controller.closeWindow(id);
        change(() => {
            leaving = Object.assign({}, leaving, { [id]: card.snapshot() });
            windows = windows.filter(w => w.id !== id);
        });
    }

    function grab(id, x, y) {
        const card = cards(id), w = byId[id];
        if (!card || !w) return;
        const s = card.scaleNow;
        const grip = { id: id, ws: w.ws, gx: (x - card.x) / (w.w * s), gy: (y - card.y) / (w.h * s), startY: y, startScale: s, over: 0, out: false };
        pointer = Qt.point(x, y);
        card.holdScale = s;
        change(() => { held = grip; marked = ""; });
    }
    function drag(x, y) {
        pointer = Qt.point(x, y);
        const g = places.geometry, card = cards(held.id);
        if (!card) { change(() => { held = null; }); return; }
        const under = Model.hit(snapshot, places, size(), x, y);
        const over = under.ws && under.ws !== held.ws && (under.mini || under.ws !== pick) ? under.ws : 0;
        const out = !finding && (y < g.card.y - 6 || over !== 0);
        // It shrinks towards the size it will have in the row of small desktops.
        const line = g.top + g.miniH, t = Math.max(0, Math.min(1, (y - line) / Math.max(1, held.startY - line)));
        const target = Model.lerp(g.miniW / width * 1.15, held.startScale * 0.96, t);
        if (Math.abs(card.holdScale - target) > 0.0005) card.holdScale = target;
        if (over !== held.over || out !== held.out) change(() => { held = Object.assign({}, held, { over: over, out: out }); });
    }
    function drop(keep) {
        const grip = held, w = byId[grip.id], place = landing;
        change(() => {
            if (keep && grip.over && w) {
                controller.moveWindow(grip.id, grip.over);
                const slot = w.floating ? { x: w.x, y: w.y, w: w.w, h: w.h } : place.slot;
                windows = windows.map(o => o.id === grip.id ? Object.assign({}, o, slot, { ws: grip.over })
                    : place.shrunk && !w.floating && o.id === place.shrunk.id ? Object.assign({}, o, place.shrunk) : o);
                sinking = grip.id;
            }
            held = null;
        });
    }

    // ---- keys

    focus: true
    Keys.onPressed: event => {
        event.accepted = true;
        if (held) { if (event.key === Qt.Key_Escape) drop(false); return; }
        switch (event.key) {
        case Qt.Key_Escape: return finding ? unfind() : shut();
        case Qt.Key_Return: case Qt.Key_Enter: return enter();
        case Qt.Key_Left: case Qt.Key_Up: return step(-1);
        case Qt.Key_Right: case Qt.Key_Down: return step(1);
        case Qt.Key_Tab: return mark(1);
        case Qt.Key_Backtab: return mark(-1);
        case Qt.Key_Delete: return lit ? remove(lit) : undefined;
        case Qt.Key_Backspace:
            if (!finding) return;
            if (query === "") return unfind();
            return find(event.modifiers & Qt.ControlModifier ? "" : query.slice(0, -1));
        }
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return;
        if (!event.text || event.text < " ") return;
        if (!finding && /^[0-9]$/.test(event.text)) return show(Number(event.text) || 10);
        if (!finding && event.text === " ") return;
        find(query + event.text);
    }

    // ---- what is drawn

    // Not quite 0, so everything is already painted once when it starts.
    opacity: ready ? 1 : 0.004
    // The wallpaper, so the real windows behind never show through a movement.
    Loader { anchors.fill: parent; sourceComponent: view.controller.desktop }
    Mover {
        id: veil
        view: view
        anchors.fill: parent
        opacity: po
        Rectangle { anchors.fill: parent; color: view.background }
        Loader { anchors.fill: parent; sourceComponent: view.controller.backdrop }
    }
    Repeater {
        id: desks
        model: Model.COUNT
        Mover {
            id: desk
            required property int index
            readonly property int ws: index + 1
            view: view
            x: px
            y: py
            width: view.width
            height: view.height
            scale: ps
            transformOrigin: Item.TopLeft
            opacity: po
            visible: placed && po > 0.01 && x < view.width && x + width * scale > 0
            Rectangle { anchors.fill: parent; radius: desk.corner; color: view.background }
            readonly property real corner: at("r") * view.px(Style.radius.panel) / Math.max(0.01, ps)
            Loader {
                anchors.fill: parent
                sourceComponent: view.usedIds.includes(desk.ws) ? view.controller.desktop : null
                onLoaded: item.corner = Qt.binding(() => desk.corner)
            }
            Rectangle { anchors.fill: parent; radius: desk.corner; color: view.background; opacity: desk.at("q") }
            Rectangle {
                anchors.fill: parent
                radius: desk.corner
                color: "transparent"
                border.width: 1 / Math.max(0.01, desk.ps)
                border.color: view.line
                opacity: desk.at("r")
            }
        }
    }
    MouseArea { // a11y: not a control; it finds the window or desktop under the pointer, and those are named
        id: pad
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        enabled: view.open
        cursorShape: view.held ? Qt.ClosedHandCursor : Qt.ArrowCursor
        property string down: ""
        property point from
        property bool dragged: false   // so its release is not a click, taken back or not
        property double wheeled: 0
        function under(x, y) { return Model.hit(view.snapshot, view.places, view.size(), x, y); }
        onPressed: mouse => {
            down = under(mouse.x, mouse.y).window || "";
            from = Qt.point(mouse.x, mouse.y);
            dragged = false;
        }
        onPositionChanged: mouse => {
            if (view.held) return view.drag(mouse.x, mouse.y);
            if (pressedButtons & Qt.LeftButton) {
                if (down && !dragged && Math.hypot(mouse.x - from.x, mouse.y - from.y) >= view.px(7)) { dragged = true; view.grab(down, from.x, from.y); view.drag(mouse.x, mouse.y); }
                return;
            }
            const id = under(mouse.x, mouse.y).window || "";
            if (!view.finding) view.marked = id;
            else if (id) view.chosen = view.found.findIndex(w => w.id === id);
        }
        onCanceled: if (view.held) view.drop(false)
        onReleased: mouse => {
            if (view.held) return view.drop(true);
            if (dragged) return;
            const at = under(mouse.x, mouse.y);
            if (mouse.button === Qt.MiddleButton) { if (at.window && at.window === down) view.remove(at.window); return; }
            if (at.window) { if (at.window === down) view.go(view.byId[at.window].ws, at.window); }
            else if (at.ws) view.pickOrGo(at.ws);
            else if (view.finding) view.unfind();
            else view.shut();
        }
        onWheel: wheel => {
            const by = wheel.angleDelta.y + wheel.angleDelta.x, now = Date.now();
            if (view.held || view.finding || !by || now - wheeled < 140) return;
            wheeled = now;
            view.step(by < 0 ? 1 : -1);
        }
    }
    Repeater {
        id: wins
        model: rows
        WindowCard { view: view }
    }
    Repeater {
        id: minis
        model: Model.COUNT
        SmallDesktop { required property int index; ws: index + 1; view: view }
    }
    Mover {
        id: frame
        view: view
        along: view.frameAlong
        x: px
        y: py
        width: at("w")
        height: at("h")
        opacity: po
        z: 40
        Rectangle {
            anchors.fill: parent
            radius: Math.min(height / 2, view.px(Style.radius.group))
            color: "transparent"
            border.width: 2
            border.color: view.accent
        }
    }
    Text {
        objectName: "prompt"
        anchors.horizontalCenter: parent.horizontalCenter
        y: view.places ? view.places.geometry.stageTop - view.px(6) : 0
        width: Math.min(implicitWidth, view.width - view.px(64))
        elide: Text.ElideLeft
        textFormat: Text.PlainText
        text: view.query === "" ? "Type to find a window" : view.query
        color: view.query === "" ? view.dim : view.foreground
        font.pixelSize: view.px(Style.text.display)
        font.weight: Font.Light
        opacity: view.finding ? 1 : 0
        Behavior on opacity { Fade {} }
    }
    Text {
        anchors.centerIn: parent
        visible: view.finding && view.found.length === 0
        textFormat: Text.PlainText
        text: "No window matches “" + view.query + "”"
        color: view.dim
        font.pixelSize: view.px(Style.text.title)
    }
    Row {
        id: foot
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: view.px(6)
        opacity: view.open && view.ready ? 1 : 0
        enabled: view.open
        Behavior on opacity { Fade {} }
        Key { view: view; cap: "←"; name: "Previous workspace"; onPressed: view.step(-1) }
        Key { view: view; cap: "→"; name: "Next workspace"; onPressed: view.step(1) }
        Key { view: view; cap: "Enter"; word: "go"; onPressed: view.enter() }
        Key { view: view; cap: "A–Z"; word: "find"; onPressed: if (view.finding) view.unfind(); else view.find("") }
        Key { view: view; cap: "Middle click"; word: "close"; enabled: view.lit !== ""; onPressed: view.remove(view.lit) }
        Key { view: view; cap: "Esc"; word: "back"; onPressed: if (view.finding) view.unfind(); else view.shut() }
    }

    // Live previews are judged by the frames they leave behind.
    FrameAnimation {
        property var times: []
        running: view.live
        onRunningChanged: times = []
        onTriggered: {
            if (frameTime > 0) times.push(frameTime);
            if (times.length < 40) return;
            if (Model.tooSlow(times, view.controller.refresh)) view.controller.tooSlow();
            times = [];
        }
    }
}
