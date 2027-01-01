import QtQuick
import QtTest
import ".."
import "../autostart.mjs" as Autostart
import "../network.mjs" as Network
import "../deviceRead.mjs" as DeviceRead

Item {
    width: 1280; height: 900
    // Built, not literal: the doctor's path scan would flag fixture files that do not exist.
    readonly property string userAutostart: "~/.config" + "/autostart"
    QtObject {
        id: controller
        property bool closed: false
        property bool busy: false
        property bool authPending: false
        property bool loading: false
        property bool loaded: true
        property string problem: ""
        property string query: ""
        property color errorColor: "#ffb4ab"
        property string category: "appearance"
        property string mainMonitor: ""
        property var monitors: []
        property var network: null
        property var startup: null
        property var about: null
        property var devices: null
        property var calendar: null
        property var sound: null
        property string soundError: ""
        property var look: null
        function iconSource(name) { return ""; }
        property color background: "#05090c"
        property color surface: "#05090c"
        property color foreground: "#cfddde"
        property color accent: "#6097a1"
        property color accentText: "#05090c"
        property var calls: []
        property string interacting: ""
        property var pendingDisplay: null
        property var stagedDisplays: ({})
        property bool keepPendingOnRevert: false
        function keepDisplay() { calls = calls.concat([{op:"displayKeep"}]); }
        function revertDisplay() { if (!keepPendingOnRevert) pendingDisplay = null; calls = calls.concat([{op:"displayRevert"}]); }
        property var catalog: ({categories: [{id:"appearance",title:"Appearance",description:"Look and feel"}, {id:"input",title:"Input",description:"Mouse and keyboard",icon:"f030c",keywords:["trackpad"]}, {id:"monitors",title:"Displays",description:"Screens"}, {id:"network",title:"Network",description:"Connections"}, {id:"startup",title:"Startup",description:"Login"}, {id:"bluetooth",title:"Bluetooth"}, {id:"devices",title:"Devices",description:"Wireless peripherals"}, {id:"calendar",title:"Calendar",description:"iCloud calendars"}, {id:"sound",title:"Sound",description:"Ports and profiles",sections:[{id:"output",title:"Output",titleFrom:"sound-output"},{id:"input",title:"Input",titleFrom:"sound-input"}]}, {id:"about",title:"About this machine",placement:"footer"}], rows: [
            {id:"blur",category:"appearance",title:"Blur",description:"Frosted glass",kind:"toggle"},
            {id:"size",category:"appearance",title:"Size",description:"Radius",kind:"slider",min:1,max:20,step:1},
            {id:"font",category:"appearance",title:"Font",description:"Main font",kind:"text"},
            {id:"nickname",category:"appearance",title:"Nickname",description:"Optional label",kind:"text",optional:true},
            {id:"theme",category:"appearance",title:"Theme",description:"GTK",kind:"select",choices:"gtk-themes"},
            {id:"focus",category:"input",title:"Focus",description:"Pointer focus",kind:"select",items:[{label:"Off",value:"0"},{label:"On",value:"1"}]},
            {id:"zone",category:"input",title:"Zone",description:"Time zone",kind:"select",choices:"timezones",auth:true},
            {id:"ntp",category:"input",title:"NTP",description:"Sync",kind:"toggle",auth:true},
            {id:"idle",category:"input",title:"Idle",description:"Hide",kind:"slider",min:0,max:30,step:1,format:"seconds",zeroLabel:"Never"},
            {id:"mic",category:"input",title:"Mic",description:"Level",kind:"slider",min:0,max:100,step:1,format:"percent"},
            {id:"speed",category:"input",title:"Speed",description:"Animation speed",kind:"slider",min:1,max:10,step:1,ends:["Slow","Fast"],invert:true,dependsOn:"ntp"},
            {id:"side",category:"input",title:"Side",description:"",kind:"select",control:"segments",items:[{label:"Left",value:"left"},{label:"Right",value:"right"}]},
            {id:"lock",category:"input",title:"Lock after",description:"",kind:"slider",min:0,max:7200,step:60,format:"duration",stops:[0,300,600],zeroLabel:"Never"},
            {id:"network.wifi",category:"network",title:"Wi-Fi",description:"Radio",kind:"toggle",inView:true},
            {id:"opt-lock",category:"startup",title:"Lock",description:"Lock on autologin",kind:"toggle"},
            {id:"sound.output-port",category:"sound",section:"output",title:"Port",description:"Connector",kind:"toggle"},
            {id:"sound.input-port",category:"sound",section:"input",title:"Port",description:"Connector",kind:"toggle"}
        ]})
        property var values: ({blur:{value:true,reset:true},size:{value:4},font:{value:"Sans"},nickname:{value:"Bob"},theme:{value:"B",choices:[{label:"A",value:"A"},{label:"B",value:"B"}]},focus:{value:"1"},zone:{value:"Europe/Rome",choices:Array.from({length:30},(_,i)=>i===7?{label:"Europe / Rome",value:"Europe/Rome"}:i===8?{label:"New York",value:"America/New_York"}:{label:"Zone "+i,value:"Z"+i})},ntp:{value:true,note:"Synchronized with a time server"},idle:{value:0},mic:{value:62},speed:{value:3},"network.wifi":{value:true},"opt-lock":{value:false},side:{value:"left"},lock:{value:420}})
        readonly property var visibleRows: catalog.rows.filter(row => query ? row.title.toLowerCase().includes(query.toLowerCase()) : row.category === category && !row.inView)
        function close() { closed = true; }
        function select(id) { query = ""; category = id; }
        function change(id,value) { calls = calls.concat([{id:id,value:value}]); }
        function reset(id) { calls = calls.concat([{reset:id}]); }
        function action(id) { calls = calls.concat([{action:id}]); }
        property var bluetooth: null
        function bluetoothDo(what, value) { calls = calls.concat([[what, value]]); }
        function submit(request) { calls = calls.concat([request]); }
        function retrySound() { calls = calls.concat([{retrySound: true}]); }
    }
    SettingsView { id: view; anchors.fill: parent; controller: controller }
    TestCase {
        name: "Settings"
        function renderFrame(item) { item.Window.window.update(); verify(waitForRendering(item)); }
        when: windowShown
        // The ⋯ menu lives in a Popup, outside the view's item tree until opened.
        function menuItem(name) { return findChild(view.actionsMenu.contentItem, name); }
        function startupFixture() {
            return {session: ["waybar", "systemctl --user start …"],
                apps: [
                    {id: "nm-applet.desktop", name: "Network", origin: "system", enabled: true, scope: "", installed: true, status: {state: "running", label: "Running"}},
                    {id: "mine.desktop", name: "Mine", origin: "user", removable: true, enabled: true, scope: "", installed: true, status: {state: "none", label: "Not started this session"}},
                    {id: "kde.desktop", name: "KDE thing", origin: "system", enabled: true, scope: "Not for Hyprland", installed: true, status: {state: "none", label: ""}},
                    {id: "gnome.desktop", name: "Gnome flag", origin: "system", enabled: true, ignoredGnomeFlag: true, scope: "", installed: true, status: {state: "none", label: ""}},
                    {id: "arch-update-tray.desktop", name: "Arch-Update", origin: "user", removable: true, enabled: true, scope: "", installed: false, status: {state: "missing", label: "Not installed: arch-update"}},
                    {id: "linked.desktop", name: "Linked", origin: "user", removable: true, link: true, enabled: true, scope: "", installed: true, status: {state: "none", label: ""}},
                    {id: "renamed.desktop", name: "Renamed", origin: "override", removable: true, staleOverride: true, enabled: false, scope: "", installed: true, status: {state: "none", label: "Hidden by " + userAutostart + "/renamed.desktop"}}],
                available: [{id: "firefox.desktop", name: "Firefox"}]};
        }
        function test_bluetooth_page() {
            const device = extra => Object.assign({ address: "1", name: "Headphones", icon: "audio-headphones", paired: true, pairing: false,
                connected: true, connecting: false, disconnecting: false, battery: 0.7 }, extra);
            controller.select("bluetooth"); controller.bluetooth = null; renderFrame(view);
            verify(findChild(view, "bluetoothView").visible);
            verify(!findChild(view, "bluetoothYours").visible);
            controller.bluetooth = { ready: true, adapter: { enabled: true, blocked: false, changing: false, searching: false }, failures: {},
                devices: [device(), device({ address: "2", name: "<b>Mouse</b>", paired: false, connected: false, battery: null })] };
            wait(50);
            compare(findChild(view, "bluetooth-1-detail").text, "Connected · 70 %");
            controller.calls = [];
            mouseClick(findChild(view, "bluetooth-1-act"));
            const forget = findChild(view, "bluetooth-1-forget");
            mouseClick(forget);
            compare(controller.calls, [["act", "1"]], "forgetting asks first");
            mouseClick(forget);
            mouseClick(findChild(view, "bluetoothSearch"));
            mouseClick(findChild(view, "bluetooth-2-act"));
            const power = findChild(view, "bluetoothSwitch");
            mouseClick(power);
            compare(controller.calls, [["act", "1"], ["forget", "1"], ["search", true], ["act", "2"], ["power", false]]);
            verify(power.checked, "the switch waits for the adapter");
            verify(!findChild(view, "bluetooth-2-forget").visible);
            controller.bluetooth = { ready: true, adapter: null, failures: {}, devices: [] }; renderFrame(view);
            compare(findChild(view, "bluetoothMessage").text, "No Bluetooth adapter found.");
            controller.bluetooth = null;
            controller.select("appearance"); renderFrame(view);
        }
        function test_devices_page_rows() {
            controller.devices = [
                {id:"gip0.0",name:"Microsoft Xbox Controller",kind:"gamepad",percent:null,level:"critical",charging:false,state:"connected",alert:"critical"},
                {id:"hidpp_battery_0",name:"G Pro",kind:"mouse",percent:36,level:null,charging:false,state:"asleep",alert:"none"},
                {id:"1-8",name:"CX 2.4G Wireless Receiver",kind:"keyboard",percent:null,level:null,charging:false,state:"receiver",alert:"none"}];
            controller.select("devices"); renderFrame(view);
            compare(findChild(view,"device-gip0.0-value").text,"Critical");
            compare(findChild(view,"device-hidpp_battery_0-state").text,"Asleep · last reading");
            compare(findChild(view,"device-hidpp_battery_0-value").text,"36 %");
            compare(findChild(view,"device-1-8-value").text,"No battery info");
            compare(findChild(view,"device-1-8-state").text,"Connected");
            compare(findChild(view,"device-gip0.0-icon").text.codePointAt(0),0xf0297);
            controller.devices = []; renderFrame(view);
            verify(findChild(view,"noDevices").visible);
            controller.devices = null;
            controller.select("appearance"); renderFrame(view);
        }
        function test_devices_page_states() {
            controller.select("devices"); controller.devices = null; renderFrame(view);
            const labels = []; (function walk(i){ for (const c of i.children) { if (c.text === "Reading devices…" && c.visible) labels.push(c); walk(c); } })(view);
            compare(labels.length, 1);
            verify(!findChild(view,"noSettingsMatch").visible, "no rows on Devices is not a search miss");
            controller.devices = {error: "boom"}; renderFrame(view);
            compare(findChild(view,"devicesError").text, "Could not read devices: boom");
            controller.devices = [
                {id:"a",name:"A",kind:"gamepad",percent:5,level:null,charging:false,state:"connected",alert:"low"},
                {id:"b",name:"B",kind:"mouse",percent:80,level:null,charging:true,state:"connected",alert:"none"},
                {id:"c",name:"C",kind:"keyboard",percent:null,level:"critical",charging:false,state:"connected",alert:"critical"}];
            renderFrame(view);
            const a = findChild(view,"device-a-value"), b = findChild(view,"device-b-value"), c = findChild(view,"device-c-value");
            verify(a.font.bold); verify(c.font.bold); verify(!b.font.bold);
            compare(String(a.color), String(view.warn)); compare(String(c.color), String(view.warn));
            verify(String(b.color) !== String(view.warn));
            compare(findChild(view,"device-b-state").text, "Charging");
            controller.query = "blur"; renderFrame(view);
            verify(!findChild(view,"devicesView").visible, "a search query hides the page");
            controller.query = ""; controller.devices = null;
            controller.select("appearance"); renderFrame(view);
        }
        function test_device_read_guard() {
            verify(DeviceRead.fresh(3, 3, true));
            verify(!DeviceRead.fresh(3, 4, true), "a read started before the page was hidden is stale");
            verify(!DeviceRead.fresh(3, 3, false), "nothing lands while hidden");
            compare(DeviceRead.parse("[1]"), [1]);
            verify(!!DeviceRead.parse("nope").error);
        }
        function test_calendar_signed_out() {
            controller.calendar = {account: "", calendars: [], status: null, line: "Not signed in"};
            controller.select("calendar"); renderFrame(view);
            verify(findChild(view,"signInRow").visible);
            compare(findChild(view,"passwordField").echoMode, TextInput.Password);
            verify(!findChild(view,"signIn").enabled, "Sign in waits for both fields");
            findChild(view,"appleIdField").text = " me@icloud.com ";
            findChild(view,"passwordField").text = "abcd-efgh";
            verify(findChild(view,"signIn").enabled);
            findChild(view,"signIn").click();
            compare(controller.calls, [{op: "calendarSignIn", appleId: " me@icloud.com ", password: "abcd-efgh"}]);
            compare(findChild(view,"passwordField").text, "", "the password leaves the field once sent");
        }
        function test_calendar_signed_in() {
            controller.calendar = {account: "me@icloud.com", status: {state: "ok", lastSuccess: 1000}, line: "Last synced 3 min ago",
                calendars: [{name: "Work", color: "#ff0000", writable: true, shown: true}, {name: "Holidays", color: "", writable: false, shown: false}]};
            controller.select("calendar"); renderFrame(view);
            verify(!findChild(view,"signInRow").visible);
            verify(findChild(view,"signedInRow").visible);
            compare(findChild(view,"calendarAccount").text, "me@icloud.com");
            compare(findChild(view,"syncLine").text, "Last synced 3 min ago");
            verify(findChild(view,"show-Work").checked);
            verify(!findChild(view,"show-Holidays").checked);
            mouseClick(findChild(view,"show-Work"));
            compare(controller.calls, [{op: "calendarShow", name: "Work", shown: false}]);
            compare(findChild(view,"providerName").text, "iCloud", "the page does not say what kind of account this is");
            // The status shown already records an attempt this very second: only a newer one ends the wait.
            const shownAttempt = Math.floor(Date.now() / 1000);
            controller.calendar = Object.assign({}, controller.calendar, {status: {state: "ok", lastSuccess: shownAttempt, lastAttempt: shownAttempt}});
            findChild(view,"syncNow").click();
            compare(controller.calls[1], {op: "calendarSync"});
            compare(findChild(view,"syncNow").text, "Syncing…");
            verify(!findChild(view,"syncNow").enabled, "Sync now can be pressed again while its sync runs");
            controller.calendar = Object.assign({}, controller.calendar);       // a re-read with the same status
            compare(findChild(view,"syncNow").text, "Syncing…", "an unchanged status ended the wait");
            // status.json records a newer attempt: the button is offered again.
            controller.calendar = Object.assign({}, controller.calendar, {status: {state: "ok", lastSuccess: shownAttempt + 4, lastAttempt: shownAttempt + 4}});
            compare(findChild(view,"syncNow").text, "Sync now");
            verify(findChild(view,"syncNow").enabled);
            const signOut = findChild(view,"signOut");
            verify(signOut.danger, "Sign out is not toned as a removal");
            signOut.click();
            compare(controller.calls.length, 2, "the first Sign out press only asks");
            verify(signOut.primary && signOut.text === "Confirm sign out");
            tryVerify(() => !signOut.confirm, 10000, "an unanswered confirmation never lapses");
            signOut.click();
            compare(controller.calls.length, 2, "a press after the confirmation lapsed signed out");
            signOut.click();
            compare(controller.calls[2], {op: "calendarSignOut"});
        }
        function test_startup_view() {
            controller.startup = startupFixture(); controller.category = "startup"; renderFrame(view);
            compare(findChild(view, "session-0").text, "waybar");
            verify(findChild(view, "startup-nm-applet.desktop"));
            verify(!findChild(view, "startupSwitch-kde.desktop"), "an entry that does not apply to Hyprland has no switch");
            verify(!findChild(view, "startupRemove-nm-applet.desktop"), "system entries cannot be removed");
            verify(findChild(view, "startupStatus-gnome.desktop").text.indexOf("X-GNOME-Autostart-enabled has no effect under systemd") >= 0);
            const startupSwitch = findChild(view, "startupSwitch-nm-applet.desktop");
            compare(startupSwitch.indicator.width, 38, "startup uses the panel's switch");
            verify(startupSwitch.checked);
            compare(String(startupSwitch.indicator.color), String(view.accent));
            mouseClick(startupSwitch);
            compare(controller.calls[controller.calls.length - 1], {op: "autostart", action: "disable", id: "nm-applet.desktop"});
            verify(findChild(view, "startupStatus-arch-update-tray.desktop").text.indexOf("arch-update") >= 0);
            compare(findChild(view, "startupStatus-mine.desktop").text.indexOf("Added by you"), -1);
            verify(findChild(view, "startupStatus-mine.desktop").text.indexOf("In ~/.config/autostart") >= 0);
            verify(findChild(view, "toggle-opt-lock"), "the option rows still render below the view");
        }
        function test_startup_remove_asks_twice() {
            controller.startup = startupFixture(); controller.category = "startup"; renderFrame(view);
            const remove = findChild(view, "startupRemove-mine.desktop");
            compare(remove.text, "Remove");
            mouseClick(remove);
            compare(remove.text, "Confirm remove");
            compare(controller.calls.length, 0, "the first click deletes nothing");
            mouseClick(remove);
            compare(controller.calls[controller.calls.length - 1], {op: "autostart", action: "remove", id: "mine.desktop"});
            compare(remove.text, "Remove");
            // Any other action cancels the pending confirmation.
            controller.calls = [];
            mouseClick(remove);
            compare(remove.text, "Confirm remove");
            mouseClick(findChild(view, "startupSwitch-nm-applet.desktop"));
            compare(remove.text, "Remove");
            mouseClick(remove);
            compare(controller.calls.length, 1, "the switch was the only call; the next click asks again");
            // Another row's Remove moves the confirmation; 5 s of nothing drops it.
            const other = findChild(view, "startupRemove-arch-update-tray.desktop");
            mouseClick(other);
            compare(remove.text, "Remove");
            compare(other.text, "Confirm remove");
            findChild(view, "startupView").confirmMs = 50;
            mouseClick(remove);
            compare(remove.text, "Confirm remove");
            tryCompare(remove, "text", "Remove");
            compare(controller.calls.length, 1);
        }
        function test_startup_stale_override_and_links() {
            controller.startup = startupFixture(); controller.category = "startup"; renderFrame(view);
            verify(findChild(view, "startupRemove-renamed.desktop"), "a stale override can be removed");
            verify(findChild(view, "startupStatus-renamed.desktop").text.indexOf("Hidden by " + userAutostart + "/renamed.desktop") >= 0);
            verify(findChild(view, "startupSwitch-renamed.desktop"));
            verify(!findChild(view, "startupRemove-linked.desktop"), "a link is never removed from here");
            verify(!findChild(view, "startupSwitch-linked.desktop"), "a link is never switched from here");
            verify(findChild(view, "startupStatus-linked.desktop").text.indexOf("link") >= 0);
        }
        function test_startup_error_only_on_its_view() {
            controller.startup = {error: "Permission denied: autostart.lua"}; controller.category = "startup"; renderFrame(view);
            verify(findChild(view, "startupError").visible);
            verify(findChild(view, "startupError").text.indexOf("Permission denied") >= 0);
            verify(!findChild(view, "startup-nm-applet.desktop"));
            verify(!findChild(view, "select-startupAdd").visible);
            verify(findChild(view, "toggle-opt-lock"), "the option rows still render below the view");
        }
        function test_startup_add() {
            controller.startup = startupFixture(); controller.category = "startup"; renderFrame(view);
            const combo = findChild(view, "select-startupAdd");
            // The longer list pushes the combo below the fold.
            const flick = findChild(view, "settingsScroll").contentItem;
            flick.contentY = Math.max(0, combo.mapToItem(flick.contentItem, 0, 0).y - 200);
            renderFrame(view);
            combo.forceActiveFocus();
            mouseClick(combo);
            tryCompare(combo.popup, "visible", true);
            keyClick(Qt.Key_Down); keyClick(Qt.Key_Return);
            tryCompare(combo.popup, "visible", false);
            compare(controller.calls[controller.calls.length - 1], {op: "autostartAdd", app: "firefox.desktop"});
        }
        function test_pure_modules_load_in_qml() {
            const entries = Autostart.autostartEntries({system:[{id:"nm-applet.desktop",text:"[Desktop Entry]\nType=Application\nName=Network\nExec=nm-applet\n"}],user:[],desktops:["Hyprland"],onPath:function() { return true; }});
            compare(entries.length, 1);
            compare(Autostart.withStatus(entries, [{unit:entries[0].unit,active:"active"}])[0].status.state, "running");
            compare(Autostart.unitName("nm-applet.desktop"), "app-nm\\x2dapplet@autostart.service");
            compare(Autostart.setHidden("[Desktop Entry]\nName=X\n", true), "[Desktop Entry]\nName=X\nHidden=true\n");
            compare(Autostart.sessionCommands('hl.exec_cmd("waybar")')[0], "waybar");
            verify(Autostart.isMinimalOverride(Autostart.minimalOverride("X"), "X"));
            verify(Autostart.isMinimalShape(Autostart.minimalOverride("Y")));
            compare(Autostart.parseEnvironment("PATH=$'/a\\'b:/c'\n").PATH, "/a'b:/c");
            compare(Autostart.appScope({Exec: "x"}, ["Hyprland"]), "");
            const snap = {connections:[],accessPoints:[{ssid:"Cafe",strength:80,flags:0,wpaFlags:0,rsnFlags:0}]};
            compare(Network.wifiNetworks(snap)[0].ssid, "Cafe");
            compare(Network.securityOf(snap.accessPoints[0]), "open");
            compare(Network.connectPlan(snap, {ssid:"Cafe"}).kind, "add");
        }
        function soundFixture() {
            return {
                outputs: [{name: "alsa_output.hdmi", description: "HDA NVidia Digital Stereo (HDMI)", label: "HDMI", custom: "", shown: true, virtual: false},
                          {name: "virtual_surround", description: "Virtual Surround 7.1", label: "Surround", custom: "", shown: true, virtual: true}],
                inputs: [{name: "alsa_input.usb", description: "G533 Mic", label: "G533 Mic", custom: "Headset mic", shown: false, virtual: false}],
                defaultSink: "virtual_surround", defaultSource: "alsa_input.usb"};
        }
        function test_sound_view_rows() {
            controller.sound = soundFixture();
            controller.select("sound"); renderFrame(view);
            verify(findChild(view,"soundView").visible);
            compare(findChild(view,"soundTag-alsa_output.hdmi").text, "Speaker");
            compare(findChild(view,"soundTag-virtual_surround").text, "Virtual · In use, so always shown");
            compare(findChild(view,"soundTag-alsa_input.usb").text, "Mic · In use, so always shown");
            compare(findChild(view,"soundLabel-alsa_output.hdmi").text, "HDMI");
            compare(findChild(view,"soundLabel-alsa_input.usb").text, "Headset mic");
            compare(findChild(view,"soundName-alsa_output.hdmi").text, "");
            compare(findChild(view,"soundName-alsa_input.usb").text, "Headset mic");
            verify(findChild(view,"show-alsa_output.hdmi").enabled);
            verify(!findChild(view,"show-virtual_surround").enabled, "the default output stays shown");
            verify(!findChild(view,"show-alsa_input.usb").enabled, "the default input stays shown");
            verify(findChild(view,"show-alsa_output.hdmi").checked);
            verify(!findChild(view,"show-alsa_input.usb").checked);
            mouseClick(findChild(view,"show-alsa_output.hdmi"));
            compare(controller.calls, [{op: "soundShow", name: "alsa_output.hdmi", shown: false}]);
        }
        function soundTexts() {
            const texts = [];
            (function walk(i){ for (const c of i.children) { if (c.visible && typeof c.text === "string") texts.push(c.text); walk(c); } })(findChild(view,"soundView"));
            return texts;
        }
        function test_sound_read_error_without_list() {
            controller.soundError = "Could not read audio devices: pactl failed";
            controller.select("sound"); renderFrame(view);
            verify(findChild(view,"soundError").visible);
            compare(findChild(view,"soundErrorText").text, "Could not read audio devices: pactl failed");
            compare(String(findChild(view,"soundErrorText").color), String(view.warn));
            verify(findChild(view,"soundRetry").visible);
            verify(!soundTexts().includes("Reading devices…"), "an error replaces the reading row");
            findChild(view,"soundRetry").click();
            compare(controller.calls, [{retrySound: true}]);
        }
        function test_sound_read_error_keeps_list() {
            controller.sound = soundFixture();
            controller.soundError = "Could not read audio devices: pactl failed";
            controller.select("sound"); renderFrame(view);
            compare(findChild(view,"soundErrorText").text, "Could not read audio devices: pactl failed The list below may be out of date.");
            verify(findChild(view,"soundRetry").visible);
            verify(findChild(view,"soundName-alsa_output.hdmi").visible, "the device rows stay");
            controller.soundError = "";
            renderFrame(view);
            verify(!findChild(view,"soundError").visible);
        }
        function test_sound_reading_row() {
            controller.select("sound"); renderFrame(view);
            verify(soundTexts().includes("Reading devices…"));
            verify(!findChild(view,"soundError").visible);
        }
        function test_sound_name_field() {
            controller.sound = soundFixture();
            controller.select("sound"); renderFrame(view);
            const field = findChild(view,"soundName-alsa_output.hdmi");
            verify(!findChild(view,"soundApply-alsa_output.hdmi").visible, "nothing to apply before an edit");
            mouseClick(field);
            verify(field.activeFocus);
            keyClick("T"); keyClick("V");
            compare(field.text, "TV");
            verify(findChild(view,"soundApply-alsa_output.hdmi").visible);
            // A read that lands while the field is being typed in must not rebuild it.
            const reply = soundFixture();
            reply.outputs[1].shown = false;
            controller.sound = reply; renderFrame(view);
            const kept = findChild(view,"soundName-alsa_output.hdmi");
            verify(kept === field, "the row is not rebuilt under the user's hand");
            compare(kept.text, "TV");
            keyClick(Qt.Key_Return);
            compare(controller.calls, [{op: "soundName", name: "alsa_output.hdmi", label: "TV"}]);
            // Once the field lets go, the held reply is drawn.
            field.focus = false; renderFrame(view);
            verify(!field.activeFocus);
            verify(!findChild(view,"show-virtual_surround").checked);
        }
        function test_sound_name_apply_and_reset() {
            controller.sound = soundFixture();
            controller.select("sound"); renderFrame(view);
            findChild(view,"soundName-alsa_output.hdmi").text = "Monitor";
            findChild(view,"soundApply-alsa_output.hdmi").click();
            compare(controller.calls, [{op: "soundName", name: "alsa_output.hdmi", label: "Monitor"}]);
            // Clearing a custom name sends the empty label that resets it.
            findChild(view,"soundName-alsa_input.usb").text = "";
            findChild(view,"soundApply-alsa_input.usb").click();
            compare(controller.calls[1], {op: "soundName", name: "alsa_input.usb", label: ""});
        }
        function test_sound_section_titles() {
            controller.select("sound"); renderFrame(view);
            const sections = [];
            (function walk(i){ for (const c of i.children) { if (c.objectName && c.objectName.startsWith("section-sound/")) sections.push(c); walk(c); } })(view);
            compare(sections.length, 2);
            compare(sections[0].title, "Output", "no device state yet: the plain title");
            controller.sound = {outputs: [{name: "gp", description: "G533", label: "G533 Wireless Headset Dongle", custom: "", shown: true, virtual: false}],
                inputs: [], defaultSink: "gp", defaultSource: ""};
            renderFrame(view);
            compare(sections[0].title, "Output \u00b7 G533 Wireless Headset Dongle");
            compare(sections[1].title, "Input");
        }
        function init() {
            controller.closed = false; controller.query = ""; controller.category = "appearance";
            controller.calls = []; controller.busy = false; controller.interacting = "";
            controller.authPending = false;
            controller.loaded = true; controller.loading = false;
            controller.pendingDisplay = null; controller.monitors = []; controller.stagedDisplays = ({}); controller.keepPendingOnRevert = false;
            controller.network = null; controller.startup = null; controller.devices = null; controller.bluetooth = null; controller.about = null; controller.calendar = null; controller.sound = null; controller.soundError = "";
            controller.values = ({blur:{value:true,reset:true},size:{value:4},font:{value:"Sans"},nickname:{value:"Bob"},theme:{value:"B",choices:[{label:"A",value:"A"},{label:"B",value:"B"}]},focus:{value:"1"},zone:{value:"Europe/Rome",choices:Array.from({length:30},(_,i)=>i===7?{label:"Europe / Rome",value:"Europe/Rome"}:i===8?{label:"New York",value:"America/New_York"}:{label:"Zone "+i,value:"Z"+i})},ntp:{value:true,note:"Synchronized with a time server"},idle:{value:0},mic:{value:62},speed:{value:3},"network.wifi":{value:true},"opt-lock":{value:false},side:{value:"left"},lock:{value:420}});
            view.forceActiveFocus();
            findChild(view,"settingsScroll").contentItem.contentY = 0;
            renderFrame(view);
        }
        function aboutFixture() {
            return {user:"alex",realName:"Alex Example",host:"workstation",os:"Example Linux",kernel:"6.12.4-1-example",hyprland:"0.54.0",uptimeSeconds:28260,avatar:"",
                session:"Hyprland on Wayland",installed:new Date(2025,7,14,12,0).toISOString(),lastUpgrade:new Date(2026,0,5,11,15).toISOString(),cpu:{name:"Example CPU",cores:6,threads:12},memoryGB:16,
                gpus:["Example Graphics", "Second Graphics"],storage:{used:199,total:999,fraction:199/999},machine:{label:"Motherboard",value:"Example Board"}};
        }
        function test_about_card_and_page() {
            controller.about = aboutFixture(); renderFrame(view);
            const card = findChild(view,"accountCard"); verify(card);
            compare(findChild(view,"accountName").text,"Alex Example");
            compare(findChild(view,"accountHost").text,"Signed in on workstation");
            compare(findChild(card,"avatarInitial").text,"A");
            verify(!findChild(view,"nav-about"));
            mouseClick(card); renderFrame(view);
            compare(controller.category,"about"); verify(card.selected);
            compare(findChild(view,"pageTitle").text,"About this machine");
            const page = findChild(view,"aboutView"); page.shownAt = new Date(2026,9,2,12,0).getTime(); renderFrame(view);
            compare(findChild(view,"about-os-value").text,"Example Linux");
            compare(findChild(view,"about-hyprland-value").text,"0.54.0");
            compare(findChild(view,"about-installed-value").text,"14 August 2025 · 1 year, 2 months ago");
            compare(findChild(view,"about-uptime-value").text,"7 h 51 m");
            compare(findChild(view,"about-upgrade-value").text,"5 January 2026");
            compare(findChild(view,"about-kernel-value").text,"6.12.4-1-example");
            compare(findChild(view,"about-cpu-value").text,"Example CPU · 6 cores · 12 threads");
            compare(findChild(view,"about-memory-value").text,"16 GB");
            compare(findChild(view,"about-storage-value").text,"199 of 999 GB used");
            compare(findChild(view,"about-gpu-1-value").text,"Second Graphics");
            compare(findChild(view,"about-session").text,"alex@workstation · Hyprland on Wayland");
            const bar = findChild(view,"about-storage-bar");
            compare(bar.width,120); compare(bar.height,5);
            fuzzyCompare(bar.children[0].width,120*199/999,0.001);
            compare(findChild(view,"about-machine-value").text,"Example Board");
            verify(findChild(view,"accountSystemSummary").text.endsWith(" · Linux 6.12.4"));
            compare(findChild(view,"accountSessionSummary").text,"Hyprland 0.54.0 · up 7h 51m");
            verify(!findChild(view,"noSettingsMatch").visible);
            controller.query = "blur"; renderFrame(view); verify(!card.selected);
        }
        function test_about_keyboard() {
            controller.about = aboutFixture(); renderFrame(view);
            const card = findChild(view,"accountCard"); card.forceActiveFocus(); keyClick(Qt.Key_Space);
            compare(controller.category,"about"); controller.select("appearance");
            card.forceActiveFocus(); keyClick(Qt.Key_Return); compare(controller.category,"about");
        }
        function test_about_missing_values() {
            controller.select("about"); renderFrame(view);
            verify(findChild(view,"aboutReading").visible);
            controller.about = {realName:"Alex",avatar:"",os:"Example Linux",session:null}; renderFrame(view);
            verify(!findChild(view,"aboutReading").visible);
            verify(findChild(view,"aboutSystem").visible); verify(!findChild(view,"aboutHardware").visible);
            verify(!findChild(view,"about-kernel"));
            controller.about = {session:null}; renderFrame(view);
            verify(!findChild(view,"aboutSystem").visible); verify(!findChild(view,"aboutHardware").visible);
            verify(!findChild(view,"accountSystemSummary").visible); verify(!findChild(view,"accountSessionSummary").visible);
        }
        function test_about_pending_full_read() {
            controller.about = {user:"alex",host:"workstation",os:"Example Linux",kernel:"6.12.4-1-example",uptimeSeconds:60};
            controller.select("about"); renderFrame(view);
            verify(findChild(view,"aboutReading").visible);
            compare(findChild(view,"aboutReading").text,"Reading system information…");
            verify(findChild(view,"aboutSystem").visible);
            compare(findChild(view,"about-os-value").text,"Example Linux");
            verify(!findChild(view,"about-installed")); verify(!findChild(view,"about-upgrade"));
            verify(!findChild(view,"aboutHardware").visible);
            controller.about = aboutFixture(); renderFrame(view);
            verify(!findChild(view,"aboutReading").visible);
            verify(findChild(view,"about-installed").visible); verify(findChild(view,"about-upgrade").visible);
            verify(findChild(view,"aboutHardware").visible);
        }
        function test_about_core_and_model_rows() {
            const data = aboutFixture(); data.cpu.threads = 6; data.machine = {label:"Model",value:"Example Laptop"};
            controller.about = data; controller.select("about"); renderFrame(view);
            compare(findChild(view,"about-cpu-value").text,"Example CPU · 6 cores");
            compare(findChild(view,"about-machine-value").text,"Example Laptop");
        }
        function test_about_avatar_image() {
            const data = aboutFixture();
            data.avatar = decodeURIComponent(Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "")) + "avatar #%.svg";
            controller.about = data; renderFrame(view);
            const initial = findChild(findChild(view,"accountCard"),"avatarInitial");
            tryCompare(initial,"visible",false);
        }
        function test_about_avatar_bad_image() {
            controller.about = Object.assign(aboutFixture(), {avatar:"/nonexistent-avatar.png"}); renderFrame(view);
            const initial = findChild(findChild(view,"accountCard"),"avatarInitial");
            tryCompare(initial,"visible",true); compare(initial.text,"A");
        }
        function test_no_writes_on_build() { wait(50); compare(controller.calls.length,0); }
        function test_search_keyboard() {
            keyClick(Qt.Key_F,Qt.ControlModifier);
            const search = findChild(view,"settingsSearch");
            verify(search.activeFocus);
            keyClick(Qt.Key_F); keyClick(Qt.Key_O); keyClick(Qt.Key_N); keyClick(Qt.Key_T);
            compare(controller.visibleRows.length,1);
            compare(controller.visibleRows[0].id,"font");
            compare(controller.calls.length,0);
        }
        function test_escape_from_search() {
            findChild(view,"settingsSearch").forceActiveFocus();
            controller.query = "blur"; renderFrame(view);
            keyClick(Qt.Key_Escape);
            compare(controller.query,""); compare(controller.closed,false,"Escape leaves the search first");
            keyClick(Qt.Key_Escape); compare(controller.closed,true);
        }
        function test_search_clear_button() {
            const clear = findChild(view,"clearSearch");
            verify(!clear.visible);
            controller.query = "blur"; renderFrame(view);
            verify(clear.visible);
            mouseClick(clear);
            compare(controller.query,"");
            verify(findChild(view,"settingsSearch").activeFocus);
        }
        function test_search_finds_pages() {
            controller.query = "trackpad"; renderFrame(view);
            verify(findChild(view,"foundPages").visible);
            verify(!findChild(view,"noSettingsMatch").visible, "a page is a result too");
            mouseClick(findChild(view,"page-input"));
            compare(controller.category,"input"); compare(controller.query,"");
            controller.select("appearance"); controller.query = "trackpad"; renderFrame(view);
            findChild(view,"settingsSearch").forceActiveFocus();
            keyClick(Qt.Key_Return);
            compare(controller.category,"input", "Return opens the first page found");
        }
        function test_problem_can_be_dismissed() {
            controller.problem = "It broke"; renderFrame(view);
            mouseClick(findChild(view,"dismissProblem"));
            compare(controller.problem,"");
        }
        function test_segments_pick_once() {
            controller.select("input"); renderFrame(view);
            const left = findChild(view,"segment-side-left"), right = findChild(view,"segment-side-right");
            left.clicked(); compare(controller.calls.length,0,"the current choice writes nothing");
            right.clicked();
            compare(controller.calls,[{id:"side",value:"right"}]);
            verify(right.current, "drawn as picked while the save runs");
            // A failed save re-reads the old value: the segments must go back to it.
            controller.values = Object.assign({}, controller.values, {side:{value:"left"}}); renderFrame(view);
            verify(findChild(view,"segment-side-left").current);
        }
        function test_stops_list_times_in_words() {
            controller.select("input"); renderFrame(view);
            const combo = findChild(view,"select-lock");
            compare(combo.displayText,"7 min");
            compare(combo.choices.map(c => c.label),["5 min","7 min","10 min","Never"]);
            combo.activated(0);
            compare(controller.calls,[{id:"lock",value:300}]);
        }
        function test_dropdown_ticks_the_current_choice() {
            const combo = findChild(view,"select-theme");
            combo.popup.open(); wait(50);
            verify(findChild(combo.popup.contentItem,"current-theme-B").visible);
            verify(!findChild(combo.popup.contentItem,"current-theme-A").visible);
            combo.popup.close();
        }
        function test_outside_closes_inside_does_not() {
            mouseClick(view,640,95); compare(controller.closed,false);
            mouseClick(view,5,5); compare(controller.closed,true);
        }
        function test_categories_and_empty_results() {
            controller.select("input"); renderFrame(view);
            compare(controller.visibleRows[0].kind,"select");
            controller.query = "nothing"; renderFrame(view);
            compare(controller.visibleRows.length,0);
            compare(controller.calls.length,0);
        }
        function test_toggle_and_slider_submit_only_on_user_input() {
            const toggle = findChild(view,"toggle-blur");
            mouseClick(toggle);
            compare(controller.calls.length,1);
            compare(controller.calls[0].id,"blur");
            compare(controller.calls[0].value,false);
            controller.calls = [];
            const slider = findChild(view,"slider-size");
            mousePress(slider,slider.width * 0.3,slider.height / 2);
            mouseMove(slider,slider.width * 0.6,slider.height / 2,20);
            compare(controller.calls.length,0);
            mouseRelease(slider,slider.width * 0.6,slider.height / 2);
            compare(controller.calls.length,1);
            compare(controller.calls[0].id,"size");
        }
        function test_text_requires_explicit_save() {
            const entry = findChild(view,"entry-font");
            entry.forceActiveFocus();
            keyClick(Qt.Key_A,Qt.ControlModifier);
            keyClick(Qt.Key_F); keyClick(Qt.Key_O); keyClick(Qt.Key_O);
            compare(controller.calls.length,0);
            keyClick(Qt.Key_Return);
            compare(controller.calls.length,1);
            compare(controller.calls[0].value,"foo");
        }
        function test_optional_text_can_be_cleared() {
            const entry = findChild(view,"entry-nickname");
            entry.forceActiveFocus();
            keyClick(Qt.Key_A,Qt.ControlModifier);
            keyClick(Qt.Key_Delete);
            keyClick(Qt.Key_Return);
            compare(controller.calls.length,1);
            compare(controller.calls[0].id,"nickname");
            compare(controller.calls[0].value,"");
        }
        function test_non_optional_text_empty_submits_nothing() {
            const entry = findChild(view,"entry-font");
            entry.forceActiveFocus();
            keyClick(Qt.Key_A,Qt.ControlModifier);
            keyClick(Qt.Key_Delete);
            keyClick(Qt.Key_Return);
            compare(controller.calls.length,0);
        }
        function test_busy_prevents_new_edits() {
            controller.busy = true;
            mouseClick(findChild(view,"toggle-blur"));
            compare(controller.calls.length,0);
        }
        function test_loading_does_not_shift_page() {
            const scroll = findChild(view,"settingsScroll");
            const y = scroll.y, height = scroll.height;
            controller.loading = true;
            renderFrame(view);
            compare(scroll.y,y); compare(scroll.height,height);
            compare(scroll.opacity,1);
            controller.loading = false;
            renderFrame(view);
            compare(scroll.y,y); compare(scroll.height,height);
            compare(findChild(view,"closeSettings").label,"Close");
        }
        function test_status_line_only_while_saving_or_reading() {
            const status = findChild(view,"panelStatus");
            const height = status.height;
            controller.busy = false; controller.loading = false; wait(1700);
            tryCompare(status,"opacity",0);
            controller.busy = true; renderFrame(view);
            compare(status.text,"Saving…");
            tryVerify(() => status.opacity > 0);
            compare(status.height,height,"showing a status does not shift the layout");
            // Every write is followed by a refresh: "Saved" must survive it, then give way.
            controller.busy = false; controller.loading = true; renderFrame(view);
            compare(status.text,"Saved");
            tryCompare(status,"text","Reading settings…",10000);
            controller.loading = false; wait(1700);
            tryCompare(status,"opacity",0);
        }
        function test_zero_label() {
            controller.select("input"); renderFrame(view);
            const slider = findChild(view,"slider-idle");
            verify(slider);
            compare(findChild(view,"value-idle").text,"Never");
        }
        function test_percent_format() {
            controller.select("input"); renderFrame(view);
            const slider = findChild(view,"slider-mic");
            verify(slider);
            compare(findChild(view,"value-mic").text,"62 %");
        }
        function test_reset_icon_only_on_overridden_rows() {
            const reset = findChild(view,"reset-blur");
            verify(reset && reset.visible, "blur carries reset:true");
            verify(!findChild(view,"reset-size").visible);
            mouseClick(reset);
            compare(controller.calls[0], {reset:"blur"});
        }
        function test_ends_replace_the_value_and_invert_mirrors() {
            controller.select("input"); renderFrame(view);
            const slider = findChild(view,"slider-speed");
            verify(!findChild(view,"value-speed").visible, "a row with end labels shows no value");
            compare(slider.value, 8, "stored 3 on 1..10 draws at 8");
            mousePress(slider, slider.width - 2, slider.height / 2);
            mouseRelease(slider, slider.width - 2, slider.height / 2);
            compare(controller.calls.length, 1);
            compare(controller.calls[0], {id:"speed", value:1}, "far right is fastest: the smallest duration");
        }
        function test_depends_on_disables_the_row() {
            controller.select("input"); renderFrame(view);
            verify(findChild(view,"slider-speed").enabled);
            controller.values = Object.assign({}, controller.values, {ntp:{value:false}}); renderFrame(view);
            verify(!findChild(view,"slider-speed").enabled, "ntp off disables its dependent");
        }
        function test_apply_appears_only_on_changed_text() {
            const apply = findChild(view,"apply-font");
            verify(!apply.visible);
            const entry = findChild(view,"entry-font");
            entry.forceActiveFocus();
            keyClick(Qt.Key_End); keyClick("X");
            verify(apply.visible);
            renderFrame(view);
            mouseClick(apply);
            compare(controller.calls[0], {id:"font", value:"SansX"});
        }
        function test_row_error_is_shown() {
            controller.values = Object.assign({}, controller.values, {size:{error:"Hyprland said no"}}); renderFrame(view);
            compare(findChild(view,"error-size").text, "Hyprland said no");
        }
        function test_dropdown_fits_its_longest_label() {
            controller.values = Object.assign({}, controller.values, {theme:{value:"B",choices:[{label:"Headphones (front jack)",value:"B"}]}}); renderFrame(view);
            const combo = findChild(view,"select-theme");
            verify(!combo.contentItem.truncated, "the selected label is not elided: " + combo.contentItem.width + " px for " + combo.contentItem.implicitWidth);
        }
        function test_dropdown_popup_theme_and_keyboard_selection() {
            controller.select("input"); renderFrame(view);
            const combo = findChild(view,"select-focus");
            combo.forceActiveFocus();
            mouseClick(combo);
            tryCompare(combo.popup,"visible",true);
            compare(combo.popup.background.color,view.plate);
            keyClick(Qt.Key_Up); keyClick(Qt.Key_Return);
            tryCompare(combo.popup,"visible",false);
            compare(controller.calls.length,1);
            compare(controller.calls[0].value,"0");
        }
        function test_note_replaces_description() {
            controller.category = "input"; renderFrame(view);
            const note = findChild(view, "note-ntp");
            verify(note);
            compare(note.text, "Synchronized with a time server");
        }
        function test_long_select_filters() {
            controller.category = "input"; renderFrame(view);
            const combo = findChild(view, "select-zone");
            mouseClick(combo); renderFrame(view);
            const filter = findChild(combo.popup.contentItem, "filter-zone");
            verify(filter && filter.visible);
            compare(String(filter.background.color), String(view.background), "the filter is themed, not the light platform field");
            for (const c of "new_york") keyClick(c);
            compare(combo.shown.length, 1);
            compare(combo.shown[0].value, "America/New_York");
            compare(combo.filterIndex, 0);
            keyClick(Qt.Key_Enter);
            compare(controller.calls[controller.calls.length - 1], {id: "zone", value: "America/New_York"});
            compare(combo.filter, "");
        }
        function test_short_select_has_no_filter() {
            controller.category = "input"; renderFrame(view);
            const combo = findChild(view, "select-focus");
            mouseClick(combo); renderFrame(view);
            const filter = findChild(combo.popup.contentItem, "filter-focus");
            verify(!filter || !filter.visible);
            keyClick(Qt.Key_Escape);
        }
        function test_auth_banner_and_disabled_controls() {
            controller.category = "input"; controller.authPending = true; renderFrame(view);
            verify(findChild(view, "authPending").visible);
            verify(!findChild(view, "toggle-ntp").enabled);
        }
        function test_auth_combo_arrows_open_without_committing() {
            controller.category = "input"; renderFrame(view);
            const combo = findChild(view, "select-zone");
            combo.forceActiveFocus();
            keyClick(Qt.Key_Up);
            tryCompare(combo.popup, "visible", true);
            compare(controller.calls.length, 0);
            keyClick(Qt.Key_Escape);
            tryCompare(combo.popup, "visible", false);
            keyClick(Qt.Key_Down);
            tryCompare(combo.popup, "visible", true);
            compare(controller.calls.length, 0);
            keyClick(Qt.Key_Escape);
        }
        function test_auth_combo_other_keys_open_without_committing() {
            controller.category = "input"; renderFrame(view);
            const combo = findChild(view, "select-zone");
            for (const key of [Qt.Key_End, Qt.Key_Home, Qt.Key_PageDown]) {
                combo.forceActiveFocus();
                keyClick(key);
                tryCompare(combo.popup, "visible", true);
                compare(controller.calls.length, 0);
                keyClick(Qt.Key_Escape);
                tryCompare(combo.popup, "visible", false);
            }
            combo.forceActiveFocus();
            keyClick("z");
            tryCompare(combo.popup, "visible", true);
            compare(combo.filter, "z", "a typed letter seeds the filter instead of committing a match");
            compare(controller.calls.length, 0);
            keyClick(Qt.Key_Escape);
        }
        function test_filter_without_matches_commits_nothing() {
            controller.category = "input"; renderFrame(view);
            const combo = findChild(view, "select-zone");
            mouseClick(combo); renderFrame(view);
            const filter = combo.popup.contentItem.children.find(item => item.objectName === "filter-zone") || findChild(combo.popup.contentItem, "filter-zone");
            filter.forceActiveFocus();
            for (const c of "qqqq") keyClick(c);
            compare(combo.shown.length, 0);
            keyClick(Qt.Key_Up);
            compare(combo.filterIndex, -1);
            keyClick(Qt.Key_Return);
            compare(controller.calls.length, 0);
            keyClick(Qt.Key_Escape);
        }
        function test_dynamic_choices() {
            const combo = findChild(view,"select-theme");
            compare(combo.currentIndex,1);
            combo.forceActiveFocus();
            mouseClick(combo);
            tryCompare(combo.popup,"visible",true);
            keyClick(Qt.Key_Up); keyClick(Qt.Key_Return);
            tryCompare(combo.popup,"visible",false);
            compare(controller.calls[0].value,"A");
        }
        function test_unknown_select_value_is_displayed() {
            controller.values = Object.assign({},controller.values,{theme:{value:"Custom",choices:[{label:"A",value:"A"},{label:"B",value:"B"}]}});
            renderFrame(view);
            const combo = findChild(view,"select-theme");
            compare(combo.currentIndex,-1);
            compare(combo.displayText,"Custom");
        }
        function test_long_select_popup_height_is_capped() {
            const choices = [];
            for (let index = 0; index < 40; ++index)
                choices.push({label:"Theme " + index,value:"theme-" + index});
            controller.values = Object.assign({},controller.values,{theme:{value:"theme-0",choices:choices}});
            renderFrame(view);
            const combo = findChild(view,"select-theme");
            mouseClick(combo);
            tryCompare(combo.popup,"visible",true);
            verify(combo.popup.height <= 320);
            keyClick(Qt.Key_Escape);
            tryCompare(combo.popup,"visible",false);
        }
        function test_slider_and_popup_report_interaction() {
            const slider = findChild(view,"slider-size");
            mousePress(slider, slider.width / 2, slider.height / 2);
            compare(controller.interacting,"size");
            mouseRelease(slider, slider.width / 2, slider.height / 2);
            compare(controller.interacting,"");
            const combo = findChild(view,"select-theme");
            mouseClick(combo);
            tryCompare(combo.popup,"visible",true);
            compare(controller.interacting,"theme");
            keyClick(Qt.Key_Escape);
            tryCompare(controller,"interacting","");
        }
        function test_destroyed_control_releases_interaction() {
            const combo = findChild(view,"select-theme");
            mouseClick(combo);
            tryCompare(combo.popup,"visible",true);
            compare(controller.interacting,"theme");
            // Switching page destroys the row while its popup is still open.
            controller.select("input"); wait(50);
            compare(controller.interacting,"");
        }
        function pg279q(extra) {
            return Object.assign({name:"DP-1",make:"Ancor",model:"PG279Q",width:2560,height:1440,refreshRate:144,scale:1,disabled:false,saved:null,handEdited:false,
                availableModes:["2560x1440@144.00Hz","2560x1440@120.00Hz"],
                choices:{modes:[{label:"Automatic",value:"highres@highrr"},{label:"2560 × 1440 · 144 Hz",value:"2560x1440@144.00"},{label:"2560 × 1440 · 120 Hz",value:"2560x1440@120.00"}],
                         positions:[{label:"Automatic",value:"auto"},{label:"Left of the others",value:"auto-left"}],
                         transforms:[{label:"Normal",value:0},{label:"90°",value:1}]}}, extra || {});
        }
        function pick(name, downs) {
            const combo = findChild(view,name);
            mouseClick(combo); tryCompare(combo.popup,"visible",true);
            for (let i = 0; i < downs; ++i) keyClick(Qt.Key_Down);
            keyClick(Qt.Key_Return); tryCompare(combo.popup,"visible",false);
        }
        function test_display_card_stages_one_apply() {
            controller.monitors = [pg279q()]; controller.select("monitors"); renderFrame(view);
            const apply = findChild(view,"applyDisplay-DP-1");
            verify(!apply.enabled);
            pick("select-DP-1-mode", 2);   // Automatic → 120 Hz
            pick("select-DP-1-scale", 2);  // 100 % → 107 % → 125 %
            compare(controller.calls.length,0);
            verify(apply.enabled);
            mouseClick(apply);
            compare(controller.calls.length,1);
            compare(JSON.stringify(controller.calls[0]),JSON.stringify({op:"displayApply",output:"DP-1",mode:"2560x1440@120.00",position:"auto",scale:1.25,transform:0}));
        }
        function hdmi(extra) {
            return pg279q(Object.assign({name:"HDMI-A-1",model:"U2720Q",width:1920,height:1080,x:2560,y:0,availableModes:["1920x1080@60.00Hz"]}, extra || {}));
        }
        function test_map_drag_snaps_and_applies_once() {
            controller.monitors = [pg279q({x:0,y:0}), hdmi()]; controller.select("monitors"); renderFrame(view);
            compare(findChild(view,"arrangement").text,"PG279Q is left of U2720Q");
            const tile = findChild(view,"displayTile-HDMI-A-1"), area = findChild(view,"displayArea");
            const from = tile.mapToItem(area, tile.width / 2, tile.height / 2);
            mousePress(area, from.x, from.y);
            for (const x of [20, 200, 400]) mouseMove(area, from.x - x, from.y);
            verify(findChild(view,"dropGhost").visible);
            compare(controller.interacting,"display:map","a refresh cannot recreate the tile in hand");
            mouseRelease(area, from.x - 400, from.y);
            compare(controller.interacting,"");
            compare(JSON.stringify(controller.stagedDisplays),JSON.stringify({"HDMI-A-1":{position:"auto-left"}}));
            compare(controller.calls.length,0,"nothing moves before Apply");
            verify(findChild(view,"displayTile-HDMI-A-1").x < findChild(view,"displayTile-DP-1").x);
            verify(findChild(view,"applyDisplay-HDMI-A-1") !== null,"the display moved is the one shown below");
            mouseClick(findChild(view,"applyArrangement"));
            compare(JSON.stringify(controller.calls),JSON.stringify([{op:"displayApply",output:"HDMI-A-1",mode:"highres@highrr",position:"auto-left",scale:1,transform:0}]));
            compare(JSON.stringify(controller.stagedDisplays),"{}");
        }
        function test_map_moves_with_the_keyboard_and_undoes() {
            controller.monitors = [pg279q({x:0,y:0}), hdmi()]; controller.select("monitors"); renderFrame(view);
            findChild(view,"displayTile-HDMI-A-1").forceActiveFocus();
            keyClick(Qt.Key_Up);
            compare(controller.stagedDisplays["HDMI-A-1"].position,"auto-center-up");
            compare(findChild(view,"arrangement").text,"Not applied yet");
            mouseClick(findChild(view,"undoArrangement"));
            compare(JSON.stringify(controller.stagedDisplays),"{}");
            // Tapping a display shows its settings; one that is off can still be picked.
            controller.monitors = [pg279q({x:0,y:0}), hdmi({disabled:true})]; renderFrame(view);
            mouseClick(findChild(view,"displayTile-HDMI-A-1"));
            verify(findChild(view,"enableDisplay-HDMI-A-1") !== null);
            compare(findChild(view,"enableDisplay-DP-1"),null);
            keyClick(Qt.Key_Left);
            compare(JSON.stringify(controller.stagedDisplays),"{}","one display has nowhere to go");
        }
        function test_map_waits_while_a_change_is_pending() {
            controller.monitors = [pg279q({x:0,y:0}), hdmi()]; controller.select("monitors");
            controller.pendingDisplay = {output:"DP-1",deadline:Date.now() + 60000}; renderFrame(view);
            findChild(view,"displayTile-HDMI-A-1").forceActiveFocus();
            keyClick(Qt.Key_Left);
            compare(JSON.stringify(controller.stagedDisplays),"{}");
            controller.pendingDisplay = null;
        }
        function test_preview_follows_a_slider_before_it_is_saved() {
            controller.select("appearance"); renderFrame(view);
            const preview = findChild(view,"desktopPreview"), slider = findChild(view,"slider-size");
            verify(preview.visible);
            const scroll = findChild(view,"settingsScroll").contentItem;
            scroll.contentY = slider.mapToItem(scroll.contentItem, 0, 0).y - 40; renderFrame(view);
            compare(preview.values.size,4);
            mousePress(slider, slider.width / 2, slider.height / 2);
            verify(preview.values.size > 4, "while held");
            compare(controller.calls.length,0);
            const held = preview.values.size;
            controller.values = Object.assign({}, controller.values); wait(10);
            compare(preview.values.size,held,"a refresh does not take it back mid-drag");
            mouseRelease(slider, slider.width / 2, slider.height / 2);
            compare(controller.calls.length,1);
            compare(preview.values.size,held,"nor does the moment before it is read back");
            controller.values = Object.assign({}, controller.values); wait(10);
            compare(preview.values.size,4,"what was read wins");
            controller.select("input"); renderFrame(view);
            verify(!preview.visible);
        }
        function test_wallpaper_tiles_apply_once() {
            controller.look = {wallpapers:Array.from({length:12},(_, i) => ({path:"/w/" + i + ".png",url:"",name:i + ".png"})),current:{path:"/w/11.png",url:""},palettes:{},error:""};
            controller.select("appearance"); renderFrame(view);
            const first = findChild(view,"wallpaper-0"), second = findChild(view,"wallpaper-1");
            compare(first.modelData.path,"/w/11.png","the one in use is shown even past the first ten");
            verify(first.selected);
            compare(findChild(view,"wallpaper-10"),null);
            compare(findChild(view,"wallpaperCount").text,"12 pictures, in the carousel");
            mouseClick(first);
            compare(controller.calls.length,0,"the one in use is not applied again");
            mouseClick(second);
            compare(JSON.stringify(controller.calls),JSON.stringify([{op:"wallpaper",path:"/w/0.png"}]));
            verify(second.selected && !first.selected,"marked at once");
            controller.look = Object.assign({}, controller.look); renderFrame(view);
            verify(findChild(view,"wallpaper-0").selected,"a change that did not happen gives the mark back");
            controller.look = null;
        }
        function test_palette_tiles_offer_and_pick() {
            const saved = controller.catalog, values = controller.values;
            controller.catalog = {categories:saved.categories,rows:saved.rows.concat([{id:"scheme",category:"appearance",title:"Style",description:"",kind:"select",control:"palette",items:[{label:"Calm",value:"calm"},{label:"Loud",value:"loud"}]}])};
            controller.values = Object.assign({}, values, {scheme:{value:"calm"}});
            const loud = {background:"#101010",foreground:"#fefefe",accent:"#ff0000",accentText:"#000000"};
            controller.look = {wallpapers:[],current:{path:"",url:""},palettes:{loud:loud},error:""};
            controller.select("appearance"); renderFrame(view);
            const tile = findChild(view,"palette-loud"), scroll = findChild(view,"settingsScroll").contentItem;
            compare(findChild(view,"select-scheme"),null,"tiles replace the dropdown");
            verify(findChild(view,"palette-calm").selected);
            scroll.contentY = tile.mapToItem(scroll.contentItem, 0, 0).y - 40; renderFrame(view);
            mouseMove(tile, 10, 10); renderFrame(view);
            compare(findChild(view,"desktopPreview").colours.accent,"#ff0000","pointing at one shows it");
            mouseClick(tile);
            compare(JSON.stringify(controller.calls),JSON.stringify([{id:"scheme",value:"loud"}]));
            verify(findChild(view,"palette-loud").selected);
            mouseMove(view, 2, 2);
            controller.catalog = saved; controller.values = values; controller.look = null; renderFrame(view);
        }
        function test_app_picker_lists_apps_and_takes_a_command() {
            const saved = controller.catalog, values = controller.values;
            controller.catalog = {categories:saved.categories,rows:saved.rows.concat([{id:"browser",category:"input",title:"Browser",description:"",kind:"text",control:"app"}])};
            controller.values = Object.assign({}, values, {browser:{value:"my-browser",choices:[{label:"Firefox",value:"firefox",icon:"firefox"}]}});
            controller.select("input"); renderFrame(view);
            const combo = findChild(view,"select-browser"), scroll = findChild(view,"settingsScroll").contentItem;
            scroll.contentY = Math.max(0, scroll.contentHeight - scroll.height); renderFrame(view);
            compare(combo.displayText,"my-browser","a command that is no app is still shown");
            compare(combo.choices.map(c => c.label),["Firefox","my-browser","Other command…"]);
            mouseClick(combo); tryCompare(combo.popup,"visible",true);
            keyClick(Qt.Key_Home); keyClick(Qt.Key_Return); tryCompare(combo.popup,"visible",false);
            compare(JSON.stringify(controller.calls),JSON.stringify([{id:"browser",value:"firefox"}]));
            mouseClick(combo); tryCompare(combo.popup,"visible",true);
            keyClick(Qt.Key_End); keyClick(Qt.Key_Return); renderFrame(view);
            const entry = findChild(view,"entry-browser");
            verify(entry.visible && entry.activeFocus && !combo.visible);
            compare(controller.calls.length,1,"Other command… writes nothing itself");
            keyClick(Qt.Key_Escape);
            verify(combo.visible && !controller.closed,"Escape goes back to the list, not out of the panel");
            mouseClick(combo); tryCompare(combo.popup,"visible",true);
            keyClick(Qt.Key_End); keyClick(Qt.Key_Return); renderFrame(view);
            entry.text = "librewolf --new-window"; keyClick(Qt.Key_Return);
            compare(controller.calls[1].value,"librewolf --new-window");
            controller.catalog = saved; controller.values = values; renderFrame(view);
        }
        function test_hand_edited_display_is_locked() {
            controller.monitors = [pg279q({handEdited:true})]; controller.select("monitors"); renderFrame(view);
            verify(!findChild(view,"applyDisplay-DP-1").enabled);
            verify(findChild(view,"handEdited-DP-1").visible);
        }
        function test_staged_mode_resets_an_invalid_scale() {
            const monitor = pg279q({availableModes:["2560x1440@144.00Hz","2560x1440@120.00Hz","1024x768@60.00Hz"]});
            monitor.choices.modes = monitor.choices.modes.concat([{label:"1024 × 768 · 60 Hz",value:"1024x768@60.00"}]);
            controller.monitors = [monitor]; controller.select("monitors"); renderFrame(view);
            pick("select-DP-1-scale", 2);  // 125 % divides 2560×1440
            pick("select-DP-1-mode", 3);   // 1024×768: 125 % does not divide it
            const scale = findChild(view,"select-DP-1-scale");
            verify(!scale.choices.some(c => c.value === 1.25));
            compare(scale.value,1);
            mouseClick(findChild(view,"applyDisplay-DP-1"));
            compare(controller.calls[0].mode,"1024x768@60.00");
            compare(controller.calls[0].scale,1);
        }
        function test_everything_else_waits_while_a_display_change_is_pending() {
            controller.pendingDisplay = {output:"DP-1",deadline:Date.now() + 60000}; renderFrame(view);
            verify(!findChild(view,"toggle-blur").enabled);
            verify(!menuItem("reloadHyprland").enabled);
            controller.monitors = [pg279q()]; controller.select("monitors"); renderFrame(view);
            for (const name of ["mainDisplay-DP-1","editDisplaysFile","automaticMainDisplay","applyDisplay-DP-1","automaticDisplay-DP-1"])
                verify(!findChild(view,name).enabled, name + " waits");
            for (const name of ["restartWaybar","updateSystem"])
                verify(!menuItem(name).enabled, name + " waits");
            controller.pendingDisplay = null; controller.select("appearance"); renderFrame(view);
            verify(findChild(view,"toggle-blur").enabled);
            verify(menuItem("reloadHyprland").enabled);
        }
        function test_staged_edits_survive_a_refresh() {
            controller.monitors = [pg279q()]; controller.select("monitors"); renderFrame(view);
            const mode = findChild(view,"select-DP-1-mode");
            mouseClick(mode); tryCompare(mode.popup,"visible",true);
            compare(controller.interacting,"display:DP-1");
            keyClick(Qt.Key_Down); keyClick(Qt.Key_Down); keyClick(Qt.Key_Return);
            tryCompare(mode.popup,"visible",false);
            compare(controller.interacting,"");
            controller.monitors = [pg279q()]; wait(50);   // a live read replaces the array
            const apply = findChild(view,"applyDisplay-DP-1");
            verify(apply.enabled);
            mouseClick(apply);
            compare(controller.calls[0].mode,"2560x1440@120.00");
            compare(JSON.stringify(controller.stagedDisplays),"{}");
        }
        function test_changing_back_leaves_nothing_staged() {
            controller.monitors = [pg279q()]; controller.select("monitors"); renderFrame(view);
            pick("select-DP-1-mode", 2);
            verify(findChild(view,"applyDisplay-DP-1").enabled);
            pick("select-DP-1-mode", 0);   // back to Automatic, the saved value
            // the popup opens on the current item: Up twice returns to Automatic
            const mode = findChild(view,"select-DP-1-mode");
            mouseClick(mode); tryCompare(mode.popup,"visible",true);
            keyClick(Qt.Key_Up); keyClick(Qt.Key_Up); keyClick(Qt.Key_Return);
            tryCompare(mode.popup,"visible",false);
            verify(!findChild(view,"applyDisplay-DP-1").enabled);
            compare(JSON.stringify(controller.stagedDisplays),"{}");
        }
        function test_countdown_reverts_once_per_deadline() {
            controller.keepPendingOnRevert = true;
            controller.pendingDisplay = {output:"DP-1",deadline:Date.now() - 1};
            wait(1200);
            compare(controller.calls.filter(c => c.op === "displayRevert").length,1);
            controller.keepPendingOnRevert = false; controller.pendingDisplay = null;
        }
        function test_pending_banner_keep_and_timeout() {
            controller.pendingDisplay = {output:"DP-1",deadline:Date.now() + 60000}; renderFrame(view);
            verify(findChild(view,"displayPending").visible);
            verify(findChild(view,"displayCountdown").text.indexOf("Reverting in") >= 0);
            mouseClick(findChild(view,"keepDisplay"));
            compare(controller.calls[0].op,"displayKeep");
            controller.calls = [];
            controller.pendingDisplay = {output:"DP-1",deadline:Date.now() + 300};
            tryVerify(() => controller.calls.length === 1 && controller.calls[0].op === "displayRevert", 10000);
            wait(600);
            compare(controller.calls.length,1);
        }
        function networkFixture() {
            return {running: true,
                wifi: {enabled: true, available: true, networks: [
                    {ssid: "Home", signal: 84, bars: 4, security: "psk", known: true, active: true},
                    {ssid: "Cafe", signal: 60, bars: 3, security: "open", known: false, active: false},
                    {ssid: "Neighbour", signal: 40, bars: 2, security: "psk", known: false, active: false},
                    {ssid: "Office", signal: 30, bars: 2, security: "unsupported", known: false, active: false}]},
                wired: [{iface: "eno1", carrier: true, speed: 1000, ip4: "192.168.1.10/24", gateway: "192.168.1.1"}],
                vpn: [{uuid: "u-proton", name: "ProtonVPN IT#113", state: "activated", iface: "proton0", proton: true, control: "app"},
                      {uuid: "u-work", name: "Work", state: "off", iface: null, proton: false, control: "switch"}],
                proton: {mode: "app", active: true}};
        }
        function openNetwork() { controller.network = networkFixture(); controller.category = "network"; renderFrame(view); }
        function test_network_lists_and_connects() {
            openNetwork();
            verify(findChild(view, "wifi-Home")); verify(findChild(view, "wifi-Office"));
            verify(!findChild(view, "toggle-network.wifi"), "the radio row is drawn by the view, not the row list");
            verify(findChild(view, "wifiRadio"));
            mouseClick(findChild(view, "wifi-Cafe"));
            compare(controller.calls[controller.calls.length - 1], {op: "wifiConnect", ssid: "Cafe"});
            const before = controller.calls.length;
            mouseClick(findChild(view, "wifi-Neighbour"));
            compare(controller.calls.length, before, "a secured unknown network asks for a password first");
            const field = findChild(view, "psk-Neighbour");
            verify(field && field.visible);
            compare(field.echoMode, TextInput.Password);
            field.forceActiveFocus();
            for (const c of "secret123") keyClick(c);
            mouseClick(findChild(view, "connect-Neighbour"));
            compare(controller.calls[controller.calls.length - 1], {op: "wifiConnect", ssid: "Neighbour", psk: "secret123"});
            compare(field.text, "");
        }
        function test_network_active_row_click_is_noop() {
            openNetwork();
            const before = controller.calls.length;
            mouseClick(findChild(view, "wifi-Home"));
            compare(controller.calls.length, before, "clicking the already-active network does nothing");
        }
        function test_network_enterprise_is_not_connectable() {
            openNetwork();
            const before = controller.calls.length;
            mouseClick(findChild(view, "wifi-Office"));
            compare(controller.calls.length, before);
            verify(findChild(view, "advanced-Office"));
        }
        function test_network_forget_only_known() {
            openNetwork();
            verify(findChild(view, "forget-Home"));
            verify(!findChild(view, "forget-Cafe"));
            const before = controller.calls.length;
            mouseClick(findChild(view, "forget-Home"));
            compare(controller.calls.length, before, "the first press only asks");
            compare(findChild(view, "forget-Home").text, "Confirm");
            // A live read rebuilds the rows; the question must survive it.
            controller.network = JSON.parse(JSON.stringify(controller.network)); renderFrame(view);
            compare(findChild(view, "forget-Home").text, "Confirm");
            mouseClick(findChild(view, "forget-Home"));
            compare(controller.calls[controller.calls.length - 1], {op: "wifiForget", ssid: "Home"});
        }
        function test_network_vpn_switch_and_proton_app() {
            openNetwork();
            verify(!findChild(view, "vpn-u-proton"), "Proton in app mode has no switch");
            mouseClick(findChild(view, "protonApp"));
            compare(controller.calls[controller.calls.length - 1], {action: "protonApp"});
            mouseClick(findChild(view, "vpn-u-work"));
            compare(controller.calls[controller.calls.length - 1], {op: "vpn", uuid: "u-work", active: true});
        }
        function test_network_down_and_search() {
            controller.network = {running: false}; controller.category = "network"; renderFrame(view);
            verify(findChild(view, "networkDown").visible);
            controller.query = "wi-fi"; renderFrame(view);
            verify(findChild(view, "toggle-network.wifi"), "search still finds the radio row");
        }
        function test_network_password_survives_live_rebuild() {
            openNetwork();
            mouseClick(findChild(view, "wifi-Neighbour"));
            const field = findChild(view, "psk-Neighbour");
            verify(field && field.visible);
            field.forceActiveFocus();
            for (const c of "secret123") keyClick(c);
            compare(field.text, "secret123");
            // A live read replaces controller.network wholesale (new arrays), which
            // used to recreate delegates and wipe a half-typed password.
            controller.network = networkFixture();
            renderFrame(view);
            const rebuilt = findChild(view, "psk-Neighbour");
            verify(rebuilt && rebuilt.visible, "the password row must still be expanded after a live rebuild");
            compare(rebuilt.text, "secret123");
        }
        function test_network_password_clears_on_collapse() {
            openNetwork();
            mouseClick(findChild(view, "wifi-Neighbour"));
            let field = findChild(view, "psk-Neighbour");
            field.forceActiveFocus();
            for (const c of "secret123") keyClick(c);
            compare(field.text, "secret123");
            // On the name line, as a user does: the middle of an expanded row is the password field,
            // and layouts settle on the next frame, as they do before any real click.
            renderFrame(view);
            mouseClick(findChild(view, "wifi-Neighbour"), 60, 18); // collapse
            renderFrame(view);
            verify(!field.visible);
            mouseClick(findChild(view, "wifi-Neighbour"), 60, 18); // reopen
            renderFrame(view);
            field = findChild(view, "psk-Neighbour");
            compare(field.text, "", "a typed password must not survive a collapse");
        }
        function test_network_click_on_disabled_connect_keeps_row_open() {
            openNetwork();
            mouseClick(findChild(view, "wifi-Neighbour"));
            const field = findChild(view, "psk-Neighbour");
            field.forceActiveFocus();
            for (const c of "abc") keyClick(c);
            const connect = findChild(view, "connect-Neighbour");
            verify(!connect.enabled, "three characters are not a valid WPA2 password");
            const before = controller.calls.length;
            mouseClick(connect);
            renderFrame(view);
            verify(field.visible, "a click on the disabled Connect button must not collapse the row");
            compare(field.text, "abc");
            compare(controller.calls.length, before);
        }
        function test_network_sae_connect_mirrors_the_byte_limit() {
            const data = networkFixture();
            data.wifi.networks.push({ssid: "Wpa3", signal: 50, bars: 2, security: "sae", known: false, active: false, activating: false});
            controller.network = data; controller.category = "network"; renderFrame(view);
            mouseClick(findChild(view, "wifi-Wpa3"));
            let text = "";
            for (let i = 0; i < 128; i++) text += "é";
            const field = findChild(view, "psk-Wpa3");
            field.forceActiveFocus();
            field.text = text; field.textEdited();
            verify(findChild(view, "connect-Wpa3").enabled, "128 two-byte characters are exactly 256 bytes");
            field.text = text + "é"; field.textEdited();
            verify(!findChild(view, "connect-Wpa3").enabled, "257 bytes is over the SAE limit");
        }
        function test_network_password_clears_on_category_change() {
            openNetwork();
            mouseClick(findChild(view, "wifi-Neighbour"));
            const field = findChild(view, "psk-Neighbour");
            field.forceActiveFocus();
            for (const c of "secret123") keyClick(c);
            compare(field.text, "secret123");
            controller.select("appearance"); renderFrame(view);
            openNetwork();
            mouseClick(findChild(view, "wifi-Neighbour"));
            const reopened = findChild(view, "psk-Neighbour");
            compare(reopened.text, "", "a typed password must not survive a category change");
        }
        function test_no_results_label_hidden_on_network_view() {
            openNetwork();
            const label = findChild(view, "noSettingsMatch");
            verify(label, "the empty-search label needs an objectName to be tested");
            verify(!label.visible, "the network view's only row is inView, but that must not show the empty-search label");
        }
        function test_no_results_label_shown_for_empty_search() {
            controller.query = "no-such-setting-exists"; renderFrame(view);
            const label = findChild(view, "noSettingsMatch");
            verify(label.visible);
            controller.query = "";
        }
        function test_network_row_keyboard_enter_activates() {
            openNetwork();
            const row = findChild(view, "wifi-Cafe");
            row.forceActiveFocus();
            keyClick(Qt.Key_Return);
            compare(controller.calls[controller.calls.length - 1], {op: "wifiConnect", ssid: "Cafe"});
        }
        function test_network_known_enterprise_is_activatable() {
            const fixture = networkFixture();
            fixture.wifi.networks = fixture.wifi.networks.map(n => n.ssid === "Office" ? Object.assign({}, n, {known: true}) : n);
            controller.network = fixture; controller.category = "network"; renderFrame(view);
            verify(!findChild(view, "advanced-Office"), "a known unsupported network shows no Advanced button");
            mouseClick(findChild(view, "wifi-Office"));
            compare(controller.calls[controller.calls.length - 1], {op: "wifiConnect", ssid: "Office"});
        }
        function test_page_title_follows_category_and_search() {
            controller.select("input"); renderFrame(view);
            compare(findChild(view,"pageTitle").text,"Input");
            controller.query = "blur"; renderFrame(view);
            compare(findChild(view,"pageTitle").text,"Search results");
            controller.query = ""; controller.select("appearance"); renderFrame(view);
        }
        function test_many_categories_stay_inside_the_panel() {
            const saved = controller.catalog;
            const categories = [];
            for (let index = 0; index < 20; ++index) categories.push({id:"c" + index,title:"Category " + index,description:""});
            controller.catalog = ({categories: categories, rows: saved.rows});
            wait(50);
            const panel = findChild(view,"settingsPanel");
            const list = findChild(view,"categoryList");
            const bottom = list.mapToItem(panel,0,list.height).y;
            verify(bottom <= panel.height, "the sidebar ends at " + bottom + " inside a " + panel.height + " px panel");
            const card = findChild(view,"accountCard");
            verify(list.mapToItem(view,0,list.height).y <= card.mapToItem(view,0,0).y);
            verify(card.mapToItem(panel,0,card.height).y <= panel.height);
            controller.catalog = saved;
            renderFrame(view);
        }
        function test_actions_menu_runs_maintenance() {
            mouseClick(findChild(view,"moreActions"));
            tryCompare(view.actionsMenu,"visible",true);
            mouseClick(menuItem("reloadHyprland"));
            compare(controller.calls[0], {action:"reload"});
            tryCompare(view.actionsMenu,"visible",false);
            mouseClick(findChild(view,"moreActions"));
            tryCompare(view.actionsMenu,"visible",true);
            mouseClick(menuItem("updateSystem"));
            compare(controller.calls[1], {action:"update"});
        }
        function test_actions_menu_works_from_the_keyboard() {
            // Arrive at ⋯ by keyboard, as Tab does: focus moves there fresh, with a keyboard reason.
            findChild(view,"settingsSearch").forceActiveFocus();
            findChild(view,"moreActions").forceActiveFocus(Qt.TabFocusReason);
            keyClick(Qt.Key_Space);
            tryCompare(view.actionsMenu,"visible",true);
            tryVerify(() => menuItem("reloadHyprland").activeFocus, 10000, "opening focuses the first entry");
            verify(menuItem("reloadHyprland").lit, "a keyboard opening shows where focus is");
            keyClick(Qt.Key_Down);
            verify(menuItem("restartWaybar").activeFocus);
            verify(menuItem("restartWaybar").lit, "arrows move the highlight");
            keyClick(Qt.Key_Return);
            compare(controller.calls[0], {action:"waybar"});
            tryCompare(view.actionsMenu,"visible",false);
            verify(findChild(view,"moreActions").activeFocus, "focus returns to the menu button");
            keyClick(Qt.Key_Return);
            tryCompare(view.actionsMenu,"visible",true);
            keyClick(Qt.Key_Escape);
            tryCompare(view.actionsMenu,"visible",false);
            compare(controller.closed,false,"Escape closes the menu, not the panel");
            // During a save Reload waits, so opening lands on the first entry that can run.
            controller.busy = true;
            findChild(view,"moreActions").forceActiveFocus(Qt.TabFocusReason);
            keyClick(Qt.Key_Space);
            tryCompare(view.actionsMenu,"visible",true);
            tryVerify(() => menuItem("restartWaybar").activeFocus, 10000, "the first enabled entry has focus");
            keyClick(Qt.Key_Down);
            verify(menuItem("updateSystem").activeFocus);
            keyClick(Qt.Key_Escape);
            tryCompare(view.actionsMenu,"visible",false);
            controller.busy = false;
        }
        function test_actions_menu_entries_have_icons() {
            compare(menuItem("reloadHyprland-icon").text.codePointAt(0), 0xf0450);
            compare(menuItem("updateSystem-icon").text.codePointAt(0), 0xf03d5);
        }
        function test_mouse_opening_highlights_nothing() {
            mouseClick(findChild(view,"moreActions"));
            tryCompare(view.actionsMenu,"visible",true);
            tryVerify(() => menuItem("reloadHyprland").activeFocus, 10000, "focus still lands inside for the arrows");
            verify(!menuItem("reloadHyprland").lit, "no entry is highlighted until hover");
            keyClick(Qt.Key_Escape);
            tryCompare(view.actionsMenu,"visible",false);
        }
        function test_close_button_closes() {
            mouseClick(findChild(view,"closeSettings"));
            compare(controller.closed,true);
        }
        function test_sections_render_in_declared_order_with_actions() {
            const saved = controller.catalog;
            const rows = saved.rows.map(row => row.category === "appearance"
                ? Object.assign({}, row, {section: row.kind === "toggle" ? "late" : "early"}) : row);
            controller.catalog = ({categories: [Object.assign({}, saved.categories[0], {sections: [
                {id:"early",title:"Early"}, {id:"late",title:"Late",actions:[{label:"Restart bar",action:"waybar"}]}]})].concat(saved.categories.slice(1)), rows: rows});
            wait(50);
            const early = findChild(view,"section-appearance/early"), late = findChild(view,"section-appearance/late");
            verify(early && late);
            verify(early.y < late.y, "declared order, not row order");
            findChild(view,"settingsScroll").contentItem.contentY = late.y; renderFrame(view);
            mouseClick(findChild(late,"sectionAction-waybar"));
            compare(controller.calls[controller.calls.length - 1], {action:"waybar"});
            controller.query = "blur"; renderFrame(view);
            const result = findChild(view,"section-appearance/late");
            verify(result.title.indexOf("Appearance › Late") === 0);
            controller.query = ""; controller.catalog = saved; renderFrame(view);
        }
        function test_sidebar_groups_open_a_gap() {
            const saved = controller.catalog;
            controller.catalog = ({categories: [
                {id:"appearance",title:"Appearance",group:"look"}, {id:"input",title:"Input",group:"look"},
                {id:"monitors",title:"Displays",group:"hardware"}], rows: saved.rows});
            wait(50);
            const a = findChild(view,"nav-appearance"), b = findChild(view,"nav-input"), c = findChild(view,"nav-monitors");
            const step = b.mapToItem(view,0,0).y - a.mapToItem(view,0,0).y;
            compare(c.mapToItem(view,0,0).y - b.mapToItem(view,0,0).y, step + 10);
            controller.catalog = saved; renderFrame(view);
        }
    }
}
