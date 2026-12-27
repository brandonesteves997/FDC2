#version 440
// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
// How far every point of a card is from its edge, and which way the edge lies. Drawn once per shape, then read by material.frag.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float reach;      // px: how far in the distance is measured
    vec2 size;        // px of the card
    float ink;        // 1 = a drawing with see-through parts of its own: its edge is where it is half as strong as here
};
layout(binding = 1) uniform sampler2D maskTex;
float inside(vec2 p) { vec2 q = p / size; if (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) return 0.0; return texture(maskTex, q).a; }
void main() {
    vec2 p = qt_TexCoord0 * size;
    float a = inside(p);
    if (a < 0.004) { fragColor = vec4(0.0); return; }
    float cut = ink > 0.5 ? a * 0.5 : 0.5;
    float d = reach; vec2 away = vec2(0.0);
    for (int k = 0; k < 24; ++k) {
        float t = float(k) * 0.2617994;
        vec2 v = vec2(cos(t), sin(t));
        float lo = 0.0, hi = reach; bool hit = false;
        for (int i = 1; i <= 8; ++i) { float r = reach * float(i) / 8.0; if (!hit && inside(p + v * r) < cut) { hit = true; hi = r; lo = reach * float(i - 1) / 8.0; } }
        if (hit) {
            for (int j = 0; j < 5; ++j) { float m = (lo + hi) * 0.5; if (inside(p + v * m) < cut) hi = m; else lo = m; }
            float h = (lo + hi) * 0.5;
            d = min(d, h);
            away += v * pow(max(0.0, 1.0 - h / reach), 6.0) + v * 1e-4 / (h + 0.5);
        }
    }
    float l = length(away);
    vec2 n = l > 1e-6 ? away / l : vec2(0.0);
    fragColor = vec4(d / reach, n * 0.5 + 0.5, a);
}
