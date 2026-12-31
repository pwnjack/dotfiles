pragma ComponentBehavior: Bound
import QtQuick
import "model.mjs" as Model
import "style"
import "style/style.mjs" as Style

// ① What is pending. Package names stay behind the disclosure, which is
// collapsed every time the card opens (shell.qml resets `expanded`).
Column {
    id: view
    required property var card
    required property var controller
    readonly property var info: Model.summary(controller.plan, controller.planError, controller.planBlocked)
    readonly property bool canUpdate: info.canUpdate
    readonly property int rowHeight: card.px(24)
    readonly property real listHeight: Math.min(list.count * rowHeight + 2, card.px(214))
    // The disclosure's own animation is running. Card.qml lets the frame track
    // it frame by frame then, instead of easing after it a beat behind.
    readonly property bool resizing: listClip.height !== (controller.expanded ? listHeight : 0)
    spacing: card.px(14)

    function focusPrimary() {
        (view.info.canUpdate ? update : later).forceActiveFocus();
    }
    // The plan arrives after the card opens: Update takes focus when it
    // appears, behind the same key guard as a newly shown view. A newer check
    // can also take it away again, and focus goes back to Later.
    onCanUpdateChanged: if (card.mode === "summary") {
        if (canUpdate) card.armKeys();
        focusPrimary();
    }
    // A newer check replacing the shown plan changes what Update would do:
    // a Return meant for the old list must not start it.
    Connections {
        target: view.controller
        function onPlanChanged() { if (view.card.mode === "summary") view.card.armKeys(); }
    }

    Header {
        width: parent.width
        card: view.card
        busy: view.info.busy || view.controller.refreshing
        title: view.info.title
        subtitle: view.info.subtitle
    }

    Column {
        width: parent.width
        visible: view.info.repo > 0
        Item {
            width: parent.width
            height: view.card.px(32)
            Accessible.role: Accessible.Button
            Accessible.name: disclosureLabel.text
            Accessible.onPressAction: if (enabled) view.controller.toggleList()
            Rectangle {
                anchors.fill: parent
                radius: view.card.px(Style.radius.control)
                color: disclosure.containsMouse ? Qt.rgba(view.card.foreground.r, view.card.foreground.g, view.card.foreground.b, 0.07) : "transparent"
            }
            Row {
                anchors.left: parent.left
                anchors.leftMargin: view.card.px(10)
                anchors.verticalCenter: parent.verticalCenter
                spacing: view.card.px(8)
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(0xf0142)
                    Accessible.ignored: true
                    color: view.card.dim
                    font.family: view.card.monoFont
                    font.pixelSize: view.card.px(Style.icon.inline)
                    rotation: view.controller.expanded ? 90 : 0
                    Behavior on rotation { Glide {} }
                }
                Text {
                    id: disclosureLabel
                    Accessible.ignored: true
                    anchors.verticalCenter: parent.verticalCenter
                    text: (view.controller.expanded ? "Hide" : "Show") + " packages"
                    color: view.card.foreground
                    font.family: view.card.monoFont
                    font.pixelSize: view.card.px(Style.text.body)
                }
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: view.card.px(10)
                anchors.verticalCenter: parent.verticalCenter
                text: view.info.repo
                color: view.card.dim
                font.family: view.card.monoFont
                font.pixelSize: view.card.px(Style.text.body)
                font.features: ({ "tnum": 1 })
            }
            MouseArea {
                id: disclosure
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: view.controller.toggleList()
            }
        }
        Item {
            id: listClip
            objectName: "listClip"
            width: parent.width
            clip: true
            height: view.controller.expanded ? view.listHeight : 0
            Behavior on height { Glide {} }
            Rectangle { width: parent.width; height: 1; color: view.card.hairline }
            // Full height from the start, so the rows exist before the
            // first frame of the reveal instead of being built during it.
            ListView {
                id: list
                y: 1
                width: parent.width
                height: view.listHeight - 2
                model: view.controller.plan ? view.controller.plan.repo : []
                boundsBehavior: Flickable.StopAtBounds
                delegate: Item {
                    id: row
                    required property var modelData
                    width: ListView.view.width
                    height: view.rowHeight
                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: view.card.px(10)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: view.card.px(8)
                        Text {
                            id: name
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, row.width - view.card.px(32) - version.width
                                - (tag.visible ? tag.width + view.card.px(8) : 0))
                            textFormat: Text.PlainText
                            text: row.modelData.name
                            elide: Text.ElideRight
                            color: view.card.foreground
                            font.family: view.card.monoFont
                            font.pixelSize: view.card.px(Style.text.small)
                        }
                        // The mockup's tag on a package that replaces the running kernel.
                        Rectangle {
                            id: tag
                            visible: row.modelData.kernel === true
                            anchors.verticalCenter: parent.verticalCenter
                            width: tagText.implicitWidth + view.card.px(8)
                            height: tagText.implicitHeight
                            radius: view.card.px(Style.radius.mark)
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.rgba(view.card.accent.r, view.card.accent.g, view.card.accent.b, 0.5)
                            Text {
                                id: tagText
                                anchors.centerIn: parent
                                text: "restart"
                                color: view.card.accent
                                font.family: view.card.monoFont
                                font.pixelSize: view.card.px(Style.text.small)
                                font.letterSpacing: 0.6
                            }
                        }
                    }
                    Text {
                        id: version
                        anchors.right: parent.right
                        anchors.rightMargin: view.card.px(10)
                        anchors.verticalCenter: parent.verticalCenter
                        textFormat: Text.StyledText
                        text: Model.versionMarkup(row.modelData.old, row.modelData.new, String(view.card.accent))
                        color: view.card.dim
                        font.family: view.card.monoFont
                        font.pixelSize: view.card.px(Style.text.small)
                        font.features: ({ "tnum": 1 })
                    }
                }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: view.card.hairline }
        }
    }

    Item {
        visible: view.info.terminal !== ""
        width: parent.width
        height: terminalLink.implicitHeight
        Text {
            anchors.left: parent.left
            anchors.leftMargin: view.card.px(10)
            anchors.right: terminalLink.left
            anchors.rightMargin: view.card.px(10)
            anchors.verticalCenter: parent.verticalCenter
            objectName: "note"
            elide: Text.ElideRight
            text: view.info.note
            color: view.card.dim
            font.family: view.card.monoFont
            font.pixelSize: view.card.px(Style.text.body)
        }
        Text {
            id: terminalLink
            objectName: "terminalLink"
            anchors.right: parent.right
            anchors.rightMargin: view.card.px(10)
            anchors.verticalCenter: parent.verticalCenter
            text: "Update in terminal"
            color: view.card.accent
            font.family: view.card.monoFont
            font.pixelSize: view.card.px(Style.text.body)
            font.underline: true
            Accessible.role: Accessible.Link
            Accessible.name: text
            Accessible.onPressAction: if (enabled) view.controller.terminal(view.info.terminal)
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: view.controller.terminal(view.info.terminal)
            }
        }
    }

    Item {
        width: parent.width
        height: buttons.height
        // How old the shown plan is, so a saved one never passes for a new check.
        Row {
            id: freshness
            anchors.left: parent.left
            anchors.leftMargin: view.card.px(10)
            anchors.verticalCenter: parent.verticalCenter
            spacing: view.card.px(6)
            visible: checked.text !== ""
            Text {
                id: clockGlyph
                anchors.verticalCenter: parent.verticalCenter
                text: String.fromCodePoint(0xf0150)   // clock-outline
                color: view.card.dim
                font.family: view.card.monoFont
                font.pixelSize: view.card.px(Style.icon.small)
            }
            Text {
                id: checked
                objectName: "checked"
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, buttons.x - view.card.px(10) - freshness.x - clockGlyph.width - freshness.spacing)
                elide: Text.ElideRight
                text: view.controller.planError ? "" : Model.checkedLine(view.controller.plan, view.controller.clock, view.controller.refreshing)
                color: view.card.dim
                font.family: view.card.monoFont
                font.pixelSize: view.card.px(Style.text.small)
            }
        }
        Row {
            id: buttons
            anchors.right: parent.right
            spacing: view.card.px(8)
            CardButton {
                id: later
                card: view.card
                text: view.info.canUpdate ? "Later" : "Close"
                hint: "Esc"
                onClicked: view.controller.close()
            }
            CardButton {
                id: update
                card: view.card
                visible: view.info.canUpdate
                kind: "primary"
                text: "Update"
                hint: "↵"
                onClicked: view.controller.start()
            }
        }
    }
}
