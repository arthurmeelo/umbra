import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.widgets

PanelWindow {
    id: root

    required property var modelData
    property bool rightSide: false
    property real value: 0
    property color lightColor: Theme.accent
    property real strength: 1
    property bool breathing: false
    property string tag
    property bool tagShown: false
    readonly property real span: height - 2 * Theme.frameRadius
    property real breath: 1

    screen: modelData
    implicitWidth: 72
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "umbra-edge"
    WlrLayershell.layer: WlrLayer.Top

    anchors {
        top: true
        bottom: true
        left: !root.rightSide
        right: root.rightSide
    }

    Item {
        anchors.fill: parent
        opacity: root.breathing ? root.breath : 1

        Light {
            id: light

            x: root.rightSide ? root.width - width : 0
            y: root.height - Theme.frameRadius - height
            width: 12
            height: Math.max(2, root.span * Math.min(1, root.value))
            edge: root.rightSide ? Qt.RightEdge : Qt.LeftEdge
            color: root.lightColor
            strength: root.strength

            Behavior on height {
                NumberAnimation {
                    duration: Theme.normal
                    easing.type: Easing.OutCubic
                }

            }

        }

    }

    Rectangle {
        x: root.rightSide ? root.width - width - 16 : 16
        y: Math.max(Theme.frameRadius, Math.min(root.height - Theme.frameRadius - height, light.y - height / 2))
        width: tagLabel.implicitWidth + 14
        height: 22
        radius: 7
        color: Theme.alpha(Theme.base, 0.88)
        opacity: root.tagShown ? 1 : 0

        Label {
            id: tagLabel

            anchors.centerIn: parent
            text: root.tag
            font.family: Theme.mono
            font.pixelSize: Theme.textXs
            color: root.lightColor
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.normal
            }

        }

    }

    mask: Region {
    }

    SequentialAnimation on breath {
        running: root.breathing
        loops: Animation.Infinite

        NumberAnimation {
            to: 0.35
            duration: 1600
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            to: 1
            duration: 1600
            easing.type: Easing.InOutSine
        }

    }

}
