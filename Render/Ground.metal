#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
#include "Air.h"
using namespace metal;

// VISUAL_STEP 4 (normal) və 5 (rəng, roughness): küçənin səthi. Qar, buz, asfalt və kürək izi bir şeyderdə qarışır, hər biri iri və incə iki ölçüdə.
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

static float hash(float2 c) { return fract(sin(dot(c, float2(127.1, 311.7))) * 43758.5453); }

/// Hamar iri ləkələr (0...1): su yığılan çuxur, qırov, çirk.
static float cloud(float2 p) {
    float sum = 0;
    for (float weight = 0.65; weight > 0.3; weight -= 0.3, p = p * 2.7 + 5.1) {
        float2 c = floor(p), f = p - c;
        f = f * f * (3 - 2 * f);
        sum += weight * mix(mix(hash(c), hash(c + float2(1, 0)), f.x), mix(hash(c + float2(0, 1)), hash(c + 1), f.x), f.y);
    }
    return sum;
}

/// VISUAL_STEP 7: tərpənməyən əşyaların yerdəki kölgəsi (GroundShade.swift, xana 0,125 m).
static float baked(texture2d<half> map, float2 p) {
    return float(map.sample(gridded, p / (float2(map.get_width(), map.get_height()) * 0.125) + 0.5).r);
}

/// Qarın öz çuxurları: iki əks tərəf nöqtədən hündürdürsə, göy az görünür. Düz və qabarıq qar 1 qalır.
/// `rings` = 1 köhnə telefonlar üçündür: yarı nümunə, yalnız yaxın kölgə.
static float hollow(texture2d<half> state, float2 uv, float thick, int rings) {
    float shut = 0;
    for (int ring = 0; ring < rings; ring++) {
        float r = ring == 0 ? 0.13 : 0.38;
        for (int i = 0; i < 4; i++) {
            float a = (float(i) + 0.5 * float(ring)) * M_PI_F / 4;
            float2 d = float2(cos(a), sin(a)) * r / float2(12, 24);
            float2 side = float2(state.sample(gridded, uv + d).r, state.sample(gridded, uv - d).r);
            side = side * side * 0.8 - thick;
            // Çuxur tam, tək tərəfdəki divar isə zəif sayılır.
            shut += saturate((side.x + side.y) / r * 0.9) + 0.35 * saturate(max(side.x, side.y) / r);
        }
    }
    shut = saturate(shut / (rings == 1 ? 3.6 : 6));
    return 1 - 0.42 * shut * (2 - shut);
}

/// Kölgə mavidir, boz deyil: qar çirkli görünmür.
static float3 shaded(float3 color, float open) { return color * mix(float3(0.42, 0.47, 0.57), float3(1), open); }

/// Daş döşəmə: xy mailliyi, z daşın tonu, w daşın üstü (0 aralıqdır). Uzaqda xırda naxış titrəməsin deyə sönür.
static float4 cobbles(float2 p, float blur) {
    float2 q = p / float2(0.21, 0.145);
    q.x += 0.5 * fmod(abs(floor(q.y)), 2.0) + 0.06 * sin(q.y * 1.7);
    float2 c = floor(q), f = q - c - 0.5;
    f += (float2(hash(c + 5.3), hash(c + 9.1)) - 0.5) * 0.12;
    float2 d = abs(f) * 2;
    float edge = pow(pow(d.x, 5.0) + pow(d.y, 5.0), 0.2);
    float top = 1 - smoothstep(0.72, 0.98, edge), sharp = 1 - smoothstep(0.03, 0.11, blur);
    float2 lean = sign(f) * pow(d, 3.0) * smoothstep(0.3, 0.95, edge) * 1.1 + (float2(hash(c + 1.7), hash(c + 2.9)) - 0.5) * 0.25;
    return float4(lean * sharp, mix(0.5, hash(c), sharp), mix(0.72, top, sharp));
}

