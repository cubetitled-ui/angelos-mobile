pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Touch-friendly mobile App Switcher card deck (480x854), coordinated with Niri.overviewOpen.
PanelWindow {
    id: win

    readonly property var targetScreen: Shell.focusedScreen || Shell.primaryScreen
    screen: targetScreen
    visible: Shell.mobile && Shell.mobileOverviewOpen && !Shell.locked && !Shell.setupLocked
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    margins.top: Math.max(28, Theme.u * 14)
    margins.bottom: Math.max(46, Theme.u * 23)
    exclusionMode: ExclusionMode.Ignore
    color: Qt.alpha(Theme.shadow, 0.55)
    WlrLayershell.namespace: "angelos-mobile-overview"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: visible ? (Shell.dev ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.OnDemand) : WlrKeyboardFocus.None

    readonly property var cards: {
        if (!visible)
            return [];
        const list = Niri.windows.filter(w => !Minimize.hidden[w.id]);
        return list.slice().sort((a, b) => {
            if (!!b.is_focused !== !!a.is_focused)
                return b.is_focused ? 1 : -1;
            const ta = a.focus_timestamp ? (a.focus_timestamp.secs || 0) * 1e9 + (a.focus_timestamp.nanos || 0) : 0;
            const tb = b.focus_timestamp ? (b.focus_timestamp.secs || 0) * 1e9 + (b.focus_timestamp.nanos || 0) : 0;
            if (tb !== ta)
                return tb - ta;
            return b.id - a.id;
        });
    }

    function appNameOf(w) {
        if (!w)
            return "";
        const entry = w.app_id ? DesktopEntries.heuristicLookup(w.app_id) : null;
        return entry && entry.name ? entry.name : (w.app_id || I18n.t("Окно", "Window"));
    }

    function wsLabelOf(w) {
        if (!w)
            return "";
        if (Minimize.isMinimized(w))
            return I18n.t("Фон", "Bg");
        const ws = Niri.workspaceById(w.workspace_id);
        return ws ? ("WS " + ws.idx) : "";
    }

    function closeAll() {
        Sounds.play("click");
        const ids = cards.map(w => w.id);
        for (const id of ids)
            Niri.closeWindow(id);
    }

    onVisibleChanged: {
        if (visible) {
            deck.positionViewAtIndex(0, ListView.Beginning);
            focusTrap.forceActiveFocus();
        }
    }

    Item {
        id: focusTrap
        anchors.fill: parent
        Keys.onEscapePressed: Shell.mobileOverviewOpen = false
    }

    // Tap outside cards closes overview
    MouseArea {
        anchors.fill: parent
        onClicked: {
            Sounds.play("click");
            Shell.mobileOverviewOpen = false;
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: Theme.u * 4
        spacing: Theme.u * 4

        // Top bar: title + Close All
        Row {
            id: topBar
            width: parent.width
            height: Math.max(40, Theme.u * 20)
            spacing: Theme.u * 2

            PxText {
                width: Math.max(80, parent.width - closeAllBtn.width - Theme.u * 2)
                anchors.verticalCenter: parent.verticalCenter
                kind: "title"
                font.bold: true
                color: "#ffffff"
                elide: Text.ElideRight
                text: I18n.t("Окна", "Apps") + (win.cards.length ? " (" + win.cards.length + ")" : "")
            }

            PxButton {
                id: closeAllBtn
                anchors.verticalCenter: parent.verticalCenter
                icon: "trash"
                text: I18n.t("Закрыть все", "Close All")
                danger: true
                enabled: win.cards.length > 0
                implicitHeight: Math.max(38, Theme.u * 19)
                onClicked: win.closeAll()
            }
        }

        // Card deck area
        Item {
            id: listArea
            width: parent.width
            height: Math.max(120, parent.height - topBar.height - bottomBar.height - Theme.u * 8)

            // Empty state card
            PxBox {
                visible: win.cards.length === 0
                anchors.centerIn: parent
                width: Math.min(340, parent.width - Theme.u * 8)
                height: Math.max(180, emptyCol.implicitHeight + Theme.u * 14)
                shadow: true
                color: Theme.face

                MouseArea {
                    anchors.fill: parent
                }

                Column {
                    id: emptyCol
                    anchors.centerIn: parent
                    width: parent.width - Theme.u * 12
                    spacing: Theme.u * 5

                    PxIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: Theme.hell ? "heartHorns" : "heart"
                        pixel: Theme.u * 2
                    }
                    PxText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: I18n.t("Нет открытых приложений ♡", "No open apps ♡")
                    }
                    PxButton {
                        anchors.horizontalCenter: parent.horizontalCenter
                        icon: "grid"
                        text: I18n.t("Открыть приложения", "Open Apps")
                        accent: true
                        implicitHeight: Math.max(42, Theme.u * 21)
                        onClicked: {
                            Sounds.play("open");
                            Shell.mobileOverviewOpen = false;
                            Shell.openStart(win.targetScreen ? win.targetScreen.name : "");
                        }
                    }
                }
            }

            // Horizontal snapping card deck
            ListView {
                id: deck
                visible: win.cards.length > 0
                anchors.fill: parent
                orientation: ListView.Horizontal
                snapMode: ListView.SnapOneItem
                highlightRangeMode: ListView.StrictlyEnforceRange
                spacing: Theme.u * 5
                clip: true
                model: win.cards
                readonly property int cardW: Math.min(336, Math.max(240, width - Theme.u * 22))
                readonly property int cardH: Math.min(480, Math.max(220, height - Theme.u * 6))
                preferredHighlightBegin: Math.round((width - cardW) / 2)
                preferredHighlightEnd: Math.round((width + cardW) / 2)

                delegate: Item {
                    id: slot
                    required property var modelData
                    required property int index
                    width: deck.cardW
                    height: deck.height

                    readonly property bool focusedWin: !!modelData.is_focused
                    readonly property string appTitle: Niri.titleOf(modelData) || win.appNameOf(modelData)
                    readonly property string wsBadge: win.wsLabelOf(modelData)

                    PxBox {
                        id: card
                        width: deck.cardW
                        height: deck.cardH
                        anchors.centerIn: parent
                        shadow: true
                        color: Theme.face
                        edgeColor: slot.focusedWin ? Theme.accent : Theme.edge

                        // Title strip
                        Rectangle {
                            id: titleBar
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            height: Math.max(42, Theme.u * 21)
                            color: slot.focusedWin ? Theme.title1 : Theme.faceAlt

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    Sounds.play("click");
                                    Shell.mobileOverviewOpen = false;
                                    Niri.focusWindow(slot.modelData.id);
                                }
                            }

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: Theme.u * 3
                                anchors.rightMargin: Theme.u * 2
                                spacing: Theme.u * 2

                                AppIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    appId: slot.modelData.app_id || ""
                                    size: Theme.u * 10
                                }

                                PxText {
                                    width: Math.max(40, parent.width - Theme.u * 10 - wsPill.width - closeWinBtn.width - Theme.u * 6)
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: win.appNameOf(slot.modelData)
                                    font.bold: true
                                    elide: Text.ElideRight
                                    color: slot.focusedWin ? Theme.titleText : Theme.text
                                }

                                PxBox {
                                    id: wsPill
                                    visible: slot.wsBadge !== ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: wsTxt.implicitWidth + Theme.u * 5
                                    height: Math.max(22, Theme.u * 11)
                                    color: Theme.sunken

                                    PxText {
                                        id: wsTxt
                                        anchors.centerIn: parent
                                        text: slot.wsBadge
                                        kind: "tiny"
                                        font.bold: true
                                    }
                                }

                                PxButton {
                                    id: closeWinBtn
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: "close"
                                    danger: true
                                    implicitWidth: Math.max(36, Theme.u * 18)
                                    implicitHeight: Math.max(36, Theme.u * 18)
                                    onClicked: {
                                        Sounds.play("click");
                                        Niri.closeWindow(slot.modelData.id);
                                    }
                                }
                            }
                        }

                        // Card body tap area -> focuses window and closes overview
                        Item {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: titleBar.bottom
                            anchors.bottom: parent.bottom

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: Math.max(1, Math.floor(Theme.u / 2))
                                color: Theme.edge
                            }

                            MouseArea {
                                id: bodyTouch
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Sounds.play("click");
                                    Shell.mobileOverviewOpen = false;
                                    Niri.focusWindow(slot.modelData.id);
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                width: parent.width - Theme.u * 10
                                spacing: Theme.u * 5

                                PxBox {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Theme.u * 44
                                    height: Theme.u * 44
                                    sunken: bodyTouch.pressed
                                    color: Theme.sunken

                                    AppIcon {
                                        anchors.centerIn: parent
                                        appId: slot.modelData.app_id || ""
                                        size: Theme.u * 32
                                    }
                                }

                                PxText {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                    kind: "body"
                                    font.bold: true
                                    text: slot.appTitle
                                }

                                PxText {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    kind: "tiny"
                                    dim: true
                                    text: I18n.t("Нажми, чтобы открыть", "Tap to switch")
                                }
                            }
                        }
                    }
                }
            }
        }

        // Bottom bar: + Apps (Launcher) and Done
        Row {
            id: bottomBar
            anchors.horizontalCenter: parent.horizontalCenter
            height: Math.max(44, Theme.u * 22)
            spacing: Theme.u * 4

            PxButton {
                icon: "grid"
                text: I18n.t("+ Программы", "+ Apps")
                accent: true
                implicitHeight: Math.max(42, Theme.u * 21)
                onClicked: {
                    Sounds.play("open");
                    Shell.mobileOverviewOpen = false;
                    Shell.launcherOpen = true;
                }
            }

            PxButton {
                icon: "close"
                text: I18n.t("Готово", "Done")
                implicitHeight: Math.max(42, Theme.u * 21)
                onClicked: {
                    Sounds.play("click");
                    Shell.mobileOverviewOpen = false;
                }
            }
        }
    }
}
