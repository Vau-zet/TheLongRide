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


def skin_obj(name, verts, edges, subs=2, k=1.0):
    """Organischer Koerper aus einem Skelett (Skin-Modifier + Unterteilung): nahtlos, ohne Kugelnaehte.
    verts = [((x, y, z) Roblox-Raum, (radius_x, radius_y))], edges = Indexpaare."""
    import bmesh
    from mathutils import Vector

    bm = bmesh.new()
    layer = bm.verts.layers.skin.verify()
    vs = []
    for p, (rx, ry) in verts:
        v = bm.verts.new(rbxlib.ROT @ Vector(p))
        v[layer].radius = (rx * k, ry * k)
        vs.append(v)
    vs[0][layer].use_root = True
    for i, j in edges:
        bm.edges.new((vs[i], vs[j]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(rbxlib.material(name))
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    m = obj.modifiers.new("skin", "SKIN")
    m.use_smooth_shade = True
    m.branch_smoothing = 1.0
    sub = obj.modifiers.new("sub", "SUBSURF")
    sub.levels = subs
    sub.render_levels = subs
    bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.modifier_apply(modifier=sub.name)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def deer_skins():
    """Rumpf mit Hals, Kopf, Beine, Schwanz als nahtlose Einzelteile (Gelenke wie in leg_joints())."""
    L = LIFT
    out = []
    # Rumpf: Wirbelsaeule vom Genick bis zur Kruppe, Hinterteil hoeher als Widerrist, Taille eingezogen
    sp = [
        ((0, 5.3, -2.95), (0.30, 0.32)),  # 0 Genick
        ((0, 4.95, -2.5), (0.40, 0.44)),  # 1 Hals
        ((0, 4.5, -2.0), (0.54, 0.62)),  # 2 Halsansatz
        ((0, 3.95 + L * 0.3, -1.3), (0.60, 0.84)),  # 3 Brust/Widerrist
        ((0, 4.08 + L * 0.3, -0.1), (0.52, 0.58)),  # 4 Taille
        ((0, 4.1 + L * 0.3, 1.0), (0.56, 0.66)),  # 5 Lende
        ((0, 4.35 + L * 0.3, 1.95), (0.62, 0.72)),  # 6 Kruppe
        ((0, 4.0 + L * 0.3, 2.55), (0.40, 0.46)),  # 7 Hinterteil
        ((-0.45, 3.6 + L, -1.25), (0.32, 0.58)),  # 8 Schulter L
        ((0.45, 3.6 + L, -1.25), (0.32, 0.58)),  # 9 Schulter R
        ((-0.55, 3.8 + L, 1.8), (0.42, 0.82)),  # 10 Keule L
        ((0.55, 3.8 + L, 1.8), (0.42, 0.82)),  # 11 Keule R
    ]
    ed = [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 7), (3, 8), (3, 9), (6, 10), (6, 11)]
    out.append(skin_obj("Fur_Deer_Body", sp, ed, 2, 1.7))
    # Kopf: keilfoermig, schmale Schnauze, Unterkiefer
    hd = [
        ((0, 5.6, -3.1), (0.34, 0.38)),
        ((0, 5.62, -3.45), (0.32, 0.34)),
        ((0, 5.5, -3.72), (0.28, 0.30)),
        ((0, 5.3, -4.1), (0.21, 0.22)),
        ((0, 5.17, -4.42), (0.19, 0.17)),
        ((0, 5.12, -4.6), (0.16, 0.13)),
        ((0, 5.3, -3.5), (0.17, 0.12)),
        ((0, 5.02, -4.2), (0.15, 0.1)),
        ((0, 5.03, -4.5), (0.12, 0.08)),
    ]
    hd = [((x, y + 0.08, -3.1 + (z + 3.1) * 0.74), r) for (x, y, z), r in hd]
    he = [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (2, 6), (6, 7), (7, 8)]
    out.append(skin_obj("Fur_Deer_Head", hd, he, 3, 1.65))
    # Schwanz
    out.append(skin_obj("Fur_Deer_Tail", [((0, 4.15 + L * 0.3, 2.62), (0.09, 0.1)), ((0, 3.95 + L * 0.3, 2.9), (0.07, 0.09))],
                        [(0, 1)], 1, 1.4))
    # Beine: Oberschenkel/Unterarm und duenner Lauf
    for fb in ("F", "B"):
        for lr, sx in (("L", -1), ("R", 1)):
            x = sx * LEG_X
            tag = "Leg" + fb + lr
            if fb == "F":
                hip = (x, SHOULDER_Y + 0.35, SHOULDER_Z)
                knee = (x, FRONT_KNEE[0], FRONT_KNEE[1])
                foot = (x, 0.5, FRONT_FOOT_Z)
                # Oberarm (breit) -> Unterarm (schlank) -> Vorderfusswurzelgelenk
                up = [(hip, (0.3, 0.3)), ((x, 2.95, -1.18), (0.2, 0.24)), ((x, 2.35, -1.22), (0.13, 0.16)), (knee, (0.12, 0.12))]
                # Roehrbein: duenn, am Gelenk verdickt, Fesselgelenk, Kronrand
                lo = [(knee, (0.12, 0.12)), ((x, 1.55, -1.24), (0.07, 0.085)), ((x, 0.85, -1.27), (0.065, 0.08)),
                      ((x, 0.55, -1.28), (0.085, 0.09)), (foot, (0.08, 0.08))]
            else:
                hip = (x, HIP_Y + 0.4, HIP_Z)
                knee = (x, HIND_HOCK[0], HIND_HOCK[1])
                foot = (x, 0.5, HIND_FOOT_Z)
                # Oberschenkel nach vorn unten zum Kniegelenk, Unterschenkel nach hinten unten zum Sprunggelenk
                up = [(hip, (0.4, 0.42)), ((x, 3.1, 1.35), (0.27, 0.3)), ((x, 2.55, 1.85), (0.15, 0.2)), (knee, (0.12, 0.14))]
                lo = [(knee, (0.12, 0.14)), ((x, 1.6, 2.02), (0.07, 0.1)), ((x, 0.9, 1.92), (0.065, 0.085)),
                      ((x, 0.58, 1.84), (0.085, 0.09)), (foot, (0.08, 0.08))]
            out.append(skin_obj("Fur_Deer_" + tag + "Up", up, [(0, 1), (1, 2), (2, 3)], 2, 1.3))
            out.append(skin_obj("Fur_Leg_" + tag + "Low", lo, [(0, 1), (1, 2), (2, 3), (3, 4)], 2, 1.15))
    return out


def deer(b):
    """Kleinteile (Builder): Gesichtszeichnung, Ohren, Augen, Geweih, Hufe, Spiegel."""
    L = LIFT
    hy, hz = L, -0.2
    def H(x, y, z):  # Kopf ist kuerzer als im ersten Entwurf: gleiche Verschiebung wie das Skelett
        return (x, y + 0.08, -3.1 + (z + 3.1) * 0.74)

    b.sphere("Fur_Light_HeadMuzzle", H(0, 5.0, -4.52), 1.0, scale=(0.15, 0.1, 0.12), seg=12, rings=8)
    b.sphere("Eye_Dark_HeadNose", H(0, 5.17, -4.66), 1.0, scale=(0.12, 0.09, 0.07), seg=12, rings=8)
    for sx in (-1, 1):
        b.sphere("Eye_Dark_HeadEyes", H(sx * 0.31, 5.62, -3.7), 0.085, scale=(0.7, 1.0, 1.0), seg=12, rings=8)
        b.sphere("Fur_Light_HeadBrow", H(sx * 0.31, 5.78, -3.66), 1.0, scale=(0.09, 0.03, 0.1), seg=8, rings=5)
        b.sphere("Fur_Dark_HeadCheek", H(sx * 0.3, 5.42, -3.85), 1.0, scale=(0.03, 0.07, 0.2), seg=8, rings=5)
        ear = rz(sx * -30) @ rx(-22)
        b.sphere("Fur_Deer_HeadEars", (sx * 0.48, 6.0, -3.15), 1.0, scale=(0.05, 0.78, 0.3), seg=16, rings=10, rot=ear)
        b.sphere("Fur_Light_HeadEarIn", (sx * 0.45, 6.0, -3.17), 1.0, scale=(0.035, 0.64, 0.22), seg=16, rings=10, rot=ear)
        base = (sx * 0.15, 5.97, -3.25)
        m1 = (sx * 0.22, 6.4, -3.3)
        m2 = (sx * 0.32, 6.8, -3.38)
        m3 = (sx * 0.38, 7.1, -3.45)
        b.tube("Antler_HeadHorns", [base, m1, m2, m3], 0.07, seg=7, taper_to=0.025)
        b.tube("Antler_HeadHorns", [m1, (sx * 0.2, 6.6, -3.55), (sx * 0.16, 6.85, -3.68)], 0.045, seg=6, taper_to=0.015)
        b.sphere("Antler_HeadHorns", (sx * 0.15, 6.0, -3.25), 0.12, scale=(1.3, 0.6, 1.3), seg=10, rings=6)
    # Hufe: spitz zulaufend, Afterklauen
    for fb in ("F", "B"):
        for lr, sx in (("L", -1), ("R", 1)):
            x = sx * LEG_X
            fz = FRONT_FOOT_Z if fb == "F" else HIND_FOOT_Z
            tag = "Leg" + fb + lr
            for dx in (-0.06, 0.06):
                b.cyl("Hoof_" + tag + "Low", (x + dx, 0.17, fz - 0.03), 0.085, 0.38, axis="y", seg=6, radius2=0.055)
            b.sphere("Hoof_" + tag + "Low", (x, 0.58, fz + 0.1), 0.045, seg=6, rings=4)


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


def add_fur(src, tag, count, seed, length=(0.13, 0.22), width=(0.07, 0.11), zone=None, color=None):
    """Fellbuescheln (nach hinten gelegte Spitzen) auf der Huelle von src. tag haengt am Teilnamen
    (z. B. BodyFur, HeadFur, LegFLUpFur), damit das Spiel sie mit dem Teil mitbewegt.
    color(p, n, rng) -> Materialvorsilbe (Fur_Deer/Fur_Dark/Fur_Light/Fur_Leg)."""
    import bmesh
    import random
    from mathutils import Vector

    rng = random.Random(seed)
    me = src.data
    me.calc_loop_triangles()
    tris = list(me.loop_triangles)
    areas = [t.area for t in tris]
    groups = {}
    back = Vector((0, 1, 0))  # Blender +y = Roblox +z (nach hinten)
    for t in rng.choices(tris, weights=areas, k=count):
        a, b_, c = [me.vertices[i].co for i in t.vertices]
        u, v = rng.random(), rng.random()
        if u + v > 1:
            u, v = 1 - u, 1 - v
        p = a + (b_ - a) * u + (c - a) * v
        n = Vector(t.normal).normalized()
        if zone and not zone(p, n):
            continue
        g = color(p, n, rng) + "_" + tag
        d = back + Vector((0, 0, -0.55)) + Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2)))
        d = d - n * d.dot(n)
        if d.length < 1e-4:
            continue
        ax = (d.normalized() * 0.8 + n * 0.4).normalized()
        L = rng.uniform(*length)
        w = rng.uniform(*width)
        side = ax.cross(n)
        if side.length < 1e-4:
            continue
        side.normalize()
        base = p - n * 0.04
        bm = groups.setdefault(g, bmesh.new())
        vs = [bm.verts.new(x) for x in (base + side * w, base - side * w, base + n * w * 0.7, base + ax * L + n * 0.03)]
        for f in ((vs[0], vs[1], vs[3]), (vs[1], vs[2], vs[3]), (vs[2], vs[0], vs[3])):
            try:
                bm.faces.new(f)
            except ValueError:
                pass
    out = []
    for name, bm in groups.items():
        if len(bm.faces):
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            out.append(_new_obj(name, bm))
        else:
            bm.free()
    return out


