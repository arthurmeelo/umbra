import QtQuick
import Quickshell.Services.Mpris
import qs.config
import qs.widgets

MouseArea {
    id: root

    readonly property MprisPlayer player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property bool active: player !== null && player.trackTitle !== ""

    implicitWidth: row.implicitWidth
    implicitHeight: Theme.barHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: e => e.button === Qt.RightButton ? player?.next() : player?.togglePlaying()

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        Icon {
            text: root.player?.isPlaying ? "graphic_eq" : "pause"
            size: 16
            color: root.player?.isPlaying ? Theme.accent : Theme.muted
        }
        Label {
            width: Math.min(implicitWidth, 260)
            text: [root.player?.trackTitle, root.player?.trackArtist].filter(s => s).join("  ·  ")
            color: root.containsMouse ? Theme.text : Theme.subtext
            font.pixelSize: Theme.textSm
        }
    }
}
