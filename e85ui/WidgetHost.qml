import QtQuick

// One cell of a region: draws the card and loads the right widget for cfg.type.
// In Edit Layout mode a layer on top blocks the widget: TAP the card to choose
// what goes in it (picker opens), or use its buttons for style, size and remove.
Item {
    id: host
    property var cfg: ({})
    property var editor: null                  // edit controller from Main.qml
    readonly property bool editing: Layouts.editing && editor !== null
    readonly property bool isGauge: ["clock", "obc", "lamps", "roof", "zcar", "carplay", "volume", "gforce", "controls", "laptimer", "gear", "shape", "camera"].indexOf(cfg.type) < 0
    // S3: fx = { rot: degrees, edge: { h, v } or { split: true, l, r, t, b } (soft-edge distance, 1 = standard),
    //            card: card effect (see ShapeCard.fx) }
    readonly property var fx: cfg.fx || ({})
    readonly property string cardFx: fx.card || ""
    // S3: the card's own layers (pattern, screen effect, finish, glow and its direction), inside the card shape
    readonly property var cardLayers: ({ pat: fx.cpat || "", tex: fx.ctex || "", fin: fx.cfin || "", glow: fx.cglow || "", glowdir: fx.cglowdir || "" })
    readonly property bool hasCardLayers: !!(fx.cpat || fx.ctex || fx.cfin || fx.cglow)
    readonly property var edgeK: {
        var e = fx.edge || ({})
        function n(v) { return v !== undefined && v !== null ? Number(v) : 1 }
        if (e.split === true) return [n(e.l), n(e.r), n(e.t), n(e.b)]
        return [n(e.h), n(e.h), n(e.v), n(e.v)]
    }
    rotation: Number(fx.rot || 0)
    readonly property bool bare: cfg.type === "shape" ? false : cfg.bare === true   // free widgets: no card behind them (OEM look); a plain shape is its card
    readonly property string shape: cfg.shape !== undefined ? cfg.shape : ""
    readonly property bool clipOn: cfg.clip === true                      // content only shows inside the shape
    readonly property real fadeAmt: cfg.fade !== undefined ? cfg.fade : 0 // soft edge
    // S3: what a soft edge fades into: "" see-through (default) | "dark" | "colour" (fx.edgeCol: a theme
    // colour name such as bg or accent, or "#rrggbb")
    function toneColour(tone, col) {
        if (tone === "dark") return "#000000"
        if (!col) return Theme.bg
        if (("" + col).charAt(0) === "#") return col
        return Theme[col] !== undefined ? Theme[col] : Theme.bg
    }
    readonly property string edgeTone: fx.edgeTone || ""
    readonly property bool edgeTinted: clipOn && fadeAmt > 0.01 && edgeTone !== ""
    // gauge edge shading: cluster.vignette (soft/strong/curved), cluster.vig_tone ("" see-through | dark | colour)
    readonly property var gcl: cfg.cluster || ({})
    readonly property string vigStyle: isGauge ? (gcl.vignette || "off") : "off"
    readonly property bool vigClear: vigStyle !== "off" && (gcl.vig_tone || "") === "" && Config.shaderMask
    readonly property bool selected: editing && editor.pId === cfg.id
    readonly property real m: Math.min(width, height)
    // drive views (menu: Drive modes > View): Full shows everything, Focus keeps gauges and lamps, Reduced keeps speed and gear. Only on the real stage.
    readonly property bool realStage: editor !== null && !Layouts.editing && !Layouts.styling
    readonly property bool viewShown: !realStage || Config.driveView === "full"
        || (Config.driveView === "focus" ? ["rpm", "speed", "coolant", "oil", "fuel", "volt", "throttle", "boost", "gforce", "lamps", "gear", "laptimer"].indexOf(cfg.type) >= 0
                                         : ["speed", "gear"].indexOf(cfg.type) >= 0)
    opacity: viewShown ? 1 : 0
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.InOutQuad } }
    // optional (menu: Drive modes > Shrink dials with CarPlay): dials get smaller while a phone is projecting
    transformOrigin: Item.Center
    scale: (realStage && Config.shrinkDials && Projection.connected && isGauge) ? 0.72 : 1
    Behavior on scale { NumberAnimation { duration: 400; easing.type: Easing.InOutQuad } }
    // S3e: corner rounding per item (fx.radius, 0..3); not set = the theme's
    readonly property real rad: fx.radius !== undefined && fx.radius !== null && fx.radius !== "" ? Number(fx.radius) : Theme.radius
    // S3e: content size (fx.cscale, 0.5..2): the drawing grows or shrinks inside its card; the card stays the same,
    // and a hard card edge still cuts off whatever reaches past it
    readonly property real cscale: fx.cscale !== undefined && fx.cscale !== null && fx.cscale !== "" ? Math.max(0.3, Math.min(3, Number(fx.cscale))) : 1
    readonly property real cr: Math.min(m * 0.5, m * 0.06 * rad)

    Rectangle {                                // soft shadow (light themes)
        visible: !host.bare && host.shape === "" && Theme.shadow.a > 0
        y: host.m * 0.03
        width: host.width; height: host.height
        radius: host.cr
        color: Theme.shadow
    }
    // info text (clock, trip info) is kept inside the card shape: slanted, pointed and rounded
    // edges would otherwise cut into the text
    // the card shape's point, adjustable per item (Edit > Edge > Shape peak)
    readonly property var sadj: cfg.shapeadj || ({})
    readonly property var adjPts: sadj.pts || []
    readonly property real adjSize: sadj.size > 0 ? sadj.size : 1
    readonly property bool adjSmooth: sadj.smooth === true
    readonly property real adjTs: sadj.ts !== undefined ? sadj.ts : 0
    readonly property real adjTip: sadj.tip !== undefined ? sadj.tip : 0.5
    readonly property real adjTe: sadj.te !== undefined ? sadj.te : 1
    readonly property bool isInfo: cfg.type === "clock" || cfg.type === "obc"
    readonly property bool textFit: isInfo && !bare && shape !== "" && cfg.tfit !== false
    readonly property var inset: textFit ? shapeInset(shape, width, height).map(function(v) { return adjPts.length >= 6 ? 0 : v * adjSize }) : [0, 0, 0, 0]   // left, right, top, bottom (px)
    function shapeInset(sh, w, h) {
        var k = Math.min(h * 0.3, w * 0.18), m = Math.min(w, h)
        switch (sh) {
        case "slant": case "slantr": k = Math.min(h * 0.45, w * 0.2); return [k, k, 0, 0]
        case "notch": case "notchr": return [k * 0.6, k * 0.6, k * 0.3, k * 0.3]
        case "pod": return [k * 0.8, k * 0.8, 0, 0]
        case "podv": var kv = Math.min(h * 0.18, w * 0.3); return [0, 0, kv * 0.8, kv * 0.8]
        case "chevr": return [0, Math.min(w * 0.3, h * 0.5), 0, 0]
        case "chevl": return [Math.min(w * 0.3, h * 0.5), 0, 0, 0]
        case "cap": var rc = Math.min(w * 0.5, h * 0.35); return [rc * 0.3, rc * 0.3, rc * 0.5, 0]
        case "cup": var ru = Math.min(w * 0.5, h * 0.35); return [ru * 0.3, ru * 0.3, 0, ru * 0.5]
        case "diamond": return [w * 0.25, w * 0.25, h * 0.25, h * 0.25]
        case "oval": return [w * 0.14, w * 0.14, h * 0.14, h * 0.14]
        case "halfl": return [Math.min(h / 2, w * 0.9) * 0.5, 0, 0, 0]
        case "halfr": return [0, Math.min(h / 2, w * 0.9) * 0.5, 0, 0]
        case "vcutr": return [0, Math.min(w * 0.4, h * 0.5), 0, 0]
        case "vcutl": return [Math.min(w * 0.4, h * 0.5), 0, 0, 0]
        case "pill": return [m * 0.3, m * 0.3, 0, 0]
        }
        return [0, 0, 0, 0]
    }

    // this item's own card colours (Edit > Look > This item's colours): only used while "Colours follow the theme" is off
    readonly property bool ownCard: (cfg.palette || "") !== "" && cfg.cols !== undefined && cfg.cols !== null
    readonly property color cardFill: ownCard && cfg.cols.card !== undefined ? cfg.cols.card : Theme.card
    readonly property color cardLine: ownCard && cfg.cols.cardBorder !== undefined ? cfg.cols.cardBorder : Theme.cardBorder
    // the card and the content live in one layer so the edge fade dissolves BOTH into whatever is behind the tile
    Item {
        id: faceLayer
        anchors.fill: parent
    Item {                                     // S3: the card on its own layer, so a gauge and its card can fade differently
        id: cardLayer
        anchors.fill: parent
    ShapeCard {                                // OEM-style card shapes (slant, pod, pill, notch ...)
        cornerScale: host.rad
        adjPts: host.adjPts; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
        visible: !host.bare && (host.shape !== "" || host.cardFx !== "" || host.hasCardLayers)
        fx: host.cardFx
        layers: host.cardLayers
        anchors.fill: parent
        shape: host.shape
        fill: host.cardFill
        stroke: Theme.outlines ? host.cardLine : "transparent"
    }
    Rectangle {
        visible: !host.bare && host.shape === "" && host.cardFx === "" && !host.hasCardLayers
        anchors.fill: parent
        radius: host.cr
        color: host.cardFill
        border.color: host.cardLine
        border.width: Theme.outlines ? 1 : 0
    }
    ShapeCard {                                // S3: gauge card edge fading into a colour: on the card only, under the gauge
        cornerScale: host.rad
        visible: host.edgeTinted && host.isGauge
        anchors.fill: parent
        tint: true
        shape: host.shape === "" ? "rect" : host.shape
        adjPts: host.adjPts; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
        fade: host.fadeAmt
        edgeK: host.edgeK
        maskColor: host.toneColour(host.edgeTone, host.fx.edgeCol)
    }
    }

    Loader {
        id: contentLoader
        readonly property real pad: host.bare ? host.m * 0.01 : host.m * (0.04 + 0.012 * host.rad)
        anchors.fill: parent
        anchors.leftMargin: pad + host.inset[0]
        anchors.rightMargin: pad + host.inset[1]
        anchors.topMargin: pad + host.inset[2]
        anchors.bottomMargin: pad + host.inset[3]
        transform: Scale { origin.x: contentLoader.width / 2; origin.y: contentLoader.height / 2; xScale: host.cscale; yScale: host.cscale }
        sourceComponent: {
            switch (host.cfg.type) {
            case "lamps": return lampsC
            case "roof": return roofC
            case "zcar": return zcarC
            case "carplay": return carplayC
            case "volume": return volumeC
            case "gforce": return gforceC
            case "laptimer": return lapC
            case "gear": return gearC
            case "controls": return controlsC
            case "clock":
            case "obc": return infoC
            case "shape": return null                     // S3: a plain shape: just the card
            case "camera": return cameraC                 // S3: the rear camera picture, always on
            default: return gaugeC
            }
        }
    }

    }

    // ---- S3: see-through edges (need the compiled shader, Config.shaderMask) ----
    // Most items: the card and what is inside fade together into whatever is behind the tile (card Edge).
    // Gauges: two layers. The card fades by its own Edge setting; the gauge is only cut to the card's shape
    // (hard) and fades by its own Edge shading, following the dial's outline, so a gauge can fade inside a
    // solid card or the card can fade while the gauge stays crisp.
    readonly property bool wholeMask: !isGauge && clipOn && Config.shaderMask
    readonly property bool cardMask: isGauge && clipOn && Config.shaderMask
    readonly property bool gaugeMask: isGauge && (clipOn || vigClear) && Config.shaderMask
    readonly property bool anyMask: wholeMask || cardMask || gaugeMask
    readonly property rect tileRect: Qt.rect(0, 0, width, height)

    // the mask pictures (drawn hidden, used by the shader)
    ShapeCard {                                // the card shape with its soft edge
        cornerScale: host.rad
        id: alphaCard
        visible: host.wholeMask || host.cardMask
        width: host.width; height: host.height
        alphaMask: true
        shape: host.shape === "" ? "rect" : host.shape
        adjPts: host.adjPts; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
        fade: host.edgeTinted ? 0 : host.fadeAmt     // a coloured edge keeps a hard shape; the colour band does the fade
        edgeK: host.edgeK
    }
    ShaderEffectSource { id: alphaCardSrc; visible: false; live: true; hideSource: true
                         sourceItem: (host.wholeMask || host.cardMask) ? alphaCard : null; sourceRect: host.tileRect }
    ShapeCard {                                // the card shape, hard (a gauge is cut to it), or all shown when not cut
        cornerScale: host.rad
        id: hardCard
        visible: host.gaugeMask
        width: host.width; height: host.height
        alphaMask: true
        fullRect: !host.clipOn
        shape: host.shape === "" ? "rect" : host.shape
        adjPts: host.adjPts; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
        fade: 0
        edgeK: host.edgeK
    }
    ShaderEffectSource { id: hardCardSrc; visible: false; live: true; hideSource: true
                         sourceItem: host.gaugeMask ? hardCard : null; sourceRect: host.tileRect }
    EdgeShade {                                // the dial's own edge, taken away (see-through Edge shading)
        id: vigAlpha
        visible: host.gaugeMask
        width: host.width; height: host.height
        alphaOut: true
        style: host.vigClear ? host.vigStyle : "off"
        cl: host.gcl
        offX: contentLoader.x; offY: contentLoader.y
        faceW: contentLoader.width; faceH: contentLoader.height
        faceShape: contentLoader.item && contentLoader.item.bgShape !== undefined ? contentLoader.item.bgShape : "box"
        pathFn: contentLoader.item && contentLoader.item.regionPath !== undefined
                ? function (c, w, h) { contentLoader.item.regionPath(c, w, h, false) } : null
    }
    ShaderEffectSource { id: vigSrc; visible: false; live: true; hideSource: true
                         sourceItem: host.gaugeMask ? vigAlpha : null; sourceRect: host.tileRect }
    Rectangle { id: allWhite; visible: host.anyMask; width: host.width; height: host.height; color: "#FFFFFF" }
    ShaderEffectSource { id: whiteSrc; visible: false; live: true; hideSource: true
                         sourceItem: host.anyMask ? allWhite : null; sourceRect: host.tileRect }

    // what gets faded
    ShaderEffectSource { id: wholeSrc; visible: false; live: true; hideSource: host.wholeMask
                         sourceItem: host.wholeMask ? faceLayer : null; sourceRect: host.tileRect }
    ShaderEffectSource { id: cardSrc; visible: false; live: true; hideSource: host.cardMask
                         sourceItem: host.cardMask ? cardLayer : null; sourceRect: host.tileRect }
    ShaderEffectSource { id: gaugeSrc; visible: false; live: true; hideSource: host.gaugeMask
                         sourceItem: host.gaugeMask ? contentLoader : null
                         sourceRect: Qt.rect(-contentLoader.x, -contentLoader.y, host.width, host.height) }   // the whole tile, in the gauge's own place
    Component {
        id: maskFx
        ShaderEffect {
            property variant source
            property variant maskTex
            property variant vigTex
            fragmentShader: "qrc:/shaders/shapemask.frag.qsb"
        }
    }
    Loader { active: host.wholeMask; width: host.width; height: host.height; z: 5; sourceComponent: maskFx
             onLoaded: { item.source = wholeSrc; item.maskTex = alphaCardSrc; item.vigTex = whiteSrc } }
    Loader { active: host.cardMask; width: host.width; height: host.height; z: 4; sourceComponent: maskFx
             onLoaded: { item.source = cardSrc; item.maskTex = alphaCardSrc; item.vigTex = whiteSrc } }
    Loader { active: host.gaugeMask; width: host.width; height: host.height; z: 5; sourceComponent: maskFx
             onLoaded: { item.source = gaugeSrc; item.maskTex = hardCardSrc; item.vigTex = vigSrc } }

    ShapeCard {                                // fallback: opaque cover outside the shape
        cornerScale: host.rad
        visible: host.clipOn && !Config.shaderMask
        anchors.fill: parent
        z: 5
        mask: true
        shape: host.shape === "" ? "rect" : host.shape
        adjPts: host.adjPts; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
        fade: host.edgeTinted ? 0 : host.fadeAmt
        edgeK: host.edgeK
        maskColor: Theme.bg
    }
    ShapeCard {                                // S3: edge fade into a colour (or Darken): a band inside the shape edge (gauges: on the card layer)
        cornerScale: host.rad
        visible: host.edgeTinted && !host.isGauge
        anchors.fill: parent
        z: 6
        tint: true
        shape: host.shape === "" ? "rect" : host.shape
        adjPts: host.adjPts; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
        fade: host.fadeAmt
        edgeK: host.edgeK
        maskColor: host.toneColour(host.edgeTone, host.fx.edgeCol)
    }

    Component { id: gaugeC; Gauge { anchors.fill: parent; cfg: host.cfg } }
    Component { id: lampsC; TellTales { anchors.fill: parent; cfg: host.cfg } }
    Component { id: roofC; RoofPanel { anchors.fill: parent; cfg: host.cfg } }
    Component { id: carplayC; CarPlayPanel { anchors.fill: parent; cfg: host.cfg } }
    Component { id: zcarC; ZCar { anchors.fill: parent; cfg: host.cfg } }
    Component { id: volumeC; VolumeWidget { anchors.fill: parent; cfg: host.cfg } }
    Component { id: controlsC; Controls { anchors.fill: parent; cfg: host.cfg } }
    Component { id: lapC; LapTimer { anchors.fill: parent; cfg: host.cfg } }
    Component { id: gearC; GearIndicator { anchors.fill: parent; cfg: host.cfg } }
    Component { id: gforceC; GForce { anchors.fill: parent; cfg: host.cfg } }
    Component { id: infoC; InfoText { anchors.fill: parent; cfg: host.cfg } }
    Component { id: cameraC; CameraView { anchors.fill: parent } }

    // ---------------------------------------------------------------- edit layer
    Item {
        id: editLayer
        visible: host.editing
        anchors.fill: parent
        z: 20

        Rectangle {
            anchors.fill: parent
            radius: host.cr
            color: Theme.veil
            border.color: Theme.accent
            border.width: host.selected ? 5 : 2
        }

        // tap = open the "what goes in this card?" picker
        MouseArea {
            anchors.fill: parent
            onClicked: { if (host.editor) host.editor.pickCard(host.cfg) }
        }

        // what this card is + a hint
        Column {
            anchors.centerIn: parent
            width: parent.width * 0.8
            spacing: host.m * 0.02
            FitText {
                width: parent.width
                height: Math.min(host.height * 0.28, host.editor ? host.editor.unit * 0.07 : 20)
                horizontalAlignment: Text.AlignHCenter
                color: Theme.text
                font.bold: true
                text: host.cfg.type + (host.isGauge ? "  (" + host.cfg.style + ")" : "")
            }
            FitText {
                width: parent.width
                height: Math.min(host.height * 0.18, host.editor ? host.editor.unit * 0.045 : 14)
                horizontalAlignment: Text.AlignHCenter
                color: Theme.dimText
                text: "tap to change"
            }
        }

        // per-card buttons
        Flow {
            anchors { right: parent.right; top: parent.top; margins: host.editor ? host.editor.unit * 0.01 : 2 }
            width: parent.width - 2 * (host.editor ? host.editor.unit * 0.01 : 2)
            layoutDirection: Qt.RightToLeft
            spacing: host.editor ? host.editor.unit * 0.01 : 2
            readonly property real bh: host.editor ? host.editor.unit * 0.055 : 20
            ActionButton {
                visible: host.cfg.region === "free"
                width: parent.bh * 2; height: parent.bh
                label: host.bare ? "card" : "bare"
                onClicked: { var id = host.cfg.id; Qt.callLater(function() { Layouts.toggleBare(id) }) }
            }
            ActionButton {
                visible: host.cfg.region === "free"
                width: parent.bh; height: parent.bh; label: "<"
                onClicked: { var id = host.cfg.id; Qt.callLater(function() { Layouts.nudgeWidget(id, -0.02, 0) }) }
            }
            ActionButton {
                visible: host.cfg.region === "free"
                width: parent.bh; height: parent.bh; label: "^"
                onClicked: { var id = host.cfg.id; Qt.callLater(function() { Layouts.nudgeWidget(id, 0, -0.02) }) }
            }
            ActionButton {
                visible: host.cfg.region === "free"
                width: parent.bh; height: parent.bh; label: "v"
                onClicked: { var id = host.cfg.id; Qt.callLater(function() { Layouts.nudgeWidget(id, 0, 0.02) }) }
            }
            ActionButton {
                visible: host.cfg.region === "free"
                width: parent.bh; height: parent.bh; label: ">"
                onClicked: { var id = host.cfg.id; Qt.callLater(function() { Layouts.nudgeWidget(id, 0.02, 0) }) }
            }
            ActionButton {
                visible: host.isGauge
                width: parent.bh * 3; height: parent.bh
                label: host.cfg.style || ""
                onClicked: { var id = host.cfg.id; Qt.callLater(function() { Layouts.cycleStyle(id) }) }
            }
            ActionButton {
                width: parent.bh; height: parent.bh; label: "-"
                onClicked: { var id = host.cfg.id; Qt.callLater(function() { Layouts.resizeWidget(id, -0.5) }) }
            }
            ActionButton {
                width: parent.bh; height: parent.bh; label: "+"
                onClicked: { var id = host.cfg.id; Qt.callLater(function() { Layouts.resizeWidget(id, 0.5) }) }
            }
            ActionButton {
                width: parent.bh; height: parent.bh; label: "X"; danger: true
                onClicked: {
                    var id = host.cfg.id
                    if (host.editor) host.editor.close()
                    Qt.callLater(function() { Layouts.removeWidget(id) })
                }
            }
        }
    }
}
