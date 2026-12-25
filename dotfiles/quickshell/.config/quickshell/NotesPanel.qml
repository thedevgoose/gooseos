// [ NOTEPAD ] dropdown. One shared instance lives in shell.qml.
// The bar's NOTE button sets `screen` then calls toggle().
// A single free-text scratchpad. Text is saved to ~/.local/share/gooseos/notes.txt
// half a second after you stop typing (and again on close), and stays until you delete it.
// Esc or clicking anywhere else closes it (HyprlandFocusGrab).
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

PanelWindow {
    id: panel
    visible: false
    property real anchorX: 0            // screen-x of the button that opened this, set by Bar.openUnder()

    readonly property int pad: frame.glowSize       // room for the glow

    // Same close/reopen guard as the other dropdowns.
    property real closedAt: 0
    function close() {
        if (!visible) return
        save()
        visible = false
        closedAt = Date.now()
    }
    function toggle() {
        if (visible) close()
        else if (Date.now() - closedAt > 300) visible = true
    }
    onVisibleChanged: if (visible) { editor.forceActiveFocus(); editor.cursorPosition = editor.length }

    // ---- storage ----
    property bool loaded: false     // never write before the file has been read
    property bool dirty: false
    function save() {
        if (!loaded || !dirty) return
        saveTimer.stop()
        file.setText(editor.text)
        dirty = false
    }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/share/gooseos/notes.txt"
        onLoaded: { editor.text = text(); panel.loaded = true }
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) panel.loaded = true }
    }
    Timer { id: saveTimer; interval: 500; onTriggered: panel.save() }

    anchors { top: true; left: true }
    margins {
        top: 36    // bar height (32) + its 1px bottom line + a little breathing room
        left: Math.max(4, Math.min(anchorX - implicitWidth / 2, (screen ? screen.width : 1920) - implicitWidth - 4))
    }
    exclusionMode: ExclusionMode.Normal   // sit below the bar, don't reserve space
    exclusiveZone: 0
    implicitWidth: 440 + 2 * pad
    implicitHeight: body.implicitHeight + 24 + 2 * frame.borderWidth + 2 * pad
    color: "transparent"
    WlrLayershell.namespace: "gooseos-notes"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        windows: [panel]
        active: panel.visible
        onCleared: panel.close()
    }

    component Rule: Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.line }

    GradientFrame {
        id: frame
        anchors.fill: parent
        anchors.margins: panel.pad
        gradient: false
        borderWidth: 1
        borderColor: Theme.accent
        glowColor: Theme.accent

        ColumnLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                TermText { text: "[ NOTEPAD ]"; label: true; color: Theme.accent; font.bold: true; Layout.fillWidth: true }
                TermText { text: "ESC TO CLOSE"; label: true }
            }
            Rule {}

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 360
                color: "transparent"
                border.width: 1
                border.color: editor.activeFocus ? Theme.dim : Theme.line

                ScrollView {
                    id: scroller
                    anchors { fill: parent; margins: 1 }
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                    TextArea {
                        id: editor
                        background: null
                        padding: 8
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        persistentSelection: true
                        color: Theme.accent
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.bg
                        placeholderText: "Paste anything here. It stays until you delete it."
                        placeholderTextColor: Theme.line
                        font.family: Theme.font
                        font.pixelSize: Theme.body
                        Keys.onEscapePressed: panel.close()
                        onTextChanged: if (panel.loaded) { panel.dirty = true; saveTimer.restart() }
                    }
                }
            }
            Rule {}

            RowLayout {
                Layout.fillWidth: true
                TermText {
                    text: editor.length + " CHARS  " + (editor.text.length ? editor.text.split("\n").length : 0) + " LINES"
                    label: true
                    Layout.fillWidth: true
                }
                TermText {
                    text: panel.dirty ? "SAVING" : "SAVED"
                    label: true; font.bold: true
                    color: panel.dirty ? Theme.dim : Theme.ok
                }
            }
            Item { implicitHeight: 2 }
        }
    }
}
