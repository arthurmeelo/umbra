import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
    required property var modelData

    screen: modelData
    visible: Ui.panelScreen !== "" || Ui.devScreen !== ""
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "umbra-catcher"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: {
            Ui.closePanel();
            Ui.closeDev();
        }
    }
}
