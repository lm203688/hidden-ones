#include <metal_stdlib>
using namespace metal;

// Film grain: the whole series runs its UI through a 12 Hz photographed-glass pass.
[[ stitchable ]] half4 memoryGrain(float2 position, half4 color, float time, float intensity) {
    float seed = dot(position + float2(time * 91.7, time * 57.3), float2(12.9898, 78.233));
    float noise = fract(sin(seed) * 43758.5453);
    half grain = half((noise - 0.5) * intensity);
    half3 rgb = clamp(color.rgb + grain, half3(0.0), half3(1.0));
    return half4(rgb, color.a);
}

// Slow refraction: two crossing wave trains bend luminance like light through
// shallow water over dark blue paper. Kept subtle so text stays readable.
[[ stitchable ]] half4 memoryCaustic(float2 position, half4 color, float time, float strength) {
    float t = time * 0.35;
    float w1 = sin(position.x * 0.018 + t * 1.15 + sin(position.y * 0.011 + t) * 1.4);
    float w2 = sin(position.y * 0.023 - t * 0.82 + sin(position.x * 0.014 - t * 0.6) * 1.2);
    float ripple = (w1 * w1 + w2 * w2) * 0.5 - 0.5;
    half3 cool = half3(0.14, 0.34, 0.70) * half(ripple * strength);
    half3 rgb = clamp(color.rgb + cool, half3(0.0), half3(1.0));
    return half4(rgb, color.a);
}