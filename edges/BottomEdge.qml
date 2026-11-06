import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import qs.config

PanelWindow {
    id: root

    required property var modelData
    required property MprisPlayer player
    readonly property real progress: player && player.length > 0 ? player.position / player.length : 0

    screen: modelData
    anchors {
        bottom: true
        left: true
        right: true
    }
    implicitHeight: Theme.frameRadius
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "umbra-edge"
    WlrLayershell.layer: WlrLayer.Top

    Corner {
        y: root.height - height
        flipY: true
    }
    Corner {
        x: root.width - width
        y: root.height - height
        flipX: true
        flipY: true
    }

    Light {
        x: Theme.frameRadius
        y: root.height - height
        width: Math.max(2, (root.width - 2 * Theme.frameRadius) * Math.min(1, root.progress))
        height: 12
        edge: Qt.BottomEdge
        color: root.player?.isPlaying ? Theme.accent : Theme.text
        strength: !root.player || root.progress <= 0 ? 0 : root.player.isPlaying ? 0.55 : 0.18
        Behavior on width {
            NumberAnimation {
                duration: 900
            }
        }
    }

    Timer {
        running: root.player?.isPlaying ?? false
        interval: 1000
        repeat: true
        onTriggered: root.player.positionChanged()
    }
}
