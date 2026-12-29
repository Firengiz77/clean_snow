#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
#include "Air.h"
using namespace metal;

// VISUAL_STEP 7-dən sonra Blender modellərinin səthi. PBR dəyərləri materialdan gəlir (SurfaceLibrary.swift),
// üstünə ikinci UV-dəki hazır AO əlavə olunur. custom: x addım, y işığın gücü, z bitlər (1 normal, 2 metallic, 4 lak teksturası).

constexpr sampler tiled(address::repeat, filter::linear, mip_filter::linear, max_anisotropy(4));
// Kiçildilmiş səviyyələrdə qonşu hissələrin AO-su qarışır, ona görə ən kiçikləri işlənmir.
constexpr sampler baked(address::clamp_to_edge, filter::linear, mip_filter::linear, lod_clamp(0, 2));

[[visible]]
void modelSurface(realitykit::surface_parameters params) {
    auto maps = params.textures();
    auto fixed = params.material_constants();
    float4 setup = params.uniforms().custom_parameter();
    int has = int(setup.z);
    float2 uv = params.geometry().uv0(), uv1 = params.geometry().uv1();
    uv.y = 1 - uv.y;
    uv1.y = 1 - uv1.y;

    float ao = float(maps.ambient_occlusion().sample(baked, uv1).r);
    if (setup.y > 0) {
        // Pəncərə, lampa, pərdə: işığı özündəndir.
        params.surface().set_base_color(half3(fixed.base_color_tint()));
        float3 light = fixed.emissive_color() * setup.y * mix(0.45, 1.0, ao);
        params.surface().set_emissive_color(half3(light));
        params.surface().set_roughness(half(fixed.roughness_scale()));
        params.surface().set_metallic(0);
        params.surface().set_ambient_occlusion(half(ao));
        if (setup.x >= 9) breathe(params, airBetween(maps.custom(), eyePosition(params), params.geometry().world_position()), light);
        return;
    }
    float3 color = float3(maps.base_color().sample(tiled, uv).rgb) * fixed.base_color_tint();
    if (has & 1) params.surface().set_normal(normalize(float3(maps.normal().sample(tiled, uv).rgb) * 2 - 1));
    float metal = fixed.metallic_scale() * (has & 2 ? float(maps.metallic().sample(tiled, uv).r) : 1);

    // AO göydən gələn işığı azaldır; fənərin kölgəsi olmadığı üçün rəng də yarıya qədər tündləşir.
    params.surface().set_base_color(half3(color * mix(float3(0.38, 0.42, 0.50), float3(1), ao)));
    params.surface().set_ambient_occlusion(half(ao));
    params.surface().set_roughness(half(saturate(fixed.roughness_scale() * float(maps.roughness().sample(tiled, uv).r))));
    params.surface().set_metallic(half(metal));
    params.surface().set_specular(half(0.5 * mix(0.3, 1.0, ao)));
    params.surface().set_clearcoat(half(fixed.clearcoat_scale() * mix(0.2, 1.0, ao)));
    params.surface().set_clearcoat_roughness(half(fixed.clearcoat_roughness_scale() * (has & 4 ? float(maps.clearcoat_roughness().sample(tiled, uv).r) : 1)));
    if (setup.x >= 9) breathe(params, airBetween(maps.custom(), eyePosition(params), params.geometry().world_position()));
}
