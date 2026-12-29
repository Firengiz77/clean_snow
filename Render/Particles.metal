#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
using namespace metal;

// VISUAL_STEP 10: qar tozu, buz qırıntısı və yağan qar. Rəng və şəffaflıq təpə nöqtəsindən gəlir (ParticleCloud.swift).
// uv1: x forma (0 yumşaq toz, 1 dənə, 2 buz qırıntısı), y təsadüfi ədəd.

static float speck(float2 c) { return fract(sin(dot(c, float2(127.1, 311.7))) * 43758.5453); }

static float puff(float2 p) {
    float2 c = floor(p), f = p - c;
    f = f * f * (3 - 2 * f);
    return mix(mix(speck(c), speck(c + float2(1, 0)), f.x), mix(speck(c + float2(0, 1)), speck(c + 1), f.x), f.y);
}

[[visible]]
void particleSurface(realitykit::surface_parameters params) {
    float2 q = params.geometry().uv0() * 2 - 1, kind = params.geometry().uv1();
    float4 color = float4(params.geometry().color());
    float r = length(q), shape;
    if (kind.x < 0.5) {
        // Kənarı dağınıq bulud: mərkəzdən yumşaq azalır, içi bərabər deyil.
        float n = 0.65 * puff(q * 1.7 + kind.y * 37) + 0.35 * puff(q * 4.1 + kind.y * 91);
        shape = smoothstep(1.0, 0.0, r + (n - 0.5) * 0.55 * r) * (0.1 + 1.6 * n * n) * smoothstep(1.0, 0.8, r);
        // Yerə girən hissə kəskin kəsilmir.
        shape *= smoothstep(0.0, 0.14, params.geometry().world_position().y);
    } else if (kind.x < 1.5) {
        shape = smoothstep(1.0, 0.35, r);
    } else {
        // Bucaqlı qırıntı, bir üzü daha parlaq.
        float2 a = abs(q);
        shape = smoothstep(1.0, 0.85, max(a.x * 1.5 + a.y * 0.4, a.y * 1.05 + a.x * 0.25));
        color.rgb *= q.x + q.y * 0.6 > (kind.y - 0.5) * 0.6 ? 1.35 : 0.6;
    }
    params.surface().set_emissive_color(half3(color.rgb));
    params.surface().set_opacity(half(saturate(color.a * shape)));
}
