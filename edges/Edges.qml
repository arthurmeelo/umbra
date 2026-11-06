import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.config
import qs.services

Scope {
    id: root

    required property var modelData

    readonly property UPowerDevice battery: UPower.displayDevice
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging
    readonly property bool lowBattery: (battery?.percentage ?? 1) <= 0.2 && !charging
    readonly property bool midBattery: (battery?.percentage ?? 1) <= 0.4 && !charging

    property string level: "volume"
    property bool levelActive: false
    property bool ready: false

    function poke(kind) {
        if (!ready)
            return;
        level = kind;
        levelActive = true;
        settle.restart();
    }

    Timer {
        running: true
        interval: 1500
        onTriggered: root.ready = true
    }
    Timer {
        id: settle
        interval: 1600
        onTriggered: {
            root.levelActive = false;
            root.level = "volume";
        }
    }
    Connections {
        target: Audio
        function onVolumeChanged() {
            root.poke("volume");
        }
        function onMutedChanged() {
            root.poke("volume");
        }
    }
    Connections {
        target: Brightness
        function onChangedByUser() {
            root.poke("brightness");
        }
    }

    TopEdge {
        modelData: root.modelData
    }
    BottomEdge {
        modelData: root.modelData
        player: Media.player
    }

    SideEdge {
        modelData: root.modelData
        visible: root.battery?.isLaptopBattery ?? false
        value: root.battery?.percentage ?? 0
        lightColor: root.lowBattery ? Theme.red : root.midBattery ? Theme.yellow : root.charging ? Theme.green : Theme.accent
        strength: root.lowBattery ? 0.9 : root.midBattery ? 0.65 : 0.45
        breathing: root.charging || root.lowBattery
        tag: Math.round((root.battery?.percentage ?? 0) * 100) + "%" + (root.charging ? " ↑" : "")
        tagShown: Ui.hudShown
    }

    SideEdge {
        readonly property bool vol: root.level === "volume"
        modelData: root.modelData
        rightSide: true
        value: vol ? Audio.volume : Brightness.value
        lightColor: vol ? (Audio.muted ? Theme.muted : Theme.accent) : Theme.text
        strength: root.levelActive ? 1 : 0.32
        tag: vol ? (Audio.muted ? "mudo" : Math.round(Audio.volume * 100)) : "☀ " + Math.round(Brightness.value * 100)
        tagShown: Ui.hudShown || (root.levelActive && Ui.focusedScreen === root.modelData)
    }

    Hud {
        modelData: root.modelData
    }
    ClickCatcher {
        modelData: root.modelData
    }
    Panel {
        modelData: root.modelData
    }
    DevPanel {
        modelData: root.modelData
    }
}
