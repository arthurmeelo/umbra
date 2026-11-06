pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: root

    property bool auto: false
    readonly property real charge: UPower.displayDevice?.percentage ?? 1
    readonly property int wanted: !UPower.onBattery ? (PowerProfiles.hasPerformanceProfile ? PowerProfile.Performance : PowerProfile.Balanced) : charge <= 0.2 ? PowerProfile.PowerSaver : PowerProfile.Balanced

    function setAuto(on) {
        auto = on;
        file.setText(on ? "auto" : "manual");
    }
    function choose(profile) {
        setAuto(false);
        PowerProfiles.profile = profile;
    }

    onWantedChanged: apply()
    onAutoChanged: apply()
    function apply() {
        if (auto && PowerProfiles.profile !== wanted)
            PowerProfiles.profile = wanted;
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/umbra/power-mode"
        printErrors: false
        onLoaded: root.auto = text().trim() === "auto"
    }
}
