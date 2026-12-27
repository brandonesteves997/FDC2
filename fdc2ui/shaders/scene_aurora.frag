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
// Northern lights over mountains and still water.
float ridge(float x, float s) { return fbm(vec2(x * 2.2 + s, s * 1.7)); }
vec3 upper(vec2 p, float y) {
    vec3 c = mix(colA.rgb * 0.34, colA.rgb * 0.05, smoothstep(0.0, 0.6, y)); vec2 g = vec2(p.x, y) * 120.0; float h = hash(floor(g)); c += step(0.985, h) * smoothstep(0.5, 0.0, length(fract(g) - 0.5)) * (0.45 + 0.4 * sin(time * 1.6 + h * 99.0));
    for (int i = 0; i < 4; ++i) { float fi = float(i); float x = p.x * (1.0 + fi * 0.35) + fi * 1.7; float base = 0.13 + 0.07 * fi + 0.10 * (fbm(vec2(x * 1.3 + time * 0.03, fi * 4.0 + time * 0.012)) - 0.5) * 2.0; float ray = 0.35 + 0.95 * noise(vec2(x * 26.0 + time * 0.35, fi + time * 0.12)) * noise(vec2(x * 6.0 - time * 0.12, fi * 3.0)); float dy = y - base;
        float cur = dy > 0.0 ? exp(-dy * (6.5 + fi)) : exp(dy * 85.0); c += mix(colC.rgb, colB.rgb, smoothstep(0.02, 0.26, dy)) * cur * ray * (0.85 - fi * 0.13); }
    float m1 = ridge(p.x + way * 0.00002, 3.0) * 0.24, m2 = ridge(p.x * 1.5 + way * 0.00006, 8.0) * 0.15; vec3 snow = mix(colC.rgb, vec3(0.6), 0.4);
    if (y < m1) c = colA.rgb * 0.10 + snow * 0.10 * smoothstep(0.45, 0.75, fbm(vec2(p.x * 16.0, y * 34.0))) * smoothstep(0.05, m1, y); if (y < m2) c = colA.rgb * 0.045; return c; }
void main() {
    vec2 p = look(); float y = -p.y; vec3 c;
    if (y > 0.0) c = upper(p, y); else { float z = 0.1 / (p.y + 0.02); float rp = (noise(vec2(p.x * z * 8.0, z * 14.0 + way * 0.05 + time * 0.4)) - 0.5) * 0.05 * smoothstep(0.0, 0.2, p.y); c = upper(vec2(p.x + rp, 0.0), p.y * 0.92 + abs(rp) * 0.8) * 0.62 + colA.rgb * 0.02; c *= 1.0 - 0.45 * smoothstep(0.0, 0.5, p.y); }
    fragColor = vec4(finish(c, p), 1.0) * qt_Opacity;
}