/// VISUAL_STEP 11: buzun içindəki kiçik kristallar. Hər biri yalnız öz bucağından baxanda parlayır, ona görə yeriyəndə sayrışır.
static float glint(float2 p, float3 toEye) {
    float2 q = p / 0.045, c = floor(q);
    float2 at = float2(hash(c + 3.1), hash(c + 7.7)) * 0.6 + 0.2;
    float2 lean = float2(hash(c + 17.3), hash(c + 41.9)) * 2 - 1;
    float facing = 0.5 + 0.5 * cos(dot(toEye.xz, lean) * 26 + hash(c) * 6.283);
    // Çoxu toz kimi xırda, tək-təki iridir; iriləri dörd şüalıdır.
    float big = hash(c + 63.7);
    float2 d = abs(q - c - at);
    float size = 0.04 + 0.12 * big * big * big;
    float core = smoothstep(size, size * 0.3, length(d));
    float ray = big > 0.75 ? exp(-min(d.x, d.y) / 0.03) * exp(-max(d.x, d.y) / 0.16) : 0;
    return step(0.35, hash(c + 29.5)) * max(core, ray) * smoothstep(0.88, 1.0, facing);
}

/// Triplanar: dik üzdə naxış yuxarıdan yox, yandan düşür, yoxsa aşağıya doğru zolaq kimi dartılır.
/// xyz səthin dünya oxları boyunca maili, w ton; ikisi də üzün `share` payı ilə vurulub (x və z tərəfə baxan hissə).
/// Törəmələr çağırandan gəlir, çünki bu yalnız dik piksellərdə işləyir.
static float4 sideways(texture2d<half> map, float3 at, float3 dx, float3 dy, float3 share, float size) {
    at /= size; dx /= size; dy /= size;
    float3 a = float3(map.sample(tiled, at.zy, gradient2d(dx.zy, dy.zy)).rgb);
    float3 b = float3(map.sample(tiled, at.xy, gradient2d(dx.xy, dy.xy)).rgb);
    float2 m = a.xy * 2 - 1, n = b.xy * 2 - 1;
    m /= sqrt(max(1 - dot(m, m), 0.1));
    n /= sqrt(max(1 - dot(n, n), 0.1));
    return float4(float3(0, -m.y, m.x) * share.x + float3(n.x, -n.y, 0) * share.z, a.z * share.x + b.z * share.z);
}

/// Mailliyi verilən səthin normalı, teksturanın öz fəzasında. `side` dik üzün triplanar mailliyidir.
static void bend(realitykit::surface_parameters params, float2 slope, float3 side = float3(0)) {
    float3 n = normalize(params.geometry().normal());
    float3 w = normalize(n + float3(slope.x, 0, slope.y) + side);
    float3 t = normalize(params.geometry().tangent()), b = normalize(params.geometry().bitangent());
    params.surface().set_normal(normalize(float3(dot(w, t), dot(w, b), max(dot(w, n), 0.05))));
}

