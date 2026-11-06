import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import qs.config
import qs.services
import qs.widgets

PanelWindow {
    id: root

    required property QsWindow bar
    readonly property bool open: Ui.controlCenterScreen === bar.screen.name
    property string section: ""
    readonly property string batteryText: {
        const dev = UPower.displayDevice;
        if (!dev?.isLaptopBattery)
            return "";
        const charging = dev.state === UPowerDeviceState.Charging;
        const pct = `Bateria ${Math.round(dev.percentage * 100)}%`;
        const secs = charging ? dev.timeToFull : dev.state === UPowerDeviceState.Discharging ? dev.timeToEmpty : 0;
        if (!secs || secs > 86400)
            return pct;
        const h = Math.floor(secs / 3600), m = Math.round(secs % 3600 / 60);
        return `${pct} · ${h ? h + "h " : ""}${m}min ${charging ? "até carregar" : "restantes"}`;
    }

    visible: open || card.opacity > 0
    anchors {
        top: true
        right: true
    }
    margins {
        top: 6
        right: 8
    }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    implicitWidth: 384
    implicitHeight: Math.min(card.implicitHeight, (screen?.height ?? 1080) - Theme.barHeight - 24)
    color: "transparent"
    WlrLayershell.namespace: "umbra-panel"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    onOpenChanged: {
        if (open)
            Notifs.popups = [];
        else
            section = "";
    }
    onSectionChanged: {
        Net.setScanning(section === "wifi");
        if (Bt.adapter)
            Bt.adapter.discovering = section === "bt";
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    HyprlandFocusGrab {
        active: root.open
        windows: [root, root.bar]
        onCleared: Ui.controlCenterScreen = ""
    }

    Rectangle {
        id: card
        width: parent.width
        height: root.implicitHeight
        implicitHeight: body.implicitHeight + 32
        radius: Theme.radius + 4
        color: Theme.alpha(Theme.mantle, Theme.glass + 0.06)
        border.width: 1
        border.color: Theme.line
        clip: true

        opacity: root.open ? 1 : 0
        transform: Translate {
            y: root.open ? 0 : -14
            Behavior on y {
                NumberAnimation {
                    duration: Theme.normal
                    easing.type: Easing.OutCubic
                }
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.normal
                easing.type: Easing.OutCubic
            }
        }

        focus: root.open
        Keys.onEscapePressed: Ui.controlCenterScreen = ""

        Flickable {
            anchors.fill: parent
            anchors.margins: 16
            contentHeight: body.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            ColumnLayout {
                id: body
                width: parent.width
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Column {
                        Layout.fillWidth: true
                        Label {
                            text: Qt.locale().toString(clock.date, "dddd")
                            font.pixelSize: Theme.textLg
                            font.weight: Font.DemiBold
                        }
                        Label {
                            text: root.batteryText || Qt.locale().toString(clock.date, "d 'de' MMMM")
                            color: Theme.subtext
                            font.pixelSize: Theme.textXs
                            font.weight: Font.Normal
                        }
                    }
                    IconButton {
                        icon: "lock"
                        iconColor: Theme.subtext
                        onClicked: {
                            Ui.controlCenterScreen = "";
                            Ui.run("loginctl lock-session");
                        }
                    }
                    IconButton {
                        icon: "power_settings_new"
                        iconColor: Theme.subtext
                        onClicked: {
                            Ui.controlCenterScreen = "";
                            Ui.powerMenuOpen = true;
                        }
                    }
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

                Loader {
                    Layout.fillWidth: true
                    active: root.section === "wifi" || root.section === "bt"
                    visible: active
                    sourceComponent: root.section === "wifi" ? wifiList : btList
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.line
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

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.line
                }

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        text: "Notificações"
                        font.pixelSize: Theme.textMd
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        visible: Notifs.history.length > 0
                        implicitWidth: clear.implicitWidth
                        implicitHeight: 24
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notifs.clearAll()
                        Label {
                            id: clear
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Limpar tudo"
                            color: parent.containsMouse ? Theme.accent : Theme.subtext
                            font.pixelSize: Theme.textXs
                        }
                    }
                }
                Label {
                    visible: Notifs.history.length === 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 56
                    horizontalAlignment: Text.AlignHCenter
                    text: "Nada por aqui"
                    color: Theme.muted
                    font.pixelSize: Theme.textSm
                    font.weight: Font.Normal
                }
                Repeater {
                    model: ScriptModel {
                        values: Notifs.history.slice(0, 20)
                    }
                    NotificationCard {
                        required property var modelData
                        Layout.fillWidth: true
                        notif: modelData
                        compact: true
                    }
                }
            }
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
