import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

PanelWindow {
    id: root

    readonly property var actions: [
        {
            icon: "lock",
            label: "Bloquear",
            key: "B",
            cmd: "loginctl lock-session"
        },
        {
            icon: "bedtime",
            label: "Suspender",
            key: "S",
            cmd: "systemctl suspend || loginctl suspend"
        },
        {
            icon: "logout",
            label: "Sair",
            key: "E",
            cmd: "hyprctl dispatch 'hl.dsp.exit()'"
        },
        {
            icon: "restart_alt",
            label: "Reiniciar",
            key: "R",
            cmd: "systemctl reboot || loginctl reboot"
        },
        {
            icon: "power_settings_new",
            label: "Desligar",
            key: "D",
            cmd: "systemctl poweroff || loginctl poweroff"
        }
    ]
    property int current: 0

    function trigger(i) {
        Ui.powerMenuOpen = false;
        Ui.run(actions[i].cmd);
    }

    screen: Ui.focusedScreen
    visible: Ui.powerMenuOpen || scrim.opacity > 0
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "umbra-session"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Ui.powerMenuOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Connections {
        target: Ui
        function onPowerMenuOpenChanged() {
            if (Ui.powerMenuOpen) {
                root.current = 0;
                row.forceActiveFocus();
            }
        }
    }

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: Theme.alpha(Theme.base, 0.62)
        opacity: Ui.powerMenuOpen ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.normal
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: Ui.powerMenuOpen = false
        }

        Column {
            anchors.centerIn: parent
            spacing: 28
            scale: Ui.powerMenuOpen ? 1 : 0.96
            Behavior on scale {
                NumberAnimation {
                    duration: Theme.normal
                    easing.type: Easing.OutCubic
                }
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Até logo, " + Quickshell.env("USER")
                color: Theme.subtext
                font.pixelSize: Theme.textLg
            }

            Row {
                id: row
                spacing: 14
                focus: true

                Keys.onPressed: e => {
                    const n = root.actions.length;
                    if (e.key === Qt.Key_Escape)
                        Ui.powerMenuOpen = false;
                    else if (e.key === Qt.Key_Left || e.key === Qt.Key_H || e.key === Qt.Key_Backtab)
                        root.current = (root.current + n - 1) % n;
                    else if (e.key === Qt.Key_Right || e.key === Qt.Key_L || e.key === Qt.Key_Tab)
                        root.current = (root.current + 1) % n;
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space)
                        root.trigger(root.current);
                    else {
                        const i = root.actions.findIndex(a => a.key === e.text.toUpperCase());
                        if (i >= 0)
                            root.trigger(i);
                    }
                    e.accepted = true;
                }

                Repeater {
                    model: root.actions

                    MouseArea {
                        id: btn
                        required property var modelData
                        required property int index
                        readonly property bool selected: root.current === index

                        width: 104
                        height: 116
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.current = index
                        onClicked: root.trigger(index)

                        Rectangle {
                            anchors.fill: parent
                            radius: 24
                            color: btn.selected ? Theme.alpha(Theme.accent, 0.14) : Theme.alpha(Theme.mantle, 0.9)
                            border.width: 1
                            border.color: btn.selected ? Theme.alpha(Theme.accent, 0.7) : Theme.line
                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.fast
                                }
                            }
                            Behavior on border.color {
                                ColorAnimation {
                                    duration: Theme.fast
                                }
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 10
                            Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: btn.modelData.icon
                                size: 30
                                filled: btn.selected
                                color: btn.selected ? Theme.accent : Theme.text
                            }
                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: btn.modelData.label
                                font.pixelSize: Theme.textSm
                                color: btn.selected ? Theme.text : Theme.subtext
                            }
                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: btn.modelData.key
                                font.family: Theme.mono
                                font.pixelSize: Theme.textXs
                                color: Theme.muted
                            }
                        }
                    }
                }
            }
        }
    }
}
