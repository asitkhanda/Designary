#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The button's liquid body at rest, painted on the GPU in one pass: a body that is lighter at the top, with a handful of soft
// pools of the palette's colours drifting over it.
//
//   center, halfSize, radius: the liquid's rounded rectangle (it turns from a circle into the pill, so these animate).
//   opacity: how much of the liquid shows (it fades as the colour pours out into the glow).
//   bodyRadius: radius of the circle the body gradient is laid across; the gradient runs down its height.
//   body: four stops of the body gradient, as r, g, b at 0, 0.36, 0.72 and 1 down that height.
//   blobs: x, y, radius, r, g, b for each pool; its alpha falls linearly from full at its middle to nothing at its edge.
// The output is premultiplied.
[[ stitchable ]] half4 liquidOrb(float2 pos, float2 center, float2 halfSize, float radius, float opacity, float bodyRadius,
                                 device const float *body, int bodyCount,
                                 device const float *blobs, int blobCount) {
    // The rounded rectangle's signed distance, for a clean anti-aliased edge.
    float2 q = abs(pos - center) - halfSize + radius;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
    float inside = 1.0 - smoothstep(-0.6, 0.6, d);
    if (inside <= 0.001) return half4(0.0h);

    // The body is a circle, so only that much of the shape has it.
    float2 rel = pos - center;
    float circle = 1.0 - smoothstep(bodyRadius - 0.6, bodyRadius + 0.6, length(rel));
    float t = clamp((rel.y + bodyRadius) / (2.0 * bodyRadius), 0.0, 1.0);
    float3 c0 = float3(body[0], body[1], body[2]);
    float3 c1 = float3(body[3], body[4], body[5]);
    float3 c2 = float3(body[6], body[7], body[8]);
    float3 c3 = float3(body[9], body[10], body[11]);
    float3 col = t < 0.36 ? mix(c0, c1, t / 0.36) : (t < 0.72 ? mix(c1, c2, (t - 0.36) / 0.36) : mix(c2, c3, (t - 0.72) / 0.28));
    float4 acc = float4(col * circle, circle);

    for (int i = 0; i < blobCount / 6; i++) {
        float2 p = float2(blobs[i * 6 + 0], blobs[i * 6 + 1]);
        float r = blobs[i * 6 + 2];
        float3 bc = float3(blobs[i * 6 + 3], blobs[i * 6 + 4], blobs[i * 6 + 5]);
        float a = clamp(1.0 - length(pos - p) / max(r, 1.0), 0.0, 1.0);
        // Source-over, premultiplied.
        acc = float4(bc * a, a) + acc * (1.0 - a);
    }
    acc *= inside * opacity;
    return half4(acc);
}
