// [ WI-FI // NETWORKS ] floating window, centred on the screen.
// One shared instance lives in shell.qml; NetworkPanel's [ WI-FI ] button calls open(screen).
// Also: qs ipc call wifi toggle
// An SSID broadcast by several radios (dual-band router, mesh nodes, or a same-named
// neighbour) gets one row per radio, tagged with band + channel; CONNECT on such a row
// tries only that radio. Click a network to expand it, then CONNECT / DISCONNECT / FORGET. Secured networks
// with no saved profile ask for a password inline (Enter connects). Esc or clicking
// elsewhere closes; a connect that's still running finishes and reports via notify-send.
// Data: wifi-list.sh (scan + saved profiles), wifi-connect.sh (connect / forget).
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: win
    visible: false

    property bool radioOn: true
    property string activeUuid: ""
    property var networks: []           // [{ key, ssid, bssid, freq, chan, multi, signal, security, saved, inUse }], sorted
    property var _buf: []

    property string selected: ""        // key of the expanded row (ssid, or ssid|bssid for multi-radio SSIDs)
    property string pwFor: ""           // SSID that must show a password box even if saved (wrong/changed password)
    property string pwText: ""          // kept here so a list refresh doesn't wipe what you've typed
    property bool showPw: false
    property string busySsid: ""        // SSID being connected right now
    property string busyKey: ""         // row key being connected right now
    property string status: ""
    property bool statusBad: false
    readonly property bool busy: actProc.running
    readonly property bool scanning: listProc.running && listProc.rescan

    function open(scr) {
        if (scr) screen = scr
        selected = ""; pwFor = ""; status = ""; statusBad = false
        visible = true
        refresh(true)
        keys.forceActiveFocus()
    }
    function close() { visible = false; selected = "" }
    function toggle(scr) { if (visible) close(); else open(scr) }

    onSelectedChanged: { pwText = ""; showPw = false }

    function isEnterprise(n) { return n.security.indexOf("802.1X") >= 0 }
    function needsPassword(n) {
        return !isEnterprise(n) && n.security !== "" && (!n.saved || pwFor === n.ssid)
    }

    // ---- list / scan ----
    property bool _pendingRefresh: false
    function refresh(rescan) {
        if (listProc.running) { _pendingRefresh = true; return }
        listProc.rescan = !!rescan
        _buf = []
        listProc.running = true
    }
    Process {
        id: listProc
        property bool rescan: false
        command: ["sh", "-c", "exec ~/.config/quickshell/wifi-list.sh " + (rescan ? "rescan" : "")]
        stdout: SplitParser {
            onRead: line => {
                const f = line.split("\t")
                if (f[0] === "RADIO") win.radioOn = f[1] !== "off"
                else if (f[0] === "ACTIVE") win.activeUuid = f[1] || ""
                else if (f[0] === "AP" && f.length >= 9)
                    win._buf.push({ inUse: f[1] === "1", saved: f[2] === "1", signal: parseInt(f[3]) || 0,
                                    security: f[4] === "--" ? "" : f[4], bssid: f[5],
                                    freq: parseInt(f[6]) || 0, chan: f[7], ssid: f.slice(8).join("\t") })
            }
        }
        onExited: {
            // group radios by SSID; a group with several radios becomes one row per radio,
            // kept together, connected one first, then strongest
            const by = {}
            for (const a of win._buf) (by[a.ssid] = by[a.ssid] || []).push(a)
            const order = (x, y) => (y.inUse - x.inUse) || (y.signal - x.signal)
            const groups = Object.values(by).map(g => g.sort(order)).sort((x, y) => order(x[0], y[0]))
            const rows = []
            for (const g of groups) {
                const multi = g.length > 1
                for (const a of g) {
                    a.multi = multi
                    a.key = multi ? a.ssid + "|" + a.bssid : a.ssid
                    rows.push(a)
                }
            }
            win.networks = rows
            win._buf = []
            if (win._pendingRefresh) { win._pendingRefresh = false; win.refresh(false) }
        }
    }
    // NetworkManager scans on its own every so often; just re-read while we're open
    Timer {
        interval: 8000; repeat: true
        running: win.visible && !win.busy
        onTriggered: win.refresh(false)
    }

    // ---- actions (one at a time) ----
    function band(freq) { return freq >= 5925 ? "6G" : freq >= 4900 ? "5G" : "2.4G" }
    function run(cmd, env, n, msg) {   // n: the row being connected, or null
        if (actProc.running) return
        actProc.environment = env
        actProc.command = cmd
        busySsid = n ? n.ssid : ""
        busyKey = n ? n.key : ""
        status = msg; statusBad = false
        actProc.running = true
    }
    function connect(n) {
        const pw = needsPassword(n) ? pwText : ""
        if (needsPassword(n) && pw.length < 8) { status = "PASSWORD MUST BE AT LEAST 8 CHARACTERS"; statusBad = true; return }
        const via = n.multi ? " (" + band(n.freq) + " CH " + n.chan + ")" : ""
        run(["sh", "-c", 'exec ~/.config/quickshell/wifi-connect.sh connect "$1" "$2"', "sh", n.ssid, n.multi ? n.bssid : ""],
            { WIFI_PSK: pw }, n, "CONNECTING TO " + n.ssid + via + "…")
    }
    function forget(n) {
        run(["sh", "-c", 'exec ~/.config/quickshell/wifi-connect.sh forget "$1"', "sh", n.ssid],
            {}, null, "FORGETTING " + n.ssid + "…")
    }
    function disconnect(n) {
        if (!activeUuid) return
        run(["nmcli", "connection", "down", activeUuid], {}, null, "DISCONNECTED FROM " + n.ssid)
    }
    function setRadio(on) {
        run(["nmcli", "radio", "wifi", on ? "on" : "off"], {}, null, on ? "WI-FI ON · SCANNING…" : "WI-FI OFF")
        if (on) rescanAfterRadio.start()
    }
    Timer { id: rescanAfterRadio; interval: 3000; onTriggered: win.refresh(true) }

    Process {
        id: actProc
        stdout: SplitParser {
            onRead: line => {
                const t = line.indexOf("\t")
                if (t < 0) return
                const kind = line.slice(0, t), msg = line.slice(t + 1)
                const ssid = win.busySsid, key = win.busyKey
                win.status = msg.toUpperCase()
                win.statusBad = kind !== "OK"
                if (kind === "OK") { win.selected = ""; win.pwFor = "" }
                else if (kind === "NEEDPW" && ssid) { win.pwFor = ssid; win.selected = key }
                if (!win.visible && ssid)
                    Quickshell.execDetached(["notify-send", "-a", "Network",
                        kind === "OK" ? "Wi-Fi connected" : "Wi-Fi connection failed", msg])
            }
        }
        onExited: { win.busySsid = ""; win.busyKey = ""; win.refresh(false) }
    }

    // ---- window ----
    // no anchors = layer-shell centres us on the screen
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 460 + 2 * frame.glowSize
    implicitHeight: body.implicitHeight + 28 + 2 * frame.borderWidth + 2 * frame.glowSize
    color: "transparent"
    WlrLayershell.namespace: "gooseos-wifi"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        windows: [win]
        active: win.visible
        onCleared: win.close()
    }

    component Rule: Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.line }
    component Btn: Rectangle {
        id: btn
        property string text
        property color tint: Theme.accent
        property color hoverText: Theme.bg   // text colour while hovered (filled with tint)
        property bool enabled: true
        signal clicked()
        implicitWidth: btnText.implicitWidth + 16; implicitHeight: 20
        color: enabled && hov.hovered ? tint : "transparent"
        border.width: 1
        border.color: enabled ? tint : Theme.line
        TermText {
            id: btnText
            anchors.centerIn: parent
            text: "[ " + btn.text + " ]"; label: true
            color: !btn.enabled ? Theme.line : (hov.hovered ? btn.hoverText : btn.tint)
        }
        HoverHandler { id: hov; cursorShape: btn.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
        TapHandler { onTapped: if (btn.enabled) btn.clicked() }
    }
    // four bars, like a phone's signal meter
    component SignalMeter: Row {
        id: meter
        property int signal: 0
        property color tint: Theme.accent
        readonly property int lit: signal > 75 ? 4 : signal > 50 ? 3 : signal > 25 ? 2 : signal > 0 ? 1 : 0
        spacing: 2
        Repeater {
            model: 4
            Rectangle {
                required property int index
                anchors.bottom: parent.bottom
                width: 3; height: 4 + index * 3
                color: index < meter.lit ? meter.tint : Theme.line
            }
        }
    }

    GradientFrame {
        id: frame
        anchors.fill: parent
        anchors.margins: glowSize
        glowColor: Theme.ok
        glowSize: 12

        Item {
            id: keys
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: win.close()

            ColumnLayout {
                id: body
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    TermText { text: "[ WI-FI // NETWORKS ]"; label: true; color: Theme.accent; font.bold: true; Layout.fillWidth: true }
                    TermText { text: "ESC TO CLOSE"; label: true }
                }
                Rule {}

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    TermText { text: "RADIO"; label: true }
                    Btn {
                        text: win.radioOn ? "ON" : "OFF"
                        tint: win.radioOn ? Theme.ok : Theme.warn
                        enabled: !win.busy
                        onClicked: win.setRadio(!win.radioOn)
                    }
                    Item { Layout.fillWidth: true }
                    Btn {
                        text: win.scanning ? "SCANNING…" : "RESCAN"
                        enabled: win.radioOn && !win.scanning
                        onClicked: win.refresh(true)
                    }
                    Btn {
                        text: "EDITOR"; tint: Theme.dim
                        onClicked: { Quickshell.execDetached(["nm-connection-editor"]); win.close() }
                    }
                }
                Rule {}

                TermText {
                    visible: !win.radioOn || win.networks.length === 0
                    Layout.fillWidth: true
                    text: !win.radioOn ? "WI-FI RADIO IS OFF" : (listProc.running ? "SCANNING…" : "NO NETWORKS FOUND")
                    label: true
                }

                // ---- networks ----
                Flickable {
                    id: flick
                    visible: win.radioOn && win.networks.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(list.implicitHeight, 420)
                    contentWidth: width
                    contentHeight: list.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: list
                        width: flick.width
                        spacing: 1

                        Repeater {
                            model: win.networks
                            Rectangle {
                                id: row
                                required property var modelData
                                readonly property var n: modelData
                                readonly property bool open: win.selected === n.key
                                readonly property bool connecting: win.busyKey === n.key
                                readonly property bool askPw: win.needsPassword(n)
                                Layout.fillWidth: true
                                implicitHeight: 22 + (open ? detail.implicitHeight + 8 : 0)
                                color: n.inUse ? Theme.accent : (hov.hovered || open ? Theme.line : "transparent")
                                border.width: open && !n.inUse ? 1 : 0
                                border.color: Theme.accent

                                // ---- summary line (click to expand) ----
                                Item {
                                    id: head
                                    anchors { left: parent.left; right: parent.right; top: parent.top }
                                    height: 22
                                    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: win.selected = row.open ? "" : row.n.key }

                                    RowLayout {
                                        anchors { fill: parent; leftMargin: 4; rightMargin: 6 }
                                        spacing: 8
                                        TermText {
                                            Layout.fillWidth: true
                                            text: (row.n.inUse ? "> " : "  ") + row.n.ssid
                                            color: row.n.inUse ? Theme.bg : Theme.accent
                                            font.bold: row.n.inUse
                                            elide: Text.ElideRight
                                        }
                                        TermText {
                                            visible: row.n.multi
                                            text: win.band(row.n.freq) + " CH" + row.n.chan
                                            label: true
                                            color: row.n.inUse ? Theme.bg : Theme.ok
                                        }
                                        TermText {
                                            visible: row.connecting || row.n.saved
                                            text: row.connecting ? "CONNECTING…" : "SAVED"
                                            label: true
                                            color: row.n.inUse ? Theme.bg : (row.connecting ? Theme.ok : Theme.dim)
                                        }
                                        TermText {
                                            text: row.n.security === "" ? "OPEN"
                                                : win.isEnterprise(row.n) ? "802.1X"
                                                : row.n.security.indexOf("WPA3") >= 0 ? "WPA3" : row.n.security.split(" ")[0]
                                            label: true
                                            color: row.n.inUse ? Theme.bg : (row.n.security === "" ? Theme.warn : Theme.dim)
                                        }
                                        SignalMeter {
                                            signal: row.n.signal
                                            tint: row.n.inUse ? Theme.bg : Theme.accent
                                            Layout.alignment: Qt.AlignVCenter
                                        }
                                    }
                                }

                                // ---- expanded: password + actions ----
                                ColumnLayout {
                                    id: detail
                                    visible: row.open
                                    anchors { left: parent.left; right: parent.right; top: head.bottom; leftMargin: 8; rightMargin: 8 }
                                    spacing: 6

                                    TermText {
                                        visible: row.n.multi
                                        Layout.fillWidth: true
                                        text: "RADIO " + row.n.bssid + " · " + row.n.freq + " MHZ · ONE OF SEVERAL BROADCASTING THIS NAME"
                                        label: true; color: row.n.inUse ? Theme.bg : Theme.dim
                                        wrapMode: Text.WordWrap
                                    }
                                    TermText {
                                        visible: row.n.security === "" && !row.n.inUse
                                        text: "UNENCRYPTED · TRAFFIC IS VISIBLE TO OTHERS"
                                        label: true; color: Theme.warn
                                    }
                                    TermText {
                                        visible: win.isEnterprise(row.n) && !row.n.saved
                                        Layout.fillWidth: true
                                        text: "802.1X / ENTERPRISE · SET UP IN THE EDITOR"
                                        label: true
                                        wrapMode: Text.WordWrap
                                    }

                                    RowLayout {
                                        visible: row.askPw && !row.n.inUse
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 26
                                            color: Theme.bg
                                            border.width: 1
                                            border.color: pw.activeFocus ? Theme.accent : Theme.line
                                            TextInput {
                                                id: pw
                                                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                                verticalAlignment: TextInput.AlignVCenter
                                                color: Theme.accent; selectionColor: Theme.accent; selectedTextColor: Theme.bg
                                                font.family: Theme.font; font.pixelSize: Theme.body
                                                echoMode: win.showPw ? TextInput.Normal : TextInput.Password
                                                passwordCharacter: "*"
                                                clip: true
                                                enabled: !row.connecting
                                                text: win.pwText
                                                onTextEdited: win.pwText = text
                                                onAccepted: win.connect(row.n)
                                                TermText {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    visible: !parent.text && !parent.activeFocus
                                                    text: "Password"; color: Theme.line
                                                }
                                            }
                                        }
                                        Btn {
                                            text: win.showPw ? "HIDE" : "SHOW"; tint: Theme.dim
                                            onClicked: win.showPw = !win.showPw
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Item { Layout.fillWidth: true }
                                        Btn {
                                            visible: row.n.saved
                                            text: "FORGET"
                                            tint: row.n.inUse ? Theme.bg : Theme.warn
                                            hoverText: row.n.inUse ? Theme.accent : Theme.bg
                                            enabled: !win.busy
                                            onClicked: win.forget(row.n)
                                        }
                                        Btn {
                                            visible: row.n.inUse
                                            text: "DISCONNECT"; tint: Theme.bg; hoverText: Theme.accent
                                            enabled: !win.busy
                                            onClicked: win.disconnect(row.n)
                                        }
                                        Btn {
                                            visible: win.isEnterprise(row.n) && !row.n.saved
                                            text: "OPEN EDITOR"
                                            onClicked: { Quickshell.execDetached(["nm-connection-editor"]); win.close() }
                                        }
                                        Btn {
                                            visible: !row.n.inUse && !(win.isEnterprise(row.n) && !row.n.saved)
                                            text: row.connecting ? "CONNECTING…" : "CONNECT"
                                            tint: Theme.ok
                                            enabled: !win.busy && (!row.askPw || win.pwText.length > 0)
                                            onClicked: win.connect(row.n)
                                        }
                                    }
                                }

                                // a refresh rebuilds the rows; put the cursor back in the password box
                                Component.onCompleted: if (open && askPw && !n.inUse) pw.forceActiveFocus()
                                onOpenChanged: if (open && askPw && !n.inUse) pw.forceActiveFocus()
                            }
                        }
                    }
                }

                Rule { visible: win.status !== "" }
                TermText {
                    visible: win.status !== ""
                    Layout.fillWidth: true
                    text: win.status
                    label: true
                    color: win.statusBad ? Theme.warn : Theme.ok
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
