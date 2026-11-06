pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool watching: false
    property bool available: true
    property string error: ""
    property bool loaded: false
    property var user: null
    property int total: 0
    property int streak: 0
    property var weeks: []
    property var repos: []
    property var runs: []
    property var prs: []
    property var reviews: []
    property var issues: []
    property var notifications: []
    property var seen: null
    readonly property int unread: notifications.filter(n => n.unread).length
    readonly property int failing: runs.filter(r => /failure|timed_out/.test(r.conclusion)).length
    readonly property int attention: unread + reviews.length
    readonly property string script: Quickshell.shellDir + "/scripts/github.py"

    function openUrl(url) {
        Quickshell.execDetached(["xdg-open", url]);
    }
    function openNotification(n) {
        openUrl(n.url);
        markRead(n);
    }
    function markRead(n) {
        notifications = notifications.map(x => x.id === n.id ? Object.assign({}, x, {
                unread: false
            }) : x);
        Quickshell.execDetached(["gh", "api", "-X", "PATCH", `notifications/threads/${n.id}`]);
    }
    function markAllRead() {
        notifications = notifications.map(x => Object.assign({}, x, {
                unread: false
            }));
        Quickshell.execDetached(["gh", "api", "-X", "PUT", "notifications", "-F", "read=true"]);
    }
    function rerun(r) {
        Quickshell.execDetached(["sh", "-c", 'gh run rerun "$1" --failed -R "$2" || gh run rerun "$1" -R "$2"', "sh", String(r.id), r.repo]);
        refresh.restart();
    }
    function refreshNow() {
        full.running = true;
        notifs.running = true;
    }

    function parse(text) {
        let d;
        try {
            d = JSON.parse(text);
        } catch (e) {
            return null;
        }
        available = d.error !== "missing";
        error = d.error && d.error !== "missing" ? d.error : "";
        return d.error ? null : d;
    }

    function notify(list) {
        const fresh = list.filter(n => n.unread && seen && !seen[n.id + n.time]);
        const next = {};
        for (const n of list)
            next[n.id + n.time] = true;
        seen = next;
        if (Ui.dnd)
            return;
        for (const n of fresh.slice(0, 3))
            Quickshell.execDetached(["sh", "-c", 'a=$(notify-send -a GitHub -i github -A default=Abrir -- "$1" "$2"); [ "$a" = default ] && xdg-open "$3"', "sh", n.repo, n.title, n.url]);
    }

    Timer {
        id: refresh
        interval: 8000
        onTriggered: full.running = true
    }
    Timer {
        running: root.watching
        repeat: true
        triggeredOnStart: true
        interval: 90000
        onTriggered: full.running = true
    }
    Timer {
        running: true
        repeat: true
        triggeredOnStart: true
        interval: root.watching ? 60000 : 180000
        onTriggered: notifs.running = true
    }

    Process {
        id: full
        command: ["python3", "-I", root.script]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text);
                if (!d)
                    return;
                root.user = d.user;
                root.total = d.total;
                root.streak = d.streak;
                root.weeks = d.weeks;
                root.repos = d.repos;
                root.runs = d.runs;
                root.prs = d.prs;
                root.reviews = d.reviews;
                root.issues = d.issues;
                root.loaded = true;
            }
        }
    }
    Process {
        id: notifs
        command: ["python3", "-I", root.script, "notifications"]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text);
                if (!d)
                    return;
                root.notify(d.notifications);
                root.notifications = d.notifications;
            }
        }
    }
}
