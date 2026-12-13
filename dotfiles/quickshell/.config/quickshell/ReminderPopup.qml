// [ REMINDER ] alert cards, top-right of the focused monitor, below the bar.
// Shows EventStore.alerts (fired, not dismissed, not snoozed). That state is saved in
// events.json, so cards still showing or snoozed come back after a reboot.
// DISMISS closes a card; SNOOZE 10M hides it and brings it back later.
// Several due at once stack. Doesn't take keyboard focus, so it never interrupts typing.
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: pop
    required property var store         // shared EventStore from shell.qml

    readonly property int snoozeMinutes: 10

    property real nowMs: Date.now()
    Timer {   // un-snooze cards and refresh "N MIN AGO"
        interval: 5000; repeat: true; running: pop.store.alerts.length > 0
        onTriggered: pop.nowMs = Date.now()
    }

    // Cards currently on screen. Only reassigned when the set actually changes, so the
    // cards aren't rebuilt (and their glow re-pulsed) on every clock tick.
    property var shown: []
    property string shownKey: ""
    function recompute() {
        const s = store.alerts.filter(e => !(e.snoozeUntil > nowMs))
        const k = s.map(e => [e.id, e.time, e.title, e.notes].join("\u0001")).join("\u0002")
        if (k === shownKey) return
        // a new card arrived: show the stack on whichever monitor has focus
        if (s.length > shown.length) {
            const mon = Quickshell.screens.find(m => m.name === Hyprland.focusedMonitor?.name)
            if (mon) screen = mon
        }
        shown = s; shownKey = k
    }
    onNowMsChanged: recompute()
    Connections {
        target: pop.store
        function onAlertsChanged() { pop.nowMs = Date.now(); pop.recompute() }
    }
    Component.onCompleted: recompute()

    visible: shown.length > 0
    anchors { top: true; right: true }
    margins { top: 36; right: 4 }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    implicitWidth: 360 + 2 * 12
    implicitHeight: stack.implicitHeight + 2 * 12
    color: "transparent"
    WlrLayershell.namespace: "gooseos-reminder"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    component Btn: Rectangle {
        property string text
        property color tint: Theme.accent
        signal clicked()
        implicitWidth: btnText.implicitWidth + 24; implicitHeight: 24
        color: btnMouse.containsMouse ? tint : "transparent"
        border.width: 1; border.color: tint
        TermText {
            id: btnText
            anchors.centerIn: parent
            text: parent.text; label: true; font.bold: true
            color: btnMouse.containsMouse ? Theme.bg : parent.tint
        }
        MouseArea {
            id: btnMouse
            anchors.fill: parent; hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    ColumnLayout {
        id: stack
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
        spacing: 16   // room for each card's glow

        Repeater {
            model: pop.shown
            GradientFrame {
                id: card
                required property var modelData
                readonly property var ev: modelData
                readonly property int minsAgo: {
                    const due = pop.store.dueAt(ev)
                    return due ? Math.floor((pop.nowMs - due.getTime()) / 60000) : 0
                }
                Layout.fillWidth: true
                implicitHeight: body.implicitHeight + 24 + 2 * borderWidth
                glowColor: Theme.ok
                glowSize: 12

                // gentle pulse on the glow so it catches the eye
                SequentialAnimation on glowSize {
                    loops: 3
                    NumberAnimation { from: 12; to: 4; duration: 450; easing.type: Easing.InOutQuad }
                    NumberAnimation { from: 4; to: 12; duration: 450; easing.type: Easing.InOutQuad }
                }

                ColumnLayout {
                    id: body
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        TermText { text: "[ REMINDER ]"; label: true; color: Theme.ok; font.bold: true; Layout.fillWidth: true }
                        TermText {
                            text: pop.store.fmtTime(card.ev.time)
                                  + (card.minsAgo >= 1 ? "  ·  " + card.minsAgo + " MIN AGO" : "  ·  NOW")
                            label: true; font.bold: true; color: Theme.accent
                        }
                    }
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.line }

                    TermText {
                        text: card.ev.title
                        font.bold: true
                        font.pixelSize: Theme.body + 3
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                    TermText {
                        visible: card.ev.notes.length > 0
                        text: card.ev.notes
                        color: Theme.dim
                        wrapMode: Text.Wrap
                        maximumLineCount: 6
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        spacing: 8
                        Item { Layout.fillWidth: true }
                        Btn { text: "SNOOZE " + pop.snoozeMinutes + "M"; tint: Theme.dim; onClicked: pop.store.snooze(card.ev.id, pop.snoozeMinutes) }
                        Btn { text: "DISMISS"; tint: Theme.ok; onClicked: pop.store.dismiss(card.ev.id) }
                    }
                }
            }
        }
    }
}
