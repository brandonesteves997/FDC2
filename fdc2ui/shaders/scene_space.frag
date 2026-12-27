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
// Deep space: a ringed planet, a nebula and layers of stars drifting by.
vec3 stars(vec2 p, float k, float sp) { float z = fract(k + way * sp); vec2 q = p * mix(26.0, 2.2, z) + k * 57.0; vec2 i = floor(q), f = fract(q) - 0.5; float h = hash(i); vec2 o = (vec2(hash(i + 3.1), hash(i + 8.7)) - 0.5) * 0.7; float d = length(f - o);
    return step(0.72, h) * (vec3(0.85, 0.9, 1.0) + (h - 0.86) * vec3(1.6, 0.0, -1.6)) * (smoothstep(0.045, 0.0, d) * 1.4 + exp(-d * 26.0) * 0.4) * smoothstep(0.0, 0.25, z) * smoothstep(1.0, 0.8, z); }
void main() {
    vec2 p = look(); p += vec2(bend * 0.06, 0.0); vec2 q = p * 1.5 + vec2(time * 0.004, 0.0); float w = fbm(q + 2.0 * vec2(fbm(q * 1.3 + 4.0), fbm(q * 1.3 + 9.0)) + time * 0.006);
    float v = fbm(q * 2.4 + w * 2.2 + 13.0); vec3 c = colA.rgb * 0.035; c += colA.rgb * pow(w, 2.2) * 1.3; c += colB.rgb * pow(max(0.0, v * 1.25 - 0.28), 2.4) * 2.0; c += colC.rgb * pow(max(0.0, w * v * 2.7 - 0.72), 3.0) * 2.2; c *= 0.45 + 0.75 * fbm(q * 5.0 + 3.0);
    c += step(0.9965, hash(floor(p * 420.0))) * 0.55; for (int i = 0; i < 5; ++i) c += stars(p, float(i) * 0.2, 0.0016);
    vec2 o = p - vec2(0.33, -0.17); float R = 0.185, r = length(o); vec3 L = normalize(vec3(-0.72, -0.42, 0.42));
    vec2 rq = mat2(0.94, 0.34, -0.34, 0.94) * o; rq.y *= 4.6; float rr = length(rq); float band = smoothstep(0.245, 0.25, rr) * smoothstep(0.43, 0.42, rr) * (0.35 + 0.65 * noise(vec2(rr * 95.0, 1.0))) * (1.0 - 0.85 * smoothstep(0.006, 0.0, abs(rr - 0.355))); vec3 rc = mix(colC.rgb, vec3(1.0, 0.9, 0.78), 0.55);
    float shade = 1.0 - 0.9 * smoothstep(0.012, -0.012, abs(o.x * L.y - o.y * L.x) / length(L.xy) - R * 0.97) * smoothstep(0.0, 0.05, -dot(o, L.xy)) * step(R, r); vec3 rings = rc * band * shade;
    if (rq.y < 0.0 || r > R) c = c * (1.0 - band * 0.75) + rings;
    if (r < R + 0.004) { float zc = sqrt(max(0.0, R * R - r * r)); vec3 n = vec3(o, zc) / R; vec2 t = mat2(0.94, 0.34, -0.34, 0.94) * n.xy; float b = fbm(vec2(t.x * 1.2 + time * 0.008, t.y * 7.0 + 1.6 * fbm(vec2(t.x * 3.0 + time * 0.01, t.y * 5.0)))); float df = max(0.0, dot(n, L)); vec3 s = mix(colB.rgb * 0.75, mix(colC.rgb, vec3(1.0, 0.92, 0.8), 0.6), smoothstep(0.25, 0.72, b)) * (pow(df, 0.8) * 1.25 + 0.012);
        s += (colC.rgb * 0.7 + 0.3) * pow(1.0 - n.z, 3.2) * smoothstep(-0.12, 0.6, dot(n, L)) * 1.1; c = mix(c, s, smoothstep(R + 0.0015, R - 0.0015, r)); if (rq.y > 0.0) c = c * (1.0 - band * 0.85 * step(0.0, 1.0)) + rings; }
    c += colC.rgb * 0.16 * exp(-max(0.0, r - R) * 26.0) * smoothstep(-0.1, 0.12, dot(o, L.xy)); c += vec3(1.0, 0.92, 0.8) * 0.035 / (length(p - vec2(-0.62, -0.38)) + 0.03);
    fragColor = vec4(finish(c, p), 1.0) * qt_Opacity;
}
