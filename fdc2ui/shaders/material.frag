#version 440
// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
// A card made of something: metal, carbon, leather, engraving ... with a rounded edge, a rim, screws and stitches, lit from one side.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float reach;      // as in edgefield.frag
    vec2 size;        // px of the card
    float pad;        // px of room round the card, for its shadow
    float kind;       // which material (Materials.js)
    vec4 col;
    vec4 rimCol;
    vec4 fixCol;
    vec4 threadCol;
    float rim;        // px, 0 = none
    float rimKind;    // 0 round 1 flat 2 stepped 3 coin edge 4 rope
    float edge;       // px of rounded edge
    float sunk;       // 1 = pressed in instead of standing out
    float grain;      // size of the pattern, px
    float shine;      // 0..1.5
    float bump;       // how deep the pattern is, 0..2
    float shadow;     // 0..1
    float lamp;       // where the light comes from, radians
    float turn;       // the shape and its pattern turned (cogs), radians
    float fixKind;    // 0 none 1 slotted 2 hex 3 cross 4 rivet
    float fixPlan;    // 0 corners, 1 corners and middles, N = round the edge
    float fixSize;    // px
    float fixIn;      // px from the edge
    float stitch;     // px from the edge, 0 = none
    float hollow;     // 1 = only the rim is there
    float unit;       // px of the short side
    float band;       // px: only this much round the edge is drawn, shaped as a rim (a rim made of a material), 0 = all of it
    float over;       // 1 = only the rim and the screws (they lie over something else)
    float ink;        // 1 = laid over a drawing (a ring, a bar, numbers): its shape and its light and dark stay
    float lift;       // 1 = a dark picture is evened out, so a needle, a ring or a number in it can still be read
    float inkCol;     // 0..1: how much of the drawing's own colours stays
    float maps;       // 1 = your picture came with bumps, roughness, metal and height (a texture zip)
};
layout(binding = 1) uniform sampler2D fieldTex;
layout(binding = 2) uniform sampler2D ownTex;     // your own picture, repeated
layout(binding = 3) uniform sampler2D normTex;    // its bumps (red, green) and roughness (blue)
layout(binding = 4) uniform sampler2D hgtTex;     // its metal (red) and height (green)
layout(binding = 5) uniform sampler2D inkTex;     // the drawing it is laid over

const float PI = 3.14159265;
float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
vec2 hash2(vec2 p) { return vec2(hash(p), hash(p + 17.17)); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y); }
float fbm(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 5; ++i) { s += a * noise(p); p = p * 2.03 + 11.7; a *= 0.5; } return s; }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, s, -s, c); }

