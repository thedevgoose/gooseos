// ---- VM ONLY (VMware) ----
// hyprpaper 0.8 crashes in the VM (its GPU buffers are rejected), so Quickshell
// draws the wallpaper instead. shell.qml only turns this on when it detects VMware,
// so on real hardware hyprpaper (hyprpaper.conf) is used and this does nothing.
// Delete this file and its block in shell.qml once the VM isn't needed.
import Quickshell
import Quickshell.Wayland
import QtQuick

Scope {
    id: root
    property bool enabled: false
    // same image as hyprpaper.conf
    property string path: Quickshell.env("HOME") + "/gooseos/assets/goosewallpaper.jpeg"

    Variants {
        model: root.enabled ? Quickshell.screens : []

        PanelWindow {
            required property var modelData
            screen: modelData

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore      // full screen, under the bar
            color: Theme.bg
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "gooseos-wallpaper"

            Image {
                anchors.fill: parent
                source: "file://" + root.path
                fillMode: Image.PreserveAspectCrop   // like hyprpaper fit_mode = cover
                sourceSize: Qt.size(width, height)   // decode at screen size, saves memory
                asynchronous: true
                smooth: true
            }
        }
    }
}
