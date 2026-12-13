// [ SYSTEM // RESOURCES ] dropdown. One shared instance lives in shell.qml.
// The bar's SYS button sets `screen` then calls toggle().
// Esc or clicking anywhere else closes it (HyprlandFocusGrab).
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: panel
    visible: false
    required property var stats        // shared sysStats from shell.qml
    property real anchorX: 0           // screen-x of the button that opened this, set by Bar.openUnder()

    readonly property int pad: frame.glowSize       // room for the glow

    // The click that closes the panel via the focus grab can also land on the
    // SYS button; ignore a toggle right after a close so it doesn't reopen.
    property real closedAt: 0
    function close() { if (visible) { visible = false; closedAt = Date.now() } }
    function toggle() {
        if (visible) close()
        else if (Date.now() - closedAt > 300) visible = true
    }

    anchors { top: true; left: true }
    margins {
        top: 36    // bar height (32) + its 1px bottom line + a little breathing room
        left: Math.max(4, Math.min(anchorX - implicitWidth / 2, (screen ? screen.width : 1920) - implicitWidth - 4))
    }
    exclusionMode: ExclusionMode.Normal   // sit below the bar, don't reserve space
    exclusiveZone: 0
    implicitWidth: 340 + 2 * pad
    implicitHeight: body.implicitHeight + 24 + 2 * frame.borderWidth + 2 * pad
    color: "transparent"
    WlrLayershell.namespace: "gooseos-system"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        windows: [panel]
        active: panel.visible
        onCleared: panel.close()
    }

    // small reusable bits (same shapes as AudioPanel.qml)
    component SectionHead: RowLayout {
        property string title
        property alias value: rightText.text
        property alias valueColor: rightText.color
        Layout.fillWidth: true
        TermText { text: parent.title; label: true; Layout.fillWidth: true }
        TermText { id: rightText; font.bold: true }
    }
    component Rule: Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.line }
    component MeterRow: ColumnLayout {
        property string title
        property int pct: -1          // -1 = unavailable ("--")
        readonly property color tint: pct >= 85 ? Theme.warn : Theme.accent
        Layout.fillWidth: true
        spacing: 2
        SectionHead {
            title: parent.title
            value: parent.pct < 0 ? "--" : parent.pct + "%"
            valueColor: parent.tint
        }
        SegBar {
            Layout.fillWidth: true
            interactive: false
            value: parent.pct < 0 ? 0 : parent.pct / 100
            fill: parent.tint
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
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: panel.close()

            ColumnLayout {
                id: body
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                spacing: 8

                // header
                RowLayout {
                    Layout.fillWidth: true
                    TermText { text: "[ SYSTEM // RESOURCES ]"; label: true; color: Theme.accent; font.bold: true; Layout.fillWidth: true }
                    TermText { text: "ESC TO CLOSE"; label: true }
                }
                Rule {}

                MeterRow { title: "CPU"; pct: panel.stats.cpuUsage }
                MeterRow { title: "MEM"; pct: panel.stats.memUsage }
                MeterRow { title: "SWAP"; pct: panel.stats.swapUsage }
                MeterRow { title: "DISK /"; pct: panel.stats.diskUsage }
                Rule {}

                SectionHead {
                    title: "LOAD AVG (1/5/15)"
                    value: panel.stats.load1.toFixed(2) + "  " + panel.stats.load5.toFixed(2) + "  " + panel.stats.load15.toFixed(2)
                    valueColor: Theme.ok
                }
                SectionHead { title: "UPTIME"; value: panel.stats.uptimeText; valueColor: Theme.ok }
                Item { implicitHeight: 2 }
            }
        }
    }
}
