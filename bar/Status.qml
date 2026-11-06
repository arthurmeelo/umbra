import QtQuick
import Quickshell.Services.UPower
import qs.config
import qs.services
import qs.widgets

MouseArea {
    id: root

    property bool active: false
    readonly property UPowerDevice battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property real charge: battery?.percentage ?? 0
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging || battery?.state === UPowerDeviceState.FullyCharged

    implicitWidth: row.implicitWidth + 22
    implicitHeight: 26
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.active ? Theme.alpha(Theme.accent, 0.16) : root.containsMouse ? Theme.alpha(Theme.text, 0.07) : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: Theme.fast
            }
        }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 10

        Icon {
            text: Net.icon
            size: 16
            color: root.active ? Theme.accent : Theme.text
        }
        Icon {
            visible: Bt.on
            text: Bt.icon
            size: 16
            color: root.active ? Theme.accent : Theme.text
        }
        Icon {
            text: Audio.icon
            size: 16
            color: root.active ? Theme.accent : Audio.muted ? Theme.muted : Theme.text
        }
        Row {
            visible: root.hasBattery
            spacing: 3
            Icon {
                text: root.charging ? "battery_charging_full" : root.charge > 0.85 ? "battery_full" : root.charge > 0.5 ? "battery_5_bar" : root.charge > 0.2 ? "battery_3_bar" : "battery_alert"
                size: 16
                rotation: 90
                color: root.charge <= 0.15 && !root.charging ? Theme.red : root.active ? Theme.accent : Theme.text
            }
            Label {
                text: Math.round(root.charge * 100)
                font.pixelSize: Theme.textSm
                font.features: ({
                        "tnum": 1
                    })
                color: root.active ? Theme.accent : Theme.text
            }
        }
        Item {
            visible: Ui.dnd || Notifs.history.length > 0
            width: 16
            height: 16
            Icon {
                anchors.centerIn: parent
                text: Ui.dnd ? "do_not_disturb_on" : "notifications"
                size: 16
                color: root.active ? Theme.accent : Theme.text
            }
            Rectangle {
                visible: !Ui.dnd
                anchors {
                    top: parent.top
                    right: parent.right
                }
                width: 6
                height: 6
                radius: 3
                color: Theme.accent
                border.width: 1.5
                border.color: Theme.mantle
            }
        }
    }
}
