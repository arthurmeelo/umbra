pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth

Singleton {
    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool on: adapter?.enabled ?? false
    readonly property var devices: (adapter?.devices.values ?? []).filter(d => d.paired || d.connected || (adapter.discovering && d.deviceName)).sort((a, b) => b.connected - a.connected || b.paired - a.paired)
    readonly property var connected: devices.filter(d => d.connected)

    readonly property string icon: !on ? "bluetooth_disabled" : connected.length ? "bluetooth_connected" : "bluetooth"
    readonly property string label: !adapter ? "Indisponível" : !on ? "Desligado" : connected.length ? connected[0].name : "Ligado"

    function toggle() {
        if (adapter)
            adapter.enabled = !adapter.enabled;
    }
    function use(d) {
        if (d.connected)
            d.disconnect();
        else if (d.paired)
            d.connect();
        else {
            d.trusted = true;
            d.pair();
        }
    }
}
