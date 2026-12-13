// One NetworkManager VPN connection in the network panel.
// The active one is inverted (accent block); clicking any row asks
// NetworkPanel to connect it (or disconnect it, if it's the active one).
import QtQuick

Rectangle {
    id: row
    property string name: ""
    property bool active: false
    signal toggled()

    implicitHeight: 20
    color: active ? Theme.accent : (hover.hovered ? Theme.line : "transparent")

    TermText {
        anchors { left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4; verticalCenter: parent.verticalCenter }
        text: (row.active ? "> " : "  ") + row.name
        color: row.active ? Theme.bg : Theme.dim
        font.bold: row.active
        elide: Text.ElideRight
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: row.toggled() }
}
