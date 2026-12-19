"""Gemeinsame Helfer fuer die Blender-Skripte von TheLongRide.

Alle Koordinaten werden im Roblox-Raum angegeben (x = rechts, y = oben,
z = hinten; vorne ist -z), damit sie direkt zu den Greybox-Massen in
src/server/Builders/RVBuilder.luau passen. Beim Zusammenfuegen werden sie in
den Blender-Raum (z = oben) gedreht. 1 Blender-Einheit = 1 Stud.

Jede Materialgruppe wird zu genau EINEM Mesh-Objekt mit dem Gruppennamen.
In Roblox wird daraus ein MeshPart; Farbe und Material setzt der Code anhand
des Namens (siehe src/shared/AssetLook.luau).
"""

import math

import bmesh
import bpy
from mathutils import Matrix, Vector

# Roblox (x, y, z) -> Blender (-x, z, y). Reine Drehung (Determinante +1).
ROT = Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

# Farben fuer Vorschau-Renders und FBX-Materialien (RGB 0..255).
# Muss zu src/shared/AssetLook.luau passen.
COLORS = {
    "Body_Paint": (222, 212, 186),
    "Body_Lower": (120, 70, 45),
    "Stripe_Orange": (200, 110, 40),
    "Stripe_Brown": (110, 55, 35),
    "Trim_Dark": (30, 30, 32),
    "Chrome": (200, 200, 205),
    "Glass": (120, 140, 150),
    "Light_Head": (255, 245, 215),
    "Light_Tail": (170, 20, 20),
    "Light_Amber": (230, 140, 30),
    "Light_Ceiling": (255, 220, 170),
    "Rubber": (25, 25, 25),
    "Brass": (190, 150, 70),
    "Rust": (95, 55, 35),
    "Wood": (168, 128, 88),
    "Wood_Dark": (100, 68, 46),
    "Wood_Inner": (62, 44, 32),
    "CabDoor": (128, 88, 58),
    "CabHandle": (200, 200, 205),
    "RoofTire": (28, 28, 28),
    "RoofRim": (150, 150, 155),
    "RoofCan": (150, 42, 32),
    "RoofCanCap": (30, 30, 32),
    "Floor": (105, 80, 60),
    "Fabric_Seat": (95, 70, 65),
    "Fabric_Bed": (170, 160, 150),
    "Fabric_Curtain": (120, 95, 70),
    "Fabric_Blanket": (80, 95, 110),
    "Kitchen_Metal": (160, 160, 165),
    "Fridge": (225, 225, 218),
    "Dash": (40, 40, 42),
    "Plate": (235, 235, 225),
    "Plant_Green": (46, 92, 48),
    "Rug_Red": (112, 40, 38),
    "Rug_Cream": (205, 190, 155),
    "Book_Red": (110, 40, 35),
    "Book_Green": (48, 78, 52),
    "Underbody": (45, 45, 45),
    "WheelTire": (28, 28, 28),
    "WheelRim": (190, 190, 195),
    "Bark_Brown": (70, 52, 38),
    "Bark_Dark": (45, 38, 32),
    "Bark_Birch": (215, 210, 200),
    "Bark_Grey": (95, 90, 85),
    "Leaves_Spruce": (30, 55, 38),
    "Leaves_Pine": (45, 70, 40),
    "Leaves_Oak": (55, 80, 35),
    "Leaves_Birch": (95, 120, 50),
    "Leaves_Dry": (110, 85, 45),
    "Leaves_Fir": (24, 48, 36),
    "Leaves_Beech": (60, 88, 40),
    "Leaves_Larch": (125, 140, 55),
    "Leaves_Cypress": (28, 52, 38),
    "Grass_Blade": (78, 110, 48),
    "Fern_Leaf": (46, 92, 40),
    "Flower_White": (235, 235, 228),
    "Flower_Yellow": (225, 200, 70),
    "Flower_Purple": (150, 115, 200),
    "Leaves_Maple": (120, 75, 30),
    "Leaves_Willow": (85, 105, 55),
    "Leaves_Poplar": (70, 100, 45),
    "Leaves_Bush": (45, 70, 35),
    "Bark_Burnt": (22, 20, 19),
    "Ember": (200, 70, 20),
    "Berry": (120, 20, 30),
    "Rock": (105, 105, 100),
    "Moss": (55, 75, 35),
    "Wood_Cut": (175, 140, 95),
    "Marker": (255, 0, 255),
    # Fahrzeuge und Kulisse (build_props.py)
    "Car_Paint": (70, 95, 120),
    "Car_Paint2": (190, 180, 160),
    "Car_Burnt": (40, 34, 30),
    "Pump_Body": (175, 40, 35),
    "Pump_Panel": (225, 220, 205),
    "Concrete": (150, 148, 140),
    "Metal_Old": (110, 115, 115),
    "Poster": (200, 190, 150),
    "Wall_Plaster": (176, 168, 150),
    "Roof_Tar": (52, 52, 55),
    "Roof_Tile": (128, 60, 44),
    "Wood_Siding": (132, 126, 106),
    "Shutter": (58, 80, 64),
    "Trim_White": (204, 198, 184),
    "Sheet_Metal": (135, 140, 140),
    "Sign_Blue": (35, 75, 130),
    "Barrel_Red": (150, 42, 32),
    "Barrel_Blue": (40, 72, 130),
    "Tent_Fabric": (72, 100, 62),
    "Trailer_Paint": (205, 198, 180),
    "Ceramic": (215, 215, 205),
    "Cable": (20, 20, 20),
}

