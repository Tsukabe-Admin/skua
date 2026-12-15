import QtQuick
import "../singletons"

// The name of a group of controls in a drawer.
// (A file of its own, not a `component` inside the view: a running bar does
// not find a component that a reload adds inside a file it already has open.)
Text {
    textFormat: Text.PlainText
    color: Theme.textSoft
    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSize
    font.bold: true
}
