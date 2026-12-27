// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import FDC2
import "UiStyle.js" as S
import "HelpText.js" as H
import "ModelActions.js" as A

// The Model editor (File > Model editor): a page of its own over the whole Studio. On the left your models, or the parts of the one
// that is open; in the middle the model, moving as it will in the car; on the right what the part in hand does. ModelEd keeps the model.
Rectangle {
    id: me
    color: S.canvas
    signal closed()
    signal help(string id)
    property string kind: "model"
    property bool listing: true                 // the list of models (else the parts of the open one)
    property var models: []
    property string uid: ""                     // the part in hand; "whole" = the whole model
    property var picks: []                      // pieces picked for a part
    property string mode: "look"                // look | pick | cut
    property int cutAxis: 1
    property real cutAt: 0.5
    property string openMat: ""
    property string ask: ""                     // a question at the top: leave, remove:<id>, back
    property var askThen: null
    property int stateAt: 0                     // the pose being set
    property var test: ({ speed: 0, rpm: 800, throttle: 10, brake: 0, steer: 0 })
    readonly property var st: ModelEd.state
    readonly property var parts: st.parts || []
    readonly property int sel: { for (var i = 0; i < parts.length; ++i) if (parts[i].uid === uid) return i; return -1 }
    readonly property var part: sel >= 0 ? parts[sel] : null
    readonly property bool isPart: part !== null && part.role === "part"
    readonly property var kinds: [{ k: "model", n: "Models" }, { k: "ground", n: "Grounds" }, { k: "edging", n: "Edging" }, { k: "prop", n: "Props" }, { k: "fx", n: "Effects" }]
    readonly property var kindWord: ({ model: "model", ground: "ground", edging: "edging", prop: "prop", fx: "effect" })
    readonly property bool typing: Window.activeFocusItem !== null && Window.activeFocusItem !== undefined && ("cursorPosition" in Window.activeFocusItem)

    function refresh() { models = ModelEd.list(kind); shots.next() }
    onKindChanged: refresh()
    Component.onCompleted: { refresh(); listing = !ModelEd.isOpen }
    Connections { target: ModelEd
        function onSaved() { me.refresh() }
        function onBusyChanged() { if (!ModelEd.busy && ModelEd.isOpen && ModelEd.dirty) me.opened() } }
    function opened() { listing = false; uid = ""; picks = []; mode = "look"; openMat = ""; stateAt = 0; test = { speed: 0, rpm: 800, throttle: 10, brake: 0, steer: 0 }; view.restart(); view.fit(solid()); view.yaw = 32; view.pitch = 14; var b = parts[0]; if (parts.length > 1) uid = parts[1].uid; else if (b) uid = b.uid }
    function openIt(id) { guard(function () { if (ModelEd.open(me.kind, id)) me.opened() }) }
    function guard(f) { if (ModelEd.isOpen && ModelEd.dirty) { ask = "leave"; askThen = f } else f() }
    function leave() { guard(function () { ModelEd.close(); me.closed() }) }
    function all() { var l = []; parts.forEach(function (p) { l = l.concat(p.pieces) }); return ModelEd.sizeOf(l) }
    function solid() { var b = ModelEd.isOpen && !ModelEd.dirty ? ModelEd.atRest(ModelEd.kind, ModelEd.id) : null; return b && b.lo && b.bins.length ? b : all() }      // without the light it throws on the road
    // every change goes through here: s is a copy of the whole model's settings. live: a slider on its way (not an Undo step yet)
    function edit(f, live) { var s = JSON.parse(JSON.stringify(ModelEd.state)); f(s); if (live) ModelEd.changeLive(s); else ModelEd.change(s) }
    function editPart(f, live) { var u = uid; edit(function (s) { s.parts.forEach(function (p) { if (p.uid === u) f(p, s) }) }, live) }
    function editDoes(f, live) { var u = uid; edit(function (s) { if (u === "whole") f(s.whole.does, s.whole); else s.parts.forEach(function (p) { if (p.uid === u) f(p.does, p) }) }, live) }
    readonly property var does: uid === "whole" ? (st.whole || {}).does || [] : part ? part.does || [] : []
    function freeName(n, s) { var had = s.parts.map(function (p) { return p.name }), b = n; for (var i = 2; had.indexOf(n) >= 0; ++i) n = b + " " + i; return n }
    function r3(x) { return Math.round(x * 1000) / 1000 }

    function setPicks(l) { picks = l; view.pickedFile = ModelEd.pieceFile(l) }
    function makePart(name, spot) {
        var l = picks.slice(), z = ModelEd.sizeOf(l), id = "n" + Date.now()
        edit(function (s) {
            s.parts.forEach(function (p) { p.pieces = p.pieces.filter(function (k) { return l.indexOf(k) < 0 }) })
            s.parts = s.parts.filter(function (p) { return p.pieces.length > 0 || p.role === "body" })
            s.parts.push({ uid: id, name: me.freeName(name || "New part", s), role: "part", parent: "", pivot: A.pivotAt(z, spot || "mid"), does: [], pieces: l })
        })
        setPicks([]); uid = id; mode = "look"
    }
    function backToBody() {                     // the part is no longer one: its pieces go back to the body
        var u = uid; edit(function (s) { var me_ = s.parts.filter(function (p) { return p.uid === u })[0], b = s.parts.filter(function (p) { return p.role === "body" })[0]; b.pieces = b.pieces.concat(me_.pieces)
            s.parts = s.parts.filter(function (p) { return p.uid !== u }); s.parts.forEach(function (p) { if (p.parent === me_.name) p.parent = me_.parent || "" }); s.rules = (s.rules || []).filter(function (r) { return r.part !== me_.name }) })
        uid = parts.length ? parts[0].uid : ""
    }
    function reshapeAll(turn, scale, ground) {  // the whole model turned, resized or stood on the ground
        var l = []; parts.forEach(function (p) { l = l.concat(p.pieces) })
        var z0 = ModelEd.sizeOf(l), mv = Qt.vector3d(0, 0, 0), now = ModelEd.reshape(l, turn, scale, mv)
        if (ground) { var z = ModelEd.sizeOf(now); mv = Qt.vector3d(-(z.lo[0] + z.hi[0]) / 2, -z.lo[1], -(z.lo[2] + z.hi[2]) / 2); now = ModelEd.reshape(l, turn, scale, mv) }
        var q = function (v) { var a = v; [[0, turn.x], [1, turn.y], [2, turn.z]].forEach(function (t) { var c = Math.cos(t[1] * Math.PI / 180), s = Math.sin(t[1] * Math.PI / 180), i = (t[0] + 1) % 3, j = (t[0] + 2) % 3, b = a.slice(); b[i] = a[i] * c - a[j] * s; b[j] = a[i] * s + a[j] * c; a = b }); return [me.r3(a[0] * scale + mv.x), me.r3(a[1] * scale + mv.y), me.r3(a[2] * scale + mv.z)] }
        edit(function (s) { var n = 0; s.parts.forEach(function (p) { var c = p.pieces.length; p.pieces = now.slice(n, n + c); n += c; if (p.role !== "body" && p.role !== "roof") p.pivot = q(p.pivot) }) })
        view.fit(all())
    }
    function setTest(k, v) { var t = {}; for (var x in test) t[x] = test[x]; t[k] = v; test = t }
    function matsOf(l) { var o = []; (ModelEd.meshes || []).forEach(function (m, i) { if (l === null || l.indexOf(i) >= 0) m.forEach(function (x) { if (o.indexOf(x.mat) < 0) o.push(x.mat) }) }); return o }
    readonly property var matNames: ({ paint: "Paint", roof: "Roof", wheels: "Wheels", rims: "Rims", tyres: "Tyres", brakes: "Brakes", glass: "Glass", interior: "Interior", seats: "Seats", trim: "Trim", chrome: "Chrome", exhaust: "Exhaust", mirror: "Mirrors",
        headlights: "Headlights", taillights: "Tail lights", indicatorsl: "Indicators (left)", indicatorsr: "Indicators (right)", reverselamps: "Reversing lamps" })
    function matName(m) { return matNames[m] || (m.charAt(0).toUpperCase() + m.slice(1)) }
    function setMat(what, m, v, live) { edit(function (s) { var o = s[what] || {}; if (v === "") delete o[m]; else o[m] = v; s[what] = o }, live) }

    Shortcut { sequences: [StandardKey.Undo]; enabled: me.visible && !me.typing; onActivated: ModelEd.undo() }
    Shortcut { sequences: [StandardKey.Redo, "Ctrl+Y"]; enabled: me.visible && !me.typing; onActivated: ModelEd.redo() }
    Shortcut { sequences: [StandardKey.Save]; enabled: me.visible && ModelEd.isOpen; onActivated: me.keep() }
    Shortcut { sequence: "Esc"; enabled: me.visible; onActivated: { if (me.ask !== "") me.ask = ""; else if (me.picks.length) me.setPicks([]); else if (me.mode !== "look") me.mode = "look"; else me.uid = "" } }
    function keep() { if (ModelEd.save()) shot() }
    function shot() { var k = ModelEd.kind, i = ModelEd.id; view.sel_ = false; Qt.callLater(function () { view.grabToImage(function (r) { view.sel_ = true; ModelEd.savePicture(k, i, r.image); me.refresh() }, Qt.size(400, 400 * view.height / Math.max(1, view.width))) }) }

    // ================================================================= the bar along the top
    Rectangle {
        id: bar
        width: parent.width; height: 48; color: S.panel; z: 5
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: S.line }
        Row {
            x: S.sp3; anchors.verticalCenter: parent.verticalCenter; spacing: S.sp2
            UiButton { icon: "‹"; label: "Back to the Studio"; tip: H.tip("me_back"); onClicked: me.leave() }
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Model editor"; color: S.text; font.pixelSize: S.fs; font.bold: true; leftPadding: S.sp2 }
            Text { anchors.verticalCenter: parent.verticalCenter; visible: ModelEd.isOpen; text: (me.st.name || "") + (ModelEd.dirty ? "  (unsaved)" : ""); color: ModelEd.dirty ? S.warn : S.dim; font.pixelSize: S.fs; width: Math.min(implicitWidth, 260); elide: Text.ElideRight }
        }
        Text { anchors.centerIn: parent; width: Math.max(0, parent.width - 1000); horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: ModelEd.message; color: S.dim; font.pixelSize: S.fsSmall }
        Row {
            anchors.right: parent.right; anchors.rightMargin: S.sp3; anchors.verticalCenter: parent.verticalCenter; spacing: S.sp2
            UiButton { label: "Undo"; enabled: ModelEd.canUndo; tip: H.tip("undo"); onClicked: ModelEd.undo() }
            UiButton { label: "Redo"; enabled: ModelEd.canRedo; tip: H.tip("undo"); onClicked: ModelEd.redo() }
            UiButton { label: "Save"; primary: true; enabled: ModelEd.isOpen && ModelEd.dirty; tip: H.tip("me_save"); onClicked: me.keep() }
            UiButton { label: "?"; tip: "How the Model editor works"; onClicked: me.help("modeleditor") }
        }
    }
    // a question that has to be answered first
    Rectangle {
        visible: me.ask !== ""; z: 6; y: 48; width: parent.width; height: 48; color: S.panel2; border.color: S.warn
        Row { anchors.centerIn: parent; spacing: S.sp3
            Text { anchors.verticalCenter: parent.verticalCenter; color: S.text; font.pixelSize: S.fs
                   text: me.ask === "leave" ? "Save what you changed first?" : me.ask === "back" ? "Put this model back as it was before the Model editor changed it?" : "Take this " + me.kindWord[me.kind] + " out? Themes that use it keep their own copy" }
            UiButton { visible: me.ask === "leave"; label: "Save"; primary: true; onClicked: { me.ask = ""; if (ModelEd.save()) me.askThen() } }
            UiButton { visible: me.ask === "leave"; label: "Don't save"; danger: true; onClicked: { me.ask = ""; me.askThen() } }
            UiButton { visible: me.ask !== "leave"; label: "Yes"; danger: true; onClicked: { var a = me.ask; me.ask = ""; if (a === "back") { ModelEd.putBack(); me.opened() } else { ModelEd.remove(me.kind, a.slice(7)); me.listing = true } } }
            UiButton { label: "Cancel"; onClicked: me.ask = "" } }
    }

    // ================================================================= left: the models, or this one's parts
    Rectangle {
        id: left
        y: bar.height; width: 300; height: parent.height - y; color: S.panel; clip: true
        Column {
            id: lhead; x: S.sp3; y: S.sp3; width: parent.width - 2 * S.sp3; spacing: S.sp2
            UiSegment { width: parent.width; options: [{ k: "list", n: "My models" }, { k: "parts", n: "Parts" }]; current: me.listing ? "list" : "parts"; tip: H.tip("me_list"); onPicked: (k) => { if (k === "list" || ModelEd.isOpen) me.listing = k === "list" } }
            UiDropdown { visible: me.listing; label: "Kind"; tip: H.tip("me_kind"); options: me.kinds; current: me.kind; onPicked: (k) => me.kind = k }
            UiButton { visible: me.listing; icon: "+"; label: ModelEd.busy ? "Reading it…" : "Upload a " + me.kindWord[me.kind]; primary: true; enabled: !ModelEd.busy; tip: H.tip("me_upload"); onClicked: me.guard(function () { ModelEd.upload(me.kind) }) }
            Text { visible: me.listing; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: "GLB, GLTF, OBJ, STL, or the zip as you downloaded it. FBX and Blender files need Blender on this PC." }
        }
        ListView {                              // my models
            id: lv; visible: me.listing; x: S.sp3; y: lhead.y + lhead.height + S.sp3; width: parent.width - 2 * S.sp3; height: parent.height - y; clip: true; spacing: S.sp2; model: me.listing ? me.models : []; interactive: false; boundsBehavior: Flickable.StopAtBounds; bottomMargin: S.sp4
            UiScrollBar { target: lv }
            delegate: Rectangle {
                id: md; required property var modelData; readonly property bool now: ModelEd.id === modelData.id && ModelEd.kind === me.kind
                width: lv.width; height: 74; radius: S.radius; color: mdm.containsMouse ? S.hover : S.row; border.color: now ? S.accent : S.line; border.width: now ? 2 : 1
                Rectangle { x: 6; y: 6; width: 98; height: 62; radius: 4; color: S.bg; clip: true; Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; source: md.modelData.pic; sourceSize.width: 240 } }
                Column { x: 114; width: parent.width - 150; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { width: parent.width; elide: Text.ElideRight; text: md.modelData.name; color: S.text; font.pixelSize: S.fs; font.bold: true }
                    Text { width: parent.width; elide: Text.ElideRight; color: md.modelData.tris > 250000 ? S.warn : S.dim; font.pixelSize: S.fsSmall; text: md.modelData.tris > 250000 ? "Very detailed: heavy in a car" : md.modelData.tris > 80000 ? "Detailed" : "Light" } }
                MouseArea { id: mdm; anchors.fill: parent; hoverEnabled: true; onClicked: { if (md.now) me.listing = false; else me.openIt(md.modelData.id) } }
                UiKey { name: "Open " + md.modelData.name; onPress: me.openIt(md.modelData.id) }
                UiButton { anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; visible: mdm.containsMouse || hovering; icon: "✕"; readonly property bool hovering: scale !== 1; tip: "Take it out of the Studio"; onClicked: me.ask = "remove:" + md.modelData.id }
            }
        }
        Flickable {                             // this one's parts
            id: pl; visible: !me.listing; y: lhead.y + lhead.height + S.sp3; width: parent.width; height: parent.height - y; contentHeight: pcol.height + S.sp6; clip: true; interactive: false
            UiScrollBar { target: pl }
            Column {
                id: pcol; x: S.sp3; width: parent.width - 2 * S.sp3; spacing: 4
                component PartRow: Rectangle {
                    id: pr; property string name; property string sub; property int depth: 0; property string u; property int idx: -1
                    width: pcol.width; height: sub !== "" ? 46 : S.rowH; radius: S.radius; color: me.uid === u ? S.accentDim : prm.containsMouse ? S.hover : S.row; border.color: me.uid === u ? S.accent : S.line; border.width: me.uid === u ? 2 : 1
                    Column { x: 12 + pr.depth * 14; width: parent.width - x - 8; anchors.verticalCenter: parent.verticalCenter
                        Text { width: parent.width; elide: Text.ElideRight; text: pr.name; color: S.text; font.pixelSize: S.fs }
                        Text { visible: pr.sub !== ""; width: parent.width; elide: Text.ElideRight; text: pr.sub; color: S.dim; font.pixelSize: S.fsSmall } }
                    MouseArea { id: prm; anchors.fill: parent; hoverEnabled: true; onContainsMouseChanged: view.over = containsMouse ? pr.idx : -1; onClicked: { me.setPicks([]); me.mode = "look"; me.uid = pr.u } }
                    UiKey { name: pr.name; on: me.uid === pr.u ? "yes" : "no"; onPress: me.uid = pr.u }
                }
                UiHead { text: "Parts" }
                PartRow { visible: ModelEd.kind === "model"; name: "The whole model"; sub: ((me.st.whole || {}).does || []).map(A.sentence).join(", "); u: "whole" }
                Repeater {
                    model: {                    // in the order they are fixed to each other
                        var out = [], ps = me.parts, seen = {}
                        function put(parent, d) { ps.forEach(function (p, i) { if (seen[p.uid] || (p.role === "part" ? p.parent || "" : "") !== parent || (p.role !== "part" && d > 0)) return; seen[p.uid] = true; out.push({ i: i, d: d }); if (p.role === "part") put(p.name, d + 1) }) }
                        put("", 0); ps.forEach(function (p, i) { if (!seen[p.uid]) out.push({ i: i, d: 0 }) }); return out
                    }
                    PartRow { required property var modelData; readonly property var p: me.parts[modelData.i] || ({}); idx: modelData.i; depth: modelData.d; u: p.uid || ""; name: A.nice(p.name || "")
                              sub: p.role === "body" ? "Everything that stays still" : p.role === "wheel" ? "Turns with the speed" : (p.does || []).length ? p.does.map(A.sentence).join(", ") : (me.st.states || []).some(function (t) { return t.pose && t.pose[p.name] !== undefined }) ? "Moves with the poses" : p.bend ? "Bends (set up in Blender)" : "" }
                }
                Item { width: 1; height: S.sp2 }
                UiButton { label: me.mode === "pick" ? "Picking…" : "+  Make a new part"; active: me.mode === "pick"; tip: H.tip("me_pick"); onClicked: { me.mode = me.mode === "pick" ? "look" : "pick"; me.setPicks([]) } }
                UiFold {
                    id: obs; readonly property var list: { me.st; return ModelEd.isOpen ? ModelEd.objects() : [] }
                    visible: list.length > 1; label: "Objects in the file"; value: "" + list.length; tip: H.tip("me_objects")
                    Repeater { model: obs.open ? obs.list.slice(0, 200) : []
                        Rectangle { required property var modelData; width: parent ? parent.width : 0; height: 28; radius: S.radius; color: obm.containsMouse ? S.hover : "transparent"
                            Text { x: 8; width: parent.width - 16; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.name || "(no name)"; color: S.text; font.pixelSize: S.fsSmall }
                            MouseArea { id: obm; anchors.fill: parent; hoverEnabled: true; onClicked: (m) => { me.mode = "pick"; me.setPicks(m.modifiers & Qt.ShiftModifier ? me.picks.concat(parent.modelData.pieces) : parent.modelData.pieces); partName.text = parent.modelData.name } } } }
                }
            }
        }
    }

    // ================================================================= the model
    ModelView {
        id: view
        property bool sel_: true
        x: left.width; y: bar.height; width: parent.width - left.width - right.width; height: parent.height - y - testBar.height
        visible: ModelEd.isOpen
        st: me.st; meshes: ModelEd.meshes; test: me.test; sel: sel_ ? me.sel : -1; picked: me.picks; running: me.visible
        cutPlane: me.mode === "cut" && me.part !== null ? { axis: me.cutAxis, at: me.cutPos } : null
        MouseArea {
            id: vm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton; preventStealing: true
            property real sx; property real sy; property real px; property real py; property bool moved: false; property bool band: false; property bool dotDrag: false
            cursorShape: dotHit(mouseX, mouseY) || dotDrag ? Qt.SizeAllCursor : me.mode === "pick" ? Qt.CrossCursor : Qt.ArrowCursor
            function dotHit(x, y) { if (!view.hasDot || me.mode !== "look") return false; var d = view.onScreen(view.dot); return Math.hypot(d.x - x, d.y - y) < 14 }
            onPressed: (m) => { sx = px = m.x; sy = py = m.y; moved = false; dotDrag = m.button === Qt.LeftButton && dotHit(m.x, m.y); band = !dotDrag && me.mode === "pick" && m.button === Qt.LeftButton && (m.modifiers & Qt.ShiftModifier || boxBtn.active) }
            onPositionChanged: (m) => {
                if (!pressed) { hoverT.restart(); return }
                if (Math.abs(m.x - sx) + Math.abs(m.y - sy) > 5) moved = true
                if (dotDrag && moved) { me.dragDot(m.x - px, m.y - py, true) }
                else if (band) {}
                else if (pressedButtons & Qt.LeftButton) { view.yaw -= (m.x - px) * 0.4; view.pitch = Math.max(-85, Math.min(85, view.pitch + (m.y - py) * 0.35)) }
                else { var k = view.far * 0.0012, a = view.yaw * Math.PI / 180; view.look = Qt.vector3d(view.look.x - (m.x - px) * k * Math.cos(a), view.look.y + (m.y - py) * k, view.look.z + (m.x - px) * k * Math.sin(a)) }
                px = m.x; py = m.y
            }
            onReleased: (m) => {
                if (dotDrag) { dotDrag = false; if (moved) me.dragDot(0, 0, false); return }
                if (band && moved) { band = false; var l = view.box(Qt.rect(Math.min(sx, m.x), Math.min(sy, m.y), Math.abs(m.x - sx), Math.abs(m.y - sy))); me.setPicks(me.picks.concat(l.filter(function (k) { return me.picks.indexOf(k) < 0 }))); return }
                band = false; if (moved || m.button !== Qt.LeftButton) return
                var h = view.at(m.x, m.y)
                if (me.placing) { me.placing = false; if (h.at) me.editPart(function (p) { p.pivot = h.at.map(me.r3) }); return }
                if (h.part === undefined) { if (me.mode === "look") me.uid = ""; return }
                if (me.mode === "pick") { var i = me.picks.indexOf(h.piece), q = me.picks.slice(); if (i >= 0) q.splice(i, 1); else q.push(h.piece); me.setPicks(q) }
                else me.uid = me.parts[h.part].uid
            }
            onWheel: (w) => view.far = Math.max(0.15, Math.min(60, view.far * Math.pow(0.999, w.angleDelta.y)))
            onExited: view.over = -1
            Timer { id: hoverT; interval: 40; onTriggered: { if (!vm.containsMouse || vm.pressed || me.mode !== "look") return; var h = view.at(vm.mouseX, vm.mouseY); view.over = h.part === undefined ? -1 : h.part } }
            Rectangle { visible: vm.band && vm.moved; x: Math.min(vm.sx, vm.px); y: Math.min(vm.sy, vm.py); width: Math.abs(vm.px - vm.sx); height: Math.abs(vm.py - vm.sy); color: S.selFill; border.color: S.accent }
        }
        // the dot the part in hand turns round
        Item { id: dotI; visible: view.hasDot; readonly property vector3d at: view.onScreen(view.dot); x: at.x; y: at.y
            Rectangle { x: -9; y: -9; width: 18; height: 18; radius: 9; color: "#33FFB52E"; border.color: "#FFB52E"; border.width: 2 } Rectangle { x: -2; y: -2; width: 4; height: 4; radius: 2; color: "#FFB52E" } }
        // tools over the view
        Column {
            x: S.sp3; y: S.sp3; spacing: S.sp2
            Row { spacing: S.sp2
                UiSegment { width: 300; options: [{ k: "look", n: "Look" }, { k: "pick", n: "Pick pieces" }, { k: "cut", n: "Cut" }]; current: me.mode; tip: H.tip("me_modes"); onPicked: (k) => { me.mode = k; if (k !== "pick") me.setPicks([]); if (k === "cut" && me.part === null && me.parts.length) me.uid = me.parts[0].uid } }
                UiButton { id: boxBtn; visible: me.mode === "pick"; label: "Drag a box"; tip: "Drag a box round pieces to pick them all (or hold Shift)"; onClicked: active = !active }
                UiButton { icon: "⤢"; label: "Fit"; tip: "Bring the whole model back into view"; onClicked: { view.fit(me.solid()); view.yaw = 32; view.pitch = 14 } }
            }
            Rectangle { visible: hint.text !== ""; width: hint.width + 20; height: hint.height + 12; radius: S.radius; color: "#C0171B22"
                Text { id: hint; x: 10; y: 6; width: Math.min(implicitWidth, 420); wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fsSmall
                       text: me.placing ? "Click the model where the part should turn" : me.mode === "pick" ? (me.picks.length ? me.picks.length + (me.picks.length === 1 ? " piece" : " pieces") + " picked" : "Click the pieces that should move together. Drag to turn the model.") : me.mode === "cut" ? "For a model that is one lump: slide the blue sheet to where the part ends, then press Cut" : "" } }
        }
    }
    property bool placing: false
    property var dotFrom: null
    function dragDot(dx, dy, live) {            // the dot moves flat to the screen
        var k = view.far * 2 * Math.tan(16 * Math.PI / 180) / view.height, a = view.yaw * Math.PI / 180, b = view.pitch * Math.PI / 180
        editPart(function (p) { p.pivot = [r3(p.pivot[0] + dx * k * Math.cos(a) + -dy * k * -Math.sin(b) * Math.sin(a)), r3(p.pivot[1] - dy * k * Math.cos(b)), r3(p.pivot[2] - dx * k * Math.sin(a) + -dy * k * -Math.sin(b) * Math.cos(a))] }, live)
    }
    readonly property var cutBox: part ? ModelEd.sizeOf(part.pieces) : ({ lo: [0, 0, 0], hi: [1, 1, 1] })
    readonly property real cutPos: cutBox.lo[cutAxis] + (cutBox.hi[cutAxis] - cutBox.lo[cutAxis]) * cutAt

    // nothing open yet
    Column {
        visible: !ModelEd.isOpen; x: left.width + 40; width: Math.min(620, parent.width - x - 40); y: 120; spacing: S.sp4
        Text { text: "Make a 3D model move with the car"; color: S.text; font.pixelSize: S.fsLarge + 4; font.bold: true }
        Repeater { model: ["Pick one of your models on the left, or upload one. A zip from CGTrader or Sketchfab can go in as it is.", "Click a part of it. If the part you want is stuck to the body, press Make a new part and click its pieces.", "On the right, choose what it does and what it follows: a fan spins with the revs, an arm swings with the speed.", "Move the sliders under the model to try it, then Save. It is in the Model widget's list straight away."]
            Row { required property string modelData; required property int index; spacing: S.sp3; width: parent.width
                Rectangle { width: 28; height: 28; radius: 14; color: S.accentDim; Text { anchors.centerIn: parent; text: index + 1; color: S.text; font.pixelSize: S.fs; font.bold: true } }
                Text { width: parent.width - 44; wrapMode: Text.WordWrap; text: modelData; color: S.dim; font.pixelSize: S.fs; topPadding: 4 } } }
    }

    // ================================================================= what has been picked, and the test drive under the model
    Rectangle {
        visible: ModelEd.isOpen && me.mode === "pick" && me.picks.length > 0; anchors.horizontalCenter: view.horizontalCenter; y: view.y + view.height - height - S.sp3; width: pkr.width + 2 * S.sp3; height: 48; radius: S.radius; color: S.panel; border.color: S.accent; z: 3
        Row { id: pkr; x: S.sp3; anchors.verticalCenter: parent.verticalCenter; spacing: S.sp2
            UiField { id: partName; width: 190; placeholder: "Name, such as Left arm" }
            UiButton { label: "Make it a part"; primary: true; tip: H.tip("me_pick"); onClicked: { me.makePart(partName.text.trim(), "mid"); partName.text = "" } }
            UiButton { visible: me.isPart || (me.part !== null && me.part.role === "wheel"); label: "Add to " + (me.part ? A.nice(me.part.name) : ""); maxW: 200; tip: "Put these pieces in the part that is lit in the list"
                       onClicked: { var l = me.picks.slice(), u = me.uid; me.edit(function (s) { s.parts.forEach(function (p) { p.pieces = p.uid === u ? p.pieces.concat(l.filter(function (k) { return p.pieces.indexOf(k) < 0 })) : p.pieces.filter(function (k) { return l.indexOf(k) < 0 }) }); s.parts = s.parts.filter(function (p) { return p.pieces.length > 0 || p.role === "body" }) }); me.setPicks([]) } }
            UiButton { label: "Clear"; onClicked: me.setPicks([]) } }
    }
    Rectangle {
        id: testBar; visible: ModelEd.isOpen; x: left.width; width: view.width; height: ModelEd.isOpen ? 132 : 0; anchors.bottom: parent.bottom; color: S.panel
        Rectangle { width: parent.width; height: 1; color: S.line }
        Row { x: S.sp3; y: S.sp2; spacing: S.sp2
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Try it"; color: S.text; font.pixelSize: S.fsHead; font.bold: true } UiInfo { tip: H.tip("me_test") }
            UiButton { label: play.running ? "Stop" : "▶ Drive"; active: play.running; tip: "Speeds up, takes a bend, brakes and starts again"; onClicked: { play.t = 0; play.running = !play.running } }
            Repeater { model: [{ k: "brake", n: "Brake" }, { k: "lights", n: "Lights" }, { k: "left", n: "Left" }, { k: "right", n: "Right" }, { k: "reverse", n: "Reverse" }, { k: "doorright", n: "Door" }]
                UiButton { required property var modelData; label: modelData.n; active: (me.test[modelData.k] || 0) > 0.5; onClicked: { play.running = false; me.setTest(modelData.k, active ? 0 : 1); if (modelData.k === "doorright") me.setTest("doors", active ? 1 : 0) } } }
        }
        Row {
            id: tsl; x: S.sp3; y: 52; width: parent.width - 2 * S.sp3; spacing: S.sp4; readonly property real w: (width - 3 * spacing) / 4
            UiSlider { width: tsl.w; label: "Speed"; valueText: Math.round(me.test.speed || 0) + " mph"; from: 0; to: 155; value: (me.test.speed || 0) / 155; onMoved: (x) => { play.running = false; me.setTest("speed", x * 155) } }
            UiSlider { width: tsl.w; label: "Revs"; valueText: Math.round(me.test.rpm || 0) + ""; from: 0; to: 7000; stepBy: 100; value: (me.test.rpm || 0) / 7000; onMoved: (x) => { play.running = false; me.setTest("rpm", x * 7000) } }
            UiSlider { width: tsl.w; label: "Steering"; valueText: Math.round((me.test.steer || 0) * 100) + " %"; from: -100; to: 100; std: 0; value: ((me.test.steer || 0) + 1) / 2; onMoved: (x) => { play.running = false; me.setTest("steer", x * 2 - 1); me.setTest("lean", x * 2 - 1); me.setTest("yaw", x * 2 - 1) } }
            UiSlider {                          // whatever else the part in hand follows
                readonly property string k: { var q = me.does.map(function (d) { return d.follow }).filter(function (f) { return ["speed", "rpm", "steer", "brake", "lights", "left", "right", "reverse"].indexOf(f) < 0 }); return q.length ? q[0] : "throttle" }
                readonly property var f: A.follow(k); readonly property real lo: f.way ? -1 : f.lo || 0; readonly property real hi: f.way ? 1 : f.hi || 1
                width: tsl.w; label: f.n; valueText: f.u ? Math.round((view.raw(k)) * 10) / 10 + " " + f.u : Math.round(view.raw(k) * 100) + " %"; value: (view.raw(k) - lo) / (hi - lo); onMoved: (x) => { play.running = false; me.setTest(k, lo + x * (hi - lo)) }
            }
        }
        Timer { id: play; property real t: 0; interval: 40; repeat: true
            onTriggered: { t = (t + 0.04) % 16; var u = t, sp = u < 8 ? 120 * Math.pow(u / 8, 0.8) : u < 11 ? 120 : u < 14 ? 120 * (14 - u) / 3 : 0, g = sp < 25 ? 0 : sp < 50 ? 25 : sp < 80 ? 50 : 80, top = [25, 50, 80, 130][[0, 25, 50, 80].indexOf(g)]
                me.test = { speed: sp, rpm: u > 14 ? 800 : Math.max(900, 2200 + 4700 * (sp - g) / (top - g)), throttle: u < 8 ? 85 : u < 11 ? 40 : 0, brake: u >= 11 && u < 14 ? 1 : 0, steer: u > 8 && u < 11 ? Math.sin((u - 8) / 3 * Math.PI * 2) * 0.7 : 0, lean: u > 8 && u < 11 ? Math.sin((u - 8) / 3 * Math.PI * 2) : 0,
                            yaw: u > 8 && u < 11 ? Math.sin((u - 8) / 3 * Math.PI * 2) : 0, pitch: u < 8 ? 0.6 : u >= 11 && u < 14 ? -1 : 0, running: 1, lights: me.test.lights || 0, coolant: 60 + u * 4, boost: u < 8 ? 1.2 : 0, left: u > 8 && u < 9.5 && (u * 3 | 0) % 2 ? 1 : 0, right: u >= 9.5 && u < 11 && (u * 3 | 0) % 2 ? 1 : 0 } } }
    }

    // ================================================================= right: the part in hand
    Rectangle {
        id: right
        anchors.right: parent.right; y: bar.height; width: ModelEd.isOpen ? 350 : 0; height: parent.height - y; color: S.panel; clip: true
        Loader { anchors.fill: parent; active: ModelEd.isOpen; source: "ModelPanel.qml"; onLoaded: { item.me = me; item.view = view } }
    }

    // pictures for the list, made one at a time behind the panel
    Item {
        id: shots; x: 4; y: 200; width: 240; height: 150; z: -1
        property var job: null
        function next() { if (job !== null || !me.listing) return; for (var i = 0; i < me.models.length; ++i) if (me.models[i].pic === "" && !tried[me.kind + me.models[i].id]) { job = { kind: me.kind, id: me.models[i].id }; tried[job.kind + job.id] = true; wait.restart(); return } }
        property var tried: ({})
        Loader { id: shotL; anchors.fill: parent; active: shots.job !== null; source: "ModelShot.qml"; onLoaded: item.what = ModelEd.atRest(shots.job.kind, shots.job.id) }
        Timer { id: wait; interval: 260; onTriggered: { var j = shots.job; if (!shots.grabToImage(function (r) { ModelEd.savePicture(j.kind, j.id, r.image); shots.job = null; me.models = ModelEd.list(me.kind); shots.next() })) shots.job = null } }
    }
}
