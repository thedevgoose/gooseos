// Text with the terminal defaults. Set `label: true` for 11px UPPERCASE spaced labels.
import QtQuick

Text {
    property bool label: false
    color: label ? Theme.dim : Theme.accent
    font.family: Theme.font
    font.pixelSize: label ? Theme.label : Theme.body
    font.letterSpacing: label ? Theme.labelSpacing : 0
    font.capitalization: label ? Font.AllUppercase : Font.MixedCase
    verticalAlignment: Text.AlignVCenter
}
