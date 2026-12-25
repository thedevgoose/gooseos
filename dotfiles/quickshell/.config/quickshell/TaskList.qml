// Task strip: one icon per open window, next to the workspace chips in Bar.qml.
//   focused window   -> accent underline; click minimizes it
//   other window     -> click focuses it (switches workspace if needed)
//   minimized window -> dimmed; click brings it back to this monitor's workspace
// "Minimized" = parked on the hidden special:minimized workspace (see hyprland.lua, SUPER+H).
import Quickshell
import Quickshell.Hyprland
import QtQuick

Item {
    id: root
    required property var hyprMon     // the bar's Hyprland monitor (restore target)
    property real maxWidth: 400       // clip instead of running into the centre text

    readonly property string minimizedWs: "special:minimized"

    implicitHeight: 20
    implicitWidth: Math.min(strip.implicitWidth, maxWidth)
    width: implicitWidth
    height: implicitHeight
    clip: true
    visible: strip.implicitWidth > 0

    // Run Lua dispatchers in one hyprctl call
    function hl(lua) { Quickshell.execDetached(["hyprctl", "eval", lua]) }

    Row {
        id: strip
        spacing: 4
        Repeater {
            model: Hyprland.toplevels.values.filter(t => t.workspace)
            Rectangle {
                id: task
                required property var modelData
                readonly property var t: modelData
                readonly property string sel: "address:0x" + t.address
                readonly property bool minimized: t.workspace?.name === root.minimizedWs
                readonly property bool focused: t.activated && !minimized
                readonly property string appId: t.wayland?.appId || t.lastIpcObject?.class || ""
                readonly property var entry: appId ? DesktopEntries.heuristicLookup(appId) : null
                readonly property string iconSrc: entry?.icon ? Quickshell.iconPath(entry.icon, true) : ""

                width: 26; height: 20
                color: hover.hovered ? Theme.line : "transparent"
                opacity: minimized ? 0.35 : 1

                Image {
                    anchors.centerIn: parent
                    width: 16; height: 16
                    sourceSize: Qt.size(32, 32)
                    source: task.iconSrc
                    visible: task.iconSrc !== ""
                    smooth: true
                }
                // No icon found: show the first letters of the app id instead
                TermText {
                    anchors.centerIn: parent
                    visible: task.iconSrc === ""
                    text: (task.appId || "?").replace(/^.*\./, "").slice(0, 2).toUpperCase()
                    font.pixelSize: Theme.label
                    font.bold: true
                    color: task.focused ? Theme.accent : Theme.dim
                }
                // focused-window underline
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 2
                    color: Theme.accent
                    visible: task.focused
                }

                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        const w = "'" + task.sel + "'"
                        if (task.minimized) {
                            const ws = root.hyprMon?.activeWorkspace?.id ?? "e+0"
                            root.hl("hl.dispatch(hl.dsp.window.move({ workspace = " + ws + ", window = " + w + ", follow = false }));"
                                  + "hl.dispatch(hl.dsp.focus({ window = " + w + " }))")
                        } else if (task.focused) {
                            root.hl("hl.dispatch(hl.dsp.window.move({ workspace = '" + root.minimizedWs + "', window = " + w + ", follow = false }))")
                        } else {
                            root.hl("hl.dispatch(hl.dsp.focus({ window = " + w + " }))")
                        }
                    }
                }
            }
        }
    }
}
