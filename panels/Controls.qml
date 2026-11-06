import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.config
import qs.services
import qs.widgets

ColumnLayout {
    id: root

    property bool open: false
    property string section: ""

    spacing: 14

    onOpenChanged: if (!open)
        section = ""
    onSectionChanged: {
        Net.setScanning(section === "wifi");
        if (Bt.adapter)
            Bt.adapter.discovering = section === "bt";
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 8
        rowSpacing: 8

        Tile {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: Net.icon
            title: "Wi-Fi"
            subtitle: Net.label
            active: Net.wifiOn
            expandable: true
            expanded: root.section === "wifi"
            onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
            onExpand: root.section = root.section === "wifi" ? "" : "wifi"
        }
        Tile {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: Bt.icon
            title: "Bluetooth"
            subtitle: Bt.label
            active: Bt.on
            expandable: Bt.adapter !== null
            expanded: root.section === "bt"
            onToggled: Bt.toggle()
            onExpand: root.section = root.section === "bt" ? "" : "bt"
        }
        Tile {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: "do_not_disturb_on"
            title: "Não perturbe"
            subtitle: Ui.dnd ? "Silenciado" : "Desligado"
            active: Ui.dnd
            onToggled: Ui.dnd = !Ui.dnd
        }
        Tile {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: "nightlight"
            title: "Luz noturna"
            subtitle: Ui.nightLight ? "4000 K" : "Desligada"
            active: Ui.nightLight
            onToggled: Ui.nightLight = !Ui.nightLight
        }
    }

    Rectangle {
        id: profiles
        readonly property var options: [
            {
                value: PowerProfile.PowerSaver,
                icon: "energy_savings_leaf",
                label: "Economia"
            },
            {
                value: PowerProfile.Balanced,
                icon: "balance",
                label: "Equilíbrio"
            },
            {
                value: PowerProfile.Performance,
                icon: "bolt",
                label: "Desempenho"
            }
        ].filter(o => o.value !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)
        readonly property int current: options.findIndex(o => o.value === PowerProfiles.profile)

        Layout.fillWidth: true
        implicitHeight: 40
        radius: Theme.radiusSm + 4
        color: Theme.alpha(Theme.text, 0.045)

        Rectangle {
            visible: profiles.current >= 0
            x: 4 + profiles.current * (profiles.width - 8) / profiles.options.length
            y: 4
            width: (profiles.width - 8) / profiles.options.length
            height: parent.height - 8
            radius: Theme.radiusSm
            color: Theme.alpha(Theme.accent, 0.16)
            border.width: 1
            border.color: Theme.alpha(Theme.accent, 0.45)
            Behavior on x {
                NumberAnimation {
                    duration: Theme.normal
                    easing.type: Easing.OutExpo
                }
            }
        }

        Row {
            anchors.fill: parent
            anchors.margins: 4
            Repeater {
                model: profiles.options
                MouseArea {
                    id: opt
                    required property var modelData
                    required property int index
                    readonly property bool selected: profiles.current === index
                    width: parent.width / profiles.options.length
                    height: parent.height
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: PowerProfiles.profile = modelData.value
                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Icon {
                            text: opt.modelData.icon
                            size: 16
                            filled: opt.selected
                            color: opt.selected ? Theme.accent : opt.containsMouse ? Theme.text : Theme.subtext
                        }
                        Label {
                            text: opt.modelData.label
                            font.pixelSize: Theme.textXs
                            color: opt.selected ? Theme.text : Theme.subtext
                        }
                    }
                }
            }
        }
    }

    Loader {
        Layout.fillWidth: true
        active: root.section === "wifi" || root.section === "bt"
        visible: active
        sourceComponent: root.section === "wifi" ? wifiList : btList
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        LevelRow {
            icon: Audio.icon
            value: Audio.volume
            dimmed: Audio.muted
            onIconClicked: Audio.toggleMute()
            onMoved: v => Audio.setVolume(v)
            expandable: Audio.sinks.length > 1
            expanded: root.section === "audio"
            onExpand: root.section = root.section === "audio" ? "" : "audio"
        }
        Column {
            Layout.fillWidth: true
            visible: root.section === "audio"
            spacing: 2
            Repeater {
                model: root.section === "audio" ? Audio.sinks : []
                ListRow {
                    required property var modelData
                    width: parent.width
                    icon: modelData.name.includes("hdmi") ? "tv" : modelData.name.includes("bluez") ? "headphones" : "speaker"
                    text: Audio.nodeName(modelData)
                    current: Audio.sink === modelData
                    onClicked: Pipewire.preferredDefaultAudioSink = modelData
                }
            }
        }
        LevelRow {
            icon: Audio.micMuted ? "mic_off" : "mic"
            value: Audio.micVolume
            dimmed: Audio.micMuted
            onIconClicked: Audio.toggleMicMute()
            onMoved: v => Audio.setMicVolume(v)
        }
        LevelRow {
            visible: Brightness.available
            icon: "light_mode"
            value: Brightness.value
            onMoved: v => Brightness.set(v)
        }
    }

    Component {
        id: wifiList
        WifiList {}
    }
    Component {
        id: btList
        BluetoothList {}
    }

    component LevelRow: RowLayout {
        id: level
        property alias icon: btn.icon
        property alias value: slider.value
        property alias dimmed: slider.dimmed
        property bool expandable: false
        property bool expanded: false
        signal iconClicked
        signal moved(real v)
        signal expand

        Layout.fillWidth: true
        spacing: 8

        IconButton {
            id: btn
            iconColor: level.dimmed ? Theme.muted : Theme.text
            onClicked: level.iconClicked()
        }
        Slider {
            id: slider
            Layout.fillWidth: true
            onMoved: v => level.moved(v)
        }
        Label {
            Layout.preferredWidth: 30
            horizontalAlignment: Text.AlignRight
            text: Math.round(level.value * 100)
            color: Theme.subtext
            font.pixelSize: Theme.textXs
            font.features: ({
                    "tnum": 1
                })
        }
        IconButton {
            visible: level.expandable
            size: 26
            icon: "chevron_right"
            iconColor: Theme.subtext
            rotation: level.expanded ? 90 : 0
            Behavior on rotation {
                NumberAnimation {
                    duration: Theme.normal
                }
            }
            onClicked: level.expand()
        }
    }
}
