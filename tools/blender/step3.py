"""VISUAL_STEP 3: ağac, kol, hasar, zibil qabı, skamya, buz salxımı qəlibləri.
blender -b -P tools/blender/step3.py -- [şəkil qovluğu]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

SHOTS = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else None


def spruce(name, seed, height, width, tiers):
    """Mərtəbə-mərtəbə sallanan budaqlar, hər birinin üstündə qar."""
    r = random.Random(seed)
    p = [tube([(0, 0, -0.1), (0, 0, height * 0.5)], [0.14, 0.05], "bark", 7)]
    n = 18
    for t in range(tiers):
        f = t / tiers
        z0 = 0.45 + (height - 0.45) * f
        rise = (height - 0.45) / tiers * 1.75
        rad = width * (1 - f) ** 0.85 * r.uniform(0.92, 1.08) + 0.06
        turn, cx, cy = r.uniform(0, 6), r.uniform(-0.03, 0.03), r.uniform(-0.03, 0.03)
        tips = [(1.0 if k % 2 == 0 else 0.62) * r.uniform(0.84, 1.1) for k in range(n)]

        def ring(q, z, droop, jag):
            return [Vector((cx + q * (1 + (tips[k] - 1) * jag) * math.cos(turn + 2 * math.pi * k / n),
                            cy + q * (1 + (tips[k] - 1) * jag) * math.sin(turn + 2 * math.pi * k / n),
                            z - droop * tips[k])) for k in range(n)]
        p.append(loft([ring(rad * 0.25, z0 + 0.1, 0, 0), ring(rad, z0, rad * 0.22, 1), ring(rad * 0.55, z0 + rise * 0.42, 0.02, 0.6), ring(0.03, z0 + rise, 0, 0)], "needles"))
        p.append(loft([ring(rad * 0.88, z0 + 0.035, rad * 0.18, 1), ring(rad * 0.56, z0 + rise * 0.42 + 0.05, 0.01, 0.55), ring(0.035, z0 + rise + 0.04, 0, 0)], "snow"))
    return join(p, name, 50)


def bare_tree(name, seed, height, bark, spread, levels=4):
    """Yarpaqsız ağac: budaqlanan gövdə, yoğun budaqların üstündə qar zolağı."""
    r = random.Random(seed)
    p = []

    def grow(at, d, length, rad, level):
        pts, q, v = [at], at, d
        for _ in range(3):
            v = (v + Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-0.2, 0.55))) * 0.16).normalized()
            q = q + v * length / 3
            pts.append(q)
        end = rad * (0.62 if level < levels else 0.35)
        p.append(tube(pts, [rad + (end - rad) * k / 3 for k in range(4)], bark, 8 if level == 0 else 5 if level < 3 else 3, caps=level == levels))
        if 0 < level < 4 and abs(v.z) < 0.88:
            p.append(tube([a + Vector((0, 0, rad * 0.62)) for a in pts], [rad * 0.75, rad * 0.7, rad * 0.6, rad * 0.3], "snow", 5))
        if level == levels:
            return
        kids = 3 if level < 3 else 2
        a0 = r.uniform(0, 6.3)
        side = v.cross(Vector((0.3, 0.8, 0.1))).normalized()
        for k in range(kids):
            a = a0 + 2 * math.pi * k / kids + r.uniform(-0.4, 0.4)
            out = (Matrix.Rotation(a, 3, v) @ side)
            nd = (v + out * spread * r.uniform(0.7, 1.2) + Vector((0, 0, 0.12))).normalized()
            start = pts[2].lerp(pts[3], r.uniform(0.3, 1)) if k else pts[3]
            grow(start, nd, length * r.uniform(0.62, 0.82), end * r.uniform(0.75, 0.95), level + 1)
    grow(Vector((0, 0, -0.08)), Vector((0, 0, 1)), height * 0.36, height * 0.03, 0)
    p.append(ball((0, 0, 0.02), height * 0.075, "snow", (1.3, 1.2, 0.5), 2))
    if bark == "birch":
        for k in range(9):
            z, a = 0.25 + k * height * 0.032, r.uniform(0, 6.3)
            p.append(box((0.07, 0.03, 0.02), (0.085 * math.cos(a), 0.085 * math.sin(a), z), "bark", rot=Matrix.Rotation(a + math.pi / 2, 4, "Z")))
    return join(p, name, 60)


def bush(name, seed, kind):
    r = random.Random(seed)
    p = []
    if kind == "twigs":
        for k in range(26):
            a, lean, l = r.uniform(0, 6.3), r.uniform(0.15, 0.75), r.uniform(0.55, 0.95)
            tip = Vector((math.cos(a) * lean * l, math.sin(a) * lean * l, l))
            mid = tip * 0.5 + Vector((r.uniform(-0.05, 0.05), r.uniform(-0.05, 0.05), 0.07))
            p.append(tube([tip * 0.02 - Vector((0, 0, 0.05)), mid, tip], [0.014, 0.01, 0.004], "bark", 4))
            if k % 2 == 0:
                p.append(ball(mid.lerp(tip, 0.6) + Vector((0, 0, 0.02)), r.uniform(0.04, 0.085), "snow", (1.3, 1.1, 0.6), 1))
        p.append(ball((0, 0, 0), 0.36, "snow", (1, 1, 0.35), 2))
    else:
        blobs = [ball((r.uniform(-0.3, 0.3), r.uniform(-0.25, 0.25), r.uniform(0.2, 0.42)), r.uniform(0.24, 0.36), "leaves", detail=2) for _ in range(6)]
        if kind == "hedge":
            blobs = [box((1.5, 0.55, 0.8), (0, 0, 0.38), "leaves", 0.12, segments=3)]
        o = remesh(blobs, 0.055, 1600, 2)
        for v in o.data.vertices:
            v.co += v.normal * r.uniform(-0.025, 0.045)
        cap = snow_on(o, 0.07, 0.11, 0.3, limit=0.4)
        p += [o, cap]
    return join(p, name, 55)


def fence(name, seed, missing=(), deep=1.0, rails=False):
    """2 m-lik panel, x boyunca; mərkəzi (0,0)."""
    r = random.Random(seed)
    p = []
    # Dirək iki ucdadır: qonşu panel yoxdursa (darvaza), tirlər havada qalmır. Qonşu varsa, dirəklər üst-üstə düşür.
    for x in (-0.95, 0.97):
        p.append(box((0.1, 0.1, 1.2), (x, 0, 0.55), "wood_old", 0.012))
        p.append(box((0.15, 0.15, 0.09 * deep), (x, 0, 1.19), "snow", 0.04, segments=3))
    for z in ([0.35, 0.65, 0.95] if rails else [0.3, 0.82]):
        p.append(box((2.0, 0.045, 0.09), (0, 0.03, z), "wood_old", 0.008, Matrix.Rotation(r.uniform(-0.012, 0.012), 4, "Y")))
        p.append(box((1.86, 0.06, 0.045 * deep), (0, 0.035, z + 0.06), "snow", 0.02, segments=3))
    if not rails:
        for k in range(12):
            if k in missing:
                continue
            x, h, lean = -0.8 + k * 0.158, r.uniform(0.98, 1.06), r.uniform(-0.03, 0.03)
            v = [(-0.05, 0.02), (0.05, 0.02), (0.05, h - 0.07), (0.0, h), (-0.05, h - 0.07)]
            m = Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(lean, 4, "Y")
            o = loft([[m @ Vector((a, -0.02, b)) for a, b in v], [m @ Vector((a, 0.005, b)) for a, b in v]], "wood_old")
            p.append(bevel(o, 0.005, 1))
            if r.random() < 0.8 * deep:
                p.append(ball(m @ Vector((0, -0.008, h - 0.012)), 0.05, "snow", (0.95, 0.5, 0.6), 1))
    p.append(box((2.0, 0.34, 0.16 * deep), (0, 0, 0.05), "snow", 0.075, segments=3))
    return join(p, name, 40)


def snow_cap(o, depth, floor, step=0.05):
    return snow_on(o, step, depth, floor)


def bin_(name, kind):
    p = []
    if kind == "wheelie":
        prof = [(0.02, 0.21, 0.23), (0.9, 0.28, 0.31)]
        p.append(bevel(loft([[Vector((a * w, b * d, z)) for a, b in ((1, 1), (-1, 1), (-1, -1), (1, -1))] for z, w, d in [(0.06, 0.21, 0.22), (0.92, 0.27, 0.3)]], "bin_green"), 0.03, 2))
        p.append(box((0.6, 0.68, 0.06), (0, -0.01, 0.955), "bin_green", 0.025, Matrix.Rotation(0.05, 4, "X"), 3))
        p.append(tube([(-0.22, 0.36, 0.93), (0.22, 0.36, 0.93)], 0.02, "bin_green", 8))
        for s in (-1, 1):
            p.append(tube([(s * 0.2, 0.25, 0.1), (s * 0.27, 0.25, 0.1)], 0.1, "rubber", 16))
            p.append(box((0.03, 0.03, 0.7), (s * 0.12, -0.262, 0.48), "bin_green", 0.01, Matrix.Rotation(-0.09, 4, "X")))
        top = 0.8
    elif kind == "can":
        rings = [(0.02, 0.24), (0.06, 0.25), (0.08, 0.235), (0.3, 0.25), (0.32, 0.262), (0.34, 0.25), (0.55, 0.262), (0.57, 0.275), (0.59, 0.262), (0.78, 0.275), (0.8, 0.29), (0.82, 0.28)]
        p.append(loft([[Vector((q * math.cos(a), q * math.sin(a), z)) for a in (2 * math.pi * k / 24 for k in range(24))] for z, q in rings], "steel"))
        lid = [(0.81, 0.305), (0.84, 0.305), (0.89, 0.2), (0.91, 0.03)]
        p.append(loft([[Vector((q * math.cos(a), q * math.sin(a), z)) for a in (2 * math.pi * k / 24 for k in range(24))] for z, q in lid], "steel"))
        p.append(tube([(-0.09, 0, 0.9), (-0.06, 0, 0.96), (0.06, 0, 0.96), (0.09, 0, 0.9)], 0.012, "iron", 8))
        for s in (-1, 1):
            p.append(tube([(s * 0.27, -0.08, 0.68), (s * 0.32, -0.05, 0.64), (s * 0.32, 0.05, 0.64), (s * 0.27, 0.08, 0.68)], 0.01, "iron", 6))
        top = 0.75
    else:
        for k in range(20):
            a = 2 * math.pi * k / 20
            p.append(box((0.055, 0.02, 0.72), (0.24 * math.cos(a), 0.24 * math.sin(a), 0.44), "wood", 0.006, Matrix.Rotation(a + math.pi / 2, 4, "Z")))
        for z in (0.12, 0.45, 0.8):
            p.append(loft([[Vector((q * math.cos(a), q * math.sin(a), h)) for a in (2 * math.pi * k / 24 for k in range(24))] for h, q in [(z - 0.025, 0.225), (z - 0.025, 0.262), (z + 0.025, 0.262), (z + 0.025, 0.225)]], "iron"))
        p.append(tube([(0, 0, 0.0), (0, 0, 0.1)], [0.2, 0.17], "iron", 20))
        p.append(tube([(0, 0, 0.74), (0, 0, 0.76)], 0.225, "plastic", 20))
        top = 0.7
    body = join(p, "body")
    return join([body, snow_cap(body, 0.1, top, 0.045)], name, 40)


def bench(name, kind):
    """Oturacağı -y tərəfə baxır, arxası +y-dədir; uzunluğu 1.5 m, dərinliyi 0.5 m."""
    p, metal = [], "iron"
    if kind == "log":
        p.append(tube([(-0.75, 0, 0.4), (0.75, 0, 0.4)], 0.17, "wood_old", 14))
        for s in (-1, 1):
            p.append(tube([(s * 0.5, -0.2, 0.14), (s * 0.5, 0.2, 0.14)], 0.14, "wood_old", 12))
    else:
        for k in range(4):
            p.append(box((1.5, 0.095, 0.035), (0, -0.2 + k * 0.115, 0.44), "wood", 0.01))
        tilt = Matrix.Rotation(-0.2, 4, "X")
        if kind == "classic":
            for k in range(3):
                p.append(box((1.5, 0.03, 0.095), (0, 0.2 + k * 0.026, 0.58 + k * 0.125), "wood", 0.01, tilt))
        for s in (-1, 1):
            x = s * 0.62
            if kind == "classic":
                p.append(tube([(x, -0.22, 0), (x, -0.21, 0.42), (x, 0.17, 0.41), (x, 0.24, 0)], 0.022, metal, 8))
                p.append(tube([(x, 0.16, 0.41), (x, 0.22, 0.6), (x, 0.28, 0.9)], 0.02, metal, 8))
                p.append(tube([(x, 0.22, 0.66), (x, -0.05, 0.68), (x, -0.22, 0.64), (x, -0.21, 0.42)], 0.018, metal, 8))
            else:
                p.append(box((0.2, 0.42, 0.42), (x * 0.9, -0.02, 0.21), "stone", 0.025))
    body = join(p, "body")
    return join([body, snow_cap(body, 0.12, 0.36, 0.05)], name, 40)


def icicles(name, seed, count, longest):
    """1 m-lik salxım, yuxarı kənarı z = 0-dadır, aşağı sallanır."""
    r = random.Random(seed)
    p = [box((1.0, 0.05, 0.035), (0, 0, -0.005), "ice", 0.016, segments=2)]
    for k in range(count):
        x = -0.47 + 0.94 * (k + r.uniform(0.2, 0.8)) / count
        l = longest * r.uniform(0.2, 1) ** 1.4 + 0.05
        w = 0.011 + l * 0.045
        y = r.uniform(-0.012, 0.012)
        p.append(tube([(x, y, 0.01), (x, y, -l * 0.15), (x + r.uniform(-0.006, 0.006), y, -l * 0.5), (x, y, -l * 0.8), (x, y, -l)],
                      [w * 1.5, w, w * 0.68, w * 0.35, 0.0015], "ice", 6))
    return join(p, name, 60)


if __name__ == "__main__":
    reset()
    groups = {
        "tree": [spruce("tree_a", 1, 5.2, 1.45, 8), spruce("tree_b", 2, 3.6, 1.15, 6), bare_tree("tree_c", 5, 5.0, "bark", 0.62),
                 bare_tree("tree_d", 9, 4.2, "bark", 0.85), bare_tree("tree_e", 14, 5.4, "birch", 0.45)],
        "bush": [bush("bush_a", 1, "twigs"), bush("bush_b", 2, "round"), bush("bush_c", 3, "hedge"), bush("bush_d", 8, "twigs")],
        "fence": [fence("fence_a", 1), fence("fence_b", 2, (4,), 1.3), fence("fence_c", 3, (8, 9), 0.8), fence("fence_d", 4, rails=True)],
        "bin": [bin_("bin_a", "wheelie"), bin_("bin_b", "can"), bin_("bin_c", "slats")],
        "bench": [bench("bench_a", "classic"), bench("bench_b", "stone"), bench("bench_c", "log")],
        "icicles": [icicles("icicles_a", 1, 9, 0.42), icicles("icicles_b", 2, 13, 0.28), icicles("icicles_c", 3, 6, 0.6), icicles("icicles_d", 4, 11, 0.18)],
    }
    for key, objects in groups.items():
        for o in objects:
            bake_ao(o, o.name, 256, {"tree": 0.8, "icicles": 0.1}.get(key, 0.4), floor=key != "icicles")
            export(o, o.name)
        if SHOTS:
            gap = {"tree": 3.4, "bush": 1.9, "fence": 2.1, "bin": 1.1, "bench": 1.9, "icicles": 1.2}[key]
            for i, o in enumerate(objects):
                o.location.x = (i - (len(objects) - 1) / 2) * gap
            span, z = gap * len(objects), {"tree": 2.4, "bush": 0.4, "fence": 0.6, "bin": 0.5, "bench": 0.4, "icicles": -0.2}[key]
            preview(objects, f"{SHOTS}/{key}", [((span * 0.25, -span * 1.25, z + span * 0.22), (0, 0, z))], size=(840, 420), lens=40)