# Bruecken: mehrere Farbtoene je Material (Pigmente), jeweils ein Mesh pro Ton
for _i, _c in enumerate([(138, 134, 124), (118, 114, 106), (152, 140, 118), (100, 104, 100)], 1):
    COLORS["Stone_%d" % _i] = _c
for _i, _c in enumerate([(138, 62, 46), (120, 52, 40), (156, 84, 58), (96, 48, 40)], 1):
    COLORS["Brick_%d" % _i] = _c
for _i, _c in enumerate([(128, 96, 66), (108, 80, 56), (150, 118, 82), (88, 68, 50), (118, 108, 92)], 1):
    COLORS["Plank_%d" % _i] = _c
COLORS.update({
    "Fur_Deer": (182, 124, 66),
    "Fur_Dark": (128, 86, 50),
    "Fur_Leg": (196, 152, 100),
    "Fur_Light": (222, 206, 180),
    "Antler": (205, 190, 150),
    "Hoof": (35, 30, 28),
    "Eye_Dark": (18, 16, 16),
    "Steel_Green": (52, 88, 70),
    "Steel_Blue": (46, 78, 118),
    "Steel_Red": (128, 40, 34),
    "Steel_Grey": (120, 124, 126),
    "Rope": (150, 128, 88),
    "Lamp_Glass": (255, 226, 160),
    "Paint_White": (222, 220, 210),
    "Paint_Yellow": (218, 176, 40),
    "Graffiti_Red": (190, 40, 50),
    "Graffiti_Blue": (50, 110, 200),
    "Lichen": (150, 160, 90),
    "Mortar": (176, 170, 156),
    "Asphalt_Worn": (62, 62, 66),
    "Bark_Pale": (150, 142, 128),
    "Corn_Stalk": (146, 128, 72),
    "Corn_Cob": (196, 160, 56),
    "Wheat_Stalk": (176, 152, 84),
    "Wheat_Ear": (205, 170, 80),
    "Wheat_Cattail": (92, 60, 40),
    "Bone": (208, 200, 176),
    "Barn_Red": (128, 44, 36),
    "Barn_RedDark": (104, 36, 30),
    "Roof_Metal": (112, 116, 118),
    "Camo_Green": (66, 80, 52),
    "Camo_Brown": (108, 82, 54),
    "Camo_Black": (30, 32, 29),
})

# Zu jedem Laub zwei Farbtoene (heller und dunkler), damit Kronen lebendig wirken.
for _k in [k for k in COLORS if k.startswith("Leaves_")]:
    _r, _g, _b = COLORS[_k]
    COLORS[_k + "Light"] = tuple(min(255, int(c * 1.3 + 8)) for c in (_r, _g, _b))
    COLORS[_k + "Dark"] = tuple(int(c * 0.72) for c in (_r, _g, _b))

