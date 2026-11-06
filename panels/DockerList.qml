import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets

ColumnLayout {
    id: root

    spacing: 4

    Label {
        visible: Docker.containers.length === 0
        Layout.fillWidth: true
        Layout.preferredHeight: 60
        horizontalAlignment: Text.AlignHCenter
        text: Docker.available ? "Nenhum container" : "Docker não está rodando"
        color: Theme.muted
        font.pixelSize: Theme.textSm
        font.weight: Font.Normal
    }

    Repeater {
        model: Docker.projects

        ColumnLayout {
            id: group
            required property string modelData
            readonly property var items: Docker.containers.filter(c => c.project === modelData)

            Layout.fillWidth: true
            Layout.bottomMargin: 6
            spacing: 2

            Label {
                Layout.leftMargin: 4
                text: `${group.modelData}  ·  ${group.items.filter(c => c.state === "running").length}/${group.items.length}`
                color: Theme.subtext
                font.family: Theme.mono
                font.pixelSize: Theme.textXs
            }

            Repeater {
                model: group.items

                MouseArea {
                    id: row
                    required property var modelData
                    readonly property bool up: modelData.state === "running"
                    readonly property bool warn: /unhealthy|restarting|starting/.test(modelData.status) || modelData.state === "restarting"

                    Layout.fillWidth: true
                    implicitHeight: 42
                    hoverEnabled: true

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radiusSm
                        color: row.containsMouse ? Theme.alpha(Theme.text, 0.05) : "transparent"
                    }

                    Rectangle {
                        id: dot
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 7
                        height: 7
                        radius: 3.5
                        color: row.warn ? Theme.yellow : row.up ? Theme.green : Theme.line
                    }

                    Column {
                        anchors {
                            left: dot.right
                            leftMargin: 12
                            right: buttons.left
                            rightMargin: 8
                            verticalCenter: parent.verticalCenter
                        }
                        Label {
                            width: parent.width
                            text: row.modelData.name.replace(row.modelData.project + "-", "")
                            color: row.up ? Theme.text : Theme.subtext
                            font.pixelSize: Theme.textSm
                        }
                        Label {
                            width: parent.width
                            text: [row.modelData.status.toLowerCase(), row.modelData.ports ? ":" + row.modelData.ports.split(" ").join(" :") : ""].filter(s => s).join("  ·  ")
                            color: Theme.muted
                            font.pixelSize: Theme.textXs
                            font.weight: Font.Normal
                        }
                    }

                    Row {
                        id: buttons
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: row.containsMouse ? 1 : 0.35
                        IconButton {
                            visible: row.up
                            size: 26
                            iconSize: 16
                            icon: "terminal"
                            iconColor: Theme.subtext
                            onClicked: Docker.shell(row.modelData)
                        }
                        IconButton {
                            size: 26
                            iconSize: 16
                            icon: "article"
                            iconColor: Theme.subtext
                            onClicked: Docker.logs(row.modelData)
                        }
                        IconButton {
                            visible: row.up
                            size: 26
                            iconSize: 16
                            icon: "restart_alt"
                            iconColor: Theme.subtext
                            onClicked: Docker.act("restart", row.modelData)
                        }
                        IconButton {
                            size: 26
                            iconSize: 16
                            icon: row.up ? "stop" : "play_arrow"
                            filled: true
                            iconColor: row.up ? Theme.subtext : Theme.accent
                            onClicked: Docker.act(row.up ? "stop" : "start", row.modelData)
                        }
                    }
                }
            }
        }
    }
}
