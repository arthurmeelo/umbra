pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string stateFile: Quickshell.env("HOME") + "/.local/state/umbra/wallpaper"
    readonly property string fallback: Quickshell.shellDir + "/assets/wallpapers/umbra-ember.jpg"
    property string path: fallback

    FileView {
        path: root.stateFile
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.path = text().trim() || root.fallback
        onLoadFailed: root.path = root.fallback
    }
}
