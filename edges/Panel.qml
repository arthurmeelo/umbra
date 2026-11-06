import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower
import qs.config
import qs.services
import qs.panels
import qs.widgets

PanelWindow {
    id: root

    required property var modelData
    readonly property bool open: Ui.panelScreen === modelData.name
    readonly property bool wide: implicitWidth >= 760
    readonly property real fullHeight: Math.min(body.implicitHeight + 40, modelData.height * 0.86)

    readonly property string batteryText: {
        const dev = UPower.displayDevice;
        if (!dev?.isLaptopBattery)
            return "";
        const charging = dev.state === UPowerDeviceState.Charging;
        const pct = `bateria ${Math.round(dev.percentage * 100)}%`;
        const secs = charging ? dev.timeToFull : dev.state === UPowerDeviceState.Discharging ? dev.timeToEmpty : 0;
        if (!secs || secs > 86400)
            return pct;
        const h = Math.floor(secs / 3600), m = Math.round(secs % 3600 / 60);
        return `${pct} · ${h ? h + "h " : ""}${m}min ${charging ? "até carregar" : "restantes"}`;
    }

    screen: modelData
    visible: open || sheet.height > 0
    anchors.top: true
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: Math.min(modelData.width - 2 * Theme.frameRadius - 24, 900)
    implicitHeight: fullHeight
    color: "transparent"
    mask: Region {
        item: sheet
    }
    WlrLayershell.namespace: "umbra-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open && Ui.panelPinned ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onOpenChanged: if (open)
        Notifs.markRead()

    Binding {
        target: Docker
        property: "watching"
        value: true
        when: root.open
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    readonly property bool wantsGrab: open && Ui.panelPinned
    property bool grabbing: false
    onWantsGrabChanged: wantsGrab ? grabDelay.restart() : (grabDelay.stop(), grabbing = false)
    Timer {
        id: grabDelay
        interval: 250
        onTriggered: root.grabbing = root.wantsGrab
    }

    HyprlandFocusGrab {
        active: root.grabbing
        windows: [root]
        onCleared: Ui.closePanel()
    }

    readonly property bool typing: (sheet.Window.activeFocusItem?.text ?? "").length > 0
    readonly property Item focusedItem: sheet.Window.activeFocusItem
    onFocusedItemChanged: if (open && focusedItem?.cursorPosition !== undefined)
        Ui.panelPinned = true
    Timer {
        id: leave
        interval: Ui.panelPinned ? 3500 : 600
        onTriggered: {
            if (hover.hovered || !root.open)
                return;
            if (root.typing)
                return restart();
            Ui.closePanel();
        }
    }
    Connections {
        target: Ui
        function onSearchRequested() {
            if (root.open)
                search.focusInput();
        }
        function onPanelScreenChanged() {
            leave.stop();
            if (root.open && Ui.panelPinned)
                leave.restart();
        }
    }

    Item {
        id: sheet
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width
        height: root.open ? root.fullHeight : 0
        clip: true
        Behavior on height {
            NumberAnimation {
                duration: Theme.slow
                easing.type: Easing.OutExpo
            }
        }

        HoverHandler {
            id: hover
            onHoveredChanged: hovered ? leave.stop() : leave.restart()
        }
        TapHandler {
            onTapped: Ui.panelPinned = true
        }

        focus: root.open
        Keys.onEscapePressed: Ui.closePanel()

        Rectangle {
            anchors.fill: parent
            radius: 24
            color: Theme.alpha(Theme.mantle, 0.94)
            Rectangle {
                width: parent.width
                height: 24
                color: parent.color
            }
        }

        Light {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.open ? parent.width : 76
            height: 14
            Behavior on width {
                NumberAnimation {
                    duration: Theme.normal
                    easing.type: Easing.OutExpo
                }
            }
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: 22
            anchors.topMargin: 24
            contentHeight: body.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            ColumnLayout {
                id: body
                width: parent.width
                spacing: 20

                Launcher {
                    id: search
                    Layout.fillWidth: true
                }

                RowLayout {
                    visible: !search.active
                    Layout.fillWidth: true
                    spacing: 18

                    Column {
                        Label {
                            text: Qt.formatDateTime(clock.date, "HH:mm")
                            font.pixelSize: 40
                            font.weight: Font.Light
                            font.features: ({
                                    "tnum": 1
                                })
                        }
                        Label {
                            text: [Qt.locale().toString(clock.date, "dddd, d 'de' MMMM").toLowerCase(), root.batteryText].filter(s => s).join("  ·  ")
                            color: Theme.subtext
                            font.pixelSize: Theme.textSm
                            font.weight: Font.Normal
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        visible: Media.player !== null && Media.title !== ""
                        Layout.maximumWidth: root.wide ? 320 : 180
                        spacing: 2
                        Label {
                            Layout.fillWidth: true
                            Layout.rightMargin: 6
                            text: Media.title
                            color: Theme.subtext
                            font.pixelSize: Theme.textSm
                        }
                        IconButton {
                            icon: "skip_previous"
                            onClicked: Media.player.previous()
                        }
                        IconButton {
                            icon: Media.player?.isPlaying ? "pause" : "play_arrow"
                            filled: true
                            iconColor: Theme.accent
                            onClicked: Media.player.togglePlaying()
                        }
                        IconButton {
                            icon: "skip_next"
                            onClicked: Media.player.next()
                        }
                    }

                    Tray {
                        window: root
                    }
                    IconButton {
                        icon: "lock"
                        iconColor: Theme.subtext
                        onClicked: {
                            Ui.closePanel();
                            Ui.run("loginctl lock-session");
                        }
                    }
                    IconButton {
                        icon: "power_settings_new"
                        iconColor: Theme.subtext
                        onClicked: {
                            Ui.closePanel();
                            Ui.powerMenuOpen = true;
                        }
                    }
                }

                GridLayout {
                    visible: !search.active
                    Layout.fillWidth: true
                    columns: root.wide ? 2 : 1
                    columnSpacing: 28
                    rowSpacing: 20

                    Controls {
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: !root.wide
                        Layout.preferredWidth: root.wide ? 400 : -1
                        open: root.open
                    }

                    ColumnLayout {
                        id: side

                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.minimumWidth: 0
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            Repeater {
                                model: [
                                    {
                                        id: "notifs",
                                        label: "Notificações",
                                        count: Notifs.history.length
                                    },
                                    {
                                        id: "tasks",
                                        label: "Tarefas",
                                        count: Tasks.pending
                                    },
                                    {
                                        id: "whatsapp",
                                        label: "WhatsApp",
                                        count: WhatsApp.unread
                                    },
                                    {
                                        id: "instagram",
                                        label: "Instagram",
                                        count: Instagram.unread
                                    },
                                    {
                                        id: "docker",
                                        label: "Docker",
                                        count: Docker.running
                                    }
                                ]
                                MouseArea {
                                    id: tab
                                    required property var modelData
                                    readonly property bool selected: Ui.panelTab === modelData.id
                                    implicitWidth: tabLabel.implicitWidth + (count.visible ? count.implicitWidth + 6 : 0)
                                    implicitHeight: 28
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Ui.panelTab = modelData.id;
                                        if (modelData.id === "whatsapp" || modelData.id === "instagram")
                                            Ui.panelPinned = true;
                                    }
                                    Label {
                                        id: tabLabel
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tab.modelData.label
                                        font.pixelSize: Theme.textMd
                                        font.weight: tab.selected ? Font.DemiBold : Font.Normal
                                        color: tab.selected ? Theme.text : tab.containsMouse ? Theme.subtext : Theme.muted
                                    }
                                    Label {
                                        id: count
                                        anchors.left: tabLabel.right
                                        anchors.leftMargin: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: tab.modelData.count > 0
                                        text: tab.modelData.count
                                        font.family: Theme.mono
                                        font.pixelSize: Theme.textXs
                                        color: tab.selected ? Theme.accent : Theme.muted
                                    }
                                    Light {
                                        anchors.top: parent.bottom
                                        width: parent.width
                                        height: 8
                                        bloom: 0.55
                                        contained: true
                                        strength: tab.selected ? 1 : 0
                                    }
                                }
                            }
                            Item {
                                Layout.fillWidth: true
                            }
                            MouseArea {
                                visible: Ui.panelTab === "notifs" && Notifs.history.length > 0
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

                        ColumnLayout {
                            visible: Ui.panelTab === "notifs"
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                            spacing: 8

                            Label {
                                visible: Notifs.history.length === 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: 80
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

                        TaskList {
                            visible: Ui.panelTab === "tasks"
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                        }

                        WhatsAppView {
                            visible: Ui.panelTab === "whatsapp"
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                        }

                        InstagramView {
                            visible: Ui.panelTab === "instagram"
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                        }

                        DockerList {
                            visible: Ui.panelTab === "docker"
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                        }
                    }
                }
            }
        }
    }
}