// the room it reflects: a soft light above, a darker floor, a bright line at the horizon, a warm lamp to one side
vec3 room(vec3 r, float soft) {
    float up = -r.y;
    vec3 c = mix(vec3(0.10, 0.11, 0.13), vec3(0.62, 0.68, 0.78), smoothstep(-0.7, 0.95, up));
    c += vec3(1.5, 1.52, 1.6) * smoothstep(0.55 - soft, 0.72 + soft * 0.5, up) * smoothstep(1.02 + soft, 0.86, up);
    c += vec3(1.35, 1.2, 1.0) * smoothstep(0.35 + soft, 0.0, abs(r.x * cos(lamp) + r.y * sin(lamp) - 0.62)) * 0.75;
    c *= mix(1.0, 0.45 + 0.55 * smoothstep(0.0, 0.22 + soft, abs(up + 0.12)), 1.0 - soft);
    return c;
}
vec4 cells(vec2 p) {      // nearest and second nearest point (leather, hammered)
    vec2 i = floor(p), f = fract(p); float d1 = 9.0, d2 = 9.0; vec2 v1 = vec2(0.0);
    for (int y = -1; y <= 1; ++y) for (int x = -1; x <= 1; ++x) { vec2 g = vec2(float(x), float(y)); vec2 o = g + hash2(i + g) * 0.85 - f; float d = dot(o, o);
        if (d < d1) { d2 = d1; d1 = d; v1 = o; } else if (d < d2) d2 = d; }
    return vec4(sqrt(d1), sqrt(d2), v1);
}
// plating: panels of mixed sizes, long ones and square ones. Gives the px to the nearest seam each way, a number for the panel, its short side
vec4 plate(vec2 p, float g) {
    float S = g * 11.0; vec2 c = floor(p / S), o = c * S, z = vec2(S); float id = hash(c * 1.31 + 2.7);
    for (int i = 0; i < 3; ++i) { float h = hash(vec2(id * 91.7, float(i) + 1.3)); if (h < 0.24 && i > 0) continue; float cut = 0.32 + 0.36 * hash(vec2(id * 37.1, float(i) + 6.1));
        if (h < 0.62) { float m = o.x + z.x * cut; if (p.x < m) z.x *= cut; else { o.x = m; z.x *= 1.0 - cut; id = fract(id * 7.13 + 0.37); } }
        else { float m = o.y + z.y * cut; if (p.y < m) z.y *= cut; else { o.y = m; z.y *= 1.0 - cut; id = fract(id * 5.71 + 0.61); } } }
    vec2 q = min(p - o, o + z - p); return vec4(q, id, min(z.x, z.y)); }
// height of the pattern at p (only materials with a real relief)
float relief(vec2 p, vec2 q, float g) {
    if (kind < 4.5 && kind > 3.5) return 0.0;
    if (kind > 4.5 && kind < 5.5) { vec4 c = cells(p / (g * 0.55)); return smoothstep(0.0, 0.32, c.y - c.x) * 0.55 + noise(p / (g * 0.09)) * 0.12; }          // leather
    if (kind > 5.5 && kind < 6.5) { vec4 c = cells(p / (g * 1.5)); return c.x * c.x * 1.5; }                                                                  // hammered
    if (kind > 6.5 && kind < 7.5) { vec2 k = abs(fract(rot(PI / 4.0) * p / (g * 0.62)) - 0.5); return 1.1 - 2.2 * max(k.x, k.y); }                            // knurled
    if (kind > 7.5 && kind < 8.5) { float r = length(q), a = atan(q.y, q.x); return sin(r / (g * 0.16) + 2.6 * sin(a * 24.0) * smoothstep(0.0, unit * 0.12, r)) * 0.42; }   // engraved rosette
    if (kind > 11.5 && kind < 12.5) {                                                                                                                          // plating
        vec4 t = plate(p, g); float e = min(t.x, t.y); return -smoothstep(1.6, 0.5, e) * 0.9 - 0.35 * smoothstep(2.6, 1.6, abs(length(vec2(t.x - 6.0, t.y - 6.0)))) * step(26.0, t.w); }
    if (kind > 13.5 && kind < 14.5) { return -smoothstep(0.30, 0.24, length(fract(p / (g * 0.9) + vec2(0.5 * mod(floor(p.y / (g * 0.9)), 2.0), 0.0)) - 0.5)) * 1.2; }          // punched
    return 0.0;
}
vec3 metal(vec3 base, vec3 n, float soft) { vec3 r = reflect(vec3(0.0, 0.0, -1.0), n); return base * room(r, soft) * (0.55 + 0.75 * shine); }

