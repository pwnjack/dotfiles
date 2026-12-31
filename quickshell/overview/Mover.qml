import QtQuick

// Something with a place on the screen. It is drawn between two of them: where
// it was when the last change came, and where the layout wants it. The view's
// one clock says how far along it is, so everything on screen moves together
// and a change in mid-flight starts from what is shown.
Item {
    id: mover
    required property var view
    property var from: null
    property var to: null
    // The frame follows the clock's own, slower curve (see Overview.go).
    property real along: view.along
    readonly property bool placed: from !== null && to !== null

    function at(key) { return placed ? from[key] + (to[key] - from[key]) * along : 0; }
    readonly property real px: at("x")
    readonly property real py: at("y")
    readonly property real ps: at("s")
    readonly property real po: Math.max(0, Math.min(1, at("o")))

    function snapshot() {
        const shown = {};
        for (const key in to) shown[key] = at(key);
        return shown;
    }
    // aim(place): go there from what is shown. aim(place, start): from `start`.
    function aim(place, start) {
        from = start || (placed ? snapshot() : place);
        to = place;
    }
}
