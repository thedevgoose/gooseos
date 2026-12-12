// One application stream: name, segmented bar, percent.
// Click/drag the bar to set its volume; click the name to mute it.
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: row
    required property var node
    readonly property var a: node?.audio
    readonly property string appName: node?.properties["application.name"]
                                      || node?.description || node?.name || "UNKNOWN"
    spacing: 8

    TermText {
        Layout.preferredWidth: 104
        text: row.appName
        elide: Text.ElideRight
        color: row.a?.muted ? Theme.warn : Theme.accent
        TapHandler { onTapped: if (row.a) row.a.muted = !row.a.muted }
    }
    SegBar {
        Layout.fillWidth: true
        value: row.a?.volume ?? 0
        fill: row.a?.muted ? Theme.warn : Theme.accent
        onMoved: v => { if (row.a) row.a.volume = v }
    }
    TermText {
        Layout.preferredWidth: 40
        horizontalAlignment: Text.AlignRight
        text: row.a ? (row.a.muted ? "MUTE" : Math.round(row.a.volume * 100) + "%") : "--"
        color: row.a?.muted ? Theme.warn : Theme.ok
    }
}
