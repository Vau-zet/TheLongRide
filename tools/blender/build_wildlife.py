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
HEAD_J = (0.0, 5.0, -2.75)
TAIL_J = (0.0, 4.0, 2.7)
SHOULDER_Y, SHOULDER_Z = 3.15, -1.25
HIP_Y, HIP_Z = 3.4, 1.55
LEG_X = 0.5
FRONT_KNEE = (1.78, -1.2)  # (y, z)
HIND_HOCK = (1.9, 2.1)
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
    # ---------------- Rumpf ----------------
    G = "Fur_Deer_Body"
    # Brustkorb, Mitte, Keule: ueberlappende Ellipsoide ergeben einen weichen Rumpf
    b.sphere(G, (0, 3.5, -1.0), 1.0, scale=(0.78, 0.98, 1.45), seg=18, rings=12)
    b.sphere(G, (0, 3.5, 0.35), 1.0, scale=(0.74, 0.88, 1.5), seg=18, rings=12)
    b.sphere(G, (0, 3.68, 1.55), 1.0, scale=(0.82, 0.98, 1.2), seg=18, rings=12)
    for sx in (-1, 1):
        # Schulterblatt und Oberschenkelmuskel
        b.sphere(G, (sx * 0.52, 3.2, -1.2), 1.0, scale=(0.34, 0.85, 0.7), seg=12, rings=8)
        b.sphere(G, (sx * 0.58, 3.2, 1.7), 1.0, scale=(0.36, 0.95, 0.8), seg=12, rings=8)
    # Hals (duenn, leicht gebogen) bis zum Genick
    b.tube(G, [(0, 3.9, -1.75), (0, 4.4, -2.1), (0, 4.78, -2.45), HEAD_J], 0.6, seg=14, taper_to=0.3)
    # Widerrist-Hoecker und Keulenlinie
    b.sphere(G, (0, 4.28, -1.3), 1.0, scale=(0.4, 0.34, 0.8), seg=12, rings=8)
    # dunkler Ruecken-Sattel und dunkle Halsoberseite
    b.sphere("Fur_Dark_Back", (0, 4.12, 0.4), 1.0, scale=(0.55, 0.3, 2.0), seg=14, rings=8)
    b.tube("Fur_Dark_Back", [(0, 4.3, -1.8), (0, 4.75, -2.2), (0, 5.12, -2.62)], 0.2, seg=8, taper_to=0.14)
    # heller Bauch, Brustlatz, Kehle
    b.sphere("Fur_Light_Belly", (0, 2.95, 0.1), 1.0, scale=(0.5, 0.3, 2.2), seg=14, rings=8)
    b.sphere("Fur_Light_Chest", (0, 3.5, -2.0), 1.0, scale=(0.34, 0.5, 0.35), seg=10, rings=6)
    # weisser Spiegel (Reh-typisch, herzfoermig)
    for sx in (-1, 1):
        b.sphere("Fur_Light_Rump", (sx * 0.2, 3.75, 2.62), 1.0, scale=(0.3, 0.46, 0.2), seg=10, rings=6,
                 rot=rz(sx * 12))
    # Fellbuescheln (kleine Kegel) an Brust und Flanke
    rng = __import__("random").Random(7)
    for _ in range(0):
        zz = rng.uniform(-2.0, 2.4)
        sx = rng.choice((-1, 1))
        yy = rng.uniform(2.9, 3.9)
        xx = sx * (0.72 - 0.12 * abs(zz) / 2.4 + rng.uniform(-0.02, 0.05))
        b.cyl(G, (xx, yy, zz), 0.07, 0.34, axis="z", seg=5, radius2=0.01, rot=rz(sx * 80))

    # ---------------- Kopf ----------------
    H = "Fur_Deer_Head"
    # Schaedel, Stirn, Wangen
    b.sphere(H, (0, 5.3, -3.15), 1.0, scale=(0.36, 0.4, 0.6), seg=16, rings=10, rot=rx(20))
    b.sphere(H, (0, 5.12, -3.5), 1.0, scale=(0.3, 0.3, 0.55), seg=14, rings=8, rot=rx(20))
    # Nasenruecken / Schnauze: spitz zulaufend
    b.tube(H, [(0, 5.15, -3.45), (0, 5.0, -3.95), (0, 4.92, -4.28)], 0.26, seg=12, taper_to=0.17)
    # Unterkiefer
    b.tube("Fur_Light_HeadJaw", [(0, 4.95, -3.3), (0, 4.82, -3.9), (0, 4.84, -4.25)], 0.17, seg=10, taper_to=0.13)
    # helles Maul-Band und Nasenspiegel (dunkel)
    b.sphere("Fur_Light_HeadMuzzle", (0, 4.88, -4.2), 1.0, scale=(0.2, 0.17, 0.2), seg=10, rings=6)
    b.sphere("Eye_Dark_HeadNose", (0, 4.98, -4.45), 1.0, scale=(0.14, 0.1, 0.1), seg=10, rings=6)
    # Augen mit Glanzpunkt (dunkel) und dunkle Streifen zur Nase
    for sx in (-1, 1):
        b.sphere("Eye_Dark_HeadEyes", (sx * 0.31, 5.4, -3.4), 0.1, seg=10, rings=8)
        b.sphere("Fur_Light_HeadBrow", (sx * 0.27, 5.52, -3.36), 1.0, scale=(0.1, 0.04, 0.12), seg=8, rings=5)
        b.sphere("Fur_Dark_HeadCheek", (sx * 0.28, 5.22, -3.7), 1.0, scale=(0.03, 0.11, 0.38), seg=8, rings=5)
    # Ohren: gross, oval, innen hell
    for sx in (-1, 1):
        ear = rz(sx * -32) @ rx(-12)
        b.sphere("Fur_Deer_HeadEars", (sx * 0.5, 5.78, -2.95), 1.0, scale=(0.05, 0.5, 0.24), seg=12, rings=8, rot=ear)
        b.sphere("Fur_Light_HeadEarIn", (sx * 0.47, 5.78, -2.97), 1.0, scale=(0.03, 0.4, 0.17), seg=12, rings=8,
                 rot=ear)
    # Geweih: kurzer Sechser-Bock (Gabel + Vorderspross + Hinterspross)
    for sx in (-1, 1):
        base = (sx * 0.17, 5.62, -3.02)
        p1 = (sx * 0.26, 6.05, -3.1)
        p2 = (sx * 0.3, 6.5, -3.16)
        b.tube("Antler_HeadHorns", [base, p1, p2], 0.075, seg=7, taper_to=0.04)
        b.tube("Antler_HeadHorns", [p1, (sx * 0.35, 6.22, -3.3), (sx * 0.4, 6.5, -3.42)], 0.05, seg=6, taper_to=0.018)
        b.tube("Antler_HeadHorns", [p2, (sx * 0.34, 6.78, -3.15), (sx * 0.36, 7.0, -3.2)], 0.04, seg=6, taper_to=0.015)
        b.sphere("Antler_HeadHorns", (sx * 0.17, 5.65, -3.02), 0.13, scale=(1.3, 0.6, 1.3), seg=10, rings=6)  # Rose

    # ---------------- Schwanz ----------------
    b.sphere("Fur_Deer_Tail", (0, 3.95, 2.78), 1.0, scale=(0.1, 0.18, 0.1), seg=8, rings=6, rot=rx(-20))
    b.sphere("Fur_Light_TailTip", (0, 3.72, 2.84), 1.0, scale=(0.08, 0.12, 0.07), seg=8, rings=6)

    # ---------------- Beine ----------------
    for fb in ("F", "B"):
        for lr, sx in (("L", -1), ("R", 1)):
            x = sx * LEG_X
            tag = "Leg" + fb + lr
            if fb == "F":
                hip = (x, SHOULDER_Y, SHOULDER_Z)
                knee = (x, FRONT_KNEE[0], FRONT_KNEE[1])
                foot = (x, 0.46, FRONT_FOOT_Z)
                b.tube("Fur_Deer_" + tag + "Up", [hip, (x, 2.5, -1.22), knee], 0.3, seg=10, taper_to=0.17)
                b.sphere("Fur_Deer_" + tag + "Up", knee, 0.17, seg=10, rings=6)
                b.tube("Fur_Deer_" + tag + "Low", [knee, (x, 1.1, -1.25), foot], 0.13, seg=8, taper_to=0.09)
            else:
                hip = (x, HIP_Y, HIP_Z)
                knee = (x, HIND_HOCK[0], HIND_HOCK[1])
                foot = (x, 0.46, HIND_FOOT_Z)
                b.tube("Fur_Deer_" + tag + "Up", [hip, (x, 2.6, 1.95), knee], 0.4, seg=10, taper_to=0.17)
                b.sphere("Fur_Deer_" + tag + "Up", knee, 0.17, seg=10, rings=6)
                b.tube("Fur_Deer_" + tag + "Low", [knee, (x, 1.2, 1.9), foot], 0.13, seg=8, taper_to=0.09)
            # Fessel, Huf (zwei Zehen) und Afterklauen
            fx, fz = foot[0], foot[2]
            b.sphere("Fur_Deer_" + tag + "Low", (fx, 0.46, fz), 0.11, seg=8, rings=6)
            for dx in (-0.065, 0.065):
                b.box("Hoof_" + tag + "Low", (fx + dx, 0.17, fz - 0.04), (0.1, 0.34, 0.3), bevel=0.035, seg=2)
            b.sphere("Hoof_" + tag + "Low", (fx, 0.55, fz + 0.1), 0.05, seg=6, rings=4)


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
