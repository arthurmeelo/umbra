pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool watching: false
    property bool available: true
    property var containers: []
    readonly property int running: containers.filter(c => c.state === "running").length
    readonly property var projects: [...new Set(containers.map(c => c.project))]

    function act(verb, c) {
        Quickshell.execDetached(["docker", verb, c.id]);
        refresh.restart();
    }
    function logs(c) {
        Quickshell.execDetached(["sh", "-c", 'unset $(env | grep -o "^CLAUDE[A-Z_]*"); exec kitty "$@"', "sh", "--title", "logs · " + c.name, "docker", "logs", "-f", "--tail", "200", c.id]);
    }
    function shell(c) {
        Quickshell.execDetached(["sh", "-c", 'unset $(env | grep -o "^CLAUDE[A-Z_]*"); exec kitty "$@"', "sh", "--title", c.name, "sh", "-c", `docker exec -it ${c.id} bash 2>/dev/null || docker exec -it ${c.id} sh`]);
    }

    Timer {
        id: refresh
        interval: 600
        onTriggered: ps.running = true
    }
    Timer {
        running: root.watching
        repeat: true
        triggeredOnStart: true
        interval: 3000
        onTriggered: ps.running = true
    }

    Process {
        id: ps
        command: ["docker", "ps", "-a", "--format", "{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.State}}\t{{.Status}}\t{{.Ports}}\t{{.Label \"com.docker.compose.project\"}}"]
        onExited: code => root.available = code === 0
        stdout: StdioCollector {
            onStreamFinished: root.containers = text.split("\n").filter(l => l).map(l => {
                    const [id, name, image, state, status, ports, project] = l.split("\t");
                    return {
                        id,
                        name,
                        image,
                        state,
                        status,
                        project: project || "avulsos",
                        ports: [...new Set(((ports ?? "").match(/:(\d+)->/g) ?? []).map(p => p.slice(1, -2)))].join(" ")
                    };
                }).sort((a, b) => a.project.localeCompare(b.project) || (b.state === "running") - (a.state === "running") || a.name.localeCompare(b.name))
        }
    }
}
