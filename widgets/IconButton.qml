import QtQuick
import qs.config

MouseArea {
    id: root

    property alias icon: glyph.text
    property alias iconColor: glyph.color
    property alias filled: glyph.filled
    property real size: 30
    property real iconSize: 18
    property color hoverColor: Theme.alpha(Theme.text, 0.08)

    implicitWidth: size
    implicitHeight: size
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.pressed ? Theme.alpha(Theme.text, 0.14) : root.containsMouse ? root.hoverColor : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: Theme.fast
            }
        }
    }

    Icon {
        id: glyph
        anchors.centerIn: parent
        size: root.iconSize
    }
}
