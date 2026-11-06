import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.panels
import qs.widgets

PanelWindow {
    id: root

    required property var modelData
    readonly property bool open: Ui.devScreen === modelData.name
    readonly property real fullHeight: Math.min(body.implicitHeight + 40, modelData.height * 0.86)

    screen: modelData
    visible: open || sheet.height > 0
    anchors.top: true
    anchors.left: true
    margins.left: Theme.frameRadius
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: Math.min(modelData.width - 2 * Theme.frameRadius - 24, 520)
    implicitHeight: fullHeight
    color: "transparent"
    mask: Region {
        item: sheet
    }
    WlrLayershell.namespace: "umbra-dev"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open && Ui.devPinned ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Binding {
        target: Docker
        property: "watching"
        value: true
        when: root.open
    }
    Binding {
        target: Dev
        property: "watching"
        value: true
        when: root.open
    }

    readonly property bool wantsGrab: open && Ui.devPinned
    property bool grabbing: false
    onWantsGrabChanged: wantsGrab ? grabDelay.restart() : (grabDelay.stop(), grabbing = false)
    Timer {
        id: grabDelay
        interval: 250
        onTriggered: root.grabbing = root.wantsGrab
    }
    HyprlandFocusGrab {
        active: root.grabbing
        windows: [root]
        onCleared: Ui.closeDev()
    }

    Timer {
        id: leave
        interval: Ui.devPinned ? 3500 : 600
        onTriggered: if (!hover.hovered && root.open)
            Ui.closeDev()
    }
    Connections {
        target: Ui
        function onDevScreenChanged() {
            leave.stop();
            if (root.open && Ui.devPinned)
                leave.restart();
        }
    }

    function ago(t) {
        const s = Date.now() / 1000 - t;
        return s < 3600 ? Math.max(1, Math.round(s / 60)) + "min" : s < 86400 ? Math.round(s / 3600) + "h" : Math.round(s / 86400) + "d";
    }
    function level(v) {
        return v > 0.9 ? Theme.red : v > 0.7 ? Theme.yellow : Theme.accent;
    }

    component Meter: ColumnLayout {
        property string label
        property real value
        property string detail
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            Label {
                text: parent.parent.label
                color: Theme.subtext
                font.pixelSize: Theme.textXs
            }
            Item {
                Layout.fillWidth: true
            }
            Label {
                text: parent.parent.detail
                color: Theme.muted
                font.family: Theme.mono
                font.pixelSize: Theme.textXs
            }
        }
        Rectangle {
            id: track
            Layout.fillWidth: true
            implicitHeight: 3
            radius: 1.5
            color: Theme.line
            Rectangle {
                width: track.width * Math.max(0, Math.min(1, track.parent.value))
                height: parent.height
                radius: parent.radius
                color: root.level(track.parent.value)
                Behavior on width {
                    NumberAnimation {
                        duration: Theme.normal
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }

    component DevRow: MouseArea {
        id: row
        property string title
        property string detail
        property color dot: Theme.line
        default property alias actions: buttons.data
        Layout.fillWidth: true
        implicitHeight: 42
        hoverEnabled: true
        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusSm
            color: row.containsMouse ? Theme.alpha(Theme.text, 0.05) : "transparent"
        }
        Rectangle {
            id: dotMark
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 7
            height: 7
            radius: 3.5
            color: row.dot
        }
        Column {
            anchors {
                left: dotMark.right
                leftMargin: 12
                right: buttons.left
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            Label {
                width: parent.width
                text: row.title
                color: Theme.text
                font.pixelSize: Theme.textSm
            }
            Label {
                width: parent.width
                visible: text !== ""
                text: row.detail
                color: Theme.muted
                font.pixelSize: Theme.textXs
                font.weight: Font.Normal
            }
        }
        Row {
            id: buttons
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            opacity: row.containsMouse ? 1 : 0.35
        }
    }

    component Action: IconButton {
        size: 26
        iconSize: 16
        iconColor: Theme.subtext
    }

    component Empty: Label {
        Layout.fillWidth: true
        Layout.preferredHeight: 60
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
        color: Theme.muted
        font.pixelSize: Theme.textSm
        font.weight: Font.Normal
    }

    Item {
        id: sheet
        width: parent.width
        height: root.open ? root.fullHeight : 0
        clip: true
        Behavior on height {
            NumberAnimation {
                duration: Theme.slow
                easing.type: Easing.OutExpo
            }
        }

        HoverHandler {
            id: hover
            onHoveredChanged: hovered ? leave.stop() : leave.restart()
        }
        TapHandler {
            onTapped: Ui.devPinned = true
        }

        focus: root.open
        Keys.onEscapePressed: Ui.closeDev()

        Rectangle {
            anchors.fill: parent
            radius: 24
            color: Theme.alpha(Theme.mantle, 0.94)
            Rectangle {
                width: parent.width
                height: 24
                color: parent.color
            }
        }

        Light {
            width: root.open ? parent.width : 60
            height: 14
            Behavior on width {
                NumberAnimation {
                    duration: Theme.normal
                    easing.type: Easing.OutExpo
                }
            }
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: 22
            anchors.topMargin: 24
            contentHeight: body.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            ColumnLayout {
                id: body
                width: parent.width
                spacing: 18

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 18
                    Meter {
                        label: "CPU"
                        value: Dev.cpu
                        detail: Math.round(Dev.cpu * 100) + "%"
                    }
                    Meter {
                        label: "Memória"
                        value: Dev.ram
                        detail: Dev.ramText
                    }
                    Meter {
                        label: "Disco"
                        value: Dev.disk
                        detail: Dev.diskText
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14

                        Repeater {
                            model: [
                                {
                                    id: "docker",
                                    label: "Docker",
                                    count: Docker.running
                                },
                                {
                                    id: "ports",
                                    label: "Portas",
                                    count: Dev.ports.length
                                },
                                {
                                    id: "git",
                                    label: "Projetos",
                                    count: Dev.repos.filter(r => r.dirty || r.ahead > 0).length
                                },
                                {
                                    id: "github",
                                    label: "GitHub",
                                    count: Dev.prs.length + Dev.reviews.length
                                },
                                {
                                    id: "procs",
                                    label: "Processos",
                                    count: 0
                                }
                            ]
                            MouseArea {
                                id: tab
                                required property var modelData
                                readonly property bool selected: Ui.devTab === modelData.id
                                implicitWidth: tabLabel.implicitWidth + (count.visible ? count.implicitWidth + 6 : 0)
                                implicitHeight: 28
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Ui.devTab = modelData.id
                                Label {
                                    id: tabLabel
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tab.modelData.label
                                    font.pixelSize: Theme.textMd
                                    font.weight: tab.selected ? Font.DemiBold : Font.Normal
                                    color: tab.selected ? Theme.text : tab.containsMouse ? Theme.subtext : Theme.muted
                                }
                                Label {
                                    id: count
                                    anchors.left: tabLabel.right
                                    anchors.leftMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: tab.modelData.count > 0
                                    text: tab.modelData.count
                                    font.family: Theme.mono
                                    font.pixelSize: Theme.textXs
                                    color: tab.selected ? Theme.accent : Theme.muted
                                }
                                Light {
                                    anchors.top: parent.bottom
                                    width: parent.width
                                    height: 8
                                    bloom: 0.55
                                    contained: true
                                    strength: tab.selected ? 1 : 0
                                }
                            }
                        }
                        Item {
                            Layout.fillWidth: true
                        }
                    }

                    DockerList {
                        visible: Ui.devTab === "docker"
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                    }

                    ColumnLayout {
                        visible: Ui.devTab === "ports"
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 2
                        Empty {
                            visible: Dev.ports.length === 0
                            text: "Nenhuma porta aberta"
                        }
                        Repeater {
                            model: Dev.ports
                            DevRow {
                                required property var modelData
                                title: ":" + modelData.port
                                detail: `${modelData.name} · pid ${modelData.pid}${modelData.local ? "" : " · rede"}`
                                dot: modelData.local ? Theme.green : Theme.yellow
                                onClicked: Dev.openUrl(`http://localhost:${modelData.port}`)
                                cursorShape: Qt.PointingHandCursor
                                Action {
                                    icon: "open_in_new"
                                    onClicked: Dev.openUrl(`http://localhost:${parent.parent.modelData.port}`)
                                }
                                Action {
                                    icon: "close"
                                    onClicked: Dev.kill(parent.parent.modelData.pid)
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        visible: Ui.devTab === "git"
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 2
                        Empty {
                            visible: Dev.repos.length === 0
                            text: "Nenhum repositório em ~/Projects"
                        }
                        Repeater {
                            model: Dev.repos.slice(0, 12)
                            DevRow {
                                required property var modelData
                                title: modelData.name
                                detail: [modelData.branch, modelData.dirty ? modelData.dirty + " alterados" : "", modelData.ahead > 0 ? modelData.ahead + " sem push" : modelData.ahead < 0 ? "sem remoto" : "", modelData.time ? root.ago(modelData.time) : ""].filter(s => s).join("  ·  ")
                                dot: modelData.dirty ? Theme.yellow : modelData.ahead > 0 ? Theme.accent : Theme.line
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Dev.editor(modelData.path);
                                    Ui.closeDev();
                                }
                                Action {
                                    icon: "terminal"
                                    onClicked: {
                                        Dev.terminal(parent.parent.modelData.path);
                                        Ui.closeDev();
                                    }
                                }
                                Action {
                                    icon: "code"
                                    onClicked: {
                                        Dev.editor(parent.parent.modelData.path);
                                        Ui.closeDev();
                                    }
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        visible: Ui.devTab === "github"
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 2
                        Empty {
                            visible: !Dev.ghAvailable || Dev.ghError !== "" || (Dev.prs.length + Dev.reviews.length) === 0
                            text: !Dev.ghAvailable ? "Instale o github-cli e rode gh auth login" : Dev.ghError || "Nenhum PR aberto"
                        }
                        Repeater {
                            model: Dev.ghAvailable ? [...Dev.reviews.map(p => Object.assign({
                                        review: true
                                    }, p)), ...Dev.prs] : []
                            DevRow {
                                required property var modelData
                                title: (modelData.review ? "revisar · " : "") + modelData.title
                                detail: [`${modelData.repo}#${modelData.number}`, modelData.draft ? "rascunho" : "", ({
                                            SUCCESS: "checks ok",
                                            FAILURE: "checks falharam",
                                            ERROR: "checks falharam",
                                            PENDING: "checks rodando"
                                        })[modelData.checks] ?? ""].filter(s => s).join("  ·  ")
                                dot: modelData.checks === "SUCCESS" ? Theme.green : /FAILURE|ERROR/.test(modelData.checks) ? Theme.red : modelData.checks === "PENDING" ? Theme.yellow : modelData.review ? Theme.accent : Theme.line
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Dev.openUrl(modelData.url);
                                    Ui.closeDev();
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        visible: Ui.devTab === "procs"
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 2
                        Repeater {
                            model: Dev.procs
                            DevRow {
                                required property var modelData
                                title: modelData.name
                                detail: `${modelData.cpu.toFixed(0)}% CPU  ·  ${modelData.mem}  ·  pid ${modelData.pid}`
                                dot: root.level(modelData.cpu / 100)
                                Action {
                                    icon: "close"
                                    onClicked: Dev.kill(parent.parent.modelData.pid)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
