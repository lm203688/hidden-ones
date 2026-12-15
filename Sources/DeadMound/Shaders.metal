#include <metal_stdlib>
using namespace metal;

// Film grain: the whole series runs its UI through this so the instrument panel
// reads as photographed hardware instead of flat vectors.
[[ stitchable ]] half4 filmGrain(float2 position, half4 color, float time, float intensity) {
    float seed = dot(position + float2(time * 91.7, time * 57.3), float2(12.9898, 78.233));
    float noise = fract(sin(seed) * 43758.5453);
    half grain = half((noise - 0.5) * intensity);
    half3 rgb = clamp(color.rgb + grain, half3(0.0), half3(1.0));
    return half4(rgb, color.a);
}