[[visible]]
void streetSurface(realitykit::surface_parameters params) {
    auto maps = params.textures();
    float2 uv = params.geometry().uv0();
    uv.y = 1 - uv.y;
    float2 p = params.geometry().world_position().xz;

    float3 at = params.geometry().world_position(), dx = dfdx(at), dy = dfdy(at);
    float3 up = normalize(params.geometry().normal());
    // Bir xanalıq uçurumda nöqtələrin orta normalı həqiqi üzdən yastıdır, ona görə orada üçbucağın öz normalı götürülür.
    float3 facet = cross(dx, dy);
    facet *= (dot(facet, up) < 0 ? -1 : 1) / max(length(facet), 1e-9);
    up = normalize(mix(up, facet, smoothstep(0.55, 0.3, facet.y)));
    float3 share = pow(abs(up), 6);
    share /= share.x + share.y + share.z;
    // Düz qarda sıfırdır, orada heç nə dəyişmir. Yerə çatanda sönür ki, tiyənin altından ağ zolaq çıxmasın.
    float steep = smoothstep(0.04, 0.3, 1 - share.y) * smoothstep(0.03, 0.2, at.y);
    share = mix(float3(0, 1, 0), share, steep);

    // Tiyənin qabağındakı uçurum bir xana enindədir: ətəyi təmiz yerdən yox, yuxarıdakı qardan oxunur.
    float4 state = float4(maps.custom().sample(gridded, uv));
    if (steep > 0) {
        uv -= up.xz / max(length(up.xz), 1e-3) * (12.0 / 128) * steep / float2(12, 24);
        float4 above = float4(maps.custom().sample(gridded, uv));
        state = float4(max(state.r, above.r), mix(state.gba, above.gba, steep));
    }
    float thick = state.r * state.r * 0.8;
    float step = params.uniforms().custom_parameter().x;
    bool isLight = params.uniforms().custom_parameter().y > 0;
    bool isPBR = step >= 5;
    float2 trail = state.ba * 2 - 1;
    float swept = smoothstep(0.3, 0.8, length(trail));

    float3 fine = detail(maps.normal(), p, 0.8), coarse = detail(maps.normal(), p.yx + 3.7, 3.4);
    float3 side = 0;
    if (steep > 0) {
        float4 near = sideways(maps.normal(), at, dx, dy, share, 0.8);
        float4 far = isLight ? float4(0) : sideways(maps.normal(), at.zyx + 3.7, dx.zyx, dy.zyx, share.zyx, 3.4);
        side = near.xyz * 1.1 + far.zyx;
        fine = float3(fine.xy * share.y, fine.z * share.y + near.w);
        coarse.xy *= share.y;
    }
    float blot = isPBR ? cloud(p * 1.1) : 0.5;
    // Buzun və izin düz kənarı əyilir, düzbucaqlı kimi görünmür.
    float kind = state.g;
    if (isPBR) {
        float2 shift = float2(cloud(p * 2.3 + 11), cloud(p * 2.3 + 47)) - 0.5;
        kind = float(maps.custom().sample(gridded, uv + shift * 0.3 / float2(12, 24)).g) + (fine.z - 0.5) * 0.12;
    }
    float isIce = smoothstep(0.7, 0.95, kind);
    float isHard = smoothstep(0.15, 0.45, kind) * (1 - isIce);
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
    if (!isPBR) {
        bend(params, mix(road, snow, cover), side * cover);
        half3 color = maps.base_color().sample(gridded, uv).rgb;
        params.surface().set_base_color(color * half(mix(0.92 + 0.16 * stone.z, 1.0, cover)));
        params.surface().set_roughness(0.85h);
        params.surface().set_metallic(0);
        return;
    }

    float4 under = float4(maps.emissive_color().sample(gridded, uv));

    // Asfalt: hər yer nəmdir, çuxurlarda su yığılıb.
    float wet = smoothstep(0.42, 0.60, blot - (stone.z - 0.5) * 0.14);
    float3 roadColor = under.rgb * (0.55 + 0.95 * stone.z) * mix(1.15, 0.55, wet);
    float roadRough = mix(0.55 - 0.15 * stone.z, 0.10, wet);
    road *= mix(1.0, 0.16, wet);
    if (params.uniforms().custom_parameter().w > 0 && under.a < 0.5) {
        float4 cobble = cobbles(p, max(length(dx.xz), length(dy.xz)));
        road = cobble.xy + stone.xy * 0.35 + cut.xy * 0.4 * cuts;
        roadColor = mix(float3(0.012, 0.012, 0.014), float3(0.105, 0.098, 0.092) * (0.6 + 0.8 * cobble.z) * (0.7 + 0.6 * stone.z), cobble.w);
        roadRough = mix(0.8, mix(0.42, 0.14, wet), cobble.w);
    }
    // Donmuş gölməçə: tünd mavi buz, ağ çatlar.
    float rink = smoothstep(0.10, 0.22, under.b - under.r) * (1 - under.a);
    if (rink > 0) {
        float3 deepIce = mix(float3(0.035, 0.12, 0.17), float3(0.09, 0.25, 0.33), blot);
        deepIce = mix(deepIce, float3(0.60, 0.74, 0.82), saturate(frozen.z * 0.8));
        roadColor = mix(roadColor, deepIce, rink);
        roadRough = mix(roadRough, 0.06 + 0.3 * frozen.z, rink);
        road = mix(road, frozen.xy * 0.5 + cut.xy * 0.5 * cuts, rink);
    }
    // Kürək cızıqlarında nazik qar tozu qalır.
    float dust = cuts * smoothstep(0.62, 1.0, cut.z) * smoothstep(0.35, 0.7, cloud(p * 3.1 + 23)) * 0.5 * (1 - 0.8 * wet);

    // Təzə qar: mat, qalınlaşdıqca ağarır.
    float high = sqrt(saturate((thick - 0.1) / 0.6));
    float3 freshColor = mix(float3(0.36, 0.45, 0.62), float3(0.90, 0.93, 0.98), high);
    freshColor *= 0.80 + 0.24 * fine.z + 0.16 * (blot - 0.5);
    // Bərk qar: tapdanmış, çirkli, bir az parlaq.
    float grime = smoothstep(0.3, 0.7, cloud(p * 2.7 + 7));
    float3 hardColor = mix(float3(0.21, 0.235, 0.28), float3(0.125, 0.12, 0.125), grime * 0.7) * (0.8 + 0.4 * fine.z);
    float hardRough = mix(0.5, 0.32, grime);
    // Buz: tünd, şəffaf dərinlik, ağ çatlar, yer-yer qırov.
    float frost = smoothstep(0.5, 0.8, cloud(p * 1.9 + 31)) * 0.55;
    float3 iceColor = mix(float3(0.030, 0.105, 0.150), float3(0.07, 0.21, 0.28), blot);
    iceColor = mix(iceColor, float3(0.62, 0.76, 0.84), saturate(frozen.z * 0.85 + frost));
    float iceRough = 0.05 + 0.35 * frozen.z + 0.7 * frost;

    float3 snowColor = mix(mix(freshColor, hardColor, isHard), iceColor, isIce);
    float snowRough = mix(mix(0.96, hardRough, isHard), iceRough, isIce);
    snowColor *= mix(float3(1), float3(0.60, 1.0, 0.80), under.a);

    float white = max(cover, dust);
    bend(params, mix(road, snow, cover), side * cover);
    float3 color = saturate(mix(roadColor, mix(float3(0.5, 0.58, 0.7), snowColor, cover), white));
    float open = 1;
    if (step >= 7) {
        open = baked(maps.specular(), p) * hollow(maps.custom(), uv, thick, isLight ? 1 : 2);
        color = shaded(color, open);
        params.surface().set_ambient_occlusion(half(open));
    }
    float3 glow = 0;
    // Qar işığı içindən keçirir: aydan əks tərəfə baxan dik üz qaralmır, yuxarı baxan dənələr isə işıqlı qalır. Səhər göy özü işıq verir.
    if (step >= 8) glow = color * float3(0.10, 0.19, 0.42) * open * open * steep * cover * (1 - isIce) * clamp(0.85 + 1.1 * side.y, 0.25, 1.8) * (1 - 0.9 * params.uniforms().custom_parameter().z);
    if (step >= 11 && !isLight && isIce > 0) {
        float3 toEye = normalize(eyePosition(params) - params.geometry().world_position());
        glow += float3(2.6, 3.2, 3.6) * glint(p, toEye) * isIce * cover;
    }
    params.surface().set_emissive_color(half3(glow));
    params.surface().set_base_color(half3(color));
    params.surface().set_roughness(half(mix(roadRough, snowRough, white)));
    params.surface().set_specular(half(mix(0.6, mix(0.3, step >= 8 ? 0.55 : 1.0, isIce), white)));  // HDRI-də üfüq parlaqdır, buz ağarmasın
    params.surface().set_metallic(0);
}

/// Küçədən kənardakı toxunulmamış qar.
[[visible]]
void yardSurface(realitykit::surface_parameters params) {
    auto maps = params.textures();
    float2 p = params.geometry().world_position().xz;
    float3 fine = detail(maps.normal(), p, 0.8), coarse = detail(maps.normal(), p.yx + 3.7, 3.4);
    bend(params, fine.xy * 1.1 + coarse.yx * 1.0);
    float3 color = params.material_constants().base_color_tint();
    float step = params.uniforms().custom_parameter().x;
    bool isPBR = step >= 5;
    if (isPBR) color = float3(0.36, 0.45, 0.62) * (0.80 + 0.24 * fine.z + 0.16 * (cloud(p * 1.1) - 0.5));
    if (step >= 7) {
        float open = baked(maps.specular(), p);
        color = shaded(color, open);
        params.surface().set_ambient_occlusion(half(open));
    }
    params.surface().set_base_color(half3(color));
    params.surface().set_roughness(isPBR ? 0.96h : 0.85h);
    params.surface().set_metallic(0);
    if (step >= 9) breathe(params, airBetween(maps.custom(), eyePosition(params), params.geometry().world_position()));
}
