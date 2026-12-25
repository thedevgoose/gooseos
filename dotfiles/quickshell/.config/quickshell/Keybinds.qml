// [ KEYBINDS // CHEAT SHEET ] floating keybind list.
// Toggle: qs ipc call keybinds toggle   (bound to mainMod + K in hyprland.lua)
// Hyprland binds are read fresh from ~/.config/hypr/*.lua every time this opens
// (keybinds.py), so new hl.bind(...) lines show up without touching this file.
// Give a bind a nicer name with a comment at the end of its line:
//   hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("firefox"))   -- desc: Web browser
// Keys: type to filter, Up/Down or wheel to scroll, Esc (or click outside) to close.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: win
    visible: false

    // ---- Manual entries ----
    // Binds that keybinds.py can't see (other apps, or keys handled outside Hyprland).
    // Shown in their own sections. Copy the example, uncomment it, and edit:
    //   cat:   section name (an existing one like "APPS" merges into it)
    //   keys:  each key is one chip
    //   desc:  what it does
    readonly property var manualBinds: [
        // { cat: "CUSTOM", keys: ["SUPER", "SHIFT", "B"], desc: "Example: open browser" },

        // Quickshell panels (from the Keys.on... handlers in these QML files)
        { cat: "QUICKSHELL", keys: ["Esc"],                desc: "Close any panel / popup" },
        { cat: "QUICKSHELL", keys: ["↑", "↓"],             desc: "Launcher: move selection" },
        { cat: "QUICKSHELL", keys: ["Enter"],              desc: "Launcher: run selected app" },
        { cat: "QUICKSHELL", keys: ["←", "→", "↑", "↓"],   desc: "Calendar: move by day / week" },
        { cat: "QUICKSHELL", keys: ["PgUp", "PgDn"],       desc: "Calendar: previous / next month" },
        { cat: "QUICKSHELL", keys: ["T"],                  desc: "Calendar: jump to today (also Home)" },
        { cat: "QUICKSHELL", keys: ["N"],                  desc: "Calendar: new event (also Enter)" },
        { cat: "QUICKSHELL", keys: ["CTRL", "Enter"],      desc: "Event editor: save event" },
        { cat: "QUICKSHELL", keys: ["Tab"],                desc: "Event editor: next field" },
    ]

    // Section order; anything not listed goes at the end
    readonly property var catOrder: ["APPS", "WINDOWS", "WORKSPACES", "MOUSE", "MEDIA", "SYSTEM", "GESTURES", "QUICKSHELL"]

    property var hyprBinds: []
    property string query: ""
    property string error: ""

    function open() {
        const mon = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name)
        if (mon) screen = mon
        query = ""; input.text = ""
        loader.running = true          // re-read the config every time
        visible = true
        list.positionViewAtBeginning()
        input.forceActiveFocus()
    }
    function close() { visible = false; closedAt = Date.now() }
    property real closedAt: 0
    function toggle() {
        if (visible) close()
        else if (Date.now() - closedAt > 300) open()   // don't reopen on the same keypress that closed it
    }

    Process {
        id: loader
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/keybinds.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { win.hyprBinds = JSON.parse(text); win.error = "" }
                catch (e) { win.error = "COULD NOT READ KEYBINDS: " + e }
            }
        }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) win.error = text.trim().split("\n").pop() }
    }

    readonly property var rows: {
        const q = query.trim().toLowerCase()
        const all = hyprBinds.concat(manualBinds).filter(b =>
            q === "" || (b.desc + " " + b.keys.join(" ") + " " + b.cat).toLowerCase().includes(q))
        const rank = c => { const i = catOrder.indexOf(c); return i < 0 ? 99 : i }
        // stable sort by section, keeping config order inside each section
        return all.map((b, i) => ({ b: b, i: i }))
            .sort((x, y) => rank(x.b.cat) - rank(y.b.cat) || x.b.cat.localeCompare(y.b.cat) || x.i - y.i)
            .map(x => x.b)
            .reduce((out, b) => {          // a header row before each new section
                if (!out.length || out[out.length - 1].cat !== b.cat) out.push({ header: true, cat: b.cat })
                out.push(b)
                return out
            }, [])
    }
    readonly property int bindCount: rows.filter(r => !r.header).length

    // ---- window: a floating overlay, doesn't reserve space or move windows ----
    anchors { top: true; left: true }
    margins {
        left: Math.max(0, ((screen ? screen.width : 1920) - implicitWidth) / 2)
        top: Math.max(40, ((screen ? screen.height : 1080) - implicitHeight) / 2)
    }
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    implicitWidth: 760 + 2 * box.glowSize
    implicitHeight: Math.min(col.implicitHeight + 2 * box.borderWidth, (screen ? screen.height : 1080) * 0.8) + 2 * box.glowSize
    color: "transparent"
    WlrLayershell.namespace: "gooseos-keybinds"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        windows: [win]
        active: win.visible
        onCleared: win.close()
    }

    component Rule: Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.line }

    GradientFrame {
        id: box
        anchors.fill: parent
        anchors.margins: glowSize
        glowColor: Theme.ok
        glowSize: 12

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 2
            spacing: 0

            // title strip
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 10
                Layout.bottomMargin: 6
                TermText { text: "[ KEYBINDS // CHEAT SHEET ]"; label: true; color: Theme.accent; font.bold: true; Layout.fillWidth: true }
                TermText { text: Theme.pad2(win.bindCount) + " BINDS"; label: true }
            }
            Rule {}

            // filter line:  > query_
            Item {
                Layout.fillWidth: true
                implicitHeight: 40
                TermText {
                    id: prompt
                    anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                    text: ">"; color: Theme.ok; font.pixelSize: 17; font.bold: true
                }
                TextInput {
                    id: input
                    anchors { left: prompt.right; leftMargin: 10; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    color: Theme.accent
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.bg
                    font.family: Theme.font
                    font.pixelSize: 17
                    onTextChanged: { win.query = text; list.positionViewAtBeginning() }
                    cursorDelegate: Rectangle {
                        width: 10; color: Theme.accent; visible: input.activeFocus
                        SequentialAnimation on opacity {
                            loops: Animation.Infinite; running: win.visible
                            NumberAnimation { to: 1; duration: 0 } PauseAnimation { duration: 530 }
                            NumberAnimation { to: 0; duration: 0 } PauseAnimation { duration: 530 }
                        }
                    }
                    Keys.onEscapePressed: win.close()
                    Keys.onUpPressed: list.flick(0, 900)
                    Keys.onDownPressed: list.flick(0, -900)
                    TermText {
                        x: 14; anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: "filter by key or action"; color: Theme.dim; font.pixelSize: 17
                    }
                }
            }
            Rule {}

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                implicitHeight: contentHeight + 8
                topMargin: 4; bottomMargin: 4
                clip: true
                model: win.rows
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    width: list.width
                    height: modelData.header ? 30 : 28
                    color: modelData.header ? "transparent" : hover.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08) : "transparent"
                    HoverHandler { id: hover }

                    // section header:  // WINDOWS ------
                    RowLayout {
                        visible: row.modelData.header === true
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 8 }
                        spacing: 8
                        TermText {
                            text: "// " + row.modelData.cat
                            label: true; font.bold: true
                            color: row.modelData.cat === "QUICKSHELL" || row.modelData.cat === "CUSTOM" ? Theme.ok : Theme.accent
                        }
                        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.line }
                    }

                    // key chips
                    Row {
                        id: chips
                        visible: !row.modelData.header
                        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                        width: 230
                        spacing: 4
                        Repeater {
                            model: row.modelData.keys || []
                            Row {
                                required property string modelData
                                required property int index
                                spacing: 4
                                TermText { visible: parent.index > 0; text: "+"; color: Theme.dim; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                                Rectangle {
                                    implicitWidth: keyText.implicitWidth + 12
                                    implicitHeight: 20
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Theme.dim
                                    TermText { id: keyText; anchors.centerIn: parent; text: parent.parent.modelData; font.pixelSize: 13; font.bold: true }
                                }
                            }
                        }
                    }
                    TermText {
                        anchors { left: chips.right; leftMargin: 10; right: flagText.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        visible: !row.modelData.header
                        text: row.modelData.desc || ""
                        font.pixelSize: 14
                        elide: Text.ElideRight
                    }
                    TermText {
                        id: flagText
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: (row.modelData.flags || []).indexOf("locked") >= 0 ? "[LOCKED]" : ""
                        label: true
                        color: Theme.dim
                    }
                }

                TermText {
                    visible: win.bindCount === 0
                    anchors { left: parent.left; leftMargin: 14; top: parent.top; topMargin: 10 }
                    text: win.error !== "" ? "[!!] " + win.error : "[!!] NO MATCH"
                    color: Theme.warn
                    label: true
                }
            }
            Rule {}

            // footer
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 10
                Layout.topMargin: 6
                TermText { text: win.error !== "" ? "[!!] " + win.error : "SOURCE ~/.config/hypr/*.lua   [LOCKED] = WORKS ON LOCK SCREEN"; label: true; color: win.error !== "" ? Theme.warn : Theme.dim; elide: Text.ElideRight; Layout.fillWidth: true }
                TermText { text: "ESC CLOSE"; label: true }
            }
        }
    }
}
