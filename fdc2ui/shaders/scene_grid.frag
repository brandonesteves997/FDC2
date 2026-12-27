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
// The eighties: a striped sun, wire mountains and a glowing grid to the horizon.
float ridge(float x) { return fbm(vec2(x * 1.6 + 3.0, 2.0)) * 0.30 * smoothstep(0.10, 0.75, abs(x)) + 0.012; }
void main() {
    vec2 p = look(); vec3 c; float y = -p.y;
    if (y > 0.0) {
        c = mix(colB.rgb * 0.75, colA.rgb * 0.45, smoothstep(0.0, 0.30, y)); c = mix(c, colA.rgb * 0.10, smoothstep(0.2, 0.62, y));
        vec2 g = vec2(p.x, y) * 90.0; float h = hash(floor(g)); c += step(0.988, h) * smoothstep(0.5, 0.0, length(fract(g) - 0.5)) * (0.5 + 0.5 * sin(time * 2.0 + h * 90.0)) * smoothstep(0.12, 0.4, y);
        vec2 s = vec2(p.x + bend * 0.12, y - 0.20); float r = length(s); vec3 sun = mix(colB.rgb * 1.25, vec3(1.0, 0.86, 0.36), smoothstep(-0.2, 0.2, s.y)); float k = (0.24 - y) / 0.24; float cut = k > 0.0 ? smoothstep(k * 0.62 - 0.05, k * 0.62, fract(y * 26.0 + time * 0.06)) : 1.0;
        c += colB.rgb * 0.5 * exp(-max(0.0, r - 0.2) * 7.0); c = mix(c, sun * 1.35, smoothstep(0.202, 0.198, r) * cut);
        float m = ridge(p.x + bend * 0.2); if (y < m) { c = colA.rgb * 0.05; vec2 w = vec2(p.x * 26.0, y * 34.0 - p.x * 10.0); vec2 w2 = vec2(p.x * 26.0, y * 34.0 + p.x * 10.0); float ln = min(abs(fract(w.y) - 0.5), abs(fract(w2.y) - 0.5)); c += colC.rgb * 0.38 * smoothstep(0.08, 0.0, ln) * (0.35 + y / m); } c += colC.rgb * smoothstep(0.004, 0.0, abs(y - m)) * 1.1 + colC.rgb * 0.18 * exp(-abs(y - m) * 60.0);
    } else {
        float z = 0.42 / max(p.y, 0.0012), x = p.x * z * 2.4 + bend * z * z * 0.012; float zz = z * 2.4 + way * 0.16; float px = z * 0.006; float fog = exp(-z * 0.055);
        float gx = abs(fract(x + 0.5) - 0.5), gz = abs(fract(zz) - 0.5); float ln = max(smoothstep(0.03 + px, 0.006, gx), smoothstep(0.03 + px * 2.6, 0.006, 0.5 - gz)); float gl = exp(-gx * 9.0) * 0.16 + exp(-(0.5 - gz) * 9.0) * 0.16;
        c = colA.rgb * 0.05 + colC.rgb * (ln * 1.25 + gl) * fog; c += colB.rgb * 0.75 * (1.0 - fog) * 0.8; float refl = exp(-pow(p.x * 5.5, 2.0)) * exp(-p.y * 5.0); c += colB.rgb * refl * 0.4;
    }
    fragColor = vec4(finish(c, p), 1.0) * qt_Opacity;
}
