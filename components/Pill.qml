import QtQuick
import "../singletons"

// One capsule of the bar. Items declared inside land in a centred Row; the
// capsule brightens while the pointer is anywhere over it, and its width
// follows the (animated) content width so text changes glide.
// A style leaves the capsules alone. The one thing a raised style adds, in the
// Frame look, where a pill has no fill of its own: a plate under a pill that
// holds several buttons (tools, system), so they read as one group.
Rectangle {
    id: pill

    default property alias content: inner.data

    // Whether the pill has something to show (the media pill has not while no
    // player runs). The bar keeps a pill that has nothing off its groups
    // (BarContent.applyLayout) and never hides it: an item that is shown and
    // given another parent before the next frame is drawn nowhere afterwards
    // and the pointer no longer finds it (Qt 6.12), and a pill often gets
    // something to show at the moment the groups are laid out again.
    property bool present: true
    // The BarItem inside whose text is cut when the bar is short of room (the
    // window title, the media title). null: the pill has its width or is left
    // out.
    property BarItem squeezable: null
    // Whether the bar may let the pill go, with nothing on the bar to say so,
    // before it leaves any other pill out (the window title).
    property bool optional: false
    // The width the pill asks for, and the least it can be cut to. Neither
    // follows from what the bar gave it. While a cut item's own width glides
    // down, the pill still asks for what it shows.
    readonly property real wantedWidth: pill.squeezable !== null
        ? Math.max(pill.squeezable.naturalWidth, pill.squeezable.implicitWidth) + 2 * Theme.pillPaddingSide
        : pill.implicitWidth
    readonly property real leastWidth: pill.squeezable !== null
        ? Math.min(pill.wantedWidth, 6 * Theme.fontSize + 2 * Theme.pillPaddingSide)
        : pill.wantedWidth

    // Cuts the pill to `width`; with none given it has its own width again.
    function squeeze(width) {
        if (pill.squeezable !== null)
            pill.squeezable.maxWidth = width === undefined ? Infinity : width - 2 * Theme.pillPaddingSide;
    }

    readonly property bool hovered: hoverHandler.hovered
    // The parent row draws one GroupBackground when it has enough pills; the
    // individual fill and rim then fade away so the row reads as one capsule.
    readonly property bool merged: parent !== null && parent.merged === true
    // Whether the pill is in the card of the pills the bar has no room for
    // (BarContent's overflowBox), where its items take keys (CardKeys).
    readonly property bool inCard: parent !== null && parent.holdsLeftOut === true
    readonly property bool flat: Theme.isFramed || pill.merged
    readonly property bool plated: Theme.raised && Theme.isFramed && inner.children.length > 1

    implicitWidth: inner.implicitWidth + 2 * Theme.pillPaddingSide
    implicitHeight: Theme.pillHeight
    radius: Theme.isFramed ? Theme.itemRadius : Theme.pillRadius
    color: pill.plated ? Theme.plate : pill.flat ? "transparent" : Theme.popBg
    border.width: (pill.flat && !pill.plated) ? 0 : 1
    border.color: Theme.rim

    Behavior on color { enabled: !Looks.restyling; ColorAnimation { duration: Theme.motionSlow } }
    Behavior on border.width { enabled: !Looks.restyling; NumberAnimation { duration: Theme.motionSlow } }

    // The one pill that shows and hides in place (the bar's marker for the
    // pills it leaves out) changes how crowded its row is; let it recount and
    // merge/unmerge.
    onVisibleChanged: if (parent && parent.recount) parent.recount()

    HoverHandler {
        id: hoverHandler
    }

    Rectangle {
        anchors.fill: parent
        radius: pill.radius
        color: Theme.hover
        opacity: pill.hovered ? (Theme.isFramed ? 0.65 : 1) : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motionFast
                easing.type: Easing.OutCubic
            }
        }
    }

    Row {
        id: inner
        anchors.centerIn: parent
        spacing: 2
    }
}
