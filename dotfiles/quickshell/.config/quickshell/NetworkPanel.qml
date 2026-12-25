// [ NETWORK // VPN ] dropdown. One shared instance lives in shell.qml.
// The bar's NET button sets `screen` then calls toggle().
// Esc or clicking anywhere else closes it (HyprlandFocusGrab).
// Status comes from net-status.sh, polled on a timer in shell.qml.
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: panel
    visible: false
    required property var net          // shared netStats from shell.qml
    property var wifi: null            // shared WifiPicker from shell.qml (may be null)
    property real anchorX: 0           // screen-x of the button that opened this, set by Bar.openUnder()

    readonly property int pad: frame.glowSize       // room for the glow

    // The click that closes the panel via the focus grab can also land on the
    // NET button; ignore a toggle right after a close so it doesn't reopen.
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
    implicitWidth: 380 + 2 * pad
    implicitHeight: body.implicitHeight + 24 + 2 * frame.borderWidth + 2 * pad
    color: "transparent"
    WlrLayershell.namespace: "gooseos-network"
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
    component BracketButton: Rectangle {
        id: btn
        property string text
        property color tint: Theme.accent
        signal clicked()
        implicitWidth: t.implicitWidth + 12
        implicitHeight: 18
        color: hov.hovered ? tint : "transparent"
        border.width: 1
        border.color: tint
        TermText {
            id: t
            anchors.centerIn: parent
            text: "[ " + btn.text + " ]"
            label: true
            color: hov.hovered ? Theme.bg : btn.tint
        }
        HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: btn.clicked() }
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
                    TermText { text: "[ NETWORK // VPN ]"; label: true; color: Theme.accent; font.bold: true; Layout.fillWidth: true }
                    TermText { text: "ESC TO CLOSE"; label: true }
                }
                Rule {}

                // ---- LINK ----
                SectionHead {
                    title: "LINK"
                    value: panel.net.linkUp ? "UP" : "DOWN"
                    valueColor: panel.net.linkUp ? Theme.ok : Theme.warn
                }
                TermText {
                    Layout.fillWidth: true
                    text: panel.net.linkUp ? (panel.net.linkIface + "  ·  " + panel.net.linkIp) : "NO DEFAULT ROUTE"
                    elide: Text.ElideRight
                }
                Rule {}

                // ---- WI-FI (picker is its own floating window: WifiPicker.qml) ----
                SectionHead {
                    title: "WI-FI"
                    value: panel.net.wifiUp ? panel.net.wifiSignal + "%" : "OFFLINE"
                    valueColor: panel.net.wifiUp ? Theme.ok : Theme.dim
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    TermText {
                        Layout.fillWidth: true
                        text: panel.net.wifiUp ? panel.net.wifiSsid : "NOT CONNECTED"
                        elide: Text.ElideRight
                    }
                    BracketButton {
                        visible: panel.wifi !== null
                        text: "NETWORKS"
                        onClicked: { const s = panel.screen; panel.close(); panel.wifi.open(s) }
                    }
                }
                Rule {}

                // ---- TUNNEL (whatever's actually up right now, however it got there) ----
                SectionHead {
                    title: "TUNNEL"
                    value: panel.net.vpnUp ? "UP" : "DOWN"
                    valueColor: panel.net.vpnUp ? Theme.ok : Theme.warn
                }
                TermText {
                    Layout.fillWidth: true
                    text: panel.net.vpnUp ? (panel.net.vpnIface + "  ·  " + panel.net.vpnIp) : "NO TUNNEL DETECTED"
                    elide: Text.ElideRight
                }
                Rule {}

                // ---- VPN CONNECTIONS (NetworkManager) ----
                SectionHead { title: "VPN CONNECTIONS"; value: Theme.pad2(panel.net.vpnConnections.length); valueColor: Theme.dim }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Repeater {
                        model: panel.net.vpnConnections
                        VpnRow {
                            required property var modelData
                            Layout.fillWidth: true
                            name: modelData.name
                            active: modelData.active
                            onToggled: panel.net.vpnToggle(modelData.name, modelData.active)
                        }
                    }
                }
                TermText {
                    visible: panel.net.vpnConnections.length === 0
                    text: "NO VPN CONNECTIONS CONFIGURED"
                    label: true
                }
                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    BracketButton {
                        text: "+ ADD VPN"
                        onClicked: Quickshell.execDetached(["nm-connection-editor"])
                    }
                }
                Item { implicitHeight: 2 }
            }
        }
    }
}