# Glaettung: Kanten unter diesem Winkel werden weich gezeichnet (Rundungen,
# Bevels, Zylinder), schaerfere Kanten bleiben hart. Laub weicher als Blech.
SMOOTH_ANGLE = {
    "Leaves_": 75,
    "Grass_": 75,
    "Fern_": 75,
    "Flower_": 75,
    "Moss": 75,
    "Lichen": 75,
    "Corn_": 75,
    "Wheat_": 75,
    "Rock": 45,
    "Glass": 0,
    "Door_Glass": 0,
}
DEFAULT_SMOOTH_ANGLE = 35


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _materials.clear()  # alte Materialien sind nach dem Zuruecksetzen ungueltig


class Builder:
    """Sammelt Geometrie je Materialgruppe in einem BMesh."""

    def __init__(self):
        self.groups = {}

    def _group(self, name):
        if name not in self.groups:
            self.groups[name] = bmesh.new()
        return self.groups[name]

    def merge(self, group, bm, matrix=Matrix(), already_blender=False):
        """Fuegt ein temporaeres BMesh (im Roblox-Raum) in eine Gruppe ein."""
        m = matrix if already_blender else ROT @ matrix
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        me = bpy.data.meshes.new("tmp")
        bm.to_mesh(me)
        bm.free()
        self._group(group).from_mesh(me)
        bpy.data.meshes.remove(me)

    # --- Grundformen (Roblox-Raum) --------------------------------------
    def box(self, group, center, size, bevel=0.0, seg=2, rot=Matrix()):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
        if bevel > 0:
            limit = min(size) * 0.49
            bmesh.ops.bevel(
                bm,
                geom=list(bm.edges),
                offset=min(bevel, limit),
                offset_type="OFFSET",
                segments=seg,
                profile=0.5,
                affect="EDGES",
                clamp_overlap=True,
            )
        self.merge(group, bm, Matrix.Translation(Vector(center)) @ rot)

    def cyl(self, group, center, radius, depth, axis="y", seg=16, radius2=None, rot=Matrix()):
        bm = bmesh.new()
        bmesh.ops.create_cone(
            bm,
            cap_ends=True,
            cap_tris=False,
            segments=seg,
            radius1=radius,
            radius2=radius if radius2 is None else radius2,
            depth=depth,
        )
        # create_cone liegt entlang der lokalen Z-Achse (hier: Roblox z)
        align = {
            "z": Matrix(),
            "x": Matrix.Rotation(math.radians(90), 4, "Y"),
            "y": Matrix.Rotation(math.radians(-90), 4, "X"),
        }[axis]
        self.merge(group, bm, Matrix.Translation(Vector(center)) @ rot @ align)

    def sphere(self, group, center, radius, scale=(1, 1, 1), seg=12, rings=8, rot=Matrix()):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=radius)
        bmesh.ops.scale(bm, vec=Vector(scale), verts=bm.verts)
        self.merge(group, bm, Matrix.Translation(Vector(center)) @ rot)

    def ico(self, group, center, radius, scale=(1, 1, 1), subdiv=2, jitter=0.0, rng=None, rot=Matrix()):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
        if jitter > 0 and rng is not None:
            for v in bm.verts:
                v.co *= 1.0 + rng.uniform(-jitter, jitter)
        bmesh.ops.scale(bm, vec=Vector(scale), verts=bm.verts)
        self.merge(group, bm, Matrix.Translation(Vector(center)) @ rot)

    def torus(self, group, center, major, minor, axis="z", seg=24, ring=8, rot=Matrix()):
        """Ring um die angegebene Achse."""
        self.lathe(
            group,
            center,
            [(major + minor * math.cos(a), minor * math.sin(a))
             for a in [2 * math.pi * i / ring for i in range(ring)]],
            axis=axis,
            seg=seg,
            closed=True,
            rot=rot,
        )

    def lathe(self, group, center, profile, axis="x", seg=24, closed=False, rot=Matrix()):
        """Drehkoerper. profile = Liste (radius, position_entlang_achse)."""
        bm = bmesh.new()
        rings = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            ring = []
            for r, t in profile:
                # lokale Achse = Z, Radius in XY
                ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), t)))
            rings.append(ring)
        n = len(profile)
        for i in range(seg):
            a, b = rings[i], rings[(i + 1) % seg]
            last = n if closed else n - 1
            for j in range(last):
                j2 = (j + 1) % n
                bm.faces.new((a[j], b[j], b[j2], a[j2]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        align = {
            "z": Matrix(),
            "x": Matrix.Rotation(math.radians(90), 4, "Y"),
            "y": Matrix.Rotation(math.radians(-90), 4, "X"),
        }[axis]
        self.merge(group, bm, Matrix.Translation(Vector(center)) @ rot @ align)

    def tube(self, group, points, radius, seg=8, taper_to=None):
        """Rohr entlang einer Punktliste (Roblox-Raum), z. B. fuer Aeste."""
        bm = bmesh.new()
        rings = []
        count = len(points)
        for i, p in enumerate(points):
            p = Vector(p)
            if i < count - 1:
                d = (Vector(points[i + 1]) - p).normalized()
            else:
                d = (p - Vector(points[i - 1])).normalized()
            up = Vector((0, 1, 0)) if abs(d.y) < 0.95 else Vector((1, 0, 0))
            side = d.cross(up).normalized()
            up2 = side.cross(d).normalized()
            t = i / max(count - 1, 1)
            r = radius if taper_to is None else radius + (taper_to - radius) * t
            ring = []
            for k in range(seg):
                a = 2 * math.pi * k / seg
                ring.append(bm.verts.new(p + (side * math.cos(a) + up2 * math.sin(a)) * r))
            rings.append(ring)
        for i in range(count - 1):
            a, b = rings[i], rings[i + 1]
            for k in range(seg):
                k2 = (k + 1) % seg
                bm.faces.new((a[k], a[k2], b[k2], b[k]))
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.merge(group, bm, Matrix())

    def arc(self, group, center, r_in, r_out, x0, x1, a0, a1, seg=16):
        """Gebogenes Band um die x-Achse (z. B. Radlauf). Winkel in Grad,
        0 = nach vorne (-z), 90 = nach oben."""
        bm = bmesh.new()
        cx, cy, cz = center
        rows = []
        for i in range(seg + 1):
            a = math.radians(a0 + (a1 - a0) * i / seg)
            dy, dz = math.sin(a), -math.cos(a)
            ring = []
            for r, x in ((r_in, x0), (r_out, x0), (r_out, x1), (r_in, x1)):
                ring.append(bm.verts.new((cx + x, cy + dy * r, cz + dz * r)))
            rows.append(ring)
        for i in range(seg):
            a, b2 = rows[i], rows[i + 1]
            for k in range(4):
                k2 = (k + 1) % 4
                bm.faces.new((a[k], a[k2], b2[k2], b2[k]))
        bm.faces.new(rows[0])
        bm.faces.new(list(reversed(rows[-1])))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.merge(group, bm, Matrix())

    def prism(self, group, center, width, height, depth, rot=Matrix()):
        """Dreiecksprisma (Giebel): Grundkante width (x) bei center.y, Spitze height darueber, Tiefe depth (z)."""
        bm = bmesh.new()
        w, d = width / 2, depth / 2
        pts = [(-w, 0.0), (w, 0.0), (0.0, height)]
        front = [bm.verts.new((x, y, -d)) for x, y in pts]
        back = [bm.verts.new((x, y, d)) for x, y in pts]
        bm.faces.new(front)
        bm.faces.new(back[::-1])
        for i in range(3):
            j = (i + 1) % 3
            bm.faces.new((front[i], back[i], back[j], front[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.merge(group, bm, Matrix.Translation(Vector(center)) @ rot)

    def add_blender_mesh(self, group, mesh):
        """Fertiges Mesh (bereits im Blender-Raum) uebernehmen."""
        bm = bmesh.new()
        bm.from_mesh(mesh)
        self.merge(group, bm, Matrix(), already_blender=True)

    # --- Ausgabe ---------------------------------------------------------
    def build_objects(self, prefix=""):
        objs = []
        for name, bm in self.groups.items():
            me = bpy.data.meshes.new(prefix + name)
            bm.to_mesh(me)
            bm.free()
            me.validate()
            obj = bpy.data.objects.new(prefix + name, me)
            bpy.context.scene.collection.objects.link(obj)
            obj.data.materials.append(material(name))
            angle = DEFAULT_SMOOTH_ANGLE
            for k in sorted(SMOOTH_ANGLE, key=len, reverse=True):
                if name.startswith(k):
                    angle = SMOOTH_ANGLE[k]
                    break
            if angle > 0:
                for poly in me.polygons:
                    poly.use_smooth = True
                me.set_sharp_from_angle(angle=math.radians(angle))
            else:
                for poly in me.polygons:
                    poly.use_smooth = False
            objs.append(obj)
        self.groups = {}
        return objs


_materials = {}


def material(group):
    key = group
    for k in sorted(COLORS, key=len, reverse=True):  # laengste Vorsilbe zuerst
        if group.startswith(k):
            key = k
            break
    if key in _materials:
        return _materials[key]
    mat = bpy.data.materials.new(key)
    r, g, b = COLORS.get(key, (200, 200, 200))
    mat.diffuse_color = (srgb(r), srgb(g), srgb(b), 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (srgb(r), srgb(g), srgb(b), 1.0)
        bsdf.inputs["Roughness"].default_value = 0.7
        if key == "Glass":
            bsdf.inputs["Alpha"].default_value = 0.45
        if key.startswith("Light_"):
            bsdf.inputs["Emission Color"].default_value = (srgb(r), srgb(g), srgb(b), 1.0)
            bsdf.inputs["Emission Strength"].default_value = 2.0
        if key == "Chrome":
            bsdf.inputs["Metallic"].default_value = 1.0
            bsdf.inputs["Roughness"].default_value = 0.25
    _materials[key] = mat
    return mat


def srgb(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def triangle_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def export_fbx(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=True,
        object_types={"MESH"},
        axis_forward="-Z",
        axis_up="Y",
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL",
        mesh_smooth_type="FACE",
        use_mesh_modifiers=True,
        add_leaf_bones=False,
        bake_anim=False,
    )


def render_preview(path, objects, cam_loc, look_at, lens=35, size=(960, 600), samples=24, sun_angle=(50, 0, 30),
                   clip_start=0.1, ground_z=None, ground_color=(70, 78, 55), point_lights=(), sun_energy=3.2):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.device = "CPU"
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("World") if scene.world is None else scene.world
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.42, 0.5, 0.62, 1)
        bg.inputs["Strength"].default_value = 0.9

    for o in list(scene.collection.objects):
        if o.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(o)

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = lens
    cam_data.clip_start = clip_start
    cam_data.clip_end = 1000
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = Vector(cam_loc)
    direction = Vector(look_at) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    ground = None
    if ground_z is not None:
        gm = bpy.data.meshes.new("Ground")
        gbm = bmesh.new()
        bmesh.ops.create_grid(gbm, x_segments=1, y_segments=1, size=400)
        bmesh.ops.translate(gbm, vec=Vector((0, 0, ground_z)), verts=gbm.verts)
        gbm.to_mesh(gm)
        gbm.free()
        ground = bpy.data.objects.new("Ground", gm)
        gmat = bpy.data.materials.new("GroundMat")
        gmat.use_nodes = True
        gb = gmat.node_tree.nodes.get("Principled BSDF")
        if gb:
            gb.inputs["Base Color"].default_value = tuple(srgb(c) for c in ground_color) + (1.0,)
            gb.inputs["Roughness"].default_value = 0.95
        gm.materials.append(gmat)
        scene.collection.objects.link(ground)
        objects = list(objects) + [ground]

    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = sun_energy
    sun_data.color = (1.0, 0.93, 0.82)
    sun_data.angle = math.radians(3)
    sun = bpy.data.objects.new("Sun", sun_data)
    sun.rotation_euler = tuple(math.radians(a) for a in sun_angle)
    scene.collection.objects.link(sun)

    lamps = []
    for loc, watt in point_lights:  # loc im Blender-Raum
        ld = bpy.data.lights.new("PL", "POINT")
        ld.energy = watt
        ld.color = (1.0, 0.86, 0.66)
        ld.shadow_soft_size = 0.8
        lo = bpy.data.objects.new("PL", ld)
        lo.location = Vector(loc)
        scene.collection.objects.link(lo)
        lamps.append(lo)

    hidden = []
    for o in scene.collection.objects:
        if o.type == "MESH" and o not in objects:
            o.hide_render = True
            hidden.append(o)
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for o in hidden:
        o.hide_render = False
    bpy.data.objects.remove(cam)
    bpy.data.objects.remove(sun)
    for lo in lamps:
        bpy.data.objects.remove(lo)
    if ground is not None:
        bpy.data.objects.remove(ground)
