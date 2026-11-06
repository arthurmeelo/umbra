pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool watching: false
    property real cpu: 0
    property real ram: 0
    property string ramText: ""
    property real disk: 0
    property string diskText: ""
    property var procs: []
    property var ports: []
    property var repos: []
    property bool ghAvailable: true
    property string ghError: ""
    property var prs: []
    property var reviews: []
    property var lastCpu: null

    function gib(bytes) {
        return (bytes / 1073741824).toFixed(1) + "G";
    }
    function kill(pid) {
        Quickshell.execDetached(["kill", String(pid)]);
        refresh.restart();
    }
    function openUrl(url) {
        Quickshell.execDetached(["xdg-open", url]);
    }
    function editor(path) {
        Quickshell.execDetached(["code", path]);
    }
    function terminal(path) {
        Quickshell.execDetached(["kitty", "--directory", path]);
    }

    function parseStat(text) {
        const lines = text.split("\n");
        const t = lines[0].trim().split(/\s+/).slice(1).map(Number);
        const idle = t[3] + t[4], total = t.reduce((a, b) => a + b, 0);
        if (lastCpu && total > lastCpu.total)
            cpu = 1 - (idle - lastCpu.idle) / (total - lastCpu.total);
        lastCpu = {
            idle,
            total
        };
        const mem = {};
        for (const l of lines) {
            const m = l.match(/^(MemTotal|MemAvailable):\s+(\d+)/);
            if (m)
                mem[m[1]] = Number(m[2]) * 1024;
        }
        ram = 1 - mem.MemAvailable / mem.MemTotal;
        ramText = `${gib(mem.MemTotal - mem.MemAvailable)} / ${gib(mem.MemTotal)}`;
        const df = lines.find(l => l.startsWith("DF ")).split(/\s+/);
        disk = Number(df[2]) / Number(df[1]);
        diskText = `${gib(Number(df[2]))} / ${gib(Number(df[1]))}`;
        procs = lines.filter(l => l.startsWith("P ")).map(l => {
            const [, pid, cpu, rss, ...name] = l.trim().split(/\s+/);
            return {
                pid: Number(pid),
                cpu: Number(cpu),
                mem: gib(Number(rss) * 1024),
                name: name.join(" ")
            };
        });
    }

    function parsePorts(text) {
        const seen = {};
        for (const l of text.split("\n")) {
            const m = l.match(/\s(\S+):(\d+)\s+\S+\s+users:\(\("([^"]+)",pid=(\d+)/);
            if (!m || seen[m[2]])
                continue;
            seen[m[2]] = {
                port: Number(m[2]),
                local: /^(127\.|\[::1\])/.test(m[1]),
                name: m[3],
                pid: Number(m[4])
            };
        }
        ports = Object.values(seen).sort((a, b) => a.port - b.port);
    }

    function parseRepos(text) {
        repos = text.split("\n").filter(l => l).map(l => {
            const [path, branch, dirty, ahead, time] = l.split("\t");
            return {
                path,
                name: path.split("/").pop(),
                branch: branch || "HEAD",
                dirty: Number(dirty),
                ahead: ahead === "-" ? -1 : Number(ahead),
                time: Number(time) || 0
            };
        }).sort((a, b) => b.time - a.time);
    }

    function parseGh(text) {
        let data;
        try {
            data = JSON.parse(text).data;
        } catch (e) {
            ghError = "Não deu para ler o GitHub";
            return;
        }
        ghError = "";
        const pr = n => ({
                repo: n.repository.nameWithOwner,
                number: n.number,
                title: n.title,
                url: n.url,
                draft: n.isDraft,
                checks: n.commits?.nodes?.[0]?.commit?.statusCheckRollup?.state ?? ""
            });
        prs = data.viewer.pullRequests.nodes.map(pr);
        reviews = data.search.nodes.filter(n => n.url).map(pr);
    }

    Timer {
        id: refresh
        interval: 600
        onTriggered: portsProc.running = true
    }
    Timer {
        running: root.watching
        repeat: true
        triggeredOnStart: true
        interval: 2500
        onTriggered: {
            statProc.running = true;
            portsProc.running = true;
        }
    }
    Timer {
        running: root.watching
        repeat: true
        triggeredOnStart: true
        interval: 30000
        onTriggered: gitProc.running = true
    }
    Timer {
        running: root.watching
        repeat: true
        triggeredOnStart: true
        interval: 120000
        onTriggered: ghProc.running = true
    }

    Process {
        id: statProc
        command: ["sh", "-c", "cat /proc/stat /proc/meminfo; df -B1 --output=size,used / | tail -1 | sed 's/^/DF /'; ps -eo pid=,%cpu=,rss=,comm= --sort=-%cpu | head -6 | sed 's/^ */P /'"]
        stdout: StdioCollector {
            onStreamFinished: root.parseStat(text)
        }
    }
    Process {
        id: portsProc
        command: ["ss", "-ltnpH"]
        stdout: StdioCollector {
            onStreamFinished: root.parsePorts(text)
        }
    }
    Process {
        id: gitProc
        command: ["sh", "-c", 'find "$HOME/Projects" -maxdepth 3 -name .git -prune -print0 | while IFS= read -r -d "" g; do d=${g%/.git}; printf "%s\\t%s\\t%s\\t%s\\t%s\\n" "$d" "$(git -C "$d" branch --show-current)" "$(git -C "$d" status --porcelain 2>/dev/null | wc -l)" "$(git -C "$d" rev-list --count "@{u}..HEAD" 2>/dev/null || echo -)" "$(git -C "$d" log -1 --format=%ct 2>/dev/null)"; done']
        stdout: StdioCollector {
            onStreamFinished: root.parseRepos(text)
        }
    }
    Process {
        id: ghProc
        readonly property string fields: "... on PullRequest { number title url isDraft repository { nameWithOwner } commits(last: 1) { nodes { commit { statusCheckRollup { state } } } } }"
        command: ["sh", "-c", 'command -v gh >/dev/null || exit 127; exec gh "$@"', "sh", "api", "graphql", "-f", `query={ viewer { pullRequests(states: OPEN, first: 15, orderBy: {field: UPDATED_AT, direction: DESC}) { nodes { ${fields} } } } search(type: ISSUE, query: "is:pr is:open review-requested:@me", first: 15) { nodes { ${fields} } } }`]
        onExited: code => {
            root.ghAvailable = code !== 127;
            if (code === 127)
                return;
            else if (code !== 0)
                root.ghError = "Rode gh auth login no terminal";
        }
        stdout: StdioCollector {
            onStreamFinished: if (text)
                root.parseGh(text)
        }
    }
}
