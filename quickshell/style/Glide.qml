import QtQuick
import "style.mjs" as Style

// Something moves, grows or opens.
NumberAnimation {
    duration: Style.time.travel
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Style.curve.travel
}
