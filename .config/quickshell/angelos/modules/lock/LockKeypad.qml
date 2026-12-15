pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// Touch PIN/passcode keypad for mobile lock screens (NGO / Heaven / 2004).
Item {
    id: root

    property bool heaven: false
    property bool dark: false
    property bool busy: false
    property real maxWidth: 300

    signal digit(string d)
    signal backspace
    signal clearAll
    signal submit

    readonly property int gap: Math.max(4, Theme.u * 3)
    readonly property int keyW: Math.max(48, Math.floor((Math.min(maxWidth, 300) - gap * 2) / 3))
    readonly property int keyH: Math.max(44, Theme.u * 22)

    implicitWidth: keyW * 3 + gap * 2
    implicitHeight: keyH * 4 + gap * 3

    Grid {
        anchors.fill: parent
        columns: 3
        columnSpacing: root.gap
        rowSpacing: root.gap

        Repeater {
            model: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "⌫", "0", "✓"]
            Item {
                id: btn
                required property string modelData
                readonly property bool isEnter: modelData === "✓"
                readonly property bool isBack: modelData === "⌫"
                width: root.keyW
                height: root.keyH
                opacity: root.busy && !isEnter ? 0.65 : 1

                HeavenPlate {
                    visible: root.heaven
                    anchors.fill: parent
                    corner: 2
                    dark: root.dark
                    shadow: false
                    fill: btn.isEnter ? (mouse.pressed ? "#e8b84a" : root.dark ? "#d9a94a" : "#fff0c4") : mouse.pressed ? (root.dark ? "#202b5c" : "#d8e9ff") : (root.dark ? "#13193b" : "#ffffff")
                    rim: btn.isEnter ? "#e8b84a" : (root.dark ? "#4a5a9a" : "#a9cdf2")
                }

                PxBox {
                    visible: !root.heaven
                    anchors.fill: parent
                    sunken: mouse.pressed
                    shadow: !mouse.pressed && Config.appearance.shadows
                    shadowSize: Theme.u
                    color: btn.isEnter ? (mouse.pressed ? Qt.darker(Theme.accent, 1.1) : Theme.accent) : btn.isBack ? (mouse.pressed ? Theme.sunken : Theme.faceAlt) : (mouse.pressed ? Theme.sunken : Theme.face)
                }

                PxText {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: mouse.pressed && !root.heaven ? Theme.u : 0
                    anchors.verticalCenterOffset: mouse.pressed && !root.heaven ? Theme.u : 0
                    text: btn.isEnter ? ("✓ " + I18n.t("Вход", "Unlock")) : btn.modelData
                    kind: btn.isEnter ? "body" : "title"
                    font.bold: true
                    color: btn.isEnter ? (root.heaven ? "#2f3d6e" : Theme.inkOn(Theme.accent)) : (root.heaven ? (root.dark ? "#e8ecff" : "#2f3d6e") : Theme.text)
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Sounds.play("click");
                        if (btn.isBack)
                            root.backspace();
                        else if (btn.isEnter)
                            root.submit();
                        else
                            root.digit(btn.modelData);
                    }
                    onPressAndHold: {
                        if (btn.isBack) {
                            Sounds.play("click");
                            root.clearAll();
                        }
                    }
                }
            }
        }
    }
}
