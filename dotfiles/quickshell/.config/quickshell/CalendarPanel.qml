// [ CALENDAR ] dropdown. One shared instance lives in shell.qml.
// The bar's clock sets `screen` then calls toggle().
// Click a day to select it; its events/reminders list below the grid.
// "+ NEW EVENT" (or Enter / N) opens the floating EventEditor for the selected day;
// click an event in the list to edit or delete it.
// Keys: arrows move the selected day (up/down = week), PgUp/PgDn or scroll = month,
// Home or T = today. Esc or clicking anywhere else closes it (HyprlandFocusGrab).
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: panel
    visible: false
    required property var store         // shared EventStore from shell.qml
    required property var editor        // shared EventEditor from shell.qml
    property real anchorX: 0           // screen-x of the button that opened this, set by Bar.openUnder()

    readonly property int pad: frame.glowSize       // room for the glow

    // Same close/reopen guard as the other dropdowns.
    property real closedAt: 0
    function close() { if (visible) { visible = false; closedAt = Date.now() } }
    function toggle() {
        if (visible) close()
        else if (Date.now() - closedAt > 300) { goToday(); visible = true }
    }

    // ---- calendar state ----
    readonly property var mons: ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE",
                                 "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"]
    readonly property var days: ["SU", "MO", "TU", "WE", "TH", "FR", "SA"]
    readonly property var dayNames: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]

    // "today", following Theme.zulu like the bar clock; refreshed on open and every minute
    property int todayY: 0
    property int todayM: 0
    property int todayD: 0
    function refreshToday() {
        const d = new Date()
        const z = Theme.zulu
        todayY = z ? d.getUTCFullYear() : d.getFullYear()
        todayM = z ? d.getUTCMonth() : d.getMonth()
        todayD = z ? d.getUTCDate() : d.getDate()
    }

    // month being shown
    property int viewY: 0
    property int viewM: 0
    // day selected (its events show below the grid)
    property int selY: 0
    property int selM: 0
    property int selD: 0
    readonly property string selKey: store.key(selY, selM, selD)
    readonly property var selEvents: store.eventsOn(selKey)
    readonly property string selLabel: {
        const d = new Date(selY, selM, selD, 12)
        return dayNames[d.getDay()] + " " + Theme.pad2(selD) + " " + mons[selM].slice(0, 3) + " " + selY
    }

    function select(y, m, d) { selY = y; selM = m; selD = d; viewY = y; viewM = m }
    function goToday() { refreshToday(); select(todayY, todayM, todayD) }
    function shift(n) {
        const m = viewM + n
        viewY += Math.floor(m / 12)
        viewM = ((m % 12) + 12) % 12
    }
    function moveDays(n) {
        const d = new Date(selY, selM, selD + n, 12)
        select(d.getFullYear(), d.getMonth(), d.getDate())
    }
    readonly property bool onTodayMonth: viewY === todayY && viewM === todayM

    function newEvent() { editor.openNew(panel.screen, selKey, selLabel) }
    function editEvent(ev) { editor.openEdit(panel.screen, ev, selLabel) }
    Connections {   // give keyboard back to the calendar when the editor closes
        target: panel.editor
        function onFinished() { if (panel.visible) keyItem.forceActiveFocus() }
    }

    // 42 cells (6 weeks), Sunday first. Dates built at noon UTC to dodge DST edges.
    readonly property var cells: {
        const first = new Date(Date.UTC(viewY, viewM, 1, 12))
        const start = 1 - first.getUTCDay()
        const out = []
        for (let i = 0; i < 42; i++) {
            const d = new Date(Date.UTC(viewY, viewM, start + i, 12))
            out.push({ y: d.getUTCFullYear(), m: d.getUTCMonth(), d: d.getUTCDate(), dow: d.getUTCDay() })
        }
        return out
    }

    // day of year / ISO week for the footer
    function dayOfYear(y, m, d) {
        return Math.round((Date.UTC(y, m, d) - Date.UTC(y, 0, 1)) / 86400000) + 1
    }
    function isoWeek(y, m, d) {
        const t = new Date(Date.UTC(y, m, d))
        const dow = t.getUTCDay() || 7
        t.setUTCDate(t.getUTCDate() + 4 - dow)
        const y1 = new Date(Date.UTC(t.getUTCFullYear(), 0, 1))
        return Math.ceil(((t - y1) / 86400000 + 1) / 7)
    }

    property real nowMs: Date.now()   // for dimming past events
    Timer {
        interval: 60000; running: panel.visible; repeat: true
        onTriggered: { panel.refreshToday(); panel.nowMs = Date.now() }
    }
    onVisibleChanged: if (visible) nowMs = Date.now()

    anchors { top: true; left: true }
    margins {
        top: 36    // bar height (32) + its 1px bottom line + a little breathing room
        left: Math.max(4, Math.min(anchorX - implicitWidth / 2, (screen ? screen.width : 1920) - implicitWidth - 4))
    }
    exclusionMode: ExclusionMode.Normal   // sit below the bar, don't reserve space
    exclusiveZone: 0
    implicitWidth: 320 + 2 * pad
    implicitHeight: body.implicitHeight + 24 + 2 * frame.borderWidth + 2 * pad
    color: "transparent"
    WlrLayershell.namespace: "gooseos-calendar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        windows: [panel, panel.editor]    // typing in the editor shouldn't close the calendar
        active: panel.visible
        onCleared: panel.close()
    }

    component Rule: Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.line }
    component NavBtn: Rectangle {
        property string glyph
        signal clicked()
        implicitWidth: 24; implicitHeight: 20
        color: navMouse.containsMouse ? Theme.accent : "transparent"
        border.width: 1
        border.color: navMouse.containsMouse ? Theme.accent : Theme.line
        TermText {
            anchors.centerIn: parent
            text: parent.glyph
            font.bold: true
            color: navMouse.containsMouse ? Theme.bg : Theme.accent
        }
        MouseArea {
            id: navMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    GradientFrame {
        id: frame
        anchors.fill: parent
        anchors.margins: panel.pad
        gradient: false
        borderWidth: 1
        borderColor: Theme.accent
        glowColor: Theme.accent

        Item {
            id: keyItem
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: panel.close()
            Keys.onLeftPressed: panel.moveDays(-1)
            Keys.onRightPressed: panel.moveDays(1)
            Keys.onUpPressed: panel.moveDays(-7)
            Keys.onDownPressed: panel.moveDays(7)
            Keys.onPressed: e => {
                switch (e.key) {
                    case Qt.Key_PageUp: panel.shift(-1); break
                    case Qt.Key_PageDown: panel.shift(1); break
                    case Qt.Key_Home: case Qt.Key_T: panel.goToday(); break
                    case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_N: panel.newEvent(); break
                    default: return
                }
                e.accepted = true
            }

            ColumnLayout {
                id: body
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                spacing: 8

                // header
                RowLayout {
                    Layout.fillWidth: true
                    TermText { text: "[ CALENDAR ]"; label: true; color: Theme.accent; font.bold: true; Layout.fillWidth: true }
                    TermText { text: "ESC TO CLOSE"; label: true }
                }
                Rule {}

                // month navigation (scroll here or on the grid to flip months)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: e => panel.shift(e.angleDelta.y > 0 ? -1 : 1)
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        NavBtn { glyph: "<"; onClicked: panel.shift(-1) }
                        TermText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: panel.mons[panel.viewM] + " " + panel.viewY
                            font.bold: true
                            font.letterSpacing: Theme.body * 0.12
                            color: panel.onTodayMonth ? Theme.accent : Theme.ok
                            MouseArea {   // click the title to jump back to today
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panel.goToday()
                            }
                        }
                        NavBtn { glyph: ">"; onClicked: panel.shift(1) }
                    }

                    // weekday header + day grid
                    GridLayout {
                        id: grid
                        Layout.fillWidth: true
                        columns: 7
                        rowSpacing: 2
                        columnSpacing: 2
                        readonly property real cellW: (body.width - 6 * columnSpacing) / 7

                        Repeater {
                            model: panel.days
                            TermText {
                                required property string modelData
                                required property int index
                                Layout.preferredWidth: grid.cellW
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                label: true
                                color: index === 0 || index === 6 ? Theme.line : Theme.dim
                            }
                        }

                        Repeater {
                            model: panel.cells
                            Rectangle {
                                id: cell
                                required property var modelData
                                readonly property bool inMonth: modelData.m === panel.viewM
                                readonly property bool isToday: modelData.y === panel.todayY
                                                                && modelData.m === panel.todayM
                                                                && modelData.d === panel.todayD
                                readonly property bool isSel: modelData.y === panel.selY
                                                              && modelData.m === panel.selM
                                                              && modelData.d === panel.selD
                                readonly property bool busy: !!panel.store.busyDays[panel.store.key(modelData.y, modelData.m, modelData.d)]
                                readonly property bool weekend: modelData.dow === 0 || modelData.dow === 6
                                readonly property color fg: isToday ? Theme.bg
                                                          : !inMonth ? Theme.line
                                                          : weekend ? Theme.dim
                                                          : Theme.accent
                                Layout.preferredWidth: grid.cellW
                                implicitHeight: 28
                                color: isToday ? Theme.accent : "transparent"
                                border.width: isSel ? 1 : (cellHover.hovered ? 1 : 0)
                                border.color: isSel ? (isToday ? Theme.ok : Theme.ok) : Theme.dim
                                Rectangle {   // inner ring so the selection still shows on top of "today"
                                    visible: cell.isSel && cell.isToday
                                    anchors { fill: parent; margins: 2 }
                                    color: "transparent"; border.width: 1; border.color: Theme.bg
                                }
                                HoverHandler { id: cellHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler {
                                    onTapped: panel.select(cell.modelData.y, cell.modelData.m, cell.modelData.d)
                                    onDoubleTapped: panel.newEvent()
                                }
                                TermText {
                                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 3 }
                                    text: Theme.pad2(cell.modelData.d)
                                    font.bold: cell.isToday || cell.isSel
                                    color: cell.fg
                                }
                                Rectangle {   // event marker
                                    visible: cell.busy
                                    width: 4; height: 4
                                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 3 }
                                    color: cell.isToday ? Theme.bg : (cell.inMonth ? Theme.ok : Theme.line)
                                }
                            }
                        }
                    }
                }
                Rule {}

                // ---- selected day + its events ----
                RowLayout {
                    Layout.fillWidth: true
                    TermText { text: panel.selLabel; font.bold: true; color: Theme.ok; Layout.fillWidth: true }
                    Rectangle {
                        implicitWidth: addText.implicitWidth + 16; implicitHeight: 22
                        color: addMouse.containsMouse ? Theme.accent : "transparent"
                        border.width: 1; border.color: Theme.accent
                        TermText {
                            id: addText
                            anchors.centerIn: parent
                            text: "+ NEW EVENT"; label: true; font.bold: true
                            color: addMouse.containsMouse ? Theme.bg : Theme.accent
                        }
                        MouseArea {
                            id: addMouse
                            anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.newEvent()
                        }
                    }
                }

                TermText {
                    visible: panel.selEvents.length === 0
                    text: "NOTHING SCHEDULED"; label: true; color: Theme.line
                    Layout.topMargin: 2; Layout.bottomMargin: 2
                }

                Flickable {
                    id: list
                    visible: panel.selEvents.length > 0
                    Layout.fillWidth: true
                    implicitHeight: Math.min(listCol.implicitHeight, 220)
                    contentHeight: listCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: listCol
                        width: list.width
                        spacing: 4
                        Repeater {
                            model: panel.selEvents
                            Rectangle {
                                id: row
                                required property var modelData
                                readonly property var due: panel.store.dueAt(modelData)
                                readonly property bool past: due !== null && due.getTime() < panel.nowMs
                                Layout.fillWidth: true
                                implicitHeight: rowCol.implicitHeight + 10
                                color: rowHover.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08) : "transparent"
                                border.width: 1
                                border.color: rowHover.hovered ? Theme.dim : Theme.line
                                HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: panel.editEvent(row.modelData) }
                                Rectangle {   // left stripe: teal = timed reminder, dim = all day
                                    width: 2
                                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                                    color: row.past ? Theme.line : (row.modelData.time ? Theme.ok : Theme.dim)
                                }
                                ColumnLayout {
                                    id: rowCol
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 5; leftMargin: 10 }
                                    spacing: 1
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        TermText {
                                            text: panel.store.fmtTime(row.modelData.time)
                                            label: true; font.bold: true
                                            color: row.past ? Theme.line : (row.modelData.time ? Theme.ok : Theme.dim)
                                            Layout.preferredWidth: 64
                                        }
                                        TermText {
                                            text: row.modelData.title
                                            font.bold: true
                                            color: row.past ? Theme.dim : Theme.accent
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                    TermText {
                                        visible: row.modelData.notes.length > 0
                                        text: row.modelData.notes
                                        label: true
                                        font.capitalization: Font.MixedCase
                                        font.letterSpacing: 0
                                        color: row.past ? Theme.line : Theme.dim
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 72
                                    }
                                }
                            }
                        }
                    }
                }
                Rule {}

                // footer: today's date + day-of-year / week
                RowLayout {
                    Layout.fillWidth: true
                    TermText {
                        text: "TODAY " + Theme.pad2(panel.todayD) + " " + panel.mons[panel.todayM].slice(0, 3)
                        label: true
                        Layout.fillWidth: true
                    }
                    TermText {
                        text: "DAY " + panel.dayOfYear(panel.todayY, panel.todayM, panel.todayD)
                              + "  WK " + Theme.pad2(panel.isoWeek(panel.todayY, panel.todayM, panel.todayD))
                        font.bold: true
                        color: Theme.ok
                    }
                }
                Item { implicitHeight: 2 }
            }
        }
    }
}
