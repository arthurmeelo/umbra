import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets

ColumnLayout {
    id: root

    property string section: "inbox"
    property var hovered: null

    spacing: 14

    function ago(iso) {
        const s = (Date.now() - Date.parse(iso)) / 1000;
        return s < 3600 ? Math.max(1, Math.round(s / 60)) + "min" : s < 86400 ? Math.round(s / 3600) + "h" : Math.round(s / 86400) + "d";
    }
    function checkColor(state) {
        return state === "SUCCESS" || state === "success" ? Theme.green : /FAILURE|ERROR|failure|timed_out/.test(state) ? Theme.red : /PENDING|EXPECTED|in_progress|queued|waiting/.test(state) ? Theme.yellow : Theme.muted;
    }
    function heat(level) {
        return ({
                FIRST_QUARTILE: 0.28,
                SECOND_QUARTILE: 0.5,
                THIRD_QUARTILE: 0.75,
                FOURTH_QUARTILE: 1
            })[level] ?? 0;
    }
    function dayLabel(d) {
        const date = new Date(d.date + "T12:00:00");
        const n = d.count === 0 ? "Nenhuma contribuição" : d.count === 1 ? "1 contribuição" : `${d.count} contribuições`;
        return `${n} · ${Qt.locale().toString(date, "ddd, d 'de' MMM").toLowerCase()}`;
    }

    component GhRow: MouseArea {
        id: row
        property string icon
        property color iconColor: Theme.subtext
        property string title
        property string detail
        property bool dim: false
        default property alias actions: buttons.data
        Layout.fillWidth: true
        implicitHeight: 44
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusSm
            color: row.containsMouse ? Theme.alpha(Theme.text, 0.05) : "transparent"
        }
        Icon {
            id: glyph
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            text: row.icon
            size: 17
            color: row.iconColor
        }
        Column {
            anchors {
                left: glyph.right
                leftMargin: 10
                right: buttons.left
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            Label {
                width: parent.width
                text: row.title
                color: row.dim ? Theme.subtext : Theme.text
                font.pixelSize: Theme.textSm
            }
            Label {
                width: parent.width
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

    component Note: Label {
        Layout.fillWidth: true
        Layout.preferredHeight: 56
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
        color: Theme.muted
        font.pixelSize: Theme.textSm
        font.weight: Font.Normal
    }

    Note {
        visible: !GitHub.available || (!GitHub.loaded && GitHub.error !== "")
        text: !GitHub.available ? "Instale o github-cli e rode gh auth login" : GitHub.error
    }
    Note {
        visible: GitHub.available && !GitHub.loaded && GitHub.error === ""
        text: "Carregando o GitHub…"
    }

    RowLayout {
        visible: GitHub.loaded
        Layout.fillWidth: true
        spacing: 12

        Avatar {
            width: 38
            height: 38
            source: GitHub.user?.avatar ?? ""
            name: GitHub.user?.name ?? ""
            highlight: true
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: GitHub.openUrl(`https://github.com/${GitHub.user.login}`)
            }
        }
        Column {
            Layout.fillWidth: true
            Label {
                text: GitHub.user?.name ?? ""
                font.pixelSize: Theme.textMd
                font.weight: Font.DemiBold
            }
            Label {
                text: "@" + (GitHub.user?.login ?? "")
                color: Theme.muted
                font.pixelSize: Theme.textXs
                font.weight: Font.Normal
            }
        }
        Column {
            Label {
                anchors.right: parent.right
                text: GitHub.total.toLocaleString(Qt.locale(), "f", 0)
                color: Theme.accent
                font.family: Theme.mono
                font.pixelSize: Theme.textLg
            }
            Label {
                anchors.right: parent.right
                text: "no último ano"
                color: Theme.muted
                font.pixelSize: Theme.textXs
                font.weight: Font.Normal
            }
        }
        Column {
            Label {
                anchors.right: parent.right
                text: GitHub.streak + (GitHub.streak === 1 ? " dia" : " dias")
                color: GitHub.streak > 0 ? Theme.text : Theme.muted
                font.family: Theme.mono
                font.pixelSize: Theme.textLg
            }
            Label {
                anchors.right: parent.right
                text: "em sequência"
                color: Theme.muted
                font.pixelSize: Theme.textXs
                font.weight: Font.Normal
            }
        }
        IconButton {
            size: 28
            iconSize: 16
            icon: "refresh"
            iconColor: Theme.subtext
            onClicked: GitHub.refreshNow()
        }
    }

    ColumnLayout {
        visible: GitHub.loaded
        Layout.fillWidth: true
        spacing: 8

        Row {
            id: heatmap
            readonly property real cell: Math.floor(Math.min(16, (root.width - 25 * 3) / 26))
            Layout.alignment: Qt.AlignHCenter
            spacing: 3
            Repeater {
                model: GitHub.weeks
                Column {
                    id: week
                    required property var modelData
                    required property int index
                    readonly property bool last: index === GitHub.weeks.length - 1
                    spacing: 3
                    Repeater {
                        model: week.modelData
                        Rectangle {
                            id: day
                            required property var modelData
                            required property int index
                            readonly property real heat: root.heat(modelData.level)
                            readonly property bool today: week.last && index === week.modelData.length - 1
                            width: heatmap.cell
                            height: heatmap.cell
                            radius: 3
                            color: heat > 0 ? Theme.alpha(Theme.accent, heat) : Theme.alpha(Theme.text, 0.05)
                            border.width: today || dayHover.hovered ? 1 : 0
                            border.color: dayHover.hovered ? Theme.text : Theme.accent
                            Rectangle {
                                visible: day.heat === 1
                                anchors.centerIn: parent
                                width: parent.width + 6
                                height: parent.height + 6
                                radius: 5
                                z: -1
                                color: Theme.alpha(Theme.accent, 0.16)
                            }
                            HoverHandler {
                                id: dayHover
                                onHoveredChanged: root.hovered = hovered ? day.modelData : (root.hovered === day.modelData ? null : root.hovered)
                            }
                        }
                    }
                }
            }
        }
        Label {
            Layout.alignment: Qt.AlignHCenter
            text: root.hovered ? root.dayLabel(root.hovered) : "últimos 6 meses"
            color: root.hovered ? Theme.subtext : Theme.muted
            font.pixelSize: Theme.textXs
            font.weight: Font.Normal
        }
    }

    RowLayout {
        visible: GitHub.loaded
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: [
                {
                    id: "inbox",
                    label: "Inbox",
                    count: GitHub.unread,
                    hot: GitHub.unread > 0
                },
                {
                    id: "actions",
                    label: "Actions",
                    count: GitHub.failing,
                    hot: GitHub.failing > 0
                },
                {
                    id: "prs",
                    label: "PRs",
                    count: GitHub.prs.length + GitHub.reviews.length,
                    hot: GitHub.reviews.length > 0
                },
                {
                    id: "issues",
                    label: "Issues",
                    count: GitHub.issues.length,
                    hot: false
                },
                {
                    id: "repos",
                    label: "Repos",
                    count: 0,
                    hot: false
                }
            ]
            MouseArea {
                id: chip
                required property var modelData
                readonly property bool selected: root.section === modelData.id
                implicitWidth: chipRow.implicitWidth + 20
                implicitHeight: 26
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.section = modelData.id
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: chip.selected ? Theme.alpha(Theme.accent, 0.16) : chip.containsMouse ? Theme.alpha(Theme.text, 0.06) : "transparent"
                    border.width: chip.selected ? 0 : 1
                    border.color: Theme.line
                }
                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 6
                    Label {
                        text: chip.modelData.label
                        color: chip.selected ? Theme.accent : Theme.subtext
                        font.pixelSize: Theme.textXs
                        font.weight: chip.selected ? Font.DemiBold : Font.Normal
                    }
                    Label {
                        visible: chip.modelData.count > 0
                        text: chip.modelData.count
                        color: chip.modelData.id === "actions" ? Theme.red : chip.modelData.hot ? Theme.accent : Theme.muted
                        font.family: Theme.mono
                        font.pixelSize: Theme.textXs
                    }
                }
            }
        }
        Item {
            Layout.fillWidth: true
        }
        MouseArea {
            visible: root.section === "inbox" && GitHub.unread > 0
            implicitWidth: readAll.implicitWidth
            implicitHeight: 24
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: GitHub.markAllRead()
            Label {
                id: readAll
                anchors.verticalCenter: parent.verticalCenter
                text: "Marcar como lidas"
                color: parent.containsMouse ? Theme.accent : Theme.subtext
                font.pixelSize: Theme.textXs
            }
        }
    }

    ColumnLayout {
        visible: GitHub.loaded && root.section === "inbox"
        Layout.fillWidth: true
        spacing: 2
        Note {
            visible: GitHub.notifications.length === 0
            text: "Inbox zerada"
        }
        Repeater {
            model: GitHub.notifications.slice(0, 15)
            GhRow {
                required property var modelData
                icon: ({
                        PullRequest: "merge",
                        Issue: "adjust",
                        Release: "sell",
                        CheckSuite: "bolt",
                        Discussion: "forum",
                        Commit: "commit"
                    })[modelData.type] ?? "notifications"
                iconColor: modelData.unread ? Theme.accent : Theme.muted
                dim: !modelData.unread
                title: modelData.title
                detail: [modelData.repo, ({
                            review_requested: "pediu revisão",
                            mention: "te mencionou",
                            assign: "atribuído a você",
                            author: "seu",
                            comment: "comentário",
                            ci_activity: "CI",
                            state_change: "mudou de estado",
                            team_mention: "time mencionado",
                            security_alert: "alerta de segurança"
                        })[modelData.reason] ?? "", root.ago(modelData.time)].filter(s => s).join("  ·  ")
                onClicked: GitHub.openNotification(modelData)
                IconButton {
                    visible: parent.parent.modelData.unread
                    size: 26
                    iconSize: 16
                    icon: "done"
                    iconColor: Theme.subtext
                    onClicked: GitHub.markRead(parent.parent.modelData)
                }
            }
        }
    }

    ColumnLayout {
        visible: GitHub.loaded && root.section === "actions"
        Layout.fillWidth: true
        spacing: 2
        Note {
            visible: GitHub.runs.length === 0
            text: "Nenhum workflow nos seus repos recentes"
        }
        Repeater {
            model: GitHub.runs
            GhRow {
                required property var modelData
                readonly property string state: modelData.status === "completed" ? modelData.conclusion : modelData.status
                readonly property bool failed: /failure|timed_out|cancelled/.test(state)
                icon: modelData.status !== "completed" ? "progress_activity" : state === "success" ? "check_circle" : failed ? "cancel" : "remove_circle"
                iconColor: root.checkColor(state)
                title: modelData.title
                detail: [modelData.repo.split("/")[1], modelData.name, modelData.branch, root.ago(modelData.time)].filter(s => s).join("  ·  ")
                onClicked: GitHub.openUrl(modelData.url)
                IconButton {
                    visible: parent.parent.failed
                    size: 26
                    iconSize: 16
                    icon: "replay"
                    iconColor: Theme.subtext
                    onClicked: GitHub.rerun(parent.parent.modelData)
                }
            }
        }
    }

    ColumnLayout {
        visible: GitHub.loaded && root.section === "prs"
        Layout.fillWidth: true
        spacing: 2
        Note {
            visible: GitHub.prs.length + GitHub.reviews.length === 0
            text: "Nenhum PR aberto"
        }
        Repeater {
            model: [...GitHub.reviews.map(p => Object.assign({
                        review: true
                    }, p)), ...GitHub.prs]
            GhRow {
                required property var modelData
                icon: modelData.review ? "rate_review" : modelData.draft ? "draft" : "merge"
                iconColor: modelData.review ? Theme.accent : root.checkColor(modelData.checks)
                title: modelData.title
                detail: [`${modelData.repo}#${modelData.number}`, modelData.review ? "pede sua revisão" : "", modelData.draft ? "rascunho" : "", ({
                            APPROVED: "aprovado",
                            CHANGES_REQUESTED: "pediram mudanças",
                            REVIEW_REQUIRED: "aguardando revisão"
                        })[modelData.decision] ?? "", ({
                            SUCCESS: "checks ok",
                            FAILURE: "checks falharam",
                            ERROR: "checks falharam",
                            PENDING: "checks rodando"
                        })[modelData.checks] ?? "", root.ago(modelData.time)].filter(s => s).join("  ·  ")
                onClicked: GitHub.openUrl(modelData.url)
            }
        }
    }

    ColumnLayout {
        visible: GitHub.loaded && root.section === "issues"
        Layout.fillWidth: true
        spacing: 2
        Note {
            visible: GitHub.issues.length === 0
            text: "Nenhuma issue atribuída a você"
        }
        Repeater {
            model: GitHub.issues
            GhRow {
                required property var modelData
                icon: "adjust"
                iconColor: Theme.green
                title: modelData.title
                detail: [`${modelData.repo}#${modelData.number}`, modelData.comments ? modelData.comments + " comentários" : "", root.ago(modelData.time)].filter(s => s).join("  ·  ")
                onClicked: GitHub.openUrl(modelData.url)
            }
        }
    }

    ColumnLayout {
        visible: GitHub.loaded && root.section === "repos"
        Layout.fillWidth: true
        spacing: 2
        Repeater {
            model: GitHub.repos
            GhRow {
                id: repo
                required property var modelData
                icon: modelData.private ? "lock" : "book"
                iconColor: modelData.color || Theme.subtext
                title: modelData.name
                detail: [modelData.language, modelData.stars ? "★ " + modelData.stars : "", modelData.issues ? modelData.issues + " issues" : "", modelData.prs ? modelData.prs + " PRs" : "", root.ago(modelData.time)].filter(s => s).join("  ·  ")
                onClicked: GitHub.openUrl(modelData.url)
                Rectangle {
                    visible: repo.modelData.checks !== ""
                    width: 7
                    height: 7
                    radius: 3.5
                    y: 9.5
                    color: root.checkColor(repo.modelData.checks)
                }
                Item {
                    width: 10
                    height: 26
                }
            }
        }
    }
}
