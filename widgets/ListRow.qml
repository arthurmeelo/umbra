import QtQuick
import qs.config

MouseArea {
    id: root

    property string icon
    property string text
    property string detail
    property bool current: false
    property bool busy: false

    implicitHeight: 38
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm
        color: root.containsMouse ? Theme.alpha(Theme.text, 0.06) : "transparent"
    }

    Icon {
        id: glyph
        anchors {
            left: parent.left
            leftMargin: 10
            verticalCenter: parent.verticalCenter
        }
        text: root.icon
        size: 17
        color: root.current ? Theme.accent : Theme.subtext
    }
    Label {
        anchors {
            left: glyph.right
            leftMargin: 10
            right: tail.left
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        text: root.text
        color: root.current ? Theme.text : Theme.subtext
        font.pixelSize: Theme.textSm
    }
    Label {
        id: tail
        anchors {
            right: parent.right
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        text: root.busy ? "…" : root.current ? "check" : root.detail
        font.family: root.current && !root.busy ? Theme.icons : Theme.font
        font.pixelSize: root.current && !root.busy ? 16 : Theme.textXs
        color: root.current ? Theme.accent : Theme.muted
    }
}
