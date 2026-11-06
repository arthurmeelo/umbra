import QtQuick
import QtQuick.Effects
import qs.config

Item {
    id: root

    property color color: Theme.accent
    property real strength: 1
    property int edge: Qt.TopEdge
    property int core: 2
    readonly property bool vertical: edge === Qt.LeftEdge || edge === Qt.RightEdge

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

    Rectangle {
        id: filament
        color: root.color
        radius: root.core / 2
        width: root.vertical ? root.core : parent.width
        height: root.vertical ? parent.height : root.core
        x: root.edge === Qt.RightEdge ? parent.width - root.core : 0
        y: root.edge === Qt.BottomEdge ? parent.height - root.core : 0
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        source: filament
        x: filament.x
        y: filament.y
        width: filament.width
        height: filament.height
        autoPaddingEnabled: true
        blurEnabled: true
        blurMax: 32
        blur: 1
        brightness: 0.25
        opacity: 0.9
    }

    MultiEffect {
        source: filament
        x: filament.x
        y: filament.y
        width: filament.width
        height: filament.height
        autoPaddingEnabled: true
        blurEnabled: true
        blurMax: 8
        blur: 0.8
    }

    Rectangle {
        color: Qt.lighter(root.color, 1.15)
        radius: filament.radius
        x: filament.x
        y: filament.y
        width: filament.width
        height: filament.height
    }
}
