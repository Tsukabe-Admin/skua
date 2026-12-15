import QtQuick

// What a plugin is made of: one more pill for the bar and, if it has one, the
// view that opens under that pill. The root of a plugin's Plugin.qml
// (~/.config/skua/plugins/<id>/Plugin.qml; see "Plugins" in the README and
// singletons/Plugins.qml, which loads them).
QtObject {
    // The plugin's folder name, which is its pill's id in bar.json and the
    // name `bar plugin <id>` takes. Set by the bar.
    property string pluginId: ""

    // The pill's name on the settings window's Layout tab.
    property string name: ""

    // False takes the pill off the bar and keeps the view shut: nothing to show
    // yet, a settings file that is not there. `reason` says why on the Layout
    // tab, in two or three words ("Not set up").
    property bool available: true
    property string reason: ""

    // The pill's content, made once for each screen's bar: usually a BarItem.
    // If it has a `clicked` signal, a click opens and closes the view.
    property Component pill: null

    // What opens under the pill: a card in the Pills look, the drawer in the
    // Frame look. An Item with an implicit width and height; if it has the
    // properties `screenInfo` (the screen it is on) and `active` (true while it
    // is open), the bar keeps them set. Leave it out for a pill with no view.
    property Component view: null

    // Whatever else the plugin keeps beside those: timers, files, its state.
    default property list<QtObject> parts
}
