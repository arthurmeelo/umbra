import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower
import qs.config
import qs.services
import qs.widgets
import qs.edges

PanelWindow {
    id: root

    readonly property string query: input.text.trim()
    readonly property string q: query.toLowerCase()
    property int current: 0
    property var usage: ({})
    property string calcResult: ""
    property var files: []

    readonly property var themeNames: ({
            "âmbar": "#d9a066",
            "coral": "#e07a5f",
            "rosa": "#d58ba6",
            "lavanda": "#a99bdc",
            "azul": "#7fa7d9",
            "verde água": "#6fbfb3",
            "oliva": "#a8c46a",
            "areia": "#d4cfc4"
        })

    readonly property var actions: [
        {
            icon: "lock",
            title: "Bloquear",
            keys: "bloquear lock tela",
            run: () => Ui.run("loginctl lock-session")
        },
        {
            icon: "bedtime",
            title: "Suspender",
            keys: "suspender dormir sleep",
            run: () => Ui.run("systemctl suspend || loginctl suspend")
        },
        {
            icon: "power_settings_new",
            title: "Desligar",
            keys: "desligar shutdown poweroff",
            run: () => Ui.run("systemctl poweroff || loginctl poweroff")
        },
        {
            icon: "restart_alt",
            title: "Reiniciar",
            keys: "reiniciar reboot restart",
            run: () => Ui.run("systemctl reboot || loginctl reboot")
        },
        {
            icon: "logout",
            title: "Sair da sessão",
            keys: "sair logout sessão",
            run: () => Ui.run("hyprctl dispatch 'hl.dsp.exit()'")
        },
        {
            icon: Net.wifiOn ? "wifi_off" : "wifi",
            title: Net.wifiOn ? "Desligar Wi-Fi" : "Ligar Wi-Fi",
            keys: "wifi rede internet",
            run: () => Networking.wifiEnabled = !Networking.wifiEnabled
        },
        {
            icon: "bluetooth",
            title: Bt.on ? "Desligar Bluetooth" : "Ligar Bluetooth",
            keys: "bluetooth fone",
            run: () => Bt.toggle()
        },
        {
            icon: "do_not_disturb_on",
            title: Ui.dnd ? "Desativar não perturbe" : "Ativar não perturbe",
            keys: "não perturbe nao perturbe dnd silencio notificações",
            run: () => Ui.dnd = !Ui.dnd
        },
        {
            icon: "nightlight",
            title: Ui.nightLight ? "Desligar luz noturna" : "Ligar luz noturna",
            keys: "luz noturna night light",
            run: () => Ui.nightLight = !Ui.nightLight
        },
        {
            icon: "opacity",
            title: Theme.blur ? "Deixar janelas opacas" : "Deixar janelas transparentes",
            keys: "transparência transparente blur janelas opacas",
            run: () => Theme.setTheme(Theme.accent.toString(), !Theme.blur)
        },
        {
            icon: Audio.muted ? "volume_up" : "volume_off",
            title: Audio.muted ? "Ativar som" : "Silenciar",
            keys: "mudo silenciar som volume mute",
            run: () => Audio.sink.audio.muted = !Audio.muted
        },
        {
            icon: "wallpaper",
            title: "Wallpaper aleatório",
            keys: "wallpaper papel de parede fundo aleatório",
            run: () => Ui.run(`${Quickshell.shellDir}/scripts/wallpaper.sh random`)
        },
        {
            icon: "image",
            title: "Escolher wallpaper",
            keys: "wallpaper papel de parede fundo escolher",
            run: () => Ui.run(`${Quickshell.shellDir}/scripts/wallpaper.sh pick`)
        },
        {
            icon: "screenshot_region",
            title: "Capturar área da tela",
            keys: "print captura screenshot tela",
            run: () => Ui.run("sleep 0.3; hyprshot --freeze --clipboard-only --mode region --silent")
        },
        {
            icon: "content_paste",
            title: "Área de transferência",
            keys: "clipboard copiar colar área de transferência histórico",
            run: () => Ui.run("cliphist list | fuzzel --match-mode fzf --dmenu --prompt '›  ' | cliphist decode | wl-copy")
        },
        {
            icon: "dashboard",
            title: "Abrir painel",
            keys: "painel controle central configurações",
            run: () => Ui.openPanel(Ui.focusedScreen?.name ?? "", true)
        },
        {
            icon: "eco",
            title: "Energia: economia",
            keys: "energia economia bateria perfil",
            run: () => Power.choose(PowerProfile.PowerSaver)
        },
        {
            icon: "balance",
            title: "Energia: equilíbrio",
            keys: "energia equilíbrio equilibrio balanceado perfil",
            run: () => Power.choose(PowerProfile.Balanced)
        },
        {
            icon: "bolt",
            title: "Energia: desempenho",
            keys: "energia desempenho performance perfil",
            run: () => Power.choose(PowerProfile.Performance)
        },
        {
            icon: "auto_mode",
            title: "Energia: automático",
            keys: "energia auto automático perfil",
            run: () => Power.setAuto(true)
        }
    ]

    function score(text) {
        const t = (text ?? "").toLowerCase();
        if (!t)
            return 0;
        if (t === q)
            return 100;
        if (t.startsWith(q))
            return 80;
        if (t.includes(" " + q) || t.includes("-" + q))
            return 60;
        if (t.includes(q))
            return 40;
        return q.length > 1 && t.split(/[\s\-_.]+/).map(w => w[0]).join("").startsWith(q) ? 50 : 0;
    }

    readonly property var apps: DesktopEntries.applications.values.filter(e => !e.noDisplay)

    function appItem(e) {
        return {
            image: Quickshell.iconPath(e.icon, "application-x-executable"),
            title: e.name,
            sub: e.genericName || e.comment,
            tag: "app",
            run: () => {
                usage[e.id] = (usage[e.id] ?? 0) + 1;
                usageFile.setText(JSON.stringify(usage));
                e.execute();
            }
        };
    }

    readonly property var results: {
        if (!q)
            return apps.filter(e => usage[e.id]).sort((a, b) => usage[b.id] - usage[a.id]).slice(0, 8).map(appItem);

        const out = [];
        if (calcResult)
            out.push({
                icon: "calculate",
                title: calcResult,
                sub: query + "  ·  enter copia",
                tag: "=",
                run: () => Quickshell.execDetached(["wl-copy", calcResult])
            });

        const themeMatch = q.match(/^(?:tema|cor)\s+(#?[0-9a-f]{6}|.+)$/);
        if (themeMatch) {
            const v = themeMatch[1];
            const hex = /^#?[0-9a-f]{6}$/.test(v) ? (v.startsWith("#") ? v : "#" + v) : Object.entries(themeNames).find(([n]) => n.startsWith(v))?.[1];
            if (hex)
                out.push({
                    icon: "palette",
                    color: hex,
                    title: "Mudar cor do tema para " + hex,
                    tag: "tema",
                    run: () => Theme.setTheme(hex, Theme.blur)
                });
        }

        const ranked = [];
        for (const e of apps) {
            const s = Math.max(score(e.name), score(e.genericName) * 0.7, score(e.keywords.join(" ")) * 0.6, score(e.id) * 0.5);
            if (s > 0)
                ranked.push({
                    s: s + Math.min(usage[e.id] ?? 0, 20),
                    item: appItem(e)
                });
        }
        for (const t of Hyprland.toplevels.values) {
            const appId = t.wayland?.appId ?? "";
            const s = Math.max(score(t.title), score(appId)) * 0.9;
            if (s > 0)
                ranked.push({
                    s: s,
                    item: {
                        image: Quickshell.iconPath(DesktopEntries.heuristicLookup(appId)?.icon ?? appId, "application-x-executable"),
                        title: t.title,
                        sub: `${appId}  ·  área ${t.workspace?.name ?? "?"}`,
                        tag: "janela",
                        run: () => Ui.run(`hyprctl dispatch 'hl.dsp.focus({ window = "address:0x${t.address}" })'`)
                    }
                });
        }
        for (const a of actions) {
            const s = Math.max(score(a.title), score(a.keys) * 0.85);
            if (s > 0)
                ranked.push({
                    s: s,
                    item: Object.assign({
                        tag: "ação"
                    }, a)
                });
        }
        ranked.sort((a, b) => b.s - a.s);
        out.push(...ranked.slice(0, 9).map(r => r.item));

        for (const f of files)
            out.push({
                icon: f.dir ? "folder" : "draft",
                title: f.path.split("/").pop(),
                sub: f.path.replace(Quickshell.env("HOME"), "~"),
                tag: "arquivo",
                run: () => Quickshell.execDetached(["xdg-open", f.path])
            });

        out.push({
            icon: "travel_explore",
            title: `Pesquisar “${query}” na web`,
            tag: "web",
            run: () => Quickshell.execDetached(["xdg-open", "https://www.google.com/search?q=" + encodeURIComponent(query)])
        });
        return out;
    }

    function activate(i) {
        const item = results[i];
        if (!item)
            return;
        Ui.launcherOpen = false;
        item.run();
    }

    onQueryChanged: {
        current = 0;
        calcResult = "";
        files = [];
        searchDelay.restart();
    }

    Timer {
        id: searchDelay
        interval: 160
        onTriggered: {
            const expr = root.query.replace(/\s+(em|para)\s+/i, " to ");
            if (/^[\d\s.,+\-*/^%()x×÷]+$/.test(expr) && /\d\s*[+\-*/^%x×÷]/.test(expr) || /\d.*\s(to|in)\s+\S+/i.test(expr)) {
                calc.command = ["qalc", "-t", "--", expr];
                calc.running = true;
            }
            if (root.query.length >= 3 && !root.query.includes("/")) {
                const pat = "*" + root.query.replace(/[*?\[\]\\]/g, "") + "*";
                find.command = ["sh", "-c", 'timeout 1 find "$HOME" -maxdepth 4 \\( -name ".*" -o -name node_modules \\) -prune -o -iname "$1" -printf "%y %p\\n" 2>/dev/null | head -n 5', "sh", pat];
                find.running = true;
            }
        }
    }

    Process {
        id: calc
        stdout: StdioCollector {
            onStreamFinished: {
                const r = text.trim();
                if (r && r !== root.query && !/error|erro/i.test(r))
                    root.calcResult = r;
            }
        }
    }

    Process {
        id: find
        stdout: StdioCollector {
            onStreamFinished: root.files = text.trim().split("\n").filter(l => l).map(l => ({
                        dir: l[0] === "d",
                        path: l.slice(2)
                    }))
        }
    }

    FileView {
        id: usageFile
        path: Quickshell.env("HOME") + "/.local/state/umbra/launcher.json"
        printErrors: false
        onLoaded: {
            try {
                root.usage = JSON.parse(text());
            } catch (e) {}
        }
    }

    screen: Ui.focusedScreen
    visible: Ui.launcherOpen || card.opacity > 0
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "umbra-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Ui.launcherOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Connections {
        target: Ui
        function onLauncherOpenChanged() {
            if (Ui.launcherOpen) {
                input.text = "";
                root.current = 0;
                usageFile.reload();
                input.forceActiveFocus();
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Ui.launcherOpen = false
    }

    Rectangle {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        y: Theme.frameRadius + 18 + (Ui.launcherOpen ? 0 : -12)
        width: Math.min(parent.width - 32, 640)
        height: 64 + (list.count ? Math.min(list.contentHeight, 8 * 48) + 14 : 0)
        radius: 20
        color: Theme.alpha(Theme.mantle, 0.96)
        border.width: 1
        border.color: Theme.alpha(Theme.text, 0.06)
        opacity: Ui.launcherOpen ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.fast
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: Theme.normal
                easing.type: Easing.OutExpo
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: Theme.fast
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            anchors.fill: parent
        }

        Light {
            anchors.horizontalCenter: parent.horizontalCenter
            y: -1
            width: Ui.launcherOpen ? parent.width - 2 * parent.radius : 60
            height: 10
            Behavior on width {
                NumberAnimation {
                    duration: Theme.slow
                    easing.type: Easing.OutExpo
                }
            }
        }

        Icon {
            id: searchIcon
            x: 22
            y: 32 - height / 2
            text: "search"
            size: 20
            color: Theme.accent
        }

        TextInput {
            id: input
            anchors {
                left: searchIcon.right
                leftMargin: 14
                right: parent.right
                rightMargin: 22
            }
            y: 32 - height / 2
            color: Theme.text
            selectionColor: Theme.alpha(Theme.accent, 0.4)
            font.family: Theme.font
            font.pixelSize: 17
            clip: true

            Label {
                visible: !input.text
                text: "Apps, contas, ações, janelas, arquivos…"
                color: Theme.muted
                font.pixelSize: 17
                font.weight: Font.Normal
            }

            Keys.onPressed: e => {
                const n = list.count;
                const ctrl = e.modifiers & Qt.ControlModifier;
                if (e.key === Qt.Key_Escape)
                    Ui.launcherOpen = false;
                else if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab || ctrl && (e.key === Qt.Key_J || e.key === Qt.Key_N))
                    root.current = (root.current + 1) % Math.max(n, 1);
                else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab || ctrl && (e.key === Qt.Key_K || e.key === Qt.Key_P))
                    root.current = (root.current + Math.max(n, 1) - 1) % Math.max(n, 1);
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)
                    root.activate(root.current);
                else
                    return;
                e.accepted = true;
            }
        }

        ListView {
            id: list
            anchors {
                top: parent.top
                topMargin: 64
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 8
            }
            clip: true
            model: root.results
            currentIndex: root.current
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: Theme.fast
            highlight: Rectangle {
                radius: 12
                color: Theme.alpha(Theme.accent, 0.12)
                Rectangle {
                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: 18
                    radius: 1.5
                    color: Theme.accent
                }
            }

            delegate: MouseArea {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width
                height: 48
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.current = index
                onClicked: root.activate(index)

                Item {
                    id: lead
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
                    Image {
                        anchors.fill: parent
                        visible: !!row.modelData.image
                        source: row.modelData.image ?? ""
                        sourceSize: Qt.size(56, 56)
                        asynchronous: true
                    }
                    Rectangle {
                        anchors.fill: parent
                        visible: !row.modelData.image
                        radius: 9
                        color: row.modelData.color ?? Theme.alpha(Theme.text, 0.05)
                        Icon {
                            anchors.centerIn: parent
                            text: row.modelData.icon ?? ""
                            size: 17
                            color: row.modelData.color ? Theme.base : row.index === root.current ? Theme.accent : Theme.subtext
                        }
                    }
                }

                Column {
                    anchors {
                        left: lead.right
                        leftMargin: 14
                        right: tag.left
                        rightMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    Label {
                        width: parent.width
                        text: row.modelData.title
                        font.pixelSize: row.modelData.tag === "=" ? 16 : Theme.textMd
                        font.family: row.modelData.tag === "=" ? Theme.mono : Theme.font
                    }
                    Label {
                        width: parent.width
                        visible: !!row.modelData.sub
                        text: row.modelData.sub ?? ""
                        color: Theme.muted
                        font.pixelSize: Theme.textXs
                        font.weight: Font.Normal
                    }
                }

                Label {
                    id: tag
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.tag
                    font.family: Theme.mono
                    font.pixelSize: Theme.textXs
                    color: row.index === root.current ? Theme.accent : Theme.line
                }
            }
        }
    }
}
