"""Tətbiqin ikonu və açılış ekranının nişanı: qara sancılmış kürək, arxada açılan səhər.
blender -b -P tools/blender/icon.py            # hamısı
blender -b -P tools/blender/icon.py -- mark    # yalnız açılış nişanı"""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
from mathutils import noise

ASSETS = os.path.join(ROOT, "Resources", "Assets.xcassets")


def paint(name, color, rough=0.5, glow=0.0, sheen=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    if glow:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


def wear(o, m):
    o.data.materials.clear()
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def curve(points, steps=6):
    """Nöqtələrdən keçən hamar əyri (Catmull-Rom)."""
    p, out = [Vector(q) for q in points], []
    for i in range(len(p) - 1):
        a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, len(p) - 1)]
        out += [0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3) for t in (k / steps for k in range(steps))]
    return out + [p[-1]]


def shovel():
    """İkonda oxunsun deyə oyundakı kürəkdən qalın və qısadır. Tiyənin altı z = 0-dadır."""
    blue, wood, dark, steel = paint("i_blade", (0.02, 0.20, 0.62), 0.32), paint("i_wood", (0.62, 0.29, 0.09), 0.5), paint("i_grip", (0.015, 0.02, 0.035), 0.5), paint("i_edge", (0.62, 0.70, 0.80), 0.3)
    parts, w, rings = [], 0.56, []
    for k in range(13):
        x = -w + 2 * w * k / 12
        # Çökük tiyə: ortası dərin, küncləri yumru.
        c = (x / w) ** 2
        top = 0.86 - 0.10 * c ** 3
        prof = [(-0.13 * c, 0.0), (0.02 - 0.13 * c, 0.3), (0.03 - 0.13 * c, 0.6), (0.0 - 0.13 * c, top)]
        rings.append([Vector((x, y, z)) for y, z in prof] + [Vector((x, y + 0.045, z)) for y, z in prof[::-1]])
    blade = wear(loft(rings, "blade"), blue)
    bevel(blade, 0.012, 3)
    parts.append(blade)
    parts.append(wear(tube([Vector((x, 0.01 - 0.13 * (x / w) ** 2, 0.865 - 0.10 * (x / w) ** 6)) for x in [-w + 2 * w * k / 24 for k in range(25)]], 0.035, "steel", 12), steel))
    for x in (-0.3, 0, 0.3):
        parts.append(wear(tube([Vector((x, -0.02 - 0.13 * (x / w) ** 2, 0.2)), Vector((x, 0.0 - 0.13 * (x / w) ** 2, 0.74))], 0.022, "steel", 10), blue))
    parts.append(wear(tube([Vector((0, 0.03, 0.62)), Vector((0, 0.03, 1.05))], 0.075, "steel", 20), steel))
    parts.append(wear(tube([Vector((0, 0.03, 1.0)), Vector((0, 0.03, 1.95))], 0.055, "wood", 20), wood))
    grip = [(0, 1.88), (-0.07, 1.96), (-0.17, 2.06), (-0.225, 2.17), (-0.17, 2.27), (0, 2.285), (0.17, 2.27), (0.225, 2.17), (0.17, 2.06), (0.07, 1.96), (0, 1.88)]
    parts.append(wear(tube(curve([(x, 0.03, z) for x, z in grip]), 0.05, "plastic", 16), dark))
    root = bpy.data.objects.new("shovel", None)
    bpy.context.scene.collection.objects.link(root)
    for p in parts:
        p.parent = root
    return root


def title(text, at, size):
    """Açılış ekranındakı ad: kameraya baxan düz, özü işıqlanan yazı."""
    d = bpy.data.curves.new("title", "FONT")
    d.body, d.size, d.align_x, d.align_y = text, size, "CENTER", "CENTER"
    d.font = bpy.data.fonts.load("/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf")
    o = bpy.data.objects.new("title", d)
    o.location, o.rotation_euler = at, (math.radians(90), 0, 0)
    bpy.context.scene.collection.objects.link(o)
    m = paint("i_title", (0.86, 0.92, 1.0), 1, 1.0)
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0, 0, 0, 1)
    d.materials.append(m)


def drift(x, y):
    """Qar təpəsi: tiyənin qabağında yığılıb, kənarlara enir."""
    pile = 0.46 * math.exp(-((x + 0.02) / 0.78) ** 2 - ((y + 0.42) / 0.36) ** 2)
    n = noise.noise(Vector((x * 1.3, y * 1.3, 3.1))) * 0.10 + noise.noise(Vector((x * 5, y * 5, 9.7))) * 0.030 + noise.noise(Vector((x * 15, y * 15, 1.7))) * 0.010
    return pile + n


def snow():
    n, m = 260, 200
    verts = [Vector((-3 + 6 * i / n, -3.2 + 5.2 * j / m, 0)) for j in range(m + 1) for i in range(n + 1)]
    for v in verts:
        v.z = drift(v.x, v.y)
    faces = [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(m) for i in range(n)]
    o = wear(obj(verts, faces, "snow"), paint("i_snow", (0.86, 0.92, 1.0), 0.7))
    b = o.data.materials[0].node_tree.nodes["Principled BSDF"]
    b.inputs["Subsurface Weight"].default_value = 0.35
    b.inputs["Subsurface Radius"].default_value = (0.05, 0.08, 0.14)
    # Kürəyin üstündəki və ətrafdakı topalar.
    random.seed(9)
    for _ in range(9):
        x, y = random.uniform(-0.9, 0.7), random.uniform(-0.95, -0.4)
        r = random.uniform(0.02, 0.05)
        wear(ball((x, y, drift(x, y) + r * 0.4), r, "snow", (1, 1, 0.85), 3), o.data.materials[0])
    return o


