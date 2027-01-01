pragma ComponentBehavior: Bound
import QtQuick
import "model.mjs" as Model
import "greet/style"
import "style/style.mjs" as Style

// One app in the list: its newest notification, or all of them when open.
Rectangle {
    id: box
    required property var view
    required property var group
    readonly property var controller: view.controller
    readonly property bool opened: view.open === group.app
    readonly property int more: group.entries.length - 1
    height: inside.height + view.px(20)
    radius: view.px(Style.radius.group)
    color: Qt.alpha(controller.foreground, Style.tone.raised)
    Column {
        id: inside
        x: box.view.px(12)
        y: box.view.px(8)
        width: parent.width - 2 * x
        spacing: box.view.px(6)
        Item {
            width: parent.width
            height: box.view.px(30)
            Mark { id: mark; anchors.verticalCenter: parent.verticalCenter; size: 24; view: box.view; entry: box.group.entries[0] }
            Text {
                anchors { left: mark.right; leftMargin: box.view.px(10); right: cross.left; verticalCenter: parent.verticalCenter }
                text: box.group.app
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: box.controller.foreground
                font.pixelSize: box.view.px(Style.text.body)
                font.weight: Font.DemiBold
            }
            CloseButton { id: cross; anchors { right: parent.right; rightMargin: -box.view.px(4); verticalCenter: parent.verticalCenter } view: box.view; name: "Clear " + box.group.app; onClicked: box.controller.clearApp(box.group.app) }
        }
        Repeater {
            model: box.opened ? box.group.entries : box.group.entries.slice(0, 1)
            Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool current: box.view.at === modelData
                width: inside.width
                height: words.height + box.view.px(12)
                radius: box.view.px(Style.radius.control)
                color: Qt.alpha(box.controller.foreground, current || area.containsMouse && modelData.opens ? Style.tone.raised : 0)
                onCurrentChanged: if (current) box.view.reveal(row)
                Accessible.role: Accessible.ListItem
                Accessible.name: modelData.title + (modelData.body ? ". " + modelData.body : "")
                Accessible.onPressAction: if (enabled) box.controller.press(modelData)
                Rectangle { visible: row.index > 0; width: parent.width; height: 1; y: -box.view.px(3); color: Qt.alpha(box.controller.foreground, Style.tone.line) }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: row.modelData.opens ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: box.controller.press(row.modelData) }
                Column {
                    id: words
                    y: box.view.px(6)
                    width: parent.width
                    spacing: box.view.px(2)
                    Item {
                        width: parent.width
                        height: title.height
                        Text {
                            id: title
                            width: parent.width - when.width - box.view.px(10)
                            text: row.modelData.title
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            color: box.controller.foreground
                            font.pixelSize: box.view.px(Style.text.body)
                            font.weight: Font.DemiBold
                        }
                        Text { id: when; anchors.right: parent.right; textFormat: Text.PlainText; text: Model.age(row.modelData.at, box.controller.now); color: box.view.dim; font.pixelSize: box.view.px(Style.text.small) }
                    }
                    Text {
                        width: parent.width
                        visible: text !== ""
                        text: row.modelData.body
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: 6
                        elide: Text.ElideRight
                        color: box.view.dim
                        font.pixelSize: box.view.px(Style.text.body)
                    }
                    Item { width: 1; height: box.view.px(6); visible: extras.visible }
                    Extras { id: extras; width: parent.width; view: box.view; entry: row.modelData }
                }
            }
        }
        Text {
            id: link
            objectName: "more"
            visible: box.more > 0
            width: parent.width
            topPadding: box.view.px(4)
            bottomPadding: box.view.px(2)
            text: box.opened ? "Show less" : box.more + " more"
            color: linkArea.containsMouse ? box.controller.foreground : box.view.dim
            font.pixelSize: box.view.px(Style.text.small)
            Accessible.role: Accessible.Button
            Accessible.name: text
            Accessible.onPressAction: if (enabled) box.view.open = box.opened ? "" : box.group.app
            MouseArea { id: linkArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: box.view.open = box.opened ? "" : box.group.app }
        }
    }
}
