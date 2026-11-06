import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets

ColumnLayout {
    id: root

    property string filter: ""

    function when(ts) {
        const d = new Date(ts * 1000), now = new Date();
        if (d.toDateString() === now.toDateString())
            return Qt.formatTime(d, "HH:mm");
        const yesterday = new Date(now - 86400000);
        return d.toDateString() === yesterday.toDateString() ? "ontem" : Qt.formatDate(d, "dd/MM");
    }

    spacing: 6

    ColumnLayout {
        visible: WhatsApp.state !== "ready"
        Layout.fillWidth: true
        Layout.topMargin: 8
        spacing: 12

        Rectangle {
            visible: WhatsApp.state === "qr" && WhatsApp.qr !== ""
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 196
            implicitHeight: 196
            radius: Theme.radiusSm
            color: "white"
            Image {
                anchors.fill: parent
                anchors.margins: 8
                source: WhatsApp.qr
                cache: false
                smooth: false
            }
        }
        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: WhatsApp.state === "qr" ? "No celular: WhatsApp › Aparelhos conectados › Conectar um aparelho, e aponte para o código" : WhatsApp.state === "loggedout" ? "Sessão encerrada, gerando um novo código…" : "Conectando ao WhatsApp…"
            color: Theme.subtext
            font.pixelSize: Theme.textSm
            font.weight: Font.Normal
        }
    }

    ColumnLayout {
        visible: WhatsApp.state === "ready" && !WhatsApp.current
        Layout.fillWidth: true
        spacing: 2

        Rectangle {
            Layout.fillWidth: true
            Layout.bottomMargin: 6
            implicitHeight: 36
            radius: Theme.radiusSm
            color: Theme.alpha(Theme.text, 0.045)
            border.width: 1
            border.color: search.activeFocus ? Theme.alpha(Theme.accent, 0.6) : "transparent"
            Icon {
                id: searchIcon
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: "search"
                size: 16
                color: Theme.muted
            }
            TextInput {
                id: search
                anchors {
                    left: searchIcon.right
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
                onTextChanged: root.filter = text.toLowerCase()
                Keys.onReturnPressed: {
                    const first = list.model[0];
                    if (first)
                        WhatsApp.open(first.jid);
                }
                Label {
                    visible: !search.text
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Buscar conversa"
                    color: Theme.muted
                    font.pixelSize: Theme.textSm
                    font.weight: Font.Normal
                }
            }
        }

        Label {
            visible: WhatsApp.chats.length === 0
            Layout.fillWidth: true
            Layout.preferredHeight: 60
            horizontalAlignment: Text.AlignHCenter
            text: "Sincronizando conversas…"
            color: Theme.muted
            font.pixelSize: Theme.textSm
            font.weight: Font.Normal
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 420)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: WhatsApp.chats.filter(c => !root.filter || c.name.toLowerCase().includes(root.filter))
            delegate: MouseArea {
                id: chat
                required property var modelData
                width: ListView.view.width
                height: 50
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: WhatsApp.open(modelData.jid)

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusSm
                    color: chat.containsMouse ? Theme.alpha(Theme.text, 0.05) : "transparent"
                }
                Rectangle {
                    id: avatar
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    radius: 16
                    color: Theme.alpha(chat.modelData.unread ? Theme.accent : Theme.text, chat.modelData.unread ? 0.2 : 0.06)
                    Label {
                        anchors.centerIn: parent
                        visible: !chat.modelData.group
                        text: (chat.modelData.name.match(/[\p{L}\d]/u) ?? ["?"])[0].toUpperCase()
                        color: chat.modelData.unread ? Theme.accent : Theme.subtext
                        font.pixelSize: Theme.textMd
                    }
                    Icon {
                        anchors.centerIn: parent
                        visible: chat.modelData.group
                        text: "group"
                        size: 17
                        color: chat.modelData.unread ? Theme.accent : Theme.subtext
                    }
                }
                Column {
                    anchors {
                        left: avatar.right
                        leftMargin: 12
                        right: meta.left
                        rightMargin: 10
                        verticalCenter: parent.verticalCenter
                    }
                    Label {
                        width: parent.width
                        text: chat.modelData.name
                        font.pixelSize: Theme.textSm
                        font.weight: chat.modelData.unread ? Font.DemiBold : Font.Medium
                    }
                    Label {
                        width: parent.width
                        text: (chat.modelData.lastMe ? "você: " : "") + chat.modelData.last.replace(/\s+/g, " ")
                        color: chat.modelData.unread ? Theme.subtext : Theme.muted
                        font.pixelSize: Theme.textXs
                        font.weight: Font.Normal
                    }
                }
                Column {
                    id: meta
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Label {
                        anchors.right: parent.right
                        text: root.when(chat.modelData.time)
                        color: chat.modelData.unread ? Theme.accent : Theme.muted
                        font.family: Theme.mono
                        font.pixelSize: Theme.textXs
                    }
                    Rectangle {
                        anchors.right: parent.right
                        visible: chat.modelData.unread > 0
                        width: Math.max(18, badge.implicitWidth + 10)
                        height: 18
                        radius: 9
                        color: Theme.accent
                        Label {
                            id: badge
                            anchors.centerIn: parent
                            text: chat.modelData.unread
                            color: Theme.accentInk
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }

    ColumnLayout {
        visible: WhatsApp.state === "ready" && WhatsApp.current !== ""
        Layout.fillWidth: true
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            IconButton {
                icon: "arrow_back"
                iconColor: Theme.subtext
                onClicked: WhatsApp.close()
            }
            Label {
                Layout.fillWidth: true
                text: WhatsApp.currentChat?.name ?? ""
                font.pixelSize: Theme.textMd
            }
        }

        ListView {
            id: thread
            Layout.fillWidth: true
            Layout.preferredHeight: 380
            clip: true
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
            model: WhatsApp.messages
            onCountChanged: Qt.callLater(positionViewAtEnd)
            onVisibleChanged: if (visible)
                Qt.callLater(positionViewAtEnd)

            delegate: Item {
                id: msg
                required property var modelData
                required property int index
                readonly property var prev: index > 0 ? WhatsApp.messages[index - 1] : null
                readonly property bool showSender: !!modelData.sender && (!prev || prev.sender !== modelData.sender || prev.fromMe)

                width: ListView.view.width
                height: bubble.height + (prev && prev.fromMe !== modelData.fromMe ? 6 : 0)

                Rectangle {
                    id: bubble
                    anchors.bottom: parent.bottom
                    x: msg.modelData.fromMe ? parent.width - width : 0
                    width: Math.min(Math.max(body.implicitWidth, sender.implicitWidth, stamp.implicitWidth + 40) + 24, parent.width * 0.78)
                    height: body.implicitHeight + (msg.showSender ? 18 : 0) + 26
                    radius: 14
                    color: msg.modelData.fromMe ? Theme.alpha(Theme.accent, 0.2) : Theme.alpha(Theme.text, 0.06)

                    Label {
                        id: sender
                        visible: msg.showSender
                        x: 12
                        y: 8
                        text: msg.modelData.sender ?? ""
                        color: Theme.accent
                        font.pixelSize: Theme.textXs
                    }
                    Text {
                        id: body
                        x: 12
                        y: msg.showSender ? 26 : 8
                        width: Math.min(implicitWidth, bubble.parent.width * 0.78 - 24)
                        text: msg.modelData.text
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        color: msg.modelData.text.startsWith("[") ? Theme.subtext : Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.textSm
                    }
                    Label {
                        id: stamp
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 5
                        text: Qt.formatTime(new Date(msg.modelData.time * 1000), "HH:mm")
                        color: Theme.muted
                        font.family: Theme.mono
                        font.pixelSize: 9
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.max(40, reply.implicitHeight + 20)
            radius: 20
            color: Theme.alpha(Theme.text, 0.045)
            border.width: 1
            border.color: reply.activeFocus ? Theme.alpha(Theme.accent, 0.6) : "transparent"

            TextEdit {
                id: reply
                anchors {
                    left: parent.left
                    leftMargin: 16
                    right: sendButton.left
                    rightMargin: 8
                    verticalCenter: parent.verticalCenter
                }
                wrapMode: TextEdit.Wrap
                color: Theme.text
                selectionColor: Theme.alpha(Theme.accent, 0.4)
                font.family: Theme.font
                font.pixelSize: Theme.textSm
                Keys.onPressed: e => {
                    if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier)) {
                        sendButton.clicked(null);
                        e.accepted = true;
                    } else if (e.key === Qt.Key_Escape) {
                        WhatsApp.close();
                        e.accepted = true;
                    }
                }
                Label {
                    visible: !reply.text
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Mensagem"
                    color: Theme.muted
                    font.pixelSize: Theme.textSm
                    font.weight: Font.Normal
                }
            }
            IconButton {
                id: sendButton
                anchors.right: parent.right
                anchors.rightMargin: 5
                anchors.verticalCenter: parent.verticalCenter
                icon: "send"
                filled: true
                iconColor: reply.text.trim() ? Theme.accent : Theme.muted
                onClicked: {
                    WhatsApp.send(reply.text);
                    reply.text = "";
                }
            }
        }

        Connections {
            target: WhatsApp
            function onCurrentChanged() {
                reply.text = "";
                if (WhatsApp.current)
                    reply.forceActiveFocus();
            }
        }
    }
}
