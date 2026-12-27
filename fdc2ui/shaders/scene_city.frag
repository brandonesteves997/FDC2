#version 440
// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float way;        // how far it has gone, m
    float time;       // s
    float pace;       // m/s
    float rain;       // 0..1
    float bend;       // -1..1, the way the road turns
    vec2 eye;         // where the horizon meets the middle (0..1 across, down)
    float zoom;
    float aspect;     // width / height
    vec4 colA;        // sky
    vec4 colB;        // glow
    vec4 colC;        // lights
};
const float PI = 3.14159265;
float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y); }
float fbm(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 5; ++i) { s += a * noise(p); p = p * 2.03 + 11.7; a *= 0.5; } return s; }
vec2 look() { return (qt_TexCoord0 - eye) * vec2(aspect, 1.0) / zoom; }        // x right, y down, 0 at the horizon
float rainAt(vec2 p) {     // streaks on the glass, blown outwards
    if (rain < 0.01) return 0.0;
    float r = length(p) + 0.05, a = atan(p.y, p.x), s = 0.0;
    for (int i = 0; i < 3; ++i) { float fi = float(i), n = 60.0 + fi * 34.0; float k = floor(a / (2.0 * PI) * n), h = hash(vec2(k, fi * 7.0 + 1.0));
        float across = abs(fract(a / (2.0 * PI) * n) - 0.5) * r * 6.28 / n; float t = fract(log(r) * 0.42 - time * (0.35 + pace * 0.02) * (0.6 + 0.6 * h) + h * 9.0);
        s += step(0.62, hash(vec2(k, fi + 3.0))) * smoothstep(0.0022 + 0.001 * fi, 0.0, across) * smoothstep(0.86, 0.97, t) * smoothstep(1.0, 0.985, t) * smoothstep(0.04, 0.35, r); }
    return s * rain; }
vec3 finish(vec3 c, vec2 p) { c += (colA.rgb * 0.4 + 0.6) * rainAt(p) * 0.5; float l = dot(c, vec3(0.3, 0.55, 0.15)); c = mix(vec3(l), c, 1.18); c = max(c, 0.0); c = c * (1.0 + c * 0.22) / (1.0 + c * 0.82); return pow(clamp(c * 1.12, 0.0, 1.0), vec3(1.06)); }
// A street between towers, flown along: every building is a real box, the wet road mirrors it.
vec3 sky(vec3 d) {
    float h = max(0.0, d.y); vec3 c = mix(colB.rgb * 1.15, colA.rgb * 0.55, smoothstep(0.0, 0.42, h)); c = mix(c, colA.rgb * 0.16, smoothstep(0.25, 0.9, h));
    float s = length(d.xy / d.z - vec2(0.05, 0.13)); c += (colB.rgb * 0.6 + vec3(0.5, 0.26, 0.1)) * (smoothstep(0.19, 0.182, s) * 1.0 + 0.30 * exp(-s * 5.0)); return c; }
