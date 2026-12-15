pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Pixel Win98/NGO virtual keyboard (480x854): EN (QWERTY), RU (ЙЦУКЕН), 123/#+=,
// Shift/Caps, Backspace repeat, Space, Return, Esc, Tab, Arrows, Hide.
PanelWindow {
    id: win

    readonly property var targetScreen: Shell.focusedScreen || Shell.primaryScreen
    screen: targetScreen
    visible: Shell.mobile && Shell.mobileKeyboardOpen && !Shell.setupLocked
    anchors {
        bottom: true
        left: true
        right: true
    }
    margins.bottom: Math.max(46, Theme.u * 23)
    implicitHeight: Math.min(238, Math.round((targetScreen ? targetScreen.height : 854) * 0.30))
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "angelos-mobile-keyboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    function syncHeight() {
        Shell.mobileKeyboardHeight = visible ? implicitHeight : 0;
    }
    onVisibleChanged: syncHeight()
    onImplicitHeightChanged: syncHeight()
    Component.onCompleted: syncHeight()
    Component.onDestruction: Shell.mobileKeyboardHeight = 0

    BackgroundEffect.blurRegion: Config.appearance.blur ? blurRegion : null
    Region {
        id: blurRegion
        item: kbdBox
    }

    property string layout: "en"       // en | ru | num | sym
    property string alphaLayout: "en"  // remembers en vs ru while in num/sym
    property bool shifted: false
    property bool capsLock: false
    property double _lastShiftTap: 0

    readonly property var enRows: [
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l"],
        ["z", "x", "c", "v", "b", "n", "m"]
    ]
    readonly property var ruRows: [
        ["й", "ц", "у", "к", "е", "н", "г", "ш", "щ", "з", "х", "ъ"],
        ["ф", "ы", "в", "а", "п", "р", "о", "л", "д", "ж", "э"],
        ["я", "ч", "с", "м", "и", "т", "ь", "б", "ю"]
    ]
    readonly property var numRows: [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
        ["@", "#", "$", "_", "&", "-", "+", "(", ")", "/"],
        ["*", "\"", "'", ":", ";", "!", "?"]
    ]
    readonly property var symRows: [
        ["~", "`", "|", "^", "°", "=", "{", "}", "\\", "%"],
        ["[", "]", "<", ">", "€", "£", "¥", "₽", "§", "•"],
        ["©", "®", "™", "✓", "♡", "★", "…"]
    ]

    readonly property var activeRows: layout === "ru" ? ruRows : layout === "num" ? numRows : layout === "sym" ? symRows : enRows
    readonly property bool isAlpha: layout === "en" || layout === "ru"
    readonly property bool upper: isAlpha && (shifted || capsLock)

    function keyClickSound() {
        if (Sounds.enabled("key"))
            Sounds.play("key");
        else
            Sounds.playSoft("click", 0.35);
    }

    function activeShellInput() {
        const inp = Shell.mobileTextInput;
        if (!inp || !inp.visible)
            return null;
        if (inp.Window && inp.Window.window && !inp.Window.window.visible)
            return null;
        return inp;
    }

    function sendText(ch) {
        keyClickSound();
        const inp = activeShellInput();
        if (inp) {
            const target = inp.input || inp;
            if (typeof target.insert === "function") {
                const s = Math.min(target.selectionStart, target.selectionEnd);
                const e = Math.max(target.selectionStart, target.selectionEnd);
                if (e > s)
                    target.remove(s, e);
                target.insert(s, ch);
            } else if (target.text !== undefined) {
                target.text = String(target.text) + ch;
            }
            if (typeof inp.edited === "function")
                inp.edited();
        } else {
            Niri.typeText(ch);
        }
        if (shifted && !capsLock)
            shifted = false;
    }

    function sendBackspace() {
        keyClickSound();
        const inp = activeShellInput();
        if (inp) {
            const target = inp.input || inp;
            if (typeof target.remove === "function") {
                const s = Math.min(target.selectionStart, target.selectionEnd);
                const e = Math.max(target.selectionStart, target.selectionEnd);
                if (e > s)
                    target.remove(s, e);
                else if (s > 0)
                    target.remove(s - 1, s);
            } else if (target.text !== undefined && target.text.length > 0) {
                target.text = target.text.slice(0, -1);
            }
            if (typeof inp.edited === "function")
                inp.edited();
        } else {
            Niri.sendKey("BackSpace");
        }
    }

    function sendSpecial(keysym) {
        keyClickSound();
        const inp = activeShellInput();
        if (inp) {
            const target = inp.input || inp;
            if (keysym === "Return") {
                if (typeof inp.accepted === "function")
                    inp.accepted();
                else if (target !== inp && typeof target.accepted === "function")
                    target.accepted();
                else
                    Niri.sendKey("Return");
                return;
            }
            if (keysym === "Escape") {
                Shell.mobileBack();
                return;
            }
            if (keysym === "Left" && target.cursorPosition !== undefined) {
                target.cursorPosition = Math.max(0, target.cursorPosition - 1);
                return;
            }
            if (keysym === "Right" && target.cursorPosition !== undefined && target.text !== undefined) {
                target.cursorPosition = Math.min(target.text.length, target.cursorPosition + 1);
                return;
            }
        }
        Niri.sendKey(keysym);
    }

    function tapShift() {
        keyClickSound();
        if (!isAlpha) {
            layout = (layout === "num") ? "sym" : "num";
            return;
        }
        const now = Date.now();
        if (capsLock) {
            capsLock = false;
            shifted = false;
        } else if (shifted && now - _lastShiftTap < 350) {
            capsLock = true;
            shifted = true;
        } else {
            shifted = !shifted;
        }
        _lastShiftTap = now;
    }

    function toggleAlphaLang() {
        keyClickSound();
        alphaLayout = (alphaLayout === "en") ? "ru" : "en";
        layout = alphaLayout;
        shifted = false;
        capsLock = false;
    }

    function toggleNumbers() {
        keyClickSound();
        if (isAlpha) {
            layout = "num";
        } else {
            layout = alphaLayout;
        }
    }

    Timer {
        id: bsRepeat
        interval: 420
        repeat: true
        onTriggered: {
            interval = 55;
            win.sendBackspace();
        }
    }

    component KeyCap: Item {
        id: cap
        property string label: ""
        property string subLabel: ""
        property bool active: false
        property bool accent: false
        property bool repeatBackspace: false
        signal pressedKey
        signal longPressedKey

        PxBox {
            anchors.fill: parent
            bevel: Theme.u
            sunken: kMouse.pressed || cap.active
            shadow: Theme.zine && !cap.active && !kMouse.pressed
            shadowSize: Math.max(1, Math.floor(Theme.u / 2))
            color: cap.accent ? Theme.accent : cap.active ? Theme.mix(Theme.face, Theme.accent, Theme.dark ? 0.36 : 0.24) : kMouse.pressed ? Theme.sunken : (Theme.hell ? Theme.hellFace : Theme.face)
            edgeColor: cap.accent ? Theme.accent : (Theme.hell ? Theme.hellEdge : Theme.edge)

            PxText {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: (kMouse.pressed || cap.active) ? Theme.u : 0
                anchors.verticalCenterOffset: (kMouse.pressed || cap.active) ? Theme.u : 0
                text: cap.label
                kind: cap.label.length > 2 ? "tiny" : "body"
                font.bold: cap.accent || cap.active
                color: cap.accent ? Theme.selectText : (Theme.hell ? Theme.hellText : Theme.text)
            }

            PxText {
                visible: cap.subLabel !== ""
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: Theme.u
                text: cap.subLabel
                kind: "tiny"
                dim: true
            }
        }

        MouseArea {
            id: kMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            pressAndHoldInterval: 420
            property bool held: false
            onPressed: {
                held = false;
                if (cap.repeatBackspace) {
                    win.sendBackspace();
                    bsRepeat.interval = 420;
                    bsRepeat.restart();
                }
            }
            onPressAndHold: {
                if (!cap.repeatBackspace && cap.subLabel !== "") {
                    held = true;
                    cap.longPressedKey();
                }
            }
            onReleased: {
                if (cap.repeatBackspace)
                    bsRepeat.stop();
            }
            onCanceled: {
                if (cap.repeatBackspace)
                    bsRepeat.stop();
            }
            onClicked: {
                if (cap.repeatBackspace || held)
                    return;
                cap.pressedKey();
            }
        }
    }

    PxBox {
        id: kbdBox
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

        Column {
            id: col
            anchors.fill: parent
            anchors.leftMargin: Theme.u * 2
            anchors.rightMargin: Theme.u * 2
            anchors.topMargin: Theme.u * 2
            anchors.bottomMargin: Theme.u * 2
            spacing: Theme.u * 2

            readonly property int rowGap: Math.max(2, Theme.u)
            readonly property int utilH: Math.max(28, Math.min(32, Math.floor((height - spacing * 4) * 0.14)))
            readonly property int keyH: Math.max(38, Math.floor((height - utilH - spacing * 4) / 4))

            // Top utility bar: Esc, Tab, Arrows, Layout indicator, Hide
            Row {
                width: parent.width
                height: col.utilH
                spacing: col.rowGap

                KeyCap {
                    width: 44
                    height: parent.height
                    label: "Esc"
                    onPressedKey: win.sendSpecial("Escape")
                }
                KeyCap {
                    width: 44
                    height: parent.height
                    label: "Tab"
                    onPressedKey: win.sendSpecial("Tab")
                }
                KeyCap {
                    width: 36
                    height: parent.height
                    label: "←"
                    onPressedKey: win.sendSpecial("Left")
                }
                KeyCap {
                    width: 36
                    height: parent.height
                    label: "↑"
                    onPressedKey: win.sendSpecial("Up")
                }
                KeyCap {
                    width: 36
                    height: parent.height
                    label: "↓"
                    onPressedKey: win.sendSpecial("Down")
                }
                KeyCap {
                    width: 36
                    height: parent.height
                    label: "→"
                    onPressedKey: win.sendSpecial("Right")
                }

                Item {
                    height: parent.height
                    width: Math.max(8, col.width - (44 + 44 + 36 * 4 + 62 + 44 + col.rowGap * 8))
                }

                KeyCap {
                    width: 62
                    height: parent.height
                    label: win.alphaLayout.toUpperCase()
                    active: win.layout === "ru"
                    onPressedKey: win.toggleAlphaLang()
                }
                KeyCap {
                    width: 44
                    height: parent.height
                    label: "⌄"
                    onPressedKey: {
                        win.keyClickSound();
                        Shell.mobileKeyboardOpen = false;
                    }
                }
            }

            // Row 1
            Item {
                width: parent.width
                height: col.keyH
                Row {
                    id: row1
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: parent.height
                    spacing: col.rowGap
                    readonly property var keys: win.activeRows[0]
                    readonly property int kw: Math.floor((col.width - col.rowGap * (keys.length - 1)) / keys.length)

                    Repeater {
                        model: row1.keys
                        KeyCap {
                            id: key1
                            required property string modelData
                            readonly property string ch: win.upper ? modelData.toUpperCase() : modelData
                            width: row1.kw
                            height: row1.height
                            label: key1.ch
                            subLabel: modelData === "е" ? (win.upper ? "Ё" : "ё") : ""
                            onPressedKey: win.sendText(key1.ch)
                            onLongPressedKey: if (modelData === "е") win.sendText(win.upper ? "Ё" : "ё")
                        }
                    }
                }
            }

            // Row 2
            Item {
                width: parent.width
                height: col.keyH
                Row {
                    id: row2
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: parent.height
                    spacing: col.rowGap
                    readonly property var keys: win.activeRows[1]
                    readonly property int maxW: win.layout === "en" ? Math.floor((col.width - col.rowGap * 9) / 10) : Math.floor((col.width - col.rowGap * (keys.length - 1)) / keys.length)

                    Repeater {
                        model: row2.keys
                        KeyCap {
                            id: key2
                            required property string modelData
                            readonly property string ch: win.upper ? modelData.toUpperCase() : modelData
                            width: row2.maxW
                            height: row2.height
                            label: key2.ch
                            onPressedKey: win.sendText(key2.ch)
                        }
                    }
                }
            }

            // Row 3: Shift + keys + Backspace
            Item {
                width: parent.width
                height: col.keyH
                Row {
                    id: row3
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: parent.height
                    spacing: col.rowGap
                    readonly property var keys: win.activeRows[2]
                    readonly property int sideW: win.layout === "ru" ? 44 : 56
                    readonly property int kw: Math.min(46, Math.floor((col.width - sideW * 2 - col.rowGap * (keys.length + 1)) / keys.length))

                    KeyCap {
                        width: row3.sideW
                        height: row3.height
                        label: win.isAlpha ? (win.capsLock ? "⇪" : "⇧") : (win.layout === "num" ? "#+=" : "123")
                        active: win.isAlpha ? (win.shifted || win.capsLock) : (win.layout === "sym")
                        onPressedKey: win.tapShift()
                    }

                    Repeater {
                        model: row3.keys
                        KeyCap {
                            id: key3
                            required property string modelData
                            readonly property string ch: win.upper ? modelData.toUpperCase() : modelData
                            width: row3.kw
                            height: row3.height
                            label: key3.ch
                            onPressedKey: win.sendText(key3.ch)
                        }
                    }

                    KeyCap {
                        width: row3.sideW
                        height: row3.height
                        label: "⌫"
                        repeatBackspace: true
                    }
                }
            }

            // Row 4: 123/ABC, Lang, comma, Space, period, Return, Hide
            Row {
                id: row4
                width: parent.width
                height: col.keyH
                spacing: col.rowGap
                readonly property int spaceW: Math.max(96, width - (54 + 44 + 36 + 36 + 62 + 38 + col.rowGap * 6))

                KeyCap {
                    width: 54
                    height: row4.height
                    label: win.isAlpha ? "123" : "ABC"
                    active: !win.isAlpha
                    onPressedKey: win.toggleNumbers()
                }
                KeyCap {
                    width: 44
                    height: row4.height
                    label: win.alphaLayout === "en" ? "RU" : "EN"
                    onPressedKey: win.toggleAlphaLang()
                }
                KeyCap {
                    width: 36
                    height: row4.height
                    label: ","
                    onPressedKey: win.sendText(",")
                }
                KeyCap {
                    width: row4.spaceW
                    height: row4.height
                    label: win.layout === "ru" ? "пробел" : "space"
                    onPressedKey: win.sendText(" ")
                }
                KeyCap {
                    width: 36
                    height: row4.height
                    label: "."
                    onPressedKey: win.sendText(".")
                }
                KeyCap {
                    width: 62
                    height: row4.height
                    label: "⏎"
                    accent: true
                    onPressedKey: win.sendSpecial("Return")
                }
                KeyCap {
                    width: 38
                    height: row4.height
                    label: "⌄"
                    onPressedKey: {
                        win.keyClickSound();
                        Shell.mobileKeyboardOpen = false;
                    }
                }
            }
        }
    }
}
