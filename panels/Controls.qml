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
                value: -1,
                icon: "motion_mode",
                label: "Auto"
            },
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
        readonly property int current: Power.auto ? 0 : options.findIndex(o => o.value === PowerProfiles.profile)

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
                    readonly property bool inUse: Power.auto && modelData.value === PowerProfiles.profile
                    onClicked: modelData.value < 0 ? Power.setAuto(true) : Power.choose(modelData.value)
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
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        width: 14
                        height: 2
                        radius: 1
                        color: Theme.accent
                        opacity: opt.inUse ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Theme.normal
                            }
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

    ColumnLayout {
        id: look
        property bool custom: false

        Layout.fillWidth: true
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Label {
                Layout.fillWidth: true
                text: "Aparência"
                color: Theme.subtext
                font.pixelSize: Theme.textXs
            }
            MouseArea {
                id: blurToggle
                implicitWidth: blurLabel.implicitWidth + 44
                implicitHeight: 24
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Theme.setTheme(Theme.accent.toString(), !Theme.blur)
                Label {
                    id: blurLabel
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Janelas transparentes"
                    color: blurToggle.containsMouse ? Theme.text : Theme.subtext
                    font.pixelSize: Theme.textXs
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 18
                    radius: 9
                    color: Theme.blur ? Theme.accent : Theme.raised
                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.fast
                        }
                    }
                    Rectangle {
                        x: Theme.blur ? parent.width - width - 3 : 3
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12
                        height: 12
                        radius: 6
                        color: Theme.blur ? Theme.accentInk : Theme.subtext
                        Behavior on x {
                            NumberAnimation {
                                duration: Theme.normal
                                easing.type: Easing.OutExpo
                            }
                        }
                    }
                }
            }
        }

        Row {
            spacing: 8
            Repeater {
                model: Theme.presets
                MouseArea {
                    id: swatch
                    required property string modelData
                    readonly property bool selected: Qt.colorEqual(Theme.accent, modelData)
                    width: 26
                    height: 26
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Theme.setTheme(modelData, Theme.blur)
                    Rectangle {
                        anchors.centerIn: parent
                        width: swatch.selected || swatch.containsMouse ? 26 : 20
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.width: swatch.selected ? 1.5 : 0
                        border.color: swatch.modelData
                        Behavior on width {
                            NumberAnimation {
                                duration: Theme.fast
                            }
                        }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        radius: 9
                        color: swatch.modelData
                    }
                }
            }
            IconButton {
                size: 26
                iconSize: 16
                icon: "colorize"
                iconColor: look.custom ? Theme.accent : Theme.subtext
                onClicked: {
                    Ui.panelPinned = true;
                    look.custom = !look.custom;
                }
            }
        }

        RowLayout {
            visible: Theme.blur
            Layout.fillWidth: true
            spacing: 10
            Icon {
                text: "opacity"
                size: 16
                color: Theme.subtext
            }
            Slider {
                id: opacitySlider
                Layout.fillWidth: true
                value: (1 - Theme.windowOpacity) / 0.5
                onMoved: v => {
                    value = v;
                    applyOpacity.restart();
                }
                Timer {
                    id: applyOpacity
                    interval: 350
                    onTriggered: Theme.setTheme(Theme.accent.toString(), true, 1 - opacitySlider.value * 0.5)
                }
            }
            Label {
                Layout.preferredWidth: 30
                horizontalAlignment: Text.AlignRight
                text: Math.round(opacitySlider.value * 50) + "%"
                color: Theme.subtext
                font.pixelSize: Theme.textXs
            }
        }

        Item {
            id: picker
            property real hue: 0
            property real light: 0.6
            readonly property color picked: Qt.hsla(hue, 0.62, light, 1)

            visible: look.custom
            Layout.fillWidth: true
            implicitHeight: 96
            onVisibleChanged: if (visible) {
                hue = Math.max(0, Theme.accent.hslHue);
                light = Theme.accent.hslLightness;
            }

            function pick(px, py, apply) {
                hue = Math.min(Math.max(px / width, 0), 0.999);
                light = 0.82 - Math.min(Math.max(py / height, 0), 1) * 0.5;
                hex.text = picked.toString().slice(1);
                if (apply)
                    Theme.setTheme(picked.toString(), Theme.blur);
            }

            Rectangle {
                id: hues
                anchors.fill: parent
                radius: Theme.radiusSm
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.hsla(0, 0.62, 0.6, 1) }
                    GradientStop { position: 0.17; color: Qt.hsla(0.17, 0.62, 0.6, 1) }
                    GradientStop { position: 0.33; color: Qt.hsla(0.33, 0.62, 0.6, 1) }
                    GradientStop { position: 0.5; color: Qt.hsla(0.5, 0.62, 0.6, 1) }
                    GradientStop { position: 0.67; color: Qt.hsla(0.67, 0.62, 0.6, 1) }
                    GradientStop { position: 0.83; color: Qt.hsla(0.83, 0.62, 0.6, 1) }
                    GradientStop { position: 1; color: Qt.hsla(0.999, 0.62, 0.6, 1) }
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusSm
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.45) }
                    GradientStop { position: 0.45; color: "transparent" }
                    GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.7) }
                }
            }
            Rectangle {
                x: picker.hue * picker.width - width / 2
                y: (0.82 - picker.light) / 0.5 * picker.height - height / 2
                width: 16
                height: 16
                radius: 8
                color: picker.picked
                border.width: 2
                border.color: Theme.text
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                onPressed: e => picker.pick(e.x, e.y, false)
                onPositionChanged: e => picker.pick(e.x, e.y, false)
                onReleased: e => picker.pick(e.x, e.y, true)
            }
        }

        Rectangle {
            visible: look.custom
            Layout.fillWidth: true
            implicitHeight: 34
            radius: Theme.radiusSm
            color: Theme.alpha(Theme.text, 0.045)
            border.width: 1
            border.color: hex.complete ? Theme.alpha(Theme.accent, 0.6) : Theme.line

            Rectangle {
                id: preview
                anchors.left: parent.left
                anchors.leftMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                radius: 8
                color: hex.complete ? "#" + hex.text : Theme.accent
            }
            Label {
                id: hash
                anchors.left: preview.right
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: "#"
                font.family: Theme.mono
                font.pixelSize: Theme.textSm
                color: Theme.muted
            }
            TextInput {
                id: hex
                anchors {
                    left: hash.right
                    leftMargin: 2
                    right: parent.right
                    rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                maximumLength: 6
                validator: RegularExpressionValidator {
                    regularExpression: /[0-9a-fA-F]{0,6}/
                }
                readonly property bool complete: /^[0-9a-fA-F]{6}$/.test(text)
                color: Theme.text
                selectionColor: Theme.alpha(Theme.accent, 0.4)
                font.family: Theme.mono
                font.pixelSize: Theme.textSm
                onVisibleChanged: if (visible) {
                    text = Theme.accent.toString().slice(1);
                    forceActiveFocus();
                    selectAll();
                }
                onAccepted: if (complete)
                    Theme.setTheme("#" + text, Theme.blur)
                onTextEdited: if (complete)
                    applyHex.restart()
                Timer {
                    id: applyHex
                    interval: 600
                    onTriggered: Theme.setTheme("#" + hex.text, Theme.blur)
                }
                TapHandler {
                    onTapped: {
                        Ui.panelPinned = true;
                        hex.forceActiveFocus();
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
