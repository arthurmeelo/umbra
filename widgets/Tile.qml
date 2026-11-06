import QtQuick
import qs.config

Rectangle {
    id: root

    property string icon
    property string title
    property string subtitle
    property bool active: false
    property bool expandable: false
    property bool expanded: false
    signal toggled
    signal expand

    implicitHeight: 58
    radius: Theme.radiusSm + 4
    color: active ? Theme.alpha(Theme.accent, 0.13) : Theme.alpha(Theme.text, main.containsMouse ? 0.08 : 0.045)
    border.width: 1
    border.color: expanded ? Theme.alpha(Theme.accent, 0.5) : "transparent"
    Behavior on color {
        ColorAnimation {
            duration: Theme.fast
        }
    }

    MouseArea {
        id: main
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }

    Rectangle {
        id: badge
        anchors {
            left: parent.left
            leftMargin: 12
            verticalCenter: parent.verticalCenter
        }
        width: 34
        height: 34
        radius: 17
        color: root.active ? Theme.accent : Theme.raised
        Behavior on color {
            ColorAnimation {
                duration: Theme.normal
            }
        }
        Icon {
            anchors.centerIn: parent
            text: root.icon
            size: 18
            filled: root.active
            color: root.active ? Theme.accentInk : Theme.subtext
        }
    }

    Column {
        anchors {
            left: badge.right
            leftMargin: 10
            right: chevron.left
            verticalCenter: parent.verticalCenter
        }
        spacing: 1
        Label {
            width: parent.width
            text: root.title
            font.pixelSize: Theme.textMd
        }
        Label {
            width: parent.width
            text: root.subtitle
            color: Theme.subtext
            font.pixelSize: Theme.textXs
            font.weight: Font.Normal
        }
    }

    IconButton {
        id: chevron
        anchors {
            right: parent.right
            rightMargin: 6
            verticalCenter: parent.verticalCenter
        }
        visible: root.expandable
        width: visible ? size : 4
        size: 28
        icon: "chevron_right"
        iconColor: Theme.subtext
        rotation: root.expanded ? 90 : 0
        Behavior on rotation {
            NumberAnimation {
                duration: Theme.normal
                easing.type: Easing.OutCubic
            }
        }
        onClicked: root.expand()
    }
}
