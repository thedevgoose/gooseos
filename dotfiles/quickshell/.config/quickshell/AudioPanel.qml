// [ AUDIO // LEVELS ] dropdown. One shared instance lives in shell.qml.
// The bar's VOL button sets `screen` then calls toggle().
// Esc or clicking anywhere else closes it (HyprlandFocusGrab).
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: panel
    visible: false
    property real anchorX: 0            // screen-x of the button that opened this, set by Bar.openUnder()

    readonly property int pad: frame.glowSize       // room for the glow
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    readonly property var apps: appLinks.linkGroups.map(g => g.source).filter(n => n && n.isStream)

    // The click that closes the panel via the focus grab can also land on the
    // VOL button; ignore a toggle right after a close so it doesn't reopen.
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
    implicitWidth: 360 + 2 * pad
    implicitHeight: body.implicitHeight + 24 + 2 * frame.borderWidth + 2 * pad
    color: "transparent"
    WlrLayershell.namespace: "gooseos-audio"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        windows: [panel]
        active: panel.visible
        onCleared: panel.close()
    }

    // keep volume/mute live for every node we show
    PwObjectTracker { objects: panel.sinks.concat(panel.apps) }
    PwNodeLinkTracker { id: appLinks; node: panel.sink }

    // small reusable bits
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
                    TermText { text: "[ AUDIO // LEVELS ]"; label: true; color: Theme.accent; font.bold: true; Layout.fillWidth: true }
                    TermText { text: "ESC TO CLOSE"; label: true }
                }
                Rule {}

                // ---- OUTPUT ----
                SectionHead {
                    title: "OUTPUT"
                    value: !panel.sink?.audio ? "--" : Math.round(panel.sink.audio.volume * 100) + "%"
                    valueColor: panel.sink?.audio?.muted ? Theme.warn : Theme.accent
                }
                TermText {
                    Layout.fillWidth: true
                    text: panel.sink ? (panel.sink.description || panel.sink.name) : "NO OUTPUT DEVICE"
                    elide: Text.ElideRight
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    SegBar {
                        Layout.fillWidth: true
                        value: panel.sink?.audio?.volume ?? 0
                        fill: panel.sink?.audio?.muted ? Theme.warn : Theme.accent
                        onMoved: v => { if (panel.sink?.audio) panel.sink.audio.volume = v }
                    }
                    BracketButton {
                        text: panel.sink?.audio?.muted ? "MUTED" : "MUTE"
                        tint: panel.sink?.audio?.muted ? Theme.warn : Theme.accent
                        onClicked: if (panel.sink?.audio) panel.sink.audio.muted = !panel.sink.audio.muted
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Repeater {
                        model: panel.sinks
                        DeviceRow { required property var modelData; node: modelData; Layout.fillWidth: true }
                    }
                }
                Rule {}

                // ---- INPUT ----
                SectionHead {
                    title: "INPUT"
                    value: !panel.source?.audio ? "--" : (panel.source.audio.muted ? "MUTED" : "LIVE")
                    valueColor: panel.source?.audio?.muted ? Theme.warn : Theme.ok
                    TapHandler { onTapped: if (panel.source?.audio) panel.source.audio.muted = !panel.source.audio.muted }
                }
                RowLayout {
                    Layout.fillWidth: true
                    TermText {
                        Layout.fillWidth: true
                        text: panel.source ? (panel.source.description || panel.source.name) : "NO INPUT DEVICE"
                        elide: Text.ElideRight
                    }
                    TermText { text: "PTT: MOUSE 4"; label: true }
                }
                Rule {}

                // ---- APPLICATIONS ----
                SectionHead { title: "APPLICATIONS"; value: Theme.pad2(panel.apps.length); valueColor: Theme.dim }
                Repeater {
                    model: panel.apps
                    VolumeRow { required property var modelData; node: modelData; Layout.fillWidth: true }
                }
                TermText {
                    visible: panel.apps.length === 0
                    text: "NO ACTIVE STREAMS"
                    label: true
                }
                Item { implicitHeight: 2 }
            }
        }
    }
}
