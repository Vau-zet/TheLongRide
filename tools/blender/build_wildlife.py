"""Baut Tiere fuer TheLongRide (Wildwechsel auf der Strasse).

Aufruf:  python build_wildlife.py <ausgabeordner>
Ergebnis: <ausgabe>/Props/Deer.fbx, <ausgabe>/previews/wildlife.png und
          <ausgabe>/DeerRig.luau (Gelenkpositionen fuer die Animation, nach
          src/server/Systems/DeerRig.luau kopieren).
Modelle stehen mit den Hufen auf y = 0, Blick/Vorne = -z (Roblox-Raum).

Das Reh (Europaeisches Reh, Sommerfell) besteht aus mehreren Einzelteilen, damit das Spiel
Beine, Kopf und Schwanz bewegen kann. Teilenamen (muessen mit dem Materialnamen beginnen):
  Fur_Deer_Body ...... Rumpf (Bezugsteil), alle Teile ohne Leg/Head/Tail hangen starr daran
  *_Head*  ........... Kopf, Ohren, Augen, Nase, Geweih (drehen um das Genick)
  *_Tail* ............ Schwanz
  *_LegXYUp / LegXYLow  X=F(vorn)/B(hinten), Y=L/R; Low dreht zusaetzlich im Knie/Sprunggelenk
"""

import json
import math
import os
import sys

import bpy  # noqa: F401
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rbxlib  # noqa: E402


