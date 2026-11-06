pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    property bool powerMenuOpen: false
    signal searchRequested
    property string panelTab: "notifs"
    property bool dnd: false
    property bool nightLight: false
    property string panelScreen: ""
    property bool panelPinned: false
    property string devScreen: ""
    property bool devPinned: false
    property string devTab: "docker"
    property bool superHeld: false
    property bool hudShown: false
    property bool hudSeen: false

    readonly property var fullscreenScreens: Hyprland.monitors.values.filter(m => m.activeWorkspace?.hasFullscreen && m.activeWorkspace.toplevels.values.some(t => t.lastIpcObject?.fullscreen === 2)).map(m => m.name)
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]

    function openPanel(screenName, pinned) {
        closeDev();
        panelPinned = pinned;
        panelScreen = screenName;
    }
    function closePanel() {
        panelScreen = "";
        panelPinned = false;
    }
    function togglePanel() {
        if (panelScreen === focusedScreen?.name && panelPinned)
            closePanel();
        else
            openPanel(focusedScreen?.name ?? "", true);
    }

    function openDev(screenName, pinned) {
        closePanel();
        devPinned = pinned;
        devScreen = screenName;
    }
    function closeDev() {
        devScreen = "";
        devPinned = false;
    }
    function toggleDev() {
        if (devScreen === focusedScreen?.name && devPinned)
            closeDev();
        else
            openDev(focusedScreen?.name ?? "", true);
    }

    function toggleSearch() {
        if (panelScreen === focusedScreen?.name)
            return closePanel();
        openPanel(focusedScreen?.name ?? "", true);
        searchRequested();
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["fullscreen", "workspacev2", "focusedmonv2", "closewindow"].includes(event.name))
                Hyprland.refreshToplevels();
        }
    }

    function run(cmd) {
        Quickshell.execDetached(["sh", "-c", cmd]);
    }

    onSuperHeldChanged: {
        hudDelay.stop();
        if (superHeld) {
            hudSeen = false;
            hudDelay.start();
        }
        else
            hudShown = false;
    }

    Timer {
        id: hudDelay
        interval: 320
        onTriggered: {
            root.hudShown = root.superHeld;
            root.hudSeen = root.hudSeen || root.hudShown;
        }
    }

    Process {
        running: root.nightLight
        command: ["sh", "-c", "pkill -x hyprsunset; exec hyprsunset -t 4000"]
    }
}
