#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
using namespace metal;

constexpr sampler round_sky(s_address::repeat, t_address::clamp_to_edge, filter::linear);

/// VISUAL_STEP 8: göy günbəzi. Panoramanın ortası -z, sağı +x-dir. custom.x: 0 gecə, 1 səhər.
[[visible]]
void skySurface(realitykit::surface_parameters params) {
    auto maps = params.textures();
    float3 d = normalize(params.geometry().model_position());
    float2 uv = float2(atan2(d.x, -d.z) / (2 * M_PI_F) + 0.5, 0.5 - asin(clamp(d.y, -1.0, 1.0)) / M_PI_F);
    float dawn = params.uniforms().custom_parameter().x;
    half3 color = mix(maps.base_color().sample(round_sky, uv).rgb, maps.emissive_color().sample(round_sky, uv).rgb, half(dawn));
    params.surface().set_emissive_color(color);
}
