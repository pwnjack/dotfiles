import QtQuick
import QtTest
import ".."
import "../model.mjs" as Model

Item {
    id: host
    width: 400
    height: 120
    QtObject {
        id: fake
        property color background: "#05090c"
        property color surface: "#05090c"
        property color foreground: "#cfddde"
        property color accent: "#6097a1"
        property real uiScale: 1
        property var face: Model.face("", { output: null, input: null })
    }
    Pill { id: pill; controller: fake }
    TestCase {
        name: "Volume"
        when: windowShown
        function part(name) { return findChild(pill, name); }
        function say(percent, muted) { fake.face = Model.face("output", { output: { id: 1, percent, muted }, input: null }); }
        function cleanup() { fake.uiScale = 1; }

        function test_the_level_is_drawn() {
            say(50, false);
            tryCompare(part("level"), "width", part("track").width / 2);
            compare(part("words").text, "50 %");
            compare(pill.Accessible.name, "Volume 50 %");
        }
        function test_the_track_stays_put_data() { return [{ tag: "1080p", scale: 1 }, { tag: "4K", scale: 2 }, { tag: "small", scale: 0.8 }]; }
        function test_the_track_stays_put(data) {
            fake.uiScale = data.scale;
            say(5, false);
            const width = part("track").width;
            for (const [percent, muted] of [[100, false], [130, false], [40, true]]) {
                say(percent, muted);
                compare(part("track").width, width);
                verify(part("words").implicitWidth <= part("words").width, part("words").text);
            }
            verify(width > pill.width / 3);
        }
        function test_the_microphone_has_words_and_no_track() {
            fake.face = Model.face("input", { output: null, input: { id: 2, muted: true } });
            verify(!part("track").visible);
            compare(part("words").text, "Microphone off");
            // The row lays itself out a moment later.
            tryVerify(() => pill.width >= part("words").implicitWidth + 24 + 14 + 44);
            tryVerify(() => pill.width < 300, 10000, String(pill.width));
        }
    }
}
