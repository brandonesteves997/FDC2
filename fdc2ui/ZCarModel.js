.pragma library

// Geometry of the 2003 BMW Z4 (FDC2), built once. Car coordinates in metres:
//   x = left/right (car's own right is -x), y = up from the road, z = forward (nose +2.08, tail -2.04).
// The body is lofted from cross-sections ("stations"): a long, low bonnet, short wheelbase, tucked-in
// sills, the concave flank scoop behind the front wheel and the raised tail.

// z, half width, underside, belt line (bottom of the side glass / top of the door), shoulder, crown, flank scoop
var ST = [
    [ 2.080, .30, .46, .52, .54, .015, .00],
    [ 2.050, .55, .34, .56, .60, .035, .01],
    [ 1.980, .70, .29, .61, .68, .050, .02],
    [ 1.860, .80, .27, .66, .74, .060, .03],
    [ 1.700, .86, .26, .70, .77, .070, .04],
    [ 1.520, .89, .27, .72, .79, .075, .045],
    [ 1.350, .90, .30, .73, .80, .078, .05],
    [ 1.180, .90, .30, .75, .82, .080, .06],
    [ 1.000, .89, .29, .76, .84, .080, .07],
    [  .800, .88, .27, .77, .85, .075, .075],
    [  .600, .87, .17, .78, .86, .060, .075],
    [  .420, .86, .15, .78, .87, .040, .075],
    [  .100, .85, .14, .78, .86, .000, .08],
    [ -.250, .85, .14, .79, .87, .000, .08],
    [ -.600, .86, .15, .81, .90, .000, .08],
    [ -.950, .88, .17, .85, .94, .040, .07],
    [-1.250, .91, .30, .88, .96, .070, .055],
    [-1.550, .90, .32, .88, .955, .065, .035],
    [-1.800, .85, .35, .86, .935, .050, .02],
    [-1.960, .76, .39, .82, .905, .035, .01],
    [-2.040, .56, .44, .74, .83, .020, .00]
]
// published width 1781 mm: scale the half widths so the widest point is 0.89 m
ST.forEach(function(r) { r[1] *= .978 })
var COCKPIT_FRONT = .42, COCKPIT_REAR = -.95        // between these the roof area is open

function smooth(t) { return t * t * (3 - 2 * t) }

// interpolated station at z
function station(z) {
    var i = 0
    while (i < ST.length - 2 && z < ST[i + 1][0]) i++
    var a = ST[i], b = ST[i + 1]
    var t = Math.max(0, Math.min(1, (a[0] - z) / (a[0] - b[0])))
    t = smooth(t)
    var r = []
    for (var k = 0; k < 7; k++) r.push(a[k] + (b[k] - a[k]) * t)
    r[0] = z
    return r
}

// half cross-section (x >= 0) from the underside centre, round the flank, to the top centre
function halfRing(s, open) {
    var z = s[0], w = s[1], lo = s[2], belt = s[3], hs = s[4], cr = s[5], cc = s[6]
    var p = [[0, lo + .01, z], [w * .5, lo, z], [w * .82, lo, z]]
    var k, f, x, y
    for (k = 1; k <= 6; k++) {                                   // flank with the scoop
        f = k / 6
        x = w * (.93 + .07 * f) - w * cc * Math.sin(Math.PI * f)
        y = lo + (belt - lo) * f
        p.push([x, y, z])
    }
    for (k = 1; k <= 3; k++) {                                   // tumblehome up to the shoulder
        f = k / 3
        p.push([w * (1 - .10 * f * f - .03 * f), belt + (hs - belt) * f, z])
    }
    if (!open) {
        var xt = w * (1 - .13)
        for (k = 1; k <= 3; k++) {                               // crowned top
            f = k / 3
            p.push([xt * (1 - f), hs + cr * (1 - (1 - f) * (1 - f)), z])
        }
    }
    return p
}

// height of the top surface at (x, z) - used to lay creases on the bonnet and boot
function topY(z, x) {
    var s = station(z), xt = s[1] * .87
    var u = Math.min(1, Math.abs(x) / xt)
    return s[4] + s[5] * (1 - u * u)
}
function sideX(z, y) {                                           // x of the flank at height y
    var s = station(z), f = Math.max(0, Math.min(1, (y - s[2]) / (s[3] - s[2])))
    return s[1] * (.93 + .07 * f) - s[1] * s[6] * Math.sin(Math.PI * f)
}

var JKEY = { 2: 1, 9: 1, 12: 1 }                                 // emphasised longitudinal lines: sill, belt, shoulder

