// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import FDC2
import "UiStyle.js" as S
import "HelpText.js" as H
import "ModelActions.js" as A

// The right side of the Model editor: everything about the part in hand (or the whole model).
Flickable {
    id: pp
    property var me: null
    property var view: null
    readonly property var part: me ? me.part : null
    readonly property bool whole: me !== null && me.uid === "whole"
    readonly property bool movable: whole || (me !== null && me.isPart)
    readonly property var st: ModelEd.state
    readonly property bool posed: part !== null && (st.states || []).some(function (t) { return t.pose && t.pose[pp.part.name] !== undefined })
    contentHeight: col.height + S.sp6; clip: true; interactive: false
    UiScrollBar { target: pp }
    // the slider every number here uses: v its value, set(v, live)
    component Num: UiSlider {
        id: nu; property real v: 0; property real lo: 0; property real hi: 1; property real by: 0.01; property string u: ""; property var put: null
        from: lo; to: hi; stepBy: by; value: hi === lo ? 0 : (v - lo) / (hi - lo); valueText: tidy(v) + (u !== "" ? (u === "°" || u === "×" ? u : " " + u) : "")
        function tidy(x) { return "" + Math.round(x * 1000) / 1000 }
        function real_(p) { var x = lo + p * (hi - lo); return Math.round(Math.round(x / by) * by * 10000) / 10000 }
        onMoved: (p) => put(real_(p), true); onReleased: (p) => put(real_(p), false)
    }
    Column {
        id: col; y: S.sp3; width: pp.width; spacing: S.sp2
        // ---- nothing in hand
        Column { x: S.sp4; width: parent.width - 2 * S.sp4; visible: pp.me !== null && pp.me.uid === ""; spacing: S.sp2
            Text { text: "Click a part"; color: S.text; font.pixelSize: S.fsLarge; font.bold: true }
            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fs; text: "Click a part of the model, or its name on the left, to say what it does. Drag the model to turn it, use the wheel to zoom, and drag with the right button to move the view." } }
        // ---- its name
        Column { x: S.sp4; width: parent.width - 2 * S.sp4; visible: pp.part !== null || pp.whole; spacing: S.sp2
            Text { visible: !nameF.visible; width: parent.width; elide: Text.ElideRight; text: pp.whole ? "The whole model" : pp.part ? pp.part.name : ""; color: S.text; font.pixelSize: S.fsLarge; font.bold: true }
            UiField { id: nameF; visible: pp.me !== null && pp.me.isPart; width: parent.width; label: "Name"; labelW: 60; text: pp.part ? pp.part.name : ""; tip: "What you call this part"
                Connections { target: pp; function onPartChanged() { if (!nameF.inputItem.activeFocus) nameF.text = pp.part ? pp.part.name : "" } }
                onDone: { var n = text.trim(); if (!pp.part || n === "" || n === pp.part.name) return; var was = pp.part.name
                    pp.me.editPart(function (p, s) { n = pp.me.freeName(n, s); p.name = n; s.parts.forEach(function (q) { if (q.parent === was) q.parent = n }); (s.rules || []).forEach(function (r) { if (r.part === was) r.part = n })
                        ;(s.states || []).forEach(function (t) { if (t.pose && t.pose[was]) { t.pose[n] = t.pose[was]; delete t.pose[was] } }) }) } }
            Text { visible: pp.part !== null && pp.part.role === "body"; width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fs; text: "The body stays still. To make something on it move, press Make a new part on the left and click its pieces." }
        }

        // ================= what it does
        UiSection {
            title: "What it does"; open: true; shown: pp.movable; tip: H.tip("me_does"); note: pp.me ? (pp.me.does.length ? "" + pp.me.does.length : "") : ""
            UiFold { label: "Ready-made"; open: pp.me !== null && pp.me.does.length === 0 && !pp.posed; tip: H.tip("me_ready"); visible: !pp.whole
                Repeater { model: A.presets
                    Rectangle { id: rm; required property var modelData; width: parent ? parent.width : 0; height: 44; radius: S.radius; color: rmm.containsMouse ? S.hover : S.row
                        Column { x: 10; width: parent.width - 20; anchors.verticalCenter: parent.verticalCenter
                            Text { text: rm.modelData.n; color: S.text; font.pixelSize: S.fs } Text { width: parent.width; elide: Text.ElideRight; text: rm.modelData.s; color: S.dim; font.pixelSize: S.fsSmall } }
                        function use() { var z = ModelEd.sizeOf(pp.part.pieces), q = rm.modelData; pp.me.editPart(function (p) { p.does = JSON.parse(JSON.stringify(q.does)); p.pivot = A.pivotAt(z, q.at) }); if (!q.does.some(function (d) { return pp.me.test[d.follow] > 0 })) pp.me.setTest(q.does[0].follow, A.follow(q.does[0].follow).hi || 1); else if (q.does[0].follow === "speed") pp.me.setTest("speed", 60) }
                        MouseArea { id: rmm; anchors.fill: parent; hoverEnabled: true; onClicked: rm.use() }
                        UiKey { name: rm.modelData.n; onPress: rm.use() } } }
            }
            Repeater {
                model: pp.me ? pp.me.does.length : 0
                Rectangle {
                    id: dc
                    required property int index
                    readonly property var d: (pp.me && pp.me.does[index]) || ({ follow: "speed" })
                    readonly property var a: A.act(d["do"])
                    readonly property var f: A.follow(d.follow)
                    function put(k, v, live) { var i = index; pp.me.editDoes(function (l) { if (v === undefined) delete l[i][k]; else l[i][k] = v }, live) }
                    width: parent ? parent.width : 0; height: dcc.height + 2 * S.sp3; radius: S.radius; color: S.panel; border.color: S.line
                    Column {
                        id: dcc; x: S.sp3; y: S.sp3; width: parent.width - 2 * S.sp3; spacing: S.sp3
                        Item { width: parent.width; height: 28
                            Text { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 44; elide: Text.ElideRight; text: A.sentence(dc.d); color: S.accentHi; font.pixelSize: S.fs; font.bold: true }
                            UiButton { anchors.right: parent.right; icon: "✕"; tip: "Take this action away"; onClicked: { var i = dc.index; pp.me.editDoes(function (l) { l.splice(i, 1) }) } } }
                        UiDropdown { label: "It"; tip: H.tip("me_do"); options: A.does; current: dc.a.k; onPicked: (k) => { var i = dc.index; pp.me.editDoes(function (l) { var was = l[i], n = A.fresh(k, was.follow); if (was.from !== undefined) n.from = was.from; if (was.to !== undefined) n.to = was.to; l[i] = n }) } }
                        UiDropdown { label: "With"; tip: H.tip("me_follow"); options: A.follows; current: dc.d.follow; onPicked: (k) => { var i = dc.index; pp.me.editDoes(function (l) { l[i].follow = k; delete l[i].from; delete l[i].to }) } }
                        UiChoice { visible: dc.a.axis !== undefined; label: "Which way"; tip: H.tip("me_way"); options: dc.a.axis || []; current: "" + (dc.d.axis === undefined ? 1 : dc.d.axis); onPicked: (k) => dc.put("axis", Number(k)) }
                        Num { visible: dc.a.aname !== undefined; label: dc.a.aname || ""; tip: H.tip("me_amount"); lo: dc.a.lo === undefined ? 0 : dc.a.lo; hi: dc.a.hi || 1; by: dc.a.step || 0.01; u: dc.a.u || ""; v: dc.d.amount === undefined ? 0 : Number(dc.d.amount); std: dc.a.std.amount === undefined ? NaN : dc.a.std.amount; put: function (x, l) { dc.put("amount", x, l) } }
                        Num { visible: dc.a.k === "grow"; label: "Size at rest"; tip: "How big it is before it starts to grow. 0 = not there"; lo: 0; hi: 4; by: 0.05; u: "×"; v: dc.d.base === undefined ? 0.3 : Number(dc.d.base); std: 1; put: function (x, l) { dc.put("base", x, l) } }
                        Num { visible: dc.a.k === "swing"; label: "Swings a second"; tip: "How quick it is when the value is at full"; lo: 0.1; hi: 8; by: 0.1; v: dc.d.rate === undefined ? 1.5 : Number(dc.d.rate); std: 1.5; put: function (x, l) { dc.put("rate", x, l) } }
                        UiChoice { visible: dc.a.k === "swing"; label: "Timing"; tip: "Give the left arm Together and the right one Opposite, and they swing like walking"; options: [{ k: "0", n: "Together" }, { k: "0.25", n: "¼ later" }, { k: "0.5", n: "Opposite" }, { k: "0.75", n: "¾ later" }]; current: "" + (dc.d.offset || 0); onPicked: (k) => dc.put("offset", Number(k)) }
                        ColourPicker { visible: dc.a.k === "colour"; alphaOn: false; value: dc.d.colour || "#FF3B30"; onChanging: (c) => dc.put("colour", "" + c, true); onPicked: (c) => dc.put("colour", "" + c) }
                        UiFold { visible: dc.f.u !== undefined; label: "Starts and finishes"; tip: H.tip("me_range"); value: dc.d.from !== undefined || dc.d.to !== undefined ? (dc.d.from === undefined ? dc.f.lo : dc.d.from) + " to " + (dc.d.to === undefined ? dc.f.hi : dc.d.to) : ""
                            Num { label: "Starts at"; lo: dc.f.lo || 0; hi: (dc.f.hi || 1) * (dc.f.k === "speed" ? 1.3 : 1.15); by: dc.f.step || 0.1; u: dc.f.u || ""; v: dc.d.from === undefined ? dc.f.lo || 0 : Number(dc.d.from); std: dc.f.lo || 0; put: function (x, l) { dc.put("from", x, l) } }
                            Num { label: "Full at"; lo: dc.f.lo || 0; hi: (dc.f.hi || 1) * (dc.f.k === "speed" ? 1.3 : 1.15); by: dc.f.step || 0.1; u: dc.f.u || ""; v: dc.d.to === undefined ? dc.f.hi || 1 : Number(dc.d.to); std: dc.f.hi || 1; put: function (x, l) { dc.put("to", x, l) } } }
                    }
                }
            }
            UiButton { label: "+  Add an action"; tip: H.tip("me_does"); onClicked: pp.me.editDoes(function (l) { l.push(A.fresh("turn", l.length ? l[l.length - 1].follow : "speed")) }) }
            Repeater {                              // what only Blender can set up: shown, and can be taken away
                model: pp.part ? (pp.st.rules || []).map(function (r, i) { return { r: r, i: i } }).filter(function (q) { return q.r.part === pp.part.name }) : []
                Item { required property var modelData; width: parent ? parent.width : 0; height: 32
                    Text { width: parent.width - 44; anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fsSmall; text: "Set up in Blender: " + (modelData.r.keys ? "follows a path of poses" : "does a roll") + " with " + A.follow(modelData.r.when).n.toLowerCase() }
                    UiButton { anchors.right: parent.right; icon: "✕"; tip: "Take it away"; onClicked: { var i = modelData.i; pp.me.edit(function (s) { s.rules.splice(i, 1) }) } } } }
            Text { visible: pp.part !== null && pp.part.bend !== undefined; width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fsSmall; text: "This part bends like a tongue or a scarf. That was set up in Blender and is kept as it is." }
        }

        // ================= where it turns
        UiSection {
            title: "Where it turns"; shown: pp.me !== null && (pp.me.isPart || (pp.part !== null && pp.part.role === "wheel")); tip: H.tip("me_pivot")
            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fsSmall; text: "The orange dot. An arm turns at the shoulder, a door at its hinge. Drag the dot, or use a button." }
            Flow { width: parent.width; spacing: S.sp1
                Repeater { model: A.spots; UiButton { required property var modelData; label: modelData.n; onClicked: { var z = ModelEd.sizeOf(pp.part.pieces), k = modelData.k; pp.me.editPart(function (p) { p.pivot = A.pivotAt(z, k) }) } } }
                UiButton { label: "Click on the model"; active: pp.me !== null && pp.me.placing; onClicked: { pp.me.mode = "look"; pp.me.placing = !pp.me.placing } } }
            Repeater { model: ["Sideways", "Up / down", "Forwards / back"]
                Num { required property int index; required property string modelData; label: modelData; readonly property var bx: pp.part ? ModelEd.sizeOf(pp.part.pieces) : ({ lo: [0, 0, 0], hi: [1, 1, 1] }); readonly property real pad: Math.max(0.3, bx.hi[index] - bx.lo[index])
                      lo: Math.round((bx.lo[index] - pad) * 100) / 100; hi: Math.round((bx.hi[index] + pad) * 100) / 100; by: 0.005; u: "m"; v: pp.part ? pp.part.pivot[index] : 0; put: function (x, l) { var i = index; pp.me.editPart(function (p) { p.pivot[i] = x }, l) } } }
        }
        // ================= what it is fixed to
        UiSection {
            title: "Fixed to"; shown: pp.me !== null && pp.me.isPart && ModelEd.kind === "model"; tip: H.tip("me_parent"); note: pp.part ? A.nice(pp.part.parent || "Body") : ""
            UiDropdown { label: "Moves along with"; tip: H.tip("me_parent"); current: pp.part ? pp.part.parent || "" : ""; onPicked: (k) => pp.me.editPart(function (p) { p.parent = k })
                options: { if (!pp.part || !pp.me) return []; var ps = pp.me.parts, down = [pp.part.name]; for (var n = 0; n < ps.length; ++n) ps.forEach(function (p) { if (p.parent && down.indexOf(p.parent) >= 0 && down.indexOf(p.name) < 0) down.push(p.name) })
                    return [{ k: "", n: "The body" }].concat(ps.filter(function (p) { return p.role === "part" && down.indexOf(p.name) < 0 }).map(function (p) { return { k: p.name, n: A.nice(p.name) } })) } }
            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fsSmall; text: "Fix a hand to its arm and it goes wherever the arm goes." }
        }
        // ================= poses that change with the speed
        UiSection {
            id: ps; title: "Poses by speed"; open: pp.posed; shown: pp.me !== null && ModelEd.kind === "model" && pp.movable; tip: H.tip("me_poses"); note: (pp.st.states || []).length ? "" + (pp.st.states || []).length : ""
            readonly property var list: pp.st.states || []
            readonly property int at: Math.min(pp.me ? pp.me.stateAt : 0, list.length - 1)
            readonly property var now: at >= 0 ? list[at] : null
            readonly property string who: pp.whole ? "model" : pp.part ? pp.part.name : ""
            readonly property var pose: now && now.pose && now.pose[who] ? now.pose[who] : ({})
            function put(f, live) { var i = at, w = who; pp.me.edit(function (s) { var t = s.states[i]; t.pose = t.pose || {}; var p = t.pose[w] = t.pose[w] || { rot: [0, 0, 0], swing: [0, 0, 0], offset: 0 }; p.rot = p.rot || [0, 0, 0]; p.swing = p.swing || [0, 0, 0]; f(p, t) }, live) }
            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fsSmall; text: "The model can stand, walk, run or fly depending on how fast you go. Pick a pose, then set where this part is held in it." }
            Flow { width: parent.width; spacing: S.sp1
                Repeater { model: ps.list.length; UiButton { required property int index; readonly property var s: ps.list[index] || ({}); active: index === ps.at; label: (s.name || "Pose") + ", " + (s.from || 0) + " mph"; onClicked: { pp.me.stateAt = index; pp.me.setTest("speed", (s.from || 0) + (index ? 8 : 0)) } } }
                UiButton { label: "+  Add a pose"; tip: H.tip("me_poses"); onClicked: { var l = ps.list, f = l.length ? Number(l[l.length - 1].from || 0) + 30 : 0
                    pp.me.edit(function (s) { s.states = s.states || []; if (!s.states.length) s.states.push({ name: "Standing", from: 0 }); s.states.push({ name: s.states.length === 1 ? "Moving" : "Faster", from: s.states.length === 1 ? 5 : f, cadence: [1, 2.6], full: 60, pose: {} }) }); pp.me.stateAt = pp.st.states.length - 1; pp.me.setTest("speed", (s2(pp.st.states.length - 1).from || 0) + 8) }
                    function s2(i) { return pp.st.states[i] || {} } } }
            Column { width: parent.width; visible: ps.now !== null; spacing: S.sp3
                Num { visible: ps.at > 0; label: "This pose starts at"; lo: 1; hi: 150; by: 1; u: "mph"; v: ps.now ? Number(ps.now.from || 0) : 0; put: function (x, l) { ps.put(function (p, t) { t.from = x }, l) } }
                Num { visible: ps.now !== null && ps.now.cadence !== undefined; label: "Steps a second, going fast"; lo: 0.2; hi: 6; by: 0.1; v: ps.now && ps.now.cadence ? ps.now.cadence[1] : 1; put: function (x, l) { ps.put(function (p, t) { t.cadence = [t.cadence ? Math.min(t.cadence[0], x) : 1, x] }, l) } }
                UiHead { text: "Held" }
                Repeater { model: A.turnWays; Num { required property var modelData; required property int index; label: modelData.n; lo: -180; hi: 180; by: 1; u: "°"; std: 0; v: (ps.pose.rot || [0, 0, 0])[index]; put: function (x, l) { var i = index; ps.put(function (p) { p.rot[i] = x }, l) } } }
                UiHead { text: "Swings" }
                Repeater { model: A.turnWays; Num { required property var modelData; required property int index; label: modelData.n; lo: -90; hi: 90; by: 1; u: "°"; std: 0; v: (ps.pose.swing || [0, 0, 0])[index]; put: function (x, l) { var i = index; ps.put(function (p, t) { p.swing[i] = x; if (!t.cadence) { t.cadence = [1, 2.6]; t.full = 60 } }, l) } } }
                UiChoice { label: "Timing"; tip: "Legs that take turns: one Together, the other Opposite"; options: [{ k: "0", n: "Together" }, { k: "90", n: "¼ later" }, { k: "180", n: "Opposite" }, { k: "270", n: "¾ later" }]; current: "" + (ps.pose.offset || 0); onPicked: (k) => ps.put(function (p) { p.offset = Number(k) }) }
                UiButton { visible: ps.at > 0; label: "Remove this pose"; danger: true; onClicked: { var i = ps.at; pp.me.edit(function (s) { s.states.splice(i, 1); if (s.states.length === 1 && !Object.keys(s.states[0].pose || {}).length) s.states = [] }); pp.me.stateAt = Math.max(0, i - 1) } }
            }
        }
        // ================= colours and textures
        UiSection {
            id: lk; title: "Colours and textures"; shown: pp.part !== null || pp.whole; open: pp.part !== null && pp.part.role === "body"; tip: H.tip("me_look")
            readonly property var mats: { ModelEd.meshes; return pp.me ? pp.me.matsOf(pp.whole ? null : [pp.me.sel]) : [] }
            Repeater { model: lk.mats
                UiFold {
                    id: mf; required property string modelData; readonly property string m: modelData; label: pp.me.matName(m); tip: "Parts with the same material share these settings"
                    open: lk.mats.length === 1
                    readonly property var mp: (pp.st.maps || {})[m] || null
                    value: mp ? "Texture" : pp.view ? pp.view.colourOf(m).toUpperCase() : ""
                    UiHead { text: "Texture" }
                    Grid { width: parent.width; columns: 4; spacing: S.sp1
                        Repeater { model: mf.open ? [{ name: "None", url: "" }].concat((Studio.assets.materials || []).filter(function (a) { return a.pic && !a.problem })) : []
                            Rectangle { id: tx; required property var modelData; width: (parent.width - 3 * S.sp1) / 4; height: width + 16; radius: S.radius; color: txm.containsMouse ? S.hover : S.row; readonly property bool now: tx.modelData.url === "" ? mf.mp === null : mf.mp !== null && mf.mp.name === tx.modelData.name; border.color: now ? S.accent : S.line; border.width: now ? 2 : 1
                                Image { x: 3; y: 3; width: parent.width - 6; height: width; asynchronous: true; source: tx.modelData.url; sourceSize.width: 96; fillMode: Image.PreserveAspectCrop }
                                Text { visible: tx.modelData.url === ""; anchors.centerIn: parent; text: "None"; color: S.dim; font.pixelSize: S.fsSmall }
                                Text { visible: tx.modelData.url !== ""; anchors.bottom: parent.bottom; anchors.bottomMargin: 2; x: 3; width: parent.width - 6; elide: Text.ElideRight; text: tx.modelData.name; color: S.dim; font.pixelSize: S.fsSmall - 2 }
                                UiTip { text: tx.modelData.name; hovered: txm.containsMouse }
                                MouseArea { id: txm; anchors.fill: parent; hoverEnabled: true; onClicked: { var a = tx.modelData, m = mf.m
                                    if (a.url === "") { pp.me.edit(function (s) { var o = s.maps || {}; delete o[m]; s.maps = o }); return }
                                    var f = ModelEd.useTexture(m, a, 0.5); if (f === "") return
                                    pp.me.edit(function (s) { var o = s.maps || {}; o[m] = { file: f, name: a.name, bumps: a.set === true, tile: (o[m] || {}).tile || 0.5 }; s.maps = o; s.colours = s.colours || {}; s.colours[m] = "#FFFFFF"; if (a.set) { s.rough = s.rough || {}; s.rough[m] = 1; s.metal = s.metal || {}; s.metal[m] = a.maps && a.maps.metal ? 1 : 0 } }) } } } } }
                    Num { visible: mf.mp !== null && mf.mp.tile > 0; label: "Texture size"; tip: "How wide one copy of the picture is on the model"; lo: 0.05; hi: 4; by: 0.05; u: "m"; v: mf.mp ? Number(mf.mp.tile || 0.5) : 0.5; std: 0.5; put: function (x, l) { var m = mf.m; pp.me.edit(function (s) { s.maps[m].tile = x }, l) } }
                    UiFold { label: mf.mp ? "Tint" : "Colour"; value: pp.view ? pp.view.colourOf(mf.m).toUpperCase() : ""
                        ColourPicker { alphaOn: false; value: pp.view ? pp.view.colourOf(mf.m) : "#888888"; onChanging: (c) => pp.me.setMat("colours", mf.m, "" + c, true); onPicked: (c) => pp.me.setMat("colours", mf.m, "" + c) } }
                    Num { label: "Shiny"; tip: "0 = dull, 1 = polished"; v: pp.view ? 1 - pp.view.roughOf(mf.m) : 0; put: function (x, l) { pp.me.setMat("rough", mf.m, Math.round((1 - x) * 100) / 100, l) } }
                    Num { label: "Metal"; v: pp.view ? pp.view.metalOf(mf.m) : 0; put: function (x, l) { pp.me.setMat("metal", mf.m, x, l) } }
                    Num { label: "Glows"; tip: "Always lit, like a neon tube"; hi: 2; by: 0.05; std: 0; v: pp.st && (pp.st.glow || {})[mf.m] !== undefined ? Number(pp.st.glow[mf.m]) : 0; put: function (x, l) { pp.me.setMat("glow", mf.m, x > 0 ? x : "", l) } }
                    Num { label: "See-through"; v: pp.view ? Math.round((1 - pp.view.alphaOf(mf.m)) * 100) / 100 : 0; hi: 0.95; put: function (x, l) { pp.me.setMat("alpha", mf.m, Math.round((1 - x) * 100) / 100, l) } }
                } }
        }
        // ================= cut
        UiSection {
            title: "Cut in two"; open: true; shown: pp.me !== null && pp.me.mode === "cut" && pp.part !== null; tip: H.tip("me_cut")
            UiChoice { label: "Which way"; options: [{ k: "1", n: "Across" }, { k: "0", n: "Down the side" }, { k: "2", n: "Front to back" }]; current: "" + (pp.me ? pp.me.cutAxis : 1); onPicked: (k) => pp.me.cutAxis = Number(k) }
            UiSlider { label: "Where"; valueText: Math.round((pp.me ? pp.me.cutAt : 0) * 100) + " %"; from: 0; to: 100; value: pp.me ? pp.me.cutAt : 0.5; onMoved: (x) => pp.me.cutAt = x }
            UiButton { label: "Cut"; primary: true; onClicked: { var r = ModelEd.cut(pp.part.pieces, pp.me.cutAxis, pp.me.cutPos); if (!r[0].length || !r[1].length) return; pp.me.editPart(function (p) { p.pieces = r[0].concat(r[1]) }); pp.me.mode = "pick"; pp.me.setPicks(r[1]) } }
            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fsSmall; text: "The bit past the sheet is then picked, ready to make into a part of its own." }
        }
        // ================= wheels
        UiSection {
            title: "Is it a wheel?"; shown: pp.me !== null && ModelEd.kind === "model" && (pp.me.isPart || (pp.part !== null && pp.part.role === "wheel")); tip: H.tip("me_wheel"); note: pp.part && pp.part.role === "wheel" ? "Yes" : "No"
            UiDropdown { label: "Which one"; options: A.wheels.filter(function (w) { return w.k === "" || !pp.me || !pp.me.parts.some(function (p) { return p.wheel === w.k && p.role === "wheel" && p.uid !== pp.me.uid }) }); current: pp.part && pp.part.role === "wheel" ? pp.part.wheel : ""
                onPicked: (k) => { var z = ModelEd.sizeOf(pp.part.pieces); pp.me.editPart(function (p, s) { if (k === "") { p.role = "part"; delete p.wheel; p.name = pp.me.freeName(p.name, { parts: s.parts.filter(function (q) { return q !== p }) }) } else { p.role = "wheel"; p.wheel = k; p.parent = ""; p.does = []; p.pivot = A.pivotAt(z, "mid") } }); if (k !== "") pp.me.setTest("speed", 30) } }
        }
        // ================= the whole model
        UiSection {
            id: sz
            title: "Size and direction"; shown: pp.whole || (pp.part !== null && pp.part.role === "body"); open: pp.whole; tip: H.tip("me_size")
            readonly property var bx: { pp.st; return pp.me ? pp.me.all() : ({ lo: [0, 0, 0], hi: [0, 0, 0] }) }
            UiField { width: parent.width; label: "Called"; labelW: 60; text: pp.st.name || ""; tip: "Its name in the Studio's lists"; onDone: { var n = text.trim(); if (n !== "" && n !== pp.st.name) pp.me.edit(function (s) { s.name = n }) } }
            function m(i) { return Math.round((bx.hi[i] - bx.lo[i]) * 100) / 100 + " m" }
            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fsSmall; text: "The blue arrow on the ground is the way it drives. It is " + sz.m(2) + " long, " + sz.m(0) + " wide and " + sz.m(1) + " tall." }
            Flow { width: parent.width; spacing: S.sp1
                UiButton { label: "Turn left"; onClicked: pp.me.reshapeAll(Qt.vector3d(0, 90, 0), 1, false) } UiButton { label: "Turn right"; onClicked: pp.me.reshapeAll(Qt.vector3d(0, -90, 0), 1, false) }
                UiButton { label: "Tip forward"; onClicked: pp.me.reshapeAll(Qt.vector3d(90, 0, 0), 1, true) } UiButton { label: "Tip back"; onClicked: pp.me.reshapeAll(Qt.vector3d(-90, 0, 0), 1, true) }
                UiButton { label: "Smaller"; tip: "A tenth smaller"; onClicked: pp.me.reshapeAll(Qt.vector3d(0, 0, 0), 0.9, false) } UiButton { label: "Bigger"; tip: "A tenth bigger"; onClicked: pp.me.reshapeAll(Qt.vector3d(0, 0, 0), 1 / 0.9, false) }
                UiButton { label: "Stand on the ground"; tip: "In the middle, with its feet on the ground"; onClicked: pp.me.reshapeAll(Qt.vector3d(0, 0, 0), 1, true) } }
            UiHead { text: "Keep it" }
            UiField { id: copyN; width: parent.width; label: "New name"; labelW: 80; placeholder: "for a copy" }
            Flow { width: parent.width; spacing: S.sp1
                UiButton { label: "Save as a copy"; enabled: copyN.text.trim() !== ""; tip: H.tip("me_save"); onClicked: { if (ModelEd.saveAs(copyN.text)) { copyN.text = ""; pp.me.shot() } } }
                UiButton { visible: ModelEd.hasBackup; label: "Put it back as it was"; danger: true; tip: "Undo everything the Model editor ever changed on this one"; onClicked: pp.me.ask = "back" } }
        }
        Item { width: 1; height: S.sp2 }
        UiButton { x: S.sp4; visible: pp.me !== null && (pp.me.isPart || (pp.part !== null && pp.part.role === "wheel")); label: "Back into the body"; danger: true; tip: "It stops being a part of its own. Nothing is lost"; onClicked: pp.me.backToBody() }
    }
}
