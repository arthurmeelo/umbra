import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.widgets

PanelWindow {
    id: root

    required property var modelData

    screen: modelData
    visible: Ui.hudShown || content.opacity > 0
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "umbra-hud"
    WlrLayershell.layer: WlrLayer.Overlay

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: Ui.hudShown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.normal
                easing.type: Easing.OutCubic
            }
        }

        WorkspaceRow {
            anchors.horizontalCenter: parent.horizontalCenter
            monitor: Hyprland.monitorFor(root.modelData)
            legend: true
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 46
            width: info.implicitWidth + 28
            height: 34
            radius: 10
            color: Theme.alpha(Theme.base, 0.88)
            transform: Translate {
                y: Ui.hudShown ? 0 : -8
                Behavior on y {
                    NumberAnimation {
                        duration: Theme.normal
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Row {
                id: info
                anchors.centerIn: parent
                spacing: 12
                Label {
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                    font.pixelSize: Theme.textLg
                    font.weight: Font.DemiBold
                }
                Label {
                    text: Qt.locale().toString(clock.date, "ddd d MMM").toLowerCase()
                    color: Theme.subtext
                    font.pixelSize: Theme.textSm
                }
                Label {
                    text: "·  " + Net.label
                    color: Theme.subtext
                    font.pixelSize: Theme.textSm
                }
                Label {
                    visible: Bt.connected.length > 0
                    text: "·  " + Bt.label
                    color: Theme.subtext
                    font.pixelSize: Theme.textSm
                }
            }
        }

        Rectangle {
            visible: Media.player !== null && Media.title !== ""
            x: Theme.frameRadius + 4
            y: parent.height - Theme.frameRadius - height - 14
            width: Math.min(media.implicitWidth + 24, parent.width / 2)
            height: 30
            radius: 9
            color: Theme.alpha(Theme.base, 0.88)
            Label {
                id: media
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                text: Media.title + "   " + Media.time(Media.player?.position ?? 0) + " / " + Media.time(Media.player?.length ?? 0)
                color: Theme.subtext
                font.pixelSize: Theme.textSm
            }
        }
    }
}
