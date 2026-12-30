"""Xəritələrə xas modellər: çörəkxana, məktəb və həyət əşyaları.
blender -b -P tools/blender/maps.py -- [şəkil qovluğu]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import step2

SHOTS = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else None


def awning(x, y, z, width, reach, drop):
    """Zolaqlı talvar, üstündə qar."""
    parts, n = [], max(int(width / 0.3), 3)
    step = width / n
    for k in range(n):
        a = y - width / 2 + k * step
        prof = [(x, z), (x + reach, z - drop), (x + reach, z - drop - 0.16), (x + reach - 0.02, z - drop - 0.16), (x + reach - 0.02, z - drop - 0.02), (x, z - 0.03)]
        parts.append(loft([[Vector((px, a, pz)) for px, pz in prof], [Vector((px, a + step, pz)) for px, pz in prof]], "cloth_red" if k % 2 else "cloth_cream"))
    ang = math.atan2(drop, reach)
    parts.append(box((math.hypot(reach, drop) * 0.94, width - 0.05, 0.11), (x + reach * 0.47, y, z - drop * 0.47 + 0.055), "snow", 0.05, Matrix.Rotation(ang, 4, "Y"), 4))
    return parts


def loaf(at, length, turn=0.0):
    """Üstü çərtilmiş çörək."""
    rot = Matrix.Rotation(turn, 3, "Z")
    c = Vector(at)
    p = [ball(at, length / 2, "bread", (0.42, 1, 0.36) if turn == 0 else (1, 0.42, 0.36))]
    for k in (-1, 0, 1):
        q = c + rot @ Vector((0, k * length * 0.22, length * 0.15))
        p.append(tube([q + rot @ Vector((-length * 0.055, -0.012, 0)), q + rot @ Vector((length * 0.055, 0.012, 0))], 0.008, "cloth_cream", 5))
    return p


def bakery():
    """Üzü +x. Geniş vitrin, zolaqlı talvar, lövhə. Lövhənin yazısını oyun qoyur (y = -1.2, z = 3.02)."""
    base = step2.house("base", "plaster", "door_a", length=9.5, height=3.5, windows=(-4.0,), door_y=1.6, chimney=2.6, style="plaster")
    p = [base]
    y0, w, lo, hi = -1.2, 3.4, 0.62, 2.12
    # Vitrin divardan 12 sm qabaqdadır.
    p.append(box((0.03, w, hi - lo), (0.02, y0, (lo + hi) / 2), "window"))
    p.append(box((0.16, w + 0.24, 0.62), (0.04, y0, 0.31), "wood", 0.02))
    for k in range(4):
        p.append(box((0.03, 0.66, 0.36), (0.125, y0 - w / 2 + 0.44 + k * 0.84, 0.33), "door_a", 0.01))
    for k in range(5):
        p.append(box((0.12, 0.075, hi - lo + 0.1), (0.06, y0 - w / 2 + k * w / 4, (lo + hi) / 2), "wood", 0.012))
    p.append(box((0.14, w + 0.24, 0.09), (0.06, y0, hi + 0.04), "wood", 0.015))
    p.append(box((0.16, w + 0.24, 0.05), (0.06, y0, lo + 0.0), "snow", 0.02))
    for z in (1.02, 1.5):
        p.append(box((0.10, w, 0.025), (0.055, y0, z), "wood", 0.004))
        r = random.Random(int(z * 100))
        for k in range(13):
            y = y0 - w / 2 + 0.2 + k * 0.25
            if abs((y - y0 + w / 2) % 0.85) > 0.07:
                p.extend(loaf((0.06, y, z + 0.055), r.uniform(0.17, 0.22)))
    p += awning(0.02, y0, 2.72, w + 0.5, 0.62, 0.34)
    p.append(box((0.07, w + 0.1, 0.52), (0.03, y0, 3.02), "wood", 0.02))
    p.append(box((0.02, w - 0.04, 0.40), (0.07, y0, 3.02), "sign_red", 0.01))
    p.append(box((0.13, w + 0.14, 0.09), (0.035, y0, 3.31), "snow", 0.04, segments=3))
    # Divardan asılan simit lövhəsi.
    p.append(tube([(0, 2.75, 2.95), (0.62, 2.75, 2.95)], 0.018, "iron", 8))
    ring = [Vector((0.36 + 0.2 * math.cos(a), 2.75, 2.66 + 0.2 * math.sin(a))) for a in (2 * math.pi * k / 24 for k in range(25))]
    p.append(tube(ring, 0.055, "bread", 10, caps=False))
    p.append(tube([(0.36, 2.75, 2.95), (0.36, 2.75, 2.9)], 0.008, "iron", 6))
    return join(p, "house_bakery", 32)


def school():
    """Üzü +x, uzunluğu 12 m, iki mərtəbə, ortada giriş. Yazını oyun qoyur (y = 0, z = 3.28)."""
    L, D, H = 12.0, 7.0, 6.4
    r = random.Random(12)
    p = [box((D, L, H), (-D / 2 - 0.02, 0, H / 2), "brick")]
    p.append(box((0.12, L, 0.55), (0.02, 0, 0.275), "stone", 0.02))
    for z in (3.1, H - 0.2):
        p.append(box((0.1, L, 0.16), (0.02, 0, z), "trim", 0.02))
    for y in (-5.92, -2.1, 2.1, 5.92):
        p.append(box((0.14, 0.32, H), (0.02, y, H / 2), "trim", 0.02))
    for floor, z in ((0, 1.0), (1, 3.75)):
        for y in (-5.05, -3.95, -2.85, -1.1, 0, 1.1, 2.85, 3.95, 5.05):
            if floor == 0 and abs(y) < 2:
                continue
            lit = r.random() < 0.5
            p.append(box((0.03, 0.8, 1.6), (0.0, y, z + 0.8), ("window" if r.random() < 0.4 else "curtain") if lit else "glass"))
            for s in (-1, 1):
                p.append(box((0.08, 0.07, 1.74), (0.03, y + s * 0.43, z + 0.8), "trim", 0.01))
            for dz in (-0.02, 1.62):
                p.append(box((0.1, 0.96, 0.08), (0.04, y, z + dz), "trim", 0.01))
            p.append(box((0.04, 0.04, 1.6), (0.03, y, z + 0.8), "trim"))
            p.append(box((0.04, 0.8, 0.04), (0.03, y, z + 1.05), "trim"))
            p.append(box((0.13, 0.94, 0.06), (0.06, y, z + 0.04), "snow", 0.028, segments=3))
    # Giriş: qoşa qapı, sütunlar, damcıq.
    for s in (-1, 1):
        p.append(box((0.08, 0.78, 2.25), (0.03, s * 0.41, 1.17), "door_b", 0.015))
        p.append(box((0.03, 0.5, 0.95), (0.075, s * 0.41, 1.62), "curtain"))
        for k in (-1, 0, 1):
            p.append(box((0.03, 0.03, 0.95), (0.09, s * 0.41 + k * 0.16, 1.62), "door_b"))
        p.append(tube([(0.12, s * 0.1, 0.9), (0.12, s * 0.1, 1.25)], 0.014, "steel", 8))
        p.append(box((0.24, 0.26, 2.75), (0.1, s * 1.35, 1.375), "trim", 0.03))
        p.append(box((0.03, 0.34, 1.6), (0.02, s * 1.03, 1.25), "curtain"))
    p.append(box((0.55, 3.3, 0.2), (0.2, 0, 2.78), "trim", 0.03))
    p.append(box((0.6, 3.36, 0.16), (0.2, 0, 2.95), "snow", 0.07, segments=4))
    p.append(box((0.08, 3.0, 0.56), (0.06, 0, 3.32), "sign_blue", 0.02))
    # Saat və dam.
    p.append(tube([(0.0, 0, 5.85), (0.12, 0, 5.85)], 0.42, "trim", 28))
    p.append(tube([(0.12, 0, 5.85), (0.135, 0, 5.85)], 0.36, "window", 28))
    for a, l in ((2 * math.pi / 3, 0.2), (0.0, 0.29)):
        d = Vector((0, -math.sin(a), math.cos(a)))
        p.append(tube([Vector((0.145, 0, 5.85)) - d * 0.04, Vector((0.145, 0, 5.85)) + d * l], 0.014, "plastic", 6))
    p.append(box((0.3, L + 0.1, 0.42), (-0.1, 0, H + 0.12), "brick_dark", 0.02))
    p.append(box((0.42, L + 0.2, 0.2), (-0.1, 0, H + 0.4), "snow", 0.09, segments=4))
    p.append(box((D - 0.3, L - 0.1, 0.24), (-D / 2 - 0.1, 0, H + 0.1), "snow", 0.05))
    return join(p, "school", 32)


def hoop():
    """Basketbol lövhəsi: dirəyin dibi mərkəzdədir, səbət +x tərəfə baxır."""
    p = [box((0.42, 0.42, 0.14), (0, 0, 0.07), "stone", 0.02), tube([(0, 0, 0.1), (0, 0, 2.9)], 0.055, "iron", 12)]
    p.append(tube([(0, 0, 2.6), (0.5, 0, 2.95)], 0.032, "iron", 8))
    p.append(tube([(0, 0, 2.9), (0.5, 0, 2.95)], 0.032, "iron", 8))
    p.append(box((0.045, 1.3, 0.9), (0.53, 0, 3.05), "trim", 0.01))
    for y, z, sy, sz in ((0, 2.76, 0.5, 0.045), (0, 3.12, 0.5, 0.045), (-0.25, 2.94, 0.045, 0.4), (0.25, 2.94, 0.045, 0.4)):
        p.append(box((0.012, sy, sz), (0.558, y, z), "sign_red"))
    n, R = 22, 0.23
    c = Vector((0.82, 0, 2.7))
    p.append(tube([c + Vector((R * math.cos(2 * math.pi * k / n), R * math.sin(2 * math.pi * k / n), 0)) for k in range(n + 1)], 0.014, "paint_orange", 8, caps=False))
    for k in range(12):
        a, b = 2 * math.pi * k / 12, 2 * math.pi * (k + 1) / 12
        for u, v in ((a, b), (b, a)):
            p.append(tube([c + Vector((R * math.cos(u), R * math.sin(u), 0)), c + Vector((R * 0.72 * math.cos(v), R * 0.72 * math.sin(v), -0.2)), c + Vector((R * 0.6 * math.cos(u), R * 0.6 * math.sin(u), -0.4))], 0.0055, "cloth_cream", 4))
    p.append(box((0.1, 1.32, 0.09), (0.53, 0, 3.54), "snow", 0.042, segments=4))
    p.append(ball((0, 0, 0.16), 0.24, "snow", (1, 1, 0.35)))
    return join(p, "hoop", 40)


def snowman():
    """Üzü -y tərəfə (oyunda +z)."""
    p = [remesh([ball((0, 0, 0.3), 0.38, "snow", (1, 1, 0.88), 4), ball((0.01, 0, 0.82), 0.27, "snow", detail=4), ball((0, 0, 1.22), 0.19, "snow", detail=4)], 0.02, 5000, 3)]
    for a in (-0.42, 0.42):
        p.append(ball((0.19 * math.sin(a), -0.185 * math.cos(a), 1.27), 0.021, "rubber"))
    p.append(tube([(0, -0.17, 1.21), (0.012, -0.36, 1.195)], [0.03, 0.004], "paint_orange", 8))
    for k in range(5):
        a = -0.5 + k * 0.25
        p.append(ball((0.18 * math.sin(a), -0.18 * math.cos(a), 1.145 - 0.02 * math.cos(a * 2.6)), 0.012, "rubber", detail=1))
    for z in (0.72, 0.84, 0.96):
        p.append(ball((0.01, -0.262 + abs(z - 0.82) * 0.12, z), 0.02, "rubber"))
    for s in (-1, 1):
        e = Vector((s * 0.66, -0.08, 1.12))
        p.append(tube([(s * 0.2, 0, 0.88), (s * 0.45, -0.04, 0.96), e], [0.018, 0.014, 0.009], "bark", 6))
        for d in ((s * 0.1, 0, 0.09), (s * 0.13, -0.04, 0.0)):
            p.append(tube([e, e + Vector(d)], [0.009, 0.005], "bark", 5))
    p.append(tube([(0, 0, 1.0), (0, 0, 1.08)], [0.205, 0.19], "cloth_red", 20))
    p.append(tube([(0.1, -0.18, 1.05), (0.13, -0.265, 0.9), (0.12, -0.27, 0.72)], [0.045, 0.045, 0.05], "cloth_red", 8))
    p += [tube([(0, 0, 1.375), (0, 0, 1.395)], 0.24, "rubber", 22), tube([(0, 0, 1.39), (0, 0, 1.6)], [0.15, 0.16], "rubber", 22), tube([(0, 0, 1.395), (0, 0, 1.43)], 0.156, "sign_red", 22)]
    p.append(ball((0, 0, 1.6), 0.15, "snow", (1, 1, 0.3)))
    return join(p, "snowman", 45)


def crates():
    """Çörək yeşikləri: 0.9 m (y) x 0.6 m (x), yuxarıdakı çörəklə doludur."""
    p, wood = [], "wood"

    def crate(z, dx, dy, turn, full):
        rot = Matrix.Translation((dx, dy, 0)) @ Matrix.Rotation(turn, 4, "Z")
        q = []
        for s in (-1, 1):
            for k in range(3):
                q.append(box((0.015, 0.82, 0.08), (s * 0.25, 0, z + 0.05 + k * 0.1), wood, 0.004))
                q.append(box((0.5, 0.015, 0.08), (0, s * 0.41, z + 0.05 + k * 0.1), wood, 0.004))
            for t in (-1, 1):
                q.append(box((0.04, 0.04, 0.31), (s * 0.23, t * 0.39, z + 0.155), "wood_old", 0.004))
        q.append(box((0.5, 0.82, 0.02), (0, 0, z + 0.02), "wood_old"))
        if full:
            for i in range(5):
                for j in range(2):
                    q += loaf((-0.11 + j * 0.22, -0.31 + i * 0.155, z + 0.27), 0.2, 1.57)
        for o in q:
            o.data.transform(rot)
        p.extend(q)
    crate(0.0, 0, 0, 0.03, False)
    crate(0.32, 0.01, 0.01, -0.05, False)
    crate(0.64, 0, -0.01, 0.04, True)
    for y in (-0.2, 0.18):
        p.append(ball((0, y, 0.0), 0.3, "snow", (1.05, 1.1, 0.16)))
    return join(p, "crates", 40)


def slide():
    """Uşaq sürüşkəni: 0.9 m (x) x 2.6 m (y), aşağı ucu -y-də (oyunda +z)."""
    p = []
    for s in (-1, 1):
        for y in (0.45, 1.15):
            p.append(tube([(s * 0.36, y, 0), (s * 0.36, y, 2.05 if y > 1 else 2.05)], 0.028, "paint_teal", 10))
        p.append(tube([(s * 0.36, 0.45, 2.05), (s * 0.36, 1.15, 2.05)], 0.028, "paint_teal", 10))
        rail = [(s * 0.33, 0.45, 1.5), (s * 0.33, 0.2, 1.42), (s * 0.33, -0.85, 0.42), (s * 0.33, -1.25, 0.3)]
        p.append(tube(rail, 0.028, "paint_red", 10))
    p.append(box((0.72, 0.72, 0.05), (0, 0.8, 1.3), "wood", 0.01))
    prof = [(0.45, 1.33), (0.2, 1.27), (-0.85, 0.28), (-1.25, 0.18), (-1.25, 0.15), (-0.85, 0.24), (0.2, 1.23), (0.45, 1.29)]
    p.append(loft([[Vector((-0.33, y, z)) for y, z in prof], [Vector((0.33, y, z)) for y, z in prof]], "steel"))
    prof = [(0.3, 1.36), (0.1, 1.24), (-0.72, 0.47), (-0.72, 0.41), (0.1, 1.17), (0.3, 1.29)]
    p.append(loft([[Vector((-0.27, y, z)) for y, z in prof], [Vector((0.27, y, z)) for y, z in prof]], "snow"))
    for k in range(5):
        p.append(tube([(-0.36, 1.17, 0.26 + k * 0.25), (0.36, 1.17, 0.26 + k * 0.25)], 0.02, "steel", 8))
    p.append(box((0.74, 0.7, 0.13), (0, 0.8, 1.38), "snow", 0.06, segments=4))
    return join(p, "slide", 40)


def kennel():
    """It evi 0.9 x 1.1 m, girişi +x-dədir."""
    p, W, D = [], 0.9, 1.04
    for k in range(5):
        z = 0.12 + k * 0.13
        p.append(box((D, 0.025, 0.125), (0, -W / 2 + 0.04, z), "siding", 0.006))
        p.append(box((D, 0.025, 0.125), (0, W / 2 - 0.04, z), "siding", 0.006))
        p.append(box((0.025, W - 0.1, 0.125), (-D / 2 + 0.03, 0, z), "siding", 0.006))
    for s in (-1, 1):
        p.append(box((0.03, 0.2, 0.68), (D / 2 - 0.03, s * 0.31, 0.38), "siding", 0.006))
    gable = [(-W / 2 + 0.03, 0.68), (W / 2 - 0.03, 0.68), (0, 1.02)]
    for x in (-D / 2 + 0.03, D / 2 - 0.03):
        p.append(loft([[Vector((x - 0.012, y, z)) for y, z in gable], [Vector((x + 0.012, y, z)) for y, z in gable]], "trim"))
    p.append(box((D - 0.1, W - 0.1, 0.05), (0, 0, 0.04), "wood_old"))
    p.append(ball((-0.05, 0, 0.12), 0.34, "cloth_red", (1.1, 1, 0.3)))
    ang = math.atan2(0.36, W / 2)
    for s in (-1, 1):
        rot = Matrix.Rotation(-s * ang, 4, "X")
        c, n = Vector((0, s * 0.25, 0.86)), Vector((0, s * math.sin(ang), math.cos(ang)))
        p.append(box((D + 0.14, 0.64, 0.035), c + n * 0.02, "roof", 0.008, rot))
        p.append(box((D + 0.16, 0.64, 0.13), c + n * 0.1, "snow", 0.06, rot, 4))
    return join(p, "kennel", 38)


if __name__ == "__main__":
    reset()
    plan = [(bakery, 1024, 0.9), (school, 1024, 0.9), (hoop, 256, 0.4), (snowman, 256, 0.3), (crates, 512, 0.3), (slide, 256, 0.5), (kennel, 256, 0.4)]
    views = {"house_bakery": [((7.5, -5.5, 2.2), (0, -0.4, 1.9)), ((4.2, -1.2, 1.7), (0, -1.2, 1.9))], "school": [((15, -7, 3), (0, 0, 3)), ((7, 0, 1.7), (0, 0, 2.2))],
             "hoop": [((4, -4, 2), (0.3, 0, 1.8))], "snowman": [((0.9, -2.8, 1.3), (0, 0, 0.8))], "crates": [((1.6, -1.6, 1.6), (0, 0, 0.45))],
             "slide": [((3, -4, 2), (0, 0, 0.9))], "kennel": [((2.4, -1.8, 1.3), (0, 0, 0.5))]}
    for make, size, reach in plan:
        o = make()
        bake_ao(o, o.name, size, reach)
        export(o, o.name)
        if SHOTS:
            preview([o], f"{SHOTS}/{o.name}", views[o.name], lens=38)
