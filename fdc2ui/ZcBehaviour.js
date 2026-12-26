.pragma library
// Works out where each part of a model with a "behaviour" block is, every tick. See docs/MODEL_GUIDE.md.
function mul(a, b) { return [a[0]*b[0]-a[1]*b[1]-a[2]*b[2]-a[3]*b[3], a[0]*b[1]+a[1]*b[0]+a[2]*b[3]-a[3]*b[2],
                             a[0]*b[2]-a[1]*b[3]+a[2]*b[0]+a[3]*b[1], a[0]*b[3]+a[1]*b[2]-a[2]*b[1]+a[3]*b[0]] }
function axis(i, deg) { var h = deg * Math.PI / 360, q = [Math.cos(h), 0, 0, 0]; q[i + 1] = Math.sin(h); return q }
function quat(e) { return mul(axis(2, e[2]), mul(axis(1, e[1]), axis(0, e[0]))) }
function turn(q, v) { var r = mul(mul(q, [0, v[0], v[1], v[2]]), [q[0], -q[1], -q[2], -q[3]]); return [r[1], r[2], r[3]] }

// A bending part: a line of frames from root to tip. It gets longer with its value; "shape" is how it hangs at points
// along the way (degrees up and sideways, evenly from root to tip); "flap" makes waves run down it, whips it from side to
// side and twists it, from one part of the range to another.
function along(list, s) { var x = s * (list.length - 1), i = Math.min(Math.floor(x), list.length - 2); return list.length < 2 ? list[0] : list[i] + (list[i + 1] - list[i]) * (x - i) }
function spine(b, mem, name, value, dt) {
    var m = mem[name] || (mem[name] = { v: value(b.follows, b), a: 0, b: 0, c: 0 })
    m.v += (value(b.follows, b) - m.v) * Math.min(1, dt * 9)
    var v = Math.max(0, Math.min(1, m.v)), sh = b.shape || [], k = 0
    while (k < sh.length - 2 && v > sh[k + 1].at) k++
    var p = sh[k] || { at: 0, up: [0, 0], side: [0, 0] }, q = sh[Math.min(k + 1, sh.length - 1)] || p, f = q.at > p.at ? Math.max(0, Math.min(1, (v - p.at) / (q.at - p.at))) : 0
    var fl = b.flap || {}, fa = fl.from === undefined ? 0.8 : fl.from, ft = fl.to === undefined ? 1 : fl.to
    var w = Math.max(0, Math.min(1, (v - fa) / Math.max(0.001, ft - fa))), idle = b.sway || 0, rate = fl.rate || [2, 5]
    m.a = (m.a + dt * (rate[0] + (rate[1] - rate[0]) * w)) % 1000                    // the waves
    m.b = (m.b + dt * (0.7 + 0.6 * w)) % 1000                                        // the big throws from side to side
    m.c = (m.c + dt * 0.35) % 1000                                                   // the lazy sway when nothing is flapping
    var n = b.frames || 22, g = b.grow || [0.35, 1], len = (b.length || 1) * (g[0] + (g[1] - g[0]) * v), ds = len / (n - 1), T = 2 * Math.PI
    var out = [], x = 0, y = 0, z = 0, lw = w > 0 ? 0.25 + 0.75 * w : 0, waves = fl.waves || 1
    for (var i = 0; i < n; i++) {
        var s = i / (n - 1), e = Math.pow(s, 1.15), c = Math.sin(T * (m.c - s * 0.4)) * idle * s
        var run = T * (m.a - waves * s), th = Math.sin(T * m.b - 1.3 * s) + 0.35 * Math.sin(T * m.b * 2.37 + 1 - 2 * s)
        var up = along(p.up, s) * (1 - f) + along(q.up, s) * f + c + lw * e * ((fl.up || 0) * Math.sin(run * 0.83 + 0.9) + (fl.up || 0) * 0.5 * Math.cos(T * m.b * 2))
        var side = along(p.side, s) * (1 - f) + along(q.side, s) * f + c * 0.7 + lw * e * ((fl.side || 0) * Math.sin(run) + (fl.fling || 0) * th)
        var twist = lw * e * (fl.twist || 0) * Math.sin(run - 1.1)
        var r = mul(axis(1, side), mul(axis(0, up), axis(2, twist)))
        out.push(x, y, z, r[0], r[1], r[2], r[3])
        var d = turn(r, [0, 0, -1]); x += d[0] * ds; y += d[1] * ds; z += d[2] * ds
    }
    return out
}

