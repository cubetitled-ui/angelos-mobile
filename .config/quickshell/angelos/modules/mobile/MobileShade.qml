pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Pull-down Quick Settings & Notification shade (480x854).
PanelWindow {
    id: win

    readonly property var targetScreen: Shell.focusedScreen || Shell.primaryScreen
    readonly property string outputName: targetScreen ? targetScreen.name : ""

    screen: targetScreen
    visible: Shell.mobile && Shell.mobileShadeOpen && !Shell.locked && !Shell.setupLocked
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: Qt.alpha(Theme.shadow, 0.45)
    WlrLayershell.namespace: "angelos-mobile-shade"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? (Shell.dev ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive) : WlrKeyboardFocus.None

    property bool simDataOn: true
    property bool wwanChecked: false
    property bool hasWwan: false
    readonly property var nightlightPlugin: Plugins.enabledPlugins.find(p => p.id === "nightlight") || null
    readonly property bool nightOn: nightlightPlugin ? Plugins.context(nightlightPlugin).get("on", true) : !!ScreenTune.night
    readonly property real brightnessValue: Backlight.available ? Backlight.level : Math.max(0, Math.min(1, (ScreenTune.brightnessOf(outputName) - 0.3) / 0.7))

    function toggleNightLight() {
        if (nightlightPlugin) {
            const ctx = Plugins.context(nightlightPlugin);
            ctx.set("on", !ctx.get("on", true));
        } else if (ScreenTune.night) {
            ScreenTune.night = null;
        } else {
            ScreenTune.night = {
                "day": 3900,
                "night": 3900,
                "sunrise": "07:00",
                "sunset": "20:00"
            };
        }
    }

    function setBrightness(v) {
        const clamped = Math.max(0.02, Math.min(1, v));
        if (Backlight.available) {
            Backlight.set(clamped, true);
        } else if (outputName) {
            const b = Math.round((0.3 + clamped * 0.7) * 100) / 100;
            ScreenTune.setTune(outputName, "brightness", b >= 0.99 ? null : b);
        }
    }

    function toggleSimData() {
        simDataOn = !simDataOn;
        if (hasWwan)
            Quickshell.execDetached(["nmcli", "radio", "wwan", simDataOn ? "on" : "off"]);
    }

    onVisibleChanged: {
        if (visible) {
            Notifs.markRead();
            if (!wwanChecked)
                wwanProbe.running = true;
            card.yOffset = 0;
            focusTrap.forceActiveFocus();
        }
    }

    Process {
        id: wwanProbe
        command: ["sh", "-c", "command -v nmcli >/dev/null && nmcli -t -f WWAN radio 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                win.wwanChecked = true;
                const s = text.trim().toLowerCase();
                if (s === "enabled" || s === "disabled") {
                    win.hasWwan = true;
                    win.simDataOn = (s === "enabled");
                }
            }
        }
    }

    SystemClock {
        id: clock
        enabled: win.visible
        precision: SystemClock.Minutes
    }

    Item {
        id: focusTrap
        anchors.fill: parent
        Keys.onEscapePressed: Shell.mobileShadeOpen = false
    }

    // Backdrop tap closes shade
    MouseArea {
        anchors.fill: parent
        onClicked: Shell.mobileShadeOpen = false
    }

    // Inline fat touch slider (>= 38px hit height) in authentic PxBox style
    component ShadeSlider: Item {
        id: sl
        property string iconName: "sun"
        property real value: 0
        property int pct: Math.round(value * 100)
        property color fillColor: Theme.accent
        signal moved(real v)

        implicitHeight: Math.max(40, Theme.u * 20)

        Row {
            anchors.fill: parent
            spacing: Theme.u * 3

            PxBox {
                width: Math.max(36, Theme.u * 18)
                height: Math.max(36, Theme.u * 18)
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.faceAlt
                PxIcon {
                    anchors.centerIn: parent
                    name: sl.iconName
                    pixel: Theme.u
                }
            }

            Item {
                id: trackBox
                width: Math.max(80, parent.width - Math.max(36, Theme.u * 18) - pctLbl.width - Theme.u * 6)
                height: sl.height
                anchors.verticalCenter: parent.verticalCenter

                property real _held: NaN
                readonly property real shown: isNaN(_held) ? sl.value : _held
                Connections {
                    target: sl
                    function onValueChanged() {
                        if (!slMouse.pressed)
                            trackBox._held = NaN;
                    }
                }

                PxBox {
                    id: track
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: Math.max(16, Theme.u * 8)
                    sunken: true
                    color: Theme.sunken

                    Rectangle {
                        x: 0
                        y: 0
                        height: Math.max(0, parent.height - track.inset * 2)
                        width: Math.max(0, Math.min(parent.width - track.inset * 2, Math.round((parent.width - track.inset * 2) * trackBox.shown)))
                        color: sl.fillColor
                    }
                }

                PxBox {
                    id: thumb
                    width: Math.max(22, Theme.u * 11)
                    height: Math.max(28, Theme.u * 14)
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(parent.width - width, trackBox.shown * (parent.width - width)))
                    color: slMouse.pressed ? Theme.faceAlt : Theme.face

                    PxIcon {
                        anchors.centerIn: parent
                        name: "heartSmall"
                        pixel: Math.max(1, Theme.u - 1)
                    }
                }

                MouseArea {
                    id: slMouse
                    anchors.fill: parent
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor
                    function apply(mx) {
                        const span = Math.max(1, trackBox.width - thumb.width);
                        const f = Math.max(0, Math.min(1, (mx - thumb.width / 2) / span));
                        trackBox._held = f;
                        sl.moved(f);
                    }
                    onPressed: m => apply(m.x)
                    onPositionChanged: m => {
                        if (pressed)
                            apply(m.x);
                    }
                    onReleased: holdReset.restart()
                    onCanceled: holdReset.restart()
                }
                Timer {
                    id: holdReset
                    interval: 1200
                    onTriggered: if (!slMouse.pressed)
                        trackBox._held = NaN
                }
            }

            PxText {
                id: pctLbl
                width: Math.max(40, Theme.u * 20)
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignRight
                kind: "tiny"
                font.bold: true
                text: sl.pct + "%"
            }
        }
    }

    component QuickTile: Item {
        id: qt
        property string iconName: "heart"
        property string label: ""
        property bool active: false
        signal triggered
        signal longPressed

        PxBox {
            anchors.fill: parent
            sunken: tileMouse.pressed || qt.active
            shadow: Theme.zine && !qt.active && !tileMouse.pressed
            shadowSize: Theme.u
            color: qt.active ? Theme.mix(Theme.face, Theme.accent, Theme.dark ? 0.38 : 0.25) : tileMouse.pressed ? Theme.sunken : Theme.faceAlt
            edgeColor: qt.active ? Theme.accent : Theme.edge

            Column {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: (tileMouse.pressed || qt.active) ? Theme.u : 0
                anchors.verticalCenterOffset: (tileMouse.pressed || qt.active) ? Theme.u : 0
                width: parent.width - Theme.u * 2
                spacing: Theme.u

                PxIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: qt.iconName
                    pixel: Theme.u
                    fill: qt.active ? Theme.accent : Theme.accent2
                }
                PxText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    kind: "tiny"
                    font.bold: qt.active
                    text: qt.label
                }
            }
        }

        MouseArea {
            id: tileMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            pressAndHoldInterval: 450
            property bool held: false
            onPressed: held = false
            onPressAndHold: {
                held = true;
                Sounds.play("open");
                qt.longPressed();
            }
            onClicked: {
                if (held)
                    return;
                Sounds.play("click");
                qt.triggered();
            }
        }
    }

    // Top PxBox shade card
    PxBox {
        id: card
        property real yOffset: 0
        width: Math.min(468, win.width - Theme.u * 6)
        height: Math.min(win.height - Theme.u * 10, shadeCol.implicitHeight + card.inset * 2 + Theme.u * 2)
        anchors.horizontalCenter: parent.horizontalCenter
        y: Theme.u * 3 + yOffset
        shadow: true
        color: Qt.alpha(Theme.face, Math.max(0.94, Theme.panelAlpha))

        // Swallow clicks inside the card so backdrop MouseArea doesn't close it
        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: shadeCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: Theme.u * 3

            // Header: Date, Battery %, compact Settings, Lock, Power
            Row {
                id: headerRow
                width: parent.width
                height: Math.max(38, Theme.u * 19)
                spacing: Theme.u * 2

                Column {
                    width: Math.max(80, parent.width - headerBtns.width - Theme.u * 2)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    PxText {
                        width: parent.width
                        elide: Text.ElideRight
                        kind: "body"
                        font.bold: true
                        text: I18n.locale.toString(clock.date, I18n.english ? "ddd, MMM d" : "ddd, d MMM")
                    }
                    Row {
                        spacing: Theme.u * 2
                        PxIcon {
                            visible: Power.charging || Power.holding
                            anchors.verticalCenter: parent.verticalCenter
                            name: "bolt"
                            pixel: Math.max(1, Theme.u - 1)
                            fill3: Theme.accent3
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "tiny"
                            dim: !Power.discharging || Power.percent > Config.power.lowAt
                            color: Power.discharging && Power.percent <= Config.power.lowAt ? Theme.danger : Theme.textDim
                            text: Power.percent + "%" + (Power.statusText ? " · " + Power.statusText : "")
                            elide: Text.ElideRight
                            width: Math.min(implicitWidth, headerRow.width - headerBtns.width - Theme.u * 10)
                        }
                    }
                }

                Row {
                    id: headerBtns
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.u * 2

                    PxButton {
                        icon: "gear"
                        implicitWidth: Math.max(38, Theme.u * 19)
                        implicitHeight: Math.max(38, Theme.u * 19)
                        onClicked: {
                            Sounds.play("click");
                            Shell.mobileShadeOpen = false;
                            Shell.openSettings("");
                        }
                    }
                    PxButton {
                        icon: "lock"
                        implicitWidth: Math.max(38, Theme.u * 19)
                        implicitHeight: Math.max(38, Theme.u * 19)
                        onClicked: {
                            Sounds.play("click");
                            Shell.mobileShadeOpen = false;
                            Shell.lock();
                        }
                    }
                    PxButton {
                        icon: "power"
                        danger: true
                        implicitWidth: Math.max(38, Theme.u * 19)
                        implicitHeight: Math.max(38, Theme.u * 19)
                        onClicked: {
                            Sounds.play("click");
                            Shell.mobileShadeOpen = false;
                            Shell.sessionOpen = true;
                        }
                    }
                }
            }

            // 4x2 Quick Toggle Tiles
            Grid {
                id: tileGrid
                width: parent.width
                columns: 4
                spacing: Theme.u * 2
                readonly property int tileW: Math.floor((width - spacing * 3) / 4)
                readonly property int tileH: Math.max(52, Theme.u * 26)

                QuickTile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    iconName: Wifi.enabled ? "wifi" : "wifiOff"
                    label: Wifi.connected ? Wifi.connected.name : "Wi-Fi"
                    active: Wifi.enabled
                    onTriggered: Wifi.setEnabled(!Wifi.enabled)
                    onLongPressed: {
                        Shell.mobileShadeOpen = false;
                        Shell.openSettings("network");
                    }
                }

                QuickTile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    iconName: "phone"
                    label: win.simDataOn ? I18n.t("Сеть", "Data") : I18n.t("Выкл", "Off")
                    active: win.simDataOn
                    onTriggered: win.toggleSimData()
                }

                QuickTile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    iconName: Bt.enabled ? "bluetooth" : "bluetoothOff"
                    label: Bt.connectedDevices.length ? Bt.connectedDevices[0].name : "BT"
                    active: Bt.enabled
                    onTriggered: Bt.setEnabled(!Bt.enabled)
                    onLongPressed: {
                        Shell.mobileShadeOpen = false;
                        Shell.openSettings("bluetooth");
                    }
                }

                QuickTile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    iconName: Theme.night ? "moon" : "sun"
                    label: Theme.night ? I18n.t("Тёмная", "Dark") : I18n.t("Светлая", "Light")
                    active: Theme.night
                    onTriggered: Config.appearance.mode = Theme.night ? "light" : "dark"
                }

                QuickTile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    iconName: "sparkle"
                    label: I18n.t("Ночной", "Night")
                    active: win.nightOn
                    onTriggered: win.toggleNightLight()
                }

                QuickTile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    iconName: "coffee"
                    label: I18n.t("Не спать", "Awake")
                    active: Awake.active
                    onTriggered: Awake.set("toggle")
                }

                QuickTile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    iconName: Audio.muted ? "speakerMute" : "speaker"
                    label: Audio.muted ? I18n.t("Без звука", "Muted") : I18n.t("Звук", "Sound")
                    active: Audio.muted
                    onTriggered: Audio.toggleMute()
                }

                QuickTile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    iconName: "keyboard"
                    label: I18n.t("Клава", "Keys")
                    active: Shell.mobileKeyboardOpen
                    onTriggered: {
                        Shell.mobileShadeOpen = false;
                        Shell.mobileKeyboardOpen = !Shell.mobileKeyboardOpen;
                    }
                }
            }

            // Brightness & Volume fat touch sliders (>= 38px hit height)
            ShadeSlider {
                width: parent.width
                iconName: "sun"
                value: win.brightnessValue
                fillColor: Theme.accent2
                onMoved: v => win.setBrightness(v)
            }

            ShadeSlider {
                width: parent.width
                iconName: Audio.muted ? "speakerMute" : "speaker"
                value: Math.min(1, Audio.volume)
                fillColor: Audio.muted ? Theme.textDim : Theme.accent
                onMoved: v => Audio.setVolume(Math.round(v * 100) / 100)
            }

            // Compact Now Playing strip when a player has a track
            PxBox {
                visible: !!Lyrics.player && Lyrics.title !== ""
                width: parent.width
                height: Math.max(44, Theme.u * 22)
                color: Theme.faceAlt

                Row {
                    anchors.fill: parent
                    anchors.margins: Theme.u * 2
                    spacing: Theme.u * 2

                    PxIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "music"
                        pixel: Theme.u
                    }
                    Column {
                        width: Math.max(40, parent.width - Theme.u * 12 - mediaBtns.width)
                        anchors.verticalCenter: parent.verticalCenter
                        PxText {
                            width: parent.width
                            elide: Text.ElideRight
                            font.bold: true
                            kind: "tiny"
                            text: Lyrics.title || ""
                        }
                        PxText {
                            visible: Lyrics.artist !== ""
                            width: parent.width
                            elide: Text.ElideRight
                            kind: "tiny"
                            dim: true
                            text: Lyrics.artist
                        }
                    }
                    Row {
                        id: mediaBtns
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.u
                        PxButton {
                            icon: "prev"
                            implicitWidth: Math.max(36, Theme.u * 18)
                            implicitHeight: Math.max(36, Theme.u * 18)
                            enabled: !!Lyrics.player && Lyrics.player.canGoPrevious
                            onClicked: if (Lyrics.player) Lyrics.player.previous()
                        }
                        PxButton {
                            icon: Lyrics.playing ? "pause" : "play"
                            accent: Lyrics.playing
                            implicitWidth: Math.max(36, Theme.u * 18)
                            implicitHeight: Math.max(36, Theme.u * 18)
                            enabled: !!Lyrics.player && Lyrics.player.canTogglePlaying
                            onClicked: if (Lyrics.player) Lyrics.player.togglePlaying()
                        }
                        PxButton {
                            icon: "next"
                            implicitWidth: Math.max(36, Theme.u * 18)
                            implicitHeight: Math.max(36, Theme.u * 18)
                            enabled: !!Lyrics.player && Lyrics.player.canGoNext
                            onClicked: if (Lyrics.player) Lyrics.player.next()
                        }
                    }
                }
            }

            // Notifications header + DND + Clear All
            Row {
                id: notifHeader
                width: parent.width
                height: Math.max(38, Theme.u * 19)
                spacing: Theme.u * 2

                PxText {
                    width: Math.max(60, parent.width - dndBtn.width - clearBtn.width - Theme.u * 4)
                    anchors.verticalCenter: parent.verticalCenter
                    kind: "body"
                    font.bold: true
                    elide: Text.ElideRight
                    text: I18n.t("Уведомления", "Notifications") + (Notifs.history.length ? " (" + Notifs.history.length + ")" : "")
                }

                PxButton {
                    id: dndBtn
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Config.notifications.dnd ? "bellOff" : "bell"
                    text: I18n.t("Тихо", "DND")
                    checked: Config.notifications.dnd
                    implicitHeight: Math.max(36, Theme.u * 18)
                    onClicked: {
                        Sounds.play("click");
                        Config.notifications.dnd = !Config.notifications.dnd;
                    }
                }

                PxButton {
                    id: clearBtn
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "trash"
                    text: I18n.t("Очистить", "Clear all")
                    enabled: Notifs.history.length > 0
                    implicitHeight: Math.max(36, Theme.u * 18)
                    onClicked: {
                        Sounds.play("click");
                        Notifs.clearHistory();
                    }
                }
            }

            // Scrollable Notification History
            PxBox {
                width: parent.width
                height: Math.min(Math.max(Theme.u * 48, win.height - 520), Math.max(Theme.u * 44, notifCol.implicitHeight + Theme.u * 6))
                sunken: true
                color: Qt.alpha(Theme.sunken, 0.78)

                Flickable {
                    anchors.fill: parent
                    anchors.margins: Theme.u * 2
                    contentHeight: notifCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: notifCol
                        width: parent.width
                        spacing: Theme.u * 2

                        PxText {
                            visible: Notifs.history.length === 0
                            width: parent.width
                            height: Theme.u * 30
                            horizontalAlignment: Text.AlignHCenter
                            text: I18n.t("никто не пишет… ♡", "No activity… ♡")
                            dim: true
                        }

                        Repeater {
                            model: Notifs.history
                            PxBox {
                                id: nCard
                                required property var modelData
                                width: notifCol.width
                                height: Math.max(Theme.u * 22, nCol.implicitHeight + Theme.u * 5)
                                color: Theme.face

                                AppIcon {
                                    id: nIcon
                                    x: Theme.u * 2
                                    y: Theme.u * 2
                                    iconName: nCard.modelData.icon || ""
                                    size: Theme.u * 10
                                }

                                Column {
                                    id: nCol
                                    x: nIcon.width + Theme.u * 5
                                    y: Theme.u * 2
                                    width: Math.max(40, parent.width - x - delBtn.width - Theme.u * 4)
                                    spacing: 1

                                    PxText {
                                        width: parent.width
                                        text: nCard.modelData.summary || ""
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }
                                    PxText {
                                        visible: (nCard.modelData.body || "") !== ""
                                        width: parent.width
                                        text: Notifs.safeMarkup(nCard.modelData.body)
                                        textFormat: Text.StyledText
                                        linkColor: Theme.accent2
                                        onLinkActivated: l => Notifs.openLink(l)
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                        kind: "tiny"
                                        dim: true
                                    }
                                    PxText {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: (nCard.modelData.appName || "") + " · " + Qt.formatTime(new Date(nCard.modelData.time || 0), "HH:mm")
                                        kind: "tiny"
                                        dim: true
                                    }
                                }

                                PxButton {
                                    id: delBtn
                                    anchors.right: parent.right
                                    anchors.rightMargin: Theme.u
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: "close"
                                    implicitWidth: Math.max(36, Theme.u * 18)
                                    implicitHeight: Math.max(36, Theme.u * 18)
                                    onClicked: Notifs.removeHistory(nCard.modelData.hid)
                                }
                            }
                        }
                    }
                }
            }

            // Bottom swipe-up / tap handle to close shade
            Item {
                id: handle
                width: parent.width
                height: Math.max(36, Theme.u * 16)

                PxBox {
                    anchors.centerIn: parent
                    width: Theme.u * 32
                    height: Theme.u * 4
                    color: Theme.accent
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    property real startY: 0
                    property bool closedBySwipe: false
                    onPressed: m => {
                        startY = m.y;
                        closedBySwipe = false;
                        card.yOffset = 0;
                    }
                    onPositionChanged: m => {
                        if (!pressed || closedBySwipe)
                            return;
                        const dy = m.y - startY;
                        if (dy < 0)
                            card.yOffset = Math.max(-80, dy * 0.5);
                        if (dy < -24) {
                            closedBySwipe = true;
                            card.yOffset = 0;
                            Sounds.play("click");
                            Shell.mobileShadeOpen = false;
                        }
                    }
                    onReleased: card.yOffset = 0
                    onCanceled: card.yOffset = 0
                    onClicked: {
                        if (!closedBySwipe) {
                            Sounds.play("click");
                            Shell.mobileShadeOpen = false;
                        }
                    }
                }
            }
        }
    }
}
