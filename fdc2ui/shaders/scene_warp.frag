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
// Faster than light: stars drawn out into streaks.
void main() {
    vec2 p = look(); p.x += bend * 0.05; float r = length(p) + 1e-4, a = atan(p.y, p.x); vec3 c = colA.rgb * (0.05 + 0.10 * fbm(vec2(a * 3.0, log(r) * 1.5 - way * 0.012))); float st = clamp(pace / 34.0, 0.05, 1.0);
    for (int i = 0; i < 6; ++i) { float fi = float(i), n = 70.0 + fi * 38.0; float s = a / (2.0 * PI) * n + fi * 0.37; float k = floor(s), h = hash(vec2(k, fi)); float w = abs(fract(s) - 0.5) * 2.0; float z = fract(h * 7.0 + way * (0.006 + 0.006 * h) + fi * 0.17); float rz = 0.012 + z * z * 1.25; float len = 0.02 + rz * (0.12 + 0.65 * st);
        float body = smoothstep(rz - len, rz, r) * smoothstep(rz + 0.012, rz, r); float thin = smoothstep(min(0.95, 0.10 + 0.007 / r * 1.0), 0.0, w); vec3 lc = h < 0.4 ? colC.rgb : (h < 0.7 ? colB.rgb : vec3(1.0)); c += lc * body * thin * step(0.68, hash(vec2(k, fi + 9.0))) * (0.6 + z * 3.0); }
    c += (colC.rgb * 0.7 + 0.3) * 0.05 / (r + 0.045); c += colB.rgb * 0.22 * exp(-r * 3.4) * (0.6 + 0.4 * noise(vec2(a * 8.0, time)));
    fragColor = vec4(finish(c, p), 1.0) * qt_Opacity;
}
