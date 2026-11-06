import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    required property var modelData

    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.base
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "umbra-background"

    Image {
        id: img
        readonly property bool portrait: height > width
        readonly property string portraitPath: Wallpaper.path.replace(/(\.\w+)$/, "-portrait$1")
        property string missing: ""

        anchors.fill: parent
        source: "file://" + (portrait && missing !== portraitPath ? portraitPath : Wallpaper.path)
        onStatusChanged: if (status === Image.Error && source.toString().endsWith(portraitPath))
            missing = portraitPath
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(parent.width, parent.height)
        asynchronous: true
        cache: false
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.slow
                easing.type: Easing.OutCubic
            }
        }
    }
}