def sky():
    """Gecədən səhərə: yuxarı tünd göy, üfüqdə isti."""
    o = obj([(-9, 6, -3), (9, 6, -3), (9, 6, 9), (-9, 6, 9)], [(0, 1, 2, 3)], "snow", "sky")
    m = bpy.data.materials.new("i_sky")
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    out, glow, ramp, split, geo = (t.nodes.new("ShaderNode" + k) for k in ("OutputMaterial", "Emission", "ValToRGB", "SeparateXYZ", "NewGeometry"))
    scale = t.nodes.new("ShaderNodeMapRange")
    scale.inputs["From Min"].default_value, scale.inputs["From Max"].default_value = -0.6, 4.2
    t.links.new(geo.outputs["Position"], split.inputs[0])
    t.links.new(split.outputs["Z"], scale.inputs["Value"])
    t.links.new(scale.outputs[0], ramp.inputs[0])
    t.links.new(ramp.outputs[0], glow.inputs[0])
    t.links.new(glow.outputs[0], out.inputs[0])
    stops = [(0.0, (0.80, 0.24, 0.08)), (0.30, (0.42, 0.10, 0.14)), (0.52, (0.060, 0.045, 0.17)), (0.80, (0.010, 0.020, 0.085))]
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[0].color = stops[0][0], (*stops[0][1], 1)
    ramp.color_ramp.elements[1].position, ramp.color_ramp.elements[1].color = stops[-1][0], (*stops[-1][1], 1)
    for p, c in stops[1:-1]:
        ramp.color_ramp.elements.new(p).color = (*c, 1)
    o.data.materials.clear()
    o.data.materials.append(m)
    sun = wear(ball((0.0, 5.6, 0.75), 1.42, "bulb", (1, 0.02, 1), 5), paint("i_sun", (1.0, 0.47, 0.12), 1, 1.0))
    for x in (o, sun):
        x.visible_shadow = x.visible_diffuse = x.visible_glossy = False


def light(kind, at, aim, power, color, size=2.0):
    d = bpy.data.lights.new("l", kind)
    d.energy, d.color = power, color
    if kind == "AREA":
        d.size = size
    o = bpy.data.objects.new("l", d)
    o.location = at
    o.rotation_euler = (Vector(aim) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)


def shoot(path, size, clear, at, aim, lens):
    sc = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.location, cam.data.lens = at, lens
    cam.rotation_euler = (Vector(aim) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.samples, sc.cycles.use_denoising = 256, True
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.render.film_transparent = clear
    sc.render.image_settings.file_format = "PNG"
    # App Store ikonda alfa kanalı qəbul etmir.
    sc.render.image_settings.color_mode = "RGBA" if clear else "RGB"
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def world(color, power):
    w = bpy.data.worlds.new("w")
    bpy.context.scene.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*color, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = power


def contents(folder, body):
    os.makedirs(folder, exist_ok=True)
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump(body | {"info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")


if __name__ == "__main__":
    icon, mark, back = (os.path.join(ASSETS, n) for n in ("AppIcon.appiconset", "LaunchMark.imageset", "LaunchBackground.colorset"))
    contents(ASSETS, {})
    contents(icon, {"images": [{"filename": "icon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}]})
    contents(mark, {"images": [{"filename": f"mark@{k}x.png", "idiom": "universal", "scale": f"{k}x"} for k in (2, 3)]})
    contents(back, {"colors": [{"idiom": "universal", "color": {"color-space": "srgb", "components": {"red": "0.040", "green": "0.062", "blue": "0.125", "alpha": "1.000"}}}]})

    if "mark" not in sys.argv:
        reset()
        world((0.13, 0.25, 0.68), 0.42)
        s = shovel()
        s.location, s.rotation_euler = (-0.12, 0.0, -0.06), (math.radians(-6), math.radians(11), math.radians(-14))
        snow()
        sky()
        light("AREA", (-3.2, -3.6, 4.2), (0, 0, 0.7), 95, (0.55, 0.72, 1.0), 1.4)
        light("AREA", (2.8, 2.6, 1.5), (0, -0.3, 0.7), 210, (1.0, 0.42, 0.14), 1.4)
        light("AREA", (-2.6, 2.4, 2.6), (0, 0, 1.2), 110, (1.0, 0.62, 0.40), 1.2)
        shoot(os.path.join(icon, "icon.png"), 1024, False, (0, -6.2, 1.55), (0.0, 0, 1.06), 82)

    reset()
    world((0.5, 0.62, 0.95), 0.9)
    s = shovel()
    s.rotation_euler = (math.radians(-6), math.radians(11), math.radians(-14))
    light("AREA", (-3.2, -3.6, 4.2), (0, 0, 0.7), 330, (0.8, 0.88, 1.0), 2.2)
    light("AREA", (2.8, 2.6, 1.5), (0, -0.3, 0.7), 420, (1.0, 0.55, 0.25), 1.6)
    s.location = (-0.2, 0, 0.12)
    title("Clean Snow", (0, 0, -0.42), 0.56)
    for k in (2, 3):
        shoot(os.path.join(mark, f"mark@{k}x.png"), 220 * k, True, (0, -9.0, 1.0), (0, 0, 1.0), 82)
