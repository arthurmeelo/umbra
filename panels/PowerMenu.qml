import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets
import qs.edges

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
        color: Theme.alpha(Theme.base, 0.8)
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
                text: "até logo, " + Quickshell.env("USER")
                color: Theme.subtext
                font.pixelSize: Theme.textMd
            }

            Item {
                id: row
                anchors.horizontalCenter: parent.horizontalCenter
                width: words.width
                height: words.height + 26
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

                Row {
                    id: words
                    spacing: 44

                    Repeater {
                        id: items
                        model: root.actions

                        MouseArea {
                            id: btn
                            required property var modelData
                            required property int index
                            readonly property bool selected: root.current === index

                            width: word.implicitWidth
                            height: word.implicitHeight
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.current = index
                            onClicked: root.trigger(index)

                            Label {
                                id: word
                                text: btn.modelData.label.toLowerCase()
                                font.pixelSize: 34
                                font.weight: btn.selected ? Font.Normal : Font.Light
                                color: btn.selected ? Theme.text : Theme.muted
                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.fast
                                    }
                                }
                            }
                            Label {
                                anchors.left: word.right
                                anchors.leftMargin: 4
                                y: 4
                                text: btn.modelData.key.toLowerCase()
                                font.family: Theme.mono
                                font.pixelSize: Theme.textXs
                                color: btn.selected ? Theme.accent : Theme.line
                            }
                        }
                    }
                }

                Light {
                    readonly property Item target: items.itemAt(root.current)
                    x: target ? target.x : 0
                    width: target ? target.width : 0
                    y: words.height + 10
                    height: 14
                    Behavior on x {
                        NumberAnimation {
                            duration: Theme.normal
                            easing.type: Easing.OutExpo
                        }
                    }
                    Behavior on width {
                        NumberAnimation {
                            duration: Theme.normal
                            easing.type: Easing.OutExpo
                        }
                    }
                }
            }
        }
    }
}
