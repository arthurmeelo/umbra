import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    required property var modelData
    readonly property bool tinted: Wallpaper.path.startsWith(Quickshell.shellDir + "/assets/")

    screen: modelData
    exclusionMode: ExclusionMode.Ignore
    color: Theme.base
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "umbra-background"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Image {
        id: img

        readonly property bool portrait: height > width
        readonly property string portraitPath: Wallpaper.path.replace(/(\.\w+)$/, "-portrait$1")
        property string missing: ""

        visible: !root.tinted
        anchors.fill: parent
        source: "file://" + (portrait && missing !== portraitPath ? portraitPath : Wallpaper.path)
        onStatusChanged: {
            if (status === Image.Error && source.toString().endsWith(portraitPath)) {
                missing = portraitPath;
            }
        }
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

    MultiEffect {
        anchors.fill: img
        visible: root.tinted
        source: img
        opacity: img.opacity
        colorization: 1
        colorizationColor: Theme.accent
        brightness: 0.04
    }

}
