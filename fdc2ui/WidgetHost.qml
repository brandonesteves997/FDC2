// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Window
import "Tilt.js" as Tilt
import "Speeds.js" as Speeds
import "PartKit.js" as Kit
import "Materials.js" as Mat
import "CardLayers.js" as CL
import "Fonts.js" as Fonts
import "Scenes.js" as Scenes

// One cell of a region: draws the card and loads the right widget for cfg.type.
// In Edit Layout mode a layer on top blocks the widget: TAP the card to choose
// what goes in it (picker opens), or use its buttons for style, size and remove.
Item {
    id: host
    property var cfg: ({})
    property bool go: true                                      // false = not its turn yet while FDC2 starts (HeadUnitScreen > built)
    readonly property Item content: contentLoader.item          // the Studio reads where its pieces are (partRects)
    property var editor: null                  // edit controller from Main.qml
    readonly property bool editing: Layouts.editing && editor !== null
    readonly property bool isGauge: ["clock", "obc", "lamps", "roof", "zcar", "carplay", "volume", "music", "gforce", "visual", "custom", "controls", "laptimer", "gear", "dtc", "shape", "camera", "picture", "line", "scene", "cog", "label", "menu"].indexOf(cfg.type) < 0
    // S3: fx = { rot: degrees, edge: { h, v } or { split: true, l, r, t, b } (soft-edge distance, 1 = standard),
    //            card: card effect (see ShapeCard.fx) }
    readonly property var fx: cfg.fx || ({})
    readonly property string cardFx: fx.card || (matOn && !Config.materials ? Mat.plainFx(fx.mat) : "")
    // what the card is made of (fx.mat, fx.rim, fx.frame ...; Materials.js, MaterialCard.qml): it takes the place of the flat fill
    readonly property var matDef: Mat.get(fx.mat || "")
    readonly property bool matOn: !bare && (matDef !== null || (fx.rim || "") !== "" || fx.frame === true)
    readonly property bool matShown: matOn && Config.materials
    readonly property bool plainFrame: matOn && !matShown && fx.frame === true        // only a frame, without its shader: a line round nothing
    readonly property string itemFont: Theme.fonts[gcl.font || ""] || Fonts.family(gcl.font || "")          // the item's lettering (FitText, KitText and the gauges ask for it)
    function ownCol(k, d) { var c = ownCard ? cfg.cols || ({}) : ({}); return c[k] !== undefined ? c[k] : d }
    // the colours of the card's own layers, when the item has its own (Colours tab)
    readonly property var cardInks: { var r = {}, m = { pat: "cPat", sky: "cPatSky", sun: "cPatSun", tex: "cTex", fin: "cFin", vig: "cVig", glass: "cGlass", glow: "cGlow", shim: "cShim" }
                                      if (ownCard) for (var k in m) if ((cfg.cols || ({}))[m[k]] !== undefined) r[k] = cfg.cols[m[k]]
                                      return r }
    // S3: the card's own layers (pattern, screen effect, finish, glow and its direction), inside the card shape
    // S3g: plus the card's own pattern size and strength, glass reflection, edge shading and moving light sweep
    readonly property var cardLayers: ({ pat: fx.cpat || "", tex: fx.ctex || "", fin: fx.cfin || "", glow: fx.cglow || "", glowdir: fx.cglowdir || "",
                                         pscale: fx.cpat_scale !== undefined && fx.cpat_scale !== "" ? Number(fx.cpat_scale) : 1,
                                         pamt: fx.cpat_amt !== undefined && fx.cpat_amt !== "" ? Number(fx.cpat_amt) : 1,
                                         glass: fx.cglass || "", vig: fx.cvig || "",
                                         vigamt: fx.cvig_amt !== undefined && fx.cvig_amt !== "" ? Number(fx.cvig_amt) : 1,
                                         shim: fx.cshim || "" })
    // the order of the card's layers was changed (Card tab > Layers in this card): each is then drawn on its own, in that order
    readonly property bool layered: !bare && CL.custom(fx)
    readonly property real cardPad: { var out = ["out", "both"].indexOf(fx.cglowdir || "") >= 0 && !!fx.cglow; return matShown ? 0 : Math.max(1, out ? Math.min(width, height) * 0.08 : 0) }
    readonly property bool hasCardLayers: !!(fx.cpat || fx.ctex || fx.cfin || fx.cglow || fx.cglass || fx.cvig || fx.cshim)
    // S3g: the card's own start-up ("" none | fade | grow | drop) and 3D tilt (degrees: left / right, up / down)
    readonly property string cardStart: fx.cstart || ""
    // S3v: the card no longer tilts on its own: the whole item does (below), so this stays 0
    readonly property real cardTiltY: 0
    // S3v: 3D tilt for every item, around its centre: turn left/right and tilt up/down (Card tab > 3D tilt; Tilt.js).
    // The app window too: Android lays the app onto the same four corners (AppBox.qml > corners, AppWindow.java > Lean).
    readonly property var tiltA: Tilt.angles(cfg)
    readonly property var tiltQ: Tilt.quad(cfg)          // laid onto four corners instead
    readonly property bool tilted: tiltQ !== null || tiltA[0] !== 0 || tiltA[1] !== 0
    readonly property real tiltPad: Math.max(4, Math.min(width, height) * 0.06)
    // drawn flat first, then leaned, so its edges stay smooth (a clear margin round it, squeezed back to size)
    layer.enabled: tilted
    layer.smooth: true
    layer.sourceRect: Qt.rect(-tiltPad, -tiltPad, width + 2 * tiltPad, height + 2 * tiltPad)
    // Movement (fx.mv, Moves.js): the whole item turns, slides, grows ... with the car
    readonly property bool mvOn: (fx.mv || ({})).does !== undefined && fx.mv.does !== "" && !Config.reduceMotion && cfg.id !== "tile" && cfg.type !== "carplay"
    Loader { id: mvL; active: host.mvOn; sourceComponent: Mover { hold: host.editor !== null && Vehicle.rpm < 1 && Vehicle.speedMph < 1; mv: host.fx.mv; w: host.width; h: host.height } }
    readonly property var mvI: mvL.item
    transform: (tilted ? [tiltFit, tiltM] : []).concat(mvOn ? [mvGrow, mvTurn, mvMove] : [])
    Scale { id: mvGrow; origin.x: host.width / 2; origin.y: host.height / 2; xScale: host.mvI ? host.mvI.size : 1; yScale: xScale }
    Rotation { id: mvTurn; origin.x: host.width / 2; origin.y: host.height / 2; angle: host.mvI ? host.mvI.turn : 0 }
    Translate { id: mvMove; x: host.mvI ? host.mvI.dx : 0; y: host.mvI ? host.mvI.dy : 0 }
    Scale { id: tiltFit; origin.x: host.width / 2; origin.y: host.height / 2
            xScale: host.width > 0 ? (host.width + 2 * host.tiltPad) / host.width : 1
            yScale: host.height > 0 ? (host.height + 2 * host.tiltPad) / host.height : 1 }
    Matrix4x4 { id: tiltM; matrix: host.tiltQ !== null ? Tilt.quadMatrix(Qt, host.width, host.height, host.tiltQ) : Tilt.matrix(Qt, host.width, host.height, host.tiltA[0], host.tiltA[1]) }
    property real cardOp: 1
    property real cardSc: 1
    property real cardDy: 0
    function playCardStart() {
        cardIntro.stop(); cardOp = 1; cardSc = 1; cardDy = 0
        if (cardStart === "") return
        cardOp = 0; cardSc = cardStart === "grow" ? 0.82 : 1; cardDy = cardStart === "drop" ? -height * 0.18 : 0
        cardIntro.start()
    }
    onCardStartChanged: playCardStart()
    readonly property var cardStartTick: fx.cstartk || 0          // the Studio's Play button
    onCardStartTickChanged: if (cardStartTick) playCardStart()
    Component.onCompleted: if (cardStart !== "") playCardStart()
    Timer {                                                    // S3g: Studio thumbnails play the card's start-up over and over
        running: host.cfg.cardloop === true && host.cardStart !== "" && host.visible
        interval: 2600; repeat: true
        onTriggered: host.playCardStart()
    }
    ParallelAnimation {
        id: cardIntro
        NumberAnimation { target: host; property: "cardOp"; to: 1; duration: 900; easing.type: Easing.OutCubic }
        NumberAnimation { target: host; property: "cardSc"; to: 1; duration: 900; easing.type: Easing.OutBack }
        NumberAnimation { target: host; property: "cardDy"; to: 0; duration: 900; easing.type: Easing.OutBounce }
    }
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
    readonly property bool viewShown: !realStage || cfg.type === "menu" || Config.driveView === "full"
        || (Config.driveView === "focus" ? ["rpm", "speed", "coolant", "oil", "fuel", "volt", "throttle", "boost", "gforce", "lamps", "gear", "laptimer"].indexOf(cfg.type) >= 0
                                         : ["speed", "gear"].indexOf(cfg.type) >= 0)
    opacity: viewShown ? 1 : 0
    visible: opacity > 0.01
    // S3m: the readings this item needs; when the car data source (CAN bus or OBD-II) cannot give one, the item
    // greys out (its numbers show dashes) so the theme keeps its layout on both
    readonly property var needs: {
        var t = cfg.type, c = cfg.cluster || ({})
        if (isGauge) return [t]
        if (t === "roof") return ["top"]
        if (Kit.styled(t, c) && t !== "music") return t === "gear" ? ["gear"] : []       // its own dashes and words say what is missing
        if (t === "obc") return ["obc"]
        if (t === "gforce" || t === "gear" || t === "dtc") return [t]
        if (t === "controls") return c.group === "roof" ? ["top"] : (c.group === "window" ? ["windows"] : [])
        return []
    }
    // S3n: the OBD reader asks the car only for the readings the items on screen need right now
    // and how quickly: the item's Read speed (Data tab), else its standard
    readonly property var polls: Speeds.reads(cfg, cfg.type === "custom" && CodeWidgets.stamp >= 0 ? (CodeWidgets.info(gcl.wid || "").reads || []) : [])
    readonly property int pollSpeed: Speeds.SPEEDS.indexOf(Speeds.speed(cfg, Vehicle, polls))
    // (the second screen's cluster has its own window: hidden, it asks for nothing)
    readonly property var pollNow: (visible && Window.visibility !== Window.Hidden && viewShown && Vehicle.source === "obd") ? polls : []
    onPollNowChanged: Vehicle.want("" + host, pollNow, pollSpeed)
    onPollSpeedChanged: Vehicle.want("" + host, pollNow, pollSpeed)
    Component.onDestruction: Vehicle.want("" + host, [])
    readonly property bool noData: {
        var a = Vehicle.avail
        for (var i = 0; i < needs.length; ++i)
            if (a[needs[i]] === false) return true
        return false
    }
    Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.InOutQuad } }
    // optional (menu: Drive modes > Shrink dials with a phone connected): dials get smaller while a phone is projecting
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
        visible: !host.bare && !host.matShown && host.shape === "" && Theme.shadow.a > 0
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
    readonly property bool isInfo: (cfg.type === "clock" || cfg.type === "obc") && !Kit.styled(cfg.type, gcl)
    // S3u: the gauges that are text in a box (digital, text, minimal, graph, a bar lying down) keep inside a card shape too:
    // their numbers used to run out over a slanted or rounded card's edges
    readonly property bool boxGauge: ["digital", "text", "minimal", "spark"].indexOf(cfg.style || "") >= 0
                                     || (["bar", "segments"].indexOf(cfg.style || "") >= 0 && !((cfg.cluster || {}).barup === true))
    readonly property bool textFit: (isInfo || boxGauge || cfg.type === "controls") && !bare && shape !== "" && cfg.tfit !== false
    // S3u: buttons need less room than text: half the inset keeps them clear of a slant's edges at their middle
    readonly property real insetK: cfg.type === "controls" ? 0.55 : 1
    // the card's outline flipped (Flip across, Flip over). An outline with points of its own is flipped by its points instead
    readonly property bool flipX: fx.flipx === true && adjPts.length < 6
    readonly property bool flipY: fx.flipy === true && adjPts.length < 6
    function turned(i) { return [i[flipX ? 1 : 0], i[flipX ? 0 : 1], i[flipY ? 3 : 2], i[flipY ? 2 : 3]] }
    readonly property var inset: textFit ? turned(shapeInset(shape, width, height)).map(function(v) { return adjPts.length >= 6 ? 0 : v * adjSize * host.insetK }) : [0, 0, 0, 0]   // left, right, top, bottom (px)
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
        // S3u: the other shapes keep text off their cut corners and narrow ends too
        case "octagon": return [m * 0.15, m * 0.15, m * 0.08, m * 0.08]
        case "chamfer": return [m * 0.07, m * 0.07, m * 0.04, m * 0.04]
        case "trapup": var ku = Math.min(w * 0.22, h * 0.6); return [ku * 0.6, ku * 0.6, 0, 0]
        case "trapdown": var kd = Math.min(w * 0.22, h * 0.6); return [kd * 0.6, kd * 0.6, 0, 0]
        case "triangle": return [w * 0.25, w * 0.25, h * 0.4, 0]
        case "shield": return [m * 0.08, m * 0.08, 0, h * 0.18]
        case "tab": return [0, 0, Math.min(h * 0.28, w * 0.2), 0]
        case "ticket": var rt = Math.min(h * 0.22, w * 0.12); return [rt * 0.8, rt * 0.8, 0, 0]
        }
        return [0, 0, 0, 0]
    }

    // this item's own card colours (Edit > Look > This item's colours): only used while "Colours follow the theme" is off
    readonly property bool ownCard: (cfg.palette || "") !== "" && cfg.cols !== undefined && cfg.cols !== null
    // a gauge's colour sweep can take in its card: the outline whole, the fill as a wash
    readonly property string inkLine: isGauge && contentLoader.item && contentLoader.item.cardLineInk ? contentLoader.item.cardLineInk : ""
    readonly property string inkFill: isGauge && contentLoader.item && contentLoader.item.cardFillInk ? contentLoader.item.cardFillInk : ""
    readonly property color cardOwn: ownCard && (cfg.cols || ({})).card !== undefined ? cfg.cols.card : matDef ? fx.mat_col || matDef.col : Theme.card
    readonly property color cardFill: { if (inkFill === "") return cardOwn; var a = Qt.lighter(inkFill, 1.0), b = cardOwn; return Qt.rgba(b.r * 0.6 + a.r * 0.4, b.g * 0.6 + a.g * 0.4, b.b * 0.6 + a.b * 0.4, Math.max(b.a, 0.5)) }
    readonly property color cardLine: inkLine !== "" ? inkLine : ownCard && cfg.cols.cardBorder !== undefined ? cfg.cols.cardBorder : Theme.cardBorder
    // the card and the content live in one layer so the edge fade dissolves BOTH into whatever is behind the tile
    Item {
        id: faceLayer
        anchors.fill: parent
        opacity: host.mvI ? host.mvI.show : 1
    Item {                                     // S3: the card on its own layer, so a gauge and its card can fade differently
        id: cardLayer
        anchors.fill: parent
        opacity: host.cardOp                                    // S3g: the card's own start-up and tilt (only the card moves)
        transform: [ Scale { origin.x: cardLayer.width / 2; origin.y: cardLayer.height / 2               // the layer's picture is squeezed into the box: back to full size
                             xScale: host.cardTiltY !== 0 && cardLayer.width > 0 ? (cardLayer.width + 2 * cardLayer.tiltPad) / cardLayer.width : 1
                             yScale: host.cardTiltY !== 0 && cardLayer.height > 0 ? (cardLayer.height + 2 * cardLayer.tiltPad) / cardLayer.height : 1 },
                     Scale { origin.x: cardLayer.width / 2; origin.y: cardLayer.height / 2; xScale: host.cardSc; yScale: host.cardSc },
                     Translate { y: host.cardDy },
                     Rotation { origin.x: cardLayer.width / 2; origin.y: cardLayer.height / 2; axis.x: 0; axis.y: 1; axis.z: 0; angle: host.cardTiltY } ]
        // drawn flat first, then leaned, so the shape's edges stay smooth (room kept for an outward glow)
        layer.enabled: host.cardTiltY !== 0
        layer.smooth: true
        readonly property real tiltPad: Math.max(4, Math.min(width, height) * 0.12)
        layer.sourceRect: Qt.rect(-tiltPad, -tiltPad, width + 2 * tiltPad, height + 2 * tiltPad)
    ShapeCard {                                // the outline of a card made of a material: the shader reads it
        id: matShape
        visible: false; anchors.fill: parent; alphaMask: true; cornerScale: host.rad
        shape: host.shape === "" ? "rect" : host.shape
        adjPts: host.adjPts; flipX: host.flipX; flipY: host.flipY; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
    }
    Loader {
        anchors.fill: parent; active: host.matShown
        sourceComponent: MaterialCard {
            mask: matShape; fx: host.fx; col: host.cardFill
            rimCol: host.ownCol("matRim", Mat.rimCol(host.fx)); fixCol: host.ownCol("matFix", "#B9BEC6"); threadCol: host.ownCol("matThread", Theme.accent)
            sway: host.fx.lamp_move === true && !Config.reduceMotion && host.cfg.id !== "tile" ? Math.round(Vehicle.gLat * 70) : 0
            Behavior on sway { NumberAnimation { duration: 260 } }
        }
    }
    ShapeCard {                                // OEM-style card shapes (slant, pod, pill, notch ...)
        cornerScale: host.rad
        adjPts: host.adjPts; flipX: host.flipX; flipY: host.flipY; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
        visible: !host.bare && (host.matShown ? host.hasCardLayers || host.fx.cardpic !== undefined
                                               : host.plainFrame || host.shape !== "" || host.cardFx !== "" || host.hasCardLayers || host.fx.grad !== undefined || host.fx.cardpic !== undefined)
        fx: host.matShown || host.plainFrame ? "" : host.cardFx
        grad: host.matShown || host.plainFrame ? null : host.fx.grad || null                // S3g: the card's own gradient (Card tab)
        pic: host.layered ? null : host.fx.cardpic || null              // S3g: the card's own picture (Card tab)
        layers: host.layered ? ({}) : host.cardLayers
        inks: host.cardInks
        fixPad: host.layered ? host.cardPad : -1
        anchors.fill: parent
        shape: host.shape
        fill: host.matShown || host.plainFrame ? "transparent" : host.matOn && host.fx.mat === "glass" ? Qt.alpha(host.cardFill, 0.14) : host.cardFill             // over a material only its effects are drawn; glass is see-through without its shader too
        stroke: host.plainFrame ? host.ownCol("matRim", Mat.rimCol(host.fx)) : Theme.outlines && !host.matShown ? host.cardLine : "transparent"
    }
    Rectangle {
        visible: !host.bare && !host.matShown && !host.plainFrame && host.shape === "" && host.cardFx === "" && !host.hasCardLayers
        anchors.fill: parent
        radius: host.cr
        color: host.cardFill
        border.color: host.cardLine
        border.width: Theme.outlines ? 1 : 0
    }
    Repeater { model: host.layered ? CL.split(host.fx, false) : []; delegate: cardPartC }
    ShapeCard {                                // S3: gauge card edge fading into a colour: on the card only, under the gauge
        cornerScale: host.rad
        visible: host.edgeTinted && host.isGauge
        anchors.fill: parent
        tint: true
        shape: host.shape === "" ? "rect" : host.shape
        adjPts: host.adjPts; flipX: host.flipX; flipY: host.flipY; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
        fade: host.fadeAmt
        edgeK: host.edgeK
        maskColor: host.toneColour(host.edgeTone, host.fx.edgeCol)
    }
    }

    Loader {
        id: contentLoader
        active: host.go
        readonly property real pad: host.bare ? (host.cfg.type === "custom" || host.cfg.type === "scene" ? 0 : host.m * 0.01) : host.m * (0.04 + 0.012 * host.rad)
        anchors.fill: parent
        // win [x, y, w, h]: this item is one piece of a bigger one (Split into separate items): the whole is laid out round it
        readonly property var win: host.gcl.win && host.gcl.win.length === 4 ? host.gcl.win : null
        anchors.leftMargin: win ? -win[0] / win[2] * host.width : pad + host.inset[0]
        anchors.rightMargin: win ? -(1 - win[0] - win[2]) / win[2] * host.width : pad + host.inset[1]
        anchors.topMargin: win ? -win[1] / win[3] * host.height : pad + host.inset[2]
        anchors.bottomMargin: win ? -(1 - win[1] - win[3]) / win[3] * host.height : pad + host.inset[3]
        transform: Scale { origin.x: contentLoader.width / 2; origin.y: contentLoader.height / 2; xScale: host.cscale; yScale: host.cscale }
        opacity: host.noData ? 0.35 : 1
        sourceComponent: {
            if (host.cfg.type !== "music" && Kit.styled(host.cfg.type, host.gcl))          // made of parts (PartKit.js); without a style: as before
                return ({ clock: clockC, obc: tripC, gear: gear2C, laptimer: lap2C, dtc: faultC, camera: camera2C })[host.cfg.type]
            switch (host.cfg.type) {
            case "lamps": return lampsC
            case "roof": return roofC
            case "zcar": return host.cfg.still !== undefined ? stillC : zcarC
            case "carplay": return carplayC
            case "volume": return volumeC
            case "music": return musicC
            case "gforce": return gforceC
            case "visual": return visualC                  // S3v: the music visualiser
            case "laptimer": return lapC
            case "gear": return gearC
            case "dtc": return dtcC                        // S3m: OBD-II fault codes
            case "controls": return controlsC
            case "clock":
            case "obc": return infoC
            case "shape": return null                     // S3: a plain shape: just the card
            case "custom": return customC                 // a widget someone wrote (CustomWidget.qml)
            case "camera": return cameraC                 // S3: the rear camera picture, always on
            case "picture": return pictureC               // S3g: a picture from the theme
            case "scene": return sceneC                   // a moving scene (SceneView.qml)
            case "cog": return cogC                       // a cog wheel (CogWidget.qml)
            case "menu": return menuC                     // the theme's menu button (MenuTab.qml)
            case "label": return labelC                   // words (LabelWidget.qml)
            case "line": return lineC                     // S3g: a straight line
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
    Item {                                     // S3g: holds the mask so the mask can lean with a tilted card
        id: alphaWrap
        visible: host.wholeMask || host.cardMask
        width: host.width; height: host.height
    ShapeCard {                                // the card shape with its soft edge
        cornerScale: host.rad
        id: alphaCard
        transform: Rotation { origin.x: host.width / 2; origin.y: host.height / 2; axis.x: 0; axis.y: 1; axis.z: 0; angle: host.cardTiltY }
        width: host.width; height: host.height
        alphaMask: true
        shape: host.shape === "" ? "rect" : host.shape
        adjPts: host.adjPts; flipX: host.flipX; flipY: host.flipY; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
        fade: host.edgeTinted ? 0 : host.fadeAmt     // a coloured edge keeps a hard shape; the colour band does the fade
        edgeK: host.edgeK
    }
    }
    ShaderEffectSource { id: alphaCardSrc; visible: false; live: true; hideSource: true
                         sourceItem: (host.wholeMask || host.cardMask) ? alphaWrap : null; sourceRect: host.tileRect }
    Item {
        id: hardWrap
        visible: host.gaugeMask
        width: host.width; height: host.height
    ShapeCard {                                // the card shape, hard (a gauge is cut to it), or all shown when not cut
        cornerScale: host.rad
        id: hardCard
        transform: Rotation { origin.x: host.width / 2; origin.y: host.height / 2; axis.x: 0; axis.y: 1; axis.z: 0; angle: host.cardTiltY }
        width: host.width; height: host.height
        alphaMask: true
        fullRect: !host.clipOn
        shape: host.shape === "" ? "rect" : host.shape
        adjPts: host.adjPts; flipX: host.flipX; flipY: host.flipY; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
        fade: 0
        edgeK: host.edgeK
    }
    }
    ShaderEffectSource { id: hardCardSrc; visible: false; live: true; hideSource: true
                         sourceItem: host.gaugeMask ? hardWrap : null; sourceRect: host.tileRect }
    EdgeShade {                                // the dial's own edge, taken away (see-through Edge shading)
        id: vigAlpha
        visible: host.gaugeMask
        width: host.width; height: host.height
        alphaOut: true
        style: host.vigClear ? host.vigStyle : "off"
        cl: host.gcl
        offX: contentLoader.x; offY: contentLoader.y
        faceW: contentLoader.width; faceH: contentLoader.height
        redrawKey: contentLoader.item && contentLoader.item.fitKey !== undefined ? contentLoader.item.fitKey : ""
        faceShape: contentLoader.item && contentLoader.item.bgShape !== undefined ? contentLoader.item.bgShape : "box"
        pathFn: contentLoader.item && contentLoader.item.regionPath !== undefined
                ? function (c, w, h) { contentLoader.item.regionPath(c, w, h, false, "vignette") } : null
        geomFn: contentLoader.item && contentLoader.item.faceGeom !== undefined
                ? function (w, h) { return contentLoader.item.faceGeom(w, h) } : null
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
    Component {                                // one layer of the card (CardLayers.js)
        id: cardPartC
        Item {
            id: cpt
            required property string modelData
            anchors.fill: parent
            Loader {
                anchors.fill: parent; active: cpt.modelData === "rim" && host.matShown
                sourceComponent: Component { MaterialCard {
                    mask: matShape; over: true; fx: { var f = {}; for (var k in host.fx) f[k] = host.fx[k]; delete f.drop; return f }
                    col: host.cardFill
                    rimCol: host.ownCol("matRim", Mat.rimCol(host.fx)); fixCol: host.ownCol("matFix", "#B9BEC6"); threadCol: host.ownCol("matThread", Theme.accent) } }
            }
            Loader {
                // on a card made of a material an outward glow has room round the card
                readonly property real room: cpt.modelData === "glow" && host.matShown ? Math.min(host.width, host.height) * 0.08 : 0
                anchors.fill: parent; anchors.margins: -room; active: cpt.modelData !== "rim"
                sourceComponent: Component { ShapeCard {
                    cornerScale: host.rad; shape: host.shape; fill: "transparent"; stroke: "transparent"; fixPad: parent.room > 0 ? parent.room : host.cardPad
                    adjPts: host.adjPts; flipX: host.flipX; flipY: host.flipY; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
                    pic: cpt.modelData === "pic" ? host.fx.cardpic || null : null
                    inks: host.cardInks
                    layers: CL.layersFor(host.cardLayers, cpt.modelData) } }
            }
        }
    }
    Item {                                     // the ones that lie over what is on the card
        parent: host.cardMask || host.gaugeMask ? host : faceLayer
        z: 5.5; width: host.width; height: host.height; opacity: host.cardOp; scale: host.cardSc
        visible: host.layered
        Repeater { model: host.layered ? CL.split(host.fx, true) : []; delegate: cardPartC }
    }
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
        adjPts: host.adjPts; flipX: host.flipX; flipY: host.flipY; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
        fade: host.edgeTinted ? 0 : host.fadeAmt
        edgeK: host.edgeK
        maskColor: Theme.bg
    }
    ShapeCard {                                // S3: edge fade into a colour (or Darken): a band inside the shape edge (gauges: on the card layer)
        cornerScale: host.rad
        visible: host.edgeTinted && !host.isGauge
        anchors.fill: parent
        z: 6
        transform: Rotation { origin.x: host.width / 2; origin.y: host.height / 2; axis.x: 0; axis.y: 1; axis.z: 0; angle: host.cardTiltY }
        tint: true
        shape: host.shape === "" ? "rect" : host.shape
        adjPts: host.adjPts; flipX: host.flipX; flipY: host.flipY; adjSmooth: host.adjSmooth; adjSize: host.adjSize; adjTs: host.adjTs; adjTip: host.adjTip; adjTe: host.adjTe
        fade: host.fadeAmt
        edgeK: host.edgeK
        maskColor: host.toneColour(host.edgeTone, host.fx.edgeCol)
    }

    Component { id: gaugeC; Gauge { anchors.fill: parent; cfg: host.cfg } }
    Component { id: lampsC; TellTales { anchors.fill: parent; cfg: host.cfg } }
    Component { id: roofC; RoofPanel { anchors.fill: parent; cfg: host.cfg } }
    Component { id: carplayC; AppWindow { anchors.fill: parent; cfg: host.cfg; live: host.editor !== null } }
    Component { id: stillC; Image { anchors.fill: parent; source: host.cfg.still; fillMode: Image.PreserveAspectCrop; clip: true; smooth: true } }       // the Studio's lists of choices: a photo of the 3D scene, not the scene itself again
    Component { id: zcarC; ZCar { anchors.fill: parent; cfg: host.cfg } }
    Component { id: volumeC; VolumeWidget { anchors.fill: parent; anchors.margins: host.cfg.bare === true ? 0 : Math.min(host.width, host.height) * 0.09; cfg: host.cfg } }
    Component { id: musicC; MusicWidget { anchors.fill: parent; cfg: host.cfg } }
    Component { id: controlsC; Controls { anchors.fill: parent; cfg: host.cfg } }
    Component { id: lapC; LapTimer { anchors.fill: parent; cfg: host.cfg } }
    Component { id: gearC; GearIndicator { anchors.fill: parent; cfg: host.cfg } }
    Component { id: dtcC; FaultCodes { anchors.fill: parent; cfg: host.cfg } }
    Component { id: gforceC; GForce { anchors.fill: parent; cfg: host.cfg } }
    Component { id: visualC; Visualiser { anchors.fill: parent; cfg: host.cfg } }
    Component { id: customC; CustomWidget { anchors.fill: parent; cfg: host.cfg; live: host.realStage } }
    // Is this item covered? An app running in the app window and solid cards above it count. Looked at in a grid of points, once a
    // second: a scene nobody can see stands still, as drawing it costs as much as one that shows.
    property bool covered: false
    function solid(o) {
        if (o.cfg.type === "carplay" && o.realStage && typeof Apps !== "undefined" && Apps.boxShown) return true
        return !o.bare && o.cardOp === 1 && o.fadeAmt <= 0.01 && o.rotation === 0 && !o.tilted && !o.mvOn && (o.matShown ? (o.fx.mat || "") !== "" && o.fx.mat !== "glass" : o.cardFill.a > 0.97 && o.shape !== "")
    }
    function lookCovered() {
        var over = [], me = false, k = parent ? parent.children : []
        for (var i = 0; i < k.length; ++i) {
            var o = k[i]
            if (o === host) { me = true; continue }
            if (!o.cfg || o.edgeK === undefined || !o.visible || o.opacity < 0.99 || !(o.z > host.z || (o.z === host.z && me))) continue
            if (solid(o)) over.push(o)
        }
        var seen = 0, n = 0
        for (var a = 0.5; a < 24; ++a) for (var b = 0.5; b < 14; ++b) {
            var x = host.x + host.width * a / 24, y = host.y + host.height * b / 14, hit = false
            for (var j = 0; j < over.length && !hit; ++j) { var q = over[j]; hit = x >= q.x && x <= q.x + q.width && y >= q.y && y <= q.y + q.height }
            ++n; if (!hit) ++seen
        }
        covered = over.length > 0 && seen < n * 0.06
    }
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: host.cfg.type === "scene" && host.realStage && host.visible; onTriggered: host.lookCovered(); onRunningChanged: if (!running) host.covered = false }
    Component { id: sceneC; SceneView {
        hidden: host.covered
        transform: Scale { origin.x: host.width / 2; origin.y: host.height / 2; xScale: host.gcl.mirror === "x" || host.gcl.mirror === "xy" ? -1 : 1; yScale: host.gcl.mirror === "y" || host.gcl.mirror === "xy" ? -1 : 1 }
        anchors.fill: parent; cfg: host.cfg; visible: Config.materials
        colA: host.ownCol("scSky", Scenes.get(host.gcl.sc || "city").a); colB: host.ownCol("scGlow", Scenes.get(host.gcl.sc || "city").b); colC: host.ownCol("scLight", Scenes.get(host.gcl.sc || "city").c)
        speed: host.cfg.id === "tile" ? 40 : Vehicle.speedMph; revs: Vehicle.rpm / 7000; steer: Math.max(-1, Math.min(1, Vehicle.gLat * 1.6))
        still: Config.reduceMotion; fps: host.cfg.id === "tile" ? 8 : 30; detail: host.cfg.id === "tile" ? 1 : 0.62 } }
    Component { id: cogC; CogWidget { anchors.fill: parent; cfg: host.cfg } }
    Component { id: labelC; Item { anchors.fill: parent
        LabelWidget { id: lbw; anchors.fill: parent; cfg: host.cfg; made: lbMade.on && Config.materials }
        MadeOf { id: lbMade; cfg: host.cfg; piece: "letters"; anchors.fill: parent; mask: lbw; base: lbw.ink } } }
    Component { id: menuC; MenuTab { anchors.fill: parent; cfg: host.cfg } }
    Component { id: infoC; InfoText { anchors.fill: parent; cfg: host.cfg } }
    Component { id: clockC; ClockWidget { anchors.fill: parent; cfg: host.cfg } }
    Component { id: tripC; TripWidget { anchors.fill: parent; cfg: host.cfg } }
    Component { id: gear2C; GearWidget { anchors.fill: parent; cfg: host.cfg } }
    Component { id: lap2C; LapWidget { anchors.fill: parent; cfg: host.cfg } }
    Component { id: faultC; FaultWidget { anchors.fill: parent; cfg: host.cfg } }
    Component { id: camera2C; CameraWidget { anchors.fill: parent; cfg: host.cfg } }
    Component { id: cameraC; CameraView { anchors.fill: parent } }
    // S3g: a Picture item: a picture the theme carries (pictures/ folder), fitted, filling or stretched to the item
    Component {
        id: pictureC
        Image {
            anchors.fill: parent
            readonly property var pcl: host.cfg.cluster || ({})
            source: Theme.pictures[pcl.pic || ""] || ""
            sourceSize.width: width; sourceSize.height: height
            fillMode: pcl.fit === "fill" ? Image.PreserveAspectCrop : (pcl.fit === "stretch" ? Image.Stretch : Image.PreserveAspectFit)
            clip: pcl.fit === "fill"
            MadeOf { cfg: host.cfg; piece: "frame"; anchors.centerIn: parent; enabled: false; width: parent.fillMode === Image.PreserveAspectFit ? Math.min(parent.width, parent.paintedWidth || parent.width) : parent.width
                     height: parent.fillMode === Image.PreserveAspectFit ? Math.min(parent.height, parent.paintedHeight || parent.height) : parent.height; radius: Math.min(width, height) * 0.03 }
            mirror: pcl.mirror === "x" || pcl.mirror === "xy"
            mirrorVertically: pcl.mirror === "y" || pcl.mirror === "xy"
            smooth: true; cache: false
            opacity: pcl.alpha !== undefined && pcl.alpha !== "" ? Math.max(0.05, Math.min(1, Number(pcl.alpha))) : 1
            Text {                                        // nothing chosen yet (only shows in the Studio)
                anchors.centerIn: parent
                visible: parent.source == "" && typeof Studio !== "undefined"
                text: "Picture: choose one in the Style tab"
                color: Theme.dimText; font.pixelSize: Math.max(10, Math.min(parent.width, parent.height) * 0.08)
            }
        }
    }
    // S3g: a Line item: from (x0, y0) to (x1, y1) as fractions of the item, its thickness in pixels, its colour,
    // and an optional soft glow (no blurred shadow: drawn as wider faint strokes, cheap without a graphics card)
    Component {
        id: lineC
        Item { anchors.fill: parent
        MadeOf { id: lnMade; z: 1; cfg: host.cfg; piece: "line"; anchors.fill: parent; mask: lineCv; base: lineCv.col }
        Canvas {
            id: lineCv
            readonly property bool made: lnMade.on && Config.materials
            onMadeChanged: requestPaint()
            anchors.fill: parent
            readonly property var lcl: host.cfg.cluster || ({})
            readonly property string key: [JSON.stringify(lcl), width, height, "" + col, "" + glowCol].join("|")
            readonly property color col: ("" + (lcl.col || "")).charAt(0) === "#" ? lcl.col : (Theme[lcl.col || "accent"] !== undefined ? Theme[lcl.col || "accent"] : Theme.accent)
            readonly property color glowCol: host.ownCol("lnGlow", col)
            onKeyChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset(); var col = lineCv.col                    // the glow is drawn in its own colour
                var lw = Math.max(1, Number(lcl.lw) || 4), gl = lcl.glow || "off"
                var x0 = Number(lcl.x0 !== undefined ? lcl.x0 : 0) * width, y0 = Number(lcl.y0 !== undefined ? lcl.y0 : 0.5) * height
                var x1 = Number(lcl.x1 !== undefined ? lcl.x1 : 1) * width, y1 = Number(lcl.y1 !== undefined ? lcl.y1 : 0.5) * height
                var dx = x1 - x0, dy = y1 - y0, len = Math.max(1, Math.sqrt(dx * dx + dy * dy)), ux = dx / len, uy = dy / len
                var ln = lcl.ln || "", gapK = Number(lcl.ln_gap) || 1
                c.lineCap = lcl.cap === "round" || ln === "dots" ? "round" : "butt"
                // a stretch of the line, from a to b (pixels along it), o pixels to its side
                function bit(a, b, w, al, o) { c.strokeStyle = Qt.rgba(col.r, col.g, col.b, col.a * al); c.lineWidth = w
                                               c.beginPath(); c.moveTo(x0 + ux * a - uy * o, y0 + uy * a + ux * o)
                                               c.lineTo(x0 + ux * b - uy * o, y0 + uy * b + ux * o); c.stroke() }
                function every(on, off, f) { var n = Math.max(1, Math.round((len + off) / (on + off))), k = len / (n * on + (n - 1) * off)
                                             for (var i = 0; i < n; ++i) f(i * (on + off) * k, (i * (on + off) + on) * k, n > 1 ? i / (n - 1) : 0) }
                function seg(w, al) {
                    var x = w - lw          // the glow is the same line drawn wider
                    if (ln === "dash") every(lw * 4, lw * 2.5 * gapK, function (a, b) { bit(a, b, w, al, 0) })
                    else if (ln === "blocks") every(lw * 1.4, lw * 0.6 * gapK, function (a, b) { bit(a, b, w, al, 0) })
                    else if (ln === "dots") { var n = Math.max(1, Math.round((len - lw) / (lw * (1 + 1.2 * gapK))))
                                              for (var i = 0; i <= n; ++i) { var t = lw / 2 + (len - lw) * i / n; bit(t, t + 0.01, w, al, 0) } }
                    else if (ln === "double") { var o = lw * (0.35 + 0.35 * gapK); bit(0, len, lw * 0.4 + x, al, -o); bit(0, len, lw * 0.4 + x, al, o) }
                    else if (ln === "ticks") { bit(0, len, lw * 0.35 + x, al, 0)
                                               every(lw * 0.35, lw * 2 * gapK, function (a, b, f) { bit(a, b, lw * 2 + x, al, 0) }) }
                    else if (ln === "fade") {
                        var g = c.createLinearGradient(x0, y0, x1, y1)
                        g.addColorStop(0, Qt.rgba(col.r, col.g, col.b, 0)); g.addColorStop(0.3, Qt.rgba(col.r, col.g, col.b, col.a * al))
                        g.addColorStop(0.7, Qt.rgba(col.r, col.g, col.b, col.a * al)); g.addColorStop(1, Qt.rgba(col.r, col.g, col.b, 0))
                        c.strokeStyle = g; c.lineWidth = w; c.beginPath(); c.moveTo(x0, y0); c.lineTo(x1, y1); c.stroke() }
                    else if (ln === "taper") {
                        c.fillStyle = Qt.rgba(col.r, col.g, col.b, col.a * al)
                        c.beginPath(); c.moveTo(x0, y0); c.lineTo((x0 + x1) / 2 - uy * w / 2, (y0 + y1) / 2 + ux * w / 2); c.lineTo(x1, y1)
                        c.lineTo((x0 + x1) / 2 + uy * w / 2, (y0 + y1) / 2 - ux * w / 2); c.closePath(); c.fill()
                    } else if (ln === "arrow") {
                        var h = lw * 3.2
                        bit(0, len - h * 0.8, w, al, 0)
                        c.fillStyle = Qt.rgba(col.r, col.g, col.b, col.a * al)
                        c.beginPath(); c.moveTo(x1, y1); c.lineTo(x1 - ux * h - uy * (h / 2 + x / 2), y1 - uy * h + ux * (h / 2 + x / 2))
                        c.lineTo(x1 - ux * h + uy * (h / 2 + x / 2), y1 - uy * h - ux * (h / 2 + x / 2)); c.closePath(); c.fill()
                    } else bit(0, len, w, al, 0)
                }
                if (gl !== "off" && !made) {
                    var big = gl === "strong" ? 5 : 3
                    col = lineCv.glowCol
                    for (var i = 4; i >= 1; --i) seg(lw * (1 + i * big / 4), (gl === "strong" ? 0.10 : 0.07) * (5 - i) / 2)
                    col = lineCv.col
                }
                seg(lw, 1)
            }
        }
        }
    }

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