def _body_color(p, n, rng):
    import math

    if n.z > 0.7 and abs(p.x) < 0.35:
        return "Fur_Dark" if rng.random() < 0.55 else "Fur_Deer"
    if n.z < -0.8:
        return "Fur_Light" if rng.random() < 0.85 else "Fur_Deer"
    # Flecken in Rotbraun / Hellbraun (langsame Wellen ueber den Rumpf)
    k = math.sin(p.y * 1.7 + p.x * 3.1) + math.sin(p.y * 0.8 - p.z * 2.3)
    if k > 0.9:
        return "Fur_Leg" if rng.random() < 0.55 else "Fur_Deer"
    return "Fur_Leg" if rng.random() < 0.12 else "Fur_Deer"


def patch(src, name, cond, lift=0.045):
    """Farbfeld: kopiert die Flaechen der Huelle src, die cond(Mitte, Normale) erfuellen, leicht nach aussen
    gehoben, als eigenes Teil (eigene Fellfarbe, liegt eng auf der Haut)."""
    import bmesh
    from mathutils import Vector

    me = src.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    keep = [f for f in bm.faces if cond(f.calc_center_median(), f.normal)]
    if not keep:
        bm.free()
        return []
    for f in bm.faces:
        f.select = f in keep
    drop = [f for f in bm.faces if f not in keep]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    for v in bm.verts:
        v.co = v.co + v.normal * lift
    bm.normal_update()
    return [_new_obj(name, bm)]


