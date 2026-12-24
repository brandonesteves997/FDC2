import QtQuick
import E85
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H

// Parts gallery (S2): everything that can go on a theme, as live previews. Search and categories.
// Click a card to add it; drag a card onto the canvas to put it exactly there.
// S3: no Designs group (Layout and Style do that); Shapes are one card in All that opens the Shapes group;
// lamp previews show every lamp lit so the set can be seen.
Rectangle {
    id: pp
    color: S.panel
    gradient: Gradient { GradientStop { position: 0; color: S.panelTop } GradientStop { position: 1; color: S.panelBottom } }
    property string cat: "all"
    property string query: ""
    property bool gaugeSelected: false              // a gauge is selected: designs go onto it
    signal addPart(var part)                        // click
    signal applyDesign(string key)                  // click on a design
    signal dragMove(var part, real sx, real sy)     // scene position while dragging a card
    signal dragEnd(var part, real sx, real sy)
    signal dragCancel()

    readonly property var shownParts: M.galleryParts(cat, query, Studio.assets.pictures || [])
    function previewCfg(p) {
        var n = M.newItemProps(p)
        var c = { id: "pv_" + p.id, type: n.type, style: n.style, region: "free", bare: n.bare, shape: n.shape, clip: n.clip, fade: n.fade,
                  cluster: n.cluster, palette: "", cols: ({}), lim: ({}), txt: n.txt || ({}), x: 0, y: 0, w: 1, h: 1, z: 0 }
        if (n.type === "lamps") c.testlit = true           // lit, so the set can be seen (placed lamps follow the car)
        // a still value: the gallery does not follow the car (drawing 30 moving previews is slow without a graphics card)
        if (M.isGauge(n.type)) c.testv = M.limVal(c, "min", "mph") + (M.limVal(c, "max", "mph") - M.limVal(c, "min", "mph")) * 0.62
        if (n.type === "zcar") c.still = true
        if (n.fx) c.fx = n.fx
        return c
    }

    Column {
        id: head
        x: 12; y: 12; width: parent.width - 24
        spacing: S.sp3
        Row {
            spacing: S.sp2
            Text { text: "Parts"; color: S.dim; font.pixelSize: S.fsHead; font.bold: true }
            UiInfo { tip: H.tip("parts") }
        }
        // plugin trial: the kit's UiField (same box, height and tip as every other text box), with a clear button
        UiField {
            id: qf
            width: parent.width
            suffix: "   "                    // room for the clear button
            placeholder: "Search: rpm, arc, retro, lamps…"
            tip: H.tip("search")
            onEdited: pp.query = text.trim()
            Text { visible: qf.text !== ""; anchors.right: parent.right; anchors.rightMargin: S.sp3; anchors.verticalCenter: parent.verticalCenter
                   text: "✕"; color: S.dim; font.pixelSize: S.fs
                   MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: { qf.text = ""; pp.query = "" } } }
        }
        Flow {
            width: parent.width; spacing: S.sp1
            Repeater {
                model: M.categories
                Rectangle {
                    required property var modelData
                    readonly property bool on: pp.cat === modelData.k
                    height: S.ctrlH; width: ct.implicitWidth + S.sp4; radius: S.radius
                    color: on ? S.accent : (cm.pressed ? S.btnPress : (cm.containsMouse ? S.btnHover : S.btn))   // S3e: the button look
                    Text { id: ct; anchors.centerIn: parent; text: parent.modelData.n; color: parent.on ? S.bg : S.text; font.pixelSize: S.fsSmall; font.bold: parent.on }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: pp.cat = parent.modelData.k }
                    UiKey { name: parent.modelData.n || parent.modelData.k; onPress: pp.cat = parent.modelData.k }
                    UiTip { text: parent.modelData.k === "shapes" ? H.tip("shapes") : H.tip("categories"); hovered: cm.containsMouse }
                }
            }
        }
        Text {
            visible: pp.cat === "shapes"
            width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
            text: "Plain shapes: a card on its own, for panels and backgrounds. Its colour and effect are in its Card tab."
        }
        UiButton {                                   // S3g: copy a picture from the computer into the pictures folder
            visible: pp.cat === "pictures"
            icon: "+"; label: "Add from your computer"; tip: H.tip("addfile")
            onClicked: Studio.addFromComputer("pictures")
        }
    }

    GridView {
        interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
        UiScrollBar { target: grid }
        id: grid
        x: 8; anchors.top: head.bottom; anchors.topMargin: S.sp3; anchors.bottom: parent.bottom
        width: parent.width - 16
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: Math.floor(width / 2); cellHeight: Math.round(cellWidth * 0.78) + 34
        cacheBuffer: 200
        model: pp.shownParts
        delegate: Item {
            id: card
            required property var modelData
            width: grid.cellWidth; height: grid.cellHeight
            Rectangle {
                anchors.fill: parent; anchors.margins: S.sp1; radius: S.radius
                color: cma.containsMouse ? S.hover : S.row
                border.color: cma.containsMouse ? S.accent : S.line
                Rectangle {
                    id: pvBox
                    x: 6; y: 6; width: parent.width - 12; height: parent.height - 40; radius: 4
                    color: Theme.bg; clip: true
                    Image {                          // S3g: a picture card shows the picture itself
                        anchors.fill: parent; anchors.margins: 4
                        visible: card.modelData.type === "picture"
                        source: card.modelData.url || ""
                        sourceSize.width: width; sourceSize.height: height
                        fillMode: Image.PreserveAspectFit; asynchronous: true
                    }
                    WidgetHost {                     // the real widget drawing, with this card's settings
                        visible: card.modelData.type !== "picture"
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height * 1.35) - 8
                        height: Math.min(parent.height, parent.width / 1.35) - 8
                        cfg: pp.previewCfg(card.modelData)
                        enabled: false
                    }
                }
                Text { x: 8; y: parent.height - 32; width: parent.width - 16; elide: Text.ElideRight
                       text: card.modelData.n; color: S.text; font.pixelSize: S.fs }
                Text { x: 8; y: parent.height - 16; width: parent.width - 16; elide: Text.ElideRight
                       text: M.sourceNote(card.modelData, pp.cat) !== "" ? M.sourceNote(card.modelData, pp.cat) : card.modelData.h
                       color: M.sourceNote(card.modelData, pp.cat) !== "" ? S.warn : S.faint; font.pixelSize: S.fsSmall }
            }
            UiKey { anchors.margins: S.sp1; name: card.modelData.n + (card.modelData.h ? ", " + card.modelData.h : ""); onPress: card.modelData.group === true ? pp.cat = "shapes" : pp.addPart(card.modelData) }
            UiTip { text: card.modelData.group === true ? "Click to see every shape" : "Click to add, or drag onto the canvas"; hovered: cma.containsMouse && !cma.pressed }
            MouseArea {
                id: cma
                anchors.fill: parent; hoverEnabled: true
                cursorShape: Qt.OpenHandCursor
                property bool dragging: false
                property bool wasDrag: false
                property real px: 0
                property real py: 0
                onPressed: (m) => { px = m.x; py = m.y; dragging = false; wasDrag = false }
                onPositionChanged: (m) => {
                    if (!pressed || card.modelData.group === true) return            // the Shapes card opens the group
                    if (!dragging && Math.abs(m.x - px) + Math.abs(m.y - py) > 8) dragging = true
                    if (dragging) { var p = mapToItem(null, m.x, m.y); pp.dragMove(card.modelData, p.x, p.y) }
                }
                onReleased: (m) => {
                    if (dragging) { var p = mapToItem(null, m.x, m.y); dragging = false; wasDrag = true; pp.dragEnd(card.modelData, p.x, p.y) }
                }
                onCanceled: { if (dragging) { dragging = false; pp.dragCancel() } }
                onClicked: {
                    if (wasDrag) return
                    if (card.modelData.group === true) pp.cat = "shapes"
                    else pp.addPart(card.modelData)
                }
            }
        }
        Text { visible: grid.count === 0; anchors.centerIn: parent; width: parent.width - 24; wrapMode: Text.WordWrap
               horizontalAlignment: Text.AlignHCenter
               text: pp.cat === "pictures" && pp.query === "" ? "No pictures yet. Put SVG or PNG files in\n" + Studio.libraryRoot + "/pictures\nthen File > Themes and parts folder > Look again." : "Nothing matches"
               color: S.faint; font.pixelSize: S.fs }
    }
}
