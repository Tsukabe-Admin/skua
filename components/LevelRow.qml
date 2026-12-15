import QtQuick
import "../singletons"

// One level in a drawer: what it sets, the slider and its value. A click on
// the name is `nameTapped` (mute, for the two sound levels). With `missing`
// set, that text stands where the slider would be.
// (A file of its own, not a `component` inside the view: a running bar does
// not find a component that a reload adds inside a file it already has open.)
Item {
    id: level

    property string name: ""
    property string valueText: ""
    property string missing: ""
    // Muted: the name and the value step back.
    property bool quiet: false
    property real from: 0
    property real to: 1
    property real value: 0
    readonly property real shown: bar.shownValue

    signal committed(real value)
    signal nameTapped

    width: parent ? parent.width : 0
    height: 24

    Text {
        id: nameText
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 96
        text: level.name
        elide: Text.ElideRight
        color: level.quiet ? Theme.textFaint : Theme.textSoft
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize

        TapHandler {
            onTapped: level.nameTapped()
        }
    }

    SettingsSlider {
        id: bar
        visible: level.missing === ""
        anchors.left: nameText.right
        anchors.leftMargin: 8
        anchors.right: amount.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        from: level.from
        to: level.to
        stepSize: 0.01
        value: level.value
        onCommitted: (val) => level.committed(val)
    }

    Text {
        textFormat: Text.PlainText
        visible: level.missing !== ""
        anchors.left: nameText.right
        anchors.leftMargin: 8
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: level.missing
        elide: Text.ElideRight
        color: Theme.textFaint
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }

    Text {
        id: amount
        textFormat: Text.PlainText
        visible: level.missing === ""
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 48
        horizontalAlignment: Text.AlignRight
        text: level.valueText
        color: level.quiet ? Theme.textFaint : Theme.textSoft
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }
}
