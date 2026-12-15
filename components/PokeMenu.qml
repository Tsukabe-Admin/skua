import QtQuick
import "../singletons"

// Right-click menu for the PokeToken pill, drawn like TrayMenu.qml: a card in a
// MenuWindow, which closes it on Esc and on a click outside and moves over its
// rows with the arrow keys.
MenuWindow {
    id: menu

    property Item anchorItem: null

    // Where the card goes, in the coordinates of the window the bar is in
    // (matching TrayMenu and PopoutPopupHost).
    property real anchorX: 0
    property real anchorY: 0

    // [{ text, enabled, action }]; separators are rows with action === "".
    readonly property var rows: {
        var petOn = !!(Poke.status && Poke.status.pet && Poke.status.pet.enabled);
        return [
            { text: menu.summaryText(), enabled: false, action: "" },
            { text: menu.versionText(), enabled: false, action: "" },
            { text: "", enabled: false, action: "separator" },
            { text: "Refresh now", enabled: true, action: "refresh" },
            { text: "Pokédex", enabled: true, action: "dex" },
            { text: "Settings…", enabled: true, action: "settings" },
            { text: petOn ? "Hide floating pet" : "Show floating pet",
              enabled: true, action: "pet" }
        ];
    }

    count: menu.rows.length
    selectable: (index) => !!menu.rows[index] && menu.rows[index].enabled
    activate: (index) => menu.trigger(menu.rows[index].action)

    function versionText() {
        var v = (Poke.status && Poke.status.version) ? Poke.status.version : "";
        return v ? "PokeToken " + v : "PokeToken";
    }

    function summaryText() {
        if (Poke.status && Poke.status.summary)
            return Poke.status.summary;
        return "PokeToken";
    }

    function openFor(item) {
        menu.anchorItem = item;
        menu.visible = true;
    }

    function trigger(action) {
        switch (action) {
        case "refresh":
            Poke.run(["scan", "--force"]);
            break;
        case "dex":
            Poke.open("dex");
            break;
        case "settings":
            Poke.open("settings");
            break;
        case "pet":
            Poke.run(["act", "pet_toggle"]);
            break;
        }
        menu.visible = false;
    }

    readonly property int cardWidth: 260
    readonly property int cardHeight: content.implicitHeight + 16

    Rectangle {
        id: card

        property real slideOffset: 0
        property real revealOpacity: 1

        Connections {
            target: menu
            function onVisibleChanged() {
                if (menu.visible)
                    menuReveal.restart();
            }
        }

        ParallelAnimation {
            id: menuReveal
            NumberAnimation {
                target: card
                property: "revealOpacity"
                from: 0
                to: 1
                duration: Theme.motionFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveEffects
            }
            NumberAnimation {
                target: card
                property: "slideOffset"
                from: -6
                to: 0
                duration: Theme.motionFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveEffects
            }
        }

        readonly property int edgePad: Theme.isFramed ? (Theme.frameThickness + 6) : 0
        x: Math.max(edgePad, Math.min(menu.anchorX, menu.spanWidth - width - edgePad))
        y: Math.max(0, Math.min(menu.anchorY, menu.spanHeight - height)) + card.slideOffset
        width: menu.cardWidth
        height: menu.cardHeight
        opacity: card.revealOpacity
        color: Theme.popBg
        radius: Theme.isFramed ? Theme.radiusCard : Theme.itemRadius
        border.width: 1
        border.color: Theme.rim

        // A click on the card that hits no row is not "outside".
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: (wheel) => wheel.accepted = true
        }

        Column {
            id: content
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: 8
            anchors.leftMargin: 1
            anchors.rightMargin: 1

            Repeater {
                model: menu.rows

                delegate: Item {
                    id: entryRow
                    required property var modelData
                    required property int index

                    width: content.width
                    height: entryRow.modelData.action === "separator" ? 9 : 30

                    Rectangle {
                        visible: entryRow.modelData.action !== "separator"
                        anchors.fill: parent
                        anchors.margins: 4
                        radius: Theme.isFramed ? Math.max(4, Theme.itemRadius - 4) : 6
                        color: (menu.selected === entryRow.index && entryRow.modelData.enabled) ? Theme.hover : "transparent"
                    }

                    Rectangle {
                        visible: entryRow.modelData.action === "separator"
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        height: 1
                        color: Theme.l3
                    }

                    Text {
                        textFormat: Text.PlainText
                        visible: entryRow.modelData.action !== "separator"
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: entryRow.modelData.text
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        color: entryRow.modelData.enabled ? Theme.t1 : Theme.t4
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        font.bold: true
                    }

                    HoverHandler {
                        onHoveredChanged: {
                            if (!hovered || entryRow.modelData.enabled)
                                menu.hover(entryRow.index, hovered);
                        }
                    }

                    TapHandler {
                        onTapped: {
                            if (entryRow.modelData.enabled)
                                menu.trigger(entryRow.modelData.action);
                        }
                    }
                }
            }
        }
    }
}
