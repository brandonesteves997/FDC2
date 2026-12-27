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
// An open road at night: headlights on the tarmac, reflector posts, street lamps, trees and a big moon.
void main() {
    vec2 p = look(); float y = -p.y; vec3 c; float cz = bend * 0.35 + 0.35 * sin(way * 0.0042);
    float hill = 0.035 + 0.07 * fbm(vec2(p.x * 1.8 + way * 0.0004 + cz * 0.3, 2.0)); float tree = 0.012 + 0.04 * fbm(vec2(p.x * 9.0 + way * 0.0012 + cz, 7.0)) + 0.016 * noise(vec2(p.x * 70.0 + way * 0.004, 1.0));
    if (y > 0.0) {
        c = mix(colB.rgb * 0.52, colA.rgb * 0.30, smoothstep(0.0, 0.30, y)); c = mix(c, colA.rgb * 0.07, smoothstep(0.2, 0.7, y)); vec2 g = vec2(p.x, y) * 110.0; float h = hash(floor(g)); c += step(0.987, h) * smoothstep(0.5, 0.0, length(fract(g) - 0.5)) * 0.8 * smoothstep(0.1, 0.3, y);
        vec2 m = vec2(p.x - 0.36, y - 0.27); float r = length(m); c += (colC.rgb * 0.5 + 0.5) * (smoothstep(0.071, 0.068, r) * (0.75 + 0.35 * fbm(m * 26.0)) + 0.16 * exp(-r * 7.0)); float cl = fbm(vec2(p.x * 1.6 + time * 0.006, y * 7.0)); c = mix(c, colA.rgb * 0.22 + colB.rgb * 0.12, smoothstep(0.5, 0.85, cl) * 0.65 * smoothstep(0.02, 0.15, y));
        if (y < hill) c = mix(colA.rgb * 0.10, colB.rgb * 0.16, 0.4) * (0.6 + 0.6 * y / hill); if (y < tree) c = colA.rgb * 0.025;
    } else {
        float z = 1.15 / max(p.y, 0.0008), x = p.x * z - cz * z * z * 0.0016; float wz = z + way; float px = z * 0.0016 + 0.004; float beam = exp(-pow((abs(x - 0.2) / (1.6 + z * 0.13)), 2.0)) * exp(-z * 0.021) * smoothstep(1.5, 5.0, z); float n = mix(0.5, noise(vec2(x * 17.0 + 3.3 * noise(vec2(wz * 9.0, x)), wz * 13.0)), exp(-z * 0.16)) * 0.6 + 0.4 * noise(vec2(x * 1.3, wz * 0.35));
        vec3 tar = vec3(0.085, 0.088, 0.095) * (0.65 + 0.7 * n), grass = mix(vec3(0.03, 0.045, 0.025), colA.rgb * 0.08, 0.4) * (0.4 + 1.1 * fbm(vec2(x * 3.0, wz * 1.4))); float on = smoothstep(4.1 + px, 4.0, abs(x + 1.7)); c = mix(grass, tar, on); vec3 pt = vec3(0.0);
        pt += vec3(0.95, 0.95, 0.9) * smoothstep(0.09 + px, 0.05, abs(x + 1.7)) * step(0.5, fract(wz / 9.0)); pt += vec3(0.9) * smoothstep(0.08 + px, 0.04, abs(abs(x + 1.7) - 3.75)); c += pt * 0.28; c = c * (0.10 + beam * 7.5) + pt * beam * 0.9; c += colB.rgb * 0.20 * exp(-p.y * 26.0);
        float ly = fract(wz / 38.0) - 0.5; c += on * (colC.rgb * 0.7 + 0.3) * 0.10 * exp(-ly * ly * 60.0) * exp(-z * 0.012) * exp(-pow((x - 1.0) * 0.32, 2.0)); }
    for (int i = 0; i < 9; ++i) { float z = (float(i) + 1.0) * 38.0 - mod(way - 19.0, 38.0); if (z < 3.0) continue; float bx = cz * z * 0.0016; vec2 q = vec2(3.4 / z + bx, -5.6 / z); vec2 b = p - q; float l = length(b); float fd = smoothstep(340.0, 180.0, z); float pole = smoothstep(0.05 / z + 0.0008, 0.0, abs(p.x - (4.3 / z + bx))) * step(p.y, 1.15 / z) * step(-5.7 / z, p.y); c = mix(c, vec3(0.012), pole * 0.9); float arm = smoothstep(0.05 / z + 0.0008, 0.0, abs(p.y + 5.65 / z)) * step(3.3 / z + bx, p.x) * step(p.x, 4.35 / z + bx); c = mix(c, vec3(0.012), arm * 0.9);
        c += (colC.rgb * 0.75 + 0.25) * fd * (smoothstep(0.36 / z + 0.001, 0.0, l) * 2.0 + 0.4 * exp(-l * (5.0 + z * 0.35))); }
    for (int i = 0; i < 10; ++i) { float z = (float(i) + 1.0) * 19.0 - mod(way, 19.0); if (z < 2.0) continue; float bx = cz * z * 0.0016; for (int s = 0; s < 2; ++s) { vec2 b = p - vec2((s == 0 ? 2.75 : -6.1) / z + bx, 0.55 / z); float l = length(b * vec2(1.0, 0.55)); c += (s == 0 ? vec3(1.0, 0.95, 0.85) : vec3(1.0, 0.25, 0.1)) * smoothstep(0.06 / z + 0.0012, 0.0, l) * exp(-z * 0.013) * 1.6; } }
    { float z = 14.0 + mod(-way * 1.5 - time * 18.0, 420.0); float bx = cz * z * 0.0016; for (int j = 0; j < 2; ++j) { float l = length(p - vec2(-3.6 / z + bx + (j == 0 ? 0.6 : -0.6) / z, 0.6 / z)); c += vec3(1.0, 0.96, 0.88) * smoothstep(420.0, 300.0, z) * smoothstep(14.0, 22.0, z) * (smoothstep(0.18 / z + 0.001, 0.0, l) * 2.5 + 0.55 * exp(-l * (9.0 + z * 0.25))); } }
    fragColor = vec4(finish(c, p), 1.0) * qt_Opacity;
}
