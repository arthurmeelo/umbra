import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.config
import qs.services
import qs.widgets

Rectangle {
    id: root

    required property Notification notif
    property bool compact: false
    readonly property bool critical: notif?.urgency === NotificationUrgency.Critical
    readonly property bool hovered: hover.hovered

    implicitHeight: content.implicitHeight + 24
    radius: Theme.radius
    color: compact ? Theme.alpha(Theme.text, 0.045) : Theme.alpha(Theme.surface, 0.94)
    border.width: compact ? 0 : 1
    border.color: critical ? Theme.alpha(Theme.red, 0.6) : Theme.line

    HoverHandler {
        id: hover
    }
    TapHandler {
        onTapped: Notifs.activate(root.notif)
    }

    Row {
        id: content
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 12
            leftMargin: 14
        }
        spacing: 12

        Item {
            width: 34
            height: 34

            Rectangle {
                anchors.fill: parent
                radius: 10
                color: Theme.raised
                visible: !image.visible
                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 20
                    source: Quickshell.iconPath(root.notif?.appIcon || "dialog-information", "dialog-information")
                }
            }
            ClippingRectangle {
                id: image
                anchors.fill: parent
                radius: 10
                visible: root.notif?.image ? true : false
                color: "transparent"
                Image {
                    anchors.fill: parent
                    source: root.notif?.image ?? ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(68, 68)
                }
            }
        }

        Column {
            width: parent.width - 46
            spacing: 3

            Row {
                width: parent.width
                spacing: 6
                Label {
                    width: Math.min(implicitWidth, parent.width - meta.width - 6)
                    text: root.notif?.summary ?? ""
                    font.pixelSize: Theme.textMd
                    font.weight: Font.DemiBold
                }
                Label {
                    id: meta
                    text: root.notif?.appName ?? ""
                    color: Theme.muted
                    font.pixelSize: Theme.textXs
                    font.weight: Font.Normal
                }
            }
            Label {
                visible: text !== ""
                width: parent.width
                text: root.notif?.body ?? ""
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: root.compact ? 2 : 4
                color: Theme.subtext
                font.pixelSize: Theme.textSm
                font.weight: Font.Normal
                linkColor: Theme.accent
                onLinkActivated: link => Qt.openUrlExternally(link)
            }
            Row {
                visible: !root.compact && actions.count > 0
                topPadding: 6
                spacing: 6
                Repeater {
                    id: actions
                    model: (root.notif?.actions ?? []).filter(a => a.identifier !== "default")
                    MouseArea {
                        required property NotificationAction modelData
                        width: actionLabel.implicitWidth + 22
                        height: 26
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: modelData.invoke()
                        Rectangle {
                            anchors.fill: parent
                            radius: 13
                            color: parent.containsMouse ? Theme.alpha(Theme.accent, 0.2) : Theme.raised
                        }
                        Label {
                            id: actionLabel
                            anchors.centerIn: parent
                            text: parent.modelData.text
                            font.pixelSize: Theme.textXs
                        }
                    }
                }
            }
        }
    }

    IconButton {
        anchors {
            top: parent.top
            right: parent.right
            margins: 6
        }
        size: 24
        iconSize: 15
        icon: "close"
        iconColor: Theme.subtext
        opacity: root.hovered ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.fast
            }
        }
        onClicked: root.notif.dismiss()
    }
}
