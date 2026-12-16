import QtQuick
import "../singletons"
import "views"

// The pills the bar has no room for, as the card under its "+N" pill (Pills
// look). They are seen for as long as the card's surface is, the closing fade
// included.
PopoutPopupHost {
    id: pop

    // The bar whose pills these are.
    property var barContent: null

    alignMode: "center"
    open: Popups.open === "overflow" && pop.screenInfo !== null
        && Popups.screenName === pop.screenInfo.name

    OverflowView {
        screenInfo: pop.screenInfo
        active: pop.open
        bar: pop.barContent
        shown: pop.shown
        // As far as the bar goes: the card keeps the bar's margin on the right too.
        room: pop.spanWidth - Theme.barMarginSide
    }
}
