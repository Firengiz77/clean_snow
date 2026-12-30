"""Ana menyunun əşyaları: başlıq lövhəsi, küçə lövhəsi, qaraj, qutu, poçt qutusu. Üzləri -y tərəfədir (oyunda +z), yazıları oyun qoyur.
blender -b -P tools/blender/menu.py -- [şəkil qovluğu]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

SHOTS = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else None


def title():
    """Lövhə 2.7 x 1.3 m, mərkəzi z = 3.6, üzü y = -0.05."""
    p = [box((2.7, 0.05, 1.3), (0, 0.0, 3.6), "sign_blue", 0.01)]
    for k in range(5):
        p.append(box((2.68, 0.02, 0.245), (0, -0.025, 3.08 + k * 0.26), "sign_blue", 0.008))
    for s in (-1, 1):
        p.append(box((2.86, 0.13, 0.1), (0, -0.02, 3.6 + s * 0.68), "wood", 0.02))
        p.append(box((0.1, 0.13, 1.46), (s * 1.38, -0.02, 3.6), "wood", 0.02))
        p.append(tube([(s * 1.2, 0.1, 0), (s * 1.2, 0.1, 4.3)], 0.06, "wood_old", 10))
        p.append(ball((s * 1.2, 0.1, 0.1), 0.26, "snow", (1, 1, 0.45), 3))
    p.append(box((2.92, 0.22, 0.14), (0, 0.0, 4.37), "snow", 0.065, segments=4))
    r = random.Random(3)
    for k in range(16):
        x = -1.35 + 2.7 * (k + 0.5) / 16
        l = r.uniform(0.05, 0.2)
        p.append(tube([(x, -0.06, 2.88), (x, -0.06, 2.88 - l * 0.6), (x, -0.06, 2.88 - l)], [0.016, 0.009, 0.001], "ice", 6))
    # Lövhənin ətrafında kiçik lampalar.
    spots = [(-1.38 + 2.76 * k / 9, 4.28) for k in range(10)] + [(-1.38 + 2.76 * k / 9, 2.92) for k in range(10)]
    spots += [(s * 1.38, 2.92 + 1.36 * k / 5) for s in (-1, 1) for k in range(1, 5)]
    for x, z in spots:
        p.append(ball((x, -0.105, z), 0.03, "bulb"))
        p.append(tube([(x, -0.08, z), (x, -0.095, z)], 0.026, "iron", 8))
    return join(p, "menu_title", 40)


def sign():
    """Küçə lövhəsi 1.36 x 0.4 m, ox kimi sağa baxır; mərkəzi z = 1.25, üzü y = -0.075."""
    def plate(w, h, tip, y0, y1, m):
        c = [(-w / 2, -h / 2), (w / 2 - tip, -h / 2), (w / 2, 0), (w / 2 - tip, h / 2), (-w / 2, h / 2)]
        return loft([[Vector((x, y0, 1.25 + z)) for x, z in c], [Vector((x, y1, 1.25 + z)) for x, z in c]], m)
    p = [plate(1.36, 0.4, 0.17, -0.06, -0.03, "trim"), plate(1.30, 0.345, 0.15, -0.07, -0.05, "sign_blue")]
    p += [tube([(-0.1, 0, 0), (-0.1, 0, 1.62)], 0.034, "iron", 12), ball((-0.1, 0, 1.63), 0.045, "iron", detail=3), ball((-0.1, 0, 1.665), 0.045, "snow", (1.1, 1.1, 0.6), 3)]
    for z in (1.14, 1.36):
        p.append(box((0.12, 0.05, 0.03), (-0.1, -0.015, z), "steel", 0.006))
    p.append(box((1.17, 0.075, 0.075), (-0.095, -0.04, 1.475), "snow", 0.035, segments=4))
    p.append(ball((-0.1, 0, 0.08), 0.24, "snow", (1.1, 1, 0.42), 3))
    return join(p, "menu_sign", 40)


def garage():
    """2.3 x 1.0 m, hündürlüyü 2.3 m. Qapısı yarıya qədər açıqdır, içi işıqlıdır. Yazı lövhəsi z = 1.86, y = -0.09."""
    p, W, D = [], 2.3, 1.0
    for s in (-1, 1):
        p.append(box((0.26, 0.12, 2.0), (s * 1.02, 0.06, 1.0), "brick", 0.01))
        p.append(box((0.1, D, 2.0), (s * 1.1, D / 2, 1.0), "brick"))
        p.append(box((0.07, 0.15, 1.62), (s * 0.87, 0.05, 0.81), "trim", 0.01))
    p.append(box((W, 0.12, 0.42), (0, 0.06, 1.82), "brick", 0.01))
    p.append(box((W, 0.08, 2.0), (0, D, 1.0), "curtain"))
    p.append(box((W, D, 0.06), (0, D / 2, 0.02), "stone"))
    p.append(box((W, D, 0.06), (0, D / 2, 2.0), "wood_old"))
    # Qaldırılmış qapının qalan hissəsi.
    for k in range(3):
        p.append(box((1.7, 0.035, 0.115), (0, 0.09, 1.56 - k * 0.12), "door_b", 0.012))
    p.append(box((0.3, 0.05, 0.03), (0, 0.06, 1.27), "steel", 0.008))
    # İçəridə rəf və asılqan.
    p.append(box((1.6, 0.18, 0.03), (0, D - 0.14, 1.12), "wood", 0.005))
    for x, r, h, m in ((-0.6, 0.06, 0.16, "paint_red"), (-0.42, 0.05, 0.13, "steel"), (0.5, 0.07, 0.12, "paint_teal"), (0.68, 0.05, 0.18, "paint_orange")):
        p.append(tube([(x, D - 0.14, 1.135), (x, D - 0.14, 1.135 + h)], r, m, 14))
    p.append(box((1.72, 0.05, 0.34), (0, -0.045, 1.86), "wood", 0.012))
    p.append(box((1.64, 0.02, 0.27), (0, -0.075, 1.86), "sign_blue", 0.006))
    p.append(tube([(0, 0.0, 2.2), (0, -0.2, 2.24), (0, -0.24, 2.18)], 0.014, "iron", 8))
    p.append(tube([(0, -0.24, 2.19), (0, -0.24, 2.12)], [0.03, 0.09], "iron", 14))
    p.append(ball((0, -0.24, 2.12), 0.05, "bulb", detail=3))
    ang = 0.12
    rot = Matrix.Rotation(ang, 4, "X")
    p.append(box((W + 0.24, D + 0.3, 0.07), (0, D / 2 - 0.05, 2.08), "roof", 0.015, rot))
    p.append(box((W + 0.28, D + 0.32, 0.2), (0, D / 2 - 0.05, 2.2), "snow", 0.09, rot, 5))
    for s in (-1, 1):
        p.append(ball((s * 1.05, -0.05, 0.02), 0.34, "snow", (1.1, 0.8, 0.5), 3))
    return join(p, "menu_garage", 38)


def chest():
    """Tapılan əşyalar qutusu 1.0 x 0.56 m, içi z = 0.36-da parça ilə doludur. Yazı z = 0.24, y = -0.315."""
    p, W, D, H = [], 1.0, 0.56, 0.48
    for s in (-1, 1):
        for k in range(3):
            z = 0.08 + k * 0.16
            p.append(box((W, 0.03, 0.15), (0, s * (D / 2 - 0.015), z), "wood", 0.008))
            p.append(box((0.03, D - 0.06, 0.15), (s * (W / 2 - 0.015), 0, z), "wood", 0.008))
        p.append(box((0.06, 0.05, H), (s * (W / 2 - 0.02), -D / 2, H / 2), "iron", 0.008))
        p.append(box((0.06, 0.05, H), (s * (W / 2 - 0.02), D / 2, H / 2), "iron", 0.008))
    p.append(box((W - 0.05, D - 0.05, 0.03), (0, 0, 0.03), "wood_old"))
    n, m = 14, 9
    v = [Vector((-0.465 + 0.93 * i / n, -0.245 + 0.49 * j / m, 0.35 + 0.018 * math.sin(i * 1.7 + j) + 0.014 * math.sin(j * 2.3 - i * 0.6))) for j in range(m + 1) for i in range(n + 1)]
    f = [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(m) for i in range(n)]
    p.append(obj(v, f, "cloth_red"))
    # Açıq qapaq arxaya söykənir.
    rot = Matrix.Rotation(-0.32, 4, "X")
    for k in range(3):
        p.append(box((W, 0.03, 0.165), Vector((0, D / 2 + 0.03, H)) + rot.to_3x3() @ Vector((0, 0, 0.1 + k * 0.17)), "wood", 0.008, rot))
    for s in (-1, 1):
        p.append(box((0.05, 0.045, 0.5), Vector((s * 0.36, D / 2 + 0.025, H)) + rot.to_3x3() @ Vector((0, 0, 0.26)), "iron", 0.006, rot))
    p.append(box((W + 0.02, 0.09, 0.07), Vector((0, D / 2 + 0.03, H)) + rot.to_3x3() @ Vector((0, 0, 0.53)), "snow", 0.033, rot, 4))
    p.append(box((0.9, 0.02, 0.2), (0, -D / 2 - 0.022, 0.24), "sign_blue", 0.006))
    for x, y, r in ((-0.52, -0.2, 0.2), (0.5, -0.12, 0.22), (0.2, -0.34, 0.15)):
        p.append(ball((x, y, -0.01), r, "snow", (1.3, 1, 0.45), 3))
    return join(p, "menu_chest", 40)


def mailbox():
    """Poçt qutusu: 0.5 m enində, üstü yumru. Yazı lövhəsi z = 0.92, y = -0.31, eni 0.86."""
    p = [tube([(0, 0, 0), (0, 0, 1.08)], 0.045, "wood_old", 10), box((0.5, 0.56, 0.04), (0, 0, 1.08), "wood", 0.01)]
    def arch(w, h, y):
        pts = [Vector((-w / 2, y, 1.1)), Vector((w / 2, y, 1.1))]
        return pts + [Vector((w / 2 * math.cos(a), y, 1.1 + h - w / 2 + w / 2 * math.sin(a))) for a in (math.pi * k / 16 for k in range(17))]
    p.append(loft([arch(0.44, 0.5, -0.26), arch(0.44, 0.5, 0.26)], "paint_red"))
    p.append(loft([arch(0.47, 0.52, -0.285), arch(0.47, 0.52, -0.255)], "paint_red"))
    p.append(box((0.26, 0.012, 0.035), (0, -0.288, 1.42), "plastic", 0.004))
    p.append(box((0.24, 0.05, 0.15), (0.0, -0.3, 1.48), "paper", 0.004, Matrix.Rotation(0.12, 4, "Y")))
    p.append(box((0.07, 0.025, 0.02), (0, -0.295, 1.28), "steel", 0.006))
    p += [tube([(0.245, -0.02, 1.3), (0.27, -0.02, 1.3)], 0.022, "steel", 10), box((0.012, 0.03, 0.34), (0.265, -0.02, 1.46), "gold", 0.003), box((0.012, 0.15, 0.1), (0.265, -0.08, 1.6), "gold", 0.003)]
    rings = []
    for y, g in ((-0.29, 0.0), (-0.25, 0.05), (0.0, 0.075), (0.24, 0.05), (0.27, 0.0)):
        R = 0.225
        up = [Vector(((R + g) * math.cos(a), y, 1.38 + (R + g) * math.sin(a))) for a in (0.45 + (math.pi - 0.9) * k / 12 for k in range(13))]
        dn = [Vector((R * 0.98 * math.cos(a), y, 1.38 + R * 0.98 * math.sin(a))) for a in (0.45 + (math.pi - 0.9) * k / 12 for k in range(13))][::-1]
        rings.append(up + dn)
    p.append(loft(rings, "snow"))
    p.append(box((0.92, 0.04, 0.24), (0, -0.28, 0.92), "wood", 0.01))
    p.append(box((0.86, 0.02, 0.18), (0, -0.3, 0.92), "sign_blue", 0.006))
    p.append(box((0.07, 0.3, 0.05), (0, -0.14, 0.92), "wood_old", 0.008))
    p.append(box((0.9, 0.06, 0.05), (0, -0.285, 1.05), "snow", 0.023, segments=4))
    p.append(ball((0, 0, 0.05), 0.28, "snow", (1.1, 1, 0.45), 3))
    return join(p, "menu_mailbox", 40)


if __name__ == "__main__":
    reset()
    for make, size, reach, view in [(title, 512, 0.2, ((0, -5, 3.4), (0, 0, 3.5))), (sign, 256, 0.2, ((0.6, -3, 1.6), (0, 0, 1))), (garage, 512, 0.5, ((0.8, -4.6, 1.8), (0, 0, 1.1))),
                                    (chest, 256, 0.25, ((0.4, -1.8, 1.3), (0, 0, 0.4))), (mailbox, 256, 0.25, ((0.7, -2.6, 1.6), (0, 0, 1)))]:
        o = make()
        bake_ao(o, o.name, size, reach)
        export(o, o.name)
        if SHOTS:
            preview([o], f"{SHOTS}/{o.name}", [view], lens=40)
