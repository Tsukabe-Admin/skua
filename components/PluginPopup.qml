import QtQuick
import "../singletons"

// A plugin's view as the card under its pill (Pills look). PillsHost makes one
// for each plugin that has a view; `modelData` is the plugin, a BarPlugin.
PopoutPopupHost {
    id: pop

    required property var modelData

    alignMode: "right"
    open: Popups.open === pop.modelData.pluginId && pop.screenInfo !== null
        && Popups.screenName === pop.screenInfo.name

    PluginView {
        plugin: pop.modelData
        screenInfo: pop.screenInfo
        viewOpen: pop.open
    }
}
