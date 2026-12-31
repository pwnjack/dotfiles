import QtQuick
import "style.mjs" as Style

// Windows make room for one another, as Hyprland's own do.
NumberAnimation {
    duration: Style.time.settle
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Style.curve.settle
}
