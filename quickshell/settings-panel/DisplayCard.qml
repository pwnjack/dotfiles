pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "displays.mjs" as Displays

// One output as one group of rows. Edits are staged here and applied together:
// one Apply, one countdown.
SettingsSection {
    id: card
    required property var monitor
    required property var controller
    readonly property var saved: monitor.saved || (monitor.disabled ? {disabled: true} : Displays.AUTOMATIC)
    // Staged edits live on the controller: a refresh recreates every card.
    readonly property var staged: controller.stagedDisplays[monitor.name] || ({})
    readonly property var config: Object.assign({}, saved.disabled ? Displays.AUTOMATIC : saved, {disabled: !!saved.disabled}, staged)
    readonly property var scales: Displays.scaleChoices(...Displays.modeSize(config.mode, monitor))
    readonly property bool changed: Object.keys(staged).some(key => staged[key] !== (key === "disabled" ? !!saved.disabled : saved[key]))
    readonly property bool isMain: controller.mainMonitor === monitor.name
    // Faded while it cannot be changed; a save in flight only pauses it.
    readonly property bool dimmed: monitor.handEdited || !!controller.pendingDisplay || !!config.disabled
    readonly property bool locked: monitor.handEdited || !!controller.pendingDisplay || controller.busy
    function stage(key, value) {
        const next = Object.assign({}, staged, {[key]: value});
        // Scale 1 divides every mode; a scale that no longer divides the new mode falls back to it.
        if (key === "mode" && !Displays.scaleChoices(...Displays.modeSize(value, monitor)).some(c => c.value === config.scale)) next.scale = 1;
        // A field set back to its saved value is no longer an edit.
        for (const field of Object.keys(next))
            if (next[field] === (field === "disabled" ? !!saved.disabled : saved[field])) delete next[field];
        if (!Object.keys(next).length) return unstage();
        controller.stagedDisplays = Object.assign({}, controller.stagedDisplays, {[monitor.name]: next});
    }
    function unstage() {
        const rest = Object.assign({}, controller.stagedDisplays);
        delete rest[monitor.name];
        controller.stagedDisplays = rest;
    }
    // An open dropdown keeps display refreshes from recreating this card under it.
    function interact(open) { controller.interacting = open ? "display:" + monitor.name : ""; }
    function apply() {
        const c = config;
        unstage();
        controller.submit(c.disabled ? {op: "displayApply", output: monitor.name, disabled: true}
            : {op: "displayApply", output: monitor.name, mode: c.mode, position: c.position, scale: c.scale, transform: c.transform});
    }
    title: (monitor.model || "Display") + " · " + monitor.name
    PanelRow {
        theme: card.theme
        RowLabel {
            theme: card.theme
            title: card.monitor.disabled ? "Off" : card.monitor.width + " × " + card.monitor.height + " at " + Math.round(card.monitor.refreshRate) + " Hz"
            detail: card.monitor.handEdited ? "Edited by hand in monitors.lua. Use Edit file below to change it."
                : card.monitor.disabled ? "" : Math.round(card.monitor.scale * 100) + " % scale"
            detailName: (card.monitor.handEdited ? "handEdited-" : "displayScale-") + card.monitor.name
        }
        Label {
            objectName: "isMain-" + card.monitor.name
            visible: card.isMain
            text: "Main display"
            color: card.theme.dim; font.pixelSize: 12
        }
        PanelButton {
            objectName: "mainDisplay-" + card.monitor.name
            theme: card.theme
            visible: !card.isMain
            text: "Set as main"
            enabled: !card.controller.busy && !card.controller.pendingDisplay && !card.isMain && !card.monitor.disabled
            onClicked: card.controller.submit({op: "mainMonitor", value: card.monitor.name})
        }
        PanelSwitch {
            objectName: "enableDisplay-" + card.monitor.name
            theme: card.theme
            Accessible.name: "Use " + card.monitor.name
            enabled: !card.locked
            checked: !card.config.disabled
            onToggled: card.stage("disabled", !checked)
        }
    }
    PanelRow {
        theme: card.theme; divider: true
        enabled: !card.locked && !card.config.disabled
        RowLabel { theme: card.theme; title: "Resolution" }
        PanelCombo { theme: card.theme; dimmed: card.dimmed; key: card.monitor.name + "-mode"; choices: card.monitor.choices.modes; value: card.config.mode; onOpenChanged: card.interact(open); onPicked: value => card.stage("mode", value) }
    }
    PanelRow {
        theme: card.theme; divider: true
        enabled: !card.locked && !card.config.disabled
        RowLabel { theme: card.theme; title: "Scale" }
        PanelCombo { theme: card.theme; dimmed: card.dimmed; key: card.monitor.name + "-scale"; choices: card.scales; value: card.config.scale; onOpenChanged: card.interact(open); onPicked: value => card.stage("scale", value) }
    }
    PanelRow {
        theme: card.theme; divider: true
        enabled: !card.locked && !card.config.disabled
        RowLabel { theme: card.theme; title: "Position" }
        PanelCombo { theme: card.theme; dimmed: card.dimmed; key: card.monitor.name + "-position"; choices: card.monitor.choices.positions; value: card.config.position; onOpenChanged: card.interact(open); onPicked: value => card.stage("position", value) }
    }
    PanelRow {
        theme: card.theme; divider: true
        enabled: !card.locked && !card.config.disabled
        RowLabel { theme: card.theme; title: "Rotation" }
        PanelCombo { theme: card.theme; dimmed: card.dimmed; key: card.monitor.name + "-rotation"; choices: card.monitor.choices.transforms; value: card.config.transform; onOpenChanged: card.interact(open); onPicked: value => card.stage("transform", value) }
    }
    PanelRow {
        theme: card.theme; divider: true
        // Says where the layout stands, so the two buttons need no explaining.
        Label {
            objectName: "layoutState-" + card.monitor.name
            text: card.changed ? "Not applied yet" : card.monitor.handEdited ? "Edited by hand" : card.monitor.saved ? "Set for this display" : "Chosen automatically"
            color: card.changed ? card.theme.foreground : card.theme.dim; font.pixelSize: 12
            Layout.fillWidth: true
        }
        PanelButton { objectName: "automaticDisplay-" + card.monitor.name; theme: card.theme; text: "Use automatic"; enabled: !card.locked && card.monitor.saved !== null; onClicked: { card.unstage(); card.controller.submit({op: "displayApply", output: card.monitor.name, automatic: true}); } }
        PanelButton { objectName: "applyDisplay-" + card.monitor.name; theme: card.theme; primary: true; text: "Apply"; enabled: !card.locked && card.changed; onClicked: card.apply() }
    }
}
