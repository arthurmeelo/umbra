import QtQuick
import qs.config

Text {
    property real size: 18
    property bool filled: false

    font.family: Theme.icons
    font.pixelSize: size
    font.variableAxes: ({
            "FILL": filled ? 1 : 0,
            "wght": 400,
            "opsz": Math.min(48, Math.max(20, size))
        })
    color: Theme.text
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter
    renderType: Text.NativeRendering
}
