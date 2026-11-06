import QtQuick
import Quickshell.Networking
import qs.config
import qs.services
import qs.widgets

Column {
    id: root

    property var asking: null

    spacing: 2

    Label {
        visible: !Net.wifiOn || Net.networks.length === 0
        width: parent.width
        height: 38
        horizontalAlignment: Text.AlignHCenter
        text: Net.wifiOn ? "Procurando redes…" : "Wi-Fi desligado"
        color: Theme.muted
        font.pixelSize: Theme.textSm
    }

    Repeater {
        model: Net.wifiOn ? Net.networks.slice(0, 8) : []

        Column {
            id: entry
            required property var modelData
            readonly property bool secured: modelData.security !== WifiSecurityType.Open

            width: root.width

            ListRow {
                width: parent.width
                icon: entry.modelData.signalStrength > 0.66 ? "wifi" : entry.modelData.signalStrength > 0.33 ? "wifi_2_bar" : "wifi_1_bar"
                text: entry.modelData.name
                current: entry.modelData.connected
                busy: entry.modelData.stateChanging
                detail: entry.modelData.known ? "salva" : entry.secured ? "protegida" : "aberta"
                onClicked: {
                    const n = entry.modelData;
                    if (n.connected)
                        n.disconnect();
                    else if (n.known || !entry.secured)
                        n.connect();
                    else
                        root.asking = root.asking === n ? null : n;
                }
            }

            Rectangle {
                visible: root.asking === entry.modelData
                width: parent.width
                height: visible ? 36 : 0
                radius: Theme.radiusSm
                color: Theme.raised
                border.width: 1
                border.color: psk.activeFocus ? Theme.accent : Theme.line

                TextInput {
                    id: psk
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    color: Theme.text
                    selectionColor: Theme.alpha(Theme.accent, 0.4)
                    font.family: Theme.font
                    font.pixelSize: Theme.textSm
                    onVisibleChanged: {
                        text = "";
                        if (visible)
                            forceActiveFocus();
                    }
                    onAccepted: {
                        entry.modelData.connectWithPsk(text);
                        root.asking = null;
                    }

                    Label {
                        visible: !psk.text
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Senha"
                        color: Theme.muted
                        font.pixelSize: Theme.textSm
                    }
                }
            }
        }
    }
}
