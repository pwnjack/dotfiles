pragma ComponentBehavior: Bound
import QtQuick
import "model.mjs" as Model
import "style/style.mjs" as Style

// The bar itself: a field, the sections, the list and a line of key hints.
// It draws the controller's rows and reports keys and clicks back to it.
//   controller  query, section, rows, selected, current, confirming, problem,
//               preview, filesBusy, queued, the colours and monoFont;
//               setQuery, setSection, stepSection, step, select, activate,
//               activateOther, remove, close, iconSource
FocusScope {
    id: view
    required property var controller
    signal framePresented()
    focus: true

    readonly property color background: controller.background
    readonly property color foreground: controller.foreground
    readonly property color accent: controller.accent
    readonly property color accentInk: controller.accentInk
    readonly property string monoFont: controller.monoFont
    readonly property string iconFont: "Symbols Nerd Font"
    function tone(alpha) { return Qt.rgba(foreground.r, foreground.g, foreground.b, alpha); }
    readonly property color dim: tone(Style.tone.dim)
    readonly property color line: tone(Style.tone.line)
    readonly property color chosen: Qt.rgba(accent.r, accent.g, accent.b, 0.17)

    // The shortcuts overlay's scale: the same physical size on a 1440p panel.
    readonly property real uiScale: Math.max(1, Math.min(1.6, Math.min(height, width * 9 / 16) / 1000))
    function px(size) { return Math.round(size * uiScale); }
    function glyph(hex) { return hex ? String.fromCodePoint(parseInt(hex, 16)) : ""; }
    readonly property bool previewing: controller.section === "clipboard" && !!controller.current && controller.current.kind === "clip"

    Connections {
        target: view.Window.window
        function onFrameSwapped() { view.framePresented(); }
    }

    MouseArea { anchors.fill: parent; onClicked: view.controller.close() } // a11y: not a control

    Rectangle {
        id: card
        objectName: "card"
        width: Math.min(view.width - view.px(32), view.px(760))
        // A fixed height: results narrow inside it and nothing jumps.
        height: Math.min(view.height * 0.7, view.px(560))
        x: Math.round((view.width - width) / 2)
        y: Math.round((view.height - height) * 0.4)
        radius: view.px(Style.radius.panel)
        color: Qt.rgba(view.background.r, view.background.g, view.background.b, 0.93)
        border.width: 1
        border.color: view.tone(Style.tone.outline)
        MouseArea { anchors.fill: parent } // a11y: not a control

        Item {
            id: field
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: view.px(62)
            Text {
                id: lens
                anchors { left: parent.left; leftMargin: view.px(22); verticalCenter: parent.verticalCenter }
                text: view.glyph("f0349")
                font.family: view.iconFont
                font.pixelSize: view.px(Style.icon.large)
                color: view.dim
                Accessible.ignored: true
            }
            TextInput {
                id: input
                objectName: "input"
                anchors { left: lens.right; leftMargin: view.px(14); right: busy.left; rightMargin: view.px(12); verticalCenter: parent.verticalCenter }
                focus: true
                clip: true
                color: view.foreground
                selectionColor: view.accent
                selectedTextColor: view.accentInk
                font.pixelSize: view.px(Style.text.heading)
                Accessible.role: Accessible.EditableText
                Accessible.name: hint.text
                onTextEdited: view.controller.setQuery(text)
                Keys.onPressed: event => view.press(event)
                Text {
                    id: hint
                    visible: !input.text && !input.preeditText
                    text: Model.SECTIONS.find(section => section.id === view.controller.section).hint
                    font: input.font
                    color: view.tone(0.55)
                }
            }
            // The controller clears the query itself when the bar reopens.
            Connections {
                target: view.controller
                function onQueryChanged() { if (input.text !== view.controller.query) input.text = view.controller.query; }
            }
            Text {
                id: busy
                anchors { right: parent.right; rightMargin: view.px(22); verticalCenter: parent.verticalCenter }
                text: "Searching…"
                visible: view.controller.filesBusy && !!view.controller.query
                font.pixelSize: view.px(Style.text.small)
                color: view.dim
            }
        }

        Row {
            id: tabs
            anchors { top: field.bottom; left: parent.left; leftMargin: view.px(16) }
            height: view.px(32)
            spacing: view.px(6)
            Repeater {
                model: Model.SECTIONS
                delegate: Rectangle {
                    id: tab
                    required property var modelData
                    readonly property bool on: modelData.id === view.controller.section
                    objectName: "tab-" + modelData.id
                    width: tabText.implicitWidth + view.px(24)
                    height: view.px(32)
                    radius: view.px(Style.radius.control)
                    color: on ? view.accent : tabArea.containsMouse ? view.tone(0.13) : view.tone(0.07)
                    function choose() { view.controller.setSection(tab.modelData.id); input.forceActiveFocus(); }
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.title
                    Accessible.checkable: true
                    Accessible.checked: on
                    Accessible.onPressAction: if (enabled) choose()
                    Text {
                        id: tabText
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: tab.modelData.title
                        font.pixelSize: view.px(Style.text.body)
                        font.weight: Font.Medium
                        color: tab.on ? view.accentInk : view.foreground
                        Accessible.ignored: true
                    }
                    MouseArea { id: tabArea; anchors.fill: parent; hoverEnabled: true; onClicked: tab.choose() }
                }
            }
        }
        Rectangle { id: rule; anchors { top: tabs.bottom; topMargin: view.px(12); left: parent.left; right: parent.right }  height: 1; color: view.line }

        ListView {
            id: list
            objectName: "list"
            anchors { top: rule.bottom; bottom: footer.top; left: parent.left; leftMargin: view.px(10) }
            width: view.previewing ? Math.round(card.width * 0.46) : card.width - view.px(20)
            topMargin: view.px(6)
            bottomMargin: view.px(8)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            reuseItems: true
            model: view.controller.rows
            currentIndex: view.controller.selected
            highlightFollowsCurrentItem: false
            // The first row brings its heading along.
            onCurrentIndexChanged: Qt.callLater(show)
            onModelChanged: Qt.callLater(show)
            function show() { if (currentIndex <= 0) contentY = originY - topMargin; else positionViewAtIndex(currentIndex, ListView.Contain); }
            delegate: ResultRow {
                required property int index
                required property var modelData
                width: list.width
                view: view
                row: modelData
                on: index === view.controller.selected
                confirming: view.controller.confirming === modelData.key
                onPointed: view.controller.select(index)
                onPressed: { view.controller.select(index); view.controller.activate(); }
            }
        }

        Rectangle { visible: view.previewing; anchors { left: list.right; leftMargin: view.px(10); top: rule.bottom; bottom: footer.top }  width: 1; color: view.line }
        Item {
            objectName: "preview"
            visible: view.previewing && view.controller.preview.key === view.controller.current?.key
            anchors { left: list.right; leftMargin: view.px(26); right: parent.right; rightMargin: view.px(18); top: rule.bottom; topMargin: view.px(16); bottom: footer.top; bottomMargin: view.px(16) }
            clip: true
            Text {
                width: parent.width
                height: parent.height
                textFormat: Text.PlainText
                text: view.controller.preview.text
                wrapMode: Text.WrapAnywhere
                elide: Text.ElideRight
                font.family: view.monoFont
                font.pixelSize: view.px(Style.text.body)
                color: view.foreground
            }
            Image {
                width: Math.min(parent.width, implicitWidth)
                height: parent.height
                source: view.controller.preview.image
                fillMode: Image.PreserveAspectFit
                verticalAlignment: Image.AlignTop
                sourceSize.width: Math.round(parent.width)
                asynchronous: true
                cache: false
                Accessible.role: Accessible.Graphic
                Accessible.name: "The copied image"
            }
        }

        Text {
            objectName: "empty"
            anchors.centerIn: list
            width: list.width - view.px(40)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
            visible: !view.controller.rows.length
            text: view.controller.problem ? view.controller.problem : view.controller.filesBusy ? "Searching…"
                : view.controller.section === "clipboard" && !view.controller.query ? "Nothing copied yet"
                : view.controller.section === "files" && view.controller.query.trim().length === 1 ? "Type one more letter" : "Nothing found"
            font.pixelSize: view.px(Style.text.title)
            color: view.dim
        }

        Rectangle { anchors { bottom: footer.top; left: parent.left; right: parent.right }  height: 1; color: view.line }
        Item {
            id: footer
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: view.px(20); rightMargin: view.px(20) }
            height: view.px(40)
            readonly property var verbs: Model.verbs(view.controller.current)
            Text {
                objectName: "hints"
                anchors { left: parent.left; right: tabHint.left; rightMargin: view.px(12); verticalCenter: parent.verticalCenter }
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: view.controller.problem ? view.controller.problem
                    : view.controller.confirming ? "Press Enter again to forget every entry"
                    : [footer.verbs.main && "Enter: " + footer.verbs.main, footer.verbs.other && "Ctrl Enter: " + footer.verbs.other,
                        footer.verbs.remove && "Shift Delete: " + footer.verbs.remove].filter(Boolean).join("    ")
                font.pixelSize: view.px(Style.text.small)
                color: view.dim
            }
            Text {
                id: tabHint
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: "Tab: next section"
                font.pixelSize: view.px(Style.text.small)
                color: view.dim
            }
        }
    }

    function press(event) {
        const ctrl = event.modifiers & Qt.ControlModifier, shift = event.modifiers & Qt.ShiftModifier;
        switch (event.key) {
        case Qt.Key_Escape: controller.close(); break;
        case Qt.Key_Down: controller.step(1); break;
        case Qt.Key_Up: controller.step(-1); break;
        case Qt.Key_PageDown: controller.step(8); break;
        case Qt.Key_PageUp: controller.step(-8); break;
        case Qt.Key_Tab: controller.stepSection(1); break;
        case Qt.Key_Backtab: controller.stepSection(-1); break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (event.isAutoRepeat) break;
            if (ctrl) controller.activateOther(); else controller.activate();
            break;
        case Qt.Key_Delete:
            if (!shift) return;
            controller.remove();
            break;
        case Qt.Key_N:
            if (!ctrl) return;
            controller.step(1);
            break;
        case Qt.Key_P:
            if (!ctrl) return;
            controller.step(-1);
            break;
        case Qt.Key_Backspace:
            // On an empty field it leaves the section, as in a path.
            if (input.text || controller.section === "all") return;
            controller.setSection("all");
            break;
        default: return;
        }
        event.accepted = true;
    }
}
