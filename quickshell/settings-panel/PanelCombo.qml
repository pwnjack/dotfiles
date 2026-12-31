pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style/style.mjs" as Style

// The panel's dropdown: a compact popup button sized to its longest choice, with a
// themed, in-scene popup capped at 320 px. A value missing from its choices is
// displayed instead of going blank.
ComboBox {
    id: combo
    required property var theme
    property var choices: []
    property var value
    property string key: ""
    property bool commitOnArrows: true
    property bool dimmed: !enabled
    // For choices with an `icon` (an app): turns an icon name into a picture's URL, "" when the theme has none.
    property var iconSource: null
    readonly property bool pictured: choices.some(item => item.icon !== undefined)
    readonly property bool open: popup.visible
    signal picked(var value)
    objectName: "select-" + key
    implicitHeight: 28
    // The text item carries its own insets (10 left, 26 right for the chevron); the style's
    // padding, which reserves room for the indicator again, would truncate a label that fits.
    leftPadding: 0
    rightPadding: 0
    // At least as wide as a text field, so a page's controls share their left edge, and wider
    // for a label that needs it. Measured once per choices change, not per frame.
    implicitWidth: Math.max(200, Math.min(260, Math.ceil(widest) + 42 + (pictured ? 26 : 0)))
    readonly property real widest: {
        let width = metrics.advanceWidth(String(combo.displayText));
        for (const item of combo.choices) width = Math.max(width, metrics.advanceWidth(String(item.label)));
        return width;
    }
    FontMetrics { id: metrics; font.pixelSize: Style.text.body }
    hoverEnabled: true
    opacity: dimmed ? 0.42 : 1
    property string filter: ""
    property int filterIndex: -1
    readonly property bool filterable: combo.choices.length > 20
    readonly property var shown: {
        const words = combo.filter.toLocaleLowerCase().trim();
        return words ? combo.choices.filter(item => String(item.label).toLocaleLowerCase().includes(words) || String(item.value).toLocaleLowerCase().includes(words)) : combo.choices;
    }
    model: combo.shown
    textRole: "label"
    currentIndex: combo.shown.findIndex(item => String(item.value) === String(combo.value))
    displayText: currentIndex < 0 ? (combo.choices.find(item => String(item.value) === String(combo.value))?.label ?? String(combo.value ?? "")) : currentText
    onActivated: index => { if (index >= 0 && index < combo.shown.length) combo.picked(combo.shown[index].value); combo.filter = ""; }
    // A closed ComboBox commits on arrows, Home/End/PageUp/PageDown and type-ahead
    // letters. For rows whose write asks for a password, every such key opens the
    // list instead (a typed letter seeds the filter), so no stray key changes a system setting.
    Keys.onPressed: event => {
        if (combo.open || combo.commitOnArrows) return;
        const navigation = [Qt.Key_Up, Qt.Key_Down, Qt.Key_Home, Qt.Key_End, Qt.Key_PageUp, Qt.Key_PageDown].includes(event.key);
        const typed = !navigation && event.text && event.text.trim() && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier));
        if (!navigation && !typed) return;
        combo.popup.open();
        if (typed && combo.filterable) { combo.filter = event.text; combo.filterIndex = combo.shown.length ? 0 : -1; }
        event.accepted = true;
    }
    palette.button: combo.theme.background
    palette.buttonText: combo.theme.foreground
    palette.base: combo.theme.background
    palette.text: combo.theme.foreground
    palette.highlight: combo.theme.accent
    palette.highlightedText: combo.theme.accentText
    contentItem: RowLayout {
        spacing: 8
        ChoiceIcon {
            Layout.leftMargin: 9
            visible: combo.pictured
            theme: combo.theme
            choice: combo.choices.find(item => String(item.value) === String(combo.value)) || ({})
            source: combo.iconSource
        }
        Text {
            textFormat: Text.PlainText
            text: combo.displayText
            color: combo.theme.foreground
            font.pixelSize: Style.text.body
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            leftPadding: combo.pictured ? 0 : 10
            rightPadding: 26
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
    indicator: Text {
        x: combo.width - width - 8
        y: (combo.height - height) / 2
        // md-chevron_down
        text: String.fromCodePoint(0xf0140)
        font.family: combo.theme.iconFont
        font.pixelSize: Style.icon.inline
        color: combo.theme.dim
    }
    delegate: ItemDelegate {
        id: choice
        required property int index
        required property var modelData
        width: combo.popup.width - 8
        height: 32
        hoverEnabled: true
        highlighted: combo.filterable ? combo.filterIndex === index : combo.highlightedIndex === index
        onHoveredChanged: { if (hovered && combo.filterable) combo.filterIndex = index; }
        readonly property bool current: String(modelData.value) === String(combo.value)
        leftPadding: 7; rightPadding: 8; topPadding: 0; bottomPadding: 0
        contentItem: RowLayout {
            spacing: 8
            ChoiceIcon {
                visible: combo.pictured
                theme: combo.theme
                choice: choice.modelData
                source: combo.iconSource
                lit: choice.highlighted
            }
            Text {
                textFormat: Text.PlainText
                text: choice.modelData.label
                color: choice.highlighted ? combo.theme.accentText : combo.theme.foreground
                font.pixelSize: Style.text.body
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            // The highlight follows the pointer; the tick stays on what is set now.
            Text {
                objectName: "current-" + combo.key + "-" + choice.modelData.value
                visible: choice.current
                // md-check
                text: String.fromCodePoint(0xf012c)
                font.family: combo.theme.iconFont; font.pixelSize: Style.icon.inline
                color: choice.highlighted ? combo.theme.accentText : combo.theme.accent
                Accessible.ignored: true
            }
        }
        background: Rectangle { radius: Style.radius.control; color: choice.highlighted ? combo.theme.accent : combo.theme.plate }
    }
    popup: Popup {
        objectName: "choices-" + combo.key
        // Keep the popup in the panel scene, independent of platform menus.
        popupType: Popup.Item
        y: combo.height + 4
        // The button and its list share both edges; a narrow button still opens a readable list.
        width: Math.max(combo.width, 200)
        x: combo.width - width
        // Keeps a right-aligned popup inside the window when its combo sits near the left edge.
        margins: 8
        padding: 4
        implicitHeight: Math.min(contentItem.implicitHeight + topPadding + bottomPadding, 320)
        onOpened: { combo.filter = ""; combo.filterIndex = -1; if (combo.filterable) filterField.forceActiveFocus();
            // A long list opens at the current choice, not at the top.
            if (combo.currentIndex > 0) list.positionViewAtIndex(combo.currentIndex, ListView.Center); }
        onClosed: { combo.filter = ""; combo.filterIndex = -1; }
        background: Rectangle {
            radius: Style.radius.control
            color: combo.theme.plate
            border.color: Qt.rgba(combo.theme.foreground.r, combo.theme.foreground.g, combo.theme.foreground.b, 0.18)
        }
        contentItem: ColumnLayout {
            spacing: 4
            PanelField {
                id: filterField
                theme: combo.theme
                objectName: "filter-" + combo.key
                visible: combo.filterable
                Layout.fillWidth: true
                placeholderText: "Type to filter"
                text: combo.filter
                onTextEdited: { combo.filter = text; combo.filterIndex = combo.shown.length && combo.filter ? 0 : -1; }
                // With no matches there is nothing to highlight: the index stays -1.
                Keys.onDownPressed: combo.filterIndex = combo.shown.length ? Math.min(combo.filterIndex + 1, combo.shown.length - 1) : -1
                Keys.onUpPressed: combo.filterIndex = combo.shown.length ? Math.max(combo.filterIndex - 1, 0) : -1
                Keys.onReturnPressed: { if (combo.filterIndex >= 0 && combo.filterIndex < combo.shown.length) { combo.activated(combo.filterIndex); combo.popup.close(); } }
                Keys.onEnterPressed: { if (combo.filterIndex >= 0 && combo.filterIndex < combo.shown.length) { combo.activated(combo.filterIndex); combo.popup.close(); } }
                Keys.onEscapePressed: combo.popup.close()
            }
            ListView {
                id: list
                clip: true
                ScrollBar.vertical: PanelScrollBar { theme: combo.theme }
                Layout.fillWidth: true
                implicitHeight: Math.min(contentHeight, combo.filterable ? 272 : 312)
                model: combo.popup.visible ? combo.delegateModel : null
                currentIndex: combo.filterable ? combo.filterIndex : combo.highlightedIndex
                boundsBehavior: Flickable.StopAtBounds
            }
        }
    }
    background: Rectangle {
        radius: Style.radius.control
        color: combo.down || combo.open ? combo.theme.pressed : combo.hovered ? combo.theme.hover : combo.theme.raised
        border.width: combo.visualFocus ? 2 : 1
        border.color: combo.visualFocus ? combo.theme.accent : combo.theme.line
    }
    // An app's icon, or a glyph when it has none, in the same 18 px.
    component ChoiceIcon: Item {
        id: mark
        required property var theme
        property var choice: ({})
        property var source: null
        property bool lit: false
        readonly property string url: choice.icon && source ? source(choice.icon) : ""
        implicitWidth: 18; implicitHeight: 18
        Image {
            anchors.fill: parent
            visible: !!mark.url
            source: mark.url
            sourceSize: Qt.size(36, 36)
            asynchronous: true
        }
        Text {
            anchors.centerIn: parent
            visible: !mark.url
            // md-application_outline
            text: mark.theme.glyph(mark.choice.glyph || "f0614")
            font.family: mark.theme.iconFont; font.pixelSize: Style.icon.row
            color: mark.lit ? mark.theme.accentText : mark.theme.accent
            Accessible.ignored: true
        }
    }
}
