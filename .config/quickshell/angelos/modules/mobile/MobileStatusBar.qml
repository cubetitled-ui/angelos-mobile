pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Top mobile status bar (480x854): clock, compact workspace hearts, ellipsized lyrics/now-playing,
// SIM/signal, Wi-Fi, Bluetooth, battery %, notification bell. Tap or swipe down to open shade.
PanelWindow {
    id: win

    readonly property var targetScreen: Shell.focusedScreen || Shell.primaryScreen
    readonly property string outputName: targetScreen ? targetScreen.name : ""

    screen: targetScreen
    visible: Shell.mobile && !Shell.desktopHeld && !Shell.locked && !Shell.setupLocked
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Math.max(28, Theme.u * 14)
    exclusionMode: ExclusionMode.Auto
    color: "transparent"
    WlrLayershell.namespace: "angelos-mobile-status"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: Config.appearance.blur ? blurRegion : null
    Region {
        id: blurRegion
        item: barBg
    }

    property bool simChecked: false
    property bool simOnline: false
    property int simBars: 3
    Process {
        id: simProbe
        running: win.visible && !win.simChecked
        command: ["sh", "-c", "command -v nmcli >/dev/null && nmcli -t -f TYPE,STATE dev 2>/dev/null | grep -E '^(gsm|cdma):' || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                win.simChecked = true;
                const line = text.trim();
                win.simOnline = line.includes(":connected");
                win.simBars = line.includes(":connected") ? 4 : line ? 2 : 3;
            }
        }
    }

    SystemClock {
        id: clock
        enabled: win.visible
        precision: SystemClock.Minutes
    }

    PxBox {
        id: barBg
        anchors.fill: parent
        outline: false
        flat: true
        color: Theme.hell ? Theme.hellPanel : Theme.panel

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Math.max(1, Math.floor(Theme.u / 2))
            color: Theme.hell ? Theme.hellRim : Theme.edge
        }

        // Left: clock + compact workspace heart/dot indicator
        Row {
            id: leftRow
            anchors.left: parent.left
            anchors.leftMargin: Theme.u * 4
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.u * 3

            PxText {
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.time(clock.date, false)
                kind: "body"
                font.bold: true
                color: Theme.hell ? Theme.hellText : Theme.text
            }

            Row {
                id: wsRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.u * 2
                readonly property var wsList: Niri.workspacesOn(win.outputName).slice(0, 5)

                Repeater {
                    model: wsRow.wsList
                    Item {
                        id: wsItem
                        required property var modelData
                        readonly property bool active: !!modelData.is_active
                        readonly property bool occupied: Niri.windowsOn(modelData.id).length > 0
                        width: active ? Math.max(10, Theme.u * 5) : Math.max(6, Theme.u * 3)
                        height: Math.max(10, Theme.u * 5)
                        anchors.verticalCenter: parent.verticalCenter

                        WsSprite {
                            visible: wsItem.active
                            anchors.centerIn: parent
                            pixel: Math.max(1, Theme.u - 1)
                            lit: true
                            playful: false
                            barInk: Theme.hell
                        }

                        Rectangle {
                            visible: !wsItem.active
                            anchors.centerIn: parent
                            width: Math.max(4, Theme.u * 2 + (wsItem.occupied ? 2 : 0))
                            height: width
                            color: wsItem.modelData.is_urgent ? Theme.danger : wsItem.occupied ? (Theme.hell ? Theme.hellSprite : Theme.accent4) : "transparent"
                            border.width: Math.max(1, Math.floor(Theme.u / 2))
                            border.color: wsItem.modelData.is_urgent ? Theme.danger : wsItem.occupied ? (Theme.hell ? Theme.hellEdge : Theme.edge) : (Theme.hell ? Theme.hellTextDim : Theme.textDim)
                        }
                    }
                }
            }
        }

        // Center: compact ellipsized Lyrics / Now Playing indicator (hidden when nothing playing)
        Item {
            id: centerBox
            anchors.left: leftRow.right
            anchors.right: rightRow.left
            anchors.leftMargin: Theme.u * 3
            anchors.rightMargin: Theme.u * 3
            anchors.verticalCenter: parent.verticalCenter
            height: parent.height - Theme.u * 2
            readonly property string npText: {
                if (!Lyrics.playing)
                    return "";
                if (Config.lyrics.enabled && Lyrics.hasLyrics && Lyrics.current !== "")
                    return Lyrics.current;
                if (Lyrics.title !== "")
                    return Lyrics.artist ? (Lyrics.artist + " - " + Lyrics.title) : Lyrics.title;
                return "";
            }
            visible: npText !== ""

            Row {
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width)
                spacing: Theme.u * 2

                PxIcon {
                    id: npIcon
                    anchors.verticalCenter: parent.verticalCenter
                    name: "music"
                    pixel: Math.max(1, Theme.u - 1)
                    fill: Theme.hell ? Theme.hellAccent : Theme.accent
                }

                PxText {
                    width: Math.max(0, centerBox.width - npIcon.width - Theme.u * 2)
                    anchors.verticalCenter: parent.verticalCenter
                    text: centerBox.npText
                    kind: "tiny"
                    elide: Text.ElideRight
                    color: Theme.hell ? Theme.hellText : Theme.text
                }
            }
        }

        // Right: SIM/Signal, Wi-Fi, Bluetooth, Battery %, Bell unread
        Row {
            id: rightRow
            anchors.right: parent.right
            anchors.rightMargin: Theme.u * 4
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.u * 3

            // Compact pixel signal + SIM badge
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.max(1, Math.floor(Theme.u / 2))
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.max(1, Math.floor(Theme.u / 2))
                    Repeater {
                        model: 4
                        Rectangle {
                            required property int index
                            anchors.bottom: parent.bottom
                            width: Math.max(2, Theme.u)
                            height: Math.max(3, Theme.u * (index + 2))
                            color: (index < win.simBars) ? (win.simOnline ? Theme.ok : (Theme.hell ? Theme.hellText : Theme.text)) : Qt.alpha(Theme.textDim, 0.35)
                        }
                    }
                }
                PxText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.simOnline ? "LTE" : "SIM"
                    kind: "tiny"
                    dim: !win.simOnline
                    color: win.simOnline ? Theme.ok : (Theme.hell ? Theme.hellTextDim : Theme.textDim)
                }
            }

            // Wi-Fi status
            PxIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: !Wifi.enabled || !Wifi.connected ? "wifiOff" : ["wifi1", "wifi1", "wifi2", "wifi", "wifi"][Wifi.bars(Wifi.strength)]
                pixel: Math.max(1, Theme.u - 1)
                opacity: Wifi.hasWifi ? 1 : 0.45
                ink: Theme.hell ? Theme.hellText : (Theme.dark ? Theme.text : Theme.edge)
            }

            // Bluetooth status
            PxIcon {
                visible: Bt.available && Bt.enabled
                anchors.verticalCenter: parent.verticalCenter
                name: "bluetooth"
                pixel: Math.max(1, Theme.u - 1)
                fill: Bt.connectedDevices.length > 0 ? Theme.accent2 : Theme.textDim
                ink: Theme.hell ? Theme.hellText : (Theme.dark ? Theme.text : Theme.edge)
            }

            // Battery %
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.max(1, Math.floor(Theme.u / 2))
                readonly property bool low: Power.discharging && Power.percent <= Config.power.lowAt

                PxIcon {
                    visible: Power.charging || Power.holding
                    anchors.verticalCenter: parent.verticalCenter
                    name: "bolt"
                    pixel: Math.max(1, Theme.u - 1)
                    fill3: Theme.accent3
                }
                PxText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Power.percent + "%"
                    kind: "tiny"
                    font.bold: true
                    color: parent.low ? Theme.danger : (Theme.hell ? Theme.hellText : Theme.text)
                }
            }

            // Notification bell + unread count
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.max(1, Math.floor(Theme.u / 2))

                PxIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: Config.notifications.dnd ? "bellOff" : "bell"
                    pixel: Math.max(1, Theme.u - 1)
                    ink: Notifs.unread > 0 ? Theme.accent : (Theme.hell ? Theme.hellText : (Theme.dark ? Theme.text : Theme.edge))
                }
                PxText {
                    visible: Notifs.unread > 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: String(Notifs.unread)
                    kind: "tiny"
                    font.bold: true
                    color: Config.notifications.dnd ? Theme.textDim : Theme.accent
                }
            }
        }

        // Whole bar tap or swipe-down opens Quick Settings shade
        MouseArea {
            id: barTouch
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            property real startY: 0
            property bool swiped: false
            onPressed: m => {
                startY = m.y;
                swiped = false;
            }
            onPositionChanged: m => {
                if (!pressed || swiped)
                    return;
                if (m.y - startY > 12) {
                    swiped = true;
                    Sounds.play("open");
                    Shell.mobileKeyboardOpen = false;
                    Shell.mobileOverviewOpen = false;
                    Shell.mobileShadeOpen = true;
                }
            }
            onClicked: {
                if (swiped)
                    return;
                Sounds.play("open");
                Shell.mobileKeyboardOpen = false;
                Shell.mobileOverviewOpen = false;
                Shell.mobileShadeOpen = !Shell.mobileShadeOpen;
            }
        }
    }
}
