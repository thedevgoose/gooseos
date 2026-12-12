// Segmented level bar: 8px blocks with 3px gaps instead of a smooth slider.
// Click or drag on it to set the value; it emits moved(newValue) (0..1).
import QtQuick

Item {
    id: root
    property real value: 0          // 0..1 (values above 1 show as full)
    property color fill: Theme.accent
    property color empty: Theme.line
    property bool interactive: true
    signal moved(real v)

    readonly property int segW: 8
    readonly property int gap: 3
    readonly property int count: Math.max(1, Math.floor((width + gap) / (segW + gap)))
    readonly property int lit: Math.round(Math.min(1, Math.max(0, value)) * count)

    implicitHeight: 10

    Row {
        spacing: root.gap
        Repeater {
            model: root.count
            Rectangle {
                required property int index
                width: root.segW
                height: root.height
                color: index < root.lit ? root.fill : root.empty
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -4          // a little easier to hit
        enabled: root.interactive
        cursorShape: Qt.PointingHandCursor
        function setFrom(x) {
            const v = Math.min(1, Math.max(0, (x - 4) / root.width))
            root.moved(Math.round(v * 100) / 100)
        }
        onPressed: e => setFrom(e.x)
        onPositionChanged: e => { if (pressed) setFrom(e.x) }
    }
}
