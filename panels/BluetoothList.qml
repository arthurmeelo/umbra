import QtQuick
import Quickshell.Bluetooth
import qs.config
import qs.services
import qs.widgets

Column {
    id: root

    spacing: 2

    Label {
        visible: !Bt.on || Bt.devices.length === 0
        width: parent.width
        height: 38
        horizontalAlignment: Text.AlignHCenter
        text: Bt.on ? "Procurando dispositivos…" : "Bluetooth desligado"
        color: Theme.muted
        font.pixelSize: Theme.textSm
    }

    Repeater {
        model: Bt.on ? Bt.devices.slice(0, 8) : []

        ListRow {
            required property var modelData
            width: root.width
            icon: modelData.icon.includes("audio") || modelData.icon.includes("headset") ? "headphones" : modelData.icon.includes("input") ? "mouse" : modelData.icon.includes("phone") ? "smartphone" : "bluetooth"
            text: modelData.name || modelData.address
            current: modelData.connected
            busy: modelData.pairing || modelData.state === BluetoothDeviceState.Connecting || modelData.state === BluetoothDeviceState.Disconnecting
            detail: modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "%" : modelData.paired ? "pareado" : "parear"
            onClicked: Bt.use(modelData)
        }
    }
}
