pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "pages.mjs" as Pages
import "about.mjs" as About
import "style"
import "style/style.mjs" as Style

FocusScope {
    id: view
    required property var controller
    signal framePresented()
    property bool reportedFrame: false
    Connections {
        target: view.Window.window
        function onFrameSwapped() {
            if (!view.reportedFrame) { view.reportedFrame = true; view.framePresented(); }
        }
    }
    readonly property color background: controller.background
    readonly property color foreground: controller.foreground
    readonly property color accent: controller.accent
    readonly property color accentText: controller.accentText
    readonly property color plate: Qt.tint(background, Qt.rgba(foreground.r, foreground.g, foreground.b, 0.055))
    function tone(alpha) { return Qt.rgba(foreground.r, foreground.g, foreground.b, alpha); }
    // Surfaces are opaque tints of the background, so popups drawn with them hide what is under them.
    readonly property color raised: Qt.tint(background, tone(Style.tone.raised))
    readonly property color hover: Qt.tint(background, tone(0.14))
    readonly property color pressed: Qt.tint(background, tone(0.2))
    readonly property color line: tone(Style.tone.line)
    // 75 %: secondary text stays above 4.5:1 on the plate for light palettes too.
    readonly property color dim: tone(Style.tone.dim)
    // Alerts use the semantic error role, with the matugen fallback before generation.
    readonly property color warn: controller.errorColor || "#ffb4ab"
    // Glyphs are Material Design icons from Symbols Nerd Font (ttf-nerd-fonts-symbols), kept as
    // hex code points: text, so they take the label's colour.
    readonly property string iconFont: Style.iconFont
    function glyph(hex) { return hex ? String.fromCodePoint(parseInt(hex, 16)) : ""; }
    readonly property bool searching: !!controller.query.trim()
    readonly property var page: controller.catalog.categories.find(c => c.id === controller.category)
    // The page drawn by its own view, if any; a search shows rows only.
    readonly property string customPage: !searching && Pages.CUSTOM_PAGES.includes(controller.category) ? controller.category : ""
    readonly property var foundPages: searching ? Pages.matchPages(controller.catalog.categories, controller.query) : []
    readonly property var sections: Pages.pageSections(controller.catalog.categories, controller.visibleRows, searching)
    // ── The desktop preview ──
    // Read by look.sh: wallpapers, palettes. null until then, and the preview draws the panel's own colours.
    readonly property var look: controller.look || null
    readonly property bool previewing: !searching && ["appearance", "windows", "bar"].includes(controller.category)
    // Edits not read back yet: a slider being held, or a change still being saved.
    property var live: ({})
    function preview(id, value) { live = Object.assign({}, live, {[id]: value}); }
    readonly property var previewValues: {
        const values = {};
        for (const id of Object.keys(controller.values)) values[id] = controller.values[id].value;
        return Object.assign(values, live);
    }
    property var offeredPalette: null
    // ── Displays ──
    property string chosenDisplay: ""
    readonly property string selectedDisplay: {
        const names = (controller.monitors || []).map(monitor => monitor.name);
        return names.includes(chosenDisplay) ? chosenDisplay : names.includes(controller.mainMonitor) ? controller.mainMonitor : names[0] || "";
    }
    // A section whose catalog entry has titleFrom names the current default device: "Output · Speakers".
    // controller.sound is absent until the sound state loads, and the plain title stands in until then.
    function sectionTitle(section) {
        const sound = controller.sound;
        if (!section.titleFrom || !sound) return section.title;
        const output = section.titleFrom === "sound-output";
        const name = output ? sound.defaultSink : sound.defaultSource;
        const row = (output ? sound.outputs : sound.inputs)?.find(device => device.name === name);
        const label = row ? (row.custom || row.label) : "";
        return label ? section.title + " \u00b7 " + label : section.title;
    }
    // Maintenance waits while a display change is pending: a reload would undo it.
    readonly property bool actionsIdle: !controller.pendingDisplay
    property alias actionsMenu: actionsMenu
    property double now: Date.now()
    property double autoRevertedFor: 0
    property bool justSaved: false
    // The visible countdown. systemd's guard reverts at 20 s even if this never fires.
    Timer {
        interval: 250; repeat: true
        running: !!view.controller.pendingDisplay
        onTriggered: {
            view.now = Date.now();
            const deadline = view.controller.pendingDisplay.deadline;
            // Once per deadline: a revert that failed must not retry every 250 ms.
            if (view.now >= deadline && !view.controller.busy && view.autoRevertedFor !== deadline) {
                view.autoRevertedFor = deadline;
                view.controller.revertDisplay();
            }
        }
    }
    Connections {
        target: view.controller
        // "Saved" for a moment after the queue drains without a problem.
        function onBusyChanged() {
            if (view.controller.busy) view.justSaved = false;
            else if (!view.controller.problem) { view.justSaved = true; savedTimer.restart(); }
        }
        // What was read back replaces the edits, except the one still in hand.
        function onValuesChanged() {
            const held = view.controller.interacting;
            view.live = held && view.live[held] !== undefined ? {[held]: view.live[held]} : {};
        }
        function onCategoryChanged() { view.offeredPalette = null; scroll.contentItem.contentY = 0; pageFade.restart(); }
    }
    Timer { id: savedTimer; interval: 1500; onTriggered: view.justSaved = false }
    // Escape steps back: out of a search first, then out of the panel.
    function stepBack() { if (controller.query) controller.query = ""; else controller.close(); }
    function run(action) { actionsMenu.close(); controller.action(action); }
    focus: true
    Keys.onEscapePressed: stepBack()
    Shortcut { sequence: "Ctrl+F"; onActivated: { search.forceActiveFocus(); search.selectAll(); } }
    // While the ⋯ menu is open, Escape closes the menu (its closePolicy), not the panel.
    Shortcut { sequence: "Escape"; enabled: !actionsMenu.visible; onActivated: view.stepBack() }
    Rectangle { anchors.fill: parent; color: Qt.rgba(view.background.r, view.background.g, view.background.b, 0.24) }
    MouseArea { anchors.fill: parent; onClicked: view.controller.close() } // a11y: not a control
    Rectangle {
        id: panel
        objectName: "settingsPanel"
        anchors.centerIn: parent
        width: Math.min(1080, parent.width - 48)
        height: Math.min(800, parent.height - 48)
        radius: Style.radius.panel
        color: view.controller.surface
        border.color: view.tone(Style.tone.outline)
        MouseArea { anchors.fill: parent } // a11y: not a control; it keeps clicks inside the panel from closing it
        RowLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0
            Rectangle {
                id: sidebar
                Layout.preferredWidth: 236
                Layout.fillHeight: true
                color: view.tone(0.025)
                // Only the panel's outer corners are round.
                topLeftRadius: Style.radius.panel; bottomLeftRadius: Style.radius.panel
                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: view.line }
                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12; anchors.rightMargin: 12; anchors.topMargin: 16; anchors.bottomMargin: 12
                    spacing: 12
                    TextField {
                        id: search
                        objectName: "settingsSearch"
                        Layout.fillWidth: true
                        Layout.leftMargin: 4; Layout.rightMargin: 4
                        implicitHeight: 32
                        leftPadding: 30; rightPadding: text ? 32 : 10; topPadding: 0; bottomPadding: 0
                        verticalAlignment: TextInput.AlignVCenter
                        font.pixelSize: Style.text.body
                        placeholderText: "Search"
                        text: view.controller.query
                        onTextEdited: view.controller.query = text
                        color: view.foreground
                        placeholderTextColor: view.dim
                        selectionColor: view.accent
                        selectedTextColor: view.accentText
                        selectByMouse: true
                        Accessible.name: "Search settings"
                        // Return opens the first page found, as in a launcher.
                        onAccepted: if (view.foundPages.length) view.controller.select(view.foundPages[0].id)
                        IconButton {
                            objectName: "clearSearch"
                            visible: !!search.text
                            anchors.right: parent.right; anchors.rightMargin: 5; anchors.verticalCenter: parent.verticalCenter
                            theme: view
                            flat: true
                            size: 22
                            // md-close
                            glyph: view.glyph("f0156")
                            label: "Clear search"
                            onClicked: { view.controller.query = ""; search.forceActiveFocus(); }
                        }
                        background: Rectangle {
                            color: view.raised; radius: Style.radius.control
                            border.width: search.activeFocus ? 2 : 0
                            border.color: view.accent
                            Text {
                                // md-magnify
                                x: 9; anchors.verticalCenter: parent.verticalCenter
                                text: view.glyph("f0349"); font.family: view.iconFont; font.pixelSize: Style.icon.row
                                color: view.dim
                                Accessible.ignored: true
                            }
                            Text {
                                visible: !search.text && !search.activeFocus
                                anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter
                                text: "Ctrl F"; font.pixelSize: Style.text.small; color: view.dim
                                Accessible.ignored: true
                            }
                        }
                    }
                    ListView {
                        id: categoryList
                        objectName: "categoryList"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 2
                        boundsBehavior: Flickable.StopAtBounds
                        // Only an overflowing list shows a bar, in the sidebar's margin rather than over the entries.
                        ScrollBar.vertical: PanelScrollBar {
                            theme: view
                            parent: sidebar
                            x: sidebar.width - width - 3
                            y: 16 + categoryList.y
                            height: categoryList.height
                        }
                        model: Pages.navEntries(view.controller.catalog.categories)
                        delegate: Item {
                            id: entry
                            required property var modelData
                            width: ListView.view.width
                            // A new group starts after a 10 px gap, as macOS separates its sidebar clusters.
                            height: nav.height + (modelData.gapBefore ? 10 : 0)
                            Button {
                                id: nav
                                objectName: "nav-" + entry.modelData.id
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 32
                                text: entry.modelData.title
                                hoverEnabled: true
                                readonly property bool selected: view.controller.category === entry.modelData.id && !view.searching
                                onClicked: view.controller.select(entry.modelData.id)
                                contentItem: RowLayout {
                                    spacing: 10
                                    Rectangle {
                                        Layout.leftMargin: 6
                                        implicitWidth: 22; implicitHeight: 22; radius: Style.radius.control
                                        color: nav.selected ? Qt.rgba(view.accentText.r, view.accentText.g, view.accentText.b, 0.16)
                                            : Qt.rgba(view.accent.r, view.accent.g, view.accent.b, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: view.glyph(entry.modelData.icon)
                                            font.family: view.iconFont; font.pixelSize: Style.icon.inline
                                            color: nav.selected ? view.accentText : view.accent
                                            Accessible.ignored: true
                                        }
                                    }
                                    Text {
                                        text: nav.text
                                        color: nav.selected ? view.accentText : view.foreground
                                        font.pixelSize: Style.text.body; font.weight: nav.selected ? Font.DemiBold : Font.Normal
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }
                                background: Rectangle {
                                    radius: Style.radius.control
                                    color: nav.selected ? view.accent : nav.hovered ? view.tone(0.06) : "transparent"
                                    border.width: nav.visualFocus ? 2 : 0
                                    border.color: nav.selected ? view.accentText : view.accent
                                    Behavior on color { Tint {} }
                                }
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        // Two quiet, centred lines above the card: a footnote, not content.
                        Label {
                            objectName: "accountSystemSummary"
                            readonly property var accountData: view.controller.about || ({})
                            visible: !!accountData.os || !!accountData.kernel
                            text: [accountData.os || "", accountData.kernel ? "Linux " + accountData.kernel.split("-")[0] : ""].filter(Boolean).join(" · ")
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            color: view.dim; font.pixelSize: Style.text.small; elide: Text.ElideRight
                        }
                        Label {
                            objectName: "accountSessionSummary"
                            readonly property var accountData: view.controller.about || ({})
                            readonly property string uptime: About.formatUptime(accountData.uptimeSeconds, true)
                            visible: !!accountData.hyprland || !!uptime
                            text: [accountData.hyprland ? "Hyprland " + accountData.hyprland : "", uptime ? "up " + uptime : ""].filter(Boolean).join(" · ")
                            Layout.fillWidth: true
                            Layout.topMargin: -6
                            horizontalAlignment: Text.AlignHCenter
                            color: view.dim; font.pixelSize: Style.text.small; elide: Text.ElideRight
                        }
                        AccountCard { Layout.fillWidth: true; controller: view.controller; theme: view }
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0
                Item {
                    id: titleBar
                    Layout.fillWidth: true
                    implicitHeight: 52
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 28; anchors.rightMargin: 14
                        spacing: 8
                        Label {
                            objectName: "pageTitle"
                            text: view.searching ? "Search results" : (view.page?.title || "Settings")
                            color: view.foreground; font.pixelSize: Style.text.title; font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        // Transient status beside the buttons. It keeps its last text while fading
                        // out, so nothing shifts as a save or read starts or ends.
                        Label {
                            objectName: "panelStatus"
                            // "Saved" outranks the read every write triggers, or that read would hide it.
                            readonly property string current: view.controller.busy ? "Saving…" : view.justSaved ? "Saved" : view.controller.loading ? "Reading settings…" : ""
                            property string shown: ""
                            onCurrentChanged: if (current) shown = current
                            Component.onCompleted: shown = current
                            text: shown
                            opacity: current ? 1 : 0
                            Behavior on opacity { Fade {} }
                            color: view.dim; font.pixelSize: Style.text.small
                            Layout.rightMargin: 6
                        }
                        IconButton {
                            id: moreButton
                            objectName: "moreActions"
                            theme: view
                            // md-dots_horizontal
                            glyph: view.glyph("f01d8")
                            label: "More actions"
                            active: actionsMenu.visible
                            // Read before opening: the popup takes focus, and with it the button's visualFocus.
                            onClicked: { actionsMenu.byKeyboard = visualFocus; actionsMenu.visible ? actionsMenu.close() : actionsMenu.open(); }
                        }
                        IconButton {
                            objectName: "closeSettings"
                            theme: view
                            // md-close
                            glyph: view.glyph("f0156")
                            label: "Close"
                            onClicked: view.controller.close()
                        }
                    }
                    Popup {
                        id: actionsMenu
                        objectName: "actionsMenu"
                        popupType: Popup.Item
                        x: titleBar.width - width - 14
                        y: titleBar.height - 8
                        width: 240
                        padding: 5
                        property bool byKeyboard: false
                        // Keyboard users land on the first entry and return to ⋯ afterwards.
                        focus: true
                        // The first entry that can run: Reload waits while a save is in flight.
                        // Focus always lands inside so arrows work, but only a keyboard opening (⋯ reached
                        // with Tab) shows it: a mouse opening highlights nothing until hover.
                        onOpened: ([reloadEntry, restartEntry, updateEntry].find(entry => entry.enabled) || actionsMenu.contentItem)
                            .forceActiveFocus(actionsMenu.byKeyboard ? Qt.TabFocusReason : Qt.OtherFocusReason)
                        // Hand focus back the way the menu came, so a keyboard user can reopen it
                        // (Space) and still get the highlight.
                        onClosed: moreButton.forceActiveFocus(actionsMenu.byKeyboard ? Qt.TabFocusReason : Qt.OtherFocusReason)
                        background: Rectangle { radius: Style.radius.control; color: view.plate; border.color: view.tone(0.18) }
                        contentItem: ColumnLayout {
                            spacing: 2
                            MenuEntry { id: reloadEntry; objectName: "reloadHyprland"; theme: view; glyph: "f0450"; KeyNavigation.down: restartEntry; text: "Reload Hyprland"; enabled: !view.controller.busy && view.actionsIdle; onClicked: view.run("reload") }
                            MenuEntry { id: restartEntry; objectName: "restartWaybar"; theme: view; glyph: view.controller.catalog.categories.find(c => c.id === "bar")?.icon || ""; KeyNavigation.up: reloadEntry; KeyNavigation.down: updateEntry; text: "Restart bar"; enabled: view.actionsIdle; onClicked: view.run("waybar") }
                            Rectangle { Layout.fillWidth: true; Layout.leftMargin: 6; Layout.rightMargin: 6; implicitHeight: 1; color: view.line }
                            MenuEntry {
                                id: updateEntry
                                KeyNavigation.up: restartEntry
                                objectName: "updateSystem"; theme: view; text: "Update system…"
                                // md-package_up
                                glyph: "f03d5"
                                hint: view.controller.values["apps.aurhelper"]?.value || ""
                                enabled: view.actionsIdle
                                onClicked: view.run("update")
                            }
                        }
                    }
                }
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: view.line }
                ColumnLayout {
                    visible: !!view.controller.problem || !!view.controller.authPending || !!view.controller.pendingDisplay
                    Layout.fillWidth: true
                    Layout.leftMargin: 28; Layout.rightMargin: 28; Layout.topMargin: 16
                    spacing: 8
                    Rectangle {
                        visible: !!view.controller.problem
                        Layout.fillWidth: true
                        implicitHeight: problemRow.implicitHeight + 20
                        radius: Style.radius.control; color: view.plate; border.color: view.warn
                        RowLayout {
                            id: problemRow
                            anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 14; anchors.rightMargin: 14
                            spacing: 8
                            Text { text: view.glyph("f002a"); font.family: view.iconFont; font.pixelSize: Style.icon.row; color: view.warn; Accessible.ignored: true }
                            Label { textFormat: Text.PlainText; text: view.controller.problem; color: view.foreground; wrapMode: Text.Wrap; Layout.fillWidth: true; font.pixelSize: Style.text.body; Accessible.role: Accessible.AlertMessage }
                            IconButton {
                                objectName: "dismissProblem"
                                theme: view
                                flat: true
                                size: 22
                                glyph: view.glyph("f0156")
                                label: "Dismiss"
                                onClicked: view.controller.problem = ""
                            }
                        }
                    }
                    Rectangle {
                        objectName: "authPending"
                        visible: !!view.controller.authPending
                        Layout.fillWidth: true
                        implicitHeight: authLabel.implicitHeight + 20
                        radius: Style.radius.control
                        color: Qt.rgba(view.accent.r, view.accent.g, view.accent.b, 0.14)
                        border.color: Qt.rgba(view.accent.r, view.accent.g, view.accent.b, 0.4)
                        Label { id: authLabel; anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; anchors.margins: 14; text: "Waiting for authentication…"; color: view.foreground; font.pixelSize: Style.text.body; wrapMode: Text.WordWrap; Accessible.role: Accessible.AlertMessage }
                    }
                    Rectangle {
                        id: pendingBanner
                        objectName: "displayPending"
                        visible: !!view.controller.pendingDisplay
                        readonly property int secondsLeft: view.controller.pendingDisplay ? Math.max(0, Math.ceil((view.controller.pendingDisplay.deadline - view.now) / 1000)) : 0
                        Layout.fillWidth: true
                        implicitHeight: pendingRow.implicitHeight + 20
                        radius: Style.radius.control
                        color: Qt.rgba(view.accent.r, view.accent.g, view.accent.b, 0.14)
                        border.color: Qt.rgba(view.accent.r, view.accent.g, view.accent.b, 0.4)
                        RowLayout {
                            id: pendingRow
                            anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 14; anchors.rightMargin: 10
                            spacing: 8
                            Label { objectName: "displayCountdown"; text: "Keep this display layout? Reverting in " + pendingBanner.secondsLeft + " s"; color: view.foreground; font.pixelSize: Style.text.body; Layout.fillWidth: true; wrapMode: Text.WordWrap; Accessible.role: Accessible.AlertMessage }
                            PanelButton { objectName: "revertDisplay"; theme: view; text: "Revert"; enabled: !view.controller.busy; onClicked: view.controller.revertDisplay() }
                            PanelButton { objectName: "keepDisplay"; theme: view; primary: true; text: "Keep"; enabled: !view.controller.busy; onClicked: view.controller.keepDisplay() }
                        }
                    }
                }
                // Stays put while the rows scroll, so the result of each is always in sight.
                DesktopPreview {
                    objectName: "desktopPreview"
                    visible: view.previewing
                    opacity: view.controller.loaded ? 1 : 0
                    Layout.fillWidth: true
                    Layout.leftMargin: 28; Layout.rightMargin: 28; Layout.topMargin: 16; Layout.bottomMargin: 2
                    Layout.preferredHeight: Math.min(270, Math.round(panel.height * 0.36))
                    theme: view
                    values: view.previewValues
                    showcase: view.controller.category === "appearance"
                    wallpaper: view.look ? view.look.current.url : ""
                    palette: view.offeredPalette
                }
                ScrollView {
                    id: scroll
                    objectName: "settingsScroll"
                    opacity: view.controller.loaded ? 1 : 0
                    enabled: view.controller.loaded
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: availableWidth
                    contentHeight: content.implicitHeight + 40
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ScrollBar.vertical: PanelScrollBar {
                        theme: view
                        parent: scroll
                        x: scroll.width - width - 5
                        y: 6
                        height: scroll.height - 12
                    }
                    ColumnLayout {
                        id: content
                        x: 28; y: 20
                        width: scroll.availableWidth - 56
                        spacing: 22
                        Fade { id: pageFade; target: content; property: "opacity"; from: 0; to: 1 }
                        DisplayMap {
                            visible: view.customPage === "monitors" && view.controller.monitors.length > 0
                            theme: view
                            controller: view.controller
                            selected: view.selectedDisplay
                            onChosen: name => view.chosenDisplay = name
                        }
                        WallpaperPicker {
                            visible: !view.searching && view.controller.category === "appearance"
                            theme: view
                            controller: view.controller
                        }
                        Repeater {
                            model: view.customPage === "monitors" ? view.controller.monitors.filter(monitor => monitor.name === view.selectedDisplay) : []
                            delegate: DisplayCard {
                                required property var modelData
                                Layout.fillWidth: true
                                monitor: modelData
                                theme: view
                                controller: view.controller
                            }
                        }
                        NetworkView {
                            visible: view.customPage === "network"
                            Layout.fillWidth: true
                            controller: view.controller
                            theme: view
                        }
                        AboutView {
                            visible: view.customPage === "about"
                            Layout.fillWidth: true
                            controller: view.controller
                            theme: view
                        }
                        BluetoothView {
                            visible: view.customPage === "bluetooth"
                            Layout.fillWidth: true
                            controller: view.controller
                            theme: view
                        }
                        DevicesView {
                            visible: view.customPage === "devices"
                            Layout.fillWidth: true
                            controller: view.controller
                            theme: view
                        }
                        CalendarView {
                            visible: view.customPage === "calendar"
                            Layout.fillWidth: true
                            controller: view.controller
                            theme: view
                        }
                        SettingsSection {
                            objectName: "foundPages"
                            visible: view.foundPages.length > 0
                            theme: view
                            title: "Pages"
                            Repeater {
                                model: view.foundPages
                                delegate: PageResult {
                                    required property var modelData
                                    required property int index
                                    objectName: "page-" + modelData.id
                                    theme: view
                                    divider: index > 0
                                    text: modelData.title
                                    glyph: view.glyph(modelData.icon)
                                    onClicked: view.controller.select(modelData.id)
                                }
                            }
                        }
                        Label {
                            objectName: "noSettingsMatch"
                            // Never under a custom view: its rows are legitimately empty of generic controls.
                            visible: !view.controller.loading && !view.controller.visibleRows.length && !view.foundPages.length && (view.searching || !view.customPage)
                            textFormat: Text.PlainText
                            text: "Nothing matches “" + view.controller.query.trim() + "”"
                            color: view.dim; font.pixelSize: Style.text.body
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: 40
                        }
                        Repeater {
                            model: view.sections
                            delegate: SettingsSection {
                                id: group
                                required property var modelData
                                objectName: "section-" + modelData.key
                                theme: view
                                title: view.sectionTitle(modelData)
                                footer: modelData.footer
                                actions: modelData.actions
                                actionsEnabled: view.actionsIdle
                                onTriggered: action => view.controller.action(action)
                                Repeater {
                                    model: group.modelData.rows
                                    delegate: ColumnLayout {
                                        id: rowItem
                                        required property var modelData
                                        required property int index
                                        Layout.fillWidth: true
                                        spacing: 0
                                        SettingControl {
                                            id: rowControl
                                            divider: rowItem.index > 0
                                            row: rowItem.modelData
                                            theme: view
                                            settingState: view.controller.values[rowItem.modelData.id] || ({})
                                            controller: view.controller
                                            onPreviewed: value => view.preview(rowItem.modelData.id, value)
                                        }
                                        Loader {
                                            active: rowItem.modelData.control === "palette"
                                            visible: active
                                            Layout.fillWidth: true
                                            Layout.leftMargin: 14; Layout.rightMargin: 14; Layout.bottomMargin: active ? 14 : 0
                                            sourceComponent: PalettePicker {
                                                theme: view
                                                row: rowItem.modelData
                                                value: view.previewValues[rowItem.modelData.id]
                                                palettes: view.look ? view.look.palettes : ({})
                                                enabled: rowControl.editable
                                                dimmed: rowControl.dimmed
                                                onPicked: value => rowControl.commit(value)
                                                onOffered: palette => view.offeredPalette = palette
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        // Startup: the catalog's "At login" switches come first, then the app lists.
                        StartupView {
                            visible: view.customPage === "startup"
                            Layout.fillWidth: true
                            controller: view.controller
                            theme: view
                        }
                        // Sound: the catalog's Output and Input sections come first, then the device names.
                        SoundView {
                            visible: view.customPage === "sound"
                            Layout.fillWidth: true
                            controller: view.controller
                            theme: view
                        }
                        // Displays: the per-machine rules file and the automatic main display, last.
                        SettingsSection {
                            visible: view.customPage === "monitors"
                            theme: view
                            title: "Advanced"
                            PanelRow {
                                theme: view
                                RowLabel { theme: view; title: "Display file"; detail: "monitors.lua, written by this page and kept on this machine" }
                                PanelButton { objectName: "editDisplaysFile"; theme: view; text: "Edit file"; enabled: !view.controller.pendingDisplay; onClicked: view.controller.action("displays-file") }
                            }
                            PanelRow {
                                theme: view
                                divider: true
                                RowLabel { theme: view; title: "Main display"; detail: view.controller.mainMonitor ? "Set to " + view.controller.mainMonitor : "Automatic: the first display Hyprland reports" }
                                PanelButton { objectName: "automaticMainDisplay"; theme: view; text: "Use automatic"; enabled: !!view.controller.mainMonitor && !view.controller.busy && !view.controller.pendingDisplay; onClicked: view.controller.submit({op: "mainMonitor", value: ""}) }
                            }
                        }
                    }
                }
            }
        }
    }
    // A page a search found: opens it, like its sidebar entry.
    component PageResult: Button {
        id: result
        required property var theme
        property bool divider: false
        property string glyph: ""
        Layout.fillWidth: true
        implicitHeight: 46
        leftPadding: 14; rightPadding: 14
        hoverEnabled: true
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        contentItem: RowLayout {
            spacing: 12
            IconTile { theme: result.theme; glyph: result.glyph; size: 26 }
            RowLabel { theme: result.theme; title: result.text }
            Text {
                // md-chevron_right
                text: result.theme.glyph("f0142")
                font.family: result.theme.iconFont; font.pixelSize: Style.icon.row
                color: result.theme.dim
                Accessible.ignored: true
            }
        }
        background: Item {
            Rectangle { visible: result.divider; anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 14; height: 1; color: result.theme.line }
            Rectangle {
                anchors.fill: parent; anchors.margins: 3
                radius: Style.radius.control
                color: result.hovered ? result.theme.tone(0.05) : "transparent"
                border.width: result.visualFocus ? 2 : 0
                border.color: result.theme.accent
            }
        }
    }
    // A row of the ⋯ menu. Inline components cannot see this file's ids, so it takes the theme.
    component MenuEntry: Button {
        id: menuEntry
        required property var theme
        property string hint: ""
        // A Nerd Font code point, as the catalog stores page icons.
        property string glyph: ""
        Layout.fillWidth: true
        implicitHeight: 30
        leftPadding: 10; rightPadding: 10
        hoverEnabled: true
        opacity: enabled ? 1 : 0.42
        readonly property bool lit: hovered || visualFocus
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        contentItem: RowLayout {
            spacing: 10
            Text {
                objectName: menuEntry.objectName + "-icon"
                visible: !!menuEntry.glyph
                text: menuEntry.glyph ? String.fromCodePoint(parseInt(menuEntry.glyph, 16)) : ""
                font.family: menuEntry.theme.iconFont; font.pixelSize: Style.icon.row
                color: menuEntry.lit ? menuEntry.theme.accentText : menuEntry.theme.accent
                horizontalAlignment: Text.AlignHCenter
                Layout.preferredWidth: 18
                Accessible.ignored: true
            }
            Text { text: menuEntry.text; color: menuEntry.lit ? menuEntry.theme.accentText : menuEntry.theme.foreground; font.pixelSize: Style.text.body; Layout.fillWidth: true }
            Text { visible: !!menuEntry.hint; text: menuEntry.hint; color: menuEntry.lit ? menuEntry.theme.accentText : menuEntry.theme.dim; font.pixelSize: Style.text.small; elide: Text.ElideLeft; Layout.maximumWidth: 110 }
        }
        background: Rectangle { radius: Style.radius.control; color: menuEntry.lit ? menuEntry.theme.accent : "transparent" }
    }
}
