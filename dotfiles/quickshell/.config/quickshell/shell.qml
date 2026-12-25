// GooseOS Quickshell entry point. `qs` loads this file.
// Pieces: Theme.qml (colours), Bar.qml (one per monitor), AudioPanel.qml (dropdown),
// Launcher.qml (app launcher), WifiPicker.qml (Wi-Fi networks, opened from NetworkPanel).
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import QtQuick

ShellRoot {
    id: shell

    // Pipewire only fills in volume/mute for nodes that are tracked
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    // System stats, polled once and shared by every bar
    Scope {
        id: sysStats
        property int cpuUsage: 0
        property int memUsage: 0
        property int swapUsage: -1     // -1 = no swap configured
        property int diskUsage: 0      // root filesystem, percent used
        property real load1: 0
        property real load5: 0
        property real load15: 0
        property string uptimeText: "--"
        property real lastCpuIdle: 0
        property real lastCpuTotal: 0

        // CPU: compare idle vs total jiffies since the last poll
        Process {
            id: cpuProc
            command: ["head", "-1", "/proc/stat"]
            stdout: SplitParser {
                onRead: data => {
                    const p = data.trim().split(/\s+/).slice(1, 9).map(Number)
                    const idle = p[3] + p[4]
                    const total = p.reduce((a, b) => a + b, 0)
                    if (sysStats.lastCpuTotal > 0 && total > sysStats.lastCpuTotal)
                        sysStats.cpuUsage = Math.round(100 * (1 - (idle - sysStats.lastCpuIdle) / (total - sysStats.lastCpuTotal)))
                    sysStats.lastCpuIdle = idle
                    sysStats.lastCpuTotal = total
                }
            }
        }

        // MEM: (total - available) / total
        Process {
            id: memProc
            command: ["awk", "/^MemTotal/ {t=$2} /^MemAvailable/ {a=$2} END {printf \"%d\\n\", (t-a)*100/t}", "/proc/meminfo"]
            stdout: SplitParser { onRead: data => sysStats.memUsage = parseInt(data) }
        }

        // SWAP: (total - free) / total, or -1 if no swap is configured
        Process {
            id: swapProc
            command: ["awk", "/^SwapTotal/ {t=$2} /^SwapFree/ {f=$2} END {if (t>0) printf \"%d\\n\", (t-f)*100/t; else print -1}", "/proc/meminfo"]
            stdout: SplitParser { onRead: data => sysStats.swapUsage = parseInt(data) }
        }

        // DISK: percent used on the root filesystem
        Process {
            id: diskProc
            command: ["sh", "-c", "df -P / | tail -1"]
            stdout: SplitParser {
                onRead: data => {
                    const pct = data.trim().split(/\s+/)[4]
                    if (pct) sysStats.diskUsage = parseInt(pct)
                }
            }
        }

        // LOAD AVERAGE
        Process {
            id: loadProc
            command: ["cat", "/proc/loadavg"]
            stdout: SplitParser {
                onRead: data => {
                    const p = data.trim().split(/\s+/)
                    sysStats.load1 = parseFloat(p[0])
                    sysStats.load5 = parseFloat(p[1])
                    sysStats.load15 = parseFloat(p[2])
                }
            }
        }

        // UPTIME
        Process {
            id: uptimeProc
            command: ["cat", "/proc/uptime"]
            stdout: SplitParser {
                onRead: data => {
                    let s = Math.floor(parseFloat(data.trim().split(/\s+/)[0]))
                    const d = Math.floor(s / 86400); s -= d * 86400
                    const h = Math.floor(s / 3600); s -= h * 3600
                    const m = Math.floor(s / 60)
                    sysStats.uptimeText = (d > 0 ? d + "d " : "") + h + "h " + m + "m"
                }
            }
        }

        Timer {
            interval: 2000
            running: true
            repeat: true
            triggeredOnStart: true
            onTriggered: {
                cpuProc.running = true; memProc.running = true
                swapProc.running = true; diskProc.running = true
                loadProc.running = true; uptimeProc.running = true
            }
        }
    }

    // Network / VPN status, polled once and shared by every bar (net-status.sh)
    Scope {
        id: netStats
        property bool linkUp: false
        property string linkIface: "--"
        property string linkIp: "--"
        property bool vpnUp: false
        property string vpnIface: "--"
        property string vpnIp: "--"
        property bool wifiUp: false
        property string wifiSsid: "--"
        property int wifiSignal: 0
        property var vpnConnections: []   // [{ name, active }], from vpn-list.sh
        property var _vpnBuf: []

        function vpnToggle(name, active) {
            Quickshell.execDetached(["nmcli", "connection", active ? "down" : "up", name])
        }

        Process {
            id: vpnListProc
            // vpn-split.sh first: new VPN profiles default to split tunnel
            command: ["sh", "-c", "~/.config/quickshell/vpn-split.sh; ~/.config/quickshell/vpn-list.sh"]
            stdout: SplitParser {
                onRead: line => {
                    const t = line.indexOf("\t")
                    if (t < 0) return
                    netStats._vpnBuf.push({ active: line.slice(0, t) === "1", name: line.slice(t + 1) })
                }
            }
            onExited: {
                netStats.vpnConnections = netStats._vpnBuf
                netStats._vpnBuf = []
            }
        }

        Process {
            id: netProc
            command: ["sh", "-c", "~/.config/quickshell/net-status.sh"]
            stdout: SplitParser {
                onRead: line => {
                    const i = line.indexOf("=")
                    if (i < 0) return
                    const key = line.slice(0, i)
                    const val = line.slice(i + 1).trim()
                    switch (key) {
                        case "LINK_UP":    netStats.linkUp    = val === "1"; break
                        case "LINK_IFACE": netStats.linkIface = val; break
                        case "LINK_IP":    netStats.linkIp    = val; break
                        case "VPN_UP":     netStats.vpnUp     = val === "1"; break
                        case "VPN_IFACE":  netStats.vpnIface  = val; break
                        case "VPN_IP":     netStats.vpnIp     = val; break
                        case "WIFI_UP":    netStats.wifiUp    = val === "1"; break
                        case "WIFI_SSID":  netStats.wifiSsid  = line.slice(i + 1); break   // untrimmed: SSIDs can have spaces
                        case "WIFI_SIGNAL": netStats.wifiSignal = parseInt(val) || 0; break
                    }
                }
            }
        }

        Timer {
            interval: 3000
            running: true
            repeat: true
            triggeredOnStart: true
            onTriggered: { netProc.running = true; netStats._vpnBuf = []; vpnListProc.running = true }
        }
    }

    // ---- VM ONLY: wallpaper fallback (hyprpaper crashes in VMware) ----
    // Turns itself on only when the machine reports VMware as its vendor.
    Wallpaper { id: vmWallpaper }
    Process {
        running: true
        command: ["cat", "/sys/class/dmi/id/sys_vendor"]
        stdout: SplitParser { onRead: data => vmWallpaper.enabled = data.indexOf("VMware") >= 0 }
    }
    // ---- end VM ONLY ----

    // Audio dropdown: one shared panel for all bars
    AudioPanel { id: audioPanel }

    // Toggle from outside: qs ipc call audio toggle
    IpcHandler {
        target: "audio"
        function toggle(): void { audioPanel.toggle() }
    }

    // System resources dropdown: one shared panel for all bars
    SystemPanel { id: systemPanel; stats: sysStats }
    IpcHandler {
        target: "system"
        function toggle(): void { systemPanel.toggle() }
    }

    // Network / VPN dropdown: one shared panel for all bars
    NetworkPanel { id: networkPanel; net: netStats; wifi: wifiPicker }
    IpcHandler {
        target: "network"
        function toggle(): void { networkPanel.toggle() }
    }

    // Wi-Fi network picker: floating window, opened from the NET panel's [ WI-FI ] button
    //   qs ipc call wifi toggle   ->  on the focused monitor
    WifiPicker { id: wifiPicker }
    IpcHandler {
        target: "wifi"
        function toggle(): void {
            wifiPicker.toggle(Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0])
        }
    }

    // Calendar dropdown: one shared panel for all bars (opened from the clock)
    EventStore { id: eventStore }
    ReminderPopup { id: reminderPopup; store: eventStore }
    EventEditor { id: eventEditor; store: eventStore }
    CalendarPanel { id: calendarPanel; store: eventStore; editor: eventEditor }
    IpcHandler {
        target: "calendar"
        function toggle(): void { calendarPanel.toggle() }
        // qs ipc call calendar newEvent  ->  editor for today, on the focused monitor
        function newEvent(): void {
            const mon = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            const d = new Date()
            eventEditor.openNew(mon, eventStore.key(d.getFullYear(), d.getMonth(), d.getDate()), "TODAY")
        }
    }

    // Notepad dropdown: one shared panel for all bars
    NotesPanel { id: notesPanel }
    IpcHandler {
        target: "notes"
        function toggle(): void { notesPanel.toggle() }
    }

    // Discord mic: shared by all bars (MIC button). Keybind-friendly:
    //   qs ipc call discord toggleMute   /   qs ipc call discord toggleDeaf
    DiscordMic { id: discordMic }
    IpcHandler {
        target: "discord"
        function toggleMute(): void { discordMic.toggleMute() }
        function toggleDeaf(): void { discordMic.toggleDeaf() }
    }

    // App launcher: qs ipc call launcher toggle
    Launcher { id: launcherWin }
    IpcHandler {
        target: "launcher"
        function toggle(): void { launcherWin.toggle() }
    }

    // Keybind cheat sheet: qs ipc call keybinds toggle
    Keybinds { id: keybindsWin }
    IpcHandler {
        target: "keybinds"
        function toggle(): void { keybindsWin.toggle() }
    }

    // One bar per monitor
    Variants {
        model: Quickshell.screens
        Bar { stats: sysStats; net: netStats; audio: audioPanel; system: systemPanel; network: networkPanel; calendar: calendarPanel; notes: notesPanel; discord: discordMic }
    }
}
