// One output device in the audio panel. The active one is inverted (accent block).
// Clicking it makes it the default output.
import Quickshell.Services.Pipewire
import QtQuick

Rectangle {
    id: row
    required property var node
    readonly property bool active: Pipewire.defaultAudioSink === node

    implicitHeight: 20
    color: active ? Theme.accent : (hover.hovered ? Theme.line : "transparent")

    TermText {
        anchors { left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4; verticalCenter: parent.verticalCenter }
        text: (row.active ? "> " : "  ") + (row.node.description || row.node.nickname || row.node.name)
        color: row.active ? Theme.bg : Theme.dim
        font.bold: row.active
        elide: Text.ElideRight
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: Pipewire.preferredDefaultAudioSink = row.node }
}
