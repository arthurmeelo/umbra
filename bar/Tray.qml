import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.config

Row {
    id: root

    required property QsWindow window

    spacing: 2

    Repeater {
        model: SystemTray.items

        MouseArea {
            id: item
            required property SystemTrayItem modelData

            width: 26
            height: Theme.barHeight
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: e => {
                if (e.button === Qt.MiddleButton)
                    modelData.secondaryActivate();
                else if (e.button === Qt.RightButton || modelData.onlyMenu)
                    menu.open();
                else
                    modelData.activate();
            }

            IconImage {
                anchors.centerIn: parent
                implicitSize: 16
                source: item.modelData.icon
                opacity: item.containsMouse ? 1 : 0.72
                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.fast
                    }
                }
            }

            QsMenuAnchor {
                id: menu
                menu: item.modelData.menu
                anchor.window: root.window
                anchor.rect: root.window.contentItem.mapFromItem(item, 0, item.height, item.width, 1)
            }
        }
    }
}