// the whole shell: vertices + segments (index pairs) + their weight (1 thin mesh, 2 character line)
function buildShell() {
    var rings = []
    var zs = []
    for (var i = 0; i < ST.length; i++) {
        zs.push(ST[i][0])
        if (i < ST.length - 1) zs.push((ST[i][0] + ST[i + 1][0]) / 2)
    }
    zs.forEach(function(z) {
        var open = z < COCKPIT_FRONT && z > COCKPIT_REAR
        rings.push({ z: z, half: halfRing(station(z), open) })
    })
    var verts = [], segs = [], idx = []
    function vert(x, y, z) { verts.push([x, y, z]); return verts.length - 1 }
    rings.forEach(function(r) {
        var left = [], right = []
        r.half.forEach(function(p) { right.push(vert(p[0], p[1], p[2])); left.push(vert(-p[0], p[1], p[2])) })
        idx.push({ L: left, R: right })
    })
    function seg(a, b, w) { segs.push([a, b, w]) }
    for (i = 0; i < rings.length; i++) {
        var A = idx[i]
        for (var j = 0; j < A.R.length - 1; j++) { seg(A.R[j], A.R[j + 1], 1); seg(A.L[j], A.L[j + 1], 1) }   // ring outline
        if (A.R.length > 14) seg(A.R[A.R.length - 1], A.L[A.L.length - 1], 1)
        if (i === rings.length - 1) continue
        var B = idx[i + 1]
        if (A.R.length > 14 && B.R.length > 14) seg(A.R[A.R.length - 1], B.R[B.R.length - 1], 3)
        var n = Math.min(A.R.length, B.R.length)
        for (j = 0; j < n; j++) {
            var wgt = JKEY[j] ? 2 : 1
            seg(A.R[j], B.R[j], wgt); seg(A.L[j], B.L[j], wgt)
            if (j < n - 1) {                                                  // triangulate (alternating diagonals)
                if ((i + j) % 2) { seg(A.R[j], B.R[j + 1], 1); seg(A.L[j], B.L[j + 1], 1) }
                else { seg(A.R[j + 1], B.R[j], 1); seg(A.L[j + 1], B.L[j], 1) }
            }
        }
    }
    return { verts: verts, segs: segs, rings: rings, idx: idx }
}

// ------------------------------------------------------------------ detail lines (polylines)
function mir(pts) { return pts.map(function(p) { return [-p[0], p[1], p[2]] }) }

function arc(cx, cy, cz, r, a0, a1, n, plane) {                   // plane: "z" = circle facing forward, "x" = facing sideways
    var q = []
    for (var k = 0; k <= n; k++) {
        var a = a0 + (a1 - a0) * k / n
        if (plane === "x") q.push([cx, cy + r * Math.sin(a), cz + r * Math.cos(a)])
        else q.push([cx + r * Math.cos(a), cy + r * Math.sin(a), cz])
    }
    return q
}

