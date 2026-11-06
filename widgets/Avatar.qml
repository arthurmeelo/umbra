import QtQuick
import QtQuick.Effects
import qs.config
import qs.services

Rectangle {
    id: root

    property string jid
    property string name
    property bool group: false
    property bool highlight: false
    property string source: jid ? WhatsApp.avatar(jid) : ""

    width: 32
    height: 32
    radius: width / 2
    color: Theme.alpha(highlight ? Theme.accent : Theme.text, highlight ? 0.2 : 0.06)

    Label {
        anchors.centerIn: parent
        visible: !root.group && pic.status !== Image.Ready
        text: (root.name.match(/[\p{L}\d]/u) ?? ["?"])[0].toUpperCase()
        color: root.highlight ? Theme.accent : Theme.subtext
        font.pixelSize: root.width * 0.42
    }
    Icon {
        anchors.centerIn: parent
        visible: root.group && pic.status !== Image.Ready
        text: "group"
        size: root.width * 0.52
        color: root.highlight ? Theme.accent : Theme.subtext
    }

    Image {
        id: pic
        anchors.fill: parent
        visible: false
        source: root.source
        sourceSize: Qt.size(root.width * 2, root.height * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle {
        id: mask
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: true
    }
    MultiEffect {
        anchors.fill: parent
        visible: pic.status === Image.Ready
        source: pic
        maskEnabled: true
        maskSource: mask
    }
}