def blades(src, tag, count, seed, flow, length=(0.1, 0.17), width=(0.028, 0.045), mix=None, zone=None):
    """Kurzes Sommerfell: jede Haarflaeche ist EIN Dreieck, flach auf der Haut in Fellrichtung gelegt
    (nur 1 Dreieck je Buescheln). Die Farben werden zufaellig gemischt (Rotbraun/Hellbraun/Dunkel), das ergibt
    die typische gesprenkelte Rehdecke. mix(p, n, rng) -> Materialvorsilbe."""
    import bmesh
    import random
    from mathutils import Vector

    rng = random.Random(seed)
    me = src.data
    me.calc_loop_triangles()
    tris = list(me.loop_triangles)
    areas = [t.area for t in tris]
    groups = {}
    for t in rng.choices(tris, weights=areas, k=count):
        a, b_, c = [me.vertices[i].co for i in t.vertices]
        u, v = rng.random(), rng.random()
        if u + v > 1:
            u, v = 1 - u, 1 - v
        p = a + (b_ - a) * u + (c - a) * v
        n = Vector(t.normal).normalized()
        if zone and not zone(p, n):
            continue
        d = Vector(flow) + Vector((rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25)))
        d = d - n * d.dot(n)
        if d.length < 1e-4:
            continue
        d.normalize()
        side = d.cross(n)
        if side.length < 1e-4:
            continue
        side.normalize()
        w = rng.uniform(*width)
        L = rng.uniform(*length)
        base = p + n * 0.005
        g = mix(p, n, rng) + "_" + tag
        bm = groups.setdefault(g, bmesh.new())
        v0 = bm.verts.new(base + side * w)
        v1 = bm.verts.new(base - side * w)
        v2 = bm.verts.new(base + d * L + n * 0.015)
        try:
            bm.faces.new((v0, v1, v2) if (v1.co - v0.co).cross(v2.co - v0.co).dot(n) > 0 else (v0, v2, v1))
        except ValueError:
            pass
    out = []
    for name, bm in groups.items():
        if len(bm.faces):
            out.append(_new_obj(name, bm))
        else:
            bm.free()
    return out


