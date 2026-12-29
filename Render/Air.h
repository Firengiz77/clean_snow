#pragma once
#include <metal_stdlib>
#include <RealityKit/RealityKit.h>

// VISUAL_STEP 9: uzaqlıqla artan duman. Ground, Model və Sky şeyderləri eyni hesabı işlədir, ayrıca keçid (post-process) yoxdur.

struct Air {
    float3 color;
    /// 0 aydın, 1 tam duman.
    float amount;
};

/// Oyun sahəsinin yarımölçüləri (StreetLayout.bounds) və fənərlərin yeri (StreetScene.lampRows).
constant float2 playHalf = float2(6, 12);
constant float3 lampHead = float3(5.15, 3.8, 0);
constant float4 lampRows = float4(-10.5, -3.5, 3.5, 10.5);

static inline float3 eyePosition(realitykit::surface_parameters params) {
    metal::float4x4 view = params.uniforms().world_to_view();
    float3 t = view[3].xyz;
    return -float3(metal::dot(view[0].xyz, t), metal::dot(view[1].xyz, t), metal::dot(view[2].xyz, t));
}

/// Üfüqün göydən gələn rəngi, baxılan tərəfə görə (NightSky.swift yazır).
static inline float3 horizon(metal::texture2d<half> sky, float3 d) {
    constexpr metal::sampler ring(metal::s_address::repeat, metal::t_address::clamp_to_edge, metal::filter::linear);
    return float3(sky.sample(ring, float2(metal::atan2(d.x, -d.z) / (2 * M_PI_F) + 0.5, 0.5)).rgb);
}

/// Baxış xəttinin fənərlərə nə qədər yaxın keçdiyi: işıq dumanda yayılır.
static inline float lampGlow(float3 eye, float3 d, float reach) {
    float sum = 0;
    for (int i = 0; i < 4; i++) {
        float3 to = float3(lampHead.xy, lampRows[i]) - eye;
        float3 off = to - d * metal::clamp(metal::dot(to, d), 0.0, reach);
        float q = metal::dot(off, off);
        sum += 0.6 * metal::exp(-q * 2.2) + 0.4 * metal::exp(-q * 0.35);
    }
    return metal::min(sum, 1.0);
}

/// Yuxarıdan baxanda duman qatı nazik görünür.
static inline float airLayer(float3 eye) { return 1 / (1 + metal::max(eye.y - 3, 0.0) * 0.14); }

constant float3 lampWarm = float3(0.95, 0.60, 0.30);

static inline Air airBetween(metal::texture2d<half> sky, float3 eye, float3 p) {
    float outside = metal::length(metal::max(metal::abs(p.xz) - playHalf, 0.0));
    // Oyun sahəsindəki hər şey olduğu kimi qalır.
    if (outside <= 0) return { float3(0), 0 };
    float reach = metal::distance(eye, p);
    float3 d = (p - eye) / reach;
    float layer = airLayer(eye);
    float haze = 0.72 * (1 - metal::exp(-reach * 0.048)) * metal::smoothstep(0.0, 8.0, outside) * layer;
    float glow = lampGlow(eye, d, reach) * metal::smoothstep(0.0, 1.5, outside) * layer;
    float amount = haze + glow * 0.22 * (1 - haze);
    return { metal::mix(horizon(sky, d), lampWarm, glow * 0.22 / metal::max(amount, 1e-3) * (1 - haze)), amount };
}

/// Səthin öz işığını azaldıb yerinə dumanın rəngini qoyur. `glow` səthin öz işığıdır.
static inline void breathe(realitykit::surface_parameters params, Air air, float3 glow = float3(0)) {
    if (air.amount <= 0) return;
    half clear = half(1 - air.amount);
    auto s = params.surface();
    s.set_base_color(s.base_color() * clear);
    s.set_specular(s.specular() * clear);
    s.set_metallic(s.metallic() * clear);
    s.set_clearcoat(s.clearcoat() * clear);
    s.set_emissive_color(half3(glow * (1 - air.amount) + air.color * air.amount));
}