function step(spec, mem, speed, value, dt) {
    var states = spec.states || [], n = mem.state || 0, i, k
    while (n + 1 < states.length && speed >= states[n + 1].from) n++
    while (n > 0 && speed < states[n].from - 0.5) n--
    mem.state = n
    var st = states[n] || {}, c = st.cadence
    if (c) mem.phase = ((mem.phase || 0) + dt * 360 * (c[0] + (c[1] - c[0]) * Math.min(1, speed / (st.full || 15)))) % 360
    mem.pose = mem.pose || {}; mem.spins = mem.spins || {}
    function pose(name) {                                        // the state's pose, eased so changes are smooth
        var p = (st.pose || {})[name] || {}, was = mem.pose[name] || [0, 0, 0, 0], out = []
        var s = Math.sin(((mem.phase || 0) + (p.offset || 0)) * Math.PI / 180)
        for (k = 0; k < 3; k++) out[k] = was[k] + (((p.rot || [0,0,0])[k] + (p.swing || [0,0,0])[k] * s) - was[k]) * 0.3
        out[3] = was[3] + ((p.lift || 0) - was[3]) * 0.1
        mem.pose[name] = out
        return out
    }
    // rules are layers added on top of the state's pose, so a roll happens while still flying
    function layers(name) {
        var r = { rot: [0, 0, 0], glow: -1, visible: true, scale: 1 }
        ;(spec.rules || []).forEach(function(rule, id) {
            if (rule.part !== name) return
            var v = value(rule.when, rule.from !== undefined || rule.to !== undefined ? rule : null), j
            if (rule.keys) {                                     // poses along the way: [[0, [x, y, z]], [0.4, [..]], [1, [..]]]
                var ks = rule.keys, a = 0
                while (a < ks.length - 2 && v > ks[a + 1][0]) a++
                var b = ks[Math.min(a + 1, ks.length - 1)], f = b[0] > ks[a][0] ? Math.max(0, Math.min(1, (v - ks[a][0]) / (b[0] - ks[a][0]))) : 0
                for (j = 0; j < 3; j++) r.rot[j] += ks[a][1][j] + (b[1][j] - ks[a][1][j]) * f
            }
            if (rule.rotate) for (j = 0; j < 3; j++) r.rot[j] += rule.rotate[j] * v
            if (rule.glow) r.glow = Math.min(1, Math.abs(v))
            if (rule.show) r.visible = r.visible && Math.abs(v) > 0.5
            if (rule.grow) r.scale *= rule.grow[0] + (rule.grow[1] - rule.grow[0]) * Math.min(1, Math.abs(v))
            if (rule.spin) {                                     // once each time the value comes on
                var m = mem.spins[id] || (mem.spins[id] = { on: false, t: -1, dir: 1 })
                var on = Math.abs(v) > 0.5
                if (on && !m.on && m.t < 0) { m.t = 0; m.dir = rule.by && value(rule.by) < 0 ? -1 : 1 }
                m.on = on
                if (m.t >= 0) {
                    m.t += dt / (rule.seconds || 1.2)
                    if (m.t >= 1) m.t = -1
                    else for (j = 0; j < 3; j++) r.rot[j] += rule.spin[j] * m.dir * m.t * m.t * (3 - 2 * m.t)
                }
            }
        })
        return r
    }
    var centre = spec.centre || [0, 1, 0], mp = pose("model"), ml = layers("model")
    // the roll and bank (rules) turn around the body's line of flight, after the pose has tipped it forward
    var root = { q: mul(quat(ml.rot), quat(mp)), p: [centre[0], centre[1] + mp[3], centre[2]], at: centre }
    var done = {}
    return (spec.parts || []).map(function(part) {
        var up = done[part.parent] || root, a = pose(part.name), l = layers(part.name)
        var o = turn(up.q, [part.pivot[0] - up.at[0], part.pivot[1] - up.at[1], part.pivot[2] - up.at[2]])
        var me = { q: mul(up.q, quat([a[0] + l.rot[0], a[1] + l.rot[1], a[2] + l.rot[2]])),
                   p: [up.p[0] + o[0], up.p[1] + o[1], up.p[2] + o[2]], at: part.pivot,
                   visible: l.visible && (!part.only || part.only.indexOf(st.name) >= 0), glow: l.glow, scale: l.scale }
        if (part.bend) me.spine = spine(part.bend, mem.bends = mem.bends || {}, part.name, value, dt)
        done[part.name] = me
        return me
    })
}
