# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""
z4_geom.py - procedural BMW Z4 (FDC2, 2003) roadster wireframe, real dimensions.

Pure Python (no numpy, no bpy) so it runs both inside Blender and in plain Python.
Coordinates match ZCar.qml: metres, x across (+x = car's LEFT), y up, z forward (nose +).

This is an approximation built from published dimensions (length 4091, width 1781,
height ~1290, wheelbase 2495 mm) and the car's known proportions. No blueprints,
no third-party model, no logos or badges.
"""
import math

# ------------------------------------------------------------------ main dimensions
NOSE = 2.08            # front of bumper (z)
FA = 1.26              # front axle (z)     wheelbase 2.495 (overhangs from the reference photo)
RA = FA - 2.495        # rear axle (z) = -1.195
TAIL = RA - 0.776      # rear of bumper (z) = -2.011   overall length 4.091
AXLE_Y = 0.318         # wheel centre height = tyre radius on the ground
TYRE_R = 0.318         # 225/45 R17
RIM_R = 0.216          # 17 inch rim
TYRE_W = 0.225
WHEEL_X_F = 0.737 + TYRE_W / 2   # outer tyre face, front track 1473
WHEEL_X_R = 0.762 + TYRE_W / 2   # outer tyre face, rear track 1523
ARCH_R = 0.362         # arch opening radius (tyre + gap)
COCKPIT_F = 0.53       # windscreen base / cockpit opening front (z)
COCKPIT_R = -0.95      # cockpit opening rear, just behind the roll hoops (z)


# ------------------------------------------------------------------ smooth interpolation
def _pchip(table):
    """Monotone cubic through (x, y) pairs (any order). Returns f(x)."""
    t = sorted(table)
    xs = [p[0] for p in t]
    ys = [p[1] for p in t]
    n = len(xs)
    d = [(ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]) for i in range(n - 1)]
    m = [0.0] * n
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, n - 1):
        if d[i - 1] * d[i] <= 0:
            m[i] = 0.0
        else:
            w1 = 2 * (xs[i + 1] - xs[i]) + (xs[i] - xs[i - 1])
            w2 = (xs[i + 1] - xs[i]) + 2 * (xs[i] - xs[i - 1])
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])

    def f(x):
        if x <= xs[0]:
            return ys[0] + m[0] * (x - xs[0]) * 0  # clamp
        if x >= xs[-1]:
            return ys[-1]
        lo, hi = 0, n - 1
        while hi - lo > 1:
            mid = (lo + hi) // 2
            if xs[mid] <= x:
                lo = mid
            else:
                hi = mid
        h = xs[hi] - xs[lo]
        s = (x - xs[lo]) / h
        h00 = 2 * s ** 3 - 3 * s ** 2 + 1
        h10 = s ** 3 - 2 * s ** 2 + s
        h01 = -2 * s ** 3 + 3 * s ** 2
        h11 = s ** 3 - s ** 2
        return h00 * ys[lo] + h10 * h * m[lo] + h01 * ys[hi] + h11 * h * m[hi]
    return f


def smooth(a, b, x):
    if x <= a:
        return 0.0
    if x >= b:
        return 1.0
    t = (x - a) / (b - a)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ profiles along z
# centreline height of bonnet / rear deck (cockpit is open between)
TOP_C = _pchip([(2.08, .50), (2.05, .60), (2.01, .665), (1.95, .705), (1.80, .750), (1.60, .795),
                (1.30, .835), (1.00, .862), (.80, .878), (.53, .892),
                (-.95, .884), (-1.30, .886), (-1.60, .886), (-1.80, .878), (-1.90, .866),
                (-1.955, .850), (-1.985, .79), (-2.003, .67), (-2.011, .56)])
# shoulder crest height (the belt / bonnet edge)
SH_Y = _pchip([(2.08, .46), (2.03, .56), (1.97, .635), (1.85, .690), (1.65, .745), (1.40, .795),
               (1.20, .820), (.90, .845), (.50, .855), (.00, .856), (-.50, .858), (-.85, .862),
               (-1.10, .868), (-1.40, .872), (-1.70, .868), (-1.85, .858), (-1.93, .840),
               (-1.975, .800), (-2.011, .56)])
# half width at the shoulder crest (max overall 0.8905)
SH_W = _pchip([(2.08, .40), (2.06, .52), (2.02, .63), (1.96, .715), (1.88, .780), (1.75, .830),
               (1.55, .852), (1.30, .866), (1.05, .864), (.75, .856), (.40, .848), (.00, .846),
               (-.40, .850), (-.75, .860), (-1.00, .870), (-1.20, .874), (-1.45, .872),
               (-1.70, .860), (-1.85, .845), (-1.95, .800), (-1.99, .740), (-2.011, .64)])
# underside / sill height
LO_Y = _pchip([(2.08, .30), (2.04, .22), (1.96, .165), (1.80, .14), (1.30, .14), (.90, .145),
               (.50, .14), (-.50, .14), (-.90, .145), (-1.40, .15), (-1.75, .175),
               (-1.92, .215), (-1.99, .27), (-2.011, .33)])
# half width of the bottom edge (sill / bumper underside)
LO_W = _pchip([(2.08, .36), (2.05, .50), (2.00, .60), (1.90, .70), (1.70, .76), (1.30, .79),
               (.90, .805), (.40, .812), (-.40, .815), (-.90, .82), (-1.30, .82), (-1.70, .80),
               (-1.88, .75), (-1.96, .68), (-2.011, .56)])


def in_cockpit(z):
    return COCKPIT_R < z < COCKPIT_F


def arch_bulge(z):
    """extra width of the flank around each wheel arch (the flared haunches)"""
    f = math.exp(-((z - FA) / 0.42) ** 2) * 0.010
    r = math.exp(-((z - RA) / 0.45) ** 2) * 0.016
    return f + r


# The FDC2 side: the clamshell bonnet's rear edge sweeps down in an S from the screen base to the
# sill behind the front wheel; a lower crease runs back along the bottom of the door; the panel
# between them is hollow. A softer line rises over the rear haunch.
SHUT_S = [(0.42, 0.835), (0.45, 0.76), (0.50, 0.66), (0.57, 0.56), (0.65, 0.47), (0.74, 0.405), (0.84, 0.37), (0.88, 0.36)]
LOW_CREASE = [(0.88, 0.36), (0.70, 0.31), (0.45, 0.275), (0.00, 0.27), (-0.45, 0.272), (-0.80, 0.29)]
UP_CREASE = [(1.80, 0.665), (1.55, 0.72), (1.25, 0.765), (0.95, 0.795), (0.70, 0.812), (0.46, 0.822)]
HAUNCH = [(-0.62, 0.40), (-0.85, 0.50), (-1.05, 0.60), (-1.30, 0.68), (-1.55, 0.725), (-1.75, 0.74)]


def _interp_line(pts, z):
    for i in range(len(pts) - 1):
        z0, y0 = pts[i]
        z1, y1 = pts[i + 1]
        if min(z0, z1) <= z <= max(z0, z1) and z0 != z1:
            return y0 + (y1 - y0) * (z - z0) / (z1 - z0)
    return None


def flank_x(z, f):
    """outer x of the flank at height fraction f (0 = sill, 1 = shoulder crest)"""
    ws, wb = SH_W(z), LO_W(z)
    g = math.sin(min(1.0, f) * math.pi / 2) ** 0.55
    x = wb + (ws + 0.006 - wb) * g
    x += arch_bulge(z) * math.sin(f * math.pi)
    y = LO_Y(z) + 0.045 + (SH_Y(z) - 0.025 - LO_Y(z) - 0.045) * f
    # hollow side panel: deepest just behind the front wheel, fading out along the door
    zw = smooth(-0.85, -0.30, z) * (1 - smooth(0.78, 0.92, z))
    if zw > 0 and 0.27 < y < 0.80:
        band = math.sin(math.pi * (y - 0.27) / 0.53)
        x -= 0.020 * zw * band * (0.45 + 0.55 * smooth(-0.4, 0.6, z))
    return x


def top_y(z, xf):
    """bonnet / deck surface height at x = xf * shoulder width"""
    h = SH_Y(z) + 0.012
    tc = max(TOP_C(z), h + 0.01)
    y = h + (tc - h) * (1 - xf ** 2.1)
    if z > COCKPIT_F:   # power dome between the bonnet creases
        y += 0.011 * (1 - smooth(0.30, 0.46, xf)) * (1 - smooth(1.70, 2.00, z))
    return y


TOP_XF = [0.80, 0.56, 0.30, 0.0]
FLANK_F = [0.18, 0.48, 0.78]


def section(z):
    """half cross-section from the bottom edge up and inward. Returns list of [x, y, z].
    Index meaning (all sections): 0 bottom, 1 sill edge, 2..4 flank, 5 shoulder crest,
    6 roll onto the top. Outside the cockpit: 7..10 top surface to the centreline.
    Inside the cockpit: 7 door top inner lip, 8 inside the door."""
    lo, h, ws, wb = LO_Y(z), SH_Y(z), SH_W(z), LO_W(z)
    pts = [[wb, lo, z], [wb + 0.022, lo + 0.045, z]]
    for f in FLANK_F:
        y = lo + 0.045 + (h - 0.025 - lo - 0.045) * f
        pts.append([flank_x(z, f), y, z])
    pts.append([ws, h - 0.025, z])                       # 5 shoulder crest
    pts.append([ws - 0.032, h + 0.010, z])               # 6 roll
    if in_cockpit(z):
        pts.append([ws - 0.115, h + 0.004, z])           # 7 door top lip
        pts.append([ws - 0.140, h - 0.060, z])           # 8 inside
    else:
        for xf in TOP_XF:
            pts.append([ws * xf if xf > 0 else 0.0, top_y(z, xf), z])
    return pts


def _dense_section(z, n=6):
    """finely sampled outer contour (bottom -> centre), y increasing, for surface lookups"""
    s = section(z)
    if in_cockpit(z):
        s = s[:7]
    out = []
    for i in range(len(s) - 1):
        for k in range(n):
            t = k / n
            out.append([s[i][0] + (s[i + 1][0] - s[i][0]) * t, s[i][1] + (s[i + 1][1] - s[i][1]) * t])
    out.append(s[-1][:2])
    return out


def half_width_at(z, y):
    """outer surface x at height y for section z (None above the surface / below the bottom)"""
    d = _dense_section(z)
    if y < d[0][1] or y > d[-1][1]:
        return None
    for i in range(len(d) - 1):
        y0, y1 = d[i][1], d[i + 1][1]
        if y0 <= y <= y1 and y1 > y0:
            t = (y - y0) / (y1 - y0)
            return d[i][0] + (d[i + 1][0] - d[i][0]) * t
    return d[-1][0]


def surf_front(x, y, eps=0.006):
    """point on the nose surface at (x, y): searches z backwards from the nose"""
    z = NOSE
    while z > FA:
        w = half_width_at(z, y)
        if w is not None and w >= abs(x):
            # refine
            a, b = z, z + 0.01
            for _ in range(20):
                m = (a + b) / 2
                wm = half_width_at(m, y)
                if wm is not None and wm >= abs(x):
                    a = m
                else:
                    b = m
            return [x, y, a + eps]
        z -= 0.01
    return [x, y, FA]


def surf_rear(x, y, eps=0.006):
    z = TAIL
    while z < RA:
        w = half_width_at(z, y)
        if w is not None and w >= abs(x):
            a, b = z, z - 0.01
            for _ in range(20):
                m = (a + b) / 2
                wm = half_width_at(m, y)
                if wm is not None and wm >= abs(x):
                    a = m
                else:
                    b = m
            return [x, y, a - eps]
        z += 0.01
    return [x, y, RA]


def surf_side(z, y, eps=0.006):
    w = half_width_at(z, y)
    return [(w or SH_W(z)) + eps, y, z]


def surf_top(x, z, eps=0.006):
    """point on the bonnet/deck at (x, z)"""
    ws = SH_W(z)
    xf = min(1.0, abs(x) / ws)
    if xf > 0.97:
        return [x, SH_Y(z) + eps, z]
    return [x, top_y(z, xf) + eps, z]


# ------------------------------------------------------------------ polyline tools
def dist(a, b):
    return math.sqrt(sum((a[i] - b[i]) ** 2 for i in range(3)))


def decimate(line, tol=0.003):
    """drop points that sit within tol of the straight line between neighbours"""
    if len(line) < 3:
        return line
    out = [line[0]]
    for i in range(1, len(line) - 1):
        a, p, b = out[-1], line[i], line[i + 1]
        ab = [b[k] - a[k] for k in range(3)]
        ap = [p[k] - a[k] for k in range(3)]
        L2 = sum(v * v for v in ab) or 1e-12
        t = max(0, min(1, sum(ap[k] * ab[k] for k in range(3)) / L2))
        d = math.sqrt(sum((ap[k] - ab[k] * t) ** 2 for k in range(3)))
        if d > tol:
            out.append(p)
    out.append(line[-1])
    return out


def in_arch(p):
    if p[0] < 0.55:
        return False
    for az in (FA, RA):
        if (p[2] - az) ** 2 + (p[1] - AXLE_Y) ** 2 < ARCH_R ** 2:
            return True
    return False


def clip_arches(line, step=0.015):
    """split a polyline where it passes through a wheel arch opening"""
    out, cur = [], []
    for i in range(len(line)):
        p = line[i]
        if i:
            a = line[i - 1]
            n = max(1, int(dist(a, p) / step))
            for k in range(1, n + 1):
                q = [a[j] + (p[j] - a[j]) * k / n for j in range(3)]
                inside = in_arch(q)
                if inside and cur:
                    if len(cur) > 1:
                        out.append(cur)
                    cur = []
                elif not inside:
                    if k == n or not cur:
                        cur.append(q)
                    # keep only real vertices plus the exits
        else:
            if not in_arch(p):
                cur.append(p)
    if len(cur) > 1:
        out.append(cur)
    return out


def r3(p):
    return [round(p[0], 4), round(p[1], 4), round(p[2], 4)]


def clean(lines, tol=0.003):
    res = []
    for l in lines:
        l = decimate(l, tol)
        if len(l) >= 2:
            res.append([r3(p) for p in l])
    return res


def circle(c, r, n, u, v):
    """circle around centre c in the plane spanned by unit vectors u, v"""
    return [[c[k] + r * (math.cos(2 * math.pi * i / n) * u[k] + math.sin(2 * math.pi * i / n) * v[k]) for k in range(3)]
            for i in range(n + 1)]


def norm(v):
    l = math.sqrt(sum(a * a for a in v)) or 1
    return [a / l for a in v]


def cross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


# ------------------------------------------------------------------ the body
def section_zs():
    zs = [2.075, 2.05, 2.015, 1.97, 1.91, 1.83]
    z = 1.73
    while z > -1.80:
        zs.append(round(z, 3))
        z -= 0.13
    zs += [-1.83, -1.90, -1.95, -1.985, -2.005]
    return zs


def build_shell():
    zs = section_zs()
    secs = [section(z) for z in zs]

    # skin sections: unclipped, for the translucent skin and the scan line
    skin = [[r3(p) for p in s] for s in secs]

    # faint mesh: cross sections (clipped at the arches) + long lines through the section points
    mesh = []
    for s in secs:
        mesh += clip_arches(s)
    zl = []
    z = NOSE - 0.005
    while z > TAIL + 0.004:
        zl.append(z)
        z -= 0.06
    zl.append(TAIL + 0.004)
    for j in (2, 3, 4, 6, 7, 8):
        run_f, run_r, run_all = [], [], []
        for z in zl:
            s = section(z)
            if j >= 7:
                if in_cockpit(z):
                    continue
                (run_f if z > 0 else run_r).append(s[j])
            else:
                run_all.append(s[j])
        for r in (run_f, run_r, run_all):
            if len(r) > 1:
                mesh += clip_arches(r)

    # key lines
    key = []
    zk = []
    z = NOSE - 0.004
    while z > TAIL + 0.003:
        zk.append(z)
        z -= 0.035
    zk.append(TAIL + 0.003)
    key += clip_arches([section(z)[5] for z in zk])            # shoulder crest
    key += clip_arches([section(z)[1] for z in zk])            # sill / lower edge
    key.append([section(z)[10] for z in zk if z > COCKPIT_F])  # bonnet centre
    key.append([section(z)[10] for z in zk if z < COCKPIT_R])  # boot crown
    # bonnet creases: from inboard of the headlights back to the screen base
    cr = []
    for z in zk:
        if COCKPIT_F + 0.01 < z < 1.98:
            u = (z - COCKPIT_F) / (1.98 - COCKPIT_F)
            x = 0.46 - 0.24 * u ** 1.3
            cr.append(surf_top(x, z, 0.003))
    key.append(cr)
    # the Z crease and the rear haunch line on the flank
    def dense(pts, step=0.03):
        out = []
        for i in range(len(pts) - 1):
            (z0, y0), (z1, y1) = pts[i], pts[i + 1]
            n = max(1, int(math.hypot(z1 - z0, y1 - y0) / step))
            for k in range(n):
                t = k / n
                out.append((z0 + (z1 - z0) * t, y0 + (y1 - y0) * t))
        out.append(pts[-1])
        return [surf_side(z, y, 0.004) for z, y in out]
    for ln in (SHUT_S, LOW_CREASE, UP_CREASE, HAUNCH):
        key += clip_arches(dense(ln))
    # wheel arch lips (slightly proud of the flank)
    for az in (FA, RA):
        arc = []
        for i in range(0, 37):
            t = math.pi * i / 36
            zz, yy = az + ARCH_R * math.cos(t), AXLE_Y + ARCH_R * math.sin(t)
            if yy < LO_Y(zz) + 0.04:
                continue
            w = half_width_at(zz, yy) or SH_W(zz)
            arc.append([w + 0.008, yy, zz])
        key.append(arc)
    # bonnet front edge: from the headlight inner corner it dips over the kidneys to a point
    key.append([surf_front(x, y, 0.004) for x, y in [(0.36, 0.596), (0.26, 0.575), (0.15, 0.548), (0.06, 0.528), (0.0, 0.522)]])
    # ducktail: the crisp trailing edge of the boot lid
    key.append([surf_rear(x, 0.945, 0.003) for x in (0.0, 0.2, 0.4, 0.55, 0.66, 0.74)])
    # faint contours across the nose and the tail faces
    for y in (0.27, 0.36, 0.45):
        mesh.append([surf_front(x, y, 0.002) for x in (0.0, 0.12, 0.24, 0.36, 0.48, 0.58, 0.66, 0.72)])
    for y in (0.32, 0.45, 0.58, 0.72, 0.86):
        mesh.append([surf_rear(x, y, 0.002) for x in (0.0, 0.14, 0.28, 0.42, 0.56, 0.66, 0.74)])
    # cockpit rim (door tops and the rear edge behind the hoops)
    rim = [section(z)[7] for z in zk if in_cockpit(z)]
    key.append(rim)
    # front and rear faces (outline of the nose and tail at the bumper)
    key.append(clip_arches(secs[0])[0])
    key.append(clip_arches(secs[-1])[0])
    return clean(mesh, 0.0035), clean(key, 0.002), skin


def build_details():
    det = {}

    def on_front(pts2):
        return [surf_front(x, y) for x, y in pts2]

    def on_rear(pts2):
        return [surf_rear(x, y) for x, y in pts2]

    def rrect(x0, y0, x1, y1, r, n=3):
        """rounded rectangle in (x, y)"""
        pts = []
        corners = [(x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180), (x1 - r, y0 + r, 270)]
        for cx, cy, a0 in corners:
            for k in range(n + 1):
                a = math.radians(a0 + 90 * k / n)
                pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        pts.append(pts[0])
        return pts

    # kidney grille (one side, mirrored): low and wide on the nose
    det['kidney'] = on_front(rrect(0.03, 0.455, 0.185, 0.575, 0.035))
    det['kidney_inner'] = on_front(rrect(0.045, 0.468, 0.170, 0.562, 0.025))
    # lower intake
    det['intake'] = on_front([(0.0, 0.215), (0.36, 0.215), (0.48, 0.235), (0.52, 0.29), (0.46, 0.355),
                              (0.26, 0.375), (0.0, 0.38)])
    # fog lamp housing
    det['fog'] = on_front(rrect(0.57, 0.255, 0.69, 0.32, 0.03))
    # headlight: on the corner beside the kidneys, top edge under the bonnet edge, swept back along the wing
    hl = on_front([(0.24, 0.605), (0.25, 0.555), (0.40, 0.548), (0.56, 0.556), (0.70, 0.578), (0.78, 0.60)])
    hl += [surf_side(z, y, 0.006) for z, y in [(1.84, 0.628), (1.74, 0.660), (1.62, 0.700), (1.52, 0.735), (1.46, 0.760)]]
    hl += [surf_top(x, z, 0.006) for x, z in [(0.835, 1.50), (0.79, 1.62), (0.70, 1.76), (0.56, 1.88), (0.40, 1.965), (0.30, 2.005)]]
    hl.append(hl[0])
    det['headlight'] = hl
    det['indicator_strip'] = on_front([(0.42, 0.566), (0.60, 0.574), (0.74, 0.594)]) + [surf_side(z, y, 0.007) for z, y in [(1.82, 0.645), (1.72, 0.675)]]
    # twin round projector pods
    pods = []
    for cx, cy2, r in [(0.42, 0.590, 0.038), (0.59, 0.606, 0.036)]:
        c = surf_front(cx, cy2, 0.010)
        nrm = norm([0.45, 0.35, 0.82])
        u = norm(cross([0, 1, 0], nrm))
        v = cross(nrm, u)
        pods.append(circle(c, r, 12, u, v))
        pods.append(circle(c, r * 0.45, 8, u, v))
    det['pods'] = pods
    # side gill (indicator vent) behind the front arch
    det['gill'] = [surf_side(z, y, 0.006) for z, y in
                   [(0.70, 0.545), (0.58, 0.555), (0.53, 0.600), (0.57, 0.640), (0.71, 0.625), (0.70, 0.545)]]
    # mirror (housing on a short arm at the front of the door)
    zm = 0.02
    bx, by = SH_W(zm) - 0.02, SH_Y(zm) + 0.01
    det['mirror'] = [[bx, by, zm + 0.02], [bx + 0.05, by + 0.05, zm + 0.01], [0.950, by + 0.08, zm - 0.01],
                     [0.955, by + 0.165, zm - 0.02], [0.86, by + 0.175, zm - 0.01], [bx + 0.03, by + 0.12, zm],
                     [bx + 0.05, by + 0.05, zm + 0.01]]
    det['mirror_glass'] = [[0.875, by + 0.085, zm - 0.04], [0.945, by + 0.09, zm - 0.04],
                           [0.948, by + 0.155, zm - 0.045], [0.870, by + 0.160, zm - 0.04], [0.875, by + 0.085, zm - 0.04]]
    # door handle (flush strip)
    det['door_handle'] = [surf_side(z, SH_Y(z) - 0.07, 0.006) for z in (-0.46, -0.54, -0.62)]
    # tail lamp: L shape, a wide bar under the ducktail that wraps the corner and runs down the wing
    tl = on_rear([(0.42, 0.815), (0.62, 0.825), (0.76, 0.812), (0.80, 0.795)])
    tl += [surf_side(z, y, 0.006) for z, y in [(-1.96, 0.800), (-1.90, 0.795), (-1.84, 0.780), (-1.83, 0.745)]]
    tl += on_rear([(0.80, 0.722), (0.66, 0.728), (0.52, 0.748), (0.42, 0.768), (0.42, 0.815)])
    det['tail_lamp'] = tl
    det['tail_lamp_inner'] = on_rear([(0.46, 0.790), (0.70, 0.795)]) + [surf_side(-1.90, 0.77, 0.007)]
    # rear bumper top crease and number plate recess
    det['bumper_crease'] = on_rear([(0.0, 0.600), (0.40, 0.600), (0.66, 0.615), (0.80, 0.65)])
    # rear bumper lower edge / diffuser
    det['diffuser'] = on_rear([(0.0, 0.29), (0.30, 0.29), (0.52, 0.32), (0.62, 0.36), (0.70, 0.36)])
    # exhaust tip (one each side)
    c = surf_rear(0.40, 0.30, 0.03)
    det['exhaust'] = [circle(c, 0.042, 12, [1, 0, 0], [0, 1, 0]), circle([c[0], c[1], c[2] + 0.02], 0.032, 10, [1, 0, 0], [0, 1, 0])]
    # number plate recess on the boot face
    det['plate'] = on_rear([(0.0, 0.42), (0.27, 0.42), (0.28, 0.535), (0.0, 0.535)])
    # boot lid shut line on the deck
    bl = []
    for x in [0.0, 0.25, 0.45, 0.58, 0.66]:
        bl.append(surf_top(x, -1.40, 0.004))
    z = -1.46
    while z > -1.955:
        bl.append(surf_top(0.66 - 0.04 * smooth(-1.6, -1.95, z), z, 0.004))
        z -= 0.08
    bl.append(surf_rear(0.62, 0.84))
    bl.append(surf_rear(0.60, 0.82))
    det['boot_lid'] = bl
    # roll hoop and its fairing behind each seat
    hz = -0.88
    hoop = []
    for i in range(13):
        a = math.pi * i / 12
        hoop.append([0.40 - 0.17 * math.cos(a), 0.93 + 0.155 * math.sin(a) ** 0.8, hz])
    det['roll_hoop'] = hoop
    det['hoop_fairing'] = [[0.23, 0.935, hz - 0.01], [0.27, 1.03, hz - 0.06], [0.40, 1.065, hz - 0.10],
                           [0.53, 1.03, hz - 0.06], [0.57, 0.935, hz - 0.01]]
    # seats
    det['seat_back'] = [[0.20, 0.47, -0.62], [0.21, 0.93, -0.76], [0.27, 1.00, -0.79], [0.53, 1.00, -0.79],
                        [0.58, 0.93, -0.76], [0.59, 0.47, -0.62]]
    det['seat_cushion'] = [[0.20, 0.47, -0.62], [0.21, 0.45, -0.14], [0.58, 0.45, -0.14], [0.59, 0.47, -0.62]]
    det['headrest'] = [[0.31, 1.00, -0.79], [0.32, 1.07, -0.81], [0.48, 1.07, -0.81], [0.49, 1.00, -0.79]]
    # dash top edge with the twin instrument/passenger cowls
    det['dash'] = [[0.0, 0.88, 0.44], [0.10, 0.895, 0.42], [0.22, 0.92, 0.38], [0.37, 0.935, 0.36],
                   [0.52, 0.92, 0.38], [0.66, 0.895, 0.42], [0.76, 0.875, 0.46]]
    # door shut lines are in the door group (they move with the door)

    mirrored = {k: v for k, v in det.items()}
    # single (not mirrored): steering wheel on the car's RIGHT (-x), fuel flap on the right rear wing
    single = {}
    sc = [-0.37, 0.92, 0.12]
    tilt = math.radians(25)
    u = [1, 0, 0]
    v = [0, math.cos(tilt), math.sin(tilt)]
    single['steering_wheel'] = circle(sc, 0.185, 20, u, v)
    single['steering_hub'] = circle([sc[0], sc[1] - 0.01, sc[2] - 0.02], 0.06, 10, u, v)
    single['steering_spokes'] = [[sc[0] - 0.185, sc[1], sc[2]], [sc[0] + 0.185, sc[1], sc[2]]]
    fz, fy = -1.45, 0.76
    ff = []
    for i in range(13):
        a = 2 * math.pi * i / 12
        p = surf_side(fz + 0.065 * math.cos(a), fy + 0.065 * math.sin(a), 0.006)
        ff.append([-p[0], p[1], p[2]])
    single['fuel_flap'] = ff
    return mirrored, single


def build_glass():
    # windscreen frame: base, A-pillar, header (half, mirrored)
    base = [[0.0, 0.894, 0.535], [0.30, 0.892, 0.525], [0.55, 0.882, 0.505], [0.75, 0.866, 0.480]]
    pillar = [[0.75, 0.866, 0.480], [0.735, 0.98, 0.30], [0.705, 1.10, 0.10], [0.665, 1.215, -0.12]]
    header = [[0.665, 1.215, -0.12], [0.45, 1.236, -0.132], [0.20, 1.247, -0.138], [0.0, 1.250, -0.140]]
    inner = [[0.0, 0.925, 0.49], [0.65, 0.905, 0.445], [0.61, 1.19, -0.095], [0.0, 1.222, -0.115]]
    # side window (door glass), roof up
    side = [[SH_W(0.30) - 0.035, SH_Y(0.30) + 0.02, 0.30], [0.75, 0.98, 0.20], [0.72, 1.10, 0.04], [0.69, 1.18, -0.10]]
    for z in (-0.18, -0.28, -0.38, -0.48, WIN_TOP_R):
        side.append([R_XR(z) + 0.006, R_YR(z) - 0.035, z])
    for z, yy in ((-0.66, 1.12), (-0.71, 1.06), (-0.74, 0.98), (-0.75, 0.92)):
        side.append([SH_W(z) - 0.06 + (R_XR(z) - SH_W(z) + 0.06) * (yy - 0.88) / 0.30 + 0.006, yy, z])
    z = -0.68
    while z < 0.30:
        side.append([SH_W(z) - 0.035, SH_Y(z) + 0.02, z])
        z += 0.14
    side.append(side[0])
    lines = [base, pillar, header, inner, side]
    fill = [[0.0, 0.894, 0.535], [0.75, 0.866, 0.480], [0.665, 1.215, -0.12], [0.0, 1.250, -0.140]]
    return clean(lines, 0.001), [r3(p) for p in fill]


def build_door():
    """left door (x+): shut line outline following the flank, hinge at its front edge"""
    zf, zr = 0.37, -0.78
    out = []
    # front edge, bottom to top
    for y in [0.20, 0.35, 0.50, 0.65]:
        out.append(surf_side(zf, y, 0.004))
    out.append(surf_side(zf, SH_Y(zf) - 0.03, 0.004))
    out.append([SH_W(zf) - 0.03, SH_Y(zf) + 0.010, zf])
    # top edge
    z = zf - 0.10
    while z > zr:
        out.append([SH_W(z) - 0.03, SH_Y(z) + 0.012, z])
        z -= 0.10
    out.append([SH_W(zr) - 0.03, SH_Y(zr) + 0.012, zr])
    # rear edge down
    for y in [SH_Y(zr) - 0.03, 0.60, 0.45, 0.30, 0.20]:
        out.append(surf_side(zr, y, 0.004))
    # bottom edge forward (just above the sill)
    z = zr + 0.10
    while z < zf:
        out.append(surf_side(z, 0.20, 0.004))
        z += 0.10
    out.append(out[0])
    pivot = [round(SH_W(zf) - 0.02, 4), 0.50, zf]
    return [r3(p) for p in decimate(out, 0.001)], pivot


# ------------------------------------------------------------------ soft top
# Roof up: a low fabric top. Highest just behind the header, then a long falling fastback line
# down to the deck in front of the boot lid. Side windows end in a point (teardrop), and the
# fabric C-pillar comes down to the belt behind them. Small rear window in the slope.
ROOF_Z = [-0.13, -0.25, -0.40, -0.55, -0.70, -0.85, -1.00, -1.15, -1.33]
R_YC = _pchip([(-0.13, 1.250), (-0.25, 1.270), (-0.40, 1.278), (-0.55, 1.274), (-0.70, 1.252),
               (-0.85, 1.200), (-1.00, 1.120), (-1.15, 1.015), (-1.33, 0.878)])
R_XR = _pchip([(-0.13, .665), (-0.55, .685), (-0.85, .712), (-1.15, .750), (-1.33, .785)])
R_YR = _pchip([(-0.13, 1.215), (-0.40, 1.238), (-0.55, 1.234), (-0.70, 1.206), (-0.85, 1.148),
               (-1.00, 1.066), (-1.15, 0.968), (-1.33, 0.868)])
WIN_TIP = (-0.76, 0.880)      # (z, y) where the side window's rear point meets the belt
WIN_TOP_R = -0.58             # side window leaves the roof rail here


def win_rear_y(z):
    """height of the side window's sloping rear edge at z (rail at WIN_TOP_R down to the tip)"""
    t = (z - WIN_TOP_R) / (WIN_TIP[0] - WIN_TOP_R)
    t = max(0.0, min(1.0, t))
    return R_YR(WIN_TOP_R) + (WIN_TIP[1] - R_YR(WIN_TOP_R)) * (t ** 0.85)


def roof_section_up(z):
    """full section (9 points, car's right to left): bottom, flank, rail, top side, centre, ...
    Above the side glass the 'bottom' is the rail itself (no fabric below it there)."""
    yc, xr, yr = R_YC(z), R_XR(z), R_YR(z)
    if z >= WIN_TOP_R:
        bx, by = xr, yr
    elif z > WIN_TIP[0]:
        by = win_rear_y(z)
        bx = xr + (SH_W(z) - 0.065 - xr) * (yr - by) / max(1e-6, yr - SH_Y(z))
    else:
        bx, by = SH_W(z) - 0.06, SH_Y(z) + 0.012
    mx, my = ((bx + xr) / 2 + 0.008, (by + yr) / 2) if by < yr - 1e-4 else (bx, by)
    half = [[bx, by], [mx, my], [xr, yr], [xr * 0.55, yc - (yc - yr) * 0.30], [0.0, yc]]
    right = [[-p[0], p[1], z] for p in half[:-1]]          # right bottom .. right top side
    left = [[p[0], p[1], z] for p in reversed(half[:-1])]  # left top side .. left bottom
    return right + [[0.0, yc, z]] + left


ROOF_PIVOT = (-1.05, 0.860)
# stowed (z, y) of each section's centre: Z-fold, the front header ends on top as the cover
ROOF_STOW = [(-1.30, 0.925), (-1.24, 0.917), (-1.17, 0.910), (-1.10, 0.903), (-1.05, 0.897),
             (-1.02, 0.891), (-1.08, 0.885), (-1.18, 0.880), (-1.30, 0.875)]

def _polar(p):
    dz, dy = p[0] - ROOF_PIVOT[0], p[1] - ROOF_PIVOT[1]
    return math.hypot(dz, dy), math.atan2(dy, dz)


def roof_pose(fold):
    e = fold * fold * (3 - 2 * fold)
    secs = []
    for k, z in enumerate(ROOF_Z):
        up = roof_section_up(z)
        cu = up[4]                               # centre point
        r0, a0 = _polar((z, cu[1]))
        r1, a1 = _polar(ROOF_STOW[k])
        if a1 < a0 - 1e-6:
            a1 += 2 * math.pi
        # sections at the back barely move; the front ones swing up and over
        r = r0 + (r1 - r0) * e
        a = a0 + (a1 - a0) * e
        cz = ROOF_PIVOT[0] + r * math.cos(a)
        cy = ROOF_PIVOT[1] + r * math.sin(a)
        flat_w = 0.62
        sec = []
        for i, p in enumerate(up):
            ox, oy = p[0], p[1] - cu[1]
            # stowed: a flat, slightly narrower bow
            fx = (flat_w * (1 if ox >= 0 else -1) * min(1.0, abs(ox) / max(1e-6, R_XR(z)))) if abs(ox) > 1e-6 else 0.0
            fy = -0.02 * (abs(ox) / max(1e-6, R_XR(z))) ** 2
            x = ox + (fx - ox) * e
            y = cy + oy + (fy - oy) * e
            sec.append(r3([x, y, cz]))
        secs.append(sec)
    longs = []
    for j in (0, 2, 3, 4, 5, 6, 8):
        longs.append([s[j] for s in secs])

    def at(u, v):
        """point on the top surface: u = section index (fractional), v = -1 (rail right) .. +1 (rail left)"""
        i = min(len(secs) - 2, int(u))
        t = u - i
        # indices 2..6 span rail to rail
        w = (v + 1) / 2 * 4 + 2
        j = min(5, int(w))
        q = w - j
        def sp(s):
            return [s[j][k] + (s[j + 1][k] - s[j][k]) * q for k in range(3)]
        a_, b_ = sp(secs[i]), sp(secs[i + 1])
        return r3([a_[k] + (b_[k] - a_[k]) * t + (0.004 if k == 1 else 0) for k in range(3)])
    win = [at(u, v) for u, v in [(5.25, -0.55), (5.25, 0.0), (5.25, 0.55), (6.2, 0.62), (7.35, 0.62),
                                 (7.35, 0.0), (7.35, -0.62), (6.2, -0.62), (5.25, -0.55)]]
    return {"fold": round(fold, 4), "sections": secs, "longs": longs, "window": win}


# ------------------------------------------------------------------ wheel (local space)
def build_wheel():
    """axle at the origin, wheel axis = x. Local +x points OUT of the car (QML flips it per side).
    A point is (x, y, z) with y up and z forward at spin 0."""
    def ring(r, x, n):
        return [r3([x, r * math.sin(2 * math.pi * i / n), r * math.cos(2 * math.pi * i / n)]) for i in range(n + 1)]
    tyre = ring(TYRE_R, 0.0, 28)
    inner = ring(TYRE_R, -TYRE_W, 20)
    sidewall = ring(TYRE_R - 0.03, 0.012, 24)
    rim = ring(RIM_R, -0.005, 24)
    disc = ring(0.150, -0.095, 18)
    hat = ring(0.085, -0.085, 12)
    hub = ring(0.045, -0.02, 10)
    # 5 double spokes (10 spokes in pairs, star style)
    spokes = []
    for k in range(5):
        base = 2 * math.pi * k / 5
        for side in (-1, 1):
            t = base + side * 0.13
            spokes.append([r3([-0.020, r * math.sin(a), r * math.cos(a)]) for r, a in
                           [(0.050, base + side * 0.05), (0.13, t - side * 0.02), (RIM_R - 0.012, t + side * 0.035)]])
    # drilled disc: short slots
    slots = []
    for k in range(8):
        a = 2 * math.pi * k / 8 + 0.2
        slots.append([r3([-0.096, r * math.sin(a + (r - 0.10) * 2.0), r * math.cos(a + (r - 0.10) * 2.0)]) for r in (0.10, 0.13)])
    # tread edge ticks
    ticks = []
    for k in range(10):
        a = 2 * math.pi * k / 10
        ticks.append([r3([0.0, TYRE_R * math.sin(a), TYRE_R * math.cos(a)]), r3([-TYRE_W, TYRE_R * math.sin(a), TYRE_R * math.cos(a)])])
    # brake caliper: fixed (does not spin), behind the axle and up
    cal = []
    for r in (0.118, 0.172):
        cal.append([r3([-0.10, r * math.sin(a), r * math.cos(a)]) for a in
                    [math.radians(d) for d in range(110, 171, 10)]])
    caliper = cal[0] + list(reversed(cal[1])) + [cal[0][0]]
    return {"tyre": tyre, "inner": inner, "sidewall": sidewall, "rim": rim, "disc": disc, "hat": hat,
            "hub": hub, "spokes": spokes, "slots": slots, "ticks": ticks, "caliper": caliper}


# ------------------------------------------------------------------ lamps
def build_lamps():
    L = []

    def add(t, p, r):
        L.append({"type": t, "p": r3(p), "r": r})
    add("headlight", surf_front(0.42, 0.590, 0.012), 0.038)
    add("highbeam_origin", surf_front(0.59, 0.606, 0.012), 0.036)
    add("indicator_front", surf_side(1.80, 0.652, 0.012), 0.030)
    add("indicator_side", surf_side(0.63, 0.590, 0.012), 0.022)
    add("fog", surf_front(0.63, 0.288, 0.01), 0.032)
    add("tail", surf_rear(0.62, 0.785, 0.01), 0.042)
    add("indicator_rear", surf_side(-1.88, 0.780, 0.012), 0.030)
    add("reverse", surf_rear(0.48, 0.775, 0.01), 0.026)
    return L


# ------------------------------------------------------------------ everything
def build_data():
    shell_mesh, shell_key, skin = build_shell()
    det, single = build_details()
    det_lines = []
    det_names = []
    for k, v in det.items():
        if v and isinstance(v[0][0], list):     # list of polylines
            for i, l in enumerate(v):
                det_lines.append(l)
                det_names.append(k if len(v) == 1 else "%s_%d" % (k, i))
        else:
            det_lines.append(v)
            det_names.append(k)
    det_lines = clean(det_lines, 0.001)
    sgl_names = list(single.keys())
    sgl_lines = clean([single[k] for k in sgl_names], 0.001)
    glass_lines, glass_fill = build_glass()
    door, pivot = build_door()
    door_r = [[-p[0], p[1], p[2]] for p in door]
    poses = [roof_pose(i / 6) for i in range(7)]
    wheel = build_wheel()
    data = {
        "version": 1,
        "name": "BMW Z4 E85 roadster (approximation, real dimensions)",
        "units": "metres",
        "axes": "x across (+x = car's left), y up, z forward (nose is +)",
        "dims": {"length": round(NOSE - TAIL, 3), "width": round(2 * max(p[0] for l in shell_mesh + shell_key for p in l), 3),
                 "height_roof_up": 1.300, "wheelbase": round(FA - RA, 3), "nose_z": NOSE, "tail_z": round(TAIL, 3)},
        "wheel": {"radius": TYRE_R, "rim": RIM_R, "width": TYRE_W,
                  "axle": {"front": [round(WHEEL_X_F, 4), AXLE_Y, FA], "rear": [round(WHEEL_X_R, 4), AXLE_Y, round(RA, 4)]}},
        "groups": {
            "shell_mesh": {"role": "carLines", "alpha": 0.22, "width": 1.0, "mirror_x": True, "lines": shell_mesh},
            "shell_key": {"role": "carLines", "glow": True, "width": 1.7, "mirror_x": True, "lines": shell_key},
            "skin": {"role": "carLines", "mirror_x": True, "note": "cross sections, same index meaning, for the translucent skin and the scan line (not drawn as lines)", "sections": skin},
            "details": {"role": "carLines", "alpha": 0.85, "width": 1.5, "mirror_x": True, "names": det_names, "lines": det_lines},
            "details_single": {"role": "carLines", "alpha": 0.85, "width": 1.5, "mirror_x": False, "names": sgl_names, "lines": sgl_lines,
                               "note": "steering wheel on the car's right (-x, right-hand drive), fuel flap on the right rear wing"},
            "glass": {"role": "carGlass", "width": 2.2, "mirror_x": True, "lines": glass_lines, "fill": glass_fill},
            "roof": {"role": "carRoof", "note": "7 poses, fold 0 (up) .. 1 (stowed). Each pose: sections (9 points, car right to left: bottom, flank, rail, top side, centre, ...), longs (lines through the sections), window (rear window). Same point count in every pose: lerp point by point. The lift arc is already in the poses.",
                     "poses": poses},
            "door_L": {"pivot": pivot, "axis": [0, 1, 0], "open_angle": 0.85, "lines": [door]},
            "door_R": {"pivot": [-pivot[0], pivot[1], pivot[2]], "axis": [0, 1, 0], "open_angle": -0.85, "lines": [door_r]},
            "wheel": dict({"role": "carWheels", "note": "local space: axle at origin, +x = outward. Spokes and slots spin; caliper does not."}, **{k: v for k, v in wheel.items() if k != "caliper"}),
            "brake": {"role": "carTaillights", "disc": wheel["disc"], "caliper": wheel["caliper"]},
            "lamps": build_lamps(),
        },
    }
    return data


def count_segments(d):
    g = d["groups"]
    n = 0

    def segs(lines, m=1):
        return sum(len(l) - 1 for l in lines) * m
    n += segs(g["shell_mesh"]["lines"], 2) + segs(g["shell_key"]["lines"], 2) + segs(g["details"]["lines"], 2)
    n += segs(g["details_single"]["lines"]) + segs(g["glass"]["lines"], 2)
    p = g["roof"]["poses"][0]
    n += segs(p["sections"]) + segs(p["longs"]) + segs([p["window"]])
    n += segs(g["door_L"]["lines"]) * 2
    w = g["wheel"]
    per = segs([w["tyre"], w["inner"], w["sidewall"], w["rim"], w["disc"], w["hat"], w["hub"]]) + segs(w["spokes"]) + segs(w["slots"]) + segs(w["ticks"]) + segs([g["brake"]["caliper"]])
    n += per * 4
    return n


if __name__ == "__main__":
    import json, sys
    d = build_data()
    out = sys.argv[1] if len(sys.argv) > 1 else "z4_wire.json"
    with open(out, "w") as f:
        json.dump(d, f, separators=(",", ":"))
    print("segments (both sides, 4 wheels):", count_segments(d))
