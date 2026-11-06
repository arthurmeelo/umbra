import QtQuick
import Quickshell
import qs.config
import qs.widgets

Row {
    spacing: 10

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Label {
        text: Qt.formatDateTime(clock.date, "HH:mm")
        font.pixelSize: Theme.textLg
        font.weight: Font.DemiBold
        font.features: ({
                "tnum": 1
            })
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 4
        height: 4
        radius: 2
        color: Theme.accent
    }
    Label {
        text: Qt.locale().toString(clock.date, "ddd d MMM").toLowerCase()
        color: Theme.subtext
        font.pixelSize: Theme.textSm
    }
}
