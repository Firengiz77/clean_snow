"""Modellər üçün ortaq alətlər. Blender: x sağa, y irəli (oyunda -z), z yuxarı; ölçülər metrdir."""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "Resources", "Models3D")
TEXTURES = os.path.join(ROOT, "Resources", "Textures")

# ad: (rəng, roughness, metallic, işıq)
MATERIALS = {
    "paint_red": ((0.42, 0.035, 0.03), 0.3, 0.0, 0), "paint_teal": ((0.03, 0.24, 0.27), 0.3, 0.0, 0),
    "paint_amber": ((0.62, 0.27, 0.05), 0.35, 0.0, 0), "glass": ((0.015, 0.02, 0.028), 0.08, 0.0, 0),
    "rubber": ((0.012, 0.012, 0.013), 0.9, 0.0, 0), "plastic": ((0.03, 0.03, 0.034), 0.6, 0.0, 0),
    "steel": ((0.5, 0.52, 0.55), 0.35, 1.0, 0), "headlight": ((0.75, 0.8, 0.85), 0.15, 0.0, 0),
    "taillight": ((0.4, 0.01, 0.01), 0.25, 0.0, 0), "plate": ((0.7, 0.7, 0.68), 0.5, 0.0, 0),
    "snow": ((0.80, 0.86, 0.95), 0.85, 0.0, 0),
    "brick": ((0.27, 0.105, 0.075), 0.9, 0.0, 0), "brick_dark": ((0.19, 0.07, 0.052), 0.9, 0.0, 0),
    "siding": ((0.17, 0.235, 0.32), 0.75, 0.0, 0), "plaster": ((0.42, 0.36, 0.26), 0.9, 0.0, 0),
    "stone": ((0.2, 0.2, 0.21), 0.95, 0.0, 0), "trim": ((0.62, 0.61, 0.57), 0.6, 0.0, 0),
    "roof": ((0.06, 0.055, 0.06), 0.85, 0.0, 0), "door_a": ((0.13, 0.05, 0.03), 0.55, 0.0, 0),
    "door_b": ((0.03, 0.14, 0.11), 0.5, 0.0, 0), "window": ((1.0, 0.62, 0.25), 0.4, 0.0, 1.6),
    "bulb": ((1.0, 0.82, 0.55), 0.4, 0.0, 4.0), "curtain": ((0.9, 0.42, 0.16), 0.9, 0.0, 0.7),
    "iron": ((0.035, 0.04, 0.045), 0.5, 0.7, 0), "blade": ((0.025, 0.115, 0.3), 0.45, 0.0, 0),
    "wood": ((0.33, 0.18, 0.08), 0.65, 0.0, 0), "wood_old": ((0.16, 0.115, 0.08), 0.9, 0.0, 0),
    "glove": ((0.36, 0.05, 0.035), 0.9, 0.0, 0), "cuff": ((0.68, 0.63, 0.54), 0.95, 0.0, 0),
    "sleeve": ((0.035, 0.065, 0.13), 0.8, 0.0, 0), "bark": ((0.075, 0.055, 0.045), 0.95, 0.0, 0),
    "birch": ((0.55, 0.53, 0.49), 0.85, 0.0, 0), "needles": ((0.022, 0.07, 0.045), 0.9, 0.0, 0),
    "leaves": ((0.05, 0.085, 0.045), 0.9, 0.0, 0), "bin_green": ((0.03, 0.13, 0.07), 0.5, 0.0, 0),
    "ice": ((0.55, 0.75, 0.88), 0.08, 0.0, 0),
    # Alətlər və itmiş əşyalar (gear.py)
    "paint_orange": ((0.72, 0.17, 0.03), 0.35, 0.0, 0), "gold": ((0.95, 0.62, 0.16), 0.3, 1.0, 0),
    "cloth_red": ((0.62, 0.05, 0.05), 0.9, 0.0, 0), "cloth_cream": ((0.72, 0.62, 0.42), 0.95, 0.0, 0),
    "fur": ((0.42, 0.19, 0.07), 0.95, 0.0, 0), "leather": ((0.30, 0.10, 0.035), 0.6, 0.0, 0),
    "paper": ((0.80, 0.68, 0.45), 0.9, 0.0, 0), "screen": ((0.20, 0.72, 1.0), 0.3, 0.0, 1.4),
    # Xəritələr və menyu (maps.py, menu.py)
    "limestone": ((0.36, 0.29, 0.19), 0.95, 0.0, 0), "plaster_white": ((0.52, 0.54, 0.55), 0.9, 0.0, 0), "sign_teal": ((0.02, 0.17, 0.16), 0.5, 0.0, 0),
    "cloth_green": ((0.04, 0.24, 0.10), 0.9, 0.0, 0), "rock": ((0.09, 0.10, 0.125), 0.95, 0.0, 0), "bronze": ((0.16, 0.115, 0.06), 0.45, 0.8, 0),
    "bread": ((0.50, 0.22, 0.06), 0.8, 0.0, 0), "sign_blue": ((0.012, 0.075, 0.24), 0.5, 0.0, 0), "sign_red": ((0.42, 0.03, 0.03), 0.5, 0.0, 0),
}


