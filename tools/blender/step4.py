"""VISUAL_STEP 4: normal map-lər (_n). Hər birində iri və incə iki ölçü var, kənarları təkrarlananda tikiş görünmür.
VISUAL_STEP 5: eyni naxışlardan rəng (_c, materialın rənginə vurulur), roughness (_r) və metallic (_m) ləkələri.
blender -b -P tools/blender/step4.py"""
import os, struct, sys, zlib
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "Resources", "Textures")
rng = np.random.default_rng(4)


def noise(n, small, large, stretch=1.0, slope=0.0):
    """Dalğa uzunluğu small...large piksel olan dövri küy, orta 0, yayılma 1. stretch: u boyunca uzanma."""
    f = np.fft.fftfreq(n)
    fx, fy = np.meshgrid(f * stretch, f)
    k = np.hypot(fx, fy)
    band = ((k >= 1 / large) & (k <= 1 / small)) * np.where(k > 0, np.maximum(k, 1e-9) ** -slope, 0)
    h = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * band).real
    return (h - h.mean()) / h.std()


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(h):
    lo, hi = np.percentile(h, 0.5), np.percentile(h, 99.5)
    return np.clip((h - lo) / (hi - lo), 0, 1)


def save(name, pixels):
    """pixels: v yuxarı artan (h, w[, 3]) massiv, 0...1."""
    a = (np.clip(pixels[::-1], 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w = a.shape[:2]
    gray = a.ndim == 2
    raw = b"".join(b"\0" + a[y].tobytes() for y in range(h))
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, name + ".png"), "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 0 if gray else 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
    print("TEKSTURA", name, w, h, "orta", np.round(a.reshape(h * w, -1).mean(axis=0) / 255, 3))


def normals(h, size):
    """Hündürlük (m) -> normal; size bir təkrarın (u, v) ölçüsüdür, m."""
    n = h.shape[0]
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * n / (2 * size[0])
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * n / (2 * size[1])
    v = np.stack([-dx, -dy, np.ones_like(h)], -1)
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def normal_map(name, h, size):
    save(name + "_n", normals(h, size) * 0.5 + 0.5)


def detail_map(name, h, size, tone):
    """Yer şeyderi üçün: RG normal, B ton (rəng və kənar pürüzü)."""
    v = normals(h, size) * 0.5 + 0.5
    v[..., 2] = tone
    save(name, v)


def scatter(n, count, small, large, squash=0.75):
    """Səpilmiş yumru dənələr (0...1), kənardan o biri tərəfə keçir. Süzülmüş küydən fərqli olaraq qurdabənzər naxış vermir."""
    h = np.zeros((n, n))
    for x, y, r, k, t in zip(rng.random(count) * n, rng.random(count) * n, rng.uniform(small, large, count) , rng.uniform(squash, 1, count), rng.uniform(0, np.pi, count)):
        m = int(r) + 2
        yy, xx = np.mgrid[int(y) - m:int(y) + m + 1, int(x) - m:int(x) + m + 1]
        a, b = (xx - x) * np.cos(t) + (yy - y) * np.sin(t), (yy - y) * np.cos(t) - (xx - x) * np.sin(t)
        d = np.clip(1 - (a / r) ** 2 - (b / (r * k)) ** 2, 0, 1)
        patch = np.sqrt(d) * r / large
        ix = np.ix_(yy[:, 0] % n, xx[0] % n)
        h[ix] = np.maximum(h[ix], patch)
    return h


# ---------------------------------------------------------------- naxışlar (hündürlük metrlə)

def snow(n):
    # İri: yumşaq topalar; incə: dənələr və tək-tək iri qar parçaları.
    lumps, grain = noise(n, 90, 420, slope=1.5), scatter(n, 42000, 1.6, 4.5)
    crumbs = scatter(n, 420, 5, 12)
    return lumps * 0.0036 + grain * 0.0016 + crumbs * 0.0035 + noise(n, 3, 7) * 0.00012, unit(grain * 1.2 + lumps * 0.12 + crumbs * 0.5)


def asphalt(n):
    pebble = scatter(n, 11000, 3, 10)
    worn = noise(n, 160, 500, slope=1.2)
    crack = np.exp(-(noise(n, 150, 500, slope=1.2) / 0.012) ** 2)
    return pebble * 0.0036 + noise(n, 3, 6) * 0.0001 + worn * 0.002 - crack * 0.004, unit(pebble + worn * 0.06 - crack * 0.6)


def scratch(n):
    """Cızıqlar u boyuncadır."""
    wide, fine = noise(n, 24, 90, 30, 0.5), noise(n, 3, 9, 60)
    deep = smooth(noise(n, 5, 16, 24), 1.4, 2.3)
    return wide * 0.0014 + fine * 0.0003 - deep * 0.002, unit(wide * 0.6 + fine * 0.4 - deep * 1.5)


def ice(n):
    swell = noise(n, 130, 500, slope=1)
    a, b = noise(n, 110, 600, slope=1.4), noise(n, 60, 300, slope=1.4)
    crack = np.maximum(np.exp(-(a / 0.016) ** 2), 0.55 * np.exp(-(b / 0.013) ** 2) * (a > 0))
    bubbles = smooth(noise(n, 6, 14), 2.2, 3.0)
    return swell * 0.004 + noise(n, 14, 40) * 0.00012 - crack * 0.0012, np.clip(crack + bubbles * 0.6, 0, 1)


def brick(n):
    """4 kərpic x 8 sıra = 1.36 x 1.28 m, sıralar yarım kərpic sürüşür. Qaytarır: hündürlük, kərpicin öz tonu, örtük."""
    u, v = np.meshgrid((np.arange(n) + 0.5) / n * 4, (np.arange(n) + 0.5) / n * 8)
    row = np.floor(v).astype(int)
    u = u + (row % 2) * 0.5
    col = np.floor(u).astype(int) % 4
    wob = noise(n, 30, 90) * 0.0016
    ex, ey = (0.5 - np.abs(u % 1 - 0.5)) * 0.34 + wob, (0.5 - np.abs(v % 1 - 0.5)) * 0.16 + wob
    face = smooth(np.minimum(ex, ey), 0.004, 0.012)
    tone, tilt = rng.random((8, 4))[row, col], rng.normal(0, 1, (8, 4))[row, col]
    pits = smooth(noise(n, 8, 20), 1.1, 2.2)
    h = face * (0.010 + tilt * 0.0012) + face * (noise(n, 40, 140) * 0.0008 - pits * 0.002) + noise(n, 4, 9) * 0.0003
    return h, tone, face


def wood(n):
    """Lif u boyuncadır: iri illik halqalar, incə məsamələr."""
    u = np.arange(n) / n
    warp = noise(n, 100, 500, 4, 1) * 0.045
    v = np.arange(n)[:, None] / n + warp
    ring = np.abs(np.sin(2 * np.pi * v * 7 + 1.6 * np.sin(2 * np.pi * v * 2)))
    pore, crack = noise(n, 3, 9, 26), smooth(noise(n, 6, 22, 22), 2.0, 2.8)
    return ring ** 2 * 0.0014 + pore * 0.00022 - crack * 0.002, unit(ring * 0.9 + pore * 0.25 - crack * 1.5)


def metal(n):
    fine, dent = noise(n, 3, 8, 50), noise(n, 80, 260, slope=1)
    lone = smooth(noise(n, 3, 10, 14), 2.5, 3.2)
    return fine * 0.00003 + dent * 0.0006 - lone * 0.00022, fine, dent, lone


def fabric(n):
    """Trikotaj ilməkləri 3 mm, üstündə iri qırışlar."""
    u, v = np.meshgrid(np.arange(n) / n, np.arange(n) / n)
    k = 26
    column = np.abs(np.sin(np.pi * k * u))
    loop = 0.5 + 0.5 * np.sin(2 * np.pi * (k * v + 0.45 * np.abs(((u * k) % 1) * 2 - 1)))
    return (column ** 0.6) * (0.55 + 0.45 * loop) * 0.00055 + noise(n, 3, 7) * 0.00004 + noise(n, 90, 300, slope=1) * 0.0003, column * loop


def stone(n):
    trowel, sand = noise(n, 40, 240, 1.6, 1), noise(n, 4, 11)
    pits = smooth(noise(n, 14, 40), 1.6, 2.6)
    return trowel * 0.0022 + sand * 0.00025 - pits * 0.002, trowel, pits


def bark(n):
    ridge = 1 - np.abs(np.clip(noise(n, 26, 90, 5), -1.4, 1.4)) / 1.4
    return ridge * 0.006 + noise(n, 5, 14, 2) * 0.0005, ridge


def leaf(n):
    h = np.abs(noise(n, 12, 34)) * 0.004 + noise(n, 60, 160) * 0.003
    return h, unit(h)


def build_normals():
    h, tone = snow(1024)
    normal_map("snow", h[::1], (0.8, 0.8))
    detail_map("ground_snow", h, (0.8, 0.8), tone)
    detail_map("ground_asphalt", *(lambda r: (r[0], (1.0, 1.0), r[1]))(asphalt(1024)))
    detail_map("ground_scratch", *(lambda r: (r[0], (1.0, 1.0), r[1]))(scratch(1024)))
    detail_map("ground_ice", *(lambda r: (r[0], (1.5, 1.5), r[1]))(ice(1024)))
    maps = {"brick": brick(1024), "wood": wood(1024), "metal": metal(1024), "fabric": fabric(512), "stone": stone(1024), "bark": bark(512), "leaf": leaf(512)}
    sizes = {"brick": (1.36, 1.28), "wood": (1.0, 1.0), "metal": (0.6, 0.6), "fabric": (0.09, 0.09), "stone": (0.9, 0.9), "bark": (0.5, 0.5), "leaf": (0.4, 0.4)}
    for name, m in maps.items():
        normal_map(name, m[0], sizes[name])
    return maps


def half(x):
    """İki dəfə kiçildir: ləkəyə normal qədər dəqiqlik lazım deyil."""
    return (x[::2, ::2] + x[1::2, ::2] + x[::2, 1::2] + x[1::2, 1::2]) / 4


def mix(a, b, t):
    t = np.asarray(t)[..., None] if np.ndim(a) == 1 or np.ndim(b) == 1 or np.ndim(a) == 3 else t
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def stains(name, color, rough, metal=None):
    save(name + "_c", half(np.clip(color, 0, 1)))
    save(name + "_r", half(np.clip(rough, 0, 1)))
    if metal is not None:
        save(name + "_m", half(np.clip(metal, 0, 1)))


def rgb(gray, warm=0.0):
    """Boz çarpan; warm > 0 tünd yerləri qəhvəyiyə çəkir."""
    dark = 1 - gray
    return np.stack([gray, gray - dark * warm * 0.25, gray - dark * warm * 0.6], -1)


def build_stains(m):
    big = lambda n, a=150, b=700: smooth(noise(n, a, b, slope=1.2), -1.4, 1.4)
    n = 1024
    h, tone, face = m["brick"]
    soot, damp = big(n), smooth(noise(n, 120, 500, slope=1), 0.3, 1.2)
    body = 0.72 + tone * 0.3 + noise(n, 4, 12) * 0.03
    brick_c = rgb(body * (0.86 + 0.14 * soot), 0.3)
    stains("brick", mix(np.stack([np.full((n, n), v) for v in (0.92, 1.0, 1.0)], -1) * (0.62 + 0.1 * soot[..., None]), brick_c, face), 0.95 - 0.3 * damp * face)

    _, ring = m["wood"]
    age = big(n)
    stains("wood", rgb(0.62 + 0.3 * ring + 0.12 * (age - 0.5), 0.5), 0.95 - 0.28 * age - 0.1 * ring)

    # Boyanmış taxta: lif yalnız boyanın altından sezilir.
    chip = smooth(noise(n, 5, 22, 7), 2.3, 2.8)
    stains("painted", rgb(0.9 + 0.05 * ring + 0.08 * (age - 0.5) - 0.35 * chip, 0.4), 0.72 + 0.14 * age + 0.3 * chip)

    _, fine, dent, lone = m["metal"]
    dull = big(n)
    stains("metal", rgb(0.72 + 0.16 * dull + fine * 0.03 + lone * 0.1, 0.25), 0.55 + 0.33 * dull + fine * 0.05 - lone * 0.2)

    _, knit = m["fabric"]
    fuzz = big(512, 60, 300)
    stains("fabric", rgb(0.66 + 0.26 * unit(knit) + 0.1 * (fuzz - 0.5)), 0.9 + 0.1 * fuzz)

    _, trowel, pits = m["stone"]
    wet = big(n)
    stains("stone", rgb(0.86 + 0.1 * wet + trowel * 0.02 - pits * 0.12, 0.3), 0.97 - 0.3 * (1 - wet))

    _, ridge = m["bark"]
    stains("bark", rgb(0.5 + 0.5 * ridge, 0.2), 0.98 - 0.12 * ridge)
    _, tuft = m["leaf"]
    stains("leaf", rgb(0.55 + 0.45 * tuft), 0.95 - 0.2 * tuft)

    settle, grain = big(n), noise(n, 4, 12)
    snow_c = np.stack([0.93 + 0.04 * settle, 0.95 + 0.03 * settle, 0.98 + 0.02 * settle], -1) + grain[..., None] * 0.012
    stains("snow", snow_c, 0.92 + 0.08 * settle)

    # Boya: v = 0...1 yan üzdə hündürlükdür (0-1.6 m), aşağıda yol duzu və palçıq qalır.
    v = np.broadcast_to(((np.arange(n) + 0.5) / n)[:, None], (n, n))
    splash = smooth(0.34 + noise(n, 20, 200, slope=0.8) * 0.05 - v, 0.0, 0.26) + smooth(v, 0.985, 1.0)
    specks = scatter(n, 1500, 2, 5) * smooth(0.6 - v, 0, 0.5)
    film = big(n)
    dirt = np.clip(splash * 0.75 + specks * 0.45, 0, 1)
    stains("paint", rgb((0.88 + 0.12 * film) * (1 - 0.5 * dirt), 0.35), 0.42 + 0.14 * film + 0.6 * dirt)
    save("paint_coat_r", half(np.clip(0.04 + 0.1 * film + 0.9 * dirt, 0, 1)))

    # Hamar səthlər (şüşə, plastik, rezin): barmaq izi və duz ləkəsi.
    a, spots = big(n), smooth(noise(n, 14, 60, slope=0.6), 1.0, 2.2)
    stains("smooth", rgb(0.84 + 0.14 * a + 0.08 * spots), 0.5 + 0.3 * a + 0.3 * spots)

    # Kürəyin tiyəsi: aşağı kənarda (v = 0) boya sürtülüb, altından cızıqlı polad çıxır.
    worn = smooth(0.13 + noise(n, 30, 160, 5, 0.6) * 0.035 - v, 0, 0.05)
    cuts = smooth(noise(n, 3, 9, 26), 2.0, 2.6) + smooth(noise(n, 5, 14, 14), 2.35, 2.8) + smooth(noise(n, 3, 8, 0.05), 2.7, 3.2)
    bare = np.clip(worn + cuts * (0.45 + 0.55 * smooth(0.5 - v, 0, 0.4)), 0, 1)
    paint = np.stack([np.full((n, n), c) for c in (0.17, 0.37, 0.60)], -1) * (0.88 + 0.13 * big(n) + noise(n, 3, 8, 40) * 0.02)[..., None]
    steel = np.stack([np.full((n, n), c) for c in (0.74, 0.76, 0.79)], -1) * (0.88 + 0.07 * fine)[..., None]
    stains("blade", mix(paint, steel, bare), 0.5 + 0.2 * big(n) - 0.18 * bare + fine * 0.03, bare)


if __name__ == "__main__":
    build_stains(build_normals())
