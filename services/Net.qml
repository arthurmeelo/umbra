pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking

Singleton {
    id: root

    readonly property var wifiDevice: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property bool wired: Networking.devices.values.some(d => d.type === DeviceType.Wired && d.connected)
    readonly property var networks: (wifiDevice?.networks.values ?? []).filter(n => n.name).sort((a, b) => b.connected - a.connected || b.signalStrength - a.signalStrength)
    readonly property var active: networks.find(n => n.connected) ?? null
    readonly property bool wifiOn: Networking.wifiEnabled

    readonly property string icon: wired ? "lan" : !wifiOn ? "wifi_off" : !active ? "signal_wifi_statusbar_not_connected" : active.signalStrength > 0.66 ? "wifi" : active.signalStrength > 0.33 ? "wifi_2_bar" : "wifi_1_bar"
    readonly property string label: wired ? "Cabo" : !wifiOn ? "Desligado" : active?.name ?? "Sem rede"

    function setScanning(on) {
        if (wifiDevice)
            wifiDevice.scannerEnabled = on;
    }
}
