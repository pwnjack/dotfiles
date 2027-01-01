import QtQuick
import "style/style.mjs" as Style

// What can follow the words: a picture, a progress line, buttons.
Column {
    id: extras
    required property var view
    required property var entry
    spacing: view.px(12)
    visible: entry.wide || entry.progress >= 0 || entry.buttons.length > 0
    Picture {
        objectName: "picture"
        view: extras.view
        visible: extras.entry.wide
        source: extras.entry.wide ? extras.entry.picture : ""
        width: parent.width
        height: extras.view.px(132)
        radius: extras.view.px(Style.radius.group)
        Accessible.role: Accessible.Graphic
        Accessible.name: "Picture"
    }
    Rectangle {
        objectName: "progress"
        visible: extras.entry.progress >= 0
        width: parent.width
        height: extras.view.px(6)
        radius: height / 2
        color: Qt.alpha(extras.view.controller.foreground, 0.18)
        Rectangle { width: parent.width * Math.max(0, extras.entry.progress); height: parent.height; radius: height / 2; color: extras.view.controller.accent }
    }
    Row {
        id: line
        visible: extras.entry.buttons.length > 0
        width: parent.width
        spacing: extras.view.px(8)
        Repeater {
            id: choices
            model: extras.entry.buttons
            NoticeButton {
                required property var modelData
                view: extras.view
                width: (line.width - (choices.count - 1) * line.spacing) / choices.count
                text: modelData.text
                onClicked: extras.view.controller.act(extras.entry, modelData.id)
            }
        }
    }
}
