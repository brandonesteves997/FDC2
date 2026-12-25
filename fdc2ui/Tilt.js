.pragma library
// S3v: one 3D tilt for every item (gauges, buttons, cards, pictures, widgets ...), always around the item's centre.
// Two angles, each -85 to 85 degrees (85 is practically edge-on):
//   lr: turn left / right. Positive: the right side goes away, the left side comes towards you.
//   ud: tilt up / down. Positive: the top goes away (leans back), the bottom comes towards you.
// Kept in the item's fx as tiltlr and tiltud. Older themes are read too: a card's ctilt (left/right, ctiltdeg), a
// gauge's own tilt (cluster.tilt left/right, tiltdeg) and the buttons' lean (cluster.btilt slight/strong, btiltdeg).

var MAX = 85

function num(v) { return v !== undefined && v !== null && v !== "" && !isNaN(Number(v)) ? Number(v) : undefined }
function clamp(a) { return Math.max(-MAX, Math.min(MAX, a)) }

// [lr, ud] in degrees for an item (its cfg), new settings first, else what an older theme had
function angles(cfg) {
    cfg = cfg || {}
    var fx = cfg.fx || {}, cl = cfg.cluster || {}
    var lr = num(fx.tiltlr), ud = num(fx.tiltud)
    if (lr === undefined) {
        if (fx.ctilt === "left" || fx.ctilt === "right") lr = (fx.ctilt === "left" ? -1 : 1) * (num(fx.ctiltdeg) || 16)
        else if (cl.tilt === "left" || cl.tilt === "right") lr = (cl.tilt === "left" ? -1 : 1) * (num(cl.tiltdeg) || 16)
        else lr = 0
    }
    if (ud === undefined) {
        if (cfg.type === "controls" && (cl.btilt === "slight" || cl.btilt === "strong")) ud = num(cl.btiltdeg) || (cl.btilt === "strong" ? 28 : 14)
        else ud = 0
    }
    return [clamp(lr), clamp(ud)]
}

// the same lean, and the item's turn, for something bigger that belongs to it (a sub menu round its button): about the
// point cx, cy, for a drawing up to `far` away from it. The viewer steps back for the bigger drawing, so it lies in the
// button's own plane without the far end blowing up.
function plane(Qt, cx, cy, far, rot, lr, ud) {
    if (rot === 0 && lr === 0 && ud === 0) return Qt.matrix4x4()
    var a = lr * Math.PI / 180, b = ud * Math.PI / 180, r = rot * Math.PI / 180, d = 5 * Math.max(1, far)
    var ca = Math.cos(a), sa = Math.sin(a), cb = Math.cos(b), sb = Math.sin(b)
    var lean = Qt.matrix4x4(ca, sa * sb, 0, 0,  0, cb, 0, 0,  0, 0, 1, 0,  sa / d, -sb * ca / d, 0, 1)
    var turn = Qt.matrix4x4(Math.cos(r), -Math.sin(r), 0, 0,  Math.sin(r), Math.cos(r), 0, 0,  0, 0, 1, 0,  0, 0, 0, 1)
    var to = Qt.matrix4x4(1, 0, 0, cx, 0, 1, 0, cy, 0, 0, 1, 0, 0, 0, 0, 1), from = Qt.matrix4x4(1, 0, 0, -cx, 0, 1, 0, -cy, 0, 0, 1, 0, 0, 0, 0, 1)
    return to.times(lean).times(turn).times(from)
}

// the 2D perspective transform for a w x h item turned lr and tilted ud around its centre. The viewer stands
// 2.5 x the item's longer side away, so a small item and a big one lean alike (Qt's own Rotation always uses 1024 px,
// which looks flat on small items and wild on big ones). Returns a Qt matrix4x4.
function matrix(Qt, w, h, lr, ud) {
    if (!(w > 0 && h > 0) || (lr === 0 && ud === 0)) return Qt.matrix4x4()
    var a = lr * Math.PI / 180, b = ud * Math.PI / 180
    var d = 2.5 * Math.max(w, h)
    var ca = Math.cos(a), sa = Math.sin(a), cb = Math.cos(b), sb = Math.sin(b)
    var cx = w / 2, cy = h / 2
    // about the centre (x, y measured from it):  X = x cos a + y sin a sin b,  Y = y cos b,
    // Z (towards the viewer) = -x sin a + y sin b cos a,  seen at  d / (d - Z)
    var m = Qt.matrix4x4(ca, sa * sb, 0, 0,
                         0,  cb,      0, 0,
                         0,  0,       1, 0,
                         sa / d, -sb * ca / d, 0, 1)
    var to = Qt.matrix4x4(1, 0, 0, cx, 0, 1, 0, cy, 0, 0, 1, 0, 0, 0, 0, 1)
    var from = Qt.matrix4x4(1, 0, 0, -cx, 0, 1, 0, -cy, 0, 0, 1, 0, 0, 0, 0, 1)
    return to.times(m).times(from)
}
