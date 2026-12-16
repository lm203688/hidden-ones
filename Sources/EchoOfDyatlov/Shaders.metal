#include <metal_stdlib>
using namespace metal;

[[ stitchable ]] half4 dyatlovGrain(float2 position, half4 color, float time, float intensity) {
    float seed = dot(position + float2(time * 83.1, time * 61.7), float2(12.9898, 78.233));
    float noise = fract(sin(seed) * 43758.5453);
    half grain = half((noise - 0.5) * intensity);
    half3 rgb = clamp(color.rgb + grain, half3(0.0), half3(1.0));
    return half4(rgb, color.a);
}

// Fine frost crystals creeping in from the edge of the frame: a slow diagonal
// high-frequency shimmer tinted ice blue, kept low enough for body text.
[[ stitchable ]] half4 frostVeil(float2 position, half4 color, float time, float strength) {
    float2 p = position * 0.045;
    float crystal = sin(p.x * 2.3 + p.y * 0.7 + time * 0.18)
                  * sin(p.y * 1.9 - p.x * 0.4 - time * 0.12);
    float sparkle = pow(max(crystal, 0.0), 7.0);
    half3 ice = half3(0.45, 0.68, 0.88) * half(sparkle * strength);
    half3 rgb = clamp(color.rgb + ice, half3(0.0), half3(1.0));
    return half4(rgb, color.a);
}