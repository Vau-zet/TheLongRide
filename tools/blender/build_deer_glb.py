"""Reh aus der mitgelieferten Datei source/Reh_Modell_Blender.glb fuer Roblox aufbereiten.

Aufruf:  python build_deer_glb.py <ausgabeordner>
Die GLB ist Z-oben (Hoehe = glTF-z, Laenge = glTF-x, Kopf bei +x). Das Skript
  * wirft die Bodenplatte raus, reduziert die dicken Kugeln (Decimate),
  * dreht/skaliert ins Roblox-Modell (Hufe y=0, vorne = -z, Skalierung SCALE),
  * fasst Teile je (Material, Gruppe) zusammen (max. 20000 Dreiecke je Teil) und benennt sie
    nach dem Schema von build_wildlife.py (..._Head, ..._Tail, ..._LegXYUp/Low, Rest = Rumpf),
  * schreibt DeerRig.luau mit Gelenken, die aus der Geometrie berechnet werden.
"""
import math
import os
import sys

import bpy  # noqa: F401
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rbxlib  # noqa: E402
import build_wildlife as bw  # noqa: E402

SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "source", "Reh_Modell_Blender.glb")
SCALE = 2.0
MATS = {"Material_0": "Fur_Deer", "Material_1": "Fur_Light", "Material_2": "Eye_Dark", "Material_3": "Fur_Dark",
        "Material_4": "Fur_Light", "Material_5": "Hoof", "Material_6": "Antler"}


def bbox(o):
    pts = [o.matrix_world @ Vector(c) for c in o.bound_box]
    return [min(p[i] for p in pts) for i in range(3)], [max(p[i] for p in pts) for i in range(3)]


def main():
    out = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
    os.makedirs(os.path.join(out, "Props"), exist_ok=True)
    os.makedirs(os.path.join(out, "previews"), exist_ok=True)
    rbxlib.reset_scene()
    bpy.ops.import_scene.gltf(filepath=SRC)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name != "Display_ground"]
    for o in bpy.context.scene.objects:
        if o.name == "Display_ground":
            bpy.data.objects.remove(o)
    # Dicke Kugeln ausduennen
    for o in meshes:
        if len(o.data.polygons) > 1000:
            bpy.context.view_layer.objects.active = o
            m = o.modifiers.new("dec", "DECIMATE")
            m.ratio = 0.35
            bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.context.view_layer.update()

    # glTF-Import (Blender-Raum b) -> Roblox-Raum r: r = (bz, -by, -bx) * SCALE, Hufe auf y = 0
    ymin = min(-bbox(o)[1][1] for o in meshes)  # kleinste Hoehe (= -max by)
    def to_rbx(b):
        return Vector((b.z * SCALE, (-b.y - ymin) * SCALE, -b.x * SCALE))

    info = {}
    for o in meshes:
        lo, hi = bbox(o)
        c = [to_rbx(Vector((x, y, z))) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
        info[o.name] = (Vector((min(p.x for p in c), min(p.y for p in c), min(p.z for p in c))),
                        Vector((max(p.x for p in c), max(p.y for p in c), max(p.z for p in c))))

    def leg_tag(idx):
        lo, hi = info["Upper_leg_%s" % idx]
        c = (lo + hi) / 2
        return "Leg%s%s" % ("F" if c.z < 0 else "B", "L" if c.x < 0 else "R")

    tags = {str(i): leg_tag(i) for i in range(4)}
    print("Beine:", tags)

    def group_of(name):
        if name.startswith(("Head", "Muzzle", "Nose", "Eye", "Ear", "Antler")):
            return "Head"
        if name.startswith("Tail"):
            return "Tail"
        for part, seg in (("Upper_leg_", "Up"), ("Lower_leg_", "Low"), ("Hoof_", "Low")):
            if name.startswith(part):
                return tags[name[len(part)]] + seg
        return "Body"

    # Geometrie nach Roblox-Raum umrechnen und je (Material, Gruppe) sammeln
    buckets = {}
    for o in meshes:
        me = o.data
        for v in me.vertices:
            v.co = rbxlib.ROT @ to_rbx(o.matrix_world @ v.co)
        o.matrix_world = o.matrix_world.__class__.Identity(4)
        o.parent = None
        mat = MATS[o.data.materials[0].name]
        g = group_of(o.name)
        if o.name.startswith("Eye_glint"):
            g = "HeadGlint"
        buckets.setdefault((mat, g), []).append(o)
    bpy.context.view_layer.update()

    result = []
    for (mat, g), objs in sorted(buckets.items()):
        chunks, cur, n = [], [], 0
        for o in objs:
            t = rbxlib.triangle_count(o)
            if n + t > 19000 and cur:
                chunks.append(cur)
                cur, n = [], 0
            cur.append(o)
            n += t
        chunks.append(cur)
        for i, ch in enumerate(chunks):
            bpy.ops.object.select_all(action="DESELECT")
            for o in ch:
                o.select_set(True)
            bpy.context.view_layer.objects.active = ch[0]
            if len(ch) > 1:
                bpy.ops.object.join()
            o = bpy.context.view_layer.objects.active
            o.name = "%s_%s%s" % (mat, "Body" if g == "Body" else g, "" if i == 0 else str(i + 1))
            o.data.name = o.name
            o.data.materials.clear()
            o.data.materials.append(rbxlib.material(o.name))
            for p in o.data.polygons:
                p.use_smooth = True
            result.append(o)
    # Rumpf-Bezugsteil heisst Fur_Deer_Body
    total = 0
    for o in result:
        t = rbxlib.triangle_count(o)
        total += t
        if t > 20000:
            raise SystemExit("%s: %d Dreiecke" % (o.name, t))
    print("  Deer %d Dreiecke in %d Teilen" % (total, len(result)))

    # Gelenke aus der Geometrie
    j = {}
    lo, hi = info["Head"]
    j["head"] = (0.0, lo.y + 0.25 * (hi.y - lo.y), hi.z - 0.1 * (hi.z - lo.z))
    lo, hi = info["Tail"]
    j["tail"] = (0.0, hi.y, hi.z)
    for i in range(4):
        tag = tags[str(i)]
        ulo, uhi = info["Upper_leg_%s" % i]
        llo, lhi = info["Lower_leg_%s" % i]
        cx = (ulo.x + uhi.x) / 2
        j["hip" + tag[3:]] = (cx, uhi.y, (ulo.z + uhi.z) / 2)
        j["knee" + tag[3:]] = (cx, lhi.y, (llo.z + lhi.z) / 2)
    parts, _ = bw.rig_data(result)
    bw.write_rig(os.path.join(out, "DeerRig.luau"), parts, j)
    rbxlib.export_fbx(os.path.join(out, "Props", "Deer.fbx"), result)
    for o in result:
        o.rotation_euler.z += math.radians(-35)
    bpy.context.view_layer.update()
    rbxlib.render_preview(os.path.join(out, "previews", "wildlife.png"), result, cam_loc=(14, -16, 7),
                          look_at=(0, 0, 4), lens=40, size=(1000, 700), samples=48, sun_angle=(55, 0, -40), ground_z=0)
    rbxlib.render_preview(os.path.join(out, "previews", "wildlife_head.png"), result, cam_loc=(-6.5, -12.5, 7.4),
                          look_at=(-1.6, -2.4, 5.3), lens=55, size=(1000, 700), samples=32, sun_angle=(55, 0, -40), ground_z=0)


if __name__ == "__main__":
    main()
