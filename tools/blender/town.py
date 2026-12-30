"""4-10-cu xəritələrin modelləri: xəstəxana, bazar, park, yanacaqdoldurma, köhnə şəhər, dağ kəndi, şəhər meydanı.
blender -b -P tools/blender/town.py -- [şəkil qovluğu və ya -] [yalnız bu modellər, vergüllə]
Binaların üzü +x-dədir (ön divar x = 0). Yazıları oyun qoyur (`StreetScene.signs`)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SHOTS = ARGS[0] if ARGS and ARGS[0] != "-" else None
ONLY = ARGS[1].split(",") if len(ARGS) > 1 else None
RY = lambda a: Matrix.Rotation(a, 4, "Y")
RX = lambda a: Matrix.Rotation(a, 4, "X")
RZ = lambda a: Matrix.Rotation(a, 4, "Z")


def pane(y, z, w, h, lit, frame="trim", bars=1, x=0.0):
    """Divardakı pəncərə: çərçivə, tir, altlığında qar."""
    p = [box((0.03, w, h), (x, y, z), lit)]
    for s in (-1, 1):
        p.append(box((0.08, 0.06, h + 0.12), (x + 0.03, y + s * (w / 2 + 0.02), z), frame, 0.01))
        p.append(box((0.09, w + 0.14, 0.07), (x + 0.035, y, z + s * (h / 2 + 0.02)), frame, 0.01))
    for k in range(bars):
        p.append(box((0.04, 0.035, h), (x + 0.03, y - w / 2 + w * (k + 1) / (bars + 1), z), frame))
    p.append(box((0.13, w + 0.1, 0.06), (x + 0.06, y, z - h / 2 + 0.035), "snow", 0.028, segments=3))
    return p


def ring(cx, cy, z, r, n=24, a0=0.0):
    return [Vector((cx + r * math.cos(a0 + 2 * math.pi * k / n), cy + r * math.sin(a0 + 2 * math.pi * k / n), z)) for k in range(n)]


def turned(profile, material, n=24, at=(0, 0)):
    """Fırlanma cismi: profile = [(z, radius)]."""
    return loft([ring(at[0], at[1], z, r, n) for z, r in profile], material)


def hospital():
    """12 m, üç mərtəbə, ağ fasad. Giriş ortadadır, talvarı ayrıca modeldir."""
    L, D, H = 12.0, 7.0, 7.6
    r = random.Random(4)
    p = [box((D, L, H), (-D / 2 - 0.02, 0, H / 2), "plaster_white"), box((0.12, L, 0.6), (0.02, 0, 0.3), "stone", 0.02)]
    for z in (3.0, 5.3):
        p.append(box((0.09, L, 0.22), (0.03, 0, z), "sign_teal", 0.02))
    for f, z in enumerate((1.75, 4.15, 6.4)):
        for y in (-5.0, -3.6, -2.2, -0.75, 0.75, 2.2, 3.6, 5.0):
            if f == 0 and abs(y) < 2.6:
                continue
            p += pane(y, z, 1.05, 1.35, "curtain" if r.random() < 0.55 else "glass", bars=1)
    # Geniş şüşə giriş.
    p.append(box((0.04, 3.9, 2.4), (0.0, 0, 1.25), "curtain"))
    for y in (-1.95, -1.0, 0, 1.0, 1.95):
        p.append(box((0.1, 0.07, 2.5), (0.04, y, 1.25), "steel", 0.01))
    for z in (0.12, 2.02, 2.5):
        p.append(box((0.1, 4.0, 0.07), (0.04, 0, z), "steel", 0.01))
    for s in (-1, 1):
        p.append(tube([(0.13, s * 0.14, 0.8), (0.13, s * 0.14, 1.5)], 0.016, "steel", 8))
    p.append(box((0.09, 4.9, 0.72), (0.09, 0, 5.32), "sign_blue", 0.02))
    p.append(box((0.4, L + 0.1, 0.45), (-0.1, 0, H + 0.12), "trim", 0.02))
    p.append(box((0.5, L + 0.2, 0.2), (-0.1, 0, H + 0.42), "snow", 0.09, segments=4))
    p.append(box((D - 0.4, L - 0.2, 0.24), (-D / 2, 0, H + 0.1), "snow", 0.05))
    for y in (-3, 2.4):
        p.append(box((1.3, 1.6, 0.9), (-2.5, y, H + 0.5), "steel", 0.04))
        p.append(box((1.4, 1.7, 0.18), (-2.5, y, H + 1.0), "snow", 0.08, segments=4))
    return join(p, "hospital", 32)


def porch():
    """Xəstəxananın girişindəki talvar: 3.4 m qabağa çıxır, sütunları ayrıcadır."""
    p = [box((3.5, 5.6, 0.22), (1.72, 0, 3.12), "trim", 0.03), box((0.05, 5.62, 0.34), (3.48, 0, 3.12), "sign_red", 0.01)]
    for x in (0.9, 2.5):
        for y in (-1.6, 1.6):
            p.append(box((0.5, 1.1, 0.03), (x, y, 3.0), "bulb", 0.01))
    p.append(box((3.5, 5.6, 0.26), (1.72, 0, 3.34), "snow", 0.12, segments=5))
    r = random.Random(1)
    for k in range(18):
        y, l = -2.7 + k * 0.32, r.uniform(0.06, 0.24)
        p.append(tube([(3.46, y, 2.97), (3.46, y, 2.97 - l * 0.6), (3.46, y, 2.97 - l)], [0.02, 0.012, 0.001], "ice", 6))
    return join(p, "porch", 38)


def column():
    p = [box((0.36, 0.36, 0.3), (0, 0, 0.15), "stone", 0.03), tube([(0, 0, 0.25), (0, 0, 3.05)], 0.13, "trim", 18), ball((0, 0, 0.02), 0.36, "snow", (1, 1, 0.45), 3)]
    p.append(tube([(0, 0, 0.8), (0, 0, 1.15)], 0.134, "sign_red", 18, False))
    return join(p, "column", 40)


def ambulance():
    """2.0 (x) x 5.0 (y), burnu -y-də (oyunda +z). Üstü qarlı."""
    W = 0.96
    prof = [(-2.45, 0.42), (-2.47, 0.82), (-2.3, 1.02), (-1.78, 1.16), (-1.22, 1.86), (-1.0, 2.0), (2.4, 2.0), (2.46, 1.9), (2.46, 0.42)]
    p = [bevel(loft([[Vector((-W, y, z)) for y, z in prof], [Vector((W, y, z)) for y, z in prof]], "trim"), 0.05, 3)]
    # Ön şüşə, yan şüşələr, işıqlar.
    a = math.atan2(0.70, 0.56)
    p.append(box((1.62, 0.8, 0.02), (0, -1.51, 1.525), "glass", 0.01, RX(a)))
    for s in (-1, 1):
        side = [(-1.42, 1.18), (-1.06, 1.72), (-0.5, 1.72), (-0.5, 1.18)]
        p.append(loft([[Vector((s * (W + 0.002), y, z)) for y, z in side], [Vector((s * (W + 0.012), y, z)) for y, z in side]], "glass"))
        p.append(box((0.012, 1.0, 0.45), (s * (W + 0.004), 1.4, 1.5), "glass", 0.004))
        p.append(box((0.014, 4.6, 0.16), (s * (W + 0.004), 0.1, 0.98), "sign_red", 0.002))
        p.append(box((0.014, 3.0, 0.05), (s * (W + 0.004), 0.8, 1.12), "paint_orange", 0.002))
        p.append(box((0.3, 0.05, 0.16), (s * 0.7, -2.46, 0.86), "headlight", 0.02))
        p.append(box((0.12, 0.04, 0.34), (s * 0.84, 2.46, 1.0), "taillight", 0.01))
        p.append(box((0.16, 0.1, 0.24), (s * 1.06, -1.1, 1.28), "plastic", 0.03))
        for y in (-1.6, 1.55):
            p.append(tube([(s * 0.76, y, 0.36), (s * 0.985, y, 0.36)], 0.36, "rubber", 24))
            p.append(tube([(s * 0.96, y, 0.36), (s * 0.995, y, 0.36)], 0.2, "steel", 16))
    p.append(box((1.86, 0.16, 0.26), (0, -2.45, 0.5), "plastic", 0.04))
    p.append(box((1.86, 0.12, 0.22), (0, 2.45, 0.48), "plastic", 0.04))
    p.append(box((1.1, 0.03, 0.2), (0, -2.475, 0.84), "plastic", 0.01))
    p.append(box((0.02, 0.02, 1.3), (0, 2.47, 1.2), "plastic"))
    # Mavi sayrışan işıqlar və dam qarı.
    p.append(box((1.3, 0.26, 0.1), (0, -0.78, 2.05), "plastic", 0.02))
    for s in (-1, 1):
        p.append(box((0.5, 0.24, 0.16), (s * 0.38, -0.78, 2.14), "screen", 0.05, segments=3))
    p.append(box((1.86, 2.95, 0.2), (0, 0.92, 2.08), "snow", 0.09, segments=4))
    p.append(box((1.5, 0.46, 0.09), (0, -2.0, 1.13), "snow", 0.04, RX(0.26), 4))
    return join(p, "ambulance", 34)


def fruit(p, r, x0, x1, y0, y1, z, size, material):
    nx, ny = max(int((x1 - x0) / (size * 1.9)), 1), max(int((y1 - y0) / (size * 1.9)), 1)
    for i in range(nx):
        for j in range(ny):
            p.append(ball((x0 + (i + 0.5) * (x1 - x0) / nx, y0 + (j + 0.5) * (y1 - y0) / ny, z + r.uniform(0, size * 0.7)), size, material, detail=2))


def stall(name, seed, cloth):
    """Bazar piştaxtası 1.2 (x) x 2.5 (y), üzü +x."""
    r = random.Random(seed)
    p = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.append(box((0.07, 0.07, 2.25 if sx > 0 else 2.55), (sx * 0.52, sy * 1.17, 1.125 if sx > 0 else 1.275), "wood_old", 0.008))
    p.append(box((1.0, 2.4, 0.05), (0.02, 0, 0.82), "wood", 0.008))
    for k in range(5):
        p.append(box((0.03, 2.36, 0.13), (0.52, 0, 0.14 + k * 0.145), "wood", 0.006))
    goods = [("paint_orange", 0.05), ("paint_red", 0.045), ("leaves", 0.075), ("paint_amber", 0.05), ("cloth_red", 0.04)]
    r.shuffle(goods)
    for k in range(4):
        y = -0.9 + k * 0.6
        tilt = RY(0.22)
        q = [box((0.62, 0.52, 0.03), (0, 0, 0), "wood_old")]
        for s in (-1, 1):
            q += [box((0.62, 0.02, 0.12), (0, s * 0.26, 0.05), "wood", 0.004), box((0.02, 0.52, 0.12), (s * 0.31, 0, 0.05), "wood", 0.004)]
        fruit(q, r, -0.28, 0.28, -0.23, 0.23, 0.05, goods[k][1], goods[k][0])
        for o in q:
            o.data.transform(Matrix.Translation((0.14, y, 0.93)) @ tilt)
        p += q
    # Zolaqlı talvar və üstünün qarı.
    n, W = 9, 2.72
    x0, z0, x1, z1 = -0.62, 2.62, 0.92, 2.16
    for k in range(n):
        a, b = -W / 2 + k * W / n, -W / 2 + (k + 1) * W / n
        prof = [(x0, z0), (x1, z1), (x1, z1 - 0.2), (x1 - 0.02, z1 - 0.2), (x1 - 0.02, z1 - 0.03), (x0, z0 - 0.03)]
        p.append(loft([[Vector((x, y, z)) for x, z in prof] for y in (a, b)], cloth if k % 2 == 0 else "cloth_cream"))
    ang = math.atan2(z0 - z1, x1 - x0)
    p.append(box((1.5, W - 0.06, 0.16), ((x0 + x1) / 2 - 0.02, 0, (z0 + z1) / 2 + 0.07), "snow", 0.075, RY(ang), 4))
    # Asılmış lampa, yerdə yeşiklər.
    for y in (-0.7, 0.7):
        p += [tube([(0.45, y, 2.24), (0.45, y, 1.98)], 0.008, "iron", 5), ball((0.45, y, 1.95), 0.055, "bulb", detail=3)]
    for y, z in ((-0.95, 0.0), (0.85, 0.0)):
        p.append(ball((0.0, y, 0.02), 0.45, "snow", (1.25, 0.8, 0.28), 3))
    return join(p, name, 38)


def market_gate():
    """Bazarın darvazası: üzü +x, 7.4 m, lövhəsi z = 3.55."""
    p = []
    for s in (-1, 1):
        p.append(box((0.45, 0.45, 3.3), (0, s * 3.5, 1.65), "brick", 0.02))
        p.append(box((0.56, 0.56, 0.14), (0, s * 3.5, 3.36), "trim", 0.02))
        p.append(box((0.6, 0.6, 0.18), (0, s * 3.5, 3.5), "snow", 0.08, segments=4))
    pts = [Vector((0, -3.4 + 6.8 * k / 20, 3.3 + 0.75 * math.sin(math.pi * k / 20))) for k in range(21)]
    p.append(tube(pts, 0.05, "iron", 8))
    p.append(tube([Vector((q.x, q.y, 3.1)) for q in pts], 0.04, "iron", 8))
    for k in range(2, 19):
        p.append(tube([pts[k], (0, pts[k].y, 3.1)], 0.015, "iron", 5))
    p.append(box((0.1, 3.3, 0.72), (0.06, 0, 3.56), "wood", 0.02))
    p.append(box((0.03, 3.14, 0.58), (0.12, 0, 3.56), "sign_red", 0.01))
    p.append(box((0.22, 3.4, 0.13), (0.05, 0, 3.97), "snow", 0.06, segments=4))
    for k in range(15):
        y = -3.2 + k * 6.4 / 14
        p.append(ball((0.06, y, 3.02 - 0.12 * abs(math.sin(k * math.pi / 2.0))), 0.045, "bulb"))
    return join(p, "market_gate", 38)


def gazebo():
    """Səkkizguşəli köşk, eni 2.6 m."""
    p, n, R = [], 8, 1.2
    c = lambda k, r, z: Vector((r * math.cos(math.pi / 8 + 2 * math.pi * k / n), r * math.sin(math.pi / 8 + 2 * math.pi * k / n), z))
    p.append(loft([[c(k, 1.34, z) for k in range(n)] for z in (0, 0.24)], "wood_old"))
    for k in range(n):
        p.append(tube([c(k, R, 0.2), c(k, R, 2.45)], 0.055, "trim", 10))
        if k not in (5, 6):
            a, b = c(k, R, 0), c(k + 1, R, 0)
            for z in (0.42, 0.98):
                p.append(tube([a + Vector((0, 0, z)), b + Vector((0, 0, z))], 0.03, "trim", 8))
            for t in (0.2, 0.4, 0.6, 0.8):
                q = a.lerp(b, t)
                p.append(tube([q + Vector((0, 0, 0.42)), q + Vector((0, 0, 0.98))], 0.016, "trim", 6))
        a, b = c(k, R, 2.4), c(k + 1, R, 2.4)
        p.append(tube([a, a.lerp(b, 0.5) + Vector((0, 0, 0.1)), b], 0.035, "trim", 8))
    p.append(loft([[c(k, r, z) for k in range(n)] for r, z in ((1.5, 2.46), (1.5, 2.52), (0.8, 2.98), (0.12, 3.38))], "roof"))
    p.append(loft([[c(k, r, z) for k in range(n)] for r, z in ((1.48, 2.52), (1.54, 2.6), (1.4, 2.72), (0.85, 3.1), (0.2, 3.5), (0.05, 3.54))], "snow"))
    p += [tube([(0, 0, 3.4), (0, 0, 3.8)], [0.05, 0.02], "iron", 8), ball((0, 0, 2.3), 0.09, "bulb", detail=3), tube([(0, 0, 2.38), (0, 0, 2.9)], 0.01, "iron", 5)]
    return join(p, "gazebo", 38)


def fuel_shop():
    """Yanacaqdoldurmanın dükanı: 9.6 m, şüşə fasad, lövhə z = 3.05."""
    L, D, H = 9.6, 4.2, 3.4
    r = random.Random(7)
    p = [box((D, L, H), (-D / 2 - 0.05, 0, H / 2), "siding"), box((0.14, L, 0.35), (0.0, 0, 0.175), "stone", 0.02)]
    p.append(box((0.03, 6.6, 2.1), (0.0, -0.9, 1.42), "window"))
    for k in range(6):
        p.append(box((0.1, 0.08, 2.2), (0.03, -4.2 + k * 1.32, 1.42), "steel", 0.01))
    for z in (0.36, 2.5):
        p.append(box((0.1, 6.7, 0.08), (0.03, -0.9, z), "steel", 0.01))
    # Rəflərdəki malların kölgəsi vitrində.
    for y in (-3.6, -2.2, 1.0, 1.8):
        for z in (0.75, 1.2, 1.65):
            p.append(box((0.03, 1.0, 0.03), (0.02, y, z), "wood_old"))
            for k in range(6):
                h = r.uniform(0.14, 0.3)
                p.append(box((0.03, 0.11, h), (0.022, y - 0.42 + k * 0.165, z + h / 2), r.choice(["paint_red", "paint_teal", "paint_orange", "sign_blue", "leaves"]), 0.004))
    p.append(box((0.06, 0.95, 2.15), (0.05, -0.3, 1.1), "door_b", 0.01))
    p.append(box((0.03, 0.72, 1.7), (0.085, -0.3, 1.25), "curtain"))
    p += pane(3.7, 1.7, 1.1, 0.9, "curtain")
    p.append(box((0.16, L + 0.1, 0.72), (0.05, 0, 3.05), "sign_blue", 0.02))
    p.append(box((0.18, L + 0.12, 0.1), (0.05, 0, 2.7), "sign_red", 0.01))
    p.append(box((D + 0.4, L + 0.3, 0.3), (-D / 2 + 0.05, 0, H + 0.15), "snow", 0.13, segments=5))
    return join(p, "fuel_shop", 34)


def pumps():
    """Ada 0.9 (x) x 6.0 (y): iki nasos və talvarın iki sütunu."""
    p = [bevel(loft([ring(0, 2.55, z, 0.44, 24) for z in (0, 0.16)], "stone"), 0.02, 2), bevel(loft([ring(0, -2.55, z, 0.44, 24) for z in (0, 0.16)], "stone"), 0.02, 2), box((0.88, 5.1, 0.16), (0, 0, 0.08), "stone", 0.02)]
    for s in (-1, 1):
        y = s * 1.05
        p.append(box((0.52, 0.8, 1.7), (0, y, 1.0), "trim", 0.05, segments=3))
        p.append(box((0.54, 0.82, 0.4), (0, y, 0.38), "sign_red", 0.03))
        p.append(box((0.56, 0.84, 0.24), (0, y, 1.94), "sign_blue", 0.05, segments=3))
        p.append(box((0.6, 0.88, 0.14), (0, y, 2.1), "snow", 0.065, segments=4))
        for f in (-1, 1):
            p.append(box((0.02, 0.56, 0.36), (f * 0.262, y, 1.52), "plastic", 0.004))
            p.append(box((0.02, 0.44, 0.12), (f * 0.27, y, 1.58), "screen", 0.003))
            for k in (-1, 1):
                yy = y + k * 0.3
                p.append(box((0.07, 0.07, 0.24), (f * 0.29, yy, 1.05), "rubber", 0.02))
                hose = [(f * 0.3, yy, 1.12), (f * 0.42, yy, 0.8), (f * 0.38, yy + k * 0.06, 0.42), (f * 0.3, yy + k * 0.1, 0.7), (f * 0.27, yy + k * 0.1, 1.3)]
                p.append(tube(hose, 0.016, "rubber", 6))
        p.append(tube([(0, s * 2.45, 0.1), (0, s * 2.45, 3.95)], 0.13, "steel", 16))
        p.append(tube([(0, s * 2.45, 0.3), (0, s * 2.45, 1.0)], 0.137, "paint_amber", 16, False))
        p.append(ball((0, s * 2.7, 0.14), 0.3, "snow", (1, 1, 0.35), 3))
    return join(p, "pumps", 38)


def canopy():
    """Nasosların üstündəki talvar 6.2 (x) x 8.0 (y), altı z = 3.9, işıqlı panellərlə."""
    p = [box((6.2, 8.0, 0.5), (0, 0, 4.2), "trim", 0.03)]
    for s in (-1, 1):
        p += [box((0.05, 8.04, 0.42), (s * 3.11, 0, 4.24), "sign_blue", 0.01), box((0.06, 8.06, 0.09), (s * 3.11, 0, 4.0), "sign_red", 0.005)]
        p += [box((6.26, 0.05, 0.42), (0, s * 4.01, 4.24), "sign_blue", 0.01), box((6.28, 0.06, 0.09), (0, s * 4.01, 4.0), "sign_red", 0.005)]
        for y in (-2.7, 0, 2.7):
            p.append(box((0.8, 1.2, 0.03), (s * 1.6, y, 3.945), "bulb", 0.01))
    p.append(box((6.1, 7.9, 0.32), (0, 0, 4.56), "snow", 0.15, segments=5))
    r = random.Random(2)
    for k in range(20):
        y, l = -3.8 + k * 0.4, r.uniform(0.05, 0.25)
        for s in (-1, 1):
            p.append(tube([(s * 3.1, y, 3.97), (s * 3.1, y, 3.97 - l * 0.6), (s * 3.1, y, 3.97 - l)], [0.02, 0.012, 0.001], "ice", 5))
    return join(p, "canopy", 36)


def totem():
    """Qiymət lövhəsi: 0.8 (x) x 0.5 (y), 3.7 m, üzü -y (oyunda +z)."""
    p = [box((0.8, 0.5, 0.3), (0, 0, 0.15), "stone", 0.04), box((0.72, 0.26, 3.4), (0, 0, 1.9), "sign_blue", 0.04)]
    p.append(box((0.74, 0.28, 0.5), (0, 0, 3.3), "sign_red", 0.03))
    for k in range(3):
        for s in (-1, 1):
            p.append(box((0.6, 0.02, 0.38), (0, s * 0.135, 2.72 - k * 0.52), "plastic", 0.008))
    p += [box((0.8, 0.34, 0.18), (0, 0, 3.68), "snow", 0.08, segments=4), ball((0, 0, 0.1), 0.55, "snow", (1.1, 0.8, 0.4), 3)]
    return join(p, "totem", 38)


def house_stone(name, seed, door_y, balcony_y):
    """Köhnə şəhərin daş evi: 9.8 m, iki mərtəbə, tağlı qapı, küçənin üstünə çıxan ağac eyvan."""
    L, D, H = 9.8, 5.0, 5.4
    r = random.Random(seed)
    p = [box((D, L, H), (-D / 2, 0, H / 2), "limestone"), box((0.1, L, 0.45), (0.01, 0, 0.225), "stone", 0.03)]
    # Üzdən bir az çıxan iri daşlar.
    for k in range(46):
        y, z = r.uniform(-L / 2 + 0.4, L / 2 - 0.4), 0.6 + 0.4 * r.randrange(12)
        if abs(y - balcony_y) < 1.8 and z > 2.5 or abs(y - door_y) < 1.3 and z < 2.9:
            continue
        # Pəncərənin üstünə düşmür.
        if any(abs(y - q) < 0.95 for q in (-3.9, -2.2, 0.0, 2.2, 3.9)) and (1.0 < z < 2.6 or 3.2 < z < 5.0):
            continue
        p.append(box((0.07, r.uniform(0.45, 0.8), 0.36), (0.0, y, z), "limestone", 0.03))
    p.append(box((0.16, L, 0.14), (0.02, 0, 2.95), "limestone", 0.04))

    def arch(y, w, h, m, x, d, out=0.0):
        pts = [(y - w / 2 - out, 0.0), (y + w / 2 + out, 0.0)]
        rad = w / 2 + out
        pts += [(y + rad * math.cos(a), h - w / 2 + rad * math.sin(a)) for a in (math.pi * k / 14 for k in range(15))]
        return loft([[Vector((x, a, b)) for a, b in pts], [Vector((x + d, a, b)) for a, b in pts]], m)
    p += [arch(door_y, 1.15, 2.35, "limestone", 0.0, 0.1, 0.24), arch(door_y, 1.15, 2.35, "door_b", 0.08, 0.05)]
    for z in (0.5, 1.0, 1.5):
        p.append(box((0.03, 1.05, 0.06), (0.14, door_y, z), "iron", 0.008))
    p.append(tube([(0.15, door_y + 0.06, 1.1), (0.15, door_y + 0.06, 1.24)], 0.03, "gold", 8))
    p.append(tube([(0.135, door_y, 0.05), (0.135, door_y, 1.8)], 0.012, "iron", 5))
    for y in (-3.9, -2.2, 0.0, 2.2, 3.9):
        if abs(y - door_y) > 1.2:
            p += pane(y, 1.75, 0.62, 0.95, "curtain" if r.random() < 0.6 else "glass", "wood", 1)
            p.append(box((0.05, 0.62, 0.02), (0.09, y, 1.75), "iron"))
        if abs(y - balcony_y) > 1.7:
            p += pane(y, 4.1, 0.75, 1.15, "curtain" if r.random() < 0.5 else "glass", "wood", 1)
    # Bakı eyvanı: şüşəbəndli, oyma dirsəkli.
    w, x1 = 2.5, 0.85
    p.append(box((x1, w, 0.12), (x1 / 2, balcony_y, 3.12), "wood", 0.02))
    p.append(box((x1, w, 0.95), (x1 / 2, balcony_y, 3.62), "wood", 0.015))
    p.append(box((x1 - 0.06, w - 0.08, 1.0), (x1 / 2 - 0.02, balcony_y, 4.55), "curtain"))
    for k in range(6):
        y = balcony_y - w / 2 + 0.04 + k * (w - 0.08) / 5
        p.append(box((0.07, 0.07, 1.95), (x1 - 0.02, y, 4.1), "wood", 0.01))
        if k < 5:
            p.append(box((0.03, 0.34, 0.6), (x1 + 0.008, y + 0.24, 3.62), "wood_old", 0.01))
    for z in (4.1, 4.62, 5.08):
        p.append(box((0.06, w, 0.06), (x1 - 0.02, balcony_y, z), "wood", 0.01))
    for s in (-1, 1):
        p.append(tube([(0.02, balcony_y + s * 1.05, 2.35), (0.35, balcony_y + s * 1.05, 2.62), (0.72, balcony_y + s * 1.05, 3.08)], 0.06, "wood", 8))
    p.append(box((x1 + 0.2, w + 0.2, 0.1), (x1 / 2 + 0.05, balcony_y, 5.18), "wood_old", 0.02))
    p.append(box((x1 + 0.24, w + 0.24, 0.2), (x1 / 2 + 0.05, balcony_y, 5.32), "snow", 0.09, segments=4))
    # Yastı dam və qarı.
    p.append(box((0.5, L, 0.3), (-0.2, 0, H + 0.1), "limestone", 0.04))
    p.append(box((0.6, L + 0.04, 0.2), (-0.2, 0, H + 0.33), "snow", 0.09, segments=4))
    p.append(box((D - 0.4, L - 0.1, 0.26), (-D / 2 - 0.15, 0, H + 0.1), "snow", 0.06))
    for y in (-1.5, 3.2):
        p.append(turned([(H, 0.3), (H + 0.7, 0.3), (H + 0.72, 0.36), (H + 0.85, 0.36), (H + 1.05, 0.1)], "limestone", 14, (-2.2, y)))
    # Divar fənəri.
    f = door_y + (1.15 if door_y < 3 else -1.15)
    p += [tube([(0, f, 2.75), (0.3, f, 2.8), (0.3, f, 2.68)], 0.016, "iron", 6), turned([(2.36, 0.05), (2.4, 0.08), (2.64, 0.11), (2.7, 0.03)], "bulb", 6, (0.3, f))]
    return join(p, name, 34)


def arch_top():
    """Köhnə şəhərin tağı: 6 m (y) enində, 1 m (x) dərinliyində, z = 2.3-dən yuxarı. Dirəkləri `pier`-dir."""
    n, W, R = 18, 3.0, 1.3
    inner = [(R * math.cos(math.pi * k / n), 2.35 + 0.95 * math.sin(math.pi * k / n)) for k in range(n + 1)]
    outline = [(W, 2.3), (W, 4.3), (-W, 4.3), (-W, 2.3)] + [(a, b) for a, b in inner[::-1]]
    o = loft([[Vector((x, a, b)) for a, b in outline] for x in (-0.5, 0.5)], "limestone")
    p = [o]
    for s in (-1, 1):
        for k in range(9):
            a = math.pi * (k + 0.5) / 9
            p.append(box((0.08, 0.36, 0.42), (s * 0.5, 1.5 * math.cos(a), 2.35 + 1.13 * math.sin(a)), "limestone", 0.04, RX(a - math.pi / 2)))
    for k in range(5):
        p.append(box((1.0, 0.7, 0.4), (0, -2.6 + k * 1.3, 4.5), "limestone", 0.04))
        p.append(box((1.06, 0.76, 0.18), (0, -2.6 + k * 1.3, 4.76), "snow", 0.08, segments=4))
    p.append(box((1.0, 6.0, 0.14), (0, 0, 4.34), "snow", 0.06, segments=3))
    p += [tube([(0, 0, 3.3), (0, 0, 3.05)], 0.012, "iron", 5), turned([(2.72, 0.05), (2.77, 0.1), (3.0, 0.14), (3.07, 0.03)], "bulb", 6)]
    return join(p, "arch_top", 34)


def pier():
    """Tağın dirəyi: 1.0 (x) x 1.7 (y) x 2.35."""
    r = random.Random(3)
    p = [box((0.98, 1.68, 2.34), (0, 0, 1.17), "limestone")]
    for row in range(6):
        off = 0.0 if row % 2 else 0.28
        for k in range(4):
            y = -0.84 + off + k * 0.56
            if y > 0.8:
                continue
            w = min(0.54, 0.84 - y)
            p.append(box((1.04, w, 0.36), (0, y + w / 2, 0.2 + row * 0.39), "limestone", 0.035))
    p += [ball((0, 0.6, 0.02), 0.5, "snow", (1.2, 0.8, 0.3), 3), ball((0.1, -0.7, 0.02), 0.45, "snow", (1.3, 0.7, 0.3), 3)]
    return join(p, "pier", 34)


def well():
    """Daş quyu, diametri 1.2 m, üstü damlı."""
    p = []
    for row in range(3):
        for k in range(11):
            a = 2 * math.pi * (k + 0.5 * (row % 2)) / 11
            p.append(box((0.2, 0.31, 0.24), (0.48 * math.cos(a), 0.48 * math.sin(a), 0.13 + row * 0.25), "limestone", 0.04, RZ(a)))
    p.append(loft([ring(0, 0, z, 0.4) for z in (0.05, 0.6)], "wood_old"))
    for s in (-1, 1):
        p.append(box((0.09, 0.09, 1.95), (0, s * 0.52, 0.98), "wood_old", 0.01))
        p.append(box((0.62, 1.4, 0.05), (s * 0.24, 0, 2.02), "wood", 0.01, RY(s * 0.62)))
        p.append(box((0.62, 1.42, 0.15), (s * 0.26, 0, 2.11), "snow", 0.07, RY(s * 0.62), 4))
    p += [tube([(0, -0.62, 1.45), (0, 0.72, 1.45)], 0.055, "wood", 10), tube([(0, 0, 1.45), (0, 0, 0.98)], 0.012, "cloth_cream", 5)]
    p.append(turned([(0.72, 0.1), (0.98, 0.13)], "wood_old", 14))
    p += [ball((0.44 * math.cos(a), 0.44 * math.sin(a), 0.78), 0.16, "snow", (1.1, 1.1, 0.4), 3) for a in (0.5, 1.6, 2.9, 4.2, 5.4)]
    return join(p, "well", 38)


def chalet(name, seed, wall):
    """Dağ evi: 5.2 m (y), dərinliyi 4.6 m, dik dam, daş özülü yamaca girir (z = -0.9-a qədər)."""
    L, D, H = 5.2, 4.6, 2.7
    r = random.Random(seed)
    p = [box((D + 0.1, L + 0.1, 1.5), (-D / 2, 0, -0.15), "limestone", 0.04)]
    for k in range(9):
        p.append(tube([(0.0, -L / 2 - 0.12, 0.72 + k * 0.23), (0.0, L / 2 + 0.12, 0.72 + k * 0.23)], 0.125, wall, 10))
        for s in (-1, 1):
            p.append(tube([(0.12, s * L / 2, 0.84 + k * 0.23), (-D, s * L / 2, 0.84 + k * 0.23)], 0.12, wall, 10))
    p.append(box((D - 0.1, L - 0.1, H - 0.4), (-D / 2, 0, 1.75), wall))
    # Dam tili y boyuncadır: yamacı küçəyə baxır.
    ang, ridge = 0.72, 4.75
    half = D / 2 + 0.55
    for s in (-1, 1):
        c = Vector((-D / 2 + s * half / 2, 0, ridge - math.tan(ang) * half / 2))
        l = half / math.cos(ang)
        p.append(box((l, L + 1.0, 0.1), c, "wood_old", 0.01, RY(s * ang)))
        n = Vector((s * math.sin(ang), 0, math.cos(ang)))
        p.append(box((l + 0.06, L + 1.06, 0.34), c + n * 0.2, "snow", 0.16, RY(s * ang), 5))
    p.append(tube([(-D / 2, -L / 2 - 0.5, ridge + 0.2), (-D / 2, L / 2 + 0.5, ridge + 0.2)], 0.24, "snow", 12))
    for s in (-1, 1):
        tri = [(-D, 2.8), (0, 2.8), (-D / 2, ridge - 0.05)]
        p.append(loft([[Vector((x, s * (L / 2 - 0.05), z)) for x, z in tri], [Vector((x, s * (L / 2 + 0.03), z)) for x, z in tri]], wall))
    p.append(box((0.1, 0.95, 2.0), (0.12, 1.45, 1.6), "door_a", 0.02))
    p.append(box((0.5, 1.3, 0.18), (0.3, 1.45, 0.5), "stone", 0.03))
    p.append(box((0.5, 1.3, 0.1), (0.3, 1.45, 0.63), "snow", 0.045, segments=3))
    for y in (-1.5, 0.1):
        p += pane(y, 1.75, 0.85, 0.85, "window" if y < 0 else "curtain", "trim", 1, 0.11)
        for s in (-1, 1):
            p.append(box((0.04, 0.3, 0.95), (0.16, y + s * 0.62, 1.75), "door_b", 0.01))
    p.append(box((0.6, 0.6, 1.7), (-D / 2 - 0.7, -1.2, 4.6), "limestone", 0.04))
    p.append(box((0.7, 0.7, 0.2), (-D / 2 - 0.7, -1.2, 5.5), "snow", 0.09, segments=4))
    for k in range(16):
        y, l = -2.9 + k * 0.38 + r.uniform(-0.1, 0.1), r.uniform(0.1, 0.45)
        x, z = 0.52, ridge - math.tan(ang) * half + 0.02
        p.append(tube([(x, y, z), (x, y, z - l * 0.6), (x, y, z - l)], [0.026, 0.015, 0.001], "ice", 6))
    p += [tube([(0.1, 2.15, 2.2), (0.32, 2.15, 2.2)], 0.014, "iron", 6), turned([(1.9, 0.05), (1.95, 0.08), (2.12, 0.1), (2.18, 0.03)], "bulb", 6, (0.32, 2.15))]
    return join(p, name, 36)


def woodpile():
    """Odun qalağı 0.6 (x) x 1.8 (y)."""
    p, r = [], random.Random(6)
    for row in range(6):
        for k in range(10 - row % 2):
            y, q = -0.8 + 0.09 * (row % 2) + k * 0.178, r.uniform(0.075, 0.092)
            p.append(tube([(-0.27 + r.uniform(-0.03, 0.03), y, 0.09 + row * 0.158), (0.27 + r.uniform(-0.03, 0.03), y, 0.09 + row * 0.158)], q, "bark", 9))
            p.append(tube([(0.255, y, 0.09 + row * 0.158), (0.305, y, 0.09 + row * 0.158)], q * 0.86, "bread", 9))
    for s in (-1, 1):
        p.append(box((0.07, 0.07, 1.15), (0, s * 0.9, 0.57), "wood_old", 0.01))
    p.append(box((0.68, 1.86, 0.2), (0, 0, 1.06), "snow", 0.09, segments=4))
    p.append(ball((0.1, 0, 0.0), 0.5, "snow", (0.9, 1.7, 0.22), 3))
    return join(p, "woodpile", 38)


def peaks():
    """Uzaq dağlar: x boyunca 90 m, z-ə qədər 30 m."""
    r = random.Random(9)
    nx, ny = 220, 34
    tops = [(-36, 17, 11), (-23, 25, 12), (-9, 19, 9), (3, 29, 13), (17, 21, 10), (29, 26, 12), (41, 18, 11)]
    v, f = [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            x, y = -45 + 90 * i / nx, 16 * j / ny
            h = max(t * max(0.0, 1 - math.hypot((x - c) / w, (y - 13) / 13)) for c, t, w in tops)
            ridge = abs(math.sin(x * 0.55 + y * 0.35)) * 2.2 + abs(math.sin(x * 1.1 - y * 0.6)) * 0.9
            v.append(Vector((x, y, h - ridge * min(h / 8, 1) + r.uniform(-0.06, 0.06) * min(h / 3, 1) - 0.3)))
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i
            f.append((a, a + 1, a + nx + 2, a + nx + 1))
    o = obj(v, f, "snow")
    o.data.materials.append(mat("rock"))
    for q in o.data.polygons:
        c = q.center
        if q.normal.z < 0.36 + 0.07 * math.sin(c.x * 0.7) * math.sin(c.z * 0.5) + 0.04 * math.sin(c.x * 3.1 + c.z * 2):
            q.material_index = 1
    return join([o], "peaks", 80)


def town_hall():
    """Şəhər bələdiyyəsi: 12 m, sütunlu giriş, saat qülləsi."""
    L, D, H = 12.0, 6.5, 6.0
    r = random.Random(10)
    p = [box((D, L, H), (-D / 2, 0, H / 2), "limestone"), box((0.16, L, 0.55), (0.02, 0, 0.275), "stone", 0.03)]
    for z in (3.0, 5.85):
        p.append(box((0.24, L + 0.1, 0.2), (0.04, 0, z), "trim", 0.04))
    for f, z in enumerate((1.7, 4.4)):
        for y in (-5.1, -3.8, -2.5, 0, 2.5, 3.8, 5.1):
            if f == 0 and abs(y) < 2:
                continue
            p += pane(y, z, 0.8, 1.5, "curtain" if r.random() < 0.6 else "glass", bars=1)
            p.append(tube([(0.03, y + 0.44 * math.cos(a), z + 0.8 + 0.2 * math.sin(a)) for a in (math.pi * k / 8 for k in range(9))], 0.05, "trim", 6))
    # Portik.
    for y in (-1.7, -0.6, 0.6, 1.7):
        p.append(turned([(0.0, 0.24), (0.2, 0.24), (0.24, 0.18), (2.6, 0.155), (2.66, 0.22), (2.8, 0.24)], "trim", 18, (0.34, y)))
    p.append(box((0.9, 4.2, 0.26), (0.2, 0, 2.94), "trim", 0.03))
    tri = [(-2.1, 3.06), (2.1, 3.06), (0, 3.85)]
    p.append(loft([[Vector((x, y, z)) for y, z in tri] for x in (-0.1, 0.6)], "trim"))
    for s in (-1, 1):
        p.append(box((0.85, 2.3, 0.14), (0.24, s * 1.03, 3.53), "snow", 0.06, RX(-s * 0.36), 4))
    for s in (-1, 1):
        p.append(box((0.08, 0.72, 2.3), (0.03, s * 0.38, 1.2), "door_a", 0.02))
        p.append(box((0.03, 0.44, 0.9), (0.075, s * 0.38, 1.7), "curtain", 0.01))
    # Qüllə.
    p.append(box((2.4, 2.4, 3.6), (-1.6, 0, H + 1.6), "limestone", 0.03))
    p.append(box((2.7, 2.7, 0.24), (-1.6, 0, H + 3.4), "trim", 0.05))
    c = Vector((-0.4, 0, H + 2.0))
    p += [tube([c, c + Vector((0.08, 0, 0))], 0.86, "trim", 32), tube([c + Vector((0.08, 0, 0)), c + Vector((0.1, 0, 0))], 0.75, "window", 32)]
    for a, l in ((2 * math.pi / 3, 0.4), (0.0, 0.6)):
        d = Vector((0, -math.sin(a), math.cos(a)))
        p.append(tube([c + Vector((0.12, 0, 0)) - d * 0.08, c + Vector((0.12, 0, 0)) + d * l], 0.028, "plastic", 6))
    for k in range(12):
        a = 2 * math.pi * k / 12
        p.append(box((0.02, 0.05, 0.12), c + Vector((0.11, 0.65 * math.sin(a), 0.65 * math.cos(a))), "plastic", 0.0, RX(-a)))
    q = lambda w, z: [Vector((-1.6 + a * w, b * w, z)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    p += [loft([q(1.35, H + 3.5), q(0.75, H + 4.6), q(0.06, H + 6.4)], "roof"), loft([q(1.42, H + 3.54), q(1.3, H + 3.85), q(0.72, H + 4.85), q(0.05, H + 6.5)], "snow")]
    p += [tube([(-1.6, 0, H + 6.3), (-1.6, 0, H + 7.3)], [0.04, 0.012], "gold", 8)]
    p.append(box((0.5, L + 0.2, 0.22), (-0.1, 0, H + 0.12), "snow", 0.1, segments=4))
    p.append(box((D - 0.4, L - 0.1, 0.24), (-D / 2 - 0.1, 0, H + 0.08), "snow", 0.05))
    return join(p, "town_hall", 34)


def statue():
    """Kürəkli adamın heykəli, postamenti 1.6 x 1.6 m. Üzü -y (oyunda +z)."""
    p = [box((1.6, 1.6, 0.3), (0, 0, 0.15), "stone", 0.04), box((1.2, 1.2, 1.1), (0, 0, 0.8), "stone", 0.04), box((1.34, 1.34, 0.14), (0, 0, 1.4), "stone", 0.04)]
    p.append(box((0.7, 0.03, 0.36), (0, -0.61, 0.85), "gold", 0.01))
    z = 1.47
    body = [tube([(-0.14, 0, z), (-0.13, 0.0, z + 0.5), (-0.09, 0, z + 0.95)], [0.13, 0.105, 0.14], "bronze", 14), tube([(0.16, -0.12, z), (0.14, -0.07, z + 0.5), (0.08, 0, z + 0.95)], [0.13, 0.105, 0.14], "bronze", 14)]
    body += [ball((-0.14, -0.08, z + 0.05), 0.13, "bronze", (0.8, 1.35, 0.55), 3), ball((0.16, -0.2, z + 0.05), 0.13, "bronze", (0.8, 1.35, 0.55), 3)]
    body += [tube([(0, 0, z + 0.62), (0, 0, z + 0.95), (0, 0, z + 1.35), (0, 0, z + 1.58)], [0.31, 0.25, 0.27, 0.14], "bronze", 18), ball((0, -0.01, z + 1.78), 0.15, "bronze", (0.92, 1, 1.12), 3)]
    body += [tube([(0, -0.03, z + 1.84), (0, 0, z + 1.96)], [0.175, 0.15], "bronze", 16), ball((0, -0.12, z + 1.85), 0.12, "bronze", (1.1, 1, 0.25), 3)]
    body += [tube([(-0.25, 0, z + 1.42), (-0.4, -0.12, z + 1.15), (-0.36, -0.36, z + 1.02)], [0.1, 0.085, 0.07], "bronze", 12), tube([(0.25, 0, z + 1.42), (0.42, -0.1, z + 1.2), (0.36, -0.36, z + 1.3)], [0.1, 0.085, 0.07], "bronze", 12)]
    p.append(remesh(body, 0.022, 9000, 2))
    p.append(tube([(0.36, -0.4, z + 0.5), (0.36, -0.38, z + 1.75)], 0.022, "bronze", 8))
    p.append(box((0.42, 0.05, 0.46), (0.36, -0.42, z + 0.26), "bronze", 0.02))
    p += [ball((0, 0.02, z + 1.98), 0.15, "snow", (1.05, 1, 0.42), 3), ball((-0.25, 0.02, z + 1.52), 0.11, "snow", (1.1, 0.9, 0.45), 3), ball((0.25, 0.02, z + 1.52), 0.11, "snow", (1.1, 0.9, 0.45), 3)]
    p += [box((1.36, 1.36, 0.1), (0, 0.0, 1.5), "snow", 0.045, segments=4), ball((0, 0, 0.26), 0.95, "snow", (1, 1, 0.16), 3)]
    return join(p, "statue", 40)


def yolka():
    """Bəzədilmiş küknar: dibi 1.7 m, hündürlüyü 6.6 m."""
    r = random.Random(12)
    p = [tube([(0, 0, 0), (0, 0, 1.2)], 0.17, "bark", 12), turned([(0, 0.62), (0.34, 0.66), (0.36, 0.58)], "wood", 16)]
    tiers = 9
    for t in range(tiers):
        z, R = 0.75 + t * 0.62, 0.92 * (1 - t / (tiers + 0.6)) + 0.06
        n = 18
        for shell, (m, dz, k) in enumerate((("needles", 0.0, 1.0), ("snow", 0.07, 0.86))):
            verts, faces = [Vector((0, 0, z + 0.85 + dz))], []
            for a in range(n * 2):
                q = R * k * (1.0 if a % 2 == 0 else 0.76) * r.uniform(0.93, 1.05)
                th = math.pi * a / n + t * 0.4
                verts.append(Vector((q * math.cos(th), q * math.sin(th), z + dz + (0.0 if a % 2 == 0 else 0.14))))
            under = len(verts)
            verts.append(Vector((0, 0, z + 0.32 + dz)))
            for a in range(n * 2):
                b = (a + 1) % (n * 2)
                faces += [(0, 1 + a, 1 + b), (under, 1 + b, 1 + a)]
            if shell == 1 and t % 1 == 0:
                verts = [q if i in (0, under) else Vector((q.x, q.y, q.z + 0.05)) for i, q in enumerate(verts)]
            p.append(obj(verts, faces, m))
        for k in range(max(int(9 * R / 0.9), 3)):
            th = 2 * math.pi * k / max(int(9 * R / 0.9), 3) + t * 0.7
            at = Vector((R * 0.97 * math.cos(th), R * 0.97 * math.sin(th), z + 0.02))
            p.append(ball(at, 0.055, ["bulb", "paint_red", "gold", "bulb", "paint_teal"][(k + t) % 5], detail=2))
    top = Vector((0, 0, 6.72))
    star = [Vector((0.0, 0, 0)) + Vector((math.sin(math.pi * k / 5) * (0.3 if k % 2 == 0 else 0.12), 0, math.cos(math.pi * k / 5) * (0.3 if k % 2 == 0 else 0.12))) for k in range(10)]
    p.append(loft([[top + q + Vector((0, -0.04, 0)) for q in star], [top + q + Vector((0, 0.04, 0)) for q in star]], "bulb"))
    p.append(ball((0, 0, 0.0), 0.85, "snow", (1, 1, 0.22), 3))
    return join(p, "yolka", 46)


def kiosk():
    """Qəzet köşkü 1.8 x 1.8 m, pəncərəsi +x-də, lövhəsi z = 2.42."""
    p = [box((1.7, 1.7, 2.2), (0, 0, 1.2), "sign_teal", 0.03), box((1.8, 1.8, 0.2), (0, 0, 0.1), "stone", 0.03)]
    p.append(box((0.03, 1.3, 0.85), (0.86, 0, 1.6), "window"))
    for y in (-0.66, 0, 0.66):
        p.append(box((0.07, 0.05, 0.95), (0.87, y, 1.6), "trim", 0.008))
    for z in (1.15, 2.05):
        p.append(box((0.08, 1.4, 0.06), (0.87, 0, z), "trim", 0.008))
    p.append(box((0.3, 1.4, 0.05), (1.0 - 0.02, 0, 1.12), "wood", 0.01))
    for k in range(4):
        p.append(box((0.02, 0.24, 0.32), (0.87, -0.5 + k * 0.33, 0.78), ["paper", "cloth_cream", "paint_red", "paper"][k], 0.002))
    for s in (-1, 1):
        p.append(box((1.1, 0.03, 0.85), (0.1, s * 0.86, 1.6), "curtain"))
        p.append(box((1.2, 0.06, 0.06), (0.1, s * 0.865, 1.15), "trim", 0.008))
    p.append(box((0.06, 1.5, 0.34), (0.9, 0, 2.42), "sign_red", 0.01))
    p.append(box((2.1, 2.1, 0.1), (0.05, 0, 2.62), "trim", 0.03))
    p.append(box((2.12, 2.12, 0.26), (0.05, 0, 2.78), "snow", 0.12, segments=5))
    p.append(ball((0, 0, 0.0), 1.15, "snow", (1, 1, 0.14), 3))
    return join(p, "kiosk", 36)


PLAN = [
    (hospital, 1024, 0.9, [((14, -6, 3), (0, 0, 3.4))]), (porch, 256, 0.6, [((8, -5, 2), (1.7, 0, 3))]), (column, 128, 0.3, [((3, -3, 2), (0, 0, 1.5))]),
    (ambulance, 512, 0.5, [((5, -5.5, 2.4), (0, 0, 1))]),
    (lambda: stall("stall_a", 5, "cloth_red"), 512, 0.4, [((4, -3, 2), (0, 0, 1.2))]), (lambda: stall("stall_b", 8, "cloth_green"), 512, 0.4, [((4, -3, 2), (0, 0, 1.2))]),
    (market_gate, 256, 0.4, [((9, -3, 1.8), (0, 0, 2.4))]), (gazebo, 512, 0.6, [((4, -5, 2.4), (0, 0, 1.7))]),
    (fuel_shop, 512, 0.7, [((9, -5, 2.2), (0, 0, 1.7))]), (pumps, 512, 0.5, [((5, -5, 2), (0, 0, 1.7))]), (canopy, 256, 0.8, [((10, -9, 2), (0, 0, 4))]), (totem, 128, 0.4, [((2.5, -5, 2), (0, 0, 1.9))]),
    (lambda: house_stone("house_stone_a", 21, -2.6, 1.8), 1024, 0.8, [((9, -6, 2.4), (0, 0, 2.7))]), (lambda: house_stone("house_stone_b", 22, 1.6, -2.4), 1024, 0.8, [((9, -6, 2.4), (0, 0, 2.7))]),
    (arch_top, 512, 0.7, [((8, -3, 1.8), (0, 0, 3.4))]), (pier, 256, 0.5, [((4, -3, 2), (0, 0, 1.1))]), (well, 256, 0.4, [((2.6, -2.6, 1.9), (0, 0, 1))]),
    (lambda: chalet("chalet_a", 31, "wood_old"), 512, 0.7, [((9, -6, 2.6), (-1, 0, 2.2))]), (lambda: chalet("chalet_b", 32, "wood"), 512, 0.7, [((9, -6, 2.6), (-1, 0, 2.2))]),
    (woodpile, 256, 0.3, [((3, -2, 1.4), (0, 0, 0.5))]), (peaks, 256, 6.0, [((0, -45, 3), (0, 0, 10))]),
    (town_hall, 1024, 0.9, [((16, -6, 3), (0, 0, 5))]), (statue, 256, 0.5, [((2.2, -5, 2.2), (0, 0, 1.9))]), (yolka, 512, 0.7, [((3, -11, 3), (0, 0, 3.4))]), (kiosk, 256, 0.5, [((5, -3.4, 2), (0, 0, 1.4))]),
]
NAMES = ["hospital", "porch", "column", "ambulance", "stall_a", "stall_b", "market_gate", "gazebo", "fuel_shop", "pumps", "canopy", "totem", "house_stone_a", "house_stone_b",
         "arch_top", "pier", "well", "chalet_a", "chalet_b", "woodpile", "peaks", "town_hall", "statue", "yolka", "kiosk"]

if __name__ == "__main__":
    reset()
    for name, (make, size, reach, views) in zip(NAMES, PLAN):
        if ONLY and name not in ONLY:
            continue
        o = make()
        assert o.name.split(".")[0] == name, o.name
        bake_ao(o, name, size, reach)
        export(o, name)
        if SHOTS:
            preview([o], f"{SHOTS}/{name}", views, lens=40)