// returns { lines: [[pts, alpha, width, tag]], pairs: same but drawn on both sides }
function buildDetails() {
    var L = [], B = []                                            // L: single, B: mirrored pair
    function one(pts, a, w, tag) { L.push([pts, a, w, tag || ""]) }
    function both(pts, a, w, tag) { B.push([pts, a, w, tag || ""]) }

    // bonnet: the two long creases that run from the screen base out to the headlights, and the dome
    var cr = [], dm = []
    for (var z = .45; z <= 2.0; z += .11) {
        var t = (z - .45) / 1.55
        var x = .36 + .30 * Math.pow(t, 1.4)
        cr.push([x, topY(z, x) + .004, z])
        var xd = .15 + .1 * t
        dm.push([xd, topY(z, xd) + .012, z])
    }
    both(cr, .9, 1.4, "crease")
    both(dm, .45, 1)
    // bonnet shut lines and scuttle
    var bl = []
    for (var zz = 1.98; zz >= .45; zz -= .12) bl.push([sideX(zz, .70) * .84, topY(zz, sideX(zz, .70) * .84) + .003, zz])
    both(bl, .5, 1)
    var sc = []; for (var xs = -.82; xs <= .82; xs += .1) sc.push([xs, topY(.43, xs) + .003, .43])
    one(sc, .8, 1.3)

    // headlights: wrap round the corner of the nose
    both([[.40,.50,2.04],[.55,.56,1.99],[.70,.63,1.88],[.82,.69,1.70],[.84,.71,1.58],[.80,.69,1.56],[.70,.64,1.64],[.56,.58,1.80],[.44,.53,1.93],[.40,.50,2.04]], .95, 1.6, "light")
    both([[.46,.53,2.02],[.60,.60,1.93],[.74,.66,1.76]], .55, 1)                            // inner reflector line
    // kidney grilles (two, side by side) with slats
    function kid(sx) {
        var k = [[.03,.35,2.075],[.03,.49,2.07],[.09,.53,2.062],[.24,.535,2.05],[.295,.495,2.05],[.30,.41,2.058],[.27,.355,2.066],[.15,.335,2.074],[.03,.35,2.075]]
        return k.map(function(p) { return [sx * p[0], p[1], p[2]] })
    }
    one(kid(1), 1, 1.7, "grille"); one(kid(-1), 1, 1.7, "grille")
    for (var s = 1; s < 6; s++) {
        var xx = .03 + s * .045
        one([[xx,.34,2.074],[xx + .01,.54,2.056]], .55, 1); one([[-xx,.34,2.074],[-xx - .01,.54,2.056]], .55, 1)
    }
    // lower bumper: wide intake, fog lamps, splitter, plate recess
    one([[-.62,.31,2.0],[-.30,.30,2.06],[.30,.30,2.06],[.62,.31,2.0]], .9, 1.6)
    both([[.02,.33,2.07],[.40,.34,2.04],[.58,.37,1.97],[.58,.43,1.99],[.40,.43,2.04],[.02,.42,2.07]], .6, 1.1)
    both(arc(.66, .38, 1.9, .04, 0, 6.3, 12, "z"), .9, 1.2, "fog")
    one([[-.26,.37,2.082],[.26,.37,2.082],[.26,.45,2.08],[-.26,.45,2.08],[-.26,.37,2.082]], .45, 1)
    // wheel arches (outer and inner lip)
    ;[[1.35, 1], [-1.25, 1]].forEach(function(w) {
        var q = [], q2 = []
        for (var n = 0; n <= 18; n++) {
            var a = n * Math.PI / 18, zc = w[0] + .42 * Math.cos(a), yc = .316 + .42 * Math.sin(a)
            q.push([sideX(zc, Math.min(yc, .7)) + .004, yc, zc])
            q2.push([sideX(zc, Math.min(yc, .7)) - .06, yc - .04, zc])
        }
        both(q, 1, 1.7, "arch"); both(q2, .4, 1)
    })
    // front wing gill, door, handle, belt line, sill
    var gx = function(zv, yv) { return sideX(zv, yv) + .004 }
    both([[gx(1.0,.64),.64,1.0],[gx(.92,.68),.68,.92],[gx(.72,.67),.67,.72],[gx(.66,.61),.61,.66],[gx(.76,.57),.57,.76],[gx(.98,.58),.58,.98],[gx(1.0,.64),.64,1.0]], .95, 1.4)
    for (var g = 0; g < 4; g++) both([[gx(.95 - g*.07,.62),.62 - g*.012,.95 - g*.07],[gx(.78 - g*.03,.60),.60 - g*.012,.78 - g*.03]], .55, 1)
    both([[gx(.5,.30),.30,.5],[gx(.46,.60),.60,.46],[gx(.40,.80),.80,.40],[gx(-.5,.80),.80,-.5],[gx(-.55,.60),.60,-.55],[gx(-.5,.34),.34,-.5],[gx(.5,.30),.30,.5]], .75, 1.3, "door")
    both([[gx(-.18,.745),.745,-.18],[gx(-.38,.745),.745,-.38]], .95, 2.4, "handle")
    both([[gx(1.0,.72),.72,1.0],[gx(.4,.77),.77,.4],[gx(-.6,.80),.80,-.6],[gx(-1.2,.88),.88,-1.2]], .8, 1.3)
    both([[gx(1.2,.29),.29,1.2],[gx(.2,.23),.23,.2],[gx(-1.0,.26),.26,-1.0]], .6, 1.2)
    // mirrors
    both([[.84,.80,.30],[.96,.88,.27],[1.06,.97,.22],[1.08,1.05,.22],[.99,1.07,.25],[.90,1.01,.30],[.84,.80,.30]], .9, 1.4, "mirror")
    both([[.88,.86,.30],[.98,.94,.24]], .5, 1)
    // windscreen frame and wipers
    one([[-.76,.87,.43],[-.60,1.28,-.12],[.60,1.28,-.12],[.76,.87,.43]], 1, 2.4, "glass")
    one([[-.70,.89,.40],[-.55,1.24,-.10],[.55,1.24,-.10],[.70,.89,.40]], .5, 1, "glass")
    one([[.10,.90,.40],[.36,.96,.30]], .5, 1.1); one([[-.46,.90,.40],[-.10,.96,.28]], .5, 1.1)
    // cockpit: seats with headrests, roll hoops, dash, wheel, console, door cards
    both([[.16,.62,-.55],[.18,1.04,-.72],[.52,1.04,-.72],[.56,.62,-.55]], .85, 1.4, "seat")
    both([[.20,.78,-.50],[.22,.62,-.42],[.52,.62,-.42],[.54,.78,-.50]], .6, 1.1)
    both([[.26,1.06,-.74],[.28,1.18,-.74],[.42,1.18,-.74],[.44,1.06,-.74]], .8, 1.3)
    both([[.14,.92,-.88],[.20,1.12,-.9],[.48,1.12,-.9],[.54,.92,-.88]], .9, 2.1, "hoop")
    one([[-.74,.88,.40],[-.4,.95,.34],[.4,.95,.34],[.74,.88,.40]], .8, 1.5)
    one([[-.7,.82,.38],[-.4,.89,.30],[.4,.89,.30],[.7,.82,.38]], .45, 1)
    one(arc(-.38, .99, .16, .17, 0, 6.3, 16, "z"), .9, 1.5, "wheel")
    one([[-.38,.99,.16],[-.38,.86,.30]], .6, 1.2)
    one([[-.10,.80,.30],[-.08,.88,-.45],[.08,.88,-.45],[.10,.80,.30]], .6, 1.1)
    both([[.80,.78,.36],[.78,.80,-.40],[.80,.84,-.85]], .5, 1)
    // rear: round light clusters, plate, bumper, diffuser, twin exhausts, boot lid and deck
    ;[1, -1].forEach(function(sx) {
        one(arc(sx * .64, .76, -2.03, .095, 0, 6.3, 16, "z"), .95, 1.5, "tail")
        one(arc(sx * .64, .76, -2.03, .050, 0, 6.3, 12, "z"), .7, 1.1, "tail")
        one(arc(sx * .80, .76, -1.97, .060, 0, 6.3, 12, "z"), .8, 1.2, "tail")
    })
    one([[-.30,.47,-2.06],[.30,.47,-2.06],[.30,.61,-2.06],[-.30,.61,-2.06],[-.30,.47,-2.06]], .9, 1.5, "plate")
    one([[-.8,.42,-1.9],[-.4,.36,-2.05],[.4,.36,-2.05],[.8,.42,-1.9]], .75, 1.2)
    one([[-.6,.36,-2.03],[-.42,.46,-2.05],[.42,.46,-2.05],[.6,.36,-2.03]], .8, 1.4)
    for (var d = 0; d < 6; d++) one([[-.5 + d * .2,.40,-2.04],[-.46 + d * .18,.46,-2.04]], .5, 1)
    both(arc(.42, .40, -2.07, .04, 0, 6.3, 12, "z"), .9, 1.5, "exhaust")
    both(arc(.28, .40, -2.07, .04, 0, 6.3, 12, "z"), .9, 1.5, "exhaust")
    one([[-.62,.97,-1.28],[.62,.97,-1.28],[.55,.935,-1.92],[-.55,.935,-1.92],[-.62,.97,-1.28]], .75, 1.4)
    var dk = []; for (var xd2 = -.6; xd2 <= .6; xd2 += .12) dk.push([xd2, topY(-1.6, xd2) + .004, -1.6])
    one(dk, .45, 1)
    both([[.62,.9,-1.3],[.7,.93,-1.65],[.6,.915,-1.93]], .5, 1)
    return { single: L, pairs: B }
}

// wheel dimensions
// wheel outer faces (tracks 1473 / 1523 mm, 225 mm tyres), axle z in the model's own z, steered?
var WHEELS = [[-.85, 1.35, 1], [.85, 1.35, 1], [-.87, -1.25, 0], [.87, -1.25, 0]]
// the model is drawn in a z that is stretched to the real car: 4091 mm long, 2495 mm wheelbase
// (model nose 2.08 / front axle 1.35 / rear axle -1.25 / tail -2.04  ->  real 2.045 / 1.215 / -1.28 / -2.046)
function mapZ(z) {
    if (z >= 1.35) return 1.215 + (z - 1.35) * (2.045 - 1.215) / (2.08 - 1.35)
    if (z >= -1.25) return -1.28 + (z + 1.25) * (1.215 + 1.28) / (1.35 + 1.25)
    return -2.046 + (z + 2.04) * (-1.28 + 2.046) / (-1.25 + 2.04)
}

var _shell = null, _details = null
function shell() { if (!_shell) _shell = buildShell(); return _shell }
function details() { if (!_details) _details = buildDetails(); return _details }
