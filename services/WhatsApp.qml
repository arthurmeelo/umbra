pragma Singleton
import QtQuick
import QtMultimedia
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
    property int limit: 60
    property bool loadingOlder: false
    property var media: ({})
    property var avatars: ({})
    property var stickers: []
    readonly property int archivedCount: chats.filter(c => c.archived).length
    property string error: ""
    property string playing: ""
    property string pendingPlay: ""
    readonly property real playPosition: player.duration > 0 ? player.position / player.duration : 0
    readonly property var currentChat: chats.find(c => c.jid === current) ?? null
    readonly property int unread: chats.reduce((n, c) => n + (c.unread > 0 && !c.muted && !c.archived ? 1 : 0), 0)
    readonly property bool viewing: Ui.panelScreen !== "" && Ui.panelTab === "whatsapp"

    function request(obj) {
        if (socket.connected) {
            socket.write(JSON.stringify(obj) + "\n");
            socket.flush();
        }
    }
    function open(jid) {
        if (current !== jid) {
            messages = [];
            limit = 60;
        }
        current = jid;
        request({
            t: "open",
            jid: jid,
            limit: limit,
            read: true
        });
    }
    function loadOlder() {
        if (!current || loadingOlder)
            return;
        loadingOlder = true;
        limit += 60;
        request({
            t: "open",
            jid: current,
            limit: limit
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
    function relink() {
        request({
            t: "relink"
        });
    }
    function pathOf(m) {
        return media[m.id] || m.path || "";
    }
    function fetch(m, jid) {
        if (!pathOf(m) && media[m.id] !== "")
            request({
                t: "media",
                jid: jid ?? current,
                id: m.id
            });
    }
    function avatar(jid) {
        if (avatars[jid] === undefined) {
            avatars[jid] = "";
            request({
                t: "avatar",
                jid: jid
            });
        }
        return avatars[jid] ? "file://" + avatars[jid] : "";
    }
    function loadStickers() {
        request({
            t: "stickers"
        });
    }
    function sendSticker(st) {
        if (current)
            request({
                t: "sendSticker",
                jid: current,
                src: st.chat,
                id: st.id
            });
    }
    function openMedia(m) {
        const p = pathOf(m);
        if (p)
            Qt.openUrlExternally("file://" + p);
        else {
            pendingOpen = m.id;
            fetch(m);
        }
    }
    property string pendingOpen: ""
    function toggleAudio(m) {
        if (playing === m.id) {
            if (player.playbackState === MediaPlayer.PlayingState)
                player.pause();
            else
                player.play();
            return;
        }
        const p = pathOf(m);
        if (!p) {
            pendingPlay = m.id;
            fetch(m);
            return;
        }
        playing = m.id;
        player.source = "file://" + p;
        player.play();
    }
    readonly property bool audioPaused: player.playbackState !== MediaPlayer.PlayingState

    function notify(ev) {
        const m = ev.message;
        const label = ({
                image: "📷 Foto",
                video: "🎥 Vídeo",
                audio: "🎤 Áudio",
                sticker: "Figurinha",
                document: "📄 " + (m.file || "Arquivo")
            })[m.kind];
        const text = [label, m.text].filter(s => s).join(" · ");
        const summary = ev.group && m.sender ? `${m.sender} · ${ev.name}` : ev.name;
        Quickshell.execDetached(["sh", "-c", 'a=$(notify-send -a WhatsApp -i "$1" -A default=Responder -- "$2" "$3"); [ "$a" = default ] && qs -c umbra ipc call whatsapp open "$4"', "sh", m.thumb || avatars[ev.jid] || "com.ktechpit.whatsie", summary, text, ev.jid]);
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
        else if (ev.t === "messages" && ev.jid === current) {
            messages = ev.messages;
            loadingOlder = false;
        } else if (ev.t === "updated" && ev.jids.includes(current))
            request({
                t: "open",
                jid: current,
                limit: limit
            });
        else if (ev.t === "message") {
            const m = ev.message;
            const here = ev.jid === current && viewing;
            if (ev.jid === current && !messages.some(x => x.id === m.id)) {
                messages = [...messages, m];
                if (here && !m.fromMe)
                    request({
                        t: "open",
                        jid: current,
                        limit: limit,
                        read: true
                    });
            }
            const archived = chats.find(c => c.jid === ev.jid)?.archived ?? false;
            if (!m.fromMe && !ev.muted && !archived && !here && !Ui.dnd && Date.now() / 1000 - m.time < 120)
                notify(ev);
        } else if (ev.t === "media") {
            media = Object.assign({}, media, {
                [ev.id]: ev.path || ""
            });
            if (ev.path && pendingPlay === ev.id) {
                pendingPlay = "";
                playing = ev.id;
                player.source = "file://" + ev.path;
                player.play();
            }
            if (ev.path && pendingOpen === ev.id) {
                pendingOpen = "";
                Qt.openUrlExternally("file://" + ev.path);
            }
        } else if (ev.t === "avatar") {
            if (ev.path)
                avatars = Object.assign({}, avatars, {
                    [ev.jid]: ev.path
                });
        } else if (ev.t === "stickers") {
            stickers = ev.stickers;
            for (const st of stickers)
                if (!st.path)
                    fetch(st, st.chat);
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
        target: "whatsapp"
        function open(jid: string): void {
            Ui.panelTab = "whatsapp";
            Ui.openPanel(Ui.focusedScreen?.name ?? "", true);
            root.open(jid);
        }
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
        interval: 1500
        repeat: true
        running: !socket.connected
        onTriggered: socket.connected = true
    }
}
