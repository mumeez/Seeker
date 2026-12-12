#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float roughness;
    float bevelWidth;
    float normalStrength;
    float tileScale;
    vec2 lightPos;
    vec4 goldColor;
};

layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D normalMap;

void main() {
    vec2 uv = qt_TexCoord0;

    float scale = (tileScale > 0.05) ? tileScale : 2.0;
    float nStr = (normalStrength > 0.01) ? normalStrength : 1.0;
    float rough = clamp((roughness > 0.001) ? roughness : 0.42, 0.08, 0.95);
    float bevel = clamp((bevelWidth > 0.001) ? bevelWidth : 0.045, 0.005, 0.22);
    vec2 keyLightXY = (length(lightPos) > 0.001) ? lightPos : vec2(0.32, 0.24);
    vec3 foilTint = (goldColor.a > 0.01) ? goldColor.rgb : vec3(0.898, 0.757, 0.408);

    vec2 tiledUv = fract(uv * scale);
    vec4 albedoSample = texture(source, tiledUv);
    vec3 albedo = albedoSample.rgb;

    // Decode tangent-space pebble normal map
    vec3 rawNormal = texture(normalMap, tiledUv).xyz * 2.0 - 1.0;
    vec3 pebbleN = normalize(vec3(rawNormal.xy * nStr, max(rawNormal.z, 0.15)));

    // 3D rounded heirloom cover bevel normal around outer yapp perimeter
    float dLeft = uv.x;
    float dRight = 1.0 - uv.x;
    float dTop = uv.y;
    float dBottom = 1.0 - uv.y;
    float dEdge = min(min(dLeft, dRight), min(dTop, dBottom));

    vec2 bevelTilt = vec2(0.0);
    bevelTilt.x -= (1.0 - smoothstep(0.0, bevel, dLeft));
    bevelTilt.x += (1.0 - smoothstep(0.0, bevel, dRight));
    bevelTilt.y -= (1.0 - smoothstep(0.0, bevel, dTop));
    bevelTilt.y += (1.0 - smoothstep(0.0, bevel, dBottom));

    vec3 N = normalize(pebbleN + vec3(bevelTilt * 0.72, 0.0));

    // Directional key light (warm overhead study lamp) + cool studio fill light
    vec3 V = normalize(vec3(0.5 - uv.x, 0.5 - uv.y, 1.35));
    vec3 Lkey = normalize(vec3(keyLightXY.x - uv.x, keyLightXY.y - uv.y, 0.85));
    vec3 Lfill = normalize(vec3(0.85 - uv.x, 0.80 - uv.y, 0.95));

    float ndlKey = max(dot(N, Lkey), 0.0);
    float ndlFill = max(dot(N, Lfill), 0.0);

    // Blinn-Phong leather specular sheen modulated by roughness
    vec3 Hkey = normalize(Lkey + V);
    float specExp = mix(72.0, 10.0, rough);
    float specStrength = mix(0.42, 0.08, rough);
    float specKey = pow(max(dot(N, Hkey), 0.0), specExp) * specStrength;

    // Grazing Fresnel rim sheen characteristic of aniline goatskin
    float fresnel = pow(1.0 - max(dot(N, V), 0.0), 3.2) * 0.18 * (1.0 - rough * 0.45);

    vec3 keyColor = vec3(1.03, 0.98, 0.91);
    vec3 fillColor = vec3(0.76, 0.83, 0.95);
    vec3 ambient = albedo * 0.34;
    vec3 diffuse = albedo * (keyColor * ndlKey * 0.74 + fillColor * ndlFill * 0.22);
    vec3 specular = keyColor * specKey + mix(albedo, vec3(1.0), 0.55) * fresnel;

    vec3 lit = ambient + diffuse + specular;

    // Raised beveled edge darkening + subtle yapp lip shadow
    float edgeDarken = mix(0.58, 1.0, smoothstep(0.0, bevel * 1.15, dEdge));
    lit *= edgeDarken;

    // Recessed gold-tooling perimeter double-fillet border glint inset inside bevel
    float outerFillet = 1.0 - smoothstep(0.0012, 0.0038, abs(dEdge - (bevel + 0.018)));
    float innerFillet = 1.0 - smoothstep(0.0008, 0.0026, abs(dEdge - (bevel + 0.027)));
    float toolingMask = clamp(outerFillet * 0.85 + innerFillet * 0.48, 0.0, 1.0);

    if (toolingMask > 0.001) {
        // Metallic gold foil catches the directional key light strongly
        float foilSpec = pow(max(dot(N, Hkey), 0.0), 28.0);
        vec3 foilLit = foilTint * (0.48 + 0.75 * ndlKey) + vec3(1.0, 0.94, 0.78) * (foilSpec * 0.85);
        lit = mix(lit, foilLit, toolingMask * 0.72);
    }

    float alpha = albedoSample.a * qt_Opacity;
    fragColor = vec4(clamp(lit, 0.0, 1.0) * alpha, alpha);
}
