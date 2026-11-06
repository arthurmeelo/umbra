import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets

ColumnLayout {
    id: root

    property string filter: ""
    property bool archived: false
    property bool stickersOpen: false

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

        RowLayout {
            Layout.fillWidth: true
            visible: root.archived
            spacing: 6
            IconButton {
                icon: "arrow_back"
                iconColor: Theme.subtext
                onClicked: root.archived = false
            }
            Label {
                Layout.fillWidth: true
                text: "Arquivadas"
                font.pixelSize: Theme.textMd
            }
        }

        MouseArea {
            visible: !root.archived && !root.filter && WhatsApp.archivedCount > 0
            Layout.fillWidth: true
            implicitHeight: 40
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.archived = true
            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusSm
                color: parent.containsMouse ? Theme.alpha(Theme.text, 0.05) : "transparent"
            }
            Icon {
                id: archiveIcon
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                text: "archive"
                size: 18
                color: Theme.subtext
            }
            Label {
                anchors.left: archiveIcon.right
                anchors.leftMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                text: "Arquivadas"
                font.pixelSize: Theme.textSm
            }
            Label {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: WhatsApp.archivedCount
                color: Theme.muted
                font.family: Theme.mono
                font.pixelSize: Theme.textXs
            }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 420)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: WhatsApp.chats.filter(c => root.filter ? c.name.toLowerCase().includes(root.filter) : !!c.archived === root.archived)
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
                Avatar {
                    id: avatar
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    jid: chat.modelData.jid
                    name: chat.modelData.name
                    group: chat.modelData.group
                    highlight: chat.modelData.unread > 0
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
            Avatar {
                width: 28
                height: 28
                jid: WhatsApp.current
                name: WhatsApp.currentChat?.name ?? ""
                group: WhatsApp.currentChat?.group ?? false
            }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 4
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
            property string firstId: ""
            property string lastId: ""
            onCountChanged: {
                const msgs = WhatsApp.messages;
                const first = msgs[0]?.id ?? "", last = msgs[msgs.length - 1]?.id ?? "";
                const anchor = msgs.findIndex(m => m.id === firstId);
                const prepended = firstId && last === lastId && anchor > 0;
                firstId = first;
                lastId = last;
                Qt.callLater(() => prepended ? positionViewAtIndex(anchor, ListView.Beginning) : positionViewAtEnd());
            }
            onContentYChanged: if (atYBeginning && count >= WhatsApp.limit && !WhatsApp.loadingOlder && moving)
                WhatsApp.loadOlder()

            header: Label {
                width: ListView.view.width
                height: WhatsApp.loadingOlder ? 28 : 0
                visible: WhatsApp.loadingOlder
                horizontalAlignment: Text.AlignHCenter
                text: "Carregando mensagens antigas…"
                color: Theme.muted
                font.pixelSize: Theme.textXs
            }

            delegate: Item {
                id: msg
                required property var modelData
                required property int index
                readonly property var prev: index > 0 ? WhatsApp.messages[index - 1] : null
                readonly property bool showSender: !!modelData.sender && (!prev || prev.sender !== modelData.sender || prev.fromMe)
                readonly property string kind: modelData.kind || "text"
                readonly property bool visual: kind === "image" || kind === "video" || kind === "sticker"
                readonly property string path: WhatsApp.media[modelData.id] || modelData.path || ""
                readonly property real maxW: ListView.view.width * 0.78

                width: ListView.view.width
                height: bubble.height + (prev && prev.fromMe !== modelData.fromMe ? 6 : 0)

                Component.onCompleted: if (kind === "image" || kind === "sticker")
                    WhatsApp.fetch(modelData)

                Rectangle {
                    id: bubble
                    anchors.bottom: parent.bottom
                    x: msg.modelData.fromMe ? parent.width - width : 0
                    width: Math.min(Math.max(content.implicitWidth, stamp.implicitWidth + 30) + 16, msg.maxW)
                    height: content.implicitHeight + 26
                    radius: 14
                    color: msg.kind === "sticker" ? "transparent" : msg.modelData.fromMe ? Theme.alpha(Theme.accent, 0.2) : Theme.alpha(Theme.text, 0.06)

                    Column {
                        id: content
                        x: 8
                        y: 8
                        spacing: 6

                        Label {
                            visible: msg.showSender
                            leftPadding: 4
                            text: msg.modelData.sender ?? ""
                            color: Theme.accent
                            font.pixelSize: Theme.textXs
                        }

                        Item {
                            visible: msg.visual
                            readonly property real ratio: pic.implicitWidth > 0 ? pic.implicitHeight / pic.implicitWidth : 0.75
                            width: msg.kind === "sticker" ? 120 : Math.min(240, msg.maxW - 16)
                            height: visible ? Math.min(width * ratio, 300) : 0
                            AnimatedImage {
                                id: pic
                                anchors.fill: parent
                                playing: msg.kind === "sticker" && visible
                                source: msg.visual ? (msg.path && msg.kind !== "video" ? "file://" + msg.path : msg.modelData.thumb ? "file://" + msg.modelData.thumb : "") : ""
                                fillMode: msg.kind === "sticker" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                asynchronous: true
                            }
                            Rectangle {
                                anchors.fill: parent
                                visible: pic.status !== Image.Ready
                                radius: 10
                                color: Theme.alpha(Theme.text, 0.05)
                                Icon {
                                    anchors.centerIn: parent
                                    text: msg.kind === "video" ? "movie" : "image"
                                    color: Theme.muted
                                }
                            }
                            Rectangle {
                                visible: msg.kind === "video"
                                anchors.centerIn: parent
                                width: 44
                                height: 44
                                radius: 22
                                color: Theme.alpha(Theme.base, 0.6)
                                Icon {
                                    anchors.centerIn: parent
                                    text: "play_arrow"
                                    filled: true
                                    size: 26
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WhatsApp.openMedia(msg.modelData)
                            }
                        }

                        Row {
                            visible: msg.kind === "audio"
                            spacing: 8
                            IconButton {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: WhatsApp.playing === msg.modelData.id && !WhatsApp.audioPaused ? "pause" : WhatsApp.pendingPlay === msg.modelData.id ? "downloading" : "play_arrow"
                                filled: true
                                iconColor: Theme.accent
                                onClicked: WhatsApp.toggleAudio(msg.modelData)
                            }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(170, msg.maxW - 110)
                                height: 4
                                radius: 2
                                color: Theme.alpha(Theme.text, 0.12)
                                Rectangle {
                                    width: parent.width * (WhatsApp.playing === msg.modelData.id ? WhatsApp.playPosition : 0)
                                    height: parent.height
                                    radius: 2
                                    color: Theme.accent
                                }
                            }
                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                text: `${Math.floor((msg.modelData.dur || 0) / 60)}:${String((msg.modelData.dur || 0) % 60).padStart(2, "0")}`
                                color: Theme.subtext
                                font.family: Theme.mono
                                font.pixelSize: Theme.textXs
                            }
                        }

                        MouseArea {
                            visible: msg.kind === "document"
                            width: Math.min(docRow.implicitWidth, msg.maxW - 16)
                            height: visible ? 36 : 0
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WhatsApp.openMedia(msg.modelData)
                            Row {
                                id: docRow
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8
                                Icon {
                                    text: "description"
                                    color: Theme.accent
                                }
                                Label {
                                    width: Math.min(implicitWidth, msg.maxW - 60)
                                    text: msg.modelData.file || "Arquivo"
                                    font.pixelSize: Theme.textSm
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
                            font.pixelSize: Theme.textSm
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

        GridView {
            id: stickerGrid
            visible: root.stickersOpen
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? 216 : 0
            clip: true
            cellWidth: width / Math.max(1, Math.floor(width / 76))
            cellHeight: 72
            boundsBehavior: Flickable.StopAtBounds
            model: WhatsApp.stickers
            delegate: MouseArea {
                id: cell
                required property var modelData
                readonly property string path: WhatsApp.media[modelData.id] || modelData.path || ""
                width: GridView.view.cellWidth
                height: GridView.view.cellHeight
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    WhatsApp.sendSticker(modelData);
                    root.stickersOpen = false;
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 3
                    radius: Theme.radiusSm
                    color: cell.containsMouse ? Theme.alpha(Theme.accent, 0.14) : "transparent"
                }
                AnimatedImage {
                    anchors.fill: parent
                    anchors.margins: 8
                    source: cell.path ? "file://" + cell.path : ""
                    fillMode: Image.PreserveAspectFit
                    playing: cell.containsMouse
                    asynchronous: true
                }
            }
            Label {
                anchors.centerIn: parent
                visible: WhatsApp.stickers.length === 0
                text: "Nenhuma figurinha ainda"
                color: Theme.muted
                font.pixelSize: Theme.textSm
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.max(40, reply.implicitHeight + 20)
            radius: 20
            color: Theme.alpha(Theme.text, 0.045)
            border.width: 1
            border.color: reply.activeFocus ? Theme.alpha(Theme.accent, 0.6) : "transparent"

            IconButton {
                id: stickerButton
                anchors.left: parent.left
                anchors.leftMargin: 5
                anchors.verticalCenter: parent.verticalCenter
                icon: "sentiment_satisfied"
                iconColor: root.stickersOpen ? Theme.accent : Theme.subtext
                onClicked: {
                    root.stickersOpen = !root.stickersOpen;
                    if (root.stickersOpen)
                        WhatsApp.loadStickers();
                }
            }
            TextEdit {
                id: reply
                anchors {
                    left: stickerButton.right
                    leftMargin: 6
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
                root.stickersOpen = false;
                if (WhatsApp.current)
                    reply.forceActiveFocus();
            }
        }
    }
}