void main() {
    vec2 p = look(); vec3 d = normalize(vec3(p.x, -p.y, 1.25)), o = vec3(0.0, 9.0, 0.0);
    d.x += bend * 0.05; float roll = bend * 0.10; d.xy = mat2(cos(roll), sin(roll), -sin(roll), cos(roll)) * d.xy;
    float dim = 1.0, far = 0.0; vec3 glow = vec3(0.0);
    if (d.y < -0.001) { float t = -o.y / d.y; vec3 g = o + d * t; if (g.z < 420.0 && abs(g.x) < 16.0) {
        float z = g.z + way; float rough = (fbm(vec2(g.x * 0.7, z * 0.12)) - 0.5); vec2 lane = vec2(abs(g.x) - 4.2, 0.0);
        glow += colC.rgb * 1.4 * smoothstep(0.16 + t * 0.002, 0.0, abs(lane.x)) * step(0.45, fract(z / 9.0)) * exp(-t * 0.010); glow += colC.rgb * 0.5 * smoothstep(0.30 + t * 0.002, 0.0, abs(abs(g.x) - 11.5)) * exp(-t * 0.012);
        d.y = -d.y; d.x += rough * 0.10; d.y += rough * 0.05; dim = 0.52 + 0.25 * rough; o = vec3(g.x, 0.02, g.z); far = t; } }
    d = normalize(d); vec3 c = sky(d); float T = 1e5, L = 15.0, base = floor((o.z + way) / L); bool hit = false; vec3 k = vec3(0.0);
    vec3 fogc = mix(colB.rgb, colA.rgb, 0.45) * 0.55;
    for (int i = 0; i < 30; ++i) {
        if (hit) continue;
        float id = base + float(i), z0 = id * L - way, z1 = z0 + L * 0.86; float sd = d.x < 0.0 ? -1.0 : 1.0;
        float r1 = hash(vec2(id, sd * 3.1 + 5.0)), r2 = hash(vec2(id + 7.7, sd * 2.3 + 9.0)); float w = 13.5 + r1 * r1 * 9.0, h = 26.0 + r2 * 62.0;
        float t = -1.0; vec2 uv; float face = 0.0; vec3 q;
        if (z0 > o.z) { float tz = (z0 - o.z) / d.z; q = o + d * tz; if (q.x * sd > w && q.y < h) { t = tz; uv = vec2(q.x, q.y); face = 1.0; } }
        if (t < 0.0) { float tx = (w * sd - o.x) / d.x; q = o + d * tx; if (tx > 0.0 && q.z > z0 && q.z < z1 && q.y < h) { t = tx; uv = vec2(q.z + way, q.y); } }
        if (t < 0.0) continue;
        hit = true; T = t + far; float px = max(0.0015 * T, 0.001);
        vec2 g = uv * (r1 > 0.6 ? vec2(1.05, 0.62) : r1 > 0.3 ? vec2(0.55, 0.78) : vec2(0.85, 0.85)), ci = floor(g), f = fract(g); float flo = hash(vec2(ci.y, id * 5.1 + sd)); float on = step(0.70 - 0.30 * step(0.86, flo), hash(ci + id * 3.3 + sd)) * step(0.10, flo); float hue = hash(ci * 1.7 + id);
        vec2 e = vec2(px * 0.9); float win = smoothstep(0.14 - e.x, 0.14 + e.x, f.x) * smoothstep(0.86 + e.x, 0.86 - e.x, f.x) * smoothstep(0.24 - e.y, 0.24 + e.y, f.y) * smoothstep(0.76 + e.y, 0.76 - e.y, f.y);
        win = mix(win, 0.36, smoothstep(90.0, 230.0, T)); on = mix(on, 0.36, smoothstep(170.0, 330.0, T));
        vec3 lit = hue < 0.5 ? vec3(1.0, 0.72, 0.42) : (hue < 0.78 ? colC.rgb : mix(colB.rgb, vec3(1.0), 0.25));
        k = colA.rgb * 0.022 + vec3(0.004) + colB.rgb * 0.045 * smoothstep(26.0, 0.0, q.y) + colC.rgb * 0.018 * face; k += lit * win * on * (0.35 + 1.5 * pow(hash(ci + 4.4), 2.0)); k += colA.rgb * 0.02 * win;
        float edge = face > 0.5 ? min(abs(q.x * sd - w), h - q.y) : min(min(q.z - z0, z1 - q.z), h - q.y);
        if (r2 > 0.55) k += (r1 > 0.5 ? colB.rgb : colC.rgb) * (smoothstep(0.22 + px * 2.0, 0.05, edge) * 1.7 + exp(-edge * 1.6) * 0.18);
        if (face < 0.5 && r1 > 0.42) { vec2 s = vec2((q.z - z0) / L, q.y - 7.0 - r2 * 16.0); vec3 sc = r2 > 0.5 ? colB.rgb : colC.rgb; float bx = max(abs(s.x - 0.4) - 0.05, abs(s.y) * 0.1 - 0.62); float glyph = step(0.42, hash(vec2(floor(s.y * 1.3), floor(s.x * 60.0) + id)));
            k += sc * (smoothstep(0.012, -0.004, bx) * (0.35 + 1.1 * glyph) + 0.35 * exp(-max(0.0, bx) * 26.0)) * (0.82 + 0.18 * sin(time * 9.0 * r1 + id)); }
        float fog = 1.0 - exp(-T * T * 0.000024 - T * 0.0012); k = mix(k, fogc + colB.rgb * 0.10, fog);
        k = mix(k, c, smoothstep(300.0, 430.0, T));
    }
    if (hit) c = k; else c = mix(c, c, 1.0);
    c = c * dim + glow;
    vec2 v = look(); if (far == 0.0 || true) for (int i = 0; i < 22; ++i) {                     // traffic, in lanes in the air and on the road
        float fi = float(i), r = hash(vec2(fi, 1.0)), s = hash(vec2(fi, 2.0)); bool ahead = r > 0.5; float z = 6.0 + mod(fi * 23.7 - (ahead ? way * 0.45 - time * 5.0 : way + time * 16.0), 330.0);
        float x = (ahead ? 1.0 : -1.0) * (3.0 + s * 7.0), y = -8.3 + floor(hash(vec2(fi, 5.0)) * 4.0) * 5.6; vec2 q = vec2(x - bend * z * 0.05, -y) / z * 1.25; float R = 0.010 + 0.55 / z;
        vec3 lc = ahead ? vec3(1.0, 0.10, 0.06) : vec3(1.0, 0.93, 0.8); float fade = smoothstep(336.0, 240.0, z) * smoothstep(6.0, 12.0, z); float gp = 0.75 / z * 1.25;
        for (int j = 0; j < 2; ++j) { vec2 dd = v - q - vec2(j == 0 ? gp : -gp, 0.0); float dl = length(dd); c += lc * fade * (smoothstep(0.34 / z + 0.0012, 0.0, dl) * 1.8 + 0.11 * exp(-dl / R * 3.2)); } }
    fragColor = vec4(finish(c, v), 1.0) * qt_Opacity;
}
