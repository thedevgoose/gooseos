// One top bar. shell.qml creates one per monitor.
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: bar
    required property var modelData
    required property var stats        // shared CPU/MEM numbers from shell.qml
    property var audio: null            // shared AudioPanel (may be null)
    screen: modelData

    anchors { top: true; left: true; right: true }
    implicitHeight: 32
    color: Theme.panel

    // the Hyprland monitor this bar sits on, so each bar shows its own workspace
    readonly property var hyprMon: Hyprland.monitorFor(screen)

    // 1px line under the bar
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 1
        color: Theme.line
    }

    // ---- Left: workspace chips 01..05 ----
    Row {
        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
        spacing: 4
        Repeater {
            model: 5
            Rectangle {
                required property int index
                readonly property int wsId: index + 1
                readonly property bool active: bar.hyprMon?.activeWorkspace?.id === wsId
                readonly property bool used: Hyprland.workspaces.values.some(w => w.id === wsId)
                width: 28; height: 20
                color: active ? Theme.accent : "transparent"
                border.width: active ? 0 : 1
                border.color: used ? Theme.dim : Theme.line
                TermText {
                    anchors.centerIn: parent
                    text: Theme.pad2(parent.wsId)
                    font.bold: true
                    color: parent.active ? Theme.bg : (parent.used ? Theme.dim : Theme.line)
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    // Lua dispatch, same as the ALT+number binds in hyprland.lua
                    onClicked: Quickshell.execDetached(["hyprctl", "dispatch",
                        "hl.dsp.focus({ workspace = " + parent.wsId + " })"])
                }
            }
        }
    }

    // ---- Centre: callsign, centred on the screen ----
    TermText {
        anchors.centerIn: parent
        text: "GOOSE-01 // FLOCK COMMAND"
        font.bold: true
        font.letterSpacing: Theme.body * 0.22
    }

    // ---- Right: stats ----
    component Divider: TermText { text: "|"; color: Theme.line }
    component Stat: Row {
        property string name
        property string value
        property color valueColor: Theme.ok
        spacing: 6
        TermText { text: parent.name; label: true; anchors.verticalCenter: parent.verticalCenter }
        TermText { text: parent.value; color: parent.valueColor; anchors.verticalCenter: parent.verticalCenter }
    }

    RowLayout {
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 10

        Stat { name: "CPU"; value: bar.stats.cpuUsage + "%" }
        Divider {}
        Stat { name: "MEM"; value: bar.stats.memUsage + "%" }
        Divider {}

        Stat {
            id: vol
            readonly property var a: Pipewire.defaultAudioSink?.audio
            name: "VOL"
            value: !a ? "--" : (a.muted ? "MUTED" : Math.round(a.volume * 100) + "%")
            valueColor: a?.muted ? Theme.warn : Theme.ok
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler {
                onTapped: if (bar.audio) { bar.audio.screen = bar.screen; bar.audio.toggle() }
            }
        }
        Divider {}

        Stat {
            readonly property var dev: UPower.devices.values.find(d => d.isLaptopBattery) ?? null
            readonly property bool charging: !UPower.onBattery
            readonly property int pct: dev ? Math.round(dev.percentage * 100) : -1
            name: "BAT"
            value: pct < 0 ? "--" : pct + "%" + (charging ? " +" : "")
            valueColor: pct >= 0 && pct <= 20 && !charging ? Theme.warn : Theme.ok
        }
        Divider {}

        TermText {
            id: clock
            font.bold: true
            function refresh() {
                const d = new Date()
                const days = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
                const mons = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
                const z = Theme.zulu
                const hh = z ? d.getUTCHours() : d.getHours()
                const mm = z ? d.getUTCMinutes() : d.getMinutes()
                const day = z ? d.getUTCDay() : d.getDay()
                const date = z ? d.getUTCDate() : d.getDate()
                const mon = z ? d.getUTCMonth() : d.getMonth()
                text = Theme.pad2(hh) + ":" + Theme.pad2(mm) + (z ? "Z" : "") + "  "
                     + days[day] + " " + Theme.pad2(date) + " " + mons[mon]
            }
            Component.onCompleted: refresh()
            Timer { interval: 1000; running: true; repeat: true; onTriggered: clock.refresh() }
        }
    }
}