def ry(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Y")


def rx(deg):
    return Matrix.Rotation(math.radians(deg), 4, "X")


def rz(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Z")


# Gelenke (Roblox-Raum, Ruhepose). x ist die Seite (+x = rechts, -z = vorne)
LIFT = 0.35  # Koerper hoeher auf laengeren, schlankeren Beinen (Vorlage: Europaeisches Reh)
HEAD_J = (0.0, 5.05 + LIFT, -2.95)
TAIL_J = (0.0, 4.0 + LIFT, 2.7)
SHOULDER_Y, SHOULDER_Z = 3.15 + LIFT, -1.25
HIP_Y, HIP_Z = 3.4 + LIFT, 1.55
LEG_X = 0.45
FRONT_KNEE = (1.9, -1.2)  # (y, z)
HIND_HOCK = (2.0, 2.1)
FRONT_FOOT_Z = -1.28
HIND_FOOT_Z = 1.78


def leg_joints():
    j = {}
    for fb in ("F", "B"):
        for lr, sx in (("L", -1), ("R", 1)):
            x = sx * LEG_X
            if fb == "F":
                j["hip" + fb + lr] = (x, SHOULDER_Y, SHOULDER_Z)
                j["knee" + fb + lr] = (x, FRONT_KNEE[0], FRONT_KNEE[1])
            else:
                j["hip" + fb + lr] = (x, HIP_Y, HIP_Z)
                j["knee" + fb + lr] = (x, HIND_HOCK[0], HIND_HOCK[1])
    return j


def deer(b):
    L = LIFT
    # ---------------- Rumpf: schlanker Keil, Hinterteil hoeher, Bauch hochgezogen ----------------
    G = "Fur_Deer_Body"
    b.sphere(G, (0, 3.55 + L, -1.0), 1.0, scale=(0.66, 0.86, 1.4), seg=18, rings=12)  # Brustkorb
    b.sphere(G, (0, 3.6 + L, 0.4), 1.0, scale=(0.62, 0.74, 1.45), seg=18, rings=12)  # Flanke (Taille)
    b.sphere(G, (0, 3.8 + L, 1.55), 1.0, scale=(0.72, 0.92, 1.15), seg=18, rings=12)  # Keule
    for sx in (-1, 1):
        b.sphere(G, (sx * 0.46, 3.3 + L, -1.2), 1.0, scale=(0.3, 0.8, 0.65), seg=12, rings=8)  # Schulter
        b.sphere(G, (sx * 0.52, 3.3 + L, 1.7), 1.0, scale=(0.32, 0.95, 0.8), seg=12, rings=8)  # Oberschenkel
    # Hals: kraeftig am Ansatz, schraeg nach vorne-oben, Kopf eher waagerecht getragen
    b.tube(G, [(0, 3.95 + L, -1.7), (0, 4.3 + L, -2.1), (0, 4.62 + L, -2.5), HEAD_J], 0.62, seg=14, taper_to=0.34)
    b.sphere(G, (0, 4.3 + L, -1.35), 1.0, scale=(0.36, 0.3, 0.75), seg=12, rings=8)  # Widerrist
    # weisser Spiegel, auch seitlich sichtbar
    for sx in (-1, 1):
        b.sphere("Fur_Light_Rump", (sx * 0.22, 3.85 + L, 2.6), 1.0, scale=(0.3, 0.5, 0.22), seg=10, rings=6,
                 rot=rz(sx * 12))
        b.sphere("Fur_Light_Rump", (sx * 0.5, 3.75 + L, 2.35), 1.0, scale=(0.12, 0.38, 0.3), seg=8, rings=6)

    # ---------------- Kopf: graues Gesicht, helles Kinn, schwarze Nase ----------------
    hx, hy, hz = 0.0, 0.0 + L, -0.2  # Kopf sitzt weiter vorne/oben am Hals
    H = "Fur_Deer_Head"
    b.sphere(H, (hx, 5.3 + hy, -3.15 + hz), 1.0, scale=(0.34, 0.38, 0.58), seg=16, rings=10, rot=rx(25))
    b.sphere(H, (hx, 5.1 + hy, -3.5 + hz), 1.0, scale=(0.28, 0.28, 0.55), seg=14, rings=8, rot=rx(25))
    b.tube(H, [(0, 5.2 + hy, -3.5 + hz), (0, 5.02 + hy, -3.95 + hz), (0, 4.93 + hy, -4.28 + hz)],
           0.24, seg=12, taper_to=0.16)
    b.tube(H, [(0, 4.97 + hy, -3.3 + hz), (0, 4.84 + hy, -3.9 + hz), (0, 4.86 + hy, -4.25 + hz)],
           0.17, seg=10, taper_to=0.13)
    b.sphere("Fur_Light_HeadMuzzle", (0, 4.9 + hy, -4.2 + hz), 1.0, scale=(0.2, 0.17, 0.2), seg=10, rings=6)
    b.sphere("Eye_Dark_HeadNose", (0, 5.0 + hy, -4.38 + hz), 1.0, scale=(0.15, 0.11, 0.1), seg=10, rings=6)
    for sx in (-1, 1):
        b.sphere("Eye_Dark_HeadEyes", (sx * 0.29, 5.38 + hy, -3.42 + hz), 0.1, seg=10, rings=8)
        b.sphere("Fur_Light_HeadBrow", (sx * 0.26, 5.5 + hy, -3.38 + hz), 1.0, scale=(0.1, 0.04, 0.12), seg=8, rings=5)
        ear = rz(sx * -38) @ rx(-10)
        b.sphere("Fur_Deer_HeadEars", (sx * 0.5, 5.75 + hy, -2.98 + hz), 1.0, scale=(0.05, 0.52, 0.26), seg=12,
                 rings=8, rot=ear)
        b.sphere("Fur_Light_HeadEarIn", (sx * 0.47, 5.75 + hy, -3.0 + hz), 1.0, scale=(0.03, 0.42, 0.18), seg=12,
                 rings=8, rot=ear)
        # Geweih: hohe, schlanke Stangen, leicht V-foermig, kleine Enden (Vorlage: Rehbock)
        base = (sx * 0.15, 5.62 + hy, -3.05 + hz)
        m1 = (sx * 0.22, 6.2 + hy, -3.1 + hz)
        m2 = (sx * 0.34, 6.8 + hy, -3.2 + hz)
        m3 = (sx * 0.42, 7.25 + hy, -3.3 + hz)
        b.tube("Antler_HeadHorns", [base, m1, m2, m3], 0.07, seg=7, taper_to=0.025)
        b.tube("Antler_HeadHorns", [m1, (sx * 0.2, 6.4 + hy, -3.35 + hz), (sx * 0.15, 6.7 + hy, -3.5 + hz)], 0.045,
               seg=6, taper_to=0.015)
        b.sphere("Antler_HeadHorns", (sx * 0.15, 5.66 + hy, -3.05 + hz), 0.12, scale=(1.3, 0.6, 1.3), seg=10, rings=6)

    # ---------------- Schwanz ----------------
    b.sphere("Fur_Deer_Tail", (0, 3.95 + L, 2.78), 1.0, scale=(0.1, 0.18, 0.1), seg=8, rings=6, rot=rx(-20))

    # ---------------- Beine: lang, schlank, heller als der Rumpf ----------------
    for fb in ("F", "B"):
        for lr, sx in (("L", -1), ("R", 1)):
            x = sx * LEG_X
            tag = "Leg" + fb + lr
            if fb == "F":
                hip = (x, SHOULDER_Y, SHOULDER_Z)
                knee = (x, FRONT_KNEE[0], FRONT_KNEE[1])
                foot = (x, 0.46, FRONT_FOOT_Z)
                b.tube("Fur_Deer_" + tag + "Up", [hip, (x, 2.7, -1.22), knee], 0.26, seg=10, taper_to=0.15)
                b.sphere("Fur_Deer_" + tag + "Up", knee, 0.15, seg=10, rings=6)
                b.tube("Fur_Leg_" + tag + "Low", [knee, (x, 1.2, -1.25), foot], 0.115, seg=8, taper_to=0.08)
            else:
                hip = (x, HIP_Y, HIP_Z)
                knee = (x, HIND_HOCK[0], HIND_HOCK[1])
                foot = (x, 0.46, HIND_FOOT_Z)
                b.tube("Fur_Deer_" + tag + "Up", [hip, (x, 2.8, 1.95), knee], 0.36, seg=10, taper_to=0.15)
                b.sphere("Fur_Deer_" + tag + "Up", knee, 0.15, seg=10, rings=6)
                b.tube("Fur_Leg_" + tag + "Low", [knee, (x, 1.25, 1.9), foot], 0.115, seg=8, taper_to=0.08)
            fx, fz = foot[0], foot[2]
            b.sphere("Fur_Leg_" + tag + "Low", (fx, 0.46, fz), 0.1, seg=8, rings=6)
            for dx in (-0.06, 0.06):
                b.cyl("Hoof_" + tag + "Low", (fx + dx, 0.17, fz - 0.03), 0.075, 0.34, axis="y", seg=6, radius2=0.05)
            b.sphere("Hoof_" + tag + "Low", (fx, 0.55, fz + 0.1), 0.045, seg=6, rings=4)


def _smooth_obj(o, voxel, ratio=0.6, smooth_iter=4):
    """Teile eines Objekts zu EINER nahtlosen Huelle verschmelzen (Voxel-Remesh), glaetten, reduzieren."""
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    o.data.remesh_voxel_size = voxel
    bpy.ops.object.voxel_remesh()
    m = o.modifiers.new("sm", "SMOOTH")
    m.factor = 0.8
    m.iterations = smooth_iter
    bpy.ops.object.modifier_apply(modifier=m.name)
    m = o.modifiers.new("dec", "DECIMATE")
    m.ratio = ratio
    bpy.ops.object.modifier_apply(modifier=m.name)
    for poly in o.data.polygons:
        poly.use_smooth = True
    o.data.update()


def _new_obj(name, bm):
    from rbxlib import material

    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(material(name))
    for poly in me.polygons:
        poly.use_smooth = True
    return obj


def add_fur(body, seed=5):
    """Fellbuescheln: tausende kleine, nach hinten gelegte Spitzen auf der Rumpfhuelle, je nach Lage
    in drei Fellfarben (Rueckenstreifen dunkel, Bauch hell, Flanke normal)."""
    import bmesh
    import random
    from mathutils import Vector

    rng = random.Random(seed)
    me = body.data
    me.calc_loop_triangles()
    tris = list(me.loop_triangles)
    areas = [t.area for t in tris]
    groups = {"Fur_Deer_BodyFur": bmesh.new(), "Fur_Dark_BodyFur": bmesh.new(), "Fur_Light_BodyFur": bmesh.new(),
              "Fur_Leg_BodyFur": bmesh.new()}
    back = Vector((0, 1, 0))  # Blender +y = Roblox +z (nach hinten)
    placed = 0
    for t in rng.choices(tris, weights=areas, k=4200):
        a, b_, c = [me.vertices[i].co for i in t.vertices]
        u, v = rng.random(), rng.random()
        if u + v > 1:
            u, v = 1 - u, 1 - v
        p = a + (b_ - a) * u + (c - a) * v
        n = Vector(t.normal).normalized()
        if n.z > 0.7 and abs(p.x) < 0.35:
            g = "Fur_Dark_BodyFur" if rng.random() < 0.55 else "Fur_Deer_BodyFur"
        elif n.z < -0.35:
            g = "Fur_Light_BodyFur" if rng.random() < 0.85 else "Fur_Deer_BodyFur"
        else:
            g = "Fur_Leg_BodyFur" if rng.random() < 0.3 else "Fur_Deer_BodyFur"
        d = back + Vector((0, 0, -0.5)) + Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2)))
        d = d - n * d.dot(n)
        if d.length < 1e-4:
            continue
        ax = (d.normalized() * 0.8 + n * 0.45).normalized()
        L = rng.uniform(0.2, 0.34)
        w = rng.uniform(0.09, 0.15)
        side = ax.cross(n)
        if side.length < 1e-4:
            continue
        side.normalize()
        up = n
        base = p - n * 0.05
        v0 = base + side * w
        v1 = base - side * w
        v2 = base + up * w * 0.7
        tip = base + ax * L + n * 0.04
        bm = groups[g]
        vs = [bm.verts.new(x) for x in (v0, v1, v2, tip)]
        for f in ((vs[0], vs[1], vs[3]), (vs[1], vs[2], vs[3]), (vs[2], vs[0], vs[3])):
            try:
                bm.faces.new(f)
            except ValueError:
                pass
        placed += 1
    out = []
    for name, bm in groups.items():
        if len(bm.faces):
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            out.append(_new_obj(name, bm))
        else:
            bm.free()
    return out


