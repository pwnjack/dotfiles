import QtQuick
import "style.mjs" as Style

// Something appears.
NumberAnimation {
    duration: Style.time.fade
    easing.type: Easing.OutCubic
}
