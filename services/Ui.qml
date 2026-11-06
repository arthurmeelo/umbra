pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    property bool barVisible: true
    property bool powerMenuOpen: false
    property bool dnd: false
    property bool nightLight: false
    property string controlCenterScreen: ""

    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]

    function toggleControlCenter(screenName) {
        const target = screenName ?? focusedScreen?.name ?? "";
        controlCenterScreen = controlCenterScreen === target ? "" : target;
    }

    function run(cmd) {
        Quickshell.execDetached(["sh", "-c", cmd]);
    }

    Process {
        running: root.nightLight
        command: ["sh", "-c", "pkill -x hyprsunset; exec hyprsunset -t 4000"]
    }
}