# Normal map-in bir təkrarının ölçüsü, metr (u, v). Teksturalar step4.py-dən yaranır.
TILE = {
    "brick": (1.36, 1.28), "brick_dark": (1.36, 1.28), "snow": (0.8, 0.8), "stone": (0.9, 0.9), "plaster": (0.9, 0.9), "limestone": (0.9, 0.9), "plaster_white": (0.9, 0.9), "rock": (6.0, 6.0), "bronze": (0.6, 0.6), "cloth_green": (0.09, 0.09), "roof": (0.9, 0.9),
    "glove": (0.09, 0.09), "cuff": (0.09, 0.09), "sleeve": (0.09, 0.09), "bark": (0.5, 0.5), "birch": (0.5, 0.5),
    "needles": (0.4, 0.4), "leaves": (0.4, 0.4), "steel": (0.6, 0.6), "blade": (0.8, 0.8), "iron": (0.6, 0.6), "ice": (0.4, 0.4),
    "cloth_red": (0.09, 0.09), "cloth_cream": (0.09, 0.09), "fur": (0.07, 0.07), "leather": (0.12, 0.12), "gold": (0.6, 0.6),
    "paint_orange": (1.6, 1.6), "paint_red": (1.6, 1.6), "paint_teal": (1.6, 1.6), "paint_amber": (1.6, 1.6),
}
# Naxışı hissənin uzunluğu boyunca gedənlər (taxta lifi, metalın cızığı, parça).
ALONG = {"wood", "wood_old", "door_a", "door_b", "trim", "siding", "bark", "birch", "steel", "iron", "glove", "cuff", "sleeve", "cloth_red", "cloth_cream"}


def unwrap(o):
    """Qutu proyeksiyası, vahidi metrdir: yaxın hissələrdə naxışın ölçüsü həmişə eynidir."""
    me = o.data
    if me.uv_layers or not me.polygons:
        return
    import numpy as np
    pts = np.array([v.co[:] for v in me.vertices])
    mid = pts.mean(axis=0)
    _, axes = np.linalg.eigh(np.cov((pts - mid).T))
    a = Vector(axes[:, 2]).normalized()
    if a[max(range(3), key=lambda k: abs(a[k]))] < 0:
        a = -a
    b = Vector(axes[:, 1]).normalized()
    c = a.cross(b)
    shift = (abs(math.sin(mid @ np.array((12.9, 78.2, 37.7)))) * 7 % 1, abs(math.sin(mid @ np.array((39.3, 11.1, 83.1)))) * 7 % 1)
    layer = me.uv_layers.new(name="st")
    for poly in me.polygons:
        name = me.materials[poly.material_index].name if me.materials else ""
        tu, tv = TILE.get(name, (1.0, 1.0))
        along = name in ALONG
        n = poly.normal
        if along:
            x, y, z = n.dot(a), n.dot(b), n.dot(c)
            # Uclarda (normal a boyunca) lif yoxdur, qalan üzlərdə u həmişə a-dır.
            if abs(x) > max(abs(y), abs(z)):
                fu, fv = b, c * (1 if x > 0 else -1)
            elif abs(y) > abs(z):
                fu, fv = a, -c * (1 if y > 0 else -1)
            else:
                fu, fv = a, b * (1 if z > 0 else -1)
        elif abs(n.x) >= max(abs(n.y), abs(n.z)):
            fu, fv = Vector((0, 1 if n.x > 0 else -1, 0)), Vector((0, 0, 1))
        elif abs(n.y) >= abs(n.z):
            fu, fv = Vector((-1 if n.y > 0 else 1, 0, 0)), Vector((0, 0, 1))
        else:
            fu, fv = Vector((1 if n.z > 0 else -1, 0, 0)), Vector((0, 1, 0))
        # Kərpic naxışı modeldəki qabarıq kərpiclərlə üst-üstə düşür.
        ou, ov = shift if along else ((4.75 / tu, -0.38 / tv) if name.startswith("brick") else (0, 0))
        for li in poly.loop_indices:
            q = me.vertices[me.loops[li].vertex_index].co
            if name.startswith("paint") and abs(n.z) > max(abs(n.x), abs(n.y)):
                # Yan üzdə v hündürlükdür (palçıq aşağıda), üst üz isə təmiz hissədən götürülür.
                layer.data[li].uv = (q.x / tu, 0.7 + q.y * 0.07)
                continue
            layer.data[li].uv = (q.dot(fu) / tu + ou, q.dot(fv) / tv + ov)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    color, rough, metal, glow = MATERIALS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if glow:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


