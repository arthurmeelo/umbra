import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets

ColumnLayout {
    id: root

    spacing: 4

    Rectangle {
        Layout.fillWidth: true
        Layout.bottomMargin: 6
        implicitHeight: 38
        radius: Theme.radiusSm
        color: Theme.alpha(Theme.text, 0.045)
        border.width: 1
        border.color: input.activeFocus ? Theme.alpha(Theme.accent, 0.6) : "transparent"

        Icon {
            id: plus
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: "add"
            size: 17
            color: input.activeFocus ? Theme.accent : Theme.muted
        }
        TextInput {
            id: input
            anchors {
                left: plus.right
                leftMargin: 8
                right: parent.right
                rightMargin: 12
                verticalCenter: parent.verticalCenter
            }
            color: Theme.text
            selectionColor: Theme.alpha(Theme.accent, 0.4)
            font.family: Theme.font
            font.pixelSize: Theme.textSm
            clip: true
            onAccepted: {
                Tasks.add(text);
                text = "";
            }
            Label {
                visible: !input.text
                anchors.verticalCenter: parent.verticalCenter
                text: "Nova tarefa"
                color: Theme.muted
                font.pixelSize: Theme.textSm
                font.weight: Font.Normal
            }
        }
    }

    Label {
        visible: Tasks.items.length === 0
        Layout.fillWidth: true
        Layout.preferredHeight: 60
        horizontalAlignment: Text.AlignHCenter
        text: "Nenhuma tarefa"
        color: Theme.muted
        font.pixelSize: Theme.textSm
        font.weight: Font.Normal
    }

    Repeater {
        model: Tasks.items.map((t, i) => ({
                    task: t,
                    index: i
                })).sort((a, b) => a.task.done - b.task.done)

        MouseArea {
            id: row
            required property var modelData
            readonly property bool done: modelData.task.done

            Layout.fillWidth: true
            implicitHeight: Math.max(36, text.implicitHeight + 16)
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Tasks.toggle(modelData.index)

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusSm
                color: row.containsMouse ? Theme.alpha(Theme.text, 0.05) : "transparent"
            }
            Rectangle {
                id: box
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                radius: 5
                color: row.done ? Theme.accent : "transparent"
                border.width: row.done ? 0 : 1.5
                border.color: Theme.muted
                Icon {
                    anchors.centerIn: parent
                    visible: row.done
                    text: "check"
                    size: 13
                    color: Theme.accentInk
                }
            }
            Label {
                id: text
                anchors {
                    left: box.right
                    leftMargin: 10
                    right: del.left
                    rightMargin: 6
                    verticalCenter: parent.verticalCenter
                }
                text: row.modelData.task.content
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.pixelSize: Theme.textSm
                font.weight: Font.Normal
                font.strikeout: row.done
                color: row.done ? Theme.muted : Theme.text
            }
            IconButton {
                id: del
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                size: 26
                iconSize: 15
                icon: "delete"
                iconColor: Theme.muted
                opacity: row.containsMouse ? 1 : 0
                onClicked: Tasks.remove(row.modelData.index)
            }
        }
    }
}
