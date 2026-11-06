pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string bin: Quickshell.shellDir + "/bridge/wa/umbra-wa"
    property string state: "offline"
    property string qr: ""
    property var chats: []
    property string current: ""
    property var messages: []
    property string error: ""
    readonly property var currentChat: chats.find(c => c.jid === current) ?? null
    readonly property int unread: chats.reduce((n, c) => n + (c.unread > 0 ? 1 : 0), 0)

    function request(obj) {
        if (socket.connected) {
            socket.write(JSON.stringify(obj) + "\n");
            socket.flush();
        }
    }
    function open(jid) {
        current = jid;
        messages = [];
        request({
            t: "open",
            jid: jid
        });
    }
    function close() {
        current = "";
        messages = [];
    }
    function send(text) {
        if (current && text.trim())
            request({
                t: "send",
                jid: current,
                text: text
            });
    }
    function logout() {
        request({
            t: "logout"
        });
    }

    function handle(line) {
        let ev;
        try {
            ev = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (ev.t === "state") {
            state = ev.state;
            qr = ev.qr ? `file://${ev.qr}?${ev.nonce}` : "";
        } else if (ev.t === "chats")
            chats = ev.chats;
        else if (ev.t === "messages" && ev.jid === current)
            messages = ev.messages;
        else if (ev.t === "message" && ev.jid === current) {
            if (!messages.some(m => m.id === ev.message.id))
                messages = [...messages, ev.message];
            if (!ev.message.fromMe)
                request({
                    t: "open",
                    jid: current
                });
        } else if (ev.t === "error")
            error = ev.error;
    }

    Process {
        id: bridge
        running: true
        command: [root.bin]
        onExited: restart.start()
    }
    Timer {
        id: restart
        interval: 5000
        onTriggered: bridge.running = true
    }

    Socket {
        id: socket
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/umbra-wa.sock"
        connected: true
        parser: SplitParser {
            onRead: line => root.handle(line)
        }
        onConnectedChanged: if (!connected)
            root.state = "offline"
    }
    Timer {
        id: reconnect
        interval: 1500
        repeat: true
        running: !socket.connected
        onTriggered: socket.connected = true
    }
}
