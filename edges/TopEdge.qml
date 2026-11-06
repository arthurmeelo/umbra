import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services

PanelWindow {
    id: root

    required property var modelData
    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.frameRadius
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {
        item: hot
    }
    WlrLayershell.namespace: "umbra-edge"
    WlrLayershell.layer: WlrLayer.Top

    Corner {}
    Corner {
        x: root.width - width
        flipX: true
    }

    WorkspaceRow {
        anchors.horizontalCenter: parent.horizontalCenter
        monitor: root.monitor
    }

    Light {
        anchors.right: parent.right
        anchors.rightMargin: Theme.frameRadius + 8
        width: 22
        height: 12
        color: Notifs.unreadCritical ? Theme.red : Theme.accent
        strength: Notifs.unread > 0 ? 0.9 : 0
    }

    Repeater {
        model: [-1, 1]

        Item {
            id: comet
            required property int modelData
            readonly property real start: root.width / 2 - width / 2
            width: 240
            height: 12
            x: start
            opacity: 0

            Connections {
                target: Notifs
                function onArrived(n) {
                    if (Ui.focusedScreen === root.modelData)
                        run.restart();
                }
            }

            ParallelAnimation {
                id: run
                NumberAnimation {
                    target: comet
                    property: "x"
                    from: comet.start
                    to: comet.modelData < 0 ? -comet.width : root.width
                    duration: 1100
                    easing.type: Easing.OutQuad
                }
                SequentialAnimation {
                    NumberAnimation {
                        target: comet
                        property: "opacity"
                        from: 0
                        to: Ui.dnd ? 0.4 : 1
                        duration: 120
                    }
                    PauseAnimation {
                        duration: 620
                    }
                    NumberAnimation {
                        target: comet
                        property: "opacity"
                        to: 0
                        duration: 360
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: "transparent"
                    }
                    GradientStop {
                        position: comet.modelData < 0 ? 0.2 : 0.8
                        color: Notifs.unreadCritical ? Theme.red : "#fff1dc"
                    }
                    GradientStop {
                        position: 1
                        color: "transparent"
                    }
                }
            }
            Rectangle {
                width: parent.width
                height: parent.height
                opacity: 0.35
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: "transparent"
                    }
                    GradientStop {
                        position: comet.modelData < 0 ? 0.2 : 0.8
                        color: Notifs.unreadCritical ? Theme.red : Theme.accent
                    }
                    GradientStop {
                        position: 1
                        color: "transparent"
                    }
                }
            }
        }
    }

    MouseArea {
        id: hot
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: 3
        hoverEnabled: true
        onContainsMouseChanged: containsMouse ? dwell.restart() : dwell.stop()
        readonly property bool corner: mouseX < 160
        onClicked: corner ? Ui.openDev(root.modelData.name, true) : Ui.openPanel(root.modelData.name, true)
    }
    Timer {
        id: dwell
        interval: 220
        onTriggered: {
            if (hot.corner && Ui.devScreen !== root.modelData.name)
                Ui.openDev(root.modelData.name, false);
            else if (!hot.corner && Ui.panelScreen !== root.modelData.name)
                Ui.openPanel(root.modelData.name, false);
        }
    }
}
