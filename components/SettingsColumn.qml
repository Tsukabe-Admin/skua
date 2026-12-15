import QtQuick
import "../singletons"

// One of the settings page's three groups: its title, the pills currently in
// it, and the accent line that shows where a dropped pill would land.
//
// All three groups use one row height: the roomy one while the longest group
// fits the page with it, the tighter one when it does not. A group that still
// does not fit scrolls, a whole row at a time (the wheel, or Tab onto a row
// out of view), and says how many rows are out of view.
Item {
    id: root

    required property string side
    required property string title
    required property Item page

    // Slot the pointer is hovering during a drag, or -1 when it is elsewhere.
    property int dropIndex: -1

    readonly property var ids: BarConfig.layout[root.side] || []
    readonly property int count: root.ids.length
    readonly property int shownCount: root.ids.filter((id) => !BarConfig.isHidden(id)).length

    // In a raised style the rows lie on one card with hairlines between them,
    // so they need no gap; otherwise each row is a capsule of its own.
    readonly property int gap: Theme.raised ? 0 : 4
    readonly property int longest: Math.max(1, (BarConfig.layout.left || []).length,
        (BarConfig.layout.center || []).length, (BarConfig.layout.right || []).length)
    // Height for the rows, under the title.
    readonly property real room: Math.max(0, root.height - scroller.y)
    readonly property bool roomy: root.longest * 36 - root.gap <= root.room
    readonly property int pitch: root.roomy ? 36 : 32
    readonly property int rowHeight: root.pitch - root.gap
    readonly property int fitRows: Math.max(1, Math.floor((root.room + root.gap) / root.pitch))
    readonly property bool scrolls: root.count > root.fitRows
    // A scrolling group gives up one line of its room to the count under it.
    readonly property int shownRows: root.scrolls
        ? Math.max(1, Math.floor((root.room - 24 + root.gap) / root.pitch))
        : Math.max(1, root.count)
    readonly property int rowsAbove: Math.round(scroller.contentY / root.pitch)
    readonly property int rowsBelow: Math.max(0, root.count - root.rowsAbove - root.shownRows)

    // Slot a point lands in: above the first row is slot 0, past the last row is
    // the end of the list. Rounded, so the middle of a gap picks the nearer of
    // the two rows around it.
    function indexAt(scenePos) {
        const p = list.mapFromItem(null, scenePos.x, scenePos.y);
        return Math.max(0, Math.min(root.count, Math.floor((p.y + root.pitch / 2) / root.pitch)));
    }

    // How far down a drop still belongs to this group: the group's own height.
    readonly property real dropBottom: root.height

    // Scroll by whole rows, never past either end.
    function scrollTo(y) {
        const most = Math.max(0, scroller.contentHeight - scroller.height);
        scroller.contentY = Math.max(0, Math.min(most, Math.round(y / root.pitch) * root.pitch));
    }

    // Bring a row the keyboard has reached into view.
    function reveal(row) {
        if (row.y < scroller.contentY)
            root.scrollTo(row.y);
        else if (row.y + row.height > scroller.contentY + scroller.height)
            root.scrollTo(row.y + row.height + root.gap - scroller.height);
    }

    // A group that got shorter (a pill dragged out, a bigger window) must not
    // stay scrolled past its end.
    onCountChanged: root.scrollTo(scroller.contentY)
    onShownRowsChanged: root.scrollTo(scroller.contentY)

    Text {
        textFormat: Text.PlainText
        id: titleLabel
        anchors.left: parent.left
        anchors.top: parent.top
        // How many of the group's pills are switched on.
        text: root.title + "  " + root.shownCount + " of " + root.count
        color: Theme.t2
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        font.bold: true
    }

    // The card the rows lie on, in a raised style.
    Rectangle {
        visible: Theme.raised
        anchors.fill: scroller
        anchors.margins: -4
        radius: 12
        color: Theme.sheet
        border.width: 1
        border.color: Theme.rim

        Lift {}
        TopLight {}
    }

    // Not `interactive`: a Flickable that takes drags would take the one that
    // moves a pill. The wheel scrolls it instead (WheelArea below).
    Flickable {
        id: scroller
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: titleLabel.bottom
        anchors.topMargin: 8
        height: root.shownRows * root.pitch - root.gap
        contentWidth: width
        contentHeight: list.height
        clip: root.scrolls
        interactive: false

        Column {
            id: list
            width: scroller.width
            spacing: root.gap

            Repeater {
                model: root.ids

                delegate: SettingsRow {
                    required property string modelData
                    required property int index
                    pillId: modelData
                    page: root.page
                    last: index === root.count - 1
                    width: list.width
                    height: root.rowHeight
                    onFocused: root.reveal(this)
                }
            }

            // An empty group still offers a visible slot to drop a pill onto.
            Rectangle {
                visible: root.count === 0
                width: list.width
                height: root.rowHeight
                radius: Theme.raised ? Theme.radiusControl : Theme.isFramed ? Theme.itemRadius : root.rowHeight / 2
                color: "transparent"
                border.width: 1
                border.color: Theme.rim

                Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: "Drop pills here"
                    color: Theme.textFaint
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
            }
        }
    }

    // Takes no buttons, so presses and drags still reach the rows under it.
    WheelArea {
        anchors.fill: scroller
        enabled: root.scrolls
        onStepped: (delta) => root.scrollTo(scroller.contentY - delta * root.pitch)
    }

    Text {
        textFormat: Text.PlainText
        visible: root.scrolls
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.top: scroller.bottom
        anchors.topMargin: 4
        text: (root.rowsAbove > 0 ? "\u25b4 " + root.rowsAbove + " above" : "")
            + (root.rowsAbove > 0 && root.rowsBelow > 0 ? "   " : "")
            + (root.rowsBelow > 0 ? "\u25be " + root.rowsBelow + " more" : "")
        color: Theme.textSoft
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }

    Rectangle {
        readonly property real at: scroller.y - scroller.contentY + root.dropIndex * root.pitch
            - Math.ceil(root.gap / 2) - 1
        visible: root.dropIndex >= 0 && at >= scroller.y - 2 && at <= scroller.y + scroller.height + 1
        x: 0
        y: at
        width: scroller.width
        height: 2
        radius: 1
        color: Theme.accent
    }
}
