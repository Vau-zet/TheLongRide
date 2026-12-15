"""Baut Tiere fuer TheLongRide (Wildwechsel auf der Strasse).

Aufruf:  python build_wildlife.py <ausgabeordner>
Ergebnis: <ausgabe>/Props/Deer.fbx und <ausgabe>/previews/wildlife.png
Modelle stehen mit den Hufen auf y = 0, Blick/Vorne = -z (Roblox-Raum).
"""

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


def deer(b):
    # Koerper: Brust kraeftiger als Hinterteil, heller Bauch
    b.box("Fur_Deer", (0, 3.35, 0.2), (1.75, 1.85, 3.9), bevel=0.5, seg=3)
    b.box("Fur_Deer", (0, 3.55, -1.15), (1.7, 2.05, 1.9), bevel=0.55, seg=3)  # Brust/Schulter
    b.box("Fur_Deer", (0, 3.45, 1.7), (1.6, 1.8, 1.7), bevel=0.5, seg=3)  # Keule
    b.box("Fur_Light", (0, 2.55, 0.1), (1.2, 0.5, 3.2), bevel=0.2)  # Bauch
    b.box("Fur_Light", (0, 3.7, 2.58), (0.7, 0.8, 0.3), bevel=0.12)  # heller Spiegel am Hinterteil
    b.box("Fur_Deer", (0, 4.1, 2.62), (0.34, 0.5, 0.5), bevel=0.1, rot=rx(-25))  # Schwanz
    # Hals und Kopf
    b.tube("Fur_Deer", [(0, 4.2, -1.9), (0, 5.2, -2.45), (0, 5.95, -2.95)], 0.52, seg=10, taper_to=0.36)
    b.box("Fur_Deer", (0, 6.2, -3.35), (0.72, 0.8, 1.15), bevel=0.28, seg=3)
    b.box("Fur_Deer", (0, 5.95, -4.05), (0.46, 0.46, 0.8), bevel=0.18, seg=3)  # Schnauze
    b.box("Eye_Dark", (0, 5.95, -4.48), (0.22, 0.2, 0.12), bevel=0.05)  # Nase
    for sx in (-1, 1):
        b.sphere("Eye_Dark", (sx * 0.37, 6.3, -3.55), 0.1, seg=8, rings=6)  # Augen
        b.box("Fur_Deer", (sx * 0.42, 6.78, -3.05), (0.22, 0.75, 0.42), bevel=0.08, rot=rz(sx * -24))  # Ohren
        # Geweih: Hauptstange mit drei Enden
        base = (sx * 0.22, 6.65, -3.2)
        main = [base, (sx * 0.45, 7.5, -3.35), (sx * 0.85, 8.4, -3.5), (sx * 1.15, 9.15, -3.7)]
        b.tube("Antler", main, 0.08, seg=6, taper_to=0.03)
        for k, (i0, dx, dy, dz) in enumerate([(1, 0.5, 0.65, -0.4), (2, 0.55, 0.55, -0.55), (2, -0.4, 0.5, -0.1)]):
            p0 = main[i0]
            b.tube("Antler", [p0, (p0[0] + sx * dx * 0.5, p0[1] + dy * 0.5, p0[2] + dz * 0.5),
                              (p0[0] + sx * dx, p0[1] + dy, p0[2] + dz)], 0.06, seg=5, taper_to=0.02)
    # Beine: Oberschenkel, duenner Lauf, Huf
    for sx in (-1, 1):
        for z, front in ((-1.35, True), (1.85, False)):
            x = sx * 0.55
            top = 2.9 if front else 3.0
            knee = (x, 1.5, z + (0.05 if front else 0.3))
            b.tube("Fur_Deer", [(x, top, z), knee], 0.34 if front else 0.4, seg=8, taper_to=0.2)
            b.tube("Fur_Deer", [knee, (x, 0.28, z + (-0.05 if front else 0.0))], 0.19, seg=8, taper_to=0.13)
            b.box("Hoof", (x, 0.14, z - 0.08), (0.3, 0.28, 0.46), bevel=0.07)


PROPS = [("Deer", deer)]


def main():
    from mathutils import Vector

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
        rbxlib.export_fbx(os.path.join(prop_dir, name + ".fbx"), objs)
        for o in objs:
            o.rotation_euler.z += math.radians(-35)
        bpy.context.view_layer.update()
        rbxlib.render_preview(os.path.join(out, "previews", "wildlife.png"), objs,
                              cam_loc=(14, -16, 7), look_at=(0, 0, 4), lens=40, size=(1000, 700),
                              samples=48, sun_angle=(55, 0, -40), ground_z=0)


if __name__ == "__main__":
    main()
