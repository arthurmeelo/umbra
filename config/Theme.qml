import QtQuick
import Quickshell
import Quickshell.Io
pragma Singleton

Singleton {
    id: root

    readonly property color base: "#0e0f11"
    readonly property color mantle: "#141518"
    readonly property color surface: "#1b1d21"
    readonly property color raised: "#24272c"
    readonly property color line: "#2e3137"
    readonly property color text: "#e8e2d6"
    readonly property color subtext: "#a39d92"
    readonly property color muted: "#6b675f"
    property color accent: "#d9a066"
    property bool blur: true
    property real windowOpacity: 0.88
    readonly property color accentInk: 0.2126 * accent.r + 0.7152 * accent.g + 0.0722 * accent.b > 0.45 ? Qt.darker(accent, 8.3) : "#f6ece4"
    readonly property var presets: ["#d9a066", "#e07a5f", "#d58ba6", "#a99bdc", "#7fa7d9", "#6fbfb3", "#a8c46a", "#d4cfc4"]
    readonly property color red: "#d27a6e"
    readonly property color yellow: "#d9b56a"
    readonly property color green: "#9db58a"
    readonly property string font: "Space Grotesk"
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string icons: "Material Symbols Rounded"
    readonly property int textXs: 11
    readonly property int textSm: 12
    readonly property int textMd: 13
    readonly property int textLg: 15
    readonly property int frameRadius: 16
    readonly property int radius: 16
    readonly property int radiusSm: 10
    readonly property int fast: 140
    readonly property int normal: 240
    readonly property int slow: 420

    function setTheme(accentHex, blurOn, opacity) {
        Quickshell.execDetached(["python3", "-I", Quickshell.shellDir + "/scripts/theme.py", "--accent", accentHex, "--blur", blurOn ? "on" : "off", "--opacity", (opacity ?? windowOpacity).toFixed(2)]);
    }

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/umbra/theme.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const t = JSON.parse(text());
                if (/^#[0-9a-f]{6}$/i.test(t.accent))
                    root.accent = t.accent;

                root.blur = t.blur !== false;
                if (t.opacity >= 0.5 && t.opacity <= 1)
                    root.windowOpacity = t.opacity;
            } catch (e) {
            }
        }
    }

}
