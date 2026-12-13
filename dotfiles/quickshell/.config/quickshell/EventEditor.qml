// [ NEW EVENT ] / [ EDIT EVENT ] floating window, centred on the screen.
// One shared instance lives in shell.qml; CalendarPanel calls openNew() / openEdit().
// Keys: Tab moves between fields, Ctrl+Enter saves, Esc cancels.
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: win
    visible: false
    required property var store        // shared EventStore from shell.qml

    property string editId: ""          // "" = new event
    property string dateKey: ""
    property string dateLabel: ""
    readonly property var parsedTime: store.parseTime(timeIn.text)
    readonly property bool valid: titleIn.text.trim().length > 0 && parsedTime !== null

    signal finished()

    function openNew(scr, key, label) {
        screen = scr; editId = ""; dateKey = key; dateLabel = label
        titleIn.text = ""; timeIn.text = ""; notesIn.text = ""
        show()
    }
    function openEdit(scr, ev, label) {
        screen = scr; editId = ev.id; dateKey = ev.date; dateLabel = label
        titleIn.text = ev.title
        timeIn.text = ev.time ? store.fmtTime(ev.time) : ""
        notesIn.text = ev.notes || ""
        show()
    }
    function show() { visible = true; titleIn.forceActiveFocus() }
    function close() { visible = false; finished() }
    function commit() {
        if (!valid) return
        store.save({ id: editId, date: dateKey, time: parsedTime,
                     title: titleIn.text.trim(), notes: notesIn.text.trim() })
        close()
    }
    function del() { if (editId) store.remove(editId); close() }

    // no anchors = layer-shell centres us on the screen
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 440 + 2 * frame.glowSize
    implicitHeight: body.implicitHeight + 28 + 2 * frame.borderWidth + 2 * frame.glowSize
    color: "transparent"
    WlrLayershell.namespace: "gooseos-event-editor"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    component Rule: Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.line }
    component FieldBox: Rectangle {
        property bool active: false
        property bool bad: false
        Layout.fillWidth: true
        color: Theme.bg
        border.width: 1
        border.color: bad ? Theme.warn : (active ? Theme.accent : Theme.line)
    }
    component Btn: Rectangle {
        property string text
        property color tint: Theme.accent
        property bool enabled: true
        signal clicked()
        implicitWidth: btnText.implicitWidth + 24; implicitHeight: 24
        color: enabled && btnMouse.containsMouse ? tint : "transparent"
        border.width: 1
        border.color: enabled ? tint : Theme.line
        TermText {
            id: btnText
            anchors.centerIn: parent
            text: parent.text; label: true; font.bold: true
            color: !parent.enabled ? Theme.line : (btnMouse.containsMouse ? Theme.bg : parent.tint)
        }
        MouseArea {
            id: btnMouse
            anchors.fill: parent; hoverEnabled: true
            cursorShape: parent.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (parent.enabled) parent.clicked()
        }
    }

    GradientFrame {
        id: frame
        anchors.fill: parent
        anchors.margins: glowSize
        glowColor: Theme.ok
        glowSize: 12

        Item {
            anchors.fill: parent
            Keys.onEscapePressed: win.close()
            Keys.onPressed: e => {
                if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && (e.modifiers & Qt.ControlModifier)) {
                    win.commit(); e.accepted = true
                }
            }

            ColumnLayout {
                id: body
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    TermText {
                        text: win.editId ? "[ EDIT EVENT ]" : "[ NEW EVENT ]"
                        label: true; color: Theme.accent; font.bold: true; Layout.fillWidth: true
                    }
                    TermText { text: win.dateLabel; font.bold: true; color: Theme.ok }
                }
                Rule {}

                // ---- title ----
                TermText { text: "TITLE"; label: true }
                FieldBox {
                    implicitHeight: 30
                    active: titleIn.activeFocus
                    TextInput {
                        id: titleIn
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.accent; selectionColor: Theme.accent; selectedTextColor: Theme.bg
                        font.family: Theme.font; font.pixelSize: Theme.body
                        clip: true
                        KeyNavigation.tab: timeIn
                        onAccepted: timeIn.forceActiveFocus()
                        TermText {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !parent.text && !parent.activeFocus
                            text: "What's happening?"; color: Theme.line
                        }
                    }
                }

                // ---- time ----
                RowLayout {
                    Layout.fillWidth: true
                    TermText { text: "TIME"; label: true; Layout.fillWidth: true }
                    TermText {
                        label: true
                        text: win.parsedTime === null ? "INVALID TIME"
                            : win.parsedTime === "" ? "ALL DAY · NO REMINDER"
                            : "→ " + win.store.fmtTime(win.parsedTime) + " · REMINDER ON"
                        color: win.parsedTime === null ? Theme.warn : Theme.ok
                    }
                }
                FieldBox {
                    implicitHeight: 30
                    active: timeIn.activeFocus
                    bad: win.parsedTime === null
                    TextInput {
                        id: timeIn
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.accent; selectionColor: Theme.accent; selectedTextColor: Theme.bg
                        font.family: Theme.font; font.pixelSize: Theme.body
                        clip: true
                        KeyNavigation.tab: notesIn
                        KeyNavigation.backtab: titleIn
                        onAccepted: notesIn.forceActiveFocus()
                        TermText {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !parent.text && !parent.activeFocus
                            text: "e.g. 9:30 pm, 14:00, noon. Blank = all day"; color: Theme.line
                        }
                    }
                }

                // ---- notes ----
                TermText { text: "NOTES"; label: true }
                FieldBox {
                    implicitHeight: 110
                    active: notesIn.activeFocus
                    Flickable {
                        id: notesFlick
                        anchors { fill: parent; margins: 8 }
                        contentWidth: width
                        contentHeight: notesIn.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        function ensureVisible(r) {
                            if (contentY >= r.y) contentY = r.y
                            else if (contentY + height <= r.y + r.height) contentY = r.y + r.height - height
                        }
                        TextEdit {
                            id: notesIn
                            width: notesFlick.width
                            wrapMode: TextEdit.Wrap
                            color: Theme.accent; selectionColor: Theme.accent; selectedTextColor: Theme.bg
                            font.family: Theme.font; font.pixelSize: Theme.body
                            onCursorRectangleChanged: notesFlick.ensureVisible(cursorRectangle)
                            KeyNavigation.backtab: timeIn
                            Keys.onTabPressed: titleIn.forceActiveFocus()
                            TermText {
                                visible: !parent.text && !parent.activeFocus
                                text: "Optional"; color: Theme.line
                            }
                        }
                    }
                }

                Rule {}
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Btn { text: "DELETE"; tint: Theme.warn; visible: win.editId !== ""; onClicked: win.del() }
                    Item { Layout.fillWidth: true }
                    Btn { text: "CANCEL"; tint: Theme.dim; onClicked: win.close() }
                    Btn { text: "SAVE"; tint: Theme.ok; enabled: win.valid; onClicked: win.commit() }
                }
            }
        }
    }
}
