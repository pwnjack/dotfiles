pragma ComponentBehavior: Bound
import QtQuick
import "style/style.mjs" as Style

// One result, with its group's heading above it when it is the first.
Item {
    id: item
    required property var view
    required property var row
    required property bool on
    property bool confirming: false
    signal pointed()
    signal pressed()

    readonly property bool sum: row.kind === "sum"
    readonly property string iconSource: row.icon ? view.controller.iconSource(row.icon) : ""
    height: heading.height + body.height

    Text {
        id: heading
        objectName: "heading"
        x: item.view.px(12)
        visible: item.row.header
        height: visible ? item.view.px(30) : 0
        verticalAlignment: Text.AlignBottom
        bottomPadding: item.view.px(5)
        text: item.row.group
        font.pixelSize: item.view.px(Style.text.small)
        font.weight: Font.DemiBold
        color: item.view.accent
        Accessible.role: Accessible.Heading
    }
    Rectangle {
        id: body
        objectName: "row"
        anchors { left: parent.left; right: parent.right; top: heading.bottom }
        height: item.view.px(item.sum ? 78 : 46)
        radius: item.view.px(Style.radius.group)
        color: item.on || item.sum ? item.view.chosen : "transparent"
        Accessible.role: Accessible.ListItem
        Accessible.name: item.sum ? item.row.detail + " " + item.row.title : item.row.title + (item.row.detail ? ", " + item.row.detail : "")
        Accessible.selected: item.on
        Accessible.onPressAction: if (enabled) item.pressed()

        Column {
            visible: item.sum
            anchors { left: parent.left; right: parent.right; margins: item.view.px(16); verticalCenter: parent.verticalCenter }
            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: item.sum ? item.row.detail : ""
                font.pixelSize: item.view.px(Style.text.body)
                color: item.view.dim
                Accessible.ignored: true
            }
            Text {
                objectName: "result"
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: item.sum ? item.row.title : ""
                font.pixelSize: item.view.px(Style.text.display)
                font.weight: Font.DemiBold
                color: item.view.foreground
                Accessible.ignored: true
            }
        }

        Item {
            id: badge
            visible: !item.sum
            anchors { left: parent.left; leftMargin: item.view.px(10); verticalCenter: parent.verticalCenter }
            width: item.view.px(28)
            height: width
            Image {
                anchors.fill: parent
                visible: item.iconSource !== ""
                source: item.iconSource
                sourceSize: Qt.size(width, height)
                asynchronous: true
                Accessible.ignored: true
            }
            Text {
                anchors.centerIn: parent
                visible: item.iconSource === ""
                text: item.row.emoji || item.view.glyph(item.row.glyph || (item.row.kind === "window" ? "f05b1" : "f003b"))
                font.family: item.row.emoji ? "Noto Color Emoji" : item.view.iconFont
                font.pixelSize: item.view.px(Style.icon.large)
                color: item.view.dim
                Accessible.ignored: true
            }
        }
        Text {
            id: title
            objectName: "title"
            visible: !item.sum
            anchors { left: badge.right; leftMargin: item.view.px(12); verticalCenter: parent.verticalCenter }
            // The title has the room first; what is left goes to the detail.
            width: Math.min(implicitWidth, caps.x - x - item.view.px(12))
            elide: Text.ElideRight
            maximumLineCount: 1
            textFormat: Text.PlainText
            text: item.confirming ? "Press Enter again to clear everything" : item.row.title
            font.pixelSize: item.view.px(Style.text.title)
            color: item.view.foreground
            Accessible.ignored: true
        }
        Text {
            visible: !item.sum && width > item.view.px(40)
            anchors { left: title.right; leftMargin: item.view.px(10); baseline: title.baseline }
            width: Math.min(implicitWidth, caps.x - x - item.view.px(12))
            elide: item.row.kind === "file" ? Text.ElideMiddle : Text.ElideRight
            maximumLineCount: 1
            textFormat: Text.PlainText
            text: item.row.detail || ""
            font.pixelSize: item.view.px(Style.text.small)
            color: item.view.dim
            Accessible.ignored: true
        }
        Row {
            id: caps
            anchors { right: parent.right; rightMargin: item.view.px(10); verticalCenter: parent.verticalCenter }
            spacing: item.view.px(4)
            Repeater {
                model: item.row.keys || []
                delegate: Rectangle {
                    id: cap
                    required property string modelData
                    width: capText.implicitWidth + item.view.px(12)
                    height: item.view.px(20)
                    radius: item.view.px(Style.radius.mark)
                    color: item.view.tone(0.1)
                    Text {
                        id: capText
                        anchors.centerIn: parent
                        text: cap.modelData
                        font.family: item.view.monoFont
                        font.pixelSize: item.view.px(Style.text.small)
                        color: item.view.dim
                        Accessible.ignored: true
                    }
                }
            }
        }
        // The list moves under a still pointer as results change, and that must
        // not move the selection: only a pointer that moved on screen does.
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            property point last: Qt.point(-1, -1)
            onEntered: last = mapToItem(item.view, mouseX, mouseY)
            onPositionChanged: {
                const at = mapToItem(item.view, mouseX, mouseY);
                if (!item.on && (at.x !== last.x || at.y !== last.y)) item.pointed();
                last = at;
            }
            onClicked: item.pressed()
        }
    }
}
