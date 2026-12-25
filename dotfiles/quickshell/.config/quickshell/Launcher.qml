// [ LAUNCH // APPLICATIONS ] app launcher. Replaces wofi.
// Toggle: qs ipc call launcher toggle   (bound to mainMod + R in hyprland.lua)
// Keys: type to fuzzy-search, Up/Down select, Enter run, Esc close.
// Folders: Enter opens, Backspace (empty search) / Left / Esc goes back.
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: launcher
    visible: false

    property string query: ""
    property int selected: 0
    property string folder: ""          // "" = top level, else name of the open folder

    // ---- folders ----
    // Apps listed here are moved out of the main list into a folder row.
    // Use the .desktop file id (filename, with or without ".desktop").
    // Searching still finds every app, folder or not.
    readonly property var folders: ({
        "Utility": [
            "nm-connection-editor",
            "blueman-adapters",
            "blueman-manager",
            "thunar-bulk-rename",
            "thunar-settings",
            "nwg-displays",
            "org.pulseaudio.pavucontrol",
            "footclient",
            "foot-server",
            "gvim",
            "vim",
            "nvim",
            "nixos-manual",
        ],
    })
    readonly property int maxRows: 10

    function open() {
        // open on the monitor that has focus
        const mon = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name)
        if (mon) screen = mon
        query = ""; input.text = ""; selected = 0; folder = ""
        visible = true
        input.forceActiveFocus()
    }
    function close() { visible = false }
    function toggle() { visible ? close() : open() }
    function enterFolder(name) { folder = name; input.text = ""; selected = 0 }
    function leaveFolder() { folder = ""; input.text = ""; selected = 0 }

    // ---- data ----
    readonly property var allApps: DesktopEntries.applications.values
        .filter(e => !e.noDisplay)
        .slice().sort((a, b) => a.name.localeCompare(b.name))

    // Fuzzy match: every typed letter must appear in order in the name.
    // Higher score for runs of consecutive letters, word starts and an early first hit.
    function score(name, q) {
        const n = name.toLowerCase()
        let s = 0, pos = 0, run = 0, first = -1
        for (const c of q) {
            const i = n.indexOf(c, pos)
            if (i < 0) return -1
            if (first < 0) first = i
            run = (i === pos && pos > 0) ? run + 1 : 0
            s += 1 + run * 3 + ((i === 0 || " -_.".includes(n[i - 1])) ? 4 : 0)
            pos = i + 1
        }
        if (n.startsWith(q)) s += 20
        return s - first * 0.5 - n.length * 0.05
    }
    function entryId(e) { return (e.id || "").replace(/\.desktop$/, "") }
    function folderOf(e) {
        const id = entryId(e)
        for (const f in folders) if (folders[f].includes(id)) return f
        return ""
    }
    readonly property var results: {
        const q = query.trim().toLowerCase().replace(/\s+/g, "")
        if (q === "") {
            if (folder !== "")
                return [{ isBack: true, name: ".." }]
                    .concat(allApps.filter(e => folderOf(e) === folder))
            const dirs = Object.keys(folders).sort().map(f => ({
                isFolder: true, name: f,
                count: allApps.filter(e => folderOf(e) === f).length
            })).filter(d => d.count > 0)
            return dirs.concat(allApps.filter(e => folderOf(e) === ""))
        }
        return allApps.map(e => ({ e: e, s: score(e.name, q) }))
            .filter(x => x.s >= 0)
            .sort((a, b) => b.s - a.s)
            .map(x => x.e)
    }
    onResultsChanged: selected = 0

    // Category tag from the .desktop Categories list
    function tag(entry) {
        if (entry.isFolder) return "DIR " + Theme.pad2(entry.count)
        if (entry.isBack) return "BACK"
        const c = entry.categories || []
        const has = (...xs) => xs.some(x => c.includes(x))
        if (has("TerminalEmulator")) return "TERM"
        if (has("WebBrowser")) return "WEB"
        if (has("Chat", "InstantMessaging", "Email", "Telephony", "VideoConference", "IRCClient")) return "COMMS"
        if (has("Debugger", "Disassembler", "ReverseEngineering", "Security")) return "RE"
        if (has("Network", "RemoteAccess", "Monitor")) return "NET"
        if (has("FileManager", "FileTools", "Filesystem")) return "FILES"
        if (has("Development", "IDE", "TextEditor", "WebDevelopment")) return "DEV"
        if (has("System", "Settings", "Utility", "HardwareSettings")) return "SYS"
        return "APP"
    }
    function tagColor(t) {
        if (t === "RE") return Theme.warn
        if (t === "WEB" || t === "NET" || t === "COMMS") return Theme.ok
        return Theme.dim
    }

    function run(entry) {
        if (!entry) return
        if (entry.isFolder) return enterFolder(entry.name)
        if (entry.isBack) return leaveFolder()
        if (entry.runInTerminal)
            Quickshell.execDetached(["foot", "-e"].concat(entry.command))
        else
            entry.execute()
        close()
    }

    // ---- window: full-screen dim layer ----
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore     // cover the bar too
    color: Qt.rgba(0, 0, 0, 0.78)
    WlrLayershell.namespace: "gooseos-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // click on the dimmed background closes
    MouseArea { anchors.fill: parent; onClicked: launcher.close() }

    GradientFrame {
        id: box
        width: 680
        height: col.implicitHeight + 2 * borderWidth
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 150 }
        glowColor: Theme.ok
        glowSize: 12

        MouseArea { anchors.fill: parent }   // swallow clicks so they don't close

        ColumnLayout {
            id: col
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 2 }
            spacing: 0

            // title strip
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 10
                Layout.bottomMargin: 6
                TermText { text: "[ LAUNCH // APPLICATIONS" + (launcher.folder ? " // " + launcher.folder.toUpperCase() : "") + " ]"; label: true; color: Theme.accent; font.bold: true; Layout.fillWidth: true }
                TermText { text: Theme.pad2(launcher.results.length) + " ENTRIES"; label: true }
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.line }

            // search line:  > query_
            Item {
                Layout.fillWidth: true
                implicitHeight: 44
                TermText {
                    id: prompt
                    anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                    text: ">"
                    color: Theme.ok
                    font.pixelSize: 18
                    font.bold: true
                }
                TextInput {
                    id: input
                    anchors { left: prompt.right; leftMargin: 10; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    color: Theme.accent
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.bg
                    font.family: Theme.font
                    font.pixelSize: 18
                    onTextChanged: launcher.query = text
                    cursorDelegate: Rectangle {
                        width: 10
                        color: Theme.accent
                        visible: input.activeFocus
                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            running: launcher.visible
                            NumberAnimation { to: 1; duration: 0 }
                            PauseAnimation { duration: 530 }
                            NumberAnimation { to: 0; duration: 0 }
                            PauseAnimation { duration: 530 }
                        }
                    }
                    Keys.onEscapePressed: launcher.folder !== "" ? launcher.leaveFolder() : launcher.close()
                    Keys.onPressed: (ev) => {
                        if (launcher.folder !== "" && input.text === ""
                                && (ev.key === Qt.Key_Backspace || ev.key === Qt.Key_Left)) {
                            launcher.leaveFolder(); ev.accepted = true
                        } else if (launcher.folder === "" && input.text === "" && ev.key === Qt.Key_Right
                                && launcher.results[launcher.selected]?.isFolder) {
                            launcher.run(launcher.results[launcher.selected]); ev.accepted = true
                        }
                    }
                    Keys.onUpPressed: launcher.selected = Math.max(0, launcher.selected - 1)
                    Keys.onDownPressed: launcher.selected = Math.min(launcher.results.length - 1, launcher.selected + 1)
                    Keys.onReturnPressed: launcher.run(launcher.results[launcher.selected])
                    Keys.onEnterPressed: launcher.run(launcher.results[launcher.selected])
                    TermText {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: "type to search"
                        color: Theme.dim
                        font.pixelSize: 18
                    }
                }
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.line }

            // results
            ListView {
                id: list
                Layout.fillWidth: true
                Layout.topMargin: 4
                Layout.bottomMargin: 4
                implicitHeight: Math.max(1, Math.min(launcher.results.length, launcher.maxRows)) * 26
                clip: true
                model: launcher.results
                currentIndex: launcher.selected
                highlightMoveDuration: 0
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool sel: index === launcher.selected
                    readonly property string t: launcher.tag(modelData)
                    width: list.width
                    height: 26
                    color: sel ? Theme.accent : "transparent"

                    TermText {
                        anchors { left: parent.left; leftMargin: 12; right: tagText.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        text: (parent.sel ? "> " : "  ") + parent.modelData.name + (parent.modelData.isFolder ? "/" : "")
                        color: parent.sel ? Theme.bg : Theme.accent
                        font.pixelSize: 14
                        font.bold: parent.sel
                        elide: Text.ElideRight
                    }
                    TermText {
                        id: tagText
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: "[" + parent.t + "]"
                        label: true
                        color: parent.sel ? Theme.bg : launcher.tagColor(parent.t)
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: launcher.selected = parent.index
                        onClicked: launcher.run(parent.modelData)
                    }
                }

                TermText {
                    visible: launcher.results.length === 0
                    anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                    text: "[!!] NO MATCH"
                    color: Theme.warn
                    label: true
                }
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.line }

            // footer
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 10
                Layout.topMargin: 6
                TermText { text: "UP/DOWN SELECT   ENTER " + (launcher.results[launcher.selected]?.isFolder ? "OPEN" : "EXECUTE"); label: true; Layout.fillWidth: true }
                TermText { text: launcher.folder ? "ESC BACK" : "ESC ABORT"; label: true }
            }
        }
    }
}
