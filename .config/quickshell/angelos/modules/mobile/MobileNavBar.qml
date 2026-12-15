pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Bottom mobile navigation bar (480x854): Start/Apps, Back, Home (long-press -> Launcher), Overview, Keyboard.
PanelWindow {
    id: win

    readonly property var targetScreen: Shell.focusedScreen || Shell.primaryScreen
    readonly property string outputName: targetScreen ? targetScreen.name : ""

    screen: targetScreen
    visible: Shell.mobile && !Shell.desktopHeld && !Shell.locked && !Shell.setupLocked
    anchors {
        bottom: true
        left: true
        right: true
    }
    implicitHeight: Math.max(46, Theme.u * 23)
    exclusionMode: ExclusionMode.Auto
    color: "transparent"
    WlrLayershell.namespace: "angelos-mobile-nav"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: Config.appearance.blur ? blurRegion : null
    Region {
        id: blurRegion
        item: navBg
    }

    component NavCell: Item {
        id: cell
        property string iconName: ""
        property string label: ""
        property bool active: false
        property bool accentIcon: false
        property int iconPixel: Theme.u
        signal triggered
        signal longPressed

        readonly property bool down: ma.pressed || active
        implicitHeight: Math.max(42, Theme.u * 21)

        PxBox {
            anchors.fill: parent
            sunken: cell.down
            hell: Theme.hell
            shadow: Theme.zine && !Theme.hell && !cell.down
            shadowSize: Theme.u
            color: cell.active ? Theme.mix(Theme.face, Theme.accent, Theme.dark ? 0.36 : 0.24) : ma.pressed ? Theme.sunken : (Theme.hell ? Theme.hellFace : Theme.face)
            edgeColor: cell.active ? Theme.accent : (Theme.hell ? Theme.hellEdge : Theme.edge)

            Row {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: cell.down ? Theme.u : 0
                anchors.verticalCenterOffset: cell.down ? Theme.u : 0
                spacing: Theme.u * 2

                PxIcon {
                    visible: cell.iconName !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    name: cell.iconName || "heart"
                    pixel: cell.iconPixel
                    fill: cell.accentIcon ? Theme.accent : (Theme.hell ? Theme.hellAccent : Theme.accent)
                    ink: Theme.hell ? Theme.hellText : (Theme.dark ? Theme.text : Theme.edge)
                }

                PxText {
                    visible: cell.label !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: cell.label
                    kind: "tiny"
                    font.bold: cell.active
                    color: Theme.hell ? Theme.hellText : Theme.text
                }
            }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            pressAndHoldInterval: 450
            property bool held: false
            onPressed: held = false
            onPressAndHold: {
                held = true;
                cell.longPressed();
            }
            onClicked: {
                if (held)
                    return;
                Sounds.play("click");
                cell.triggered();
            }
        }
    }

    PxBox {
        id: navBg
        anchors.fill: parent
        outline: false
        flat: true
        color: Theme.hell ? Theme.hellPanel : Theme.panel

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Math.max(1, Math.floor(Theme.u / 2))
            color: Theme.hell ? Theme.hellRim : Theme.edge
        }

        Row {
            id: btnRow
            anchors.fill: parent
            anchors.leftMargin: Theme.u * 3
            anchors.rightMargin: Theme.u * 3
            anchors.topMargin: Theme.u * 2
            anchors.bottomMargin: Theme.u
            spacing: Theme.u * 2

            readonly property int cellW: Math.floor((width - spacing * 4) / 5)
            readonly property int cellH: Math.max(42, height)

            // 1. Start / Apps
            NavCell {
                width: btnRow.cellW
                height: btnRow.cellH
                iconName: "grid"
                label: I18n.t("Пуск", "Apps")
                active: Shell.startScreen !== ""
                onTriggered: {
                    Shell.mobileShadeOpen = false;
                    Shell.mobileOverviewOpen = false;
                    if (Shell.startScreen !== "")
                        Shell.closeStart();
                    else
                        Shell.openStart(win.outputName);
                }
            }

            // 2. Back
            NavCell {
                width: btnRow.cellW
                height: btnRow.cellH
                iconName: "arrowLeft"
                onTriggered: Shell.mobileBack()
            }

            // 3. Home (angel heart; long-press -> Launcher)
            NavCell {
                width: btnRow.cellW
                height: btnRow.cellH
                iconName: Theme.hell ? "heartHorns" : "heart"
                accentIcon: true
                active: false
                onTriggered: Shell.mobileHome()
                onLongPressed: {
                    Sounds.play("open");
                    Shell.mobileKeyboardOpen = false;
                    Shell.mobileShadeOpen = false;
                    Shell.mobileOverviewOpen = false;
                    Shell.launcherOpen = true;
                }
            }

            // 4. Overview
            NavCell {
                width: btnRow.cellW
                height: btnRow.cellH
                iconName: "layers"
                active: Shell.mobileOverviewOpen || Niri.overviewOpen
                onTriggered: Shell.mobileOverview()
            }

            // 5. Virtual Keyboard
            NavCell {
                width: btnRow.cellW
                height: btnRow.cellH
                iconName: "keyboard"
                active: Shell.mobileKeyboardOpen
                onTriggered: Shell.mobileKeyboardOpen = !Shell.mobileKeyboardOpen
            }
        }
    }
}
