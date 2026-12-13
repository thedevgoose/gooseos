// GooseOS "Flock Command" design tokens (see ~/gooseos/DESIGN.md).
// Every other QML file reads colours and fonts from here, e.g. Theme.accent.
pragma Singleton
import Quickshell
import QtQuick

Singleton {
    // ---- Swap the accent here (one place) ----
    // amber "#ffb000" | green "#33ff77" | teal "#2ee6c5" | orange "#ff8a1f"
    readonly property color accent: "#ffb000"

    readonly property color bg:    "#05080a"
    readonly property color panel: "#070d0d"
    // dim and line are worked out from the accent, so they follow a swap
    readonly property color dim:   Qt.tint(bg, Qt.rgba(accent.r, accent.g, accent.b, 0.68))
    readonly property color line:  Qt.tint(bg, Qt.rgba(accent.r, accent.g, accent.b, 0.30))
    readonly property color glow:  Qt.rgba(accent.r, accent.g, accent.b, 0.40)
    readonly property color ok:    "#2ee6c5"
    readonly property color warn:  "#ff4fa3"

    // gradient stops (135deg: orange top-left -> teal bottom-right)
    readonly property color gradA: "#ff8a1f"
    readonly property color gradB: "#ff4fa3"
    readonly property color gradC: "#2ee6c5"

    readonly property string font: "3270 Nerd Font Mono"
    readonly property int body:  15
    readonly property int label: 13
    readonly property real labelSpacing: 1.3   // ~0.1em at 13px

    // Clock: the design uses Zulu (UTC) time, "22:52Z". Set false for local time.
    // readonly property bool zulu: true
    readonly property bool zulu: false

    function pad2(n) { return n < 10 ? "0" + n : "" + n }
}