def _mix(dark, light):
    def f(p, n, rng):
        r = rng.random()
        if n.z > 0.75:
            return "Fur_Dark" if r < dark + 0.2 else ("Fur_Leg" if r < 0.75 else "Fur_Deer")
        if n.z < -0.6:
            return "Fur_Light" if r < light else "Fur_Leg"
        return "Fur_Dark" if r < dark else ("Fur_Leg" if r < dark + 0.32 else "Fur_Deer")
    return f


def finish_deer(objs):
    """Haut aus Skelett-Huellen plus sauber aufliegende Farbfelder (kein Buescheldfell mehr)."""
    objs = objs + deer_skins()
    by = {o.name: o for o in objs}
    body, head = by["Fur_Deer_Body"], by["Fur_Deer_Head"]
    extra = []
    extra += patch(body, "Fur_Light_BodyRump", lambda c, n: c.y > 2.3 and n.y > 0.25 and c.z > 3.8 and abs(c.x) < 0.6)
    extra += patch(head, "Fur_Dark_HeadFace", lambda c, n: c.y < -3.45 and n.z > 0.25 and abs(c.x) < 0.2, 0.02)
    extra += patch(head, "Fur_Light_HeadJawLine", lambda c, n: c.y < -3.35 and n.z < -0.45 and abs(c.x) < 0.2, 0.02)
    extra += patch(head, "Fur_Dark_HeadEyeRing", lambda c, n: abs(c.x) > 0.2 and abs(c.x) < 0.34 and 3.3 < c.y * -1 < 3.8 and 5.5 < c.z < 5.8 and abs(n.x) > 0.5, 0.02)
    fur = blades(body, "BodyFur", 9000, 5, (0, 1, -0.35), mix=_mix(0.12, 0.8))
    fur += blades(head, "HeadFur", 1800, 9, (0, 1, -0.1), length=(0.05, 0.08), width=(0.03, 0.045),
                  zone=lambda p, n: p.y > -3.75, mix=_mix(0.1, 0.5))
    for fb in ("F", "B"):
        for lr in ("L", "R"):
            o = by["Fur_Deer_Leg%s%sUp" % (fb, lr)]
            fur += blades(o, "Leg%s%sUpFur" % (fb, lr), 700, 20 + ord(fb) + ord(lr), (0, 0.15, -1),
                          length=(0.06, 0.1), mix=_mix(0.05, 0.5))
    return objs + extra + fur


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
        rbxlib.render_preview(os.path.join(out, "previews", "wildlife_head.png"), objs,
                              cam_loc=(-6.5, -12.5, 7.4), look_at=(-1.6, -2.4, 5.3), lens=55, size=(1000, 700),
                              samples=32, sun_angle=(55, 0, -40), ground_z=0)
        rbxlib.render_preview(os.path.join(out, "previews", "wildlife_front.png"), objs,
                              cam_loc=(9, 15, 7), look_at=(0, 0, 4), lens=40, size=(1000, 700),
                              samples=32, sun_angle=(55, 0, -40), ground_z=0)


if __name__ == "__main__":
    main()
