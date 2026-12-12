// A box with a 135deg orange -> pink -> teal border and a soft glow.
// Put content inside; it lands on the panel-coloured fill.
// The glow is a few stacked translucent outlines (no shader), so it also
// works with QT_QUICK_BACKEND=software in the VM.
import QtQuick

Item {
    id: root
    property int borderWidth: 2
    property color glowColor: Theme.ok
    property int glowSize: 8
    property bool gradient: true            // false = plain 1px-style accent border
    property color borderColor: Theme.accent
    default property alias content: inner.data

    // glow: rings fading outwards
    Repeater {
        model: root.glowSize
        Rectangle {
            required property int index
            anchors.fill: parent
            anchors.margins: -(index + 1)
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(root.glowColor.r, root.glowColor.g, root.glowColor.b,
                                  0.22 * Math.pow(1 - index / root.glowSize, 2))
        }
    }

    // border: a big rotated gradient, clipped to our box
    Item {
        anchors.fill: parent
        clip: true
        visible: root.gradient
        Rectangle {
            readonly property real d: Math.sqrt(root.width * root.width + root.height * root.height)
            width: d; height: d
            anchors.centerIn: parent
            rotation: 45
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.gradA }
                GradientStop { position: 0.5; color: Theme.gradB }
                GradientStop { position: 1.0; color: Theme.gradC }
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: !root.gradient
        color: root.borderColor
    }

    Rectangle {
        id: inner
        anchors.fill: parent
        anchors.margins: root.borderWidth
        color: Theme.panel
    }
}
