import QtQuick
import qs.config

Item {
    id: root

    property color color: Theme.accent
    property real strength: 1
    property int edge: Qt.TopEdge
    property int core: 2
    readonly property bool vertical: edge === Qt.LeftEdge || edge === Qt.RightEdge
    readonly property real coreX: edge === Qt.RightEdge ? width - core : 0
    readonly property real coreY: edge === Qt.BottomEdge ? height - core : 0
    readonly property real coreW: vertical ? core : width
    readonly property real coreH: vertical ? height : core

    opacity: strength
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.normal
            easing.type: Easing.OutCubic
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: Theme.normal
        }
    }

    Repeater {
        model: [
            {
                spread: 18,
                alpha: 0.035
            },
            {
                spread: 12,
                alpha: 0.055
            },
            {
                spread: 7,
                alpha: 0.09
            },
            {
                spread: 3.5,
                alpha: 0.16
            },
            {
                spread: 1.5,
                alpha: 0.28
            }
        ]
        Rectangle {
            required property var modelData
            x: root.coreX - modelData.spread
            y: root.coreY - modelData.spread
            width: root.coreW + 2 * modelData.spread
            height: root.coreH + 2 * modelData.spread
            radius: modelData.spread + root.core / 2
            color: Theme.alpha(root.color, modelData.alpha)
        }
    }

    Rectangle {
        x: root.coreX
        y: root.coreY
        width: root.coreW
        height: root.coreH
        radius: root.core / 2
        color: Qt.lighter(root.color, 1.12)
    }
}
