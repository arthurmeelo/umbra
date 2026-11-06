import QtQuick
import qs.config

Item {
    id: root

    property real value: 0
    property bool dimmed: false
    signal moved(real value)

    implicitHeight: 22
    implicitWidth: 200

    function push(v) {
        moved(Math.max(0, Math.min(1, v)));
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 6
        radius: 3
        color: Theme.line

        Rectangle {
            width: Math.max(height, track.width * Math.min(1, root.value))
            height: parent.height
            radius: parent.radius
            color: root.dimmed ? Theme.muted : Theme.accent
            Behavior on width {
                enabled: !area.pressed
                NumberAnimation {
                    duration: Theme.fast
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    Rectangle {
        x: track.width * Math.min(1, root.value) - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: area.containsMouse || area.pressed ? 14 : 0
        height: width
        radius: width / 2
        color: Theme.text
        Behavior on width {
            NumberAnimation {
                duration: Theme.fast
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: e => root.push(e.x / width)
        onPositionChanged: e => {
            if (pressed)
                root.push(e.x / width);
        }
        onWheel: e => root.push(root.value + (e.angleDelta.y > 0 ? 0.05 : -0.05))
    }
}
