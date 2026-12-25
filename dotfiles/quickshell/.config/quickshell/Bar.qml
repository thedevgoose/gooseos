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
    required property var stats        // shared CPU/MEM/SWAP/DISK numbers from shell.qml
    required property var net          // shared link/VPN status from shell.qml
    property var audio: null            // shared AudioPanel (may be null)
    property var system: null           // shared SystemPanel (may be null)
    property var network: null          // shared NetworkPanel (may be null)
    property var calendar: null         // shared CalendarPanel (may be null)
    property var notes: null            // shared NotesPanel (may be null)
    property var discord: null          // shared DiscordMic (may be null)
    screen: modelData

    anchors { top: true; left: true; right: true }
    implicitHeight: 32
    color: Theme.panel

    // the Hyprland monitor this bar sits on, so each bar shows its own workspace
    readonly property var hyprMon: Hyprland.monitorFor(screen)

    // Open `panel` (a dropdown PanelWindow) centred under `button`, clamped on-screen.
    function openUnder(panel, button) {
        if (!panel) return
        panel.screen = bar.screen
        panel.anchorX = button.mapToItem(bar.contentItem, button.width / 2, 0).x
        panel.toggle()
    }

    // 1px line under the bar
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 1
        color: Theme.line
    }

    // ---- Left: workspace chips 01..05, then the task strip (TaskList.qml) ----
    Row {
        id: leftRow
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

        TermText {
            text: "|"; color: Theme.line
            leftPadding: 6; rightPadding: 6
            height: 20
            visible: tasks.visible
        }
        TaskList {
            id: tasks
            hyprMon: bar.hyprMon
            // stop short of the centred callsign
            maxWidth: Math.max(0, callsign.x - leftRow.x - 5 * 32 - 40)
        }
    }

    // ---- Centre: callsign, centred on the screen ----
    // ...unless the right-hand stats would overlap it; then it slides left to keep a gap.
    TermText {
        id: callsign
        anchors.verticalCenter: parent.verticalCenter
        x: Math.min((bar.width - width) / 2, rightRow.x - width - 24)
        text: "FLOCK COMMAND"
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
        TermText {
            text: parent.value
            color: parent.valueColor
            anchors.verticalCenter: parent.verticalCenter
            visible: parent.value.length > 0
        }
    }

    RowLayout {
        id: rightRow
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 8

        Stat {
            id: noteBtn
            name: "NOTE"
            value: ""
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: bar.openUnder(bar.notes, noteBtn) }
        }
        Divider {}

        Stat {
            id: sysBtn
            name: "SYS"
            value: ""
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: bar.openUnder(bar.system, sysBtn) }
        }
        Divider {}

        Stat {
            id: netBtn
            name: "NET"
            value: bar.net.vpnUp ? "VPN" : (bar.net.linkUp ? "LINK" : "DOWN")
            valueColor: bar.net.vpnUp ? Theme.ok : (bar.net.linkUp ? Theme.accent : Theme.warn)
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: bar.openUnder(bar.network, netBtn) }
        }
        Divider {}

        // Discord mic: left-click mute, right-click deafen. TX = you're talking.
        Stat {
            readonly property var d: bar.discord
            readonly property bool ready: d?.status === "ready"
            name: "MIC"
            value: !d ? "--"
                 : ready ? (d.deaf ? "DEAF" : d.mute ? "MUTED" : d.speaking ? "TX" : "LIVE")
                 : ({ setup: "SETUP", auth: "AUTH?", error: "ERR" })[d.status] ?? "OFF"
            valueColor: !ready ? (d?.status === "error" ? Theme.warn : Theme.dim)
                      : (d.deaf || d.mute) ? Theme.warn
                      : d.speaking ? Theme.accent : Theme.ok
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { acceptedButtons: Qt.LeftButton; onTapped: bar.discord?.toggleMute() }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: bar.discord?.toggleDeaf() }
        }
        Divider {}

        Stat {
            id: volBtn
            readonly property var a: Pipewire.defaultAudioSink?.audio
            name: "VOL"
            value: !a ? "--" : (a.muted ? "MUTED" : Math.round(a.volume * 100) + "%")
            valueColor: a?.muted ? Theme.warn : Theme.ok
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: bar.openUnder(bar.audio, volBtn) }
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
                const hh24 = z ? d.getUTCHours() : d.getHours()
                const mm = z ? d.getUTCMinutes() : d.getMinutes()
                const day = z ? d.getUTCDay() : d.getDay()
                const date = z ? d.getUTCDate() : d.getDate()
                const mon = z ? d.getUTCMonth() : d.getMonth()
                // const clockText = Theme.pad2(hh24) + ":" + Theme.pad2(mm) + (z ? "Z" : "")
                const hh12 = hh24 % 12 === 0 ? 12 : hh24 % 12
                const ampm = hh24 < 12 ? "AM" : "PM"
                const clockText = z ? Theme.pad2(hh24) + ":" + Theme.pad2(mm) + "Z" : hh12 + ":" + Theme.pad2(mm) + " " + ampm
                text = clockText + "  "
                     + days[day] + " " + Theme.pad2(date) + " " + mons[mon]
            }
            Component.onCompleted: refresh()
            Timer { interval: 1000; running: true; repeat: true; onTriggered: clock.refresh() }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: bar.openUnder(bar.calendar, clock) }
        }
    }
}
