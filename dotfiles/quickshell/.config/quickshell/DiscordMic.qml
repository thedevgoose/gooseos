// Discord mic state + controls, shared by every bar. One instance lives in shell.qml.
// Runs discord-mic.py, which talks to the Discord app over its local RPC socket
// (real Discord mute/deafen). First-time setup: python3 ~/.config/quickshell/discord-mic.py setup
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: dm
    property string status: "off"      // setup | off | auth | error | ready
    property bool mute: false
    property bool deaf: false
    property bool speaking: false
    property string channel: ""        // voice channel name, "" when not in a call
    property string error: ""

    function send(cmd) { if (proc.running) proc.write(cmd + "\n") }
    function toggleMute() { send("toggle-mute") }
    function toggleDeaf() { send("toggle-deaf") }

    Process {
        id: proc
        running: true
        stdinEnabled: true
        command: ["sh", "-c", "exec python3 -u ~/.config/quickshell/discord-mic.py"]
        stdout: SplitParser {
            onRead: line => {
                let m
                try { m = JSON.parse(line) } catch (e) { return }
                dm.status = m.status ?? "off"
                dm.error = m.error ?? ""
                if (m.status === "ready") {
                    dm.mute = m.mute; dm.deaf = m.deaf
                    dm.speaking = m.speaking; dm.channel = m.channel
                } else {
                    dm.speaking = false; dm.channel = ""
                }
            }
        }
        onExited: { dm.status = "off"; restart.start() }
    }
    // if the helper ever dies, bring it back
    Timer { id: restart; interval: 3000; onTriggered: proc.running = true }
}
