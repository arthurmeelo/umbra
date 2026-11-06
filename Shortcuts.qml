import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services

Scope {
    id: root

    readonly property string hyprScripts: Quickshell.env("HOME") + "/.config/hypr/hyprland/scripts"
    readonly property string iiScripts: Quickshell.env("HOME") + "/.config/quickshell/ii/scripts"
    readonly property string scripts: Quickshell.shellDir + "/scripts"
    property bool superClean: false

    function bind(name, fn) {
        return shortcut.createObject(root, {
            name: name,
            action: fn
        });
    }

    Component {
        id: shortcut
        GlobalShortcut {
            property var action
            onPressed: action()
        }
    }

    readonly property var comboEvents: ["workspacev2", "focusedmonv2", "openwindow", "closewindow", "movewindowv2", "activewindowv2", "activespecialv2", "openlayer", "fullscreen", "changefloatingmode", "submap"]

    GlobalShortcut {
        name: "workspaceNumber"
        onPressed: {
            if (Ui.superHeld)
                return;
            root.superClean = true;
            Ui.superHeld = true;
        }
        onReleased: {
            if (!Ui.superHeld)
                return;
            Ui.superHeld = false;
            if (root.superClean && !Ui.hudSeen)
                Ui.toggleSearch();
            root.superClean = false;
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (root.comboEvents.includes(event.name))
                root.superClean = false;
        }
    }

    Component.onCompleted: {
        bind("sidebarRightToggle", () => Ui.togglePanel());
        bind("mediaControlsToggle", () => Ui.togglePanel());
        bind("devPanelToggle", () => Ui.toggleDev());
        bind("sessionToggle", () => Ui.powerMenuOpen = !Ui.powerMenuOpen);
        bind("lock", () => Ui.run("pidof hyprlock || hyprlock"));
        bind("overviewClipboardToggle", () => Ui.run("pkill -x fuzzel || cliphist list | fuzzel --match-mode fzf --dmenu --prompt '󰅌  ' | cliphist decode | wl-copy"));
        bind("overviewEmojiToggle", () => Ui.run(`pkill -x fuzzel || ${hyprScripts}/fuzzel-emoji.sh copy`));
        bind("regionScreenshot", () => Ui.run("pidof slurp || hyprshot --freeze --clipboard-only --mode region --silent"));
        bind("regionSearch", () => Ui.run(`pidof slurp || ${hyprScripts}/snip_to_search.sh`));
        bind("regionOcr", () => Ui.run("pidof slurp || { f=$(mktemp --suffix=.png) && grim -g \"$(slurp)\" \"$f\" && tesseract \"$f\" stdout | wl-copy; rm -f \"$f\"; }"));
        bind("regionRecord", () => Ui.run(`${iiScripts}/videos/record.sh`));
        bind("wallpaperSelectorToggle", () => Ui.run(`${scripts}/wallpaper.sh pick`));
        bind("wallpaperSelectorRandom", () => Ui.run(`${scripts}/wallpaper.sh random`));
        bind("panelFamilyCycle", () => Ui.run("killall qs quickshell; qs -c ii"));
    }
}
