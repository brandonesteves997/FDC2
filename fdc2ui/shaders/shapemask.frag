#version 440
// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D maskTex;   // the card shape (soft edge)
layout(binding = 3) uniform sampler2D vigTex;    // S3: gauge edge shading set to see-through
void main() {
    vec4 c = texture(source, qt_TexCoord0);
    float m = texture(maskTex, qt_TexCoord0).a * texture(vigTex, qt_TexCoord0).a;
    fragColor = c * m * qt_Opacity;
}
