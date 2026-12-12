// GooseOS Quickshell entry point. `qs` loads this file.
// Pieces: Theme.qml (colours), Bar.qml (one per monitor), AudioPanel.qml (dropdown),
// Launcher.qml (app launcher).
import Quickshell
import Quickshell.Io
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

        Timer {
            interval: 2000
            running: true
            repeat: true
            triggeredOnStart: true
            onTriggered: { cpuProc.running = true; memProc.running = true }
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

    // App launcher: qs ipc call launcher toggle
    Launcher { id: launcherWin }
    IpcHandler {
        target: "launcher"
        function toggle(): void { launcherWin.toggle() }
    }

    // One bar per monitor
    Variants {
        model: Quickshell.screens
        Bar { stats: sysStats; audio: audioPanel }
    }
}
