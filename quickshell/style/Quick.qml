import QtQuick
import "style.mjs" as Style

// Something leaves, or answers the pointer.
NumberAnimation {
    duration: Style.time.quick
    easing.type: Easing.OutCubic
}
