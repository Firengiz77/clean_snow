"""VISUAL_STEP 8: qarlı gecə və səhər göyünün HDRI-si. Yüklənmir, burada hesablanır, ona görə lisenziya tələb etmir.
sky_night.exr, sky_dawn.exr: səhnəni işıqlandıran panorama (xətti, yarımdəqiq). sky_*_view.png: görünən göy.
sky_air.png: üfüqün rəngi (üst sətir gecə, alt sətir səhər), dumanın rəngi buradandır (VISUAL_STEP 9).
Panorama: ortası oyunun -z oxu, sağı +x, yuxarısı +y.
blender -b -P tools/blender/step8.py"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy
from kit import TEXTURES

# MoonShadow.toMoon ilə eynidir: işıq göydəki ayın olduğu yerdən gəlir.
MOON = np.array((0.55, 1.0, -0.5))
MOON /= np.linalg.norm(MOON)
SUN_AZIMUTH = np.radians(-28)  # küçənin uzaq ucunun solunda dan yeri


def directions(w, h):
    a = ((np.arange(w) + 0.5) / w - 0.5) * 2 * np.pi
    e = (0.5 - (np.arange(h) + 0.5) / h) * np.pi
    a, e = np.meshgrid(a, e)
    return np.stack([np.sin(a) * np.cos(e), np.sin(e), -np.cos(a) * np.cos(e)], -1), a, e


def value_noise(p, seed):
    """Üçölçülü hamar küy: panoramanın kənarlarında tikiş qalmır."""
    table = np.random.default_rng(seed).random((32, 32, 32))
    i = np.floor(p).astype(int)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0
    for x in (0, 1):
        for y in (0, 1):
            for z in (0, 1):
                k = np.where(x, f[..., 0], 1 - f[..., 0]) * np.where(y, f[..., 1], 1 - f[..., 1]) * np.where(z, f[..., 2], 1 - f[..., 2])
                out = out + k * table[(i[..., 0] + x) % 32, (i[..., 1] + y) % 32, (i[..., 2] + z) % 32]
    return out


def fbm(p, seed, octaves=6):
    total, weight = 0, 0
    for k in range(octaves):
        w = 0.52 ** k
        total, weight = total + w * value_noise(p * 2.03 ** k, seed + k), weight + w
    return total / weight


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blend(a, b, t):
    return np.asarray(a) * (1 - t[..., None]) + np.asarray(b) * t[..., None]


def clouds(d, e):
    """Bulud qatı yastıdır: üfüqə yaxın sıxlaşır və uzanır."""
    flat = d / (np.abs(d[..., 1:2]) + 0.22)
    p = np.stack([flat[..., 0], d[..., 1] * 0.6, flat[..., 2]], -1) * 1.5 + 9
    warp = fbm(p * 0.8 + 3, 50, 3)[..., None] - 0.5
    body = fbm(p + warp * 1.6, 7)
    return smooth(body, 0.40, 0.66), body


def night(w, h):
    d, a, e = directions(w, h)
    up = np.clip(e / (np.pi / 2), 0, 1)
    sky = blend((0.060, 0.080, 0.135), (0.011, 0.019, 0.050), smooth(up, 0, 0.75))
    to_moon = np.degrees(np.arccos(np.clip(d @ MOON, -1, 1)))
    cover, body = clouds(d, e)
    cover = cover * (1 - 0.8 * np.exp(-(to_moon / 9) ** 2))
    # Ulduzlar bulud arasından görünür.
    rng = np.random.default_rng(8)
    stars = np.zeros((h, w))
    n = 1500
    y = (0.5 - np.arcsin(rng.random(n)) / np.pi) * h
    stars[y.astype(int) % h, rng.integers(0, w, n)] = rng.random(n) ** 5 * 1.6 + 0.12
    sky = sky + (stars * (1 - cover) * smooth(up, 0.05, 0.3))[..., None] * np.array((0.8, 0.9, 1.0))
    # Qar buludu: şəhərin işığı alçaq hissəsini isidir, ay kənarlarını gümüşü edir.
    lit = np.exp(-to_moon / 26)
    cloud = blend((0.105, 0.098, 0.125), (0.034, 0.046, 0.082), smooth(up, 0.0, 0.5)) * (0.55 + 0.9 * body[..., None])
    cloud = cloud + (lit * (1 - 0.6 * smooth(body, 0.5, 0.75)))[..., None] * np.array((0.20, 0.25, 0.34))
    sky = blend(sky, cloud, cover * 0.92)
    # Üfüqdəki şəhər parıltısı.
    glow = np.exp(-np.clip(e, 0, None) / np.radians(7)) * (0.65 + 0.35 * np.cos(a - 0.5))
    sky = sky + glow[..., None] * np.array((0.075, 0.052, 0.040))
    sky = sky + (np.exp(-(to_moon / 4.5) ** 1.1) * 0.30 + np.exp(-to_moon / 16) * 0.05)[..., None] * np.array((0.75, 0.88, 1.0))
    disk = smooth(-to_moon, -1.4, -1.0)
    mare = 0.72 + 0.45 * fbm(d * 60, 90, 3)
    sky = blend(sky, np.array((13.0, 14.0, 15.0)) * mare[..., None], disk)
    return ground(sky, e, (0.036, 0.047, 0.078))


def dawn(w, h):
    d, a, e = directions(w, h)
    up = np.clip(e / (np.pi / 2), 0, 1)
    near = np.exp(-(np.abs((a - SUN_AZIMUTH + np.pi) % (2 * np.pi) - np.pi) / 1.15) ** 2)
    horizon = blend((0.46, 0.42, 0.54), (1.55, 0.74, 0.36), near)
    middle = blend((0.30, 0.37, 0.56), (0.74, 0.50, 0.54), near)
    sky = middle + (horizon - middle) * np.exp(-np.clip(e, 0, None) / np.radians(8))[..., None]
    sky = blend(sky, np.broadcast_to((0.13, 0.22, 0.42), sky.shape), smooth(up, 0.12, 0.85))
    cover, body = clouds(d, e)
    # Buludların altı dan yerindən çəhrayı işıqlanır.
    cloud = blend((0.33, 0.34, 0.45), (0.95, 0.52, 0.42), near * np.exp(-up * 2.2)) * (0.72 + 0.5 * body[..., None])
    sky = blend(sky, cloud, cover * 0.75)
    to_moon = np.degrees(np.arccos(np.clip(d @ MOON, -1, 1)))
    sky = sky + (smooth(-to_moon, -1.4, -1.0) * 0.55)[..., None] * np.array((0.9, 0.95, 1.0))
    return ground(sky, e, (0.22, 0.22, 0.28))


def ground(sky, e, snow):
    """Üfüqdən aşağı qardan qayıdan işıq."""
    return blend(sky, np.broadcast_to(snow, sky.shape), smooth(-e, 0.0, np.radians(9)))


def street(sky, a, e, wall, window):
    """Yalnız işıqlandıran panoramada: küçəni əhatə edən evlər və ağaclar üfüqü örtür.
    Bunsuz buz və maşınların yanı əks olunan üfüqdən ağarır."""
    rng = np.random.default_rng(3)
    n = 18
    tops, cut = np.radians(rng.uniform(9, 19, n)), ((a / (2 * np.pi) + 0.5) * n)
    k = np.clip(cut.astype(int), 0, n - 1)
    inside = np.abs(cut - k - 0.5) * 2
    top = tops[k] - np.radians(7) * smooth(inside, 0.55, 1.0)  # damın yamacı
    sky = blend(sky, np.broadcast_to(wall, sky.shape), (1 - smooth(e, top - 0.012, top + 0.012)) * smooth(e, -0.09, -0.02))
    for i in range(n):
        for shift in (0.32, 0.62):
            if rng.random() < 0.6:
                box = (np.abs(cut - i - shift) < 0.07) & (np.abs(e - np.radians(4.2)) < np.radians(1.5))
                sky[box] = window
    return sky


def write(name, pixels, exr):
    h, w = pixels.shape[:2]
    sc = bpy.context.scene
    im = bpy.data.images.new(name, w, h, float_buffer=True, is_data=True)
    im.pixels.foreach_set(np.concatenate([pixels[::-1], np.ones((h, w, 1))], -1).astype(np.float32).ravel())
    s = sc.render.image_settings
    s.file_format, s.color_mode = ("OPEN_EXR" if exr else "PNG"), "RGB"
    s.color_depth = "16" if exr else "8"
    if exr:
        s.exr_codec = "ZIP"
    else:
        s.compression = 100
    sc.view_settings.view_transform = "Raw"
    im.save_render(os.path.join(TEXTURES, name + (".exr" if exr else ".png")), scene=sc)
    print("GÖY", name, w, h, "orta", pixels.reshape(-1, 3).mean(axis=0).round(3))


def shown(x, exposure):
    """Ekranda görünən rəng: parlaq yer yumşaq doyur, sRGB."""
    # Doyma ümumi parlaqlığa görədir, kanalların nisbəti (rəng) qalır.
    x = np.clip(x, 0, None) * exposure
    top = x.max(axis=-1, keepdims=True)
    x = np.clip(x * (1 - np.exp(-top)) / np.maximum(top, 1e-6), 0, 1)
    return np.where(x < 0.0031308, x * 12.92, 1.055 * np.maximum(x, 1e-9) ** (1 / 2.4) - 0.055)


if __name__ == "__main__":
    os.makedirs(TEXTURES, exist_ok=True)
    rows = []
    for name, sky, exposure, wall, window in [("night", night, 1.35, (0.020, 0.023, 0.036), (1.0, 0.58, 0.24)),
                                              ("dawn", dawn, 1.7, (0.11, 0.11, 0.14), (0.9, 0.62, 0.36))]:
        _, a, e = directions(1024, 512)
        write("sky_" + name, street(sky(1024, 512), a, e, wall, window), True)
        view = sky(2048, 1024)
        write(f"sky_{name}_view", shown(view, exposure), False)
        # Üfüqün üstündəki 0-5 dərəcə, azimut üzrə 64 hissə.
        _, _, e = directions(2048, 1024)
        band = view[(e[:, 0] > 0) & (e[:, 0] < np.radians(5))].mean(axis=0).reshape(64, 32, 3).mean(axis=1)
        k = np.exp(-0.5 * (np.arange(-6, 7) / 2.5) ** 2)
        band = sum(np.roll(band, s, 0) * v for s, v in zip(range(-6, 7), k / k.sum()))
        rows.append(shown(band, exposure))
    write("sky_air", np.stack(rows), False)
