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
// A lit road tunnel: rings of lamps, tiled walls and a shining road.
void main() {
    vec2 p = look(); vec3 d = normalize(vec3(p.x, -p.y, 0.95)), o = vec3(0.0, 1.5, 0.0); d.x += bend * 0.08; float dim = 1.0, far = 0.0; vec3 add = vec3(0.0);
    if (d.y < 0.0) { float t = -o.y / d.y; vec3 g = o + d * t; if (abs(g.x) < 6.6) { float z = g.z + way; float n = noise(vec2(g.x * 3.0, z * 0.5));
        add += vec3(0.9) * smoothstep(0.09 + t * 0.002, 0.03, abs(abs(g.x) - 1.75)) * step(0.4, fract(z / 8.0)) * exp(-t * 0.02) * 0.9; add += colB.rgb * smoothstep(0.10 + t * 0.002, 0.02, abs(abs(g.x) - 5.6)) * exp(-t * 0.015);
        add += vec3(0.02); d.y = -d.y; d.x += (n - 0.5) * 0.06; dim = 0.42; o = vec3(g.x, 0.01, g.z); far = t; } }
    vec2 a = d.xy / 7.0, b = (o.xy - vec2(0.0, 0.6)) / 7.0; float A = dot(a, a), B = dot(a, b), C = dot(b, b) - 1.0; float t = (-B + sqrt(max(0.0, B * B - A * C))) / max(A, 1e-5);
    vec3 q = o + d * t; float z = q.z + way, T = t + far, an = atan(q.x, q.y - 0.6); float px = T * 0.0016 + 0.004;
    vec3 wall = mix(colA.rgb, vec3(0.5), 0.15) * 0.16; vec2 tile = vec2(an * 7.0 / 1.4, z / 2.8); vec2 f = abs(fract(tile) - 0.5); wall *= 0.82 + 0.25 * hash(floor(tile)); wall *= 1.0 - 0.6 * smoothstep(0.455 - px, 0.485, max(f.x, f.y)) * exp(-T * 0.02);
    float ring = abs(fract(z / 14.0) - 0.5) * 14.0; float rib = smoothstep(0.55 + px, 0.35, ring); vec3 lamp = colB.rgb;
    float strip = min(abs(an - 0.62), abs(an + 0.62)); float on = step(0.22, fract(z / 7.0)); vec3 l2 = colC.rgb;
    float near = exp(-ring * 0.55); wall += wall * lamp * near * 9.0; wall += wall * l2 * exp(-strip * 5.0) * 5.0;
    vec3 c = wall; c = mix(c, c * 0.35, rib); c += lamp * (smoothstep(0.16 + px, 0.05, ring) * 2.6 + near * 0.05); c += l2 * smoothstep(0.045 + px * 0.2, 0.012, strip) * on * 3.0;
    float side = abs(abs(an) - 1.62); c += lamp * smoothstep(0.03 + px * 0.2, 0.006, side) * 1.6 + lamp * exp(-side * 14.0) * 0.07;
    float fog = exp(-T * 0.0125); c = c * fog + (lamp * 0.55 + l2 * 0.25) * (1.0 - fog) * 0.75; c = c * dim + add * fog;
    c += (lamp * 0.8 + 0.2) * 0.22 * exp(-dot(p, p) * 26.0);
    for (int i = 0; i < 8; ++i) { float fi = float(i); bool ah = i > 3; float zz = 5.0 + mod(fi * 41.0 - (ah ? way * 0.35 - time * 4.0 : way * 1.0 + time * 24.0), 190.0); vec2 k = vec2(ah ? 3.5 : -3.6, 0.85) / zz * 0.95; float gp = 0.62 / zz * 0.95; float fd = smoothstep(195.0, 120.0, zz) * smoothstep(5.0, 10.0, zz);
        for (int j = 0; j < 2; ++j) { float dl = length(p - k - vec2(j == 0 ? gp : -gp, 0.0)); vec3 lc = ah ? vec3(1.0, 0.1, 0.05) : vec3(1.0, 0.95, 0.85); c += lc * fd * (smoothstep(0.16 / zz + 0.001, 0.0, dl) * 2.0 + exp(-dl * (18.0 + zz * 1.5)) * 0.35); } }
    fragColor = vec4(finish(c, p), 1.0) * qt_Opacity;
}
