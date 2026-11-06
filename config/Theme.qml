pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property color base: "#0e0f11"
    readonly property color mantle: "#141518"
    readonly property color surface: "#1b1d21"
    readonly property color raised: "#24272c"
    readonly property color line: "#2e3137"

    readonly property color text: "#e8e2d6"
    readonly property color subtext: "#a39d92"
    readonly property color muted: "#6b675f"

    readonly property color accent: "#d9a066"
    readonly property color accentInk: "#1a130c"
    readonly property color red: "#d27a6e"
    readonly property color green: "#9db58a"

    readonly property real glass: 0.84

    readonly property string font: "Space Grotesk"
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string icons: "Material Symbols Rounded"

    readonly property int textXs: 11
    readonly property int textSm: 12
    readonly property int textMd: 13
    readonly property int textLg: 15

    readonly property int barHeight: 34
    readonly property int frameRadius: 16
    readonly property int radius: 16
    readonly property int radiusSm: 10
    readonly property int gap: 10

    readonly property int fast: 140
    readonly property int normal: 240
    readonly property int slow: 420

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
}
