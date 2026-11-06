pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var items: []
    readonly property int pending: items.filter(t => !t.done).length

    function save(list) {
        items = list;
        file.setText(JSON.stringify(list));
    }
    function add(text) {
        const t = text.trim();
        if (t)
            save([...items, {
                    content: t,
                    done: false
                }]);
    }
    function toggle(i) {
        save(items.map((t, j) => j === i ? {
                content: t.content,
                done: !t.done
            } : t));
    }
    function remove(i) {
        save(items.filter((_, j) => j !== i));
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/quickshell/user/todo.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const list = JSON.parse(text());
                root.items = Array.isArray(list) ? list : [];
            } catch (e) {
                console.warn("todo.json is not valid JSON; leaving it untouched");
            }
        }
    }
}
