import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.widgets

Row {
    id: root

    required property HyprlandMonitor monitor
    property bool legend: false
    readonly property bool focused: Hyprland.focusedMonitor === monitor
    readonly property var workspaces: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor === monitor).sort((a, b) => a.id - b.id)

    spacing: 8

    Repeater {
        model: ScriptModel {
            values: root.workspaces
        }

        Item {
            id: seg
            required property HyprlandWorkspace modelData
            readonly property bool active: root.monitor?.activeWorkspace === modelData
            readonly property bool occupied: modelData.toplevels.values.length > 0

            width: active ? 76 : occupied ? 28 : 14
            height: 12
            Behavior on width {
                NumberAnimation {
                    duration: Theme.slow
                    easing.type: Easing.OutExpo
                }
            }

            Light {
                visible: !root.legend
                anchors.fill: parent
                color: seg.active ? Theme.accent : Theme.text
                strength: seg.active ? (root.focused ? 1 : 0.5) : seg.occupied ? 0.38 : 0.13
            }

            Rectangle {
                visible: root.legend
                anchors.horizontalCenter: parent.horizontalCenter
                y: 10
                width: num.implicitWidth + 12
                height: 20
                radius: 6
                color: Theme.alpha(Theme.base, 0.88)
                Label {
                    id: num
                    anchors.centerIn: parent
                    text: seg.modelData.id
                    font.family: Theme.mono
                    font.pixelSize: Theme.textXs
                    color: seg.active ? Theme.accent : seg.occupied ? Theme.text : Theme.muted
                }
            }
        }
    }
}
