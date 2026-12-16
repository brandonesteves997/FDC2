.pragma library
// Works out where each part of a model with a "behaviour" block is, every tick. See docs/MODEL_GUIDE.md.
function mul(a, b) { return [a[0]*b[0]-a[1]*b[1]-a[2]*b[2]-a[3]*b[3], a[0]*b[1]+a[1]*b[0]+a[2]*b[3]-a[3]*b[2],
                             a[0]*b[2]-a[1]*b[3]+a[2]*b[0]+a[3]*b[1], a[0]*b[3]+a[1]*b[2]-a[2]*b[1]+a[3]*b[0]] }
function axis(i, deg) { var h = deg * Math.PI / 360, q = [Math.cos(h), 0, 0, 0]; q[i + 1] = Math.sin(h); return q }
function quat(e) { return mul(axis(2, e[2]), mul(axis(1, e[1]), axis(0, e[0]))) }
function turn(q, v) { var r = mul(mul(q, [0, v[0], v[1], v[2]]), [q[0], -q[1], -q[2], -q[3]]); return [r[1], r[2], r[3]] }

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
            var v = value(rule.when), j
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
        done[part.name] = me
        return me
    })
}
