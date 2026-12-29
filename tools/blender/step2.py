"""VISUAL_STEP 2: maşınlar, evlər, kürək, əllər, lampa.
blender -b -P tools/blender/step2.py -- [şəkil qovluğu]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

SHOTS = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else None


# ---------------------------------------------------------------- maşın

def smooth_profile(points, steps=3):
    """Catmull-Rom ilə yumşaldılmış yan profil."""
    out, n = [], len(points)
    for i in range(n):
        p0, p1, p2, p3 = (Vector(points[(i + k) % n]) for k in (-1, 0, 1, 2))
        if (p2 - p1).length < 0.12:
            out.append(p1)
            continue
        for s in range(steps):
            t = s / steps
            c = 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)
            out.append(p1.lerp(p2, t).lerp(c, 0.55))
    return out


def car(name, paint, cabin, belt, hood, deck, wheel=0.33):
    """Ümumi görkəmli maşın, 1.8 x 4.2 m. cabin = [(y, z) şüşənin alt/üst ön və arxa nöqtələri, dam hündürlüyü]."""
    W, L = 0.87, 2.06
    front, rear = 1.28, -1.27
    lower = [(L - 0.06, 0.24), (L, 0.38), (L, 0.52), (L - 0.05, hood - 0.12), (L - 0.22, hood - 0.03), (1.35, hood + 0.03),
             (cabin["f0"], belt), (0.0, belt + 0.015), (cabin["r0"], belt + 0.01), (min(-L + 0.25, cabin["r0"] - 0.03), deck), (-L + 0.05, deck - 0.08),
             (-L, deck - 0.25), (-L, 0.42), (-L + 0.05, 0.26), (-1.0, 0.2), (1.0, 0.2)]
    # Baqaj nöqtəsi şüşədən həmişə arxadadır, yoxsa universalın profili öz üstünə qatlanır.
    prof = smooth_profile(lower)
    rings = []
    for x, sy, dz, low in [(-W, 0.955, 0.13, 0.06), (-W + 0.012, 0.97, 0.075, 0.03), (-W + 0.05, 0.982, 0.03, 0.01), (-0.62, 0.995, 0.0, 0),
                           (0, 1.0, -0.012, 0), (0.62, 0.995, 0.0, 0), (W - 0.05, 0.982, 0.03, 0.01), (W - 0.012, 0.97, 0.075, 0.03), (W, 0.955, 0.13, 0.06)]:
        rings.append([Vector((x, p.x * sy, p.y - dz * max(0, min(1, (p.y - 0.45) / 0.35)) + low * (p.y < 0.4))) for p in prof])
    body = loft(rings, paint)
    for y in (front, rear):
        for s in (-1, 1):
            boolean(body, tube([(s * 0.62, y, wheel), (s * 1.1, y, wheel)], wheel + 0.055, "plastic", 28))
    parts = [body]

    # Salon: aşağıdan yuxarı daralan şüşə, üstündə rəngli dam və dirəklər.
    c, top = cabin, cabin["top"]

    def ring(z, t, grow=0.0):
        yf = c["f0"] + (c["f1"] - c["f0"]) * t + grow
        yr = c["r0"] + (c["r1"] - c["r0"]) * t - grow
        w = 0.80 - 0.17 * t + grow
        pts = []
        for sx, y, k in [(1, yf, 1), (1, yr, -1), (-1, yr, -1), (-1, yf, 1)]:
            r = 0.13
            corner = [(w - r * 0.45, y), (w - 0.03, y - k * r * 0.5), (w, y - k * r * 1.3)]
            corner = corner if (sx > 0) == (k > 0) else corner[::-1]
            pts += [Vector((sx * a, b, z)) for a, b in corner]
        mid_f, mid_r = Vector((0, yf + 0.05, z)), Vector((0, yr - 0.03, z))
        return pts[:6] + [mid_r] + pts[6:] + [mid_f]
    roof_z = top - 0.055
    glass = loft([ring(belt - 0.06, -0.08), ring(belt + 0.12, 0.25), ring(roof_z, 1.0)], "glass")
    roof = loft([ring(roof_z - 0.012, 0.985, 0.012), ring(roof_z + 0.02, 1.02, 0.008), ring(top - 0.012, 1.08, -0.05), ring(top, 1.12, -0.2)], paint)
    parts += [glass, roof]
    low, high = ring(belt - 0.03, -0.04, 0.008), ring(roof_z, 1.0, 0.008)
    for k in (1, 4, 8, 11):
        parts.append(tube([low[k], high[k]], [0.042, 0.034], paint, 8))
    for s in (-1, 1):
        for y0 in c["posts"]:
            t0 = 0.02
            a, b = Vector((s * 0.803, y0, belt - 0.02)), Vector((s * 0.637, y0 - 0.02, roof_z))
            parts.append(tube([a, b], [0.034, 0.03], "plastic", 6))
        # Qapı tikişləri, qulplar, alt qapaq.
        for y0 in c["seams"]:
            parts.append(box((0.012, 0.012, belt - 0.42), (s * (W - 0.002), y0, (belt + 0.33) / 2), "plastic"))
        for y0 in c["handles"]:
            parts.append(box((0.03, 0.17, 0.028), (s * (W + 0.004), y0, belt - 0.15), "steel", 0.01))
        parts.append(box((0.05, 1.75, 0.09), (s * (W - 0.025), 0, 0.26), "plastic", 0.02))
        # Güzgü
        parts.append(tube([(s * 0.78, c["f0"] - 0.25, belt + 0.03), (s * 0.88, c["f0"] - 0.24, belt + 0.08)], 0.018, "plastic", 6))
        parts.append(box((0.07, 0.09, 0.12), (s * 0.905, c["f0"] - 0.24, belt + 0.1), paint, 0.03, segments=3))
        # Faralar
        parts.append(box((0.36, 0.12, 0.13), (s * 0.60, L - 0.09, hood - 0.2), "headlight", 0.04, Matrix.Rotation(-s * 0.16, 4, "Z"), 3))
        parts.append(box((0.30, 0.1, 0.15), (s * 0.64, -L + 0.065, deck - 0.22), "taillight", 0.035, Matrix.Rotation(s * 0.14, 4, "Z"), 3))
        parts.append(box((0.16, 0.05, 0.07), (s * 0.62, L - 0.005, 0.39), "plastic", 0.02))
    # Bamper, barmaqlıq, nömrə yeri (yazısız)
    parts.append(box((0.72, 0.06, 0.13), (0, L - 0.012, hood - 0.21), "plastic", 0.02))
    for k in range(3):
        parts.append(box((0.68, 0.02, 0.012), (0, L + 0.018, hood - 0.25 + k * 0.04), "steel"))
    parts.append(box((1.45, 0.1, 0.1), (0, L - 0.035, 0.33), "plastic", 0.035))
    parts.append(box((1.45, 0.1, 0.12), (0, -L + 0.035, 0.36), "plastic", 0.035))
    parts.append(box((0.46, 0.015, 0.11), (0, L + 0.02, 0.43), "plate", 0.005))
    parts.append(box((0.46, 0.015, 0.11), (0, -L - 0.008, 0.52), "plate", 0.005))
    parts.append(tube([(-0.5, -L + 0.12, 0.23), (-0.5, -L - 0.01, 0.23)], 0.028, "steel", 10))
    # Kapot tikişi və şüşə silənlər
    for s in (-1, 1):
        parts.append(tube([(s * 0.66, L - 0.25, hood - 0.02), (s * 0.68, 1.3, hood + 0.028), (s * 0.69, c["f0"] + 0.03, belt + 0.002)], 0.006, "plastic", 4))
        parts.append(tube([(s * 0.1 + 0.15, c["f0"] + 0.03, belt + 0.03), (s * 0.1 - 0.28, c["f0"] - 0.1, belt + 0.10)], 0.008, "plastic", 4))
    # Təkərlər
    for y in (front, rear):
        for s in (-1, 1):
            r = wheel
            tyre = [(0.66, r * 0.62), (0.66, r * 0.93), (0.69, r), (0.82, r), (0.855, r * 0.93), (0.855, r * 0.66), (0.83, r * 0.62)]
            rings = [[Vector((s * x, y + q * math.cos(a), r + q * math.sin(a))) for a in (2 * math.pi * k / 24 for k in range(24))] for x, q in tyre]
            parts.append(loft(rings, "rubber"))
            rings = [[Vector((s * x, y + q * math.cos(a), r + q * math.sin(a))) for a in (2 * math.pi * k / 24 for k in range(24))]
                     for x, q in [(0.845, r * 0.66), (0.858, r * 0.63), (0.835, r * 0.56)]]
            parts.append(loft(rings, "steel", caps=False))
            for k in range(5):
                a = 2 * math.pi * k / 5 + 0.3
                parts.append(tube([(s * 0.85, y, r), (s * 0.846, y + r * 0.6 * math.cos(a), r + r * 0.6 * math.sin(a))], [0.032, 0.02], "steel", 5))
            parts.append(tube([(s * 0.83, y, r), (s * 0.862, y, r)], 0.05, "steel", 10))
    o = join(parts, name, 32)
    cap = snow_on(o, 0.06, 0.13, 0.62)
    return o, cap


def cars():
    """Üç forma: sedan, hetçbek, universal."""
    return [
        car("car_sedan", "paint_red", dict(f0=0.92, f1=0.28, r0=-1.22, r1=-0.72, top=1.38, posts=[-0.18], seams=[0.78, -0.2, -0.98], handles=[-0.02, -0.82]), 0.88, 0.80, 0.90),
        car("car_hatch", "paint_teal", dict(f0=1.0, f1=0.38, r0=-1.84, r1=-1.38, top=1.45, posts=[-0.12, -1.0], seams=[0.82, -0.14, -0.96], handles=[0.03, -0.78]), 0.92, 0.82, 0.92),
        car("car_wagon", "paint_amber", dict(f0=0.95, f1=0.42, r0=-1.93, r1=-1.72, top=1.52, posts=[-0.12, -1.02], seams=[0.8, -0.14, -0.98], handles=[0.03, -0.8]), 0.96, 0.88, 0.96),
    ]


# ---------------------------------------------------------------- ev

def house(name, wall, door, length=9.5, height=3.2, windows=(-3.4, -1.2, 3.2), door_y=0.0, chimney=2.5, style="brick"):
    """Üzü +x tərəfə baxır, ön divarı x = 0-dadır, uzunluğu y boyuncadır. Heç nə səkiyə 12 sm-dən çox çıxmır (baş hündürlüyündən aşağıda)."""
    D, H, h2 = 5.2, height, length / 2
    rise = 1.9
    openings = [(y, 0.62, 1.45, 2.55, "w") for y in windows] + [(door_y, 0.5, 0.12, 2.18, "d")]
    parts = []
    # Divar: açılışların ətrafındakı düzbucaqlılardan yığılır ki, pəncərələr dərində otursun.
    ys = sorted({-h2, h2} | {y + s * w for y, w, *_ in openings for s in (-1, 1)})
    zs = sorted({0.0, H} | {z for o in openings for z in o[2:4]})
    for a, b in zip(ys, ys[1:]):
        for c, d in zip(zs, zs[1:]):
            my, mz = (a + b) / 2, (c + d) / 2
            if any(abs(my - y) < w and lo < mz < hi for y, w, lo, hi, _ in openings):
                continue
            parts.append(box((0.2, b - a, d - c), (-0.12, my, mz), wall))
    parts.append(box((D - 0.25, length - 0.02, H), (-0.25 - (D - 0.25) / 2, 0, H / 2), wall))

    def free(y, z, half):
        return not any(abs(y - oy) < w + half and lo - 0.05 < z < hi + 0.05 for oy, w, lo, hi, _ in openings)
    if style == "brick":
        rnd = random.Random(name)
        for row in range(int((H - 0.42) / 0.16)):
            z = 0.46 + row * 0.16
            y = -h2 + 0.17 + (row % 2) * 0.17
            while y < h2 - 0.15:
                if rnd.random() < 0.5 and free(y, z, 0.17):
                    parts.append(box((0.022, 0.31, 0.135), (-0.015, y, z), "brick_dark" if rnd.random() < 0.45 else wall))
                y += 0.34
    elif style == "siding":
        for row in range(int((H - 0.4) / 0.19)):
            z = 0.47 + row * 0.19
            spans, start = [], -h2
            for oy, w, lo, hi, _ in sorted(openings):
                if lo - 0.08 < z < hi + 0.08:
                    spans.append((start, oy - w - 0.06))
                    start = oy + w + 0.06
            spans.append((start, h2))
            for a, b in spans:
                v = [(-0.02, a, z - 0.095), (0.045, a, z - 0.095), (0.0, a, z + 0.095), (-0.02, a, z + 0.095)]
                parts.append(loft([[Vector(p) for p in v], [Vector((p[0], b, p[2])) for p in v]], wall))
    # Kürsü və künclər
    for a, b in [(-h2, door_y - 0.62), (door_y + 0.62, h2)]:
        parts.append(box((0.1, b - a, 0.38), (0.0, (a + b) / 2, 0.19), "stone", 0.02))
    for s in (-1, 1):
        parts.append(box((0.07, 0.2, H), (0.005, s * (h2 - 0.1), H / 2), "trim", 0.012))
        parts.append(box((0.2, 0.05, H), (-0.12, s * (h2 - 0.005), H / 2), "trim", 0.012))
    # Pəncərələr
    for y, w, lo, hi, kind in openings:
        if kind == "w":
            parts.append(box((0.02, 2 * w, hi - lo), (-0.17, y, (lo + hi) / 2), "window"))
            for s in (-1, 1):
                pts = [Vector((-0.145 + 0.018 * math.sin(k * 1.9), y + s * (w - 0.02 - k * 0.045), 0)) for k in range(8)]
                parts.append(loft([[p + Vector((0, 0, lo)) for p in pts] + [p + Vector((0.008, 0, lo)) for p in pts[::-1]],
                                   [p + Vector((0, 0, hi)) for p in pts] + [p + Vector((0.008, 0, hi)) for p in pts[::-1]]], "curtain"))
                parts.append(box((0.09, 0.09, hi - lo + 0.18), (0.01, y + s * (w + 0.03), (lo + hi) / 2), "trim", 0.012))
            parts.append(box((0.1, 2 * w + 0.22, 0.1), (0.015, y, hi + 0.05), "trim", 0.012))
            parts.append(box((0.17, 2 * w + 0.26, 0.06), (0.03, y, lo - 0.04), "trim", 0.012))
            parts.append(box((0.05, 0.05, hi - lo), (-0.1, y, (lo + hi) / 2), "trim"))
            parts.append(box((0.05, 2 * w, 0.045), (-0.1, y, lo + (hi - lo) * 0.62), "trim"))
            parts.append(box((0.15, 2 * w + 0.2, 0.05), (0.035, y, lo + 0.012), "snow", 0.024, segments=3))
        else:
            z = (lo + hi) / 2
            parts.append(box((0.06, 2 * w, hi - lo), (-0.12, y, z), door, 0.01))
            for pz, ph in [(0.5, 0.5), (1.12, 0.5)]:
                for s in (-1, 1):
                    parts.append(box((0.03, 0.34, ph), (-0.085, y + s * 0.21, lo + pz - 0.05), door, 0.012))
            parts.append(box((0.02, 0.7, 0.28), (-0.088, y, hi - 0.27), "window"))
            for s in (-1, 0, 1):
                parts.append(box((0.03, 0.03, 0.3), (-0.08, y + s * 0.2, hi - 0.27), door))
            parts.append(ball((-0.05, y + 0.4, 1.1), 0.035, "steel"))
            for s in (-1, 1):
                parts.append(box((0.12, 0.12, hi + 0.06), (0.0, y + s * (w + 0.05), (hi + 0.06) / 2), "trim", 0.015))
            parts.append(box((0.14, 2 * w + 0.36, 0.14), (0.01, y, hi + 0.1), "trim", 0.015))
            parts.append(box((0.3, 2 * w, 0.12), (-0.1, y, 0.06), "stone", 0.02))
            # Günlük baş hündürlüyündən yuxarıdadır.
            slope = Matrix.Rotation(0.22, 4, "Y")
            parts.append(box((0.62, 1.5, 0.06), (0.28, y, hi + 0.42), "roof", 0.012, slope))
            parts.append(box((0.64, 1.5, 0.1), (0.28, y, hi + 0.5), "snow", 0.045, slope, 3))
            for s in (-1, 1):
                parts.append(tube([(0.02, y + s * 0.62, hi + 0.12), (0.45, y + s * 0.62, hi + 0.35)], 0.022, "iron", 6))
            parts.append(box((0.1, 0.12, 0.2), (0.08, y - 0.72, 2.0), "bulb", 0.03))
            parts.append(box((0.13, 0.15, 0.03), (0.08, y - 0.72, 2.115), "iron", 0.01))
    # Dam: iki yamac, üstündə qar, kənarda novça
    ridge, over = -D / 2, 0.24
    for s in (-1, 1):
        run = D / 2 + over
        ang = math.atan2(rise, D / 2)
        size = run / math.cos(ang)
        mid = Vector((ridge + s * run / 2, 0, H + rise - run / 2 * math.tan(ang)))
        rot = Matrix.Rotation(s * ang, 4, "Y")
        n = Vector((s * math.sin(ang), 0, math.cos(ang)))
        parts.append(box((size, length + 0.3, 0.1), mid + n * 0.05, "roof", 0.015, rot))
        parts.append(box((size + 0.03, length + 0.3, 0.2), mid + n * 0.19, "snow", 0.09, rot, 4))
    for s in (-1, 1):
        tri = [(-0.02, H - 0.01), (ridge, H + rise - 0.02), (-D + 0.02, H - 0.01)]
        parts.append(loft([[Vector((x, s * (h2 - 0.01), z)) for x, z in tri], [Vector((x, s * (h2 - 0.12), z)) for x, z in tri]], wall))
        parts.append(box((0.5, 0.06, 0.62), (ridge, s * (h2 + 0.0), H + 0.75), "window", 0.01))
        parts.append(box((0.62, 0.04, 0.74), (ridge, s * (h2 - 0.005), H + 0.75), "trim", 0.01))
    ez = H - over * rise / (D / 2)
    parts.append(tube([(over + 0.03, -h2 - 0.12, ez + 0.02), (over + 0.03, h2 + 0.12, ez + 0.02)], 0.06, "iron", 8))
    y = h2 - 0.28
    parts.append(tube([(over + 0.02, y, ez), (0.1, y, ez - 0.25), (0.075, y, 0.2)], 0.035, "iron", 8))
    # Baca
    cz = H + rise
    parts.append(box((0.6, 0.75, 1.5), (ridge - 0.5, chimney, cz + 0.1), "brick_dark", 0.02))
    parts.append(box((0.74, 0.89, 0.12), (ridge - 0.5, chimney, cz + 0.85), "stone", 0.02))
    parts.append(box((0.7, 0.85, 0.13), (ridge - 0.5, chimney, cz + 0.97), "snow", 0.06, segments=3))
    return join(parts, name, 32)


def houses():
    # Oyunda z = -y. Qapı: ev A-nın mərkəzi z -7.25, qapısı -7; ev B-nin mərkəzi 7.25, qapısı 7.
    return [
        house("house_brick", "brick", "door_b", door_y=-0.25, windows=(-3.3, 2.0, 3.9), style="brick"),
        house("house_siding", "siding", "door_a", door_y=0.25, windows=(-3.9, -2.0, 3.3), chimney=-2.6, style="siding"),
        house("house_plaster", "plaster", "door_a", door_y=1.5, windows=(-3.5, -1.1, 3.6), chimney=1.0, height=3.5, style="plaster"),
    ]


# ---------------------------------------------------------------- lampa

def lamp():
    """Dirəyin dibi mərkəzdədir, başı -x tərəfə uzanır."""
    p = [box((0.34, 0.34, 0.08), (0, 0, 0.04), "iron", 0.02)]
    for a in (-1, 1):
        for b in (-1, 1):
            p.append(tube([(a * 0.12, b * 0.12, 0.07), (a * 0.12, b * 0.12, 0.11)], 0.018, "steel", 6))
    p.append(tube([(0, 0, 0.06), (0, 0, 0.12), (0, 0, 0.9), (0, 0, 0.95), (0, 0, 3.4)], [0.11, 0.085, 0.075, 0.052, 0.04], "iron", 12))
    p.append(box((0.02, 0.1, 0.24), (-0.078, 0, 0.55), "plastic", 0.005))
    p.append(tube([(0, 0, 3.38), (0, 0, 3.44)], 0.058, "iron", 12))
    arc = [(-0.95 * (1 - math.cos(t)), 0, 3.4 + 0.62 * math.sin(t)) for t in (math.pi / 2 * k / 8 for k in range(9))]
    p.append(tube(arc + [(-1.05, 0, 4.02)], 0.032, "iron", 10))
    p.append(tube([(-0.02, 0, 3.0), (-0.3, 0, 3.84)], 0.014, "iron", 6))
    head = [(0.05, 4.1), (0.09, 4.08), (0.11, 4.0), (0.25, 3.93), (0.27, 3.9)]
    p.append(loft([[Vector((-1.1 + r * math.cos(a), r * math.sin(a), z)) for a in (2 * math.pi * k / 20 for k in range(20))] for r, z in head], "iron"))
    p.append(ball((-1.1, 0, 3.9), 0.17, "bulb", (1, 1, 0.55)))
    p.append(ball((-1.1, 0, 4.06), 0.17, "snow", (1.1, 1.1, 0.42)))
    p.append(tube([(-1.05 + 0.1, 0, 4.045), (-0.55, 0, 3.96)], [0.03, 0.02], "snow", 6))
    return join(p, "lamp", 40)


# ---------------------------------------------------------------- kürək və əllər (oyunun yerli oxları: z irəli mənfi)

def g(x, y, z):
    """Oyun koordinatı -> Blender."""
    return Vector((x, -z, y))


H0, H1 = g(0, 0.14, 0.08), g(0.03, 0.93, 1.2)


def shovel():
    p = []
    # Tiyə: çökük profil, qalınlığı 1.2 sm, üst kənarı bükülü. Ön kənar oyunda z = 0-dır.
    prof = [(0.0, 0.0), (0.035, 0.03), (0.07, 0.1), (0.082, 0.19), (0.075, 0.29), (0.05, 0.38), (0.02, 0.43)]
    xs = [-0.8, -0.78, -0.6, -0.3, 0, 0.3, 0.6, 0.78, 0.8]
    rings = []
    for x in xs:
        side = -0.03 * (abs(x) > 0.79) - 0.012 * (abs(x) > 0.77)
        a = [g(x, h, d + side) for d, h in prof]
        b = [g(x, h, d + side + 0.012) for d, h in prof[::-1]]
        rings.append(a + b)
    p.append(loft(rings, "blade"))
    p.append(tube([g(-0.8, 0.43, 0.025), g(0.8, 0.43, 0.025)], 0.014, "blade", 8))
    for x in [-0.6, -0.36, -0.12, 0.12, 0.36, 0.6]:
        p.append(tube([g(x, h, d + 0.016) for d, h in prof[1:-1]], 0.009, "blade", 6))
    p.append(box((1.6, 0.035, 0.012), g(0, 0.012, 0.012), "steel", 0.004))
    for k in range(7):
        p.append(tube([g(-0.72 + k * 0.24, 0.045, 0.05), g(-0.72 + k * 0.24, 0.05, 0.063)], 0.009, "steel", 8))
    at = lambda t: H0.lerp(H1, t)
    p.append(box((0.16, 0.05, 0.16), g(0, 0.2, 0.105), "steel", 0.015))
    for s in (-1, 1):
        p.append(tube([g(s * 0.5, 0.31, 0.085), g(s * 0.3, 0.33, 0.14), at(0.2)], 0.011, "steel", 8))
        p.append(box((0.07, 0.02, 0.07), g(s * 0.5, 0.31, 0.086), "steel", 0.006))
    p.append(tube([at(0.045), at(0.12), at(0.13)], [0.034, 0.034, 0.026], "steel", 14))
    p.append(tube([at(0.12), at(0.5), at(0.93)], [0.021, 0.023, 0.021], "wood", 14))
    p.append(tube([at(0.9), at(0.955)], [0.027, 0.027], "plastic", 14))
    # D qulp
    d = (H1 - H0).normalized()
    top = H1
    for s in (-1, 1):
        p.append(tube([at(0.94), at(0.955) + Vector((s * 0.04, 0, 0)), top + Vector((s * 0.068, 0, 0)) - d * 0.012, top + Vector((s * 0.07, 0, 0))], 0.012, "plastic", 8))
    p.append(tube([top - Vector((0.07, 0, 0)), top + Vector((0.07, 0, 0))], 0.0165, "plastic", 12))
    return join(p, "shovel", 45)


def arm(left, hand=None, d=None):
    """hand, d: əlin tutduğu nöqtə və qolun istiqaməti; verilməsə kürəyin sapıdır."""
    d = d or (H1 - H0).normalized()
    out = Vector((-1 if left else 1, 0, 0))
    hand = hand or H0.lerp(H1, 0.4 if left else 0.9)
    up = d.cross(Vector((1, 0, 0))).normalized()
    up = up if up.z > 0 else -up
    bits = []

    def seg(a, b, ra, rb):
        bits.append(tube([a, a.lerp(b, 0.5), b], [ra, (ra + rb) / 2, rb], "glove", 12))
        bits.extend([ball(a, ra, "glove"), ball(b, rb, "glove")])
    # Ovuc: barmaq dibləri ilə bilək arasında
    wrist = hand + up * 0.062 + out * 0.07 + d * 0.045
    for i in range(4):
        base = hand + d * (0.054 - i * 0.0355)
        k = base + up * 0.052 + out * 0.004
        length = [0.86, 1.0, 1.04, 0.92][i]
        m = base + up * 0.026 - out * 0.046 * length
        t = base - up * 0.03 * length - out * 0.026
        seg(k, m, 0.0165, 0.0155)
        seg(m, t, 0.0155, 0.014)
        seg(k, wrist, 0.018, 0.027)
    thumb = hand + up * 0.03 + out * 0.042 - d * 0.03
    seg(wrist, thumb, 0.028, 0.022)
    seg(thumb, hand + up * 0.036 + out * 0.008 - d * 0.088, 0.021, 0.0175)
    shoulder = g(-0.36, 1.22, 1.8) if left else g(0.42, 1.18, 1.85)
    elbow = wrist.lerp(shoulder, 0.5) + out * 0.2 - Vector((0, 0, 0.16))
    to = (elbow - wrist).normalized()
    seg(wrist, wrist + to * 0.05, 0.031, 0.033)
    glove = remesh(bits, 0.0038, 5000, 2)
    # Trikotaj manjet: qabarıq zolaqlar
    n = 13
    cuff = tube([wrist + to * (0.03 + 0.075 * k / n) for k in range(n + 1)], [0.041 + 0.0035 * (k % 2) + 0.004 * math.sin(math.pi * k / n) for k in range(n + 1)], "cuff", 20)
    # Qol: dirsəkdə bükülən, qırışlı
    pts, rad = [], []
    a, b, c = wrist + to * 0.085, elbow, shoulder
    for k in range(37):
        t = k / 36
        q = a.lerp(b, min(1, t * 2)) if t < 0.5 else b.lerp(c, t * 2 - 1)
        soft = a * (1 - t) ** 2 + b * 2 * t * (1 - t) + c * t * t
        pts.append(q.lerp(soft, 0.45))
        fold = 0.0032 * math.sin(k * 2.1) + 0.0024 * math.sin(k * 3.7 + 1)
        rad.append(0.047 + 0.018 * t + fold * (1 + 1.4 * math.exp(-((t - 0.5) / 0.12) ** 2)))
    sleeve = tube(pts, rad, "sleeve", 22)
    hem = tube([a - to * 0.006, a + to * 0.012], [0.052, 0.052], "sleeve", 22)
    return [glove, cuff, sleeve, hem]


if __name__ == "__main__":
    made = {}
    reset()
    for o, cap in cars():
        name = o.name
        bake_ao(o, name, 512, 0.7)
        bake_ao(cap, name + "_snow", 256, 0.4, near=[o])
        export(o, name)
        export(cap, name + "_snow")
        made[name] = [o, cap]
    if SHOTS:
        for name, (o, cap) in made.items():
            preview([o], f"{SHOTS}/{name}", [((4.2, 4.6, 2.2), (0, 0, 0.6)), ((7, 0, 1.0), (0, 0, 0.7))])
            preview([o, cap], f"{SHOTS}/{name}_snow", [((-4.0, -4.8, 2.6), (0, 0, 0.6))])
    reset()
    for o in houses():
        bake_ao(o, o.name, 1024, 0.9)
        export(o, o.name)
        if SHOTS:
            preview([o], f"{SHOTS}/{o.name}", [((9, -7, 2.6), (0, 0, 2.2)), ((13, 0, 1.7), (0, 0, 2.4))])
    reset()
    o = lamp()
    bake_ao(o, "lamp", 256, 0.4)
    export(o, "lamp")
    if SHOTS:
        preview([o], f"{SHOTS}/lamp", [((3.4, -5.5, 2.2), (-0.4, 0, 2.1)), ((0.4, -1.7, 3.7), (-0.8, 0, 3.8))])
    s = shovel()
    a = join(arm(True) + arm(False), "arms", 60)
    # Əllər sapdan qalxmır, ona görə bir-birinə kölgə salırlar.
    bake_ao(s, "shovel", 512, 0.2, near=[a], floor=False)
    bake_ao(a, "arms", 512, 0.12, near=[s], floor=False)
    export(s, "shovel")
    export(a, "arms")
    if SHOTS:
        eye = g(0, 1.65, 1.75)
        preview([s, a], f"{SHOTS}/hands", [(eye, g(0, 1.05, 0.75)), (g(-1.3, 1.4, 0.4), g(0, 0.6, 0.8)), (g(1.8, 1.0, -1.0), g(0, 0.4, 0.5))], lens=26)
