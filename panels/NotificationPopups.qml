import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.config
import qs.services

PanelWindow {
    id: root

    screen: Ui.focusedScreen
    visible: Notifs.popups.length > 0 || list.count > 0
    anchors {
        top: true
        right: true
    }
    margins {
        top: Theme.frameRadius + 4
        right: Theme.frameRadius + 4
    }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    implicitWidth: 380
    implicitHeight: Math.max(1, list.contentHeight)
    color: "transparent"
    mask: Region {
        item: list.contentItem
    }
    WlrLayershell.namespace: "umbra-notifications"
    WlrLayershell.layer: WlrLayer.Overlay

    ListView {
        id: list
        anchors.fill: parent
        spacing: 8
        interactive: false
        model: ScriptModel {
            values: Notifs.popups.slice(-4)
        }

        add: Transition {
            SequentialAnimation {
                PropertyAction {
                    property: "opacity"
                    value: 0
                }
                PauseAnimation {
                    duration: 280
                }
                ParallelAnimation {
                    NumberAnimation {
                        property: "y"
                        from: -28
                        duration: Theme.slow
                        easing.type: Easing.OutExpo
                    }
                    NumberAnimation {
                        property: "opacity"
                        to: 1
                        duration: Theme.normal
                    }
                }
            }
        }
        remove: Transition {
            NumberAnimation {
                property: "opacity"
                to: 0
                duration: Theme.fast
            }
            NumberAnimation {
                property: "x"
                to: 60
                duration: Theme.fast
                easing.type: Easing.InCubic
            }
        }
        displaced: Transition {
            NumberAnimation {
                property: "y"
                duration: Theme.normal
                easing.type: Easing.OutCubic
            }
        }

        delegate: NotificationCard {
            id: card
            required property var modelData
            width: list.width
            notif: modelData

            Timer {
                running: !card.hovered && !card.critical
                interval: (card.notif?.expireTimeout ?? 0) > 0 ? card.notif.expireTimeout : 5500
                onTriggered: Notifs.dismissPopup(card.notif)
            }
        }
    }
}
