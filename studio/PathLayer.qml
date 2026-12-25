import QtQuick
import "UiStyle.js" as S
import "ItemModel.js" as M
import "TiltFit.js" as TiltFit
import "qrc:/FDC2/PathShape.js" as PS
import "qrc:/FDC2/Tilt.js" as Tilt

// The pen tool on the canvas: a gauge's own line (cluster.gp), point by point, wherever the gauge is, turned and leaned with it.
// Editing: drag a point or a handle, click the line for a new point, Delete removes, the arrows nudge.
// Drawing (insp.pathDraft): click for a point, click and drag for a curve, the first point closes, Enter or a double-click ends.
Item {
    id: pl
    property var insp
    property var ov                             // the canvas overlay: where items are
    property string sel: ""
    signal zoom(real x, real y, real k)
    readonly property bool on: insp.pathOnScreen && insp.isPath && sel !== "" && insp.item !== null
    readonly property bool drawing: on && insp.pathDraft !== null
    visible: on
    onOnChanged: if (on) Qt.callLater(function () { ma.forceActiveFocus() })
    onDrawingChanged: if (drawing) Qt.callLater(function () { ma.forceActiveFocus() })
    readonly property var o: on ? insp.item : null
    readonly property var box: on ? ov.rectOf(sel) : null
    readonly property var lean: on ? Tilt.angles(o) : [0, 0]
    readonly property bool fx_: on && o.lim !== undefined && o.lim.inv === true       // the gauge is flipped: so are its points
    readonly property bool fy_: on && o.lim !== undefined && o.lim.inv2 === true
    readonly property var gp: drawing ? { pts: insp.pathDraft } : insp.gpNow
    property var guides: []
    property point mouse: Qt.point(-1, -1)
    function stepBack() { if (drawing) { if (insp.pathDraft.length >= 2) finish(false); else insp.pathDraft = null } else if (insp.pathSel >= 0) insp.pathSel = -1; else insp.pathOnScreen = false }

    function toPx(fx, fy) {
        if (fx_) fx = 1 - fx
        if (fy_) fy = 1 - fy
        var W = ov.sw / ov.sh, bw = box.w * W, bh = box.h, m = Math.min(bw, bh), R = Math.PI / 180, f = o.fx || ({})
        var pad = o.bare === true ? 0.01 : 0.04 + 0.012 * Number(f.radius || 1), cs = Number(f.cscale || 1)
        var lb = insp.liveBox || [pad * m / bw, pad * m / bh, 1 - 2 * pad * m / bw, 1 - 2 * pad * m / bh]
        var q = TiltFit.at((box.x + box.w / 2) * W, box.y + box.h / 2, bw, bh, Number(f.rot || 0) * R, lean[0] * R, lean[1] * R, (lb[0] + fx * lb[2] - 0.5) * cs * 2, (lb[1] + fy * lb[3] - 0.5) * cs * 2)
        return { x: ov.sx + q[0] * ov.sh, y: ov.sy + q[1] * ov.sh }
    }
    function toFrac(px, py) {
        var x = 0.5, y = 0.5, e = 0.002
        for (var i = 0; i < 8; ++i) {
            var a = toPx(x, y), b = toPx(x + e, y), c = toPx(x, y + e)
            var xx = (b.x - a.x) / e, xy = (c.x - a.x) / e, yx = (b.y - a.y) / e, yy = (c.y - a.y) / e, d = xx * yy - xy * yx, dx = px - a.x, dy = py - a.y
            if (Math.abs(d) < 1e-6) break
            x += (dx * yy - dy * xy) / d; y += (dy * xx - dx * yx) / d
        }
        return { x: x, y: y }
    }
    readonly property var size: { var k = [ov.sw, ov.sh, insp.liveBox]; if (!on || !box) return [1, 1]
                                  var a = toPx(0, 0.5), b = toPx(1, 0.5), c = toPx(0.5, 0), d = toPx(0.5, 1); return [Math.max(1, Math.hypot(b.x - a.x, b.y - a.y)), Math.max(1, Math.hypot(d.x - c.x, d.y - c.y))] }
    function dist(fx, fy, px, py) { var a = toPx(fx, fy); return Math.hypot(a.x - px, a.y - py) }
    // what is under the mouse: { h: "in" | "out" } a handle of the picked point, { p: i } a point, { i, t } a place on the line, or null
    function hit(px, py) {
        var P = gp.pts, s = insp.pathSel, i, best = -1, bd = 12
        if (!drawing && s >= 0 && s < P.length && P[s][2] === 2) {
            if ((P[s][5] || P[s][6]) && dist(P[s][0] + P[s][5], P[s][1] + P[s][6], px, py) < 9) return { h: "out" }
            if ((P[s][3] || P[s][4]) && dist(P[s][0] + P[s][3], P[s][1] + P[s][4], px, py) < 9) return { h: "in" }
        }
        for (i = 0; i < P.length; ++i) { var d = dist(P[i][0], P[i][1], px, py); if (d < bd) { bd = d; best = i } }
        if (best >= 0) return { p: best }
        if (drawing) return null
        var f = toFrac(px, py), n = PS.nearest(gp, f.x, f.y, size[0], size[1])
        return n.d < 9 ? { i: n.i, t: n.t } : null
    }
    // the edges and middle of the gauge, the other points, and where they are mirrored
    function snap(x, y, skip, free) {
        var g = []
        if (!free) [0, 1].forEach(function (ax) {
            var v = ax ? y : x, tol = 6 / size[ax], b = tol, at = null
            ;[0, 0.5, 1].concat([].concat.apply([], gp.pts.map(function (p, i) { return i === skip ? [] : [p[ax], 1 - p[ax]] }))).forEach(function (t) { if (Math.abs(t - v) < b) { b = Math.abs(t - v); at = t } })
            if (at !== null) { if (ax) y = at; else x = at; g.push([ax, at]) }
        })
        guides = g
        return { x: Math.round(Math.max(-0.25, Math.min(1.25, x)) * 10000) / 10000, y: Math.round(Math.max(-0.25, Math.min(1.25, y)) * 10000) / 10000 }
    }
    function finish(closed) {
        var P = insp.pathDraft
        if (!P || P.length < 2) { insp.pathDraft = null; return }
        var g = { pts: JSON.parse(JSON.stringify(P)) }
        if (closed && P.length > 2) g.closed = true
        insp.pathDraft = null; insp.pathSel = -1; insp.pathPut(g)
    }

    Canvas {
        id: cv
        anchors.fill: parent
        property var key: [pl.on, pl.o, pl.gp, pl.insp.pathSel, pl.guides, pl.drawing ? pl.mouse : null, ma.what, pl.insp.liveBox, ov.sw, ov.sh, ov.sx, ov.sy]
        onKeyChanged: requestPaint()
        onPaint: {
            var g = getContext("2d"); g.reset()
            if (!pl.on || !pl.box) return
            var P = pl.gp.pts, i, a, b, s = pl.insp.pathSel
            function line(pts, w, c) { g.beginPath(); for (var k = 0; k < pts.length; ++k) { if (k === 0) g.moveTo(pts[0].x, pts[0].y); else g.lineTo(pts[k].x, pts[k].y) } g.lineWidth = w; g.strokeStyle = c; g.stroke() }
            line([pl.toPx(0, 0), pl.toPx(1, 0), pl.toPx(1, 1), pl.toPx(0, 1), pl.toPx(0, 0)], 1, "rgba(255,255,255,0.28)")
            pl.guides.forEach(function (d) { line(d[0] === 0 ? [pl.toPx(d[1], -0.15), pl.toPx(d[1], 1.15)] : [pl.toPx(-0.15, d[1]), pl.toPx(1.15, d[1])], 1, S.guide) })
            function run(gp) { var pts = [], m = gp.closed ? gp.pts.length : gp.pts.length - 1; for (var k = 0; k < m; ++k) { var q = PS.seg(gp, k), n = PS.straight(q) ? 1 : 20; for (var j = k ? 1 : 0; j <= n; ++j) { var z = PS.bez(q, j / n); pts.push(pl.toPx(z[0], z[1])) } } return pts }
            if (P.length > 1) {
                if (pl.gp.pair) line(run(PS.mirrored(pl.gp, pl.gp.pair)), 1.5, "rgba(255,255,255,0.45)")
                var L = run(pl.gp); line(L, 5, "rgba(0,0,0,0.5)"); line(L, 2, S.white)
                if (!pl.drawing) {                               // an arrow at the start shows which way the scale runs
                    var G = PS.build(pl.gp, 1, 1), z0 = G.at(0.03), z1 = G.at(0.075); a = pl.toPx(z0[0], z0[1]); b = pl.toPx(z1[0], z1[1])
                    var an = Math.atan2(b.y - a.y, b.x - a.x); g.fillStyle = S.accent; g.beginPath(); g.moveTo(b.x + Math.cos(an) * 8, b.y + Math.sin(an) * 8)
                    g.lineTo(b.x + Math.cos(an + 2.4) * 9, b.y + Math.sin(an + 2.4) * 9); g.lineTo(b.x + Math.cos(an - 2.4) * 9, b.y + Math.sin(an - 2.4) * 9); g.closePath(); g.fill()
                }
            }
            if (pl.drawing && P.length > 0 && pl.mouse.x >= 0 && !ma.pressed) { a = pl.toPx(P[P.length - 1][0], P[P.length - 1][1]); line([a, pl.mouse], 1, S.accentHi) }
            function grip(p, r) { g.fillStyle = S.accent; g.strokeStyle = S.white; g.lineWidth = 1.5; g.beginPath(); g.arc(p.x, p.y, r, 0, 6.2832); g.fill(); g.stroke() }
            var hs = pl.drawing ? (ma.d && P.length > 0 ? P.length - 1 : -1) : s
            if (hs >= 0 && hs < P.length && P[hs][2] === 2) [[3, 4], [5, 6]].forEach(function (k) {
                if (!P[hs][k[0]] && !P[hs][k[1]]) return
                a = pl.toPx(P[hs][0], P[hs][1]); b = pl.toPx(P[hs][0] + P[hs][k[0]], P[hs][1] + P[hs][k[1]]); line([a, b], 1.5, S.accent); grip(b, 5) })
            for (i = 0; i < P.length; ++i) {
                a = pl.toPx(P[i][0], P[i][1]); var hot = i === s && !pl.drawing || (ma.what && ma.what.p === i), r = hot ? 8 : 6.5
                g.fillStyle = i === s && !pl.drawing ? S.white : S.accent; g.strokeStyle = i === s && !pl.drawing ? S.accent : S.white; g.lineWidth = 2; g.beginPath()
                if (P[i][2]) g.arc(a.x, a.y, r, 0, 6.2832); else g.rect(a.x - r + 1, a.y - r + 1, r * 2 - 2, r * 2 - 2)
                g.fill(); g.stroke()
            }
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true; preventStealing: true; acceptedButtons: Qt.AllButtons
        property var d: null
        property var what: null                 // under the mouse
        Accessible.role: Accessible.Canvas; Accessible.name: "The gauge's line"
        cursorShape: d ? Qt.ClosedHandCursor : pl.drawing ? Qt.CrossCursor : !what ? Qt.ArrowCursor : what.p !== undefined || what.h ? Qt.SizeAllCursor : Qt.PointingHandCursor
        onPressed: (m) => {
            forceActiveFocus()
            if (m.button !== Qt.LeftButton) return
            var f = pl.toFrac(m.x, m.y), w = pl.hit(m.x, m.y), g
            if (pl.drawing) {
                var P = pl.insp.pathDraft
                if (w && P.length > 2 && w.p === 0) { pl.finish(true); return }
                if (w && P.length > 1 && w.p === P.length - 1) { pl.finish(false); return }          // a double-click, or the last point again
                var q = pl.snap(f.x, f.y, -1, (m.modifiers & Qt.AltModifier) !== 0)
                d = { draw: true, x: m.x, y: m.y, went: false }
                pl.insp.pathDraft = P.concat([PS.pt(q.x, q.y, 0)]); pl.guides = []
                return
            }
            if (!w) { pl.insp.pathSel = -1; return }
            g = PS.clone(pl.gp)
            var fresh = false
            if (w.i !== undefined) { g = PS.insert(g, w.i, Math.max(0.03, Math.min(0.97, w.t))); w = { p: w.i + 1 }; fresh = true }
            if (w.p !== undefined) pl.insp.pathSel = w.p
            d = { h: w.h || "", i: pl.insp.pathSel, g: g, x: m.x, y: m.y, f: f, went: fresh, last: fresh ? g : null }
            if (fresh) pl.insp.pathMove(g)
        }
        onPositionChanged: (m) => {
            pl.mouse = Qt.point(m.x, m.y)
            if (!d) { var w = pl.hit(m.x, m.y); if (JSON.stringify(w) !== JSON.stringify(what)) what = w; return }
            if (!d.went && Math.hypot(m.x - d.x, m.y - d.y) < 4) return
            d.went = true
            var f = pl.toFrac(m.x, m.y), alt = (m.modifiers & Qt.AltModifier) !== 0
            if (d.draw) {                        // pulling its handles out as it is put down
                var P = JSON.parse(JSON.stringify(pl.insp.pathDraft)), l = P[P.length - 1], hx = PS.r4(f.x - l[0]), hy = PS.r4(f.y - l[1])
                l[2] = 2; l[5] = hx; l[6] = hy; l[3] = -hx; l[4] = -hy; pl.insp.pathDraft = P
                return
            }
            var g = PS.clone(d.g), p = g.pts[d.i]
            if (d.h === "") { var q = pl.snap(d.g.pts[d.i][0] + f.x - d.f.x, d.g.pts[d.i][1] + f.y - d.f.y, d.i, alt); p[0] = q.x; p[1] = q.y }
            else {
                var a = d.h === "out" ? 5 : 3, b = d.h === "out" ? 3 : 5, vx = f.x - p[0], vy = f.y - p[1]
                p[a] = PS.r4(vx); p[a + 1] = PS.r4(vy)
                if (!alt) {                      // the other handle stays opposite, as long as it was; Alt lets it go its own way
                    var sx = pl.size[0], sy = pl.size[1], len = Math.hypot(d.g.pts[d.i][b] * sx, d.g.pts[d.i][b + 1] * sy), n = Math.hypot(vx * sx, vy * sy) || 1
                    p[b] = PS.r4(-vx * sx / n * len / sx); p[b + 1] = PS.r4(-vy * sy / n * len / sy)
                }
            }
            d.last = g; pl.insp.pathMove(g)
        }
        onReleased: done()
        onCanceled: done()
        function done() { if (d && !d.draw && d.went && d.last) pl.insp.pathPut(d.last); d = null; pl.guides = [] }
        onWheel: (w) => pl.zoom(w.x, w.y, w.angleDelta.y > 0 ? 1.15 : 1 / 1.15)
        Timer { id: nudgeEnd; property int mark: -1; interval: 700; onTriggered: { Studio.undoJoin(mark); mark = -1 } }
        Keys.onPressed: (e) => {
            var s = pl.insp.pathSel
            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { e.accepted = true; if (pl.drawing) pl.finish(false); else pl.insp.pathOnScreen = false; return }
            if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) {
                e.accepted = true
                if (pl.drawing) pl.insp.pathDraft = pl.insp.pathDraft.slice(0, -1)
                else if (s >= 0 && s < pl.gp.pts.length) { pl.insp.pathSel = -1; pl.insp.pathPut(PS.remove(pl.gp, s)) }
                return
            }
            var k = (e.modifiers & Qt.ShiftModifier) ? 10 : 1, v = e.key === Qt.Key_Left ? [-k, 0] : e.key === Qt.Key_Right ? [k, 0] : e.key === Qt.Key_Up ? [0, -k] : e.key === Qt.Key_Down ? [0, k] : null
            if (!v || pl.drawing) return
            e.accepted = true
            if (s < 0 || s >= pl.gp.pts.length) return
            if (!nudgeEnd.running) nudgeEnd.mark = Studio.undoMark()
            var g = PS.clone(pl.gp), a = pl.toPx(g.pts[s][0], g.pts[s][1]), f = pl.toFrac(a.x + v[0], a.y + v[1])
            g.pts[s][0] = PS.r4(f.x); g.pts[s][1] = PS.r4(f.y); pl.insp.pathPut(g); nudgeEnd.restart()
        }
    }
    Rectangle {                                 // what to do, above the gauge
        readonly property var c: pl.on && pl.box ? [pl.toPx(0, 0), pl.toPx(1, 0), pl.toPx(0, 1), pl.toPx(1, 1)] : [{ x: 0, y: 0 }]
        readonly property real top_: Math.min.apply(null, c.map(function (p) { return p.y }))
        readonly property real bottom_: Math.max.apply(null, c.map(function (p) { return p.y }))
        x: Math.max(4, Math.min(parent.width - width - 4, Math.min.apply(null, c.map(function (p) { return p.x })))); y: top_ > 44 ? top_ - 38 : Math.min(parent.height - height - 4, bottom_ + 14)
        height: 28; width: hint.implicitWidth + S.sp4; radius: S.radius; color: S.tipBg
        Text { id: hint; anchors.centerIn: parent; color: S.text; font.pixelSize: S.fsSmall
               text: pl.drawing ? (pl.insp.pathDraft.length === 0 ? "Click where the line starts. Click and drag for a curve." : pl.insp.pathDraft.length < 3 ? "Click for the next point, drag for a curve. Enter finishes." : "Click the first point to join it up, or press Enter to finish.")
                                : pl.insp.pathSel >= 0 ? "Drag it, or use the arrow keys. Delete removes it. Alt: no snapping." : "Drag a point. Click the line to add one. Esc finishes." }
    }
}