// one screw head at c: colour in rgb, cover in a
vec4 head(vec2 p, vec2 c, float seed) {
    vec2 v = p - c; float r = length(v), R = fixSize; if (r > R * 1.5) return vec4(0.0);
    float sh = smoothstep(R * 1.45, R * 0.9, length(v - vec2(-cos(lamp), -sin(lamp)) * R * 0.22)) * 0.55;       // its own shadow
    float a = smoothstep(R + 0.7, R - 0.7, r);
    float slope = smoothstep(R * 0.62, R, r); vec3 n = normalize(vec3(v / max(r, 0.01) * slope * 1.1 + 0.001, 1.0));
    if (fixKind > 3.5) n = normalize(vec3(v / R * 1.15, 1.0));
    vec3 k = metal(fixCol.rgb, n, 0.18) * (0.92 + 0.16 * noise(vec2(r * 2.0, 3.0)));
    vec2 q = rot(seed * 6.28) * v; float cut = 0.0;
    if (fixKind < 1.5) cut = smoothstep(R * 0.15, R * 0.10, abs(q.x)) * smoothstep(R * 0.92, R * 0.82, r);
    else if (fixKind < 2.5) { float h = max(abs(q.x), abs(q.x) * 0.5 + abs(q.y) * 0.866); cut = smoothstep(R * 0.52, R * 0.44, h); }
    else if (fixKind < 3.5) cut = max(smoothstep(R * 0.14, R * 0.09, abs(q.x)), smoothstep(R * 0.14, R * 0.09, abs(q.y))) * smoothstep(R * 0.66, R * 0.58, r);
    k = mix(k, k * 0.13 + 0.015 * smoothstep(0.0, R, q.y + R), cut);
    return vec4(k * a, max(a, sh));
}
vec4 screws(vec2 p) {
    if (fixKind < 0.5) return vec4(0.0);
    vec2 c = size * 0.5, h = c - fixIn; vec2 s = vec2(p.x < c.x ? -1.0 : 1.0, p.y < c.y ? -1.0 : 1.0);
    if (fixPlan < 1.5) {
        vec4 a = head(p, c + s * h, hash(s + 0.37 + size.x * 0.001));
        if (fixPlan > 0.5) { vec4 b = size.x >= size.y ? head(p, c + vec2(0.0, s.y * h.y), hash(s.yy + 5.1)) : head(p, c + vec2(s.x * h.x, 0.0), hash(s.xx + 5.1)); if (b.a > a.a) a = b; }
        return a;
    }
    vec2 v = (p - c) / h; float st = 2.0 * PI / fixPlan, i = floor(atan(v.y, v.x) / st + 0.5 + 0.5 * step(7.5, fixPlan));
    float a = (i - 0.5 * step(7.5, fixPlan)) * st;
    return head(p, c + vec2(cos(a), sin(a)) * h, hash(vec2(i, 3.3)));
}

// (reached with a bias: asking for that mip by name, textureLod, needs an extension some head units' graphics chips do not have, and
// then nothing at all made of a material was drawn)
// a picture's own dark and light, round the brightness a thing that has to be read needs (its average is its smallest mip)
vec3 even(vec3 c) { vec3 m = texture(ownTex, qt_TexCoord0, 14.0).rgb; float l = max(0.04, dot(m, vec3(0.3, 0.59, 0.11))); return clamp(c * (0.62 / l), 0.0, 1.35); }
// the shape of a rim: which way it faces at t (0 its outer side .. 1 its inner side), and how much darker it is there
vec3 profile(float t, vec2 e, vec2 q, float wide) {
    vec2 tn, tg = vec2(-e.y, e.x); float ex = 0.0;
    if (rimKind < 0.5) tn = e * cos(t * PI) * 1.15;
    else if (rimKind < 1.5) tn = e * (smoothstep(0.22, 0.0, t) - smoothstep(0.80, 1.0, t)) * 1.1;
    else if (rimKind < 2.5) { float u = t < 0.42 ? t / 0.42 : (t - 0.42) / 0.58; tn = e * (t < 0.42 ? cos(u * PI) * 1.0 : cos(u * PI) * 0.85); ex = -0.55 * smoothstep(0.05, 0.0, abs(t - 0.42)); }
    else { bool roundish = abs(size.x - size.y) < unit * 0.1; float al = roundish ? atan(q.y, q.x) * unit * 0.5 : dot(q, tg); float w = max(3.0, wide * (rimKind < 3.5 ? 0.28 : 0.8)); if (roundish) w = PI * unit / max(8.0, floor(PI * unit / w));
           if (rimKind > 3.5) al += (t - 0.5) * wide * 0.9; float s = sin(al / w * 2.0 * PI); tn = e * cos(t * PI) * 0.8 + tg * s * 0.75 * smoothstep(0.0, 0.2, t) * smoothstep(1.0, 0.8, t); ex = -0.25 * smoothstep(0.2, -1.0, s) * smoothstep(0.0, 0.2, t) * smoothstep(1.0, 0.8, t); }
    return vec3(tn, ex);
}

