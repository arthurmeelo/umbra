pragma Singleton
import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string dir: Quickshell.shellDir + "/bridge/ig"
    property string state: "offline"
    property string reason: ""
    property string user: ""
    property int pausedUntil: 0
    property var threads: []
    property string current: ""
    property var messages: []
    property string error: ""
    property string playing: ""
    readonly property var currentThread: threads.find(t => t.id === current) ?? null
    readonly property int unread: threads.filter(t => t.unread && !t.muted).length
    readonly property bool viewing: Ui.panelScreen !== "" && Ui.panelTab === "instagram"
    readonly property bool audioPaused: player.playbackState !== MediaPlayer.PlayingState
    readonly property real playPosition: player.duration > 0 ? player.position / player.duration : 0

    function request(obj) {
        if (socket.connected) {
            socket.write(JSON.stringify(obj) + "\n");
            socket.flush();
        }
    }
    function login(user, password) {
        error = "";
        reason = "";
        state = "connecting";
        request({
            t: "login",
            user: user,
            password: password
        });
    }
    function sendCode(code) {
        state = "connecting";
        request({
            t: "code",
            code: code
        });
    }
    function logout() {
        request({
            t: "logout"
        });
    }
    function open(id) {
        if (current !== id)
            messages = [];
        current = id;
        request({
            t: "open",
            thread: id
        });
    }
    function close() {
        current = "";
        messages = [];
        request({
            t: "close"
        });
    }
    function send(text) {
        if (current && text.trim())
            request({
                t: "send",
                thread: current,
                text: text
            });
    }
    function toggleAudio(m) {
        if (playing === m.id) {
            if (audioPaused)
                player.play();
            else
                player.pause();
            return;
        }
        playing = m.id;
        player.source = m.url;
        player.play();
    }

    onViewingChanged: if (current)
        request(viewing ? {
            t: "open",
            thread: current
        } : {
            t: "close"
        })

    function notify(ev) {
        const m = ev.message;
        const label = ({
                image: "📷 Foto",
                video: "🎥 Vídeo",
                audio: "🎤 Áudio",
                share: "🔗 Publicação"
            })[m.kind];
        const text = [label, m.text].filter(s => s).join(" · ");
        const summary = ev.group && m.sender ? `${m.sender} · ${ev.name}` : ev.name;
        Quickshell.execDetached(["sh", "-c", 'a=$(notify-send -a Instagram -i instagram -A default=Responder -- "$1" "$2"); [ "$a" = default ] && qs -c umbra ipc call instagram open "$3"', "sh", summary, text, ev.thread]);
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
            reason = ev.reason ?? "";
            user = ev.user ?? user;
            pausedUntil = ev.paused ?? 0;
        } else if (ev.t === "threads")
            threads = ev.threads;
        else if (ev.t === "messages" && ev.thread === current)
            messages = ev.messages;
        else if (ev.t === "message") {
            const here = ev.thread === current && viewing;
            if (!ev.muted && !here && !Ui.dnd)
                notify(ev);
        } else if (ev.t === "error")
            error = ev.error;
    }

    MediaPlayer {
        id: player
        audioOutput: AudioOutput {}
        onPlaybackStateChanged: if (playbackState === MediaPlayer.StoppedState)
            root.playing = ""
    }

    IpcHandler {
        target: "instagram"
        function open(thread: string): void {
            Ui.panelTab = "instagram";
            Ui.openPanel(Ui.focusedScreen?.name ?? "", true);
            if (thread)
                root.open(thread);
        }
    }

    Process {
        id: bridge
        running: true
        command: [root.dir + "/.venv/bin/python", "-I", root.dir + "/bridge.py"]
        onExited: restart.start()
    }
    Timer {
        id: restart
        interval: 10000
        onTriggered: bridge.running = true
    }

    Socket {
        id: socket
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/umbra-ig.sock"
        connected: true
        parser: SplitParser {
            onRead: line => root.handle(line)
        }
        onConnectedChanged: if (!connected)
            root.state = "offline"
    }
    Timer {
        interval: 1500
        repeat: true
        running: !socket.connected
        onTriggered: socket.connected = true
    }
}
