import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.panels
import qs.widgets

PanelWindow {
    id: root

    required property var modelData
    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
    readonly property bool compact: modelData.width < 1400

    screen: modelData
    visible: Ui.barVisible
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight + Theme.frameRadius
    exclusiveZone: Theme.barHeight
    color: "transparent"
    mask: Region {
        item: bar
    }
    WlrLayershell.namespace: "umbra-bar"

    readonly property color fill: Theme.alpha(Theme.mantle, Theme.glass)

    ControlCenter {
        screen: root.modelData
        bar: root
    }

    Rectangle {
        id: bar
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: Theme.barHeight
        color: root.fill

        RowLayout {
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
                leftMargin: 18
            }
            spacing: 18

            Workspaces {
                monitor: root.monitor
            }
            Label {
                visible: !root.compact && text !== "" && root.monitor === Hyprland.focusedMonitor
                Layout.maximumWidth: root.width * 0.28
                text: Hyprland.activeToplevel?.workspace?.monitor === root.monitor ? Hyprland.activeToplevel?.title ?? "" : ""
                color: Theme.subtext
                font.pixelSize: Theme.textSm
            }
        }

        Clock {
            anchors.centerIn: parent
        }

        RowLayout {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
                rightMargin: 10
            }
            spacing: 6

            Media {
                visible: !root.compact && active
                Layout.rightMargin: 8
            }
            Tray {
                window: root
            }
            Status {
                active: Ui.controlCenterScreen === root.modelData.name
                onClicked: Ui.toggleControlCenter(root.modelData.name)
            }
            IconButton {
                icon: "power_settings_new"
                iconSize: 17
                iconColor: Theme.subtext
                onClicked: Ui.powerMenuOpen = true
            }
        }
    }

    Repeater {
        model: [false, true]
        Shape {
            required property bool modelData
            readonly property real r: Theme.frameRadius
            y: Theme.barHeight
            x: modelData ? root.width - r : 0
            width: r
            height: r
            preferredRendererType: Shape.CurveRenderer
            transform: Scale {
                origin.x: Theme.frameRadius / 2
                xScale: modelData ? -1 : 1
            }
            ShapePath {
                fillColor: root.fill
                strokeWidth: -1
                startX: 0
                startY: 0
                PathLine {
                    x: Theme.frameRadius
                    y: 0
                }
                PathArc {
                    x: 0
                    y: Theme.frameRadius
                    radiusX: Theme.frameRadius
                    radiusY: Theme.frameRadius
                    direction: PathArc.Counterclockwise
                }
                PathLine {
                    x: 0
                    y: 0
                }
            }
        }
    }
}
