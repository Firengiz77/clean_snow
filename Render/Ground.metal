#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
using namespace metal;

// VISUAL_STEP 4: küçənin səthi. Qar, buz, asfalt və kürək izi bir şeyderdə qarışır, hər biri iri və incə iki ölçüdə.
// Teksturaların yeri GroundMaterial.swift-də təyin olunur; detal teksturalarında RG normal, B tondur.

constexpr sampler tiled(address::repeat, filter::linear, mip_filter::linear, max_anisotropy(4));
constexpr sampler gridded(address::clamp_to_edge, filter::linear);

/// Detal nümunəsi: xy səthin dünyanın (x, z) oxları boyunca maili, z ton.
static float3 detail(texture2d<half> map, float2 p, float size) {
    float3 t = float3(map.sample(tiled, p / size).rgb);
    float2 n = t.xy * 2 - 1;
    // Teksturanın v oxu -z tərəfə baxır.
    return float3(float2(n.x, -n.y) / sqrt(max(1 - dot(n, n), 0.1)), t.z);
}

/// Eyni naxışın `e` istiqamətinə döndərilmiş nümunəsi.
static float3 along(texture2d<half> map, float2 p, float2 e, float size) {
    float2 f = float2(-e.y, e.x);
    float3 t = detail(map, float2(dot(p, e), dot(p, f)), size);
    return float3(e * t.x + f * t.y, t.z);
}

/// Kürək cızıqları. İstiqamət hamar dəyişdiyi üçün UV fırladılmır (naxış burulardı),
/// sabit 8 istiqamətdən ən yaxın ikisi qarışdırılır.
static float3 scratches(texture2d<half> map, float2 p, float2 doubled) {
    float turn = atan2(doubled.y, doubled.x) / (2 * M_PI_F) * 8;
    float low = floor(turn), t = smoothstep(0.25, 0.75, turn - low);
    float a = low * M_PI_F / 8, b = (low + 1) * M_PI_F / 8;
    return mix(along(map, p, float2(cos(a), sin(a)), 1.0), along(map, p + 0.37, float2(cos(b), sin(b)), 1.0), t);
}

/// Mailliyi verilən səthin normalı, teksturanın öz fəzasında.
static void bend(realitykit::surface_parameters params, float2 slope) {
    float3 n = normalize(params.geometry().normal());
    float3 w = normalize(n + float3(slope.x, 0, slope.y));
    float3 t = normalize(params.geometry().tangent()), b = normalize(params.geometry().bitangent());
    params.surface().set_normal(normalize(float3(dot(w, t), dot(w, b), max(dot(w, n), 0.05))));
}

[[visible]]
void streetSurface(realitykit::surface_parameters params) {
    auto maps = params.textures();
    float2 uv = params.geometry().uv0();
    uv.y = 1 - uv.y;
    float2 p = params.geometry().world_position().xz;

    float4 state = float4(maps.custom().sample(gridded, uv));
    float thick = state.r * 0.25;
    float isIce = smoothstep(0.7, 0.95, state.g);
    float isHard = smoothstep(0.15, 0.45, state.g) * (1 - isIce);
    float2 trail = state.ba * 2 - 1;
    float swept = smoothstep(0.3, 0.8, length(trail));

    float3 fine = detail(maps.normal(), p, 0.8), coarse = detail(maps.normal(), p.yx + 3.7, 3.4);
    float3 stone = detail(maps.roughness(), p, 1.0), worn = detail(maps.roughness(), p + 0.4, 5.3);
    float3 cut = scratches(maps.metallic(), p, trail);
    float3 frozen = detail(maps.ambient_occlusion(), p, 1.5);

    // Qarın kənarı dənə-dənə bitir.
    float cover = smoothstep(0.008, 0.022, thick + (fine.z - 0.5) * 0.012);
    // Kürəyin keçdiyi yer və ona basılan nazik qar cızıqlanır.
    float cuts = swept * (1 - smoothstep(0.03, 0.08, thick));

    float2 fresh = fine.xy * 1.1 + coarse.yx * 1.0;
    float2 packed = fine.xy * 0.45 + coarse.yx * 0.5 + frozen.xy * 0.6;
    float2 snow = mix(mix(fresh, packed, isHard), frozen.xy * 0.7 + coarse.yx * 0.12, isIce);
    snow = mix(snow, fine.xy * 0.4 + cut.xy * 1.7, cuts);
    float2 road = stone.xy * 0.9 + worn.xy * 0.5 + cut.xy * 1.5 * cuts;
    bend(params, mix(road, snow, cover));

    half3 color = maps.base_color().sample(gridded, uv).rgb;
    params.surface().set_base_color(color * half(mix(0.92 + 0.16 * stone.z, 1.0, cover)));
    params.surface().set_roughness(0.85h);
    params.surface().set_metallic(0);
}

/// Küçədən kənardakı toxunulmamış qar.
[[visible]]
void yardSurface(realitykit::surface_parameters params) {
    auto maps = params.textures();
    float2 p = params.geometry().world_position().xz;
    float3 fine = detail(maps.normal(), p, 0.8), coarse = detail(maps.normal(), p.yx + 3.7, 3.4);
    bend(params, fine.xy * 1.1 + coarse.yx * 1.0);
    params.surface().set_base_color(half3(params.material_constants().base_color_tint()));
    params.surface().set_roughness(0.85h);
    params.surface().set_metallic(0);
}