def finish_deer(objs):
    """Rumpf/Kopf verschmelzen, Fell auflegen. Gibt die neue Objektliste zurueck."""
    for o in objs:
        if o.name.startswith("Fur_Deer_Body"):
            body = o
            _smooth_obj(o, 0.11, ratio=0.55, smooth_iter=2)
        elif o.name == "Fur_Deer_Head":
            _smooth_obj(o, 0.05, ratio=0.6, smooth_iter=3)
    return objs + add_fur(body)


def rig_data(objs):
    """Gelenke und Mittelpunkte der Teile im Roblox-Raum (Blender->Roblox: (-x, z, y))."""
    from mathutils import Vector

    parts = {}
    for o in objs:
        pts = [o.matrix_world @ Vector(c) for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        c = (lo + hi) / 2
        parts[o.name] = [round(-c.x, 4), round(c.z, 4), round(c.y, 4)]
    joints = {"head": HEAD_J, "tail": TAIL_J}
    joints.update(leg_joints())
    return parts, joints


def write_rig(path, parts, joints):
    def v(t):
        return "Vector3.new(%s, %s, %s)" % tuple(("%.4f" % x).rstrip("0").rstrip(".") for x in t)

    lines = ["--!strict", "-- Automatisch erzeugt von tools/blender/build_wildlife.py (nicht von Hand aendern).",
             "-- Gelenke und Teile-Mittelpunkte des Rehs im Modellraum (Hufe auf y=0, vorne = -Z).", "",
             "return {", "\tbody = \"Fur_Deer_Body\",", "\tcenters = {"]
    for k in sorted(parts):
        lines.append("\t\t%s = %s," % (k, v(parts[k])))
    lines.append("\t},")
    lines.append("\tjoints = {")
    for k in sorted(joints):
        lines.append("\t\t%s = %s," % (k, v(joints[k])))
    lines += ["\t},", "}", ""]
    with open(path, "w") as f:
        f.write("\n".join(lines))


PROPS = [("Deer", deer)]


def main():
    out = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
    prop_dir = os.path.join(out, "Props")
    os.makedirs(prop_dir, exist_ok=True)
    os.makedirs(os.path.join(out, "previews"), exist_ok=True)
    for name, fn in PROPS:
        rbxlib.reset_scene()
        b = rbxlib.Builder()
        fn(b)
        objs = b.build_objects()
        if name == "Deer":
            objs = finish_deer(objs)
        total = 0
        for o in objs:
            t = rbxlib.triangle_count(o)
            total += t
            if t > 20000:
                raise SystemExit(f"{name}/{o.name}: {t} Dreiecke (Roblox-Grenze 20000)")
        print(f"  {name:8s} {total:6d} Dreiecke in {len(objs)} Teilen")
        if name == "Deer":
            parts, joints = rig_data(objs)
            write_rig(os.path.join(out, "DeerRig.luau"), parts, joints)
        rbxlib.export_fbx(os.path.join(prop_dir, name + ".fbx"), objs)
        for o in objs:
            o.rotation_euler.z += math.radians(-35)
        bpy.context.view_layer.update()
        rbxlib.render_preview(os.path.join(out, "previews", "wildlife.png"), objs,
                              cam_loc=(14, -16, 7), look_at=(0, 0, 4), lens=40, size=(1000, 700),
                              samples=48, sun_angle=(55, 0, -40), ground_z=0)


if __name__ == "__main__":
    main()
