pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style/style.mjs" as Style

// The calendar account and which calendars show. shell.qml re-reads calendarStatus
// every 5 s while this page is on screen. The "Events" and "New events" rows below
// come from catalog.json like any other section.
ColumnLayout {
    id: page
    required property var controller
    required property var theme
    objectName: "calendarView"
    readonly property var model: controller.calendar
    readonly property bool signedIn: !!model && !!model.account
    // The account type, named wherever the account is: only iCloud is supported today.
    readonly property string provider: "iCloud"
    readonly property string providerGlyph: String.fromCodePoint(0xF0038)     // md-apple_icloud
    readonly property bool failed: !!model && !!model.status && model.status.state === "failed"
    // Sync now shows it is working until status.json records an attempt newer than the one
    // shown when it was pressed (sync.sh may wait up to 120 s for its lock; past that the
    // button is offered again). -1: no sync asked for.
    property double syncBaseline: -1
    readonly property double lastAttempt: model && model.status ? (model.status.lastAttempt || 0) : 0
    readonly property bool syncing: syncBaseline >= 0 && lastAttempt <= syncBaseline
    // Cleared on the input, not on syncing, whose binding reads the baseline.
    onLastAttemptChanged: if (syncBaseline >= 0 && lastAttempt > syncBaseline) syncBaseline = -1
    Timer { interval: 130000; running: page.syncing; onTriggered: page.syncBaseline = -1 }
    spacing: 22

    SettingsSection {
        theme: page.theme
        title: "Account"
        footer: page.signedIn ? "" : "Apple requires an app-specific password for calendar apps; your Apple ID password will not work."
        // Signed out: what is being set up, then the two fields.
        PanelRow {
            objectName: "signInRow"
            visible: !page.signedIn
            theme: page.theme
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                RowLayout {
                    spacing: 12
                    IconTile { theme: page.theme; glyph: page.providerGlyph }
                    RowLabel { theme: page.theme; title: page.provider; titleName: "signInProvider"; detail: "Sign in to show its calendars on the bar and in the calendar card" }
                }
                PanelField { id: appleId; objectName: "appleIdField"; theme: page.theme; placeholderText: "Apple ID"; Layout.fillWidth: true }
                PanelField {
                    id: password
                    objectName: "passwordField"
                    theme: page.theme
                    placeholderText: "App-specific password"
                    echoMode: TextInput.Password
                    Layout.fillWidth: true
                }
                RowLayout {
                    Label {
                        objectName: "appPasswordLink"
                        text: "Create an app-specific password ↗"
                        color: page.theme.accent
                        font.pixelSize: Style.text.body
                        Accessible.role: Accessible.Link
                        Accessible.name: text
                        Accessible.onPressAction: if (enabled) Qt.openUrlExternally("https://account.apple.com")
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Qt.openUrlExternally("https://account.apple.com")
                        }
                    }
                    Item { Layout.fillWidth: true }
                    PanelButton {
                        objectName: "signIn"
                        theme: page.theme
                        primary: true
                        text: "Sign in"
                        enabled: appleId.text.trim() !== "" && password.text !== ""
                        onClicked: {
                            page.controller.submit({ op: "calendarSignIn", appleId: appleId.text, password: password.text });
                            password.text = "";
                        }
                    }
                }
            }
        }
        // Signed in: who, then how the sync is doing, then the way out. Each row has one job.
        PanelRow {
            objectName: "signedInRow"
            visible: page.signedIn
            theme: page.theme
            IconTile { theme: page.theme; glyph: page.providerGlyph }
            RowLabel { theme: page.theme; title: page.provider; titleName: "providerName"; detail: page.model ? page.model.account : ""; detailName: "calendarAccount"; clipped: true }
        }
        PanelRow {
            objectName: "syncRow"
            visible: page.signedIn
            theme: page.theme
            divider: true
            RowLabel {
                theme: page.theme
                title: page.failed ? "Sync failed" : page.model ? page.model.line : ""
                titleName: "syncLine"
                detail: page.failed ? page.model.line : "Every 15 minutes, and whenever the calendar card opens"
                detailName: "syncDetail"
                warn: page.failed
            }
            PanelButton {
                objectName: "syncNow"
                theme: page.theme
                text: page.syncing ? "Syncing…" : "Sync now"
                enabled: !page.syncing
                onClicked: {
                    page.syncBaseline = page.lastAttempt;
                    page.controller.submit({ op: "calendarSync" });
                }
            }
        }
        PanelRow {
            objectName: "signOutRow"
            visible: page.signedIn
            theme: page.theme
            divider: true
            RowLabel {
                theme: page.theme
                title: "Sign out"
                detail: signOut.confirm ? "Press again to sign out. Your events stay in " + page.provider + "."
                    : "Removes the account and this computer's copy of its calendars"
                detailName: "signOutNote"
                warn: signOut.confirm
            }
            ConfirmButton {
                id: signOut
                objectName: "signOut"
                theme: page.theme
                label: "Sign out"
                question: "Confirm sign out"
                onConfirmed: page.controller.submit({ op: "calendarSignOut" })
            }
        }
    }
    SettingsSection {
        visible: page.signedIn
        theme: page.theme
        title: "Calendars"
        footer: "Hidden calendars are left out of the bar and the calendar card. Nothing is removed from " + page.provider + "."
        PanelRow {
            visible: !(page.model && page.model.calendars && page.model.calendars.length)
            theme: page.theme
            Label { text: "Calendars appear after the first sync."; color: page.theme.dim; font.pixelSize: Style.text.body }
        }
        Repeater {
            model: page.signedIn && page.model ? page.model.calendars : []
            delegate: PanelRow {
                id: calRow
                required property var modelData
                required property int index
                theme: page.theme
                divider: index > 0
                Rectangle { implicitWidth: 10; implicitHeight: 10; radius: Style.radius.mark; color: calRow.modelData.color || page.theme.accent }
                RowLabel { theme: page.theme; title: calRow.modelData.name; clipped: true }
                Label {
                    visible: !calRow.modelData.writable
                    text: "Read-only"
                    color: page.theme.dim
                    font.pixelSize: Style.text.small
                }
                PanelSwitch {
                    objectName: "show-" + calRow.modelData.name
                    theme: page.theme
                    checked: calRow.modelData.shown
                    Accessible.name: "Show " + calRow.modelData.name
                    onToggled: page.controller.submit({ op: "calendarShow", name: calRow.modelData.name, shown: checked })
                }
            }
        }
    }
}
