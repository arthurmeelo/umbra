pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    readonly property var history: server.trackedNotifications.values.slice().reverse()
    property var popups: []
    property int unread: 0
    property bool unreadCritical: false
    signal arrived(Notification n)

    function dismissPopup(n) {
        popups = popups.filter(p => p !== n);
    }
    function markRead() {
        unread = 0;
        unreadCritical = false;
        popups = [];
    }
    function clearAll() {
        for (const n of server.trackedNotifications.values.slice())
            n.dismiss();
        markRead();
    }
    function activate(n) {
        const def = n.actions.find(a => a.identifier === "default");
        if (def)
            def.invoke();
        else
            n.dismiss();
    }

    NotificationServer {
        id: server
        keepOnReload: false
        actionsSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;
            const critical = n.urgency === NotificationUrgency.Critical;
            root.unread++;
            root.unreadCritical = root.unreadCritical || critical;
            if (!Ui.dnd || critical)
                root.popups = [...root.popups, n];
            n.closed.connect(() => root.dismissPopup(n));
            root.arrived(n);
        }
    }
}
