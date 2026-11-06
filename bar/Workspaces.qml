import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config

Row {
    id: root

    required property HyprlandMonitor monitor
    readonly property var workspaces: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor === monitor)

    spacing: 6

    Repeater {
        model: ScriptModel {
            values: root.workspaces
        }

        MouseArea {
            id: ws
            required property HyprlandWorkspace modelData
            readonly property bool active: root.monitor?.activeWorkspace === modelData
            readonly property bool occupied: modelData.toplevels.values.length > 0

            width: pip.width
            height: Theme.barHeight
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Hyprland.dispatch(`hl.dsp.focus({ workspace = ${modelData.id} })`)

            Rectangle {
                id: pip
                anchors.verticalCenter: parent.verticalCenter
                width: ws.active ? 24 : 7
                height: 7
                radius: 3.5
                color: ws.active ? Theme.accent : ws.occupied || ws.containsMouse ? Theme.subtext : Theme.line

                Behavior on width {
                    NumberAnimation {
                        duration: Theme.normal
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.4
                    }
                }
                Behavior on color {
                    ColorAnimation {
                        duration: Theme.normal
                    }
                }
            }
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => Hyprland.dispatch(`hl.dsp.focus({ workspace = "${e.angleDelta.y > 0 ? "m-1" : "m+1"}" })`)
    }
}
