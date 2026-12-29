"""Mağazadakı alətlər (geniş kürək, buz qıran, qarüfürən) və itmiş əşyalar.
blender -b -P tools/blender/gear.py -- [şəkil qovluğu]
Alətlərin tutacağı kürəyinki ilə eyni xətdədir (H0-H1), ona görə eyni əllər uyğun gəlir; qarüfürənin öz əlləri var."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
from step2 import g, H0, H1, arm

SHOTS = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else None
at = lambda t: H0.lerp(H1, t)


def shaft(material, grip, start=0.12):
    """Sap və ucundakı D qulp."""
    d, top = (H1 - H0).normalized(), H1
    p = [tube([at(start), at(0.5), at(0.93)], [0.021, 0.023, 0.021], material, 14), tube([at(0.9), at(0.955)], [0.027, 0.027], grip, 14)]
    for s in (-1, 1):
        p.append(tube([at(0.94), at(0.955) + Vector((s * 0.04, 0, 0)), top + Vector((s * 0.068, 0, 0)) - d * 0.012, top + Vector((s * 0.07, 0, 0))], 0.012, grip, 8))
    p.append(tube([top - Vector((0.07, 0, 0)), top + Vector((0.07, 0, 0))], 0.0165, grip, 12))
    return p


def wide():
    """2,1 m: dərin qabırğalı alüminium tiyə, ortadan iki dayaq."""
    w, p, rings = 1.05, [], []
    prof = [(0.0, 0.0), (0.045, 0.03), (0.09, 0.11), (0.105, 0.21), (0.095, 0.33), (0.06, 0.43), (0.015, 0.49)]
    for x in [-w, -w + 0.03, -0.8, -0.4, 0, 0.4, 0.8, w - 0.03, w]:
        side = -0.05 * (abs(x) > w - 0.01) - 0.02 * (abs(x) > w - 0.04)
        rings.append([g(x, h, d + side) for d, h in prof] + [g(x, h, d + side + 0.012) for d, h in prof[::-1]])
    p.append(loft(rings, "steel"))
    p.append(tube([g(-w, 0.49, 0.02), g(w, 0.49, 0.02)], 0.017, "paint_orange", 10))
    for k in range(9):
        x = -0.92 + k * 0.23
        p.append(tube([g(x, h, d + 0.017) for d, h in prof[1:-1]], 0.011, "steel", 6))
    p.append(box((2 * w, 0.05, 0.014), g(0, 0.014, 0.02), "rubber", 0.004))
    for s in (-1, 1):
        # Yan qanadlar qarı içəridə saxlayır.
        p.append(box((0.014, 0.17, 0.30), g(s * (w - 0.004), 0.19, 0.03), "paint_orange", 0.006))
        p.append(tube([g(s * 0.66, 0.36, 0.1), g(s * 0.36, 0.36, 0.2), at(0.24)], 0.014, "steel", 8))
        p.append(box((0.08, 0.02, 0.09), g(s * 0.66, 0.36, 0.102), "steel", 0.006))
    p.append(box((0.2, 0.06, 0.2), g(0, 0.22, 0.13), "steel", 0.015))
    p.append(tube([at(0.045), at(0.14), at(0.15)], [0.036, 0.036, 0.028], "steel", 14))
    return join(p + shaft("steel", "rubber"), "tool_wide", 45)


def breaker():
    """0,9 m: qalın, aşağısı iti dişli polad tiyə. Dişlər yerə dirənir."""
    p, w = [], 0.45
    # Tiyə sapın xəttinə yaxın maillidir.
    lean = [(0.0, 0.0, 0.004), (0.02, 0.07, 0.011), (0.055, 0.2, 0.014), (0.08, 0.3, 0.014)]
    teeth, front, back = 9, [], []
    for k in range(teeth * 2 + 1):
        x = -w + 2 * w * k / (teeth * 2)
        lift = 0.0 if k % 2 else 0.05
        q = [(d, max(h, lift), t) for d, h, t in lean]
        front.append([g(x, h, d - t / 2) for d, h, t in q] + [g(x, h, d + t / 2) for d, h, t in q[::-1]])
    p.append(loft(front, "steel"))
    p.append(box((2 * w + 0.02, 0.04, 0.06), g(0, 0.3, 0.08), "paint_red", 0.012))
    for s in (-1, 1):
        p.append(tube([g(s * 0.34, 0.3, 0.1), g(s * 0.2, 0.32, 0.18), at(0.22)], 0.014, "iron", 8))
        for x in (0.14, 0.3):
            p.append(ball(g(s * x, 0.3, 0.045), 0.013, "steel", detail=1))
    # Ağır boyun: zərbənin çəkisi buradadır.
    p.append(tube([at(0.06), at(0.1), at(0.2), at(0.24)], [0.03, 0.045, 0.045, 0.03], "iron", 12))
    return join(p + shaft("wood", "rubber", 0.2), "tool_breaker", 45)


GRIPS = [(g(s * 0.24, 0.98, 0.92), g(s * 0.27, 1.0, 1.2)) for s in (-1, 1)]


def blower():
    """1,2 m: qarı burğu yığır, boru sağa-yuxarı atır. Təkərli, benzin mühərrikli."""
    w, p = 0.6, []
    # Burğunun qutusu: arxası yumru, qabağı açıq.
    prof = [(0.0, 0.03), (0.14, 0.015), (0.30, 0.04), (0.38, 0.14), (0.39, 0.30), (0.32, 0.44), (0.16, 0.50), (0.03, 0.51)]
    rings = [[g(x, h, d) for d, h in prof] + [g(x, h + (0.014 if h > 0.2 else -0.008), d + 0.014 * (d > 0.05)) for d, h in prof[::-1]] for x in (-w, -0.2, 0.2, w)]
    p.append(loft(rings, "paint_orange"))
    side = [(0.0, 0.02), (0.30, 0.01), (0.40, 0.14), (0.40, 0.32), (0.32, 0.47), (0.10, 0.52), (0.02, 0.5), (0.05, 0.26)]
    for s in (-1, 1):
        p.append(bevel(loft([[g(s * (w + dx), h, d) for d, h in side] for dx in (-0.006, 0.012)], "paint_orange"), 0.004))
        p.append(box((0.03, 0.26, 0.05), g(s * (w + 0.02), 0.035, 0.2), "steel", 0.01))
        p.append(tube([g(s * (w - 0.01), 0.24, 0.16), g(s * (w + 0.035), 0.24, 0.16)], 0.045, "steel", 12))
    p.append(box((2 * w, 0.05, 0.012), g(0, 0.015, 0.05), "steel", 0.004))
    # Burğu: iki tərəfdən ortaya yığan spiral lent.
    p.append(tube([g(-w, 0.24, 0.16), g(w, 0.24, 0.16)], 0.026, "steel", 10))
    for s in (-1, 1):
        v, f, n = [], [], 40
        for k in range(n + 1):
            t = k / n
            a, x = t * 2.6 * 2 * math.pi, s * (0.56 - 0.46 * t)
            for r, dx in ((0.03, 0), (0.17, 0), (0.17, 0.012), (0.03, 0.012)):
                v.append(g(x + dx * s, 0.24 + math.sin(a) * r, 0.16 + math.cos(a) * r))
            if k:
                b = (k - 1) * 4
                f += [(b + j, b + (j + 1) % 4, b + 4 + (j + 1) % 4, b + 4 + j) for j in range(4)]
        p.append(obj(v, f, "paint_red"))
    p.append(tube([g(0, 0.5, 0.24), g(0, 0.54, 0.24)], 0.105, "steel", 18))
    # Gövdə, mühərrik, bak, təkərlər
    p.append(box((0.34, 0.5, 0.2), g(0, 0.33, 0.62), "iron", 0.03))
    p.append(box((0.38, 0.34, 0.2), g(0, 0.53, 0.62), "plastic", 0.05, segments=3))
    p.append(box((0.30, 0.22, 0.09), g(0, 0.665, 0.62), "paint_orange", 0.035, segments=3))
    p.append(tube([g(0.08, 0.7, 0.62), g(0.08, 0.735, 0.62)], 0.032, "rubber", 14))
    p.append(tube([g(-0.19, 0.55, 0.6), g(-0.25, 0.55, 0.6)], 0.08, "steel", 16))
    for k in range(5):
        p.append(box((0.012, 0.2, 0.012), g(0.193, 0.47 + k * 0.03, 0.62), "steel"))
    for s in (-1, 1):
        x = s * 0.3
        p.append(tube([g(x - 0.05, 0.19, 0.72), g(x - 0.035, 0.19, 0.72), g(x + 0.035, 0.19, 0.72), g(x + 0.05, 0.19, 0.72)], [0.165, 0.185, 0.185, 0.165], "rubber", 24))
        p.append(tube([g(x - 0.056, 0.19, 0.72), g(x + 0.056, 0.19, 0.72)], 0.09, "steel", 16))
        for k in range(14):
            a = 2 * math.pi * k / 14
            p.append(box((0.1, 0.03, 0.02), g(x, 0.19 + math.sin(a) * 0.187, 0.72 + math.cos(a) * 0.187), "rubber",
                         rot=Matrix.Rotation(math.pi / 2 - a, 4, "X")))
        a, b = GRIPS[(s + 1) // 2]
        p.append(tube([g(s * 0.17, 0.36, 0.8), g(s * 0.2, 0.72, 0.86), a, b], 0.016, "iron", 10))
        p.append(tube([a.lerp(b, 0.12), b], 0.0215, "rubber", 12))
        p.append(tube([a + Vector((0, 0, -0.045)), a.lerp(b, 0.75) + Vector((0, 0, -0.05))], 0.006, "steel", 6))
    p.append(tube([g(-0.17, 0.36, 0.82), g(0.17, 0.36, 0.82)], 0.016, "iron", 8))
    p.append(box((0.40, 0.09, 0.06), g(0, 0.94, 0.88), "plastic", 0.02))
    p.append(ball(g(0.12, 0.99, 0.88), 0.018, "paint_red"))
    # Fara
    p.append(tube([g(-0.14, 0.99, 0.84), g(-0.14, 0.99, 0.80)], [0.035, 0.045], "plastic", 14))
    p.append(tube([g(-0.14, 0.99, 0.802), g(-0.14, 0.99, 0.796)], 0.04, "bulb", 14))
    return join(p, "tool_blower", 45)


def chute():
    """Qarüfürənin borusu ayrıdır: qar yerinə tərəf dönür. Mərkəz fırlanma oxudur, ağzı -y (oyunda +z) tərəfə baxır."""
    path = [(0, 0, 0.48), (0, 0, 0.66), (0, -0.02, 0.80), (0, -0.09, 0.91), (0, -0.2, 0.96)]
    p = [tube(path, [0.095, 0.085, 0.085, 0.085, 0.08], "paint_orange", 16, caps=False), tube(path, [0.085, 0.075, 0.075, 0.075, 0.07], "plastic", 16, caps=False)]
    p.append(tube([(0, 0, 0.62), (0, 0, 0.645)], 0.094, "steel", 16, caps=False))
    return join(p, "tool_blower_chute", 45)


def blower_arms():
    hands = []
    for left, (a, b) in zip((True, False), GRIPS):
        hands += arm(left, a.lerp(b, 0.55), (b - a).normalized())
    return join(hands, "arms_blower", 60)


# ---------------------------------------------------------------- itmiş əşyalar: qarda seçilsin deyə real ölçüsündən iridir

def ring_of(center, r, thick, material, axis="Z", n=24, sides=10):
    pts = []
    for k in range(n + 1):
        a = 2 * math.pi * k / n
        c, s = math.cos(a) * r, math.sin(a) * r
        pts.append(Vector(center) + Vector({"Z": (c, s, 0), "Y": (c, 0, s), "X": (0, c, s)}[axis]))
    return tube(pts, thick, material, sides, caps=False)


def key():
    p = [ring_of((0, 0.13, 0.022), 0.075, 0.02, "gold"), tube([(0, 0.06, 0.022), (0, -0.23, 0.022)], 0.018, "gold", 12)]
    p += [box((0.075, 0.032, 0.022), (0.042, y, 0.022), "gold", 0.004) for y in (-0.2, -0.145)]
    p += [tube([(0, 0.05, 0.022), (0, 0.03, 0.022)], 0.028, "gold", 12), ring_of((0.03, 0.215, 0.012), 0.045, 0.006, "steel")]
    p.append(box((0.08, 0.13, 0.014), (0.07, 0.31, 0.012), "cloth_red", 0.006, rot=Matrix.Rotation(-0.5, 4, "Z")))
    return join(p, "item_key", 45)


def glove():
    b = [ball((0, 0, 0.05), 0.11, "cloth_red", (0.95, 1.15, 0.42), 3)]
    for i, (x, l) in enumerate([(-0.078, 0.11), (-0.027, 0.15), (0.027, 0.155), (0.078, 0.12)]):
        b.append(tube([(x * 0.9, 0.06, 0.05), (x * 1.15, 0.1 + l * 0.6, 0.052), (x * 1.3, 0.1 + l, 0.035)], [0.032, 0.03, 0.022], "cloth_red", 10))
        b.append(ball((x * 1.3, 0.1 + l, 0.035), 0.023, "cloth_red"))
    b += [tube([(0.07, -0.05, 0.045), (0.15, 0.02, 0.045), (0.175, 0.09, 0.035)], [0.035, 0.032, 0.026], "cloth_red", 10), ball((0.175, 0.09, 0.035), 0.027, "cloth_red")]
    hand = remesh(b, 0.007, 4000, 2)
    cuff = tube([(0, -0.09 - 0.012 * k, 0.045) for k in range(10)], [0.085 + 0.005 * (k % 2) for k in range(10)], "cloth_cream", 20)
    cuff.data.transform(Matrix.Translation((0, 0, 0.018)) @ Matrix.Scale(0.6, 4, (0, 0, 1)))
    return join([hand, cuff], "item_glove", 60)


def phone():
    p = [box((0.19, 0.38, 0.026), (0, 0, 0.018), "plastic", 0.012, segments=3), box((0.168, 0.345, 0.004), (0, 0, 0.0315), "screen", 0.001)]
    p += [box((0.006, 0.05, 0.01), (0.096, 0.06, 0.018), "steel", 0.002), box((0.05, 0.006, 0.003), (0, 0.178, 0.0335), "steel")]
    return join(p, "item_phone", 45)


def ring():
    p = [ring_of((0, 0, 0.03), 0.095, 0.021, "gold", n=36)]
    p.append(tube([(0, 0.1, 0.03), (0, 0.135, 0.045)], [0.03, 0.042], "gold", 8))
    stone = [[(0.052 * s * math.cos(a), 0.16 + 0.052 * s * math.sin(a), z) for a in (2 * math.pi * k / 8 for k in range(8))] for s, z in ((0.25, 0.012), (1, 0.062), (0.62, 0.088))]
    p.append(loft(stone, "ice"))
    p += [tube([(0.045 * math.cos(a), 0.155 + 0.045 * math.sin(a), 0.035), (0.054 * math.cos(a), 0.16 + 0.054 * math.sin(a), 0.072)], 0.007, "gold", 6)
          for a in (math.pi / 4 + k * math.pi / 2 for k in range(4))]
    return join(p, "item_ring", 35)


def toy():
    b = [ball((0, -0.05, 0.075), 0.105, "fur", (1, 1.15, 0.75), 3), ball((0, 0.13, 0.085), 0.083, "fur", (1, 0.95, 0.9), 3)]
    b += [ball((s * 0.065, 0.19, 0.12), 0.034, "fur") for s in (-1, 1)]
    for s in (-1, 1):
        b += [tube([(s * 0.07, 0.03, 0.07), (s * 0.17, 0.05, 0.045)], [0.04, 0.036], "fur", 10), ball((s * 0.17, 0.05, 0.045), 0.04, "fur")]
        b += [tube([(s * 0.06, -0.12, 0.06), (s * 0.1, -0.21, 0.05)], [0.05, 0.044], "fur", 10), ball((s * 0.1, -0.215, 0.05), 0.05, "fur")]
    p = [remesh(b, 0.008, 5000, 2), ball((0, 0.13, 0.15), 0.036, "cloth_cream", (1, 0.85, 0.6)), ball((0, 0.135, 0.176), 0.012, "plastic")]
    p += [ball((s * 0.034, 0.165, 0.152), 0.01, "plastic") for s in (-1, 1)]
    p += [tube([(0, 0.05, 0.14), (s * 0.06, 0.05 + 0.02, 0.155), (s * 0.06, 0.05 - 0.025, 0.155), (0, 0.05, 0.145)], 0.013, "cloth_red", 8) for s in (-1, 1)]
    return join(p, "item_toy", 60)


def watch():
    p = [tube([(0, 0, 0.012), (0, 0, 0.02), (0, 0, 0.05), (0, 0, 0.058)], [0.092, 0.1, 0.1, 0.09], "gold", 32), tube([(0, 0, 0.056), (0, 0, 0.06)], 0.08, "paper", 32)]
    for k in range(12):
        a = math.pi * k / 6
        p.append(box((0.006, 0.018 if k % 3 else 0.028, 0.003), (0.064 * math.sin(a), 0.064 * math.cos(a), 0.0615), "plastic", rot=Matrix.Rotation(-a, 4, "Z")))
    # Əqrəblər 04:00-dadır.
    p += [box((0.008, 0.045, 0.003), (0.0195, -0.011, 0.0625), "plastic", rot=Matrix.Rotation(-2 * math.pi / 3, 4, "Z")), box((0.006, 0.062, 0.003), (0, 0.03, 0.0645), "plastic")]
    p += [tube([(0, 0.098, 0.035), (0, 0.13, 0.035)], 0.017, "gold", 12), ring_of((0, 0.15, 0.03), 0.03, 0.007, "gold")]
    p += [ring_of((0.028 * math.sin(k * 0.7) + 0.012 * k, 0.185 + 0.019 * k, 0.012), 0.013, 0.004, "gold", n=10, sides=6) for k in range(9)]
    return join(p, "item_watch", 40)


def wallet():
    p = [box((0.27, 0.19, 0.022), (0, 0, 0.014), "leather", 0.009, segments=3), box((0.262, 0.18, 0.022), (0, 0.004, 0.04), "leather", 0.009, segments=3)]
    p += [box((0.245, 0.17, 0.008), (0, 0.016, 0.027), "paper", 0.002), box((0.055, 0.1, 0.012), (0.09, -0.05, 0.05), "leather", 0.005), ball((0.09, -0.02, 0.057), 0.012, "gold")]
    return join(p, "item_wallet", 45)


def scarf():
    """Bükülüb düşmüş zolaqlı şərf: bir hamar lent, uclarında saçaq."""
    n, half = 48, 0.058
    path = [Vector((0.15 * math.sin(k / n * 2 * math.pi * 1.25), -0.24 + 0.48 * k / n, 0.028 + 0.012 * math.sin(k * 0.55))) for k in range(n + 1)]
    rings = []
    for k, q in enumerate(path):
        d = (path[min(k + 1, n)] - path[max(k - 1, 0)]).normalized()
        # En istiqaməti çox dönmür ki, lent özünü kəsməsin.
        s = (d.cross(Vector((0, 0, 1))) + Vector((0.6, 0, 0))).normalized() * half
        top = [q + s * e + Vector((0, 0, 0.012 * (1 - e * e) + 0.003 * math.sin(k * 0.8 + e * 5))) for e in (-1, -0.6, -0.2, 0.2, 0.6, 1)]
        rings.append(top + [v - Vector((0, 0, 0.018)) for v in top[::-1]])
    p = [loft(rings[a:a + 7], "cloth_red" if a // 6 % 2 else "cloth_cream") for a in range(0, n, 6)]
    for ring, d in ((rings[0], -1), (rings[-1], 1)):
        p += [tube([v - Vector((0, 0, 0.008)), v + Vector((0.004, d * 0.03, -0.012)), v + Vector((0, d * 0.055, -0.02))], 0.0055, "cloth_red", 6) for v in ring[:6]]
    return join(p, "item_scarf", 60)


def letter():
    p = [box((0.32, 0.22, 0.012), (0, 0, 0.01), "paper", 0.003)]
    for a, b in (((-0.155, 0.105), (0, -0.01)), ((0.155, 0.105), (0, -0.01)), ((-0.155, -0.105), (-0.03, 0.012)), ((0.155, -0.105), (0.03, 0.012))):
        p.append(tube([(*a, 0.0165), (*b, 0.0185)], 0.0028, "wood_old", 6))
    p += [tube([(0, -0.012, 0.016), (0, -0.012, 0.027)], [0.034, 0.03], "cloth_red", 18), ball((0, -0.012, 0.026), 0.017, "cloth_red", (1, 1, 0.35))]
    return join(p, "item_letter", 40)


def badge():
    """Köhnə küçə təmizləyicisinin döş nişanı: ulduz və qar dənəsi."""
    star = [(r * math.sin(math.pi * k / 8), r * math.cos(math.pi * k / 8)) for k in range(16) for r in [0.15 if k % 2 == 0 else 0.108]]
    p = [bevel(loft([[(x, y, 0.008) for x, y in star], [(x, y, 0.026) for x, y in star]], "gold"), 0.004), tube([(0, 0, 0.026), (0, 0, 0.036)], [0.09, 0.085], "cloth_red", 28)]
    p.append(ring_of((0, 0, 0.036), 0.088, 0.007, "gold", n=32, sides=8))
    for k in range(3):
        a = math.pi * k / 3
        d = Vector((math.sin(a), math.cos(a), 0))
        p.append(tube([d * -0.066 + Vector((0, 0, 0.039)), d * 0.066 + Vector((0, 0, 0.039))], 0.006, "steel", 8))
        for s in (-1, 1):
            for e in (-1, 1):
                q = d * s * 0.044 + Vector((0, 0, 0.039))
                p.append(tube([q, q + (d * s + Vector((-d.y, d.x, 0)) * e * 1.2).normalized() * 0.024], 0.0045, "steel", 6))
    return join(p, "item_badge", 40)


if __name__ == "__main__":
    reset()
    hands, two = join(arm(True) + arm(False), "arms", 60), blower_arms()
    tools = [(wide(), hands), (breaker(), hands), (blower(), two)]
    for o, near in tools:
        bake_ao(o, o.name, 512, 0.25, near=[near], floor=False)
        export(o, o.name)
    bake_ao(two, "arms_blower", 512, 0.12, near=[tools[2][0]], floor=False)
    export(two, "arms_blower")
    turning = chute()
    bake_ao(turning, turning.name, 256, 0.2, floor=False)
    export(turning, turning.name)
    if SHOTS:
        for o, near in tools:
            preview([o, near], f"{SHOTS}/{o.name}", [(g(0, 1.65, 1.75), g(0, 0.75, 0.3)), (g(-2.2, 1.3, -1.6), g(0, 0.4, 0.4)), (g(2.2, 0.9, 1.0), g(0, 0.45, 0.4))], lens=30)
    reset()
    items = [key(), glove(), phone(), ring(), toy(), watch(), wallet(), scarf(), letter(), badge()]
    for o in items:
        bake_ao(o, o.name, 128, 0.1)
        export(o, o.name)
    if SHOTS:
        for i, o in enumerate(items):
            o.location = ((i % 5 - 2) * 0.5, -(i // 5) * 0.65, 0)
        preview(items, f"{SHOTS}/items", [((0, -1.7, 1.9), (0, -0.3, 0))], size=(1100, 640), lens=38)
