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

    component Field: Rectangle {
        property alias input: field
        property alias placeholder: hint.text
        signal accepted

        Layout.fillWidth: true
        implicitHeight: 38
        radius: Theme.radiusSm
        color: Theme.alpha(Theme.text, 0.045)
        border.width: 1
        border.color: field.activeFocus ? Theme.alpha(Theme.accent, 0.6) : "transparent"
        TextInput {
            id: field
            anchors {
                left: parent.left
                leftMargin: 12
                right: parent.right
                rightMargin: 12
                verticalCenter: parent.verticalCenter
            }
            color: Theme.text
            selectionColor: Theme.alpha(Theme.accent, 0.4)
            font.family: Theme.font
            font.pixelSize: Theme.textSm
            clip: true
            onAccepted: parent.accepted()
            Label {
                id: hint
                visible: !field.text
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.muted
                font.pixelSize: Theme.textSm
                font.weight: Font.Normal
            }
        }
        TapHandler {
            onTapped: {
                Ui.panelPinned = true;
                field.forceActiveFocus();
            }
        }
    }

    component Button: MouseArea {
        property string text
        Layout.fillWidth: true
        implicitHeight: 38
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusSm
            color: parent.containsMouse ? Qt.lighter(Theme.accent, 1.08) : Theme.accent
        }
        Label {
            anchors.centerIn: parent
            text: parent.text
            color: Theme.accentInk
            font.pixelSize: Theme.textSm
            font.weight: Font.DemiBold
        }
    }

    ColumnLayout {
        visible: Instagram.state !== "ready"
        Layout.fillWidth: true
        Layout.topMargin: 8
        spacing: 10

        Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: Instagram.state === "twofactor" ? "Digite o código de verificação em duas etapas" : Instagram.state === "challenge" ? "O Instagram mandou um código para confirmar que é você" : Instagram.state === "loggedout" ? "Entre com sua conta do Instagram" : "Conectando ao Instagram…"
            color: Theme.subtext
            font.pixelSize: Theme.textSm
            font.weight: Font.Normal
        }
        Label {
            visible: !!Instagram.reason && (Instagram.state === "loggedout" || Instagram.state === "offline")
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: Instagram.reason
            color: Theme.red
            font.pixelSize: Theme.textXs
        }

        Field {
            id: userField
            visible: Instagram.state === "loggedout"
            placeholder: "Usuário"
            onAccepted: passField.input.forceActiveFocus()
        }
        Field {
            id: passField
            visible: Instagram.state === "loggedout"
            placeholder: "Senha"
            input.echoMode: TextInput.Password
            onAccepted: loginButton.clicked(null)
        }
        Button {
            id: loginButton
            visible: Instagram.state === "loggedout"
            text: "Entrar"
            onClicked: {
                if (!userField.input.text || !passField.input.text)
                    return;
                Instagram.login(userField.input.text, passField.input.text);
                passField.input.text = "";
            }
        }

        Field {
            id: codeField
            visible: Instagram.state === "twofactor" || Instagram.state === "challenge"
            placeholder: "Código"
            input.inputMethodHints: Qt.ImhDigitsOnly
            onAccepted: codeButton.clicked(null)
        }
        Button {
            id: codeButton
            visible: codeField.visible
            text: "Confirmar"
            onClicked: {
                Instagram.sendCode(codeField.input.text);
                codeField.input.text = "";
            }
        }

        Label {
            visible: Instagram.state === "loggedout"
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: "A senha vai direto para o Instagram e não é guardada; só a sessão fica salva neste PC."
            color: Theme.muted
            font.pixelSize: Theme.textXs
            font.weight: Font.Normal
        }
    }

    ColumnLayout {
        visible: Instagram.state === "ready" && !Instagram.current
        Layout.fillWidth: true
        spacing: 2

        Label {
            visible: Instagram.pausedUntil * 1000 > Date.now()
            Layout.fillWidth: true
            Layout.bottomMargin: 6
            wrapMode: Text.WordWrap
            text: "O Instagram pediu uma pausa; as mensagens voltam a atualizar às " + Qt.formatTime(new Date(Instagram.pausedUntil * 1000), "HH:mm")
            color: Theme.yellow
            font.pixelSize: Theme.textXs
        }

        Field {
            id: search
            Layout.bottomMargin: 6
            placeholder: "Buscar conversa"
            input.onTextChanged: root.filter = input.text.toLowerCase()
        }

        Label {
            visible: Instagram.threads.length === 0
            Layout.fillWidth: true
            Layout.preferredHeight: 60
            horizontalAlignment: Text.AlignHCenter
            text: "Carregando conversas…"
            color: Theme.muted
            font.pixelSize: Theme.textSm
            font.weight: Font.Normal
        }

        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 420)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: Instagram.threads.filter(t => !root.filter || t.name.toLowerCase().includes(root.filter))
            delegate: MouseArea {
                id: chat
                required property var modelData
                width: ListView.view.width
                height: 50
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Instagram.open(modelData.id)

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusSm
                    color: chat.containsMouse ? Theme.alpha(Theme.text, 0.05) : "transparent"
                }
                Avatar {
                    id: avatar
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    source: chat.modelData.avatar
                    name: chat.modelData.name
                    group: chat.modelData.group
                    highlight: chat.modelData.unread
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
                    spacing: 6
                    Label {
                        anchors.right: parent.right
                        text: root.when(chat.modelData.time)
                        color: chat.modelData.unread ? Theme.accent : Theme.muted
                        font.family: Theme.mono
                        font.pixelSize: Theme.textXs
                    }
                    Rectangle {
                        anchors.right: parent.right
                        visible: chat.modelData.unread
                        width: 8
                        height: 8
                        radius: 4
                        color: Theme.accent
                    }
                }
            }
        }

        MouseArea {
            Layout.alignment: Qt.AlignRight
            Layout.topMargin: 4
            implicitWidth: leave.implicitWidth
            implicitHeight: 22
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Instagram.logout()
            Label {
                id: leave
                anchors.verticalCenter: parent.verticalCenter
                text: "Sair de @" + Instagram.user
                color: parent.containsMouse ? Theme.red : Theme.muted
                font.pixelSize: Theme.textXs
            }
        }
    }

    ColumnLayout {
        visible: Instagram.state === "ready" && Instagram.current !== ""
        Layout.fillWidth: true
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            IconButton {
                icon: "arrow_back"
                iconColor: Theme.subtext
                onClicked: Instagram.close()
            }
            Avatar {
                width: 28
                height: 28
                source: Instagram.currentThread?.avatar ?? ""
                name: Instagram.currentThread?.name ?? ""
                group: Instagram.currentThread?.group ?? false
            }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                text: Instagram.currentThread?.name ?? ""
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
            model: Instagram.messages
            onCountChanged: Qt.callLater(positionViewAtEnd)
            onVisibleChanged: if (visible)
                Qt.callLater(positionViewAtEnd)

            Label {
                anchors.centerIn: parent
                visible: thread.count === 0
                text: "Carregando mensagens…"
                color: Theme.muted
                font.pixelSize: Theme.textSm
            }

            delegate: Item {
                id: msg
                required property var modelData
                required property int index
                readonly property var prev: index > 0 ? Instagram.messages[index - 1] : null
                readonly property bool showSender: !!modelData.sender && Instagram.currentThread?.group && (!prev || prev.sender !== modelData.sender)
                readonly property bool visual: !!modelData.image
                readonly property real maxW: ListView.view.width * 0.78

                width: ListView.view.width
                height: bubble.height + (prev && prev.fromMe !== modelData.fromMe ? 6 : 0)

                Rectangle {
                    id: bubble
                    anchors.bottom: parent.bottom
                    x: msg.modelData.fromMe ? parent.width - width : 0
                    width: Math.min(Math.max(content.implicitWidth, stamp.implicitWidth + 30) + 16, msg.maxW)
                    height: content.implicitHeight + 26
                    radius: 14
                    color: msg.modelData.fromMe ? Theme.alpha(Theme.accent, 0.2) : Theme.alpha(Theme.text, 0.06)

                    Column {
                        id: content
                        x: 8
                        y: 8
                        spacing: 6

                        Label {
                            visible: msg.showSender
                            leftPadding: 4
                            text: msg.modelData.sender
                            color: Theme.accent
                            font.pixelSize: Theme.textXs
                        }

                        Item {
                            visible: msg.visual
                            readonly property real ratio: pic.implicitWidth > 0 ? pic.implicitHeight / pic.implicitWidth : 1
                            width: Math.min(220, msg.maxW - 16)
                            height: visible ? Math.min(width * ratio, 300) : 0
                            AnimatedImage {
                                id: pic
                                anchors.fill: parent
                                source: msg.modelData.image
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                            Rectangle {
                                anchors.fill: parent
                                visible: pic.status !== Image.Ready
                                radius: 10
                                color: Theme.alpha(Theme.text, 0.05)
                                Icon {
                                    anchors.centerIn: parent
                                    text: "image"
                                    color: Theme.muted
                                }
                            }
                            Rectangle {
                                visible: msg.modelData.kind === "video" || msg.modelData.kind === "share"
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 6
                                width: 26
                                height: 26
                                radius: 13
                                color: Theme.alpha(Theme.base, 0.6)
                                Icon {
                                    anchors.centerIn: parent
                                    text: msg.modelData.kind === "video" ? "play_arrow" : "open_in_new"
                                    filled: true
                                    size: 15
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Qt.openUrlExternally(msg.modelData.url || msg.modelData.image)
                            }
                        }

                        Row {
                            visible: msg.modelData.kind === "audio"
                            spacing: 8
                            IconButton {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: Instagram.playing === msg.modelData.id && !Instagram.audioPaused ? "pause" : "play_arrow"
                                filled: true
                                iconColor: Theme.accent
                                onClicked: Instagram.toggleAudio(msg.modelData)
                            }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(170, msg.maxW - 70)
                                height: 4
                                radius: 2
                                color: Theme.alpha(Theme.text, 0.12)
                                Rectangle {
                                    width: parent.width * (Instagram.playing === msg.modelData.id ? Instagram.playPosition : 0)
                                    height: parent.height
                                    radius: 2
                                    color: Theme.accent
                                }
                            }
                        }

                        Text {
                            visible: !!msg.modelData.text
                            leftPadding: 4
                            rightPadding: 4
                            width: Math.min(implicitWidth, msg.maxW - 16)
                            text: msg.modelData.text
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: msg.modelData.text === "❤️" ? 26 : Theme.textSm
                        }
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
                        Instagram.close();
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
                    Instagram.send(reply.text);
                    reply.text = "";
                }
            }
        }

        Connections {
            target: Instagram
            function onCurrentChanged() {
                reply.text = "";
                if (Instagram.current)
                    reply.forceActiveFocus();
            }
        }
    }
}
