import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

PanelWindow {
    id: root

    property string kind: "volume"
    property bool shown: false
    property bool ready: false

    readonly property real value: kind === "volume" ? Audio.volume : Brightness.value
    readonly property string icon: kind === "volume" ? Audio.icon : "light_mode"

    function show(k) {
        if (!ready)
            return;
        kind = k;
        shown = true;
        hide.restart();
    }

    screen: Ui.focusedScreen
    visible: shown || pill.opacity > 0
    anchors.bottom: true
    margins.bottom: 72
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 280
    implicitHeight: 48
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "umbra-osd"
    WlrLayershell.layer: WlrLayer.Overlay

    Timer {
        running: true
        interval: 1500
        onTriggered: root.ready = true
    }
    Timer {
        id: hide
        interval: 1400
        onTriggered: root.shown = false
    }

    Connections {
        target: Audio
        function onVolumeChanged() {
            root.show("volume");
        }
        function onMutedChanged() {
            root.show("volume");
        }
    }
    Connections {
        target: Brightness
        function onChangedByUser() {
            root.show("brightness");
        }
    }

    Rectangle {
        id: pill
        anchors.fill: parent
        radius: height / 2
        color: Theme.alpha(Theme.mantle, Theme.glass + 0.06)
        border.width: 1
        border.color: Theme.line
        opacity: root.shown ? 1 : 0
        scale: root.shown ? 1 : 0.94
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.normal
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.normal
                easing.type: Easing.OutCubic
            }
        }

        Row {
            anchors.centerIn: parent
            spacing: 12

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                text: root.icon
                size: 19
                color: root.kind === "volume" && Audio.muted ? Theme.muted : Theme.text
            }
            Slider {
                anchors.verticalCenter: parent.verticalCenter
                width: 170
                value: root.value
                dimmed: root.kind === "volume" && Audio.muted
                enabled: false
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                horizontalAlignment: Text.AlignRight
                text: Math.round(root.value * 100)
                color: Theme.subtext
                font.pixelSize: Theme.textSm
                font.features: ({
                        "tnum": 1
                    })
            }
        }
    }
}
