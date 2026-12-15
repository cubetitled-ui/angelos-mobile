pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services

// Mobile-only windows (top status bar, bottom navigation bar, shade, OSK, app switcher),
// grouped into a single shell.qml entry so offscreen test drivers can strip top-level windows.
Scope {
    LazyLoader {
        active: Shell.mobile
        MobileStatusBar {}
    }
    LazyLoader {
        active: Shell.mobile
        MobileNavBar {}
    }
    LazyLoader {
        active: Shell.mobile
        MobileShade {}
    }
    LazyLoader {
        active: Shell.mobile
        MobileKeyboard {}
    }
    LazyLoader {
        active: Shell.mobile
        MobileOverview {}
    }
}
