#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float curvature;
    float scanlineIntensity;
    float glowIntensity;
    float flickerIntensity;
    float time;
    float resolutionY;
};

layout(binding = 1) uniform sampler2D source;

vec2 applyBarrelDistortion(vec2 uv, float amount) {
    vec2 centered = uv * 2.0 - 1.0;
    float r2 = dot(centered, centered);
    float k = clamp(amount, 0.0, 1.0) * 0.24;
    vec2 warped = centered * (1.0 + k * r2);
    // Keep corners inside viewport by gently scaling back
    warped /= (1.0 + k * 0.65);
    return warped * 0.5 + 0.5;
}

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

void main() {
    float curv = clamp(curvature, 0.0, 1.0);
    float scan = clamp(scanlineIntensity, 0.0, 1.0);
    float glow = clamp(glowIntensity, 0.0, 1.0);
    float flick = clamp(flickerIntensity, 0.0, 1.0);
    float resY = (resolutionY > 16.0) ? resolutionY : 720.0;

    vec2 uv = applyBarrelDistortion(qt_TexCoord0, curv);

    // Smooth CRT rounded glass bezel cutout outside curved [0, 1] screen
    vec2 edgeDist = min(uv, 1.0 - uv);
    float insideMask = smoothstep(-0.004, 0.004, min(edgeDist.x, edgeDist.y));
    if (insideMask <= 0.001) {
        fragColor = vec4(0.0, 0.0, 0.0, qt_Opacity);
        return;
    }

    vec2 clampedUv = clamp(uv, 0.001, 0.999);

    // Crisp core sample with ultra-subtle radial chromatic aberration (keeps Markdown text sharp)
    vec2 fromCenter = clampedUv - 0.5;
    vec2 chromaOffset = fromCenter * (0.0012 * curv);
    vec4 centerSample = texture(source, clampedUv);
    float rCh = texture(source, clamp(clampedUv + chromaOffset, 0.001, 0.999)).r;
    float bCh = texture(source, clamp(clampedUv - chromaOffset, 0.001, 0.999)).b;
    vec3 color = vec3(mix(centerSample.r, rCh, 0.55),
                      centerSample.g,
                      mix(centerSample.b, bCh, 0.55));

    // Multi-tap warm phosphor bloom / glow
    if (glow > 0.001) {
        vec2 texel = vec2(1.0 / (resY * 1.6), 1.0 / resY);
        vec3 bloom = vec3(0.0);
        bloom += texture(source, clamp(clampedUv + texel * vec2( 2.0,  0.0), 0.001, 0.999)).rgb;
        bloom += texture(source, clamp(clampedUv + texel * vec2(-2.0,  0.0), 0.001, 0.999)).rgb;
        bloom += texture(source, clamp(clampedUv + texel * vec2( 0.0,  2.0), 0.001, 0.999)).rgb;
        bloom += texture(source, clamp(clampedUv + texel * vec2( 0.0, -2.0), 0.001, 0.999)).rgb;
        bloom += texture(source, clamp(clampedUv + texel * vec2( 3.5,  3.5), 0.001, 0.999)).rgb * 0.65;
        bloom += texture(source, clamp(clampedUv + texel * vec2(-3.5,  3.5), 0.001, 0.999)).rgb * 0.65;
        bloom += texture(source, clamp(clampedUv + texel * vec2( 3.5, -3.5), 0.001, 0.999)).rgb * 0.65;
        bloom += texture(source, clamp(clampedUv + texel * vec2(-3.5, -3.5), 0.001, 0.999)).rgb * 0.65;
        bloom /= 6.6;

        // Emphasize brighter phosphor strokes while leaving dark background clean
        float bloomLuma = dot(bloom, vec3(0.299, 0.587, 0.114));
        float halo = smoothstep(0.06, 0.65, bloomLuma);
        color += bloom * (glow * 0.52 * (0.45 + 0.55 * halo));
    }

    // Horizontal CRT scanlines (proportional to vertical resolution)
    float scanPhase = sin(clampedUv.y * resY * 3.14159265);
    float scanMask = 1.0 - scan * 0.34 * (0.5 - 0.5 * scanPhase);
    color *= scanMask;

    // Subtle RGB aperture grille (very light so small text stays crisp)
    float grillePhase = fract(clampedUv.x * resY * 0.55);
    vec3 grille = vec3(
        0.96 + 0.06 * smoothstep(0.0, 0.33, grillePhase) * (1.0 - smoothstep(0.33, 0.45, grillePhase)),
        0.96 + 0.06 * smoothstep(0.33, 0.66, grillePhase) * (1.0 - smoothstep(0.66, 0.78, grillePhase)),
        0.96 + 0.06 * smoothstep(0.66, 0.95, grillePhase)
    );
    color *= mix(vec3(1.0), grille, scan * 0.55);

    // Subtle CRT refresh flicker + faint phosphor grain
    float waveFlicker = 1.0
        + flick * 0.035 * sin(time * 57.0)
        + flick * 0.020 * sin(time * 17.3 + clampedUv.y * 6.0);
    float microNoise = (hash12(clampedUv * resY + fract(time * 7.13)) - 0.5) * (0.018 * flick);
    color = color * waveFlicker + microNoise;

    // Soft glass curvature vignette + faint studio glass sheen in upper-left
    float vignette = 1.0 - dot(fromCenter, fromCenter) * (0.42 + 0.35 * curv);
    color *= clamp(vignette, 0.45, 1.04);

    float glassSheen = exp(-dot(clampedUv - vec2(0.18, 0.14), clampedUv - vec2(0.18, 0.14)) * 9.0);
    color += vec3(0.025, 0.026, 0.028) * glassSheen * (0.4 + 0.6 * curv);

    color = clamp(color, 0.0, 1.0) * insideMask;
    float alpha = clamp(centerSample.a, 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(color * alpha, alpha);
}
