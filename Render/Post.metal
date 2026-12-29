#include <metal_stdlib>
using namespace metal;

// VISUAL_STEP 11: bloom. Kadr hazır olandan sonra işləyir (PostEffects.swift).
// Parlaq yerlər 1/4 ölçüdə seçilir, 1/32-yə qədər enir, sonra yumşaq geri qalxıb kadrın üstünə gəlir.

struct PostSettings {
    /// Ekrandakı tapılmış əşyalar: xy yeri (0...1), z radius (hündürlüyün payı), w dərinlik (metr). z = 0 boş yer.
    float4 items[5];
    /// Dərinliyi metrə çevirmək üçün proyeksiyanın iki elementi.
    float2 depthScale;
    float aspect;
    float bloom;
};

constexpr sampler smooth(address::clamp_to_edge, filter::linear);
constexpr sampler exact(address::clamp_to_edge, filter::nearest);

/// Pikselin nə qədər işıq mənbəyi olduğu. Ağ qar heç vaxt tam ağ olmur, ona görə hədd ondan yuxarıdır; pəncərə isə rəngindən tanınır.
static float shine(float3 c) {
    float low = min3(c.r, c.g, c.b);
    float white = smoothstep(0.90, 0.99, low);
    float warm = smoothstep(0.55, 0.85, c.r) * smoothstep(0.22, 0.45, c.r - c.b);
    return max(white, warm);
}

static float itemShine(float3 c, float2 uv, float depth, constant PostSettings& s) {
    float vivid = smoothstep(0.12, 0.35, max3(c.r, c.g, c.b) - min3(c.r, c.g, c.b));
    float best = 0;
    for (int i = 0; i < 5; i++) {
        float4 item = s.items[i];
        if (item.z <= 0) continue;
        float2 d = (uv - item.xy) * float2(s.aspect, 1);
        // Qabağa keçən əl və kürək parlamasın.
        float same = 1 - smoothstep(0.35, 0.6, abs(depth - item.w));
        best = max(best, (1 - smoothstep(0.75, 1.0, length(d) / item.z)) * same);
    }
    return best * vivid;
}

kernel void bloomPick(texture2d<float> source [[texture(0)]], depth2d<float> depth [[texture(1)]], texture2d<float, access::write> out [[texture(2)]],
                      constant PostSettings& s [[buffer(0)]], uint2 id [[thread_position_in_grid]]) {
    if (id.x >= out.get_width() || id.y >= out.get_height()) return;
    float2 size = float2(out.get_width(), out.get_height()), uv = (float2(id) + 0.5) / size;
    float z = depth.sample(exact, uv);
    float meters = s.depthScale.y / max(z + s.depthScale.x, 1e-6);
    float3 sum = 0;
    float total = 0;
    for (int i = 0; i < 4; i++) {
        float2 p = uv + (float2(i & 1, i >> 1) - 0.5) * 0.5 / size;
        float3 c = saturate(source.sample(smooth, p).rgb);
        float3 lit = c * max(shine(c), 1.2 * itemShine(c, p, meters, s));
        // Tək parlaq piksel hərəkətdə sayrışmasın.
        float w = 1 / (1 + max3(lit.r, lit.g, lit.b));
        sum += lit * w;
        total += w;
    }
    out.write(float4(sum / total, 1), id);
}

static float3 soft(texture2d<float> t, float2 uv, float reach) {
    float2 d = reach / float2(t.get_width(), t.get_height());
    float3 c = t.sample(smooth, uv).rgb * 4;
    c += (t.sample(smooth, uv + d).rgb + t.sample(smooth, uv - d).rgb + t.sample(smooth, uv + float2(d.x, -d.y)).rgb + t.sample(smooth, uv - float2(d.x, -d.y)).rgb);
    c += 2 * (t.sample(smooth, uv + float2(d.x, 0)).rgb + t.sample(smooth, uv - float2(d.x, 0)).rgb + t.sample(smooth, uv + float2(0, d.y)).rgb + t.sample(smooth, uv - float2(0, d.y)).rgb);
    return c / 16;
}

kernel void bloomDown(texture2d<float> source [[texture(0)]], texture2d<float, access::write> out [[texture(1)]], uint2 id [[thread_position_in_grid]]) {
    if (id.x >= out.get_width() || id.y >= out.get_height()) return;
    out.write(float4(soft(source, (float2(id) + 0.5) / float2(out.get_width(), out.get_height()), 1.5), 1), id);
}

/// `wide` kiçik səviyyədir, `fine` isə eyni ölçülü kəskin səviyyə.
kernel void bloomUp(texture2d<float> wide [[texture(0)]], texture2d<float> fine [[texture(1)]], texture2d<float, access::write> out [[texture(2)]],
                    uint2 id [[thread_position_in_grid]]) {
    if (id.x >= out.get_width() || id.y >= out.get_height()) return;
    float2 uv = (float2(id) + 0.5) / float2(out.get_width(), out.get_height());
    out.write(float4(soft(wide, uv, 1.2) + soft(fine, uv, 1.0) * 0.6, 1), id);
}

struct Full { float4 position [[position]]; float2 uv; };

vertex Full postVertex(uint i [[vertex_id]]) {
    float2 p = float2((i << 1) & 2, i & 2);
    return { float4(p * 2 - 1, 0, 1), float2(p.x, 1 - p.y) };
}

fragment float4 postFragment(Full in [[stage_in]], texture2d<float> source [[texture(0)]], texture2d<float> bloom [[texture(1)]],
                             constant PostSettings& s [[buffer(0)]]) {
    float4 c = source.sample(exact, in.uv);
    float3 glow = soft(bloom, in.uv, 1.0) * s.bloom;
    // Ekran üsulu ilə toplanır: onsuz da parlaq yer yanıb ağarmır.
    c.rgb = c.rgb + glow * (1 - saturate(c.rgb));
    return c;
}
