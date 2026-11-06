//@ pragma UseQApplication
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

import QtQuick
import Quickshell
import qs.edges
import qs.panels

ShellRoot {
    Variants {
        model: Quickshell.screens
        Background {}
    }
    Variants {
        model: Quickshell.screens
        Edges {}
    }

    NotificationPopups {}
    PowerMenu {}
    Launcher {}
    Shortcuts {}
}
