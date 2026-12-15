import QtQuick

// A plugin's view where the bar shows it: in a card under the pill (Pills
// look, PluginPopup) or in the drawer (Frame look, FrameHost). It is as large
// as the view asks to be, and the view is told the two things the bar's own
// views are told, if it has properties for them: the screen it is on, and
// whether it is open. (Plain properties: one marked `required` would have to
// be given before the view exists, and the Loader cannot do that.)
Loader {
    id: holder

    // The plugin, a BarPlugin.
    required property var plugin
    property var screenInfo: null
    // True while the card or the drawer shows this view. (`active` is the
    // Loader's own: whether it loads anything.)
    property bool viewOpen: false

    sourceComponent: holder.plugin ? holder.plugin.view : null

    Binding {
        target: holder.item
        property: "screenInfo"
        value: holder.screenInfo
        when: holder.item !== null && holder.item.hasOwnProperty("screenInfo")
    }

    Binding {
        target: holder.item
        property: "active"
        value: holder.viewOpen
        when: holder.item !== null && holder.item.hasOwnProperty("active")
    }
}