void main() {
    vec2 full = size + 2.0 * pad, p = qt_TexCoord0 * full - pad, c = size * 0.5;
    vec2 pt = turn == 0.0 ? p : rot(-turn) * (p - c) + c;                       // where that is on the shape
    vec2 uv = pt / size;
    bool in_ = uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0;
    vec4 f = in_ ? texture(fieldTex, uv) : vec4(0.0);
    vec2 L = vec2(cos(lamp), sin(lamp));                                        // towards the light
    float d = f.r * reach, a = f.a;
    vec2 e = f.a > 0.01 ? f.gb * 2.0 - 1.0 : vec2(0.0); if (turn != 0.0) e = rot(turn) * e;

    // the shadow it throws on what is behind
    float sh = 0.0;
    if (shadow > 0.0) {
        float R = pad * 0.42; vec2 o = p + L * pad * 0.42; if (turn != 0.0) o = rot(-turn) * (o - c) + c;
        for (int i = 0; i < 20; ++i) { float t = float(i) * 2.39996, r = R * sqrt((float(i) + 0.5) / 20.0); vec2 q = (o + vec2(cos(t), sin(t)) * r) / size;
            if (q.x >= 0.0 && q.y >= 0.0 && q.x <= 1.0 && q.y <= 1.0) { vec4 fs = texture(fieldTex, q); sh += fs.a * (hollow > 0.5 ? step(fs.r * reach, rim) : 1.0); } }
        sh = sh / 20.0 * shadow * 0.8;
    }
    if (a < 0.003) { fragColor = vec4(0.0, 0.0, 0.0, sh) * qt_Opacity; return; }

    vec3 k; float cover = a;
    float inRim = rim > 0.5 ? smoothstep(rim + 0.6, rim - 0.6, d) : 0.0;
    vec2 q = p - c; float g = max(2.0, grain); vec2 pp = turn != 0.0 ? pt : p, qq = turn != 0.0 ? pt - c : q;

    // ---- the face
    float din = d - rim; vec3 n = vec3(0.0, 0.0, 1.0);
    if (edge > 0.5) { float t = clamp(din / edge, 0.0, 1.0); n.xy += e * (1.0 - t) * (1.0 - t) * 1.35 * (sunk > 0.5 ? -1.0 : 1.0); }
    float h0 = relief(pp, qq, g);
    if (kind > 4.5) { float w = 0.75; vec2 dh = vec2(relief(pp + vec2(w, 0.0), qq + vec2(w, 0.0), g) - h0, relief(pp + vec2(0.0, w), qq + vec2(0.0, w), g) - h0); if (turn != 0.0) dh = rot(turn) * dh; n.xy -= dh * bump * min(4.0, g * 0.22) ; }
    vec3 bp = vec3(0.0); if (band > 0.5) { bp = profile(clamp(d / band, 0.0, 1.0), e, q, band); n.xy += bp.xy; }
    n = normalize(n);
    vec3 b = col.rgb; vec3 inkc = vec3(1.0);
    if (ink > 0.5) { vec4 it = texture(inkTex, uv); inkc = it.rgb / max(it.a, 0.004); b = mix(b * (0.12 + 0.95 * max(inkc.r, max(inkc.g, inkc.b))), kind > 14.5 ? inkc * 1.45 : inkc * 1.1, inkCol); }
 float lit = 0.62 + 0.75 * max(0.0, dot(n, normalize(vec3(L, 1.25)))); float spec = pow(max(0.0, dot(n, normalize(vec3(L * 0.8, 1.6)))), 40.0) * shine;
    float fall = 1.0 + 0.32 * dot(q / size, L) * 2.0;                            // brighter on the lamp's side
    if (kind < 0.5) { k = b * lit * fall * 0.9 + spec * 0.12 + 0.05 * shine * smoothstep(0.35, 0.0, abs(dot(q, L) / unit - 0.25)); }                                         // satin paint
    else if (kind < 1.5) {                                                       // brushed
        float s = noise(vec2(pp.x / (g * 4.0), pp.y * 1.3)) * 0.55 + noise(vec2(pp.x / (g * 1.3) + 7.0, pp.y * 2.6)) * 0.45;
        float w = q.x / unit * 1.25 + 0.3 * L.x; float band = 0.55 + 0.62 * exp(-w * w * 1.6) + 0.22 * exp(-pow(w - 1.6, 2.0) * 3.0) + 0.22 * exp(-pow(w + 1.5, 2.0) * 3.0);
        k = b * (band * (0.72 + 0.35 * shine) + (s - 0.5) * 0.36 * bump) * (0.55 + 0.45 * lit) * 1.12; if (edge > 0.5) k += (metal(b, n, 0.2) - k) * smoothstep(edge, 0.0, din) * 0.85; }
    else if (kind < 2.5) {                                                       // spun: turned on a lathe
        float r = length(q), an = atan(q.y, q.x) - atan(L.y, L.x); float s = noise(vec2(r * 1.4, 2.0)) * 0.6 + noise(vec2(r * 0.45 , 9.0)) * 0.4;
        float lobe = pow(abs(cos(an)), 7.0) * 1.25 + pow(abs(cos(an + PI * 0.5)), 14.0) * 0.5 + 0.34 + 0.1 * sin(an * 3.0 + 1.0);
        k = b * (lobe * (0.65 + 0.45 * shine) + (s - 0.5) * 0.42 * bump); if (edge > 0.5) k += (metal(b, n, 0.2) - k) * smoothstep(edge, 0.0, din) * 0.85; }
    else if (kind < 3.5) {                                                       // polished
        vec3 m = normalize(vec3(n.xy + q / unit * vec2(0.35, 0.95) + 0.05 * sin(q.yx / unit * 5.0), 1.0)); k = metal(b, m, 0.05); }
    else if (kind < 4.5) {                                                       // carbon, a 2 x 2 twill under lacquer
        vec2 u = pp / (g * 0.62), i = floor(u), t = fract(u); float over = step(mod(i.x + i.y, 4.0), 1.5);
        float bow = over > 0.5 ? sin(t.x * PI) : sin(t.y * PI), run = over > 0.5 ? t.y : t.x; float thread = 0.86 + 0.14 * sin(run * 2.0 * PI * 5.0) * smoothstep(1.0, 4.0, g * 0.62 / 3.0);
        float ang = over > 0.5 ? abs(L.y) : abs(L.x); float w = dot(q, L) / unit; float sheen = 0.35 + 1.1 * exp(-pow(w - 0.35, 2.0) * (over > 0.5 ? 2.2 : 5.0)) * (0.5 + ang * 0.7);
        k = b * (0.25 + (over > 0.5 ? 1.05 : 0.55) * sheen * (0.35 + 0.65 * pow(bow, 0.7) * max(0.4, bump)) * thread); vec3 m = normalize(vec3(n.xy + q / unit * 0.5, 1.0)); k += room(reflect(vec3(0.0, 0.0, -1.0), m), 0.35) * 0.05 * shine + spec * 0.35 * smoothstep(edge, 0.0, din); }
    else if (kind < 5.5) { k = b * lit * fall * (0.72 + 0.42 * h0) * (0.92 + 0.16 * fbm(pp / (g * 6.0))) + spec * 0.16; }                                                    // leather
    else if (kind < 6.5) { k = metal(b, normalize(vec3(n.xy + q / unit * vec2(0.2, 0.6), 1.0)), 0.14); }                                                                   // hammered
    else if (kind < 7.5) { k = metal(b, normalize(vec3(n.xy * 1.2 + q / unit * vec2(0.12, 0.4), 1.0)), 0.3) * (0.55 + 0.5 * h0); }                                          // knurled
    else if (kind < 9.5) {                                                       // engraved rosette, sunray: enamel over metal
        float r = length(q) / unit, an = atan(q.y, q.x) - atan(L.y, L.x); float ray = kind > 8.5 ? noise(vec2((an + 4.0) * 60.0, 1.0)) * 0.5 + noise(vec2((an + 4.0) * 190.0, 5.0)) * 0.5 : 0.5;
        float lobe = pow(abs(cos(an)), 3.0) * 1.05 + pow(abs(cos(an + PI * 0.5)), 6.0) * 0.35 + 0.42; float sp2 = kind > 8.5 ? 0.0 : pow(max(0.0, dot(n, normalize(vec3(L, 0.9)))), 12.0) * 1.1 - 0.12;
        k = b * (lobe * (0.75 + 0.4 * shine) + (ray - 0.5) * 0.55 * bump + sp2 * bump) * (1.12 - 0.95 * r * r * 1.6) + b * b * lobe * 0.35 * shine; k = max(k, b * 0.06); k += spec * 0.1; }
    else if (kind < 10.5) {                                                      // wood
        vec2 u = pp / g; float w = fbm(vec2(u.x * 0.09, u.y * 0.55)); float ring = 0.5 + 0.5 * sin((u.y * 0.5 + w * 7.5) * 2.4); float pore = noise(vec2(u.x * 0.55, u.y * 7.0));
        k = mix(b * 0.42, b * 1.12, ring * 0.65 + 0.3 * w) * (0.78 + 0.3 * pore); k *= lit * fall * 0.92; vec3 m = normalize(vec3(n.xy + q / unit * 0.55, 1.0)); k += room(reflect(vec3(0.0, 0.0, -1.0), m), 0.3) * 0.07 * shine + spec * 0.3; }
    else if (kind < 11.5) {                                                      // smoked glass: see-through, with reflections
        vec3 m = normalize(vec3(n.xy * 1.3 + q / unit * vec2(0.3, 0.75), 1.0)); vec3 rf = room(reflect(vec3(0.0, 0.0, -1.0), m), 0.08); float sheet = smoothstep(0.02, 0.0, q.x / size.x + q.y / size.y * 0.55 + 0.12) * (0.55 - uv.y * 0.45);
        float rimLight = smoothstep(max(3.0, edge), 0.0, din); float al = clamp(col.a * 0.62 + rimLight * 0.35 + sheet * 0.12 * shine, 0.0, 1.0);
        k = b * 0.75 * al + (rf * 0.09 + sheet * 0.13) * shine + rf * rimLight * 0.5 * (b * 0.6 + 0.4); k = min(k, vec3(1.0)); cover = a * max(al, max(k.r, max(k.g, k.b))); k = k / max(cover / a, 0.001); }
    else if (kind < 12.5) {                                                      // plating: armoured panels
        vec4 t = plate(pp, g); float tone = 0.88 + 0.22 * t.z, wear = smoothstep(0.62, 0.8, fbm(pp / (g * 2.2))) ;
        k = b * lit * fall * tone + spec * 0.18; k *= 1.0 + h0 * 0.75; k = mix(k, k * 1.35 + 0.02, wear * 0.4 * bump); }
    else if (kind < 13.5) {                                                      // marble
        vec2 u = pp / (g * 5.0); float w = fbm(u + fbm(u * 1.7 + 3.0) * 1.6); float v = pow(1.0 - abs(2.0 * w - 1.0), 14.0) + 0.5 * pow(1.0 - abs(2.0 * fbm(u * 2.1 + 7.0) - 1.0), 18.0);
        k = b * (0.75 + 0.45 * w) * lit * fall * 0.9 + v * 0.42 * bump * mix(vec3(1.0), rimCol.rgb, 0.35); vec3 m = normalize(vec3(n.xy + q / unit * 0.6, 1.0)); k += room(reflect(vec3(0.0, 0.0, -1.0), m), 0.15) * 0.08 * shine + spec * 0.4; }
    else if (kind > 14.5 && maps > 0.5) {                                        // a texture with everything it came with
        vec2 tv = fract(pp / (g * 14.0)); vec3 alb = lift > 0.5 ? even(texture(ownTex, tv).rgb) * b : texture(ownTex, tv).rgb * b, nr = texture(normTex, tv).rgb, mh = texture(hgtTex, tv).rgb;
        vec2 dn = vec2(nr.r - 0.502, 0.502 - nr.g) * 2.0; if (turn != 0.0) dn = rot(turn) * dn; vec3 m = normalize(vec3(n.xy + dn * bump * 1.25, 1.0));
        vec2 Lp = turn != 0.0 ? rot(-turn) * L : L; float up = 0.0; for (int i = 1; i <= 4; ++i) up = max(up, texture(hgtTex, fract((pp + Lp * float(i) * g * 0.09) / (g * 14.0))).g - mh.g - 0.03 * float(i));
        float dark = 1.0 - clamp(up * 2.6 * bump, 0.0, 0.7);                     // what stands higher towards the light throws a shadow on it
        float ro = clamp(nr.b, 0.04, 1.0), mt = mh.r, dif = max(0.0, dot(m, normalize(vec3(L, 1.1))));
        vec3 md = normalize(vec3(m.xy + q / unit * vec2(0.25, 0.5), 1.0)); vec3 rf = room(reflect(vec3(0.0, 0.0, -1.0), md), clamp(ro * 0.9, 0.05, 0.9));
        float sp = pow(max(0.0, dot(m, normalize(vec3(L * 0.75, 1.5)))), mix(160.0, 5.0, sqrt(ro))) * mix(1.1, 0.10, ro);
        k = alb * (1.0 - mt) * (0.42 + 0.95 * dif * dark) * fall + mix(vec3(0.045), alb, mt) * rf * mix(1.25, 0.65, ro) * (0.55 + 0.75 * shine) * mix(1.0, dark, 0.6) + sp * shine * dark * mix(vec3(0.55), alb * 1.6, mt); }
    else if (kind > 14.5) {                                                      // your own picture
        vec4 t = texture(ownTex, fract(pp / (g * 14.0))); if (lift > 0.5) t.rgb = even(t.rgb); vec3 pic = t.rgb + b * 0.35 * (1.0 - t.a); vec3 m = normalize(vec3(n.xy + q / unit * 0.55, 1.0));
        k = pic * b * lit * fall * 0.98 + room(reflect(vec3(0.0, 0.0, -1.0), m), 0.3) * 0.05 * shine + spec * 0.25; }
    else {                                                                       // punched sheet: small holes
        vec2 row = vec2(0.5 * mod(floor(pp.y / (g * 0.9)), 2.0), 0.0); float r = length(fract(pp / (g * 0.9) + row) - 0.5); float hole = smoothstep(0.285, 0.25, r); if (din < g * 0.5) hole = 0.0;
        float w = q.x / unit * 1.2; k = b * (0.6 + 0.5 * exp(-w * w * 1.4) * shine) * lit * 0.95; k += spec * 0.2; k *= 1.0 - 0.94 * hole; }

    if (band > 0.5) {                                                            // patterns that take no light of their own still curve with the rim
        if (kind < 2.5 || (kind > 3.5 && kind < 4.5) || (kind > 7.5 && kind < 9.5) || kind > 13.5) k *= 0.45 + 1.0 * max(0.0, dot(normalize(vec3(bp.xy, 0.9)), normalize(vec3(L, 0.9))));
        k *= (1.0 + bp.z) * (1.0 - 0.45 * smoothstep(0.90, 1.0, d / band)); cover *= smoothstep(band + 0.6, band - 0.6, d); }
    if (ink > 0.5) k = mix(inkc, max(k, b * 0.5), smoothstep(0.12, 0.5, a));                    // a soft glow round the drawing stays light, it is not a surface
    if (rim > 0.5) {                                                             // the rim stands up and throws a shadow on the face
        vec2 o = p + L * rim * 0.75; if (turn != 0.0) o = rot(-turn) * (o - c) + c; vec4 fo = texture(fieldTex, clamp(o / size, 0.0, 1.0)); float od = fo.a > 0.5 ? fo.r * reach : 0.0;
        k *= 1.0 - 0.62 * smoothstep(rim * 1.25, rim * 0.55, od) - 0.25 * smoothstep(rim * 1.3, 0.0, din);
    } else if (sunk > 0.5 && edge > 0.5) {
        vec2 o = p + L * edge * 1.3; vec4 fo = texture(fieldTex, clamp(o / size, 0.0, 1.0)); float od = fo.a > 0.5 ? fo.r * reach : 0.0; k *= 1.0 - 0.6 * smoothstep(edge * 1.6, 0.0, od); }

    if (stitch > 0.5) {                                                          // stitches: a groove, and leaning threads
        float S = max(1.4, unit * 0.007 + 0.6), x = abs(din - stitch); vec2 tg = vec2(-e.y, e.x); float along = dot(q, tg) / (S * 6.0); float m = fract(along) - 0.5;
        k *= 1.0 - 0.45 * smoothstep(S * 1.9, S * 0.5, x); float yy = (din - stitch) / S; float body = smoothstep(1.0, 0.72, length(vec2(m * 2.9 + yy * 0.18, yy * 0.95)));
        vec3 th = threadCol.rgb * (0.75 + 0.6 * max(0.0, 1.0 - abs(yy + 0.25))) * (0.85 + 0.15 * sin(m * 40.0 + yy * 4.0)); k = mix(k, th, body); if (over > 0.5) { cover = max(cover, body * a); if (inRim < 0.01) k = th; } }

    if (hollow > 0.5 || over > 0.5) cover = a * inRim;
    if (inRim > 0.0) {                                                           // the rim itself
        float t = clamp(d / rim, 0.0, 1.0); vec3 pf = profile(t, e, q, rim); vec2 tn = pf.xy; float ex = pf.z; vec3 base = rimCol.rgb;
        vec3 m = normalize(vec3(tn + q / unit * vec2(0.18, 0.32), 0.85)); vec3 rk = metal(base, m, 0.07) * (1.0 + ex);
        rk *= 1.0 - 0.35 * smoothstep(0.93, 1.0, t); k = mix(k, rk, hollow > 0.5 || over > 0.5 ? 1.0 : inRim); }

    vec2 ps = p; vec4 s = screws(ps); if (s.a > 0.0) { float body = clamp(s.a, 0.0, 1.0); vec3 kk = k * (1.0 - body) + s.rgb; if (band > 0.5 || over > 0.5) { float c1 = max(cover, body * a); k = (k * cover * (1.0 - body) + s.rgb * a) / max(c1, 0.001); cover = c1; } else k = kk; }
    k = clamp(k, 0.0, 1.0);
    float out_a = cover + sh * (1.0 - cover);
    fragColor = vec4(k * cover, out_a) * qt_Opacity;
}
