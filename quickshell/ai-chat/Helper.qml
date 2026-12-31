import Quickshell.Io

// One run of scripts/ai-chat/chat.mjs. ask() sends one line of JSON on stdin,
// never argv: it may hold what you typed. Each line of the answer is a reply;
// `ended` follows the last one. A second ask() while one runs waits its turn,
// and only the newest waiting one is kept.
Process {
    id: helper
    required property string script
    property string task: ""
    property string request: ""
    property var waiting: null
    signal reply(var data)
    signal ended(int code)

    function ask(name, args) {
        if (running) { waiting = [name, args]; return; }
        task = name;
        request = JSON.stringify(args || {});
        command = ["node", script, name];
        running = true;
    }
    stdinEnabled: true
    onStarted: { write(request + "\n"); request = ""; }
    stdout: SplitParser {
        onRead: line => {
            let data = null;
            try { data = JSON.parse(line); } catch (error) { return; }
            helper.reply(data);
        }
    }
    onExited: code => {
        ended(code);
        const next = waiting;
        waiting = null;
        if (next) Qt.callLater(() => helper.ask(next[0], next[1]));
    }
}
