pragma ComponentBehavior: Bound
import QtQuick
import "../singletons"

// The screen image is only a view. Coordinates always refer to the original
// decoded by the helper, including EXIF orientation, never a GridView tile.
Item {
    id: picker
    required property string path
    required property string hash
    required property var pins
    property int pixelWidth: 0
    property int pixelHeight: 0
    property var suggestions: []
    property var sample: null
    property string problem: ""
    property int size: 1
    property int cursorX: -1
    property int cursorY: -1
    property int serial: 0
    property int clickId: 0
    readonly property bool pending: clickId !== 0
    readonly property bool available: pixelWidth > 0 && picture.status === Image.Ready
    signal picked(var pin)

    // One image per job. Hover samples are coalesced; a click is sent at
    // once, and a delayed hover can never turn into an assignment.
    HelperJob {
        id: decoder
        name: "wallpaper"
        wanted: !SkuaHelper.outdated && picker.hash !== ""
        onVersionChanged: {
            if (version && !outdated)
                send({ open: picker.path });
        }
        onStopped: { picker.pixelWidth = 0; picker.clickId = 0; }
        onReceived: msg => {
            if (msg.event === "image") {
                picker.pixelHeight = msg.height;
                picker.pixelWidth = msg.width;
                picker.suggestions = Array.from(msg.swatches);
                picker.problem = "";
            } else if (msg.event === "sample") {
                if (msg.id === picker.serial)
                    picker.sample = msg;
                if (msg.id === picker.clickId) {
                    picker.clickId = 0;
                    if (msg.hex)
                        picker.picked({ x: msg.x, y: msg.y, size: msg.size, hex: msg.hex });
                }
            } else if (msg.event === "error") {
                picker.clickId = 0;
                picker.problem = msg.message;
            }
        }
    }

    function ask(commit) {
        if (!picker.available || cursorX < 0)
            return;
        hover.stop();
        ++serial;
        if (commit)
            clickId = serial;
        decoder.send({ id: serial, x: cursorX, y: cursorY, size: size });
    }

    Timer {
        id: hover
        interval: 24
        onTriggered: picker.ask(false)
    }

    function point(x, y, commit) {
        const u = Math.floor((x - picture.x) / picture.width * pixelWidth);
        const v = Math.floor((y - picture.y) / picture.height * pixelHeight);
        if (u < 0 || v < 0 || u >= pixelWidth || v >= pixelHeight) {
            cursorX = -1;
            sample = null;
            hover.stop();
            ++serial;
            return;
        }
        cursorX = u;
        cursorY = v;
        if (commit)
            ask(true);
        else if (!hover.running)
            hover.start();
    }

    function nudge(dx, dy) {
        if (cursorX < 0)
            point(view.width / 2, view.height / 2, false);
        cursorX = Math.max(0, Math.min(pixelWidth - 1, cursorX + dx));
        cursorY = Math.max(0, Math.min(pixelHeight - 1, cursorY + dy));
        view.pan(view.offsetX + Math.min(0, view.width - 8 - cross.x) + Math.max(0, 8 - cross.x),
                 view.offsetY + Math.min(0, view.height - 8 - cross.y) + Math.max(0, 8 - cross.y));
        ask(false);
    }

    Rectangle {
        id: view
        anchors.top: parent.top
        anchors.bottom: tools.top
        anchors.bottomMargin: 8
        width: parent.width
        clip: true
        color: Theme.well
        enabled: picker.available
        activeFocusOnTab: true
        property real zoom: 1
        property real offsetX: 0
        property real offsetY: 0
        readonly property real fit: Math.min(width / Math.max(1, picture.implicitWidth), height / Math.max(1, picture.implicitHeight))

        function pan(x, y) {
            const dx = Math.max(0, (picture.width - width) / 2);
            const dy = Math.max(0, (picture.height - height) / 2);
            offsetX = Math.max(-dx, Math.min(dx, x));
            offsetY = Math.max(-dy, Math.min(dy, y));
        }
        function scaleAt(factor, x, y) {
            const u = (x - picture.x) / picture.width, v = (y - picture.y) / picture.height;
            zoom = Math.max(1, Math.min(64, zoom * factor));
            pan(x - width / 2 + (0.5 - u) * picture.width, y - height / 2 + (0.5 - v) * picture.height);
            picker.point(x, y, false);
        }
        onWidthChanged: pan(offsetX, offsetY)
        onHeightChanged: pan(offsetX, offsetY)
        Keys.onLeftPressed: picker.nudge(-1, 0)
        Keys.onRightPressed: picker.nudge(1, 0)
        Keys.onUpPressed: picker.nudge(0, -1)
        Keys.onDownPressed: picker.nudge(0, 1)
        Keys.onReturnPressed: picker.ask(true)
        Keys.onEnterPressed: picker.ask(true)
        Keys.onSpacePressed: picker.ask(true)
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal || event.key === Qt.Key_Minus) {
                view.scaleAt(event.key === Qt.Key_Minus ? 0.5 : 2, view.width / 2, view.height / 2);
                event.accepted = true;
            }
        }

        Image {
            id: picture
            source: picker.hash ? Wallpaper.fileUrl(picker.path) + "?v=" + picker.hash : ""
            autoTransform: true
            asynchronous: true
            smooth: view.zoom * view.fit < 1
            width: implicitWidth * view.fit * view.zoom
            height: implicitHeight * view.fit * view.zoom
            x: (view.width - width) / 2 + view.offsetX
            y: (view.height - height) / 2 + view.offsetY
        }
        Repeater {
            model: picker.pins
            delegate: Item {
                id: marker
                required property var modelData
                required property int index
                visible: picker.available && !!modelData && modelData.x !== undefined
                x: picture.x + (visible ? (modelData.x + 0.5) / picker.pixelWidth * picture.width : 0)
                y: picture.y + (visible ? (modelData.y + 0.5) / picker.pixelHeight * picture.height : 0)
                Rectangle {
                    x: -11; y: -11; width: 22; height: 22; radius: 11
                    color: "transparent"; border.width: 2; border.color: "white"
                    Rectangle { anchors.fill: parent; anchors.margins: -1; color: "transparent"; border.color: "black"; radius: 12 }
                }
                Rectangle {
                    x: 8; y: -23; width: 18; height: 18; radius: 9; color: "#101216"
                    Text { anchors.centerIn: parent; text: marker.index + 1; font.pixelSize: 12; color: "white" }
                }
            }
        }
        Rectangle {
            id: cross
            visible: picker.cursorX >= 0 && view.activeFocus
            x: picture.x + (picker.cursorX + 0.5) / Math.max(1, picker.pixelWidth) * picture.width
            y: picture.y + (picker.cursorY + 0.5) / Math.max(1, picker.pixelHeight) * picture.height
            width: 0; height: 0
            Rectangle {
                anchors.centerIn: parent; width: 12; height: 12; color: "transparent"; border.color: "white"
                Rectangle { anchors.fill: parent; anchors.margins: -1; color: "transparent"; border.color: "black" }
            }
        }
        // Same decoded texture, magnified with nearest-neighbour sampling.
        // Keep the crosshair centred even when sampling a border pixel.
        Rectangle {
            visible: picker.available && picker.cursorX >= 0 && (view.activeFocus || pointer.tracking)
            x: cross.x < 126 ? view.width - width - 8 : 8
            y: 8; width: 94; height: 94; border.color: Theme.rim; color: Theme.card; clip: true
            Image {
                source: picture.source; autoTransform: true; asynchronous: true; smooth: false
                width: picker.pixelWidth * 8; height: picker.pixelHeight * 8
                x: 47 - (picker.cursorX + 0.5) * 8; y: 47 - (picker.cursorY + 0.5) * 8
            }
            Rectangle {
                anchors.centerIn: parent; width: picker.size * 8; height: width
                color: "transparent"; border.color: "white"
                Rectangle { anchors.fill: parent; anchors.margins: -1; color: "transparent"; border.color: "black" }
            }
        }
        MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: dragging ? Qt.ClosedHandCursor : Qt.CrossCursor
            property point start
            property point origin
            property bool dragging: false
            property bool tracking: false
            onExited: tracking = false
            onPressed: mouse => {
                view.forceActiveFocus();
                start = Qt.point(mouse.x, mouse.y);
                origin = Qt.point(view.offsetX, view.offsetY);
                dragging = false;
            }
            onPositionChanged: mouse => {
                tracking = true;
                if (pressed && (dragging || Math.hypot(mouse.x - start.x, mouse.y - start.y) > 4)) {
                    dragging = true;
                    view.pan(origin.x + mouse.x - start.x, origin.y + mouse.y - start.y);
                }
                picker.point(mouse.x, mouse.y, false);
            }
            onReleased: mouse => {
                if (!dragging && containsMouse)
                    picker.point(mouse.x, mouse.y, true);
                dragging = false;
            }
            onCanceled: dragging = false
            onWheel: wheel => view.scaleAt(Math.pow(1.4, wheel.angleDelta.y / 120), wheel.x, wheel.y)
        }
    }
    FocusRing { target: view; anchors.fill: view }

    Row {
        id: tools
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        spacing: 6
        enabled: picker.available
        Chip { text: "−"; onClicked: view.scaleAt(0.5, view.width / 2, view.height / 2) }
        Chip { text: "+"; onClicked: view.scaleAt(2, view.width / 2, view.height / 2) }
        Chip { text: "Fit"; onClicked: { view.zoom = 1; view.pan(0, 0); picker.cursorX = -1; picker.sample = null; } }
        Chip {
            text: picker.size === 1 ? "1 px" : "5×5 median"
            selected: picker.size === 5
            onClicked: { picker.size = picker.size === 1 ? 5 : 1; picker.ask(false); }
        }
    }
    Text {
        anchors.left: tools.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.verticalCenter: tools.verticalCenter
        textFormat: Text.PlainText
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        elide: Text.ElideRight
        color: Theme.textSoft
        text: picker.problem || (!decoder.installed || decoder.outdated ? "Update skua-helper for pixel picks"
            : picture.status === Image.Error ? "Image unavailable" : !picker.available ? "Reading pixels…"
            : picker.sample ? picker.sample.x + ", " + picker.sample.y + "   " + (picker.sample.hex || "Transparent")
                + (picker.sample.alpha > 0 && picker.sample.alpha < 255 ? "  α " + picker.sample.alpha : "")
            : picker.width >= 540 ? "Click to pick · scroll to zoom · drag to pan" : "Click to pick · scroll to zoom")
    }
}
