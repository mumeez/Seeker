#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float gutterSide;
    float gutterDepth;
    float grainAmount;
    float warmth;
    float turnProgress;
};

layout(binding = 1) uniform sampler2D source;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float paperGrain(vec2 uv) {
    vec2 p = uv * 340.0;
    vec2 ip = floor(p);
    vec2 fp = fract(p);
    fp = fp * fp * (3.0 - 2.0 * fp);
    float a = hash21(ip);
    float b = hash21(ip + vec2(1.0, 0.0));
    float c = hash21(ip + vec2(0.0, 1.0));
    float d = hash21(ip + vec2(1.0, 1.0));
    float tooth = mix(mix(a, b, fp.x), mix(c, d, fp.x), fp.y);
    float laid = 0.5 + 0.5 * sin(uv.y * 520.0);
    return (tooth - 0.5) * 0.85 + (laid - 0.5) * 0.15;
}

void main() {
    vec2 uv = qt_TexCoord0;
    float gDepth = clamp(gutterDepth, 0.0, 1.0);
    float grain = clamp(grainAmount, 0.0, 1.0);
    float warm = clamp(warmth, 0.0, 1.0);
    float turn = clamp(turnProgress, 0.0, 1.0);

    // Dynamic 3D page-turn curl distortion & lighting when turnProgress in (0, 1)
    vec2 sampleUv = uv;
    float curlShade = 1.0;
    float curlHighlight = 0.0;
    if (turn > 0.001 && turn < 0.999) {
        float foldX = 1.0 - turn;
        float distFromFold = uv.x - foldX;
        float curlRadius = 0.11;

        if (distFromFold > 0.0 && distFromFold < curlRadius) {
            float t = distFromFold / curlRadius;
            float angle = t * 3.14159265;
            // Subtle cylindrical foreshortening along the curling paper arch
            sampleUv.x = clamp(foldX + sin(angle) * curlRadius * 0.42, 0.001, 0.999);
            sampleUv.y = clamp(uv.y + (uv.y - 0.5) * 0.025 * sin(angle), 0.001, 0.999);
            curlHighlight = pow(sin(angle), 1.8) * 0.14;
            curlShade = 1.0 - 0.18 * (1.0 - sin(angle));
        } else if (distFromFold <= 0.0 && distFromFold > -0.18) {
            // Soft traveling shadow cast onto the underlying page ahead of the fold
            float shadowT = 1.0 + distFromFold / 0.18;
            curlShade = 1.0 - 0.34 * shadowT * shadowT * sin(turn * 3.14159265);
        } else if (distFromFold >= curlRadius) {
            // Turned-back underside shadow
            float under = smoothstep(curlRadius, curlRadius + 0.14, distFromFold);
            curlShade = mix(0.84, 0.72, under);
        }
    }

    vec4 tex = texture(source, sampleUv);
    vec3 color = tex.rgb;

    // Distance from spine gutter:
    // gutterSide < -0.5 -> left page (gutter at x = 1.0)
    // gutterSide >  0.5 -> right page (gutter at x = 0.0)
    // |gutterSide| <= 0.5 -> two-page spread (gutter at center x = 0.5)
    float dGutter;
    float pageLocalX;
    if (gutterSide < -0.5) {
        dGutter = 1.0 - uv.x;
        pageLocalX = uv.x;
    } else if (gutterSide > 0.5) {
        dGutter = uv.x;
        pageLocalX = 1.0 - uv.x;
    } else {
        dGutter = abs(uv.x - 0.5) * 2.0;
        pageLocalX = dGutter;
    }

    // Cylindrical open-book curvature: deep AO into the stitched spine, rising bright arch mid-page
    float spineAo = 1.0 - gDepth * (0.48 * exp(-dGutter * 12.0) + 0.17 * exp(-dGutter * 3.6));
    float pageArch = 1.0 + gDepth * 0.075 * exp(-pow((pageLocalX - 0.45) * 3.2, 2.0));
    float foreEdgeRoll = 1.0 - gDepth * 0.08 * smoothstep(0.82, 1.0, pageLocalX);
    float topBottomSoft = 1.0 - 0.04 * pow(abs(uv.y - 0.5) * 2.0, 3.0);

    float lighting = clamp(spineAo * pageArch * foreEdgeRoll * topBottomSoft * curlShade, 0.25, 1.15);
    color *= lighting;
    color += vec3(1.0, 0.97, 0.91) * curlHighlight;

    // E-ink / India cotton-rag paper micro-grain overlay
    if (grain > 0.001) {
        float g = paperGrain(uv);
        color += vec3(g * 0.075 * grain);
    }

    // Frontlight warmth tint (amber paper glow preserving dark ink legibility)
    if (warm > 0.001) {
        vec3 warmFilter = mix(vec3(1.0), vec3(1.04, 0.97, 0.85), warm);
        color *= warmFilter;
    }

    float alpha = tex.a * qt_Opacity;
    fragColor = vec4(clamp(color, 0.0, 1.0) * alpha, alpha);
}
