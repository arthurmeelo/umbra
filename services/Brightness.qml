pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property real value: 0
    signal changedByUser

    function set(v) {
        value = Math.max(0.01, Math.min(1, v));
        Quickshell.execDetached(["brightnessctl", "-q", "s", Math.round(value * 100) + "%"]);
        changedByUser();
    }

    Process {
        running: true
        command: ["brightnessctl", "-m", "-c", "backlight"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",");
                if (f.length >= 5) {
                    root.value = Number(f[2]) / Number(f[4]);
                    root.available = true;
                }
            }
        }
    }

    IpcHandler {
        target: "brightness"
        function increment(): void {
            root.set(root.value + 0.05);
        }
        function decrement(): void {
            root.set(root.value - 0.05);
        }
    }
}
