import QtQuick
import "style"
import "style/style.mjs" as Style
import "model.mjs" as Model

// The on-screen keyboard. It types into the host's password and nowhere else,
// and needs no program of its own: over a locked session none could be shown.
Rectangle {
    id: board
    required property var view
    property string layout: "us"
    property bool shifted: false
    property bool symbols: false
    readonly property bool big: shifted !== view.host.capsOn
    readonly property var rows: Model.keyboard(layout, big, symbols)
    readonly property real gap: view.px(7)
    // Every letter is as wide as the fullest row allows; the space bar takes
    // what is left of its own row.
    readonly property real room: width - 2 * view.px(12)
    readonly property real unit: Math.min(...rows.slice(0, -1).map(row => span(row)))
    function weight(key) { return key.act ? 1.5 : 1; }
    function span(row) { return (room - gap * (row.length - 1)) / row.reduce((sum, key) => sum + weight(key), 0); }
    function wide(key) {
        if (key.act !== "space") return unit * weight(key);
        const row = rows[rows.length - 1];
        return room - gap * (row.length - 1) - unit * row.reduce((sum, other) => sum + (other.act === "space" ? 0 : weight(other)), 0);
    }
    implicitWidth: view.px(800)
    implicitHeight: view.px(392)
    radius: view.px(Style.radius.panel)
    color: Qt.alpha(view.host.background, 0.92)
    border.width: 1
    border.color: view.tone(Style.tone.outline)

    function press(key) {
        const host = view.host;
        if (key.act === "shift") { shifted = !shifted; return; }
        if (key.act === "symbols") { symbols = !symbols; return; }
        if (key.act === "enter") { host.submit(); return; }
        if (host.busy || host.done || host.blocked) return;
        if (key.act === "back") { host.type([...host.typed].slice(0, -1).join("")); return; }
        host.type(host.typed + key.text);
        shifted = false;
    }
    onVisibleChanged: { shifted = false; symbols = false; }

    MouseArea { anchors.fill: parent } // a11y: not a control
    Column {
        anchors { fill: parent; margins: board.view.px(12) }
        spacing: board.gap
        Repeater {
            // By count, so Shift changes the letters and leaves the keys in place.
            model: board.rows.length
            Row {
                id: line
                required property int index
                readonly property var keys: board.rows[index] || []
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: board.gap
                Repeater {
                    model: line.keys.length
                    Press {
                        id: cap
                        required property int index
                        readonly property var key: line.keys[index] || ({ text: "" })
                        view: board.view
                        width: board.wide(key)
                        height: (board.height - 2 * board.view.px(12) - 4 * board.gap) / 5
                        radius: board.view.px(Style.radius.control)
                        rest: Style.tone.raised
                        icon: ({ shift: "shift", back: "back", enter: "enter" })[key.act] || ""
                        label: key.act === "space" ? "" : key.text
                        name: ({ shift: "Shift", back: "Delete", enter: "Enter", space: "Space", symbols: "Symbols" })[key.act] || key.text
                        strong: key.act === "shift" && board.big
                        textSize: key.act ? Style.text.heading : Style.text.display
                        onPressed: board.press(key)
                    }
                }
            }
        }
    }
}
