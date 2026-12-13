// GooseOS "Flock Command" login screen (greetd greeter).
// Same layout as the hyprlock lock screen (dotfiles/hypr/.config/hypr/hyprlock.conf):
// emblem, G O O S E   O S, then the gradient-bordered [ ACCESS CONTROL ] box.
//
// Installed to /etc/greetd/goose-greeter by configuration.nix and run as the
// "greeter" user inside the cage kiosk compositor.
// Preview it from your own session (no login happens, greetd isn't there):
//   qs -p ~/gooseos/nixos/greeter/shell.qml
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    // ---- settings ----
    readonly property string user: "goose"
    readonly property var sessionCmd: ["start-hyprland"]

    // ---- Flock Command tokens (DESIGN.md) ----
    readonly property color bg: "#05080a"
    readonly property color panel: "#070d0d"
    readonly property color accent: "#ffb000"
    readonly property color dim: "#af7a03"
    readonly property color line: "#503a07"
    readonly property color ok: "#2ee6c5"
    readonly property color warn: "#ff4fa3"
    readonly property string mono: "3270 Nerd Font Mono"

    // ---- login state ----
    property bool preview: !Greetd.available
    property bool awaitingPassword: false   // greetd asked for the passphrase
    property string pending: ""             // typed before greetd asked
    property bool verifying: false
    property int attempts: 0
    property string message: ""             // shown in the input line when empty
    property string messageKind: "info"   // info | ok | warn
    readonly property color messageColor: messageKind === "warn" ? warn : messageKind === "ok" ? ok : dim

    function startSession() {
        awaitingPassword = false;
        if (!preview) Greetd.createSession(user);
    }

    function submit(pw) {
        if (verifying) return;
        verifying = true;
        message = "VERIFYING...";
        messageKind = "ok";
        if (preview) { previewTimer.start(); return; }
        if (awaitingPassword) { awaitingPassword = false; Greetd.respond(pw); }
        else pending = pw;
    }

    function denied(text) {
        attempts += 1;
        verifying = false;
        message = "[!!] " + text + " (" + attempts + ")";
        messageKind = "warn";
        startSession();
    }

    Component.onCompleted: startSession()

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (!responseRequired) {
                if (error) { root.message = "[!!] " + message.toUpperCase(); root.messageKind = "warn"; }
                return;
            }
            if (root.pending !== "") {
                const pw = root.pending;
                root.pending = "";
                Greetd.respond(pw);
            } else {
                root.awaitingPassword = true;
            }
        }
        function onAuthFailure(message) { root.denied("ACCESS DENIED"); }
        function onError(error) { console.warn("greetd:", error); root.denied("GREETD ERROR"); }
        function onReadyToLaunch() {
            root.message = "ACCESS GRANTED // LAUNCHING";
            root.messageKind = "ok";
            Greetd.launch(root.sessionCmd);   // quits the greeter once launched
        }
    }

    Timer {   // preview only: pretend the check failed
        id: previewTimer
        interval: 700
        onTriggered: root.denied("PREVIEW // NO GREETD")
    }

    // ---- clock (was UTC "Z", like the bar and lock screen; now local time) ----
    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
    function utc(d) { return new Date(d.getTime() + d.getTimezoneOffset() * 60000); }

    // ---- status lines (same checks as hypr/lock-status.sh) ----
    property bool linkUp: false
    property bool vpnUp: false
    property string battery: "GOOSE-01 · BAT --"

    Process {
        id: netProc
        running: true
        command: ["sh", "-c",
            "ip route show default 2>/dev/null | grep -q . && echo 1 || echo 0; " +
            "ip -o link show up 2>/dev/null | grep -qE '^[0-9]+: (tun|tap|wg|tailscale|proton|nordlynx)' && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = this.text.trim().split("\n");
                root.linkUp = v[0] === "1";
                root.vpnUp = v[1] === "1";
            }
        }
    }
    Process {
        id: batProc
        running: true
        command: ["sh", "-c",
            "b=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -1); " +
            "if [ -n \"$b\" ]; then s=$(cat $b/status); p=''; " +
            "{ [ \"$s\" = Charging ] || [ \"$s\" = Full ]; } && p=' +'; " +
            "echo \"GOOSE-01 · BAT $(cat $b/capacity)%$p\"; else echo 'GOOSE-01 · BAT --'; fi"]
        stdout: StdioCollector { onStreamFinished: root.battery = this.text.trim() }
    }
    Timer {
        interval: 5000; running: true; repeat: true
        onTriggered: { netProc.running = true; batProc.running = true; }
    }

    function tag(up, text) {
        return "<font color='" + (up ? ok : warn) + "'>" + (up ? "[OK]" : "[!!]") + "</font> " + text;
    }

    // ---- the screen ----
    FloatingWindow {
        visible: true
        color: root.bg
        implicitWidth: 1280
        implicitHeight: 800

        Item {
            id: screen
            anchors.fill: parent

            // emblem + wordmark (hyprlock: y = +255 and +122 from the centre)
            Image {
                source: "goose-emblem.png"
                height: 200
                fillMode: Image.PreserveAspectFit
                smooth: true
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -255
            }
            Text {
                text: "G O O S E   O S"
                color: root.accent
                font.family: root.mono
                font.pixelSize: 22
                font.letterSpacing: 2
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -122
            }

            // ---- access box: 460x290, centred 55px below the middle ----
            Item {
                id: box
                width: 460; height: 290
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 55

                // soft teal glow
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        anchors.fill: parent
                        anchors.margins: -(index + 1) * 3
                        color: "transparent"
                        border.width: 3
                        border.color: Qt.rgba(0.18, 0.9, 0.77, 0.12 - index * 0.025)
                    }
                }

                // 2px gradient border: a rotated gradient clipped to the box,
                // with the panel drawn 2px inside it (works without shaders)
                Item {
                    anchors.fill: parent
                    clip: true
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.hypot(parent.width, parent.height)
                        height: width
                        rotation: -45   // vertical gradient turned to run top-left -> bottom-right
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#ff8a1f" }
                            GradientStop { position: 0.5; color: "#ff4fa3" }
                            GradientStop { position: 1.0; color: "#2ee6c5" }
                        }
                    }
                }
                Rectangle { anchors.fill: parent; anchors.margins: 2; color: root.panel }

                // title row (box-relative y: 20)
                Text {
                    x: 14; y: 20 - height / 2
                    text: "[ ACCESS CONTROL ]"
                    color: root.dim
                    font { family: root.mono; pixelSize: 13; bold: true; letterSpacing: 1.3 }
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 14
                    y: 20 - height / 2
                    text: root.preview ? "PREVIEW" : "LOGIN REQUIRED"
                    color: root.preview ? root.warn : root.dim
                    font { family: root.mono; pixelSize: 13; letterSpacing: 1.3 }
                }
                Rectangle { x: 12; y: 34; width: 436; height: 1; color: root.line }

                // time + long date
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 82 - height / 2
                    // text: Qt.formatDateTime(root.utc(root.now), "HH:mm") + "Z"
                    text: Qt.formatDateTime(root.now, "h:mm AP")
                    color: root.accent
                    font { family: root.mono; pixelSize: 60; bold: true }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 132 - height / 2
                    // text: Qt.formatDateTime(root.utc(root.now), "dddd dd MMMM yyyy").toUpperCase()
                    text: Qt.formatDateTime(root.now, "dddd dd MMMM yyyy").toUpperCase()
                    color: root.dim
                    font { family: root.mono; pixelSize: 15; letterSpacing: 1 }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 166 - height / 2
                    textFormat: Text.StyledText
                    text: "OPERATOR <font color='" + root.accent + "'>" + root.user + "</font> // ENTER PASSPHRASE"
                    color: root.dim
                    font { family: root.mono; pixelSize: 13; letterSpacing: 1.3 }
                }

                // input line: teal ">" then the dots and a block cursor
                Text {
                    x: 35 - width / 2; y: 200 - height / 2
                    text: ">"
                    color: root.ok
                    font { family: root.mono; pixelSize: 18; bold: true }
                }
                Rectangle {
                    id: field
                    x: 57; y: 184; width: 370; height: 32
                    color: root.panel
                    border.width: 1
                    border.color: root.verifying ? root.ok
                                : root.messageKind === "warn" && input.text === "" ? root.warn
                                : root.line

                    TextInput {
                        id: input
                        anchors.fill: parent
                        opacity: 0          // hidden; we draw the dots ourselves
                        focus: true
                        echoMode: TextInput.Password
                        enabled: !root.verifying
                        onTextChanged: if (text !== "" && root.messageKind === "warn") root.message = ""
                        Keys.onReturnPressed: { if (text !== "") { const pw = text; text = ""; root.submit(pw); } }
                        Keys.onEnterPressed: { if (text !== "") { const pw = text; text = ""; root.submit(pw); } }
                        Keys.onEscapePressed: text = ""
                        onEnabledChanged: if (enabled) forceActiveFocus()
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 10
                        spacing: 6
                        Text {
                            visible: input.text !== ""
                            text: "■".repeat(input.text.length)
                            color: root.accent
                            font { family: root.mono; pixelSize: 11; letterSpacing: 4 }
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            visible: input.text === ""
                            text: root.message !== "" ? root.message : "awaiting passphrase"
                            color: root.message !== "" ? root.messageColor : root.dim
                            font { family: root.mono; pixelSize: 15 }
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Rectangle {   // blinking block cursor
                            width: 9; height: 18
                            color: root.accent
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !root.verifying
                            SequentialAnimation on opacity {
                                loops: Animation.Infinite
                                NumberAnimation { to: 1; duration: 0 }
                                PauseAnimation { duration: 530 }
                                NumberAnimation { to: 0; duration: 0 }
                                PauseAnimation { duration: 530 }
                            }
                        }
                    }
                }

                Rectangle { x: 12; y: 234; width: 436; height: 1; color: root.line }

                // status row
                Text {
                    x: 14; y: 260 - height / 2
                    textFormat: Text.StyledText
                    text: root.tag(root.linkUp, root.linkUp ? "LINK UP" : "LINK DOWN") + " · "
                        + root.tag(root.vpnUp, root.vpnUp ? "VPN UP" : "VPN DOWN")
                    color: root.dim
                    font { family: root.mono; pixelSize: 13; letterSpacing: 1 }
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 14
                    y: 260 - height / 2
                    text: "SESSION // HYPRLAND"
                    color: root.dim
                    font { family: root.mono; pixelSize: 13; letterSpacing: 1 }
                }
            }

            // ---- bottom corners ----
            Text {
                anchors.left: parent.left; anchors.leftMargin: 20
                anchors.bottom: parent.bottom; anchors.bottomMargin: 16
                text: "AUTHORIZED PERSONNEL ONLY // ALL ATTEMPTS LOGGED"
                color: root.dim
                font { family: root.mono; pixelSize: 13; letterSpacing: 1.3 }
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 20
                anchors.bottom: parent.bottom; anchors.bottomMargin: 16
                text: root.battery
                color: root.dim
                font { family: root.mono; pixelSize: 13; letterSpacing: 1.3 }
            }
        }
    }
}