def obj(verts, faces, material, name="part"):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.validate()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(mat(material))
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return o


def apply(o):
    """Modifikatorları tətbiq edir."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    o.modifiers.clear()
    o.data = me
    return o


def bevel(o, width, segments=2, angle=35):
    m = o.modifiers.new("b", "BEVEL")
    m.width, m.segments, m.limit_method, m.angle_limit = width, segments, "ANGLE", math.radians(angle)
    return apply(o)


def box(size, at, material, r=0.0, rot=None, segments=2):
    x, y, z = (s / 2 for s in size)
    v = [Vector((a * x, b * y, c * z)) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    o = obj(v, f, material)
    if r:
        bevel(o, min(r, x * 0.95, y * 0.95, z * 0.95), segments)
    m = Matrix.Translation(at)
    if rot:
        m = m @ rot
    o.data.transform(m)
    return o


def loft(rings, material, caps=True):
    """Eyni nöqtə sayı olan halqaları birləşdirir."""
    n = len(rings[0])
    v = [p for r in rings for p in r]
    f = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j)
         for i in range(len(rings) - 1) for j in range(n)]
    if caps:
        f += [tuple(range(n)), tuple(range((len(rings) - 1) * n, len(rings) * n))]
    return obj(v, f, material)


def tube(points, radii, material, sides=8, caps=True):
    """Nöqtələrdən keçən boru; radius hər nöqtədə ayrı ola bilər."""
    pts = [Vector(p) for p in points]
    if not hasattr(radii, "__len__"):
        radii = [radii] * len(pts)
    rings, side = [], None
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if side is None:
            side = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
        side = (side - d * side.dot(d)).normalized()
        up = d.cross(side)
        rings.append([p + (side * math.cos(a) + up * math.sin(a)) * radii[i]
                      for a in (2 * math.pi * k / sides for k in range(sides))])
    return loft(rings, material, caps)


def ball(at, r, material, scale=(1, 1, 1), detail=2):
    me = bpy.data.meshes.new("ball")
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=r)
    bmesh.ops.scale(bm, vec=scale, verts=bm.verts)
    bmesh.ops.translate(bm, vec=at, verts=bm.verts)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat(material))
    o = bpy.data.objects.new("ball", me)
    bpy.context.scene.collection.objects.link(o)
    return o


def boolean(o, cutter):
    m = o.modifiers.new("cut", "BOOLEAN")
    m.operation, m.object, m.solver = "DIFFERENCE", cutter, "EXACT"
    apply(o)
    bpy.data.objects.remove(cutter)
    return o


def join(objects, name, smooth=40):
    """Bir şəbəkəyə birləşdirir, hər material bir hissə qalır."""
    slots, me = [], bpy.data.meshes.new(name)
    bm = bmesh.new()
    for o in objects:
        index = []
        for m in o.data.materials:
            if m not in slots:
                slots.append(m)
            index.append(slots.index(m))
        start = len(bm.faces)
        o.data.transform(o.matrix_world)
        unwrap(o)
        bm.from_mesh(o.data)
        bm.faces.ensure_lookup_table()
        for f in bm.faces[start:]:
            f.material_index = index[f.material_index] if index else 0
        bpy.data.objects.remove(o)
    bm.to_mesh(me)
    bm.free()
    for m in slots:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(smooth))
    return o


def remesh(objects, voxel, triangles, smooth=6):
    """Hissələri bir bütöv yumşaq formaya əridir (əlcək, qar topası)."""
    o = join(objects, "blob")
    m = o.modifiers.new("r", "REMESH")
    m.mode, m.voxel_size = "VOXEL", voxel
    s = o.modifiers.new("s", "SMOOTH")
    s.factor, s.iterations = 0.5, smooth
    apply(o)
    count = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if count > triangles:
        d = o.modifiers.new("d", "DECIMATE")
        d.ratio = triangles / count
        apply(o)
    return o


def snow_on(target, step, depth, floor, inset=0.0, limit=0.45):
    """Modelin üstünə düşən qar: yuxarıdan şüa ilə tapılan səthin üstündə qalın, kənarı yumru qat."""
    from mathutils.bvhtree import BVHTree
    bm = bmesh.new()
    bm.from_mesh(target.data)
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    xs = [v.co.x for v in target.data.vertices]
    ys = [v.co.y for v in target.data.vertices]
    nx, ny = int((max(xs) - min(xs)) / step) + 3, int((max(ys) - min(ys)) / step) + 3
    ox, oy = (max(xs) + min(xs)) / 2 - (nx - 1) * step / 2, (max(ys) + min(ys)) / 2 - (ny - 1) * step / 2
    base = {}
    for i in range(nx):
        for j in range(ny):
            hit, normal, _, _ = tree.ray_cast(Vector((ox + i * step, oy + j * step, 50)), Vector((0, 0, -1)))
            if hit and hit.z > floor and abs(normal.z) > limit:
                base[i, j] = hit.z

    # Güzgü və qulp üstündəki tək topalar atılır, yalnız iri qatlar qalır.
    left = set(base)
    while left:
        group, queue = set(), [next(iter(left))]
        while queue:
            k = queue.pop()
            if k in left:
                left.discard(k)
                group.add(k)
                queue += [(k[0] + a, k[1] + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))]
        if len(group) < 40:
            for k in group:
                del base[k]

    def edge(i, j):
        """Kənardan məsafə (xana)."""
        for d in range(1, 5):
            if any((i + a, j + b) not in base for a in range(-d, d + 1) for b in range(-d, d + 1) if max(abs(a), abs(b)) == d):
                return d
        return 5
    top, bottom, verts, faces = {}, {}, [], []
    for (i, j), z in base.items():
        t = min(1, edge(i, j) / max(1.0, depth / step))
        x, y = ox + i * step, oy + j * step
        lump = 0.5 * math.sin(x * 5.1 + 1.3 * math.sin(y * 3.7)) * math.sin(y * 4.3)
        h = depth * math.sqrt(max(0.0, 1 - (1 - t) ** 2)) * (1 + 0.16 * lump)
        top[i, j] = len(verts)
        verts.append((x, y, z + max(h, depth * 0.3)))
        bottom[i, j] = len(verts)
        verts.append((x, y, z - 0.004))
    for i, j in base:
        q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
        if all(k in base for k in q):
            faces += [tuple(top[k] for k in q)]
            for a, b in zip(q, q[1:] + q[:1]):
                d = (b[0] - a[0], b[1] - a[1])
                out = (d[1], -d[0])
                other = [(a[0] + out[0], a[1] + out[1]), (b[0] + out[0], b[1] + out[1])]
                if not all(k in base for k in other):
                    faces.append((top[a], top[b], bottom[b], bottom[a]))
    o = obj(verts, faces, "snow", "snow")
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    s = o.modifiers.new("s", "SMOOTH")
    s.factor, s.iterations = 0.5, 6
    apply(o)
    o.data.shade_smooth()
    return o


def triangles(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def bake_ao(o, name, size, reach, near=(), floor=True, samples=192):
    """VISUAL_STEP 7: girinti və təmas yerlərinin kölgəsi ikinci UV-yə (st1) bişirilir, Resources/Textures/ao_<ad>.png.
    near: kölgə salan, amma bu modelə aid olmayan hissələr; floor: z = 0-da yer; reach: kölgənin çatdığı məsafə, metr."""
    unwrap(o)
    sc, me = bpy.context.scene, o.data
    # Çoxbucaqlılar burada bölünür: oyun onları başqa cür bölsə, AO yanlış yerə düşür.
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3], ngon_method="EAR_CLIP")
    bm.to_mesh(me)
    bm.free()
    layer = me.uv_layers.new(name="st1")
    me.uv_layers.active = layer
    for x in sc.objects:
        x.select_set(x == o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=1.0 / size, area_weight=0.0, margin_method="FRACTION")
    bpy.ops.object.mode_set(mode="OBJECT")

    extra = []
    if floor:
        extra.append(obj([(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], [(0, 1, 2, 3)], "snow", "floor"))
    hidden = {x: x.hide_render for x in sc.objects}
    for x in sc.objects:
        x.hide_render = x != o and x not in near and x not in extra
    sc.render.engine = "CYCLES"
    sc.cycles.device, sc.cycles.samples, sc.cycles.seed = "CPU", samples, 1
    if sc.world is None:
        sc.world = bpy.data.worlds.new("world")
    sc.world.light_settings.distance = reach
    image = bpy.data.images.new("ao_" + name, size, size, is_data=True)
    image.generated_color = (1, 1, 1, 1)  # boş yer ağdır ki, kiçildiləndə qara sızmasın
    nodes = []
    for m in me.materials:
        n = m.node_tree.nodes.new("ShaderNodeTexImage")
        n.image = image
        m.node_tree.nodes.active = n
        nodes.append((m, n))
    bpy.ops.object.bake(type="AO", margin=size // 64, use_clear=False)
    for m, n in nodes:
        m.node_tree.nodes.remove(n)
    for x, was in hidden.items():
        x.hide_render = was
    for x in extra:
        bpy.data.objects.remove(x)
    me.uv_layers.active = me.uv_layers[0]
    me.uv_layers[0].active_render = True
    os.makedirs(TEXTURES, exist_ok=True)
    sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "BW"
    sc.render.image_settings.compression = 100
    sc.view_settings.view_transform = "Raw"
    image.save_render(os.path.join(TEXTURES, "ao_" + name + ".png"), scene=sc)
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.color_mode = "RGB"
    bpy.data.images.remove(image)


def export(o, name):
    os.makedirs(OUT, exist_ok=True)
    unwrap(o)
    for x in bpy.context.scene.objects:
        x.select_set(x == o)
    o.hide_render = False  # önizləmə başqa modelləri gizlədir, gizli model boş yazılır
    o.name = name
    bpy.context.view_layer.objects.active = o
    bpy.ops.wm.usd_export(filepath=os.path.join(OUT, name + ".usdz"), selected_objects_only=True, export_animation=False,
                          export_materials=True, generate_preview_surface=True, export_lights=False, export_cameras=False,
                          convert_orientation=True, export_global_forward_selection="NEGATIVE_Z", export_global_up_selection="Y",
                          export_uvmaps=True, root_prim_path="/" + name, convert_world_material=False)
    v = [p.co for p in o.data.vertices]
    lo = [round(min(p[k] for p in v), 3) for k in range(3)]
    hi = [round(max(p[k] for p in v), 3) for k in range(3)]
    print("MODEL", name, "üçbucaq", triangles(o), "min", lo, "max", hi)


def preview(objects, path, views, size=(560, 420), lens=45):
    """Silueti yoxlamaq üçün neçə bucaqdan şəkil çəkir: views = [(göz, hədəf)]."""
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sh = sc.display.shading
    sh.light, sh.color_type, sh.show_cavity, sh.show_shadows = "STUDIO", "MATERIAL", True, True
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.film_transparent = False
    for m in bpy.data.materials:
        c = MATERIALS.get(m.name)
        if c:
            m.diffuse_color = (*[min(1, k ** 0.8 * 1.3) for k in c[0]], 1)
    for o in sc.objects:
        o.hide_render = o not in objects
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = lens
    sc.collection.objects.link(cam)
    sc.camera = cam
    files = []
    for i, (eye, target) in enumerate(views):
        cam.location = eye
        cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = f"{path}_{i}.png"
        bpy.ops.render.render(write_still=True)
        files.append(sc.render.filepath)
    bpy.data.objects.remove(cam)
    return files
