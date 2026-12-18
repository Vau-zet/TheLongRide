"""Baut das detaillierte Wohnmobil fuer TheLongRide in Blender.

Aufruf (mit dem bpy-Modul oder Blender selbst):
    python build_rv.py <ausgabeordner>
    blender -b -P build_rv.py -- <ausgabeordner>

Ergebnis:
    <ausgabe>/RV.fbx          zum Import in Roblox Studio
    <ausgabe>/previews/*.png  Vorschaubilder

Masse und Positionen entsprechen der Greybox in RVBuilder.luau
(Roblox-Raum, Boden-Oberkante y = 0, vorne = -z, rechts = +x).
Die Greybox bleibt im Spiel fuer Kollision und Physik zustaendig,
dieses Modell ist die sichtbare Huelle.
"""

import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rbxlib  # noqa: E402
from rbxlib import ROT  # noqa: E402

rng = random.Random(1987)

W, L, H = 12.0, 34.0, 9.0
WHEEL_R = 2.2
WHEEL_Y = -3.5
WHEELS = {"FL": (-5.2, -11.0), "FR": (5.2, -11.0), "RL": (-5.2, 11.0), "RR": (5.2, 11.0)}

LEFT_WINDOWS = [(-16, -12), (-10, -4), (11, 15)]
RIGHT_WINDOWS = [(-16, -12), (0, 4), (11, 15)]
DOOR = (-7, -3)
DOOR_Z = -5.0
HOOD_FRONT = -20.4
ARCH_R = 2.75  # Radius der Radkaesten
SKIRT_Y = -2.4  # Unterkante der Karosserie


def obj_from_builder(b, name, group):
    """Hilfsobjekt (fuer Boolean) aus einer einzelnen Builder-Gruppe."""
    objs = b.build_objects(prefix="__")
    obj = objs[0]
    obj.name = name
    return obj


def body_shell():
    """Karosserie mit Fenster- und Tueroeffnungen ueber Boolean-Modifier."""
    b = rbxlib.Builder()
    # Unterkante bei y = -2.4 (Schuerze), damit die Raeder in Radkaesten sitzen
    b.box("Shell", (0, 3.6, 0), (W, 12.0, L), bevel=0.8, seg=4)
    shell = obj_from_builder(b, "__Shell", "Shell")

    cutters = []

    def cutter(center, size, bevel=0.25):
        cb = rbxlib.Builder()
        cb.box("Cut", center, size, bevel=bevel, seg=2)
        o = obj_from_builder(cb, "__Cut", "Cut")
        o.hide_render = True
        cutters.append(o)
        return o

    cutter((0, 4.5, 0), (W - 1.0, H, L - 1.0), bevel=0.0)  # Innenraum
    for z0, z1 in LEFT_WINDOWS:
        cutter((-W / 2, 5.0, (z0 + z1) / 2), (2, 3, z1 - z0))
    for z0, z1 in RIGHT_WINDOWS:
        cutter((W / 2, 5.0, (z0 + z1) / 2), (2, 3, z1 - z0))
    cutter((W / 2, 3.75, DOOR_Z), (2, 7.5, DOOR[1] - DOOR[0]), bevel=0.15)
    cutter((0, 5.75, -L / 2), (W - 1.0, 4.5, 2), bevel=0.4)  # Windschutzscheibe
    cutter((0, 5.5, L / 2), (6, 3, 2), bevel=0.3)  # Heckfenster
    for _, (wx, wz) in WHEELS.items():  # Radkaesten
        if wx < 0:
            cb = rbxlib.Builder()
            cb.cyl("Cut", (0, WHEEL_Y, wz), ARCH_R, W + 2, axis="x", seg=32)
            o = obj_from_builder(cb, "__Arch", "Cut")
            o.hide_render = True
            cutters.append(o)

    for c in cutters:
        mod = shell.modifiers.new("cut", "BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.solver = "EXACT"
        mod.object = c

    depsgraph = bpy.context.evaluated_depsgraph_get()
    evaluated = shell.evaluated_get(depsgraph)
    mesh = bpy.data.meshes.new_from_object(evaluated)
    for c in cutters:
        bpy.data.objects.remove(c)
    bpy.data.objects.remove(shell)
    return mesh


def wheel(b, tag, x, z):
    side = -1 if x < 0 else 1
    c = (x, WHEEL_Y, z)
    # Reifen: abgerundetes Profil, Laufflaeche mit Rillen
    prof = []
    w = 0.8
    for i in range(9):
        a = math.pi * (i / 8)
        prof.append((WHEEL_R - 0.25 + 0.25 * math.sin(a), -w + (1 - math.cos(a)) * w))
    prof = [(1.35, -w + 0.05)] + prof + [(1.35, w - 0.05)]
    b.lathe("WheelTire_" + tag, c, prof, axis="x", seg=28)
    for k in range(14):  # Profilbloecke
        a = 2 * math.pi * k / 14
        pos = (x, WHEEL_Y + math.sin(a) * (WHEEL_R - 0.02), z + math.cos(a) * (WHEEL_R - 0.02))
        b.box("WheelTire_" + tag, pos, (1.3, 0.5, 0.12),
              rot=Matrix.Rotation(-a, 4, "X"))
    # Felge mit Schuessel, Nabe und Radmuttern
    rim = [(1.38, -0.55), (1.3, -0.4), (0.9, -0.2), (0.5, -0.15), (0.3, -0.3), (0.0, -0.3)]
    rim = [(r, t * side * -1) for r, t in rim]
    b.lathe("WheelRim_" + tag, c, rim, axis="x", seg=24)
    for k in range(6):
        a = 2 * math.pi * k / 6
        b.cyl("WheelRim_" + tag, (x + side * 0.38, WHEEL_Y + math.sin(a) * 0.55, z + math.cos(a) * 0.55),
              0.09, 0.2, axis="x", seg=6)
    b.cyl("WheelRim_" + tag, (x + side * 0.42, WHEEL_Y, z), 0.25, 0.12, axis="x", seg=12)


def exterior(b):
    # Motorhaube, Kuehlergrill, Scheinwerfer, Stossstange -------------------
    b.box("Body_Paint", (0, 0.5, -18.6), (10.8, 5.8, 3.6), bevel=0.7, seg=4)
    b.box("Body_Paint", (0, 3.35, -17.9), (10.4, 0.5, 2.0), bevel=0.2,
          rot=Matrix.Rotation(math.radians(-12), 4, "X"))
    b.box("Chrome", (0, 1.5, HOOD_FRONT - 0.05), (5.2, 2.4, 0.2), bevel=0.08)
    for i in range(6):
        b.box("Trim_Dark", (0, 0.6 + i * 0.36, HOOD_FRONT - 0.12), (4.8, 0.18, 0.12))
    b.box("Chrome", (0, 1.5, HOOD_FRONT - 0.2), (0.25, 2.2, 0.12))  # Mittelsteg
    for s in (-1, 1):
        b.cyl("Light_Head", (s * 3.9, 1.6, HOOD_FRONT - 0.05), 0.72, 0.2, axis="z", seg=20)
        b.torus("Chrome", (s * 3.9, 1.6, HOOD_FRONT - 0.1), 0.78, 0.1, axis="z", seg=20, ring=6)
        b.box("Light_Amber", (s * 4.95, 0.4, HOOD_FRONT - 0.05), (0.6, 0.4, 0.15), bevel=0.05)
        # Seitenspiegel
        b.box("Chrome", (s * 6.5, 5.4, -15.8), (1.2, 0.12, 0.12))
        b.box("Chrome", (s * 6.9, 6.2, -15.8), (0.12, 1.6, 0.12))
        b.box("Trim_Dark", (s * 7.05, 6.4, -15.7), (0.35, 1.9, 1.0), bevel=0.12)
        # Scheibenwischer
        b.box("Trim_Dark", (s * 2.4, 4.4, -17.05), (0.08, 3.4, 0.08),
              rot=Matrix.Rotation(math.radians(s * 25), 4, "Z"))
    b.box("Chrome", (0, -2.0, HOOD_FRONT - 0.3), (11.8, 1.0, 0.8), bevel=0.35, seg=3)
    b.box("Trim_Dark", (0, -2.0, HOOD_FRONT - 0.72), (11.0, 0.25, 0.06))
    b.box("Plate", (0, -0.75, HOOD_FRONT - 0.12), (3.0, 0.8, 0.1), bevel=0.03)
    b.box("Trim_Dark", (0, -0.75, HOOD_FRONT - 0.08), (3.2, 1.0, 0.05))
    for s in (-1, 1):  # Nebelscheinwerfer in der Stossstange
        b.cyl("Light_Amber", (s * 4.2, -2.0, HOOD_FRONT - 0.72), 0.32, 0.1, axis="z", seg=16)

    # Alkoven ueber dem Fahrerhaus (klassisches Wohnmobil)
    b.box("Body_Paint", (0, 9.6, -13.6), (12.0, 2.6, 11.8), bevel=0.8, seg=4)
    b.box("Glass", (0, 9.7, -19.52), (5.0, 0.9, 0.1), bevel=0.2)
    b.box("Trim_Dark", (0, 9.7, -19.47), (5.4, 1.2, 0.05), bevel=0.2)

    # Scheiben und Gummirahmen ------------------------------------------------
    def window(x, zc, length, y0=3.5, y1=6.5):
        yc = (y0 + y1) / 2
        sx = 1 if x > 0 else -1
        b.box("Glass", (x - sx * 0.2, yc, zc), (0.1, y1 - y0, length))
        b.box("Trim_Dark", (x + sx * 0.03, y1 + 0.1, zc), (0.1, 0.2, length + 0.4))
        b.box("Trim_Dark", (x + sx * 0.03, y0 - 0.1, zc), (0.1, 0.2, length + 0.4))
        b.box("Trim_Dark", (x + sx * 0.03, yc, zc - length / 2 - 0.1), (0.1, y1 - y0 + 0.4, 0.2))
        b.box("Trim_Dark", (x + sx * 0.03, yc, zc + length / 2 + 0.1), (0.1, y1 - y0 + 0.4, 0.2))

    for z0, z1 in LEFT_WINDOWS:
        window(-W / 2, (z0 + z1) / 2, z1 - z0)
    for z0, z1 in RIGHT_WINDOWS:
        window(W / 2, (z0 + z1) / 2, z1 - z0)
    b.box("Glass", (0, 5.75, -L / 2 + 0.25), (W - 1.0, 4.5, 0.1))
    b.box("Trim_Dark", (0, 8.05, -L / 2 - 0.02), (W - 0.6, 0.2, 0.1))
    b.box("Trim_Dark", (0, 3.45, -L / 2 - 0.02), (W - 0.6, 0.2, 0.1))
    b.box("Glass", (0, 5.5, L / 2 - 0.25), (6.0, 3.0, 0.1))
    for dy in (-1.6, 1.6):
        b.box("Trim_Dark", (0, 5.5 + dy, L / 2 + 0.02), (6.4, 0.2, 0.06))
    for dx in (-3.1, 3.1):
        b.box("Trim_Dark", (dx, 5.5, L / 2 + 0.02), (0.2, 3.4, 0.06))

    # Zierstreifen und zweifarbige Schuerze -----------------------------------
    for s in (-1, 1):
        x = s * (W / 2 + 0.02)
        segments = [(-16.6, 16.6)]
        if s == 1:
            segments = [(-16.6, DOOR[0] - 0.2), (DOOR[1] + 0.2, 16.6)]
        for z0, z1 in segments:
            zc, ln = (z0 + z1) / 2, z1 - z0
            b.box("Stripe_Orange", (x, 2.3, zc), (0.05, 0.6, ln))
            b.box("Stripe_Brown", (x, 2.9, zc), (0.05, 0.4, ln))
        # gleiche Streifen an der Motorhaube, damit Front und Seite zusammenpassen
        hx = s * 5.42
        b.box("Stripe_Orange", (hx, 2.3, -18.6), (0.05, 0.6, 3.5))
        b.box("Stripe_Brown", (hx, 2.9, -18.6), (0.05, 0.4, 3.5))
        b.box("Body_Lower", (hx, -0.95, -18.6), (0.05, 2.2, 3.5))
        # Untere Farbe bis zur Schuerze, an den Radkaesten nur ueber dem Bogen
        arch_top = WHEEL_Y + ARCH_R
        pieces = [(-16.6, -11 - ARCH_R, SKIRT_Y + 0.1), (-11 - ARCH_R, -11 + ARCH_R, arch_top),
                  (-11 + ARCH_R, 11 - ARCH_R, SKIRT_Y + 0.1), (11 - ARCH_R, 11 + ARCH_R, arch_top),
                  (11 + ARCH_R, 16.6, SKIRT_Y + 0.1)]
        for z0, z1, y0 in pieces:
            y1 = 0.15
            b.box("Body_Lower", (x, (y0 + y1) / 2, (z0 + z1) / 2), (0.05, y1 - y0, z1 - z0))
        # Chromleiste an der Schuerze
        b.box("Chrome", (s * (W / 2 + 0.05), 0.2, 0), (0.06, 0.12, L - 1.0))
        # Radlauf-Verbreiterungen, Innenkotfluegel und Schmutzfaenger
        for _, (wx, wz) in WHEELS.items():
            if (wx > 0) == (s > 0):
                x0, x1 = (W / 2 - 0.05, W / 2 + 0.22) if s > 0 else (-W / 2 - 0.22, -W / 2 + 0.05)
                b.arc("Rubber", (0, WHEEL_Y, wz), ARCH_R - 0.02, ARCH_R + 0.35, x0, x1, 12, 168, seg=20)
                b.box("Rubber", (s * 5.2, SKIRT_Y - 1.0, wz + ARCH_R + 0.25), (1.8, 2.0, 0.1))
                b.box("Light_Amber", (s * (W / 2 + 0.06), -0.4, wz - ARCH_R - 0.8), (0.06, 0.35, 0.7))
    for _, (wx, wz) in WHEELS.items():
        if wx < 0:
            b.arc("Trim_Dark", (0, WHEEL_Y, wz), ARCH_R - 0.08, ARCH_R - 0.02, -W / 2 + 0.03, W / 2 - 0.03,
                  20, 160, seg=20)
    b.box("Body_Lower", (0, (SKIRT_Y + 0.15) / 2, L / 2 + 0.02), (W - 1.0, 0.15 - SKIRT_Y, 0.05))
    b.box("Stripe_Orange", (0, 2.3, L / 2 + 0.03), (W - 1.0, 0.6, 0.05))
    b.box("Stripe_Brown", (0, 2.9, L / 2 + 0.03), (W - 1.0, 0.4, 0.05))

    # Rost an den Ecken (Spiel spielt in einer verlassenen Gegend)
    for _ in range(6):
        s = rng.choice((-1, 1))
        z = rng.choice((-14.5, -7.5, 4.0, 14.5)) + rng.uniform(-1, 1)
        b.box("Rust", (s * (W / 2 + 0.04), rng.uniform(-2.1, -1.6), z), (0.04, rng.uniform(0.15, 0.35), rng.uniform(0.3, 0.7)),
              bevel=0.02)

    # Details: Begrenzungsleuchten, Regenrinne, Fenster-Sonnendaecher, Blechfugen, Schmutz
    for s in (-1, 1):
        x = s * (W / 2 + 0.05)
        b.box("Chrome", (x, 9.45, 0.5), (0.08, 0.1, L - 2.0))  # Regenrinne
        for z in (-12.0, -2.0, 8.0, 15.5):
            b.box("Light_Amber", (x, 9.0, z), (0.08, 0.25, 0.45), bevel=0.04)
        wins = LEFT_WINDOWS if s < 0 else RIGHT_WINDOWS
        for z0, z1 in wins:
            zc, ln = (z0 + z1) / 2, z1 - z0
            b.box("Body_Lower", (s * (W / 2 + 0.45), 7.05, zc), (0.9, 0.12, ln + 0.6),
                  rot=Matrix.Rotation(math.radians(-s * 18), 4, "Z"))
    for x in (-3.0, 0.0, 3.0):  # Begrenzungsleuchten vorn am Alkoven
        b.box("Light_Amber", (x, 10.75, -19.45), (0.5, 0.25, 0.1), bevel=0.04)
    for s in (-1, 1):  # Zusatzscheinwerfer auf dem Alkoven
        b.cyl("Light_Head", (s * 1.6, 11.25, -18.9), 0.35, 0.3, axis="z", seg=14)
        b.box("Trim_Dark", (s * 1.6, 11.0, -18.7), (0.8, 0.4, 0.6), bevel=0.1)

    # Staukasten-Klappen, Tankdeckel, Tuerrahmen links ------------------------
    for zc in (-1.0, 5.5):
        b.box("Trim_Dark", (-W / 2 - 0.03, 0.4, zc), (0.05, 1.9, 3.2), bevel=0.1)
        b.box("Body_Paint", (-W / 2 - 0.05, 0.4, zc), (0.05, 1.7, 3.0), bevel=0.1)
        b.box("Chrome", (-W / 2 - 0.1, 0.4, zc + 1.1), (0.1, 0.15, 0.5))
    b.cyl("Chrome", (-W / 2 - 0.05, 0.6, 9.5), 0.35, 0.1, axis="x", seg=14)
    b.box("Trim_Dark", (W / 2 + 0.03, 7.65, DOOR_Z), (0.08, 0.25, 4.4))
    b.box("Trim_Dark", (W / 2 + 0.03, 3.75, DOOR[0] - 0.12), (0.08, 7.6, 0.25))
    b.box("Trim_Dark", (W / 2 + 0.03, 3.75, DOOR[1] + 0.12), (0.08, 7.6, 0.25))

    # Markise auf der Tuerseite
    b.cyl("Body_Lower", (W / 2 + 0.45, 8.6, 1.0), 0.35, 19.0, axis="z", seg=12)
    for z in (-8.0, 10.0):
        b.box("Chrome", (W / 2 + 0.2, 8.6, z), (0.5, 0.25, 0.25))

    # Dach: Klimaanlage, Dachluke, Dachtraeger --------------------------------
    b.box("Body_Paint", (0, 10.15, 2.0), (3.2, 1.1, 3.8), bevel=0.35, seg=3)
    for i in range(5):
        b.box("Trim_Dark", (0, 10.2, 0.6 + i * 0.7), (2.4, 0.6, 0.12))
    b.box("Trim_Dark", (0, 9.75, -2.0), (2.2, 0.35, 2.2), bevel=0.1)
    b.box("Glass", (0, 9.95, -2.0), (1.8, 0.1, 1.8), bevel=0.1)
    roof_rack(b)

    # Heck: Leiter, Ersatzrad, Ruecklichter, Stossstange -----------------------
    for x in (3.6, 4.6):
        b.box("Chrome", (x, 5.4, L / 2 + 0.35), (0.12, 8.8, 0.12))
    for i in range(10):
        b.box("Chrome", (4.1, 1.4 + i * 0.9, L / 2 + 0.35), (1.0, 0.1, 0.1))
    for x in (3.6, 4.6):
        b.box("Chrome", (x, 9.7, L / 2 + 0.2), (0.12, 0.12, 0.4))
    b.lathe("Rubber", (-2.4, 3.0, L / 2 + 0.75),
            [(1.2, -0.45), (1.6, -0.45), (1.8, -0.3), (1.8, 0.3), (1.6, 0.45), (1.2, 0.45)],
            axis="z", seg=24)
    b.cyl("Body_Lower", (-2.4, 3.0, L / 2 + 1.22), 1.62, 0.08, axis="z", seg=24)
    b.cyl("Chrome", (-2.4, 3.0, L / 2 + 0.3), 0.2, 0.6, axis="z", seg=8)
    for s in (-1, 1):
        b.box("Light_Tail", (s * 5.25, 1.9, L / 2 + 0.05), (0.8, 1.4, 0.15), bevel=0.05)
        b.box("Light_Amber", (s * 5.25, 0.85, L / 2 + 0.05), (0.8, 0.5, 0.15), bevel=0.05)
        b.box("Light_Tail", (s * 5.6, 0.0, L / 2 + 0.38), (0.6, 0.2, 0.08))  # Reflektor
    b.box("Chrome", (0, -2.0, L / 2 + 0.3), (11.8, 1.0, 0.7), bevel=0.35, seg=3)
    b.box("Trim_Dark", (0, -1.4, L / 2 + 0.66), (1.2, 0.5, 0.3), bevel=0.1)  # Anhaengerkupplung
    b.box("Plate", (1.2, 0.6, L / 2 + 0.05), (3.0, 0.8, 0.1), bevel=0.03)

    # Unterboden: Rahmen, Tank, Auspuff, Achsschutz ---------------------------
    for s in (-1, 1):
        b.box("Underbody", (s * 3.0, -1.7, 0), (0.6, 0.8, L + 1.0))
    for z in (-14, -6, 2, 8, 15):
        b.box("Underbody", (0, -1.6, z), (6.6, 0.5, 0.5))
    b.box("Underbody", (2.6, -2.1, 4.0), (2.4, 1.2, 4.0), bevel=0.2)
    b.cyl("Underbody", (-4.0, -2.2, 15.5), 0.22, 5.0, axis="z", seg=10)
    b.cyl("Chrome", (-4.0, -2.2, 18.1), 0.26, 0.5, axis="z", seg=10)

    # Einstiegsstufen (wie Greybox)
    for i, top in enumerate((-1.4, -2.8, -4.2)):
        x = W / 2 + 0.45 + 0.9 * i
        b.box("Kitchen_Metal", (x, top - 0.2, DOOR_Z), (0.9, 0.4, 3.6), bevel=0.05)
        for k in range(4):
            b.box("Chrome", (x, top + 0.02, DOOR_Z - 1.35 + k * 0.9), (0.7, 0.04, 0.2))
    # Seitenwangen der Treppe, schraeg vom Boden zum Wohnmobil
    slope = Matrix.Rotation(-math.atan2(3.0, 2.7), 4, "Z")
    for dz in (-1.85, 1.85):
        b.box("Kitchen_Metal", (W / 2 + 1.35, -2.6, DOOR_Z + dz), (3.6, 0.5, 0.1), rot=slope)


RACK_Z = (5.0, 16.0)
RACK_TOP = 10.4
ROOF_TIRES = [(-2.5, 7.6, 0), (-2.5, 12.4, 0), (-2.5, 7.6, 1), (-2.5, 12.4, 1)]  # x, z, Lage
ROOF_CANS = [(2.4, 6.6), (2.4, 8.3), (2.4, 10.0)]


def roof_rack(b):
    """Dachtraeger. Ersatzreifen und Kanister sind eigene Teile (RoofTire_n, RoofCan_n),
    das Spiel blendet sie je nach Vorrat ein (src/server/Systems/Storage.luau)."""
    z0, z1 = RACK_Z
    for s in (-1, 1):
        b.box("Chrome", (s * 4.9, RACK_TOP + 0.35, (z0 + z1) / 2), (0.15, 0.15, z1 - z0))
        for z in (z0, (z0 + z1) / 2, z1):
            b.box("Chrome", (s * 4.9, 10.0, z), (0.15, 0.7, 0.15))
    for k in range(9):
        b.box("Chrome", (0, RACK_TOP - 0.05, z0 + 0.3 + k * (z1 - z0 - 0.6) / 8), (9.8, 0.1, 0.12))
    for z in (z0, z1):
        b.box("Chrome", (0, RACK_TOP + 0.35, z), (9.8, 0.15, 0.15))
    prof = [(1.0, -0.42), (1.55, -0.45), (1.75, -0.3), (1.75, 0.3), (1.55, 0.45), (1.0, 0.42)]
    for i, (x, z, lay) in enumerate(ROOF_TIRES, 1):
        y = RACK_TOP + 0.45 + lay * 0.92
        b.lathe("RoofTire_%d" % i, (x, y, z), prof, axis="y", seg=22, closed=True)
        b.cyl("RoofRim_%d" % i, (x, y, z), 1.02, 0.7, axis="y", seg=16)
    for i, (x, z) in enumerate(ROOF_CANS, 1):
        b.box("RoofCan_%d" % i, (x, RACK_TOP + 0.8, z), (1.4, 1.6, 1.1), bevel=0.1)
        b.cyl("RoofCanCap_%d" % i, (x + 0.4, RACK_TOP + 1.7, z), 0.15, 0.25, axis="y", seg=8)
    # feste Ladung: Holzkiste mit Plane und Spanngurt
    b.box("Wood_Dark", (2.4, RACK_TOP + 0.6, 13.8), (2.6, 1.2, 2.8), bevel=0.05)
    b.box("Fabric_Blanket", (2.4, RACK_TOP + 1.25, 13.8), (2.7, 0.2, 2.9), bevel=0.08)
    b.box("Trim_Dark", (2.4, RACK_TOP + 0.7, 13.8), (2.75, 1.45, 0.12))


def cabinet(b, tag, xc, depth, z0, z1, y0, y1, face, doors):
    """Unterschrank mit hohlem Korpus und Tueren (CabDoor_<tag><n>), die das Spiel oeffnet."""
    t = 0.1
    xf = xc + face * depth / 2
    zc, ln, yc, hh = (z0 + z1) / 2, z1 - z0, (y0 + y1) / 2, y1 - y0
    b.box("Wood", (xc - face * (depth / 2 - t / 2), yc, zc), (t, hh, ln))
    b.box("Wood", (xc, y0 + 0.15, zc), (depth, 0.3, ln))
    b.box("Wood", (xc, y1 - t / 2, zc), (depth, t, ln))
    for z in (z0 + t / 2, z1 - t / 2):
        b.box("Wood", (xc, yc, z), (depth, hh, t))
    b.box("Wood_Inner", (xc - face * (depth / 2 - t - 0.01), yc, zc), (0.02, hh - 0.4, ln - 0.25))
    b.box("Wood_Inner", (xc, y0 + 0.31, zc), (depth - 0.25, 0.02, ln - 0.25))
    b.box("Wood", (xc, yc + 0.2, zc), (depth - 0.25, 0.08, ln - 0.25))  # Zwischenboden
    for k in range(1, doors):
        b.box("Wood", (xc + face * 0.1, yc, z0 + k * ln / doors), (depth - 0.2, hh, 0.08))
    dw = ln / doors
    for k in range(doors):
        dz = z0 + dw * (k + 0.5)
        b.box("CabDoor_%s%d" % (tag, k + 1), (xf + face * 0.03, yc - 0.05, dz), (0.06, hh - 0.45, dw - 0.12), bevel=0.03)
        b.box("CabHandle_%s%d" % (tag, k + 1), (xf + face * 0.1, yc + 0.6, dz + dw / 2 - 0.35), (0.08, 0.45, 0.1), bevel=0.03)
        # Vorraete im Schrank (sieht man nur bei offener Tuer)
        b.cyl("Kitchen_Metal", (xc - face * 0.4, y0 + 0.6, dz - 0.35), 0.22, 0.55, axis="y", seg=10)
        b.box("Book_Red" if k % 2 else "Book_Green", (xc - face * 0.3, y0 + 0.7, dz + 0.3), (0.7, 0.75, 0.45), bevel=0.03)
        b.cyl("Glass", (xc - face * 0.4, yc + 0.6, dz), 0.18, 0.7, axis="y", seg=10)


def door(b):
    """Einstiegstuer als eigene Teile (Door_*), damit sie im Spiel auf/zu gehen kann."""
    x = W / 2 - 0.05
    b.box("Door_Paint", (x, 3.75, DOOR_Z), (0.3, 7.4, 3.9), bevel=0.12)
    b.box("Door_Glass", (x + 0.16, 5.6, DOOR_Z), (0.05, 1.8, 2.2), bevel=0.15)
    b.box("Door_Trim", (x + 0.17, 5.6, DOOR_Z), (0.04, 2.1, 2.5), bevel=0.15)
    b.box("Door_Chrome", (x + 0.22, 3.7, DOOR_Z - 1.4), (0.12, 0.25, 0.7), bevel=0.05)
    b.box("Door_Chrome", (x - 0.22, 3.7, DOOR_Z - 1.4), (0.12, 0.25, 0.7), bevel=0.05)
    b.box("Door_StripeOrange", (x + 0.17, 2.3, DOOR_Z), (0.04, 0.6, 3.8))
    b.box("Door_StripeBrown", (x + 0.17, 2.9, DOOR_Z), (0.04, 0.4, 3.8))
    b.box("Door_Trim", (x + 0.17, 0.3, DOOR_Z), (0.04, 0.12, 3.8))


def interior(b):
    # Boden, Teppich ------------------------------------------------------------
    b.box("Floor", (0, 0.02, 0), (W - 1.02, 0.04, L - 1.02))
    for z in range(-16, 17, 2):
        b.box("Wood_Dark", (0, 0.045, z), (W - 1.05, 0.01, 0.06))
    b.box("Fabric_Blanket", (0.3, 0.06, -1.0), (3.0, 0.03, 6.0), bevel=0.01)

    # Fahrerhaus ---------------------------------------------------------------
    b.box("Dash", (0, 1.6, -15.5), (W - 1.0, 3.2, 2.0), bevel=0.3, seg=3)
    b.box("Dash", (0, 3.3, -15.9), (W - 1.2, 0.5, 1.6), bevel=0.2,
          rot=Matrix.Rotation(math.radians(-15), 4, "X"))
    for dx in (-0.55, 0.55):
        b.cyl("Light_Amber", (-2.8 + dx, 2.9, -14.47), 0.38, 0.05, axis="z", seg=16)
        b.torus("Chrome", (-2.8 + dx, 2.9, -14.45), 0.4, 0.05, axis="z", seg=16, ring=5)
    b.box("Chrome", (0.2, 2.2, -14.45), (1.6, 0.5, 0.06), bevel=0.04)  # Radio
    b.box("Trim_Dark", (2.8, 2.0, -14.47), (2.2, 0.9, 0.05), bevel=0.08)  # Handschuhfach
    b.box("Plate", (3.0, 3.58, -15.3), (1.4, 0.02, 1.0),
          rot=Matrix.Rotation(math.radians(8), 4, "Y"))  # Landkarte

    tilt = Matrix.Rotation(math.radians(-35), 4, "X")
    sw = Vector((-2.8, 3.8, -14.3))
    b.torus("Dash", tuple(sw), 0.95, 0.11, axis="z", seg=28, ring=6, rot=tilt)
    for k in range(3):
        rot = tilt @ Matrix.Rotation(math.radians(90 + k * 120), 4, "Z")
        off = (rot @ Vector((0.45, 0, 0)))
        b.box("Dash", tuple(sw + off), (0.9, 0.1, 0.08), rot=rot)
    b.cyl("Chrome", tuple(sw), 0.18, 0.12, axis="z", seg=12, rot=tilt)
    b.cyl("Dash", (-2.8, 3.2, -14.9), 0.14, 1.4, axis="z", seg=10, rot=tilt)
    b.cyl("Chrome", (-0.3, 1.4, -13.6), 0.06, 1.6, axis="y", seg=8,
          rot=Matrix.Rotation(math.radians(-15), 4, "X"))
    b.sphere("Trim_Dark", (-0.3, 2.2, -13.8), 0.2)

    def captain_chair(x):
        z = -12.5
        b.cyl("Trim_Dark", (x, 0.35, z), 0.5, 0.7, axis="y", seg=12)
        b.box("Trim_Dark", (x, 0.85, z), (2.4, 0.3, 2.4), bevel=0.1)
        b.box("Fabric_Seat", (x, 1.8, z), (2.6, 0.6, 2.6), bevel=0.25, seg=3)
        b.box("Fabric_Seat", (x, 3.5, -11.1), (2.6, 3.4, 0.6), bevel=0.25, seg=3)
        b.box("Fabric_Seat", (x, 5.6, -11.1), (1.6, 0.9, 0.5), bevel=0.2, seg=2)
        for s in (-1, 1):
            b.box("Fabric_Seat", (x + s * 1.35, 2.6, -12.2), (0.3, 0.3, 1.8), bevel=0.1)

    captain_chair(-2.8)
    captain_chair(2.8)

    # Sitzecke mit Tisch -----------------------------------------------------------
    def bench(z, back_z):
        b.box("Wood_Dark", (-4.0, 0.75, z), (2.6, 1.5, 2.6), bevel=0.05)
        b.box("Fabric_Seat", (-4.0, 1.8, z), (2.6, 0.6, 2.6), bevel=0.22, seg=3)
        b.box("Fabric_Seat", (-4.0, 3.6, back_z), (2.6, 3.0, 0.6), bevel=0.22, seg=3)
        for k in (-0.65, 0.65):
            b.box("Fabric_Seat", (-4.0 + k, 2.15, z), (1.2, 0.15, 2.4), bevel=0.06)

    bench(-9.5, -11.0)
    bench(-4.0, -2.5)
    b.box("Wood", (-4.0, 3.2, -6.75), (3.0, 0.3, 2.6), bevel=0.1)
    b.cyl("Chrome", (-4.0, 1.5, -6.75), 0.12, 3.0, axis="y", seg=10)
    b.cyl("Chrome", (-4.0, 0.06, -6.75), 0.6, 0.08, axis="y", seg=14)
    b.cyl("Fridge", (-3.6, 3.55, -6.4), 0.2, 0.4, axis="y", seg=12)  # Tasse
    b.box("Wood_Dark", (-4.5, 3.42, -7.1), (0.8, 0.12, 1.1), bevel=0.02)  # Buch

    # Vorhaenge an den Fenstern
    for z0, z1 in LEFT_WINDOWS:
        for zc in (z0 + 0.35, z1 - 0.35):
            b.box("Fabric_Curtain", (-W / 2 + 0.7, 5.1, zc), (0.2, 3.6, 0.7), bevel=0.08)
        b.cyl("Chrome", (-W / 2 + 0.7, 6.95, (z0 + z1) / 2), 0.05, z1 - z0 + 0.6, axis="z", seg=6)
    for z0, z1 in RIGHT_WINDOWS:
        for zc in (z0 + 0.35, z1 - 0.35):
            b.box("Fabric_Curtain", (W / 2 - 0.7, 5.1, zc), (0.2, 3.6, 0.7), bevel=0.08)
        b.cyl("Chrome", (W / 2 - 0.7, 6.95, (z0 + z1) / 2), 0.05, z1 - z0 + 0.6, axis="z", seg=6)

    # Kueche -------------------------------------------------------------------
    kx = W / 2 - 0.5 - 1.3
    cabinet(b, "R", kx, 2.6, -1.0, 7.8, 0.0, 3.5, -1, 4)
    b.box("Trim_Dark", (kx, 3.6, 3.4), (2.8, 0.2, 8.9), bevel=0.05)
    b.box("Kitchen_Metal", (kx, 3.72, 0.6), (1.8, 0.06, 1.8), bevel=0.15)
    b.box("Trim_Dark", (kx, 3.73, 0.6), (1.3, 0.06, 1.3), bevel=0.2)
    b.cyl("Chrome", (kx + 0.85, 4.2, 0.6), 0.07, 1.0, axis="y", seg=8)
    b.cyl("Chrome", (kx + 0.55, 4.65, 0.6), 0.06, 0.7, axis="x", seg=8)
    b.box("Dash", (kx, 3.72, 3.5), (2.0, 0.05, 2.0), bevel=0.05)
    for dx, dz in ((-0.45, -0.45), (0.45, -0.45), (-0.45, 0.45), (0.45, 0.45)):
        b.torus("Trim_Dark", (kx + dx, 3.78, 3.5 + dz), 0.28, 0.05, axis="y", seg=14, ring=4)
    b.cyl("Kitchen_Metal", (kx - 0.45, 4.0, 3.05), 0.3, 0.45, axis="y", seg=14)  # Topf
    b.cyl("Kitchen_Metal", (kx + 0.45, 3.95, 3.95), 0.22, 0.4, axis="y", seg=12, radius2=0.15)  # Kessel
    # Arbeitsflaeche statt Kuehlschrank: Brotkasten, Schneidebrett
    b.box("Wood_Dark", (kx + 0.3, 4.2, 6.6), (1.4, 0.9, 1.6), bevel=0.15)
    b.box("Wood", (kx - 0.3, 3.74, 5.4), (1.0, 0.06, 1.4), bevel=0.03)

    # Schraenke ---------------------------------------------------------------
    cx = -(W / 2 - 0.5 - 1.2)
    cabinet(b, "L", cx, 2.4, 1.0, 8.0, 0.0, 3.6, 1, 3)
    b.box("Trim_Dark", (cx, 3.65, 4.5), (2.5, 0.12, 7.1), bevel=0.03)
    for x, zc, ln in ((-(W / 2 - 0.5 - 1.0), 4.5, 7.0), (W / 2 - 0.5 - 1.0, 2.0, 6.0)):
        b.box("Wood", (x, H - 1.0, zc), (2.0, 2.0, ln), bevel=0.05)
        inner = 1 if x < 0 else -1
        for k in range(int(ln // 2)):
            z = zc - ln / 2 + 1.0 + k * 2.0
            b.box("Wood_Dark", (x + inner * 1.01, H - 1.0, z), (0.04, 1.6, 1.8), bevel=0.04)
            b.box("Chrome", (x + inner * 1.08, H - 1.6, z), (0.08, 0.1, 0.5))
    b.box("Wood_Dark", (-(W / 2 - 0.5 - 1.0) + 0.6, H + 0.0 - 0.02, 3.0), (0.7, 0.05, 1.0))

    # Trennwand mit Durchgang zum Schlafbereich
    gap = 3.4
    side_len = (W - 1.0 - gap) / 2
    for s in (-1, 1):
        b.box("Wood", (s * (gap / 2 + side_len / 2), H / 2, 9.0), (side_len, H, 0.4), bevel=0.03)
        b.box("Wood_Dark", (s * (gap / 2 + 0.08), H / 2 - 0.4, 9.0), (0.16, H - 0.8, 0.5))
    b.box("Wood", (0, (7.5 + H) / 2, 9.0), (gap, H - 7.5, 0.4))
    b.box("Fabric_Curtain", (-1.2, 4.2, 8.75), (1.0, 6.4, 0.12), bevel=0.04)

    # Bett ------------------------------------------------------------------------
    b.box("Wood", (0, 1.2, 13.5), (W - 1.0, 2.4, 6.0), bevel=0.05)
    b.box("Fabric_Bed", (0, 2.8, 13.5), (W - 1.4, 0.8, 5.6), bevel=0.3, seg=3)
    b.box("Fabric_Blanket", (0, 3.28, 12.6), (W - 1.6, 0.25, 3.7), bevel=0.1, seg=2)
    b.box("Fabric_Blanket", (0, 3.3, 10.82), (W - 1.6, 0.35, 0.4), bevel=0.12)
    for s in (-2.6, 2.6):
        b.sphere("Fabric_Bed", (s, 3.55, 15.6), 1.0, scale=(1.1, 0.3, 0.6), seg=14, rings=8)
    b.box("Wood_Dark", (0, 4.6, 16.3), (W - 1.0, 1.2, 0.3), bevel=0.05)  # Kopfteil

    # Wandverkleidung, Deckenleisten, Kram (Innenraum wirkt bewohnt) ---------
    for sx in (-1, 1):
        x = sx * (W / 2 - 0.53)
        spans = [(-10.5, 16.4)] if sx < 0 else [(-10.5, DOOR[0] - 0.3), (DOOR[1] + 0.3, 16.4)]
        for z0, z1 in spans:
            b.box("Wood_Dark", (x, 1.5, (z0 + z1) / 2), (0.05, 3.0, z1 - z0))
            b.box("Wood", (x - sx * 0.03, 3.05, (z0 + z1) / 2), (0.08, 0.12, z1 - z0))
            for z in range(int(z0) + 1, int(z1), 1):
                b.box("Trim_Dark", (x - sx * 0.03, 1.5, z), (0.02, 2.9, 0.03))
        b.box("Wood", (sx * (W / 2 - 0.6), H - 0.1, 0.0), (0.2, 0.2, L - 2.0))
    # Bilder und Uhr an der Trennwand (Wohnzimmerseite)
    for x, y, w_, h_ in ((-3.6, 5.4, 1.4, 1.0), (3.4, 5.8, 1.0, 1.3)):
        b.box("Wood_Dark", (x, y, 8.76), (w_ + 0.2, h_ + 0.2, 0.06))
        b.box("Plate", (x, y, 8.72), (w_, h_, 0.04))
    b.cyl("Plate", (3.4, 3.4, 8.74), 0.4, 0.05, axis="z", seg=16)
    b.torus("Trim_Dark", (3.4, 3.4, 8.72), 0.42, 0.04, axis="z", seg=16, ring=4)
    # Flaschen, Dosen und Geschirrtuch in der Kueche
    for i, (dz, r, h) in enumerate(((-2.0, 0.14, 0.8), (-1.6, 0.12, 0.6), (-1.25, 0.16, 0.5))):
        b.cyl("Glass" if i == 0 else "Kitchen_Metal", (kx + 0.7, 3.72 + h / 2, 2.0 + dz), r, h, axis="y", seg=10)
    b.box("Fabric_Curtain", (kx - 1.36, 2.9, 1.0), (0.04, 0.9, 0.5))
    # Jacke und Rucksack am Haken neben der Tuer
    b.box("Chrome", (W / 2 - 0.58, 6.2, -1.9), (0.12, 0.1, 0.8))
    b.box("Fabric_Blanket", (W / 2 - 0.75, 5.0, -2.1), (0.35, 2.2, 1.1), bevel=0.15)
    b.box("Fabric_Seat", (W / 2 - 0.85, 0.7, -2.0), (0.9, 1.4, 1.2), bevel=0.3, seg=2)
    # Erste-Hilfe-Kasten und Taschenlampe
    b.box("Rust", (-(W / 2 - 0.62), 6.0, -1.0), (0.2, 0.8, 1.0), bevel=0.06)
    b.box("Plate", (-(W / 2 - 0.73), 6.0, -1.0), (0.02, 0.5, 0.15))
    b.cyl("Trim_Dark", (-4.6, 3.45, -6.2), 0.1, 0.6, axis="z", seg=8)
    # Teppich im Schlafbereich, Schuhe, Nachttisch-Ablage mit Lampe
    b.box("Fabric_Curtain", (0, 0.06, 9.9), (3.0, 0.03, 1.4), bevel=0.01)
    for dx in (-0.4, 0.4):
        b.box("Trim_Dark", (1.6 + dx, 0.2, 10.2), (0.35, 0.3, 0.8), bevel=0.1)
    b.box("Wood_Dark", (-(W / 2 - 0.9), 5.0, 15.2), (0.8, 0.12, 1.4))
    b.cyl("Light_Amber", (-(W / 2 - 0.9), 5.35, 15.2), 0.2, 0.4, axis="y", seg=10, radius2=0.3)
    b.box("Wood_Dark", (-(W / 2 - 0.9), 5.25, 14.6), (0.5, 0.25, 0.35))  # Buecher
    # Armaturenbrett: Wackelfigur, Kaffeebecher, Zettel am Spiegel
    b.sphere("Light_Amber", (1.4, 3.85, -15.2), 0.16)
    b.cyl("Kitchen_Metal", (1.4, 3.6, -15.2), 0.09, 0.3, axis="y", seg=8)
    b.cyl("Fridge", (-1.2, 3.75, -14.9), 0.17, 0.4, axis="y", seg=10)
    b.box("Plate", (0, 7.4, -16.4), (0.5, 0.7, 0.02))

    # Deckenlampen
    for z in (-8, 3, 13):
        b.box("Light_Ceiling", (0, H - 0.07, z), (1.8, 0.08, 1.8), bevel=0.05)
        b.box("Trim_Dark", (0, H - 0.04, z), (2.1, 0.06, 2.1), bevel=0.05)


def interior_extra(b):
    """Mehr Wohnlichkeit: Teppiche, Regale mit Buechern, Pflanzen, Haengelampe, Lichterkette, Teddy, Dunstabzug, Kuehlbox; Horror-Spuren."""
    rng = random.Random(77)
    # Teppich im Wohnbereich (drei Lagen, Rand + Muster)
    b.box("Rug_Red", (-1.0, 0.07, -7.0), (4.2, 0.03, 7.6), bevel=0.01)
    b.box("Rug_Cream", (-1.0, 0.085, -7.0), (3.5, 0.03, 6.9), bevel=0.01)
    b.box("Rug_Red", (-1.0, 0.1, -7.0), (3.0, 0.03, 6.4), bevel=0.01)
    for k in range(5):
        b.box("Rug_Cream", (-1.0, 0.12, -9.4 + k * 1.2), (2.2, 0.02, 0.15))
    # Fussmatte an der Tuer
    b.box("Fabric_Curtain", (W / 2 - 1.5, 0.07, (DOOR[0] + DOOR[1]) / 2), (2.2, 0.04, DOOR[1] - DOOR[0] - 0.6), bevel=0.01)

    # Regale an der Trennwand, Buecher und Glaeser
    for sx, x0 in ((-1, -3.6), (1, 4.8)):
        b.box("Wood", (x0, 3.9, 8.45), (2.2, 0.12, 0.6), bevel=0.02)
        for s in (-0.9, 0.9):
            b.box("Wood_Dark", (x0 + s, 3.6, 8.5), (0.1, 0.5, 0.5))
        cols = ["Book_Red", "Book_Green", "Fabric_Blanket", "Wood_Dark", "Rug_Cream"]
        z = 8.45
        for k in range(7):
            h = rng.uniform(0.55, 0.85)
            b.box(rng.choice(cols), (x0 - 0.85 + k * 0.24, 3.96 + h / 2, z), (0.2, h, 0.42), bevel=0.02,
                  rot=Matrix.Rotation(math.radians(rng.uniform(-4, 4)), 4, "Z"))
        b.cyl("Glass", (x0 + 0.75, 4.3, z), 0.17, 0.5, axis="y", seg=10)
        b.cyl("Kitchen_Metal", (x0 + 0.45, 4.15, z), 0.12, 0.2, axis="y", seg=10)

    # Pflanzen: Tisch, Fensterbank, Kueche
    def plant(x, y, z, s=1.0):
        b.cyl("Rust", (x, y + 0.2 * s, z), 0.24 * s, 0.4 * s, axis="y", seg=10, radius2=0.18 * s)
        for k in range(4):
            a = k * 1.7 + rng.uniform(-0.3, 0.3)
            b.ico("Plant_Green", (x + math.cos(a) * 0.18 * s, y + 0.55 * s + k * 0.08 * s, z + math.sin(a) * 0.18 * s),
                  0.3 * s, scale=(1, 0.8, 1), subdiv=1, jitter=0.15, rng=rng)
    plant(-4.55, 3.36, -6.1)
    plant(W / 2 - 1.2, 3.72, 5.0, 0.9)
    plant(-(W / 2 - 0.9), 5.0, 13.6, 0.8)
    # haengende Pflanze am Haken
    b.cyl("Trim_Dark", (3.8, 8.2, -10.0), 0.02, 1.6, axis="y", seg=4)
    plant(3.8, 7.0, -10.0, 0.9)

    # Haengelampe ueber dem Tisch
    b.cyl("Trim_Dark", (-4.0, 8.0, -6.75), 0.025, 2.0, axis="y", seg=4)
    b.cyl("Trim_Dark", (-4.0, 6.8, -6.75), 0.6, 0.5, axis="y", seg=16, radius2=0.22)
    b.sphere("Light_Amber", (-4.0, 6.5, -6.75), 0.22)
    # Lichterkette unter der Decke (durchhaengend) mit Gluehbirnen
    pts = []
    for i in range(9):
        t = i / 8
        x = -5.2 + 10.4 * t
        pts.append((x, H - 0.55 - 0.5 * math.sin(math.pi * t), -9.8))
    b.tube("Trim_Dark", pts, 0.025, seg=4)
    for p in pts[1:-1]:
        b.sphere("Light_Amber", (p[0], p[1] - 0.14, p[2]), 0.1, seg=6, rings=4)
    # Dachluke mit Gitter
    b.box("Trim_Dark", (0, H - 0.05, -2.0), (1.9, 0.06, 1.9), bevel=0.04)
    for k in range(-2, 3):
        b.box("Chrome", (k * 0.32, H - 0.1, -2.0), (0.05, 0.04, 1.7))

    # Dunstabzug und Gewuerzregal ueber dem Herd
    kx = W / 2 - 0.5 - 1.3
    b.box("Chrome", (kx, 5.5, 3.5), (2.0, 0.3, 2.0), bevel=0.08)
    b.box("Chrome", (kx, 6.5, 3.5), (0.6, 1.8, 0.6), bevel=0.04)
    for k in range(5):
        b.cyl(["Fabric_Blanket", "Rust", "Plate", "Book_Green", "Book_Red"][k], (kx - 1.18, 4.6, 0.3 + k * 0.42), 0.12, 0.35, axis="x", seg=8)
    b.box("Wood_Dark", (kx - 1.15, 4.4, 1.15), (0.3, 0.06, 2.4))

    # Kuehlbox und Thermoskanne zwischen den Fahrersitzen
    b.box("Fridge", (0, 0.65, -12.6), (1.5, 1.3, 1.1), bevel=0.1)
    b.box("Trim_Dark", (0, 1.34, -12.6), (1.58, 0.1, 1.18), bevel=0.04)
    b.cyl("Kitchen_Metal", (0.2, 1.7, -12.6), 0.17, 0.7, axis="y", seg=10)

    # Teddy auf dem Bett (schief sitzend, ein Auge fehlt)
    tx, tz = 0.4, 15.0
    b.sphere("Fabric_Seat", (tx, 3.65, tz), 0.5, scale=(1, 1.1, 0.9), seg=12, rings=8)
    b.sphere("Fabric_Seat", (tx + 0.05, 4.35, tz - 0.1), 0.36, seg=12, rings=8)
    for s in (-1, 1):
        b.sphere("Fabric_Seat", (tx + s * 0.28, 4.62, tz - 0.05), 0.13, seg=8, rings=5)
        b.sphere("Fabric_Seat", (tx + s * 0.58, 3.7, tz - 0.1), 0.17, scale=(0.8, 1.4, 0.8), seg=8, rings=5)
    b.sphere("Trim_Dark", (tx - 0.12, 4.4, tz - 0.42), 0.06, seg=6, rings=4)
    b.sphere("Trim_Dark", (tx + 0.2, 4.28, tz - 0.4), 0.05, seg=6, rings=4)
    b.box("Rust", (tx + 0.12, 4.37, tz - 0.4), (0.18, 0.03, 0.02))  # Naht statt Auge
    # Kinderzeichnung ueber dem Bett
    b.box("Plate", (-2.0, 6.4, 16.34), (1.2, 0.9, 0.03))
    b.box("Rust", (-2.2, 6.3, 16.32), (0.3, 0.5, 0.02))
    b.box("Book_Green", (-1.8, 6.2, 16.32), (0.3, 0.35, 0.02))

    # Horror-Spuren: Handabdruck an der Trennwand, Kratzer am Kopfteil
    b.box("Rust", (2.2, 3.2, 8.74), (0.34, 0.45, 0.02), bevel=0.01)
    for k in range(4):
        b.box("Rust", (2.04 + k * 0.1, 3.58 + (0.06 if k in (1, 2) else 0), 8.74), (0.07, 0.3, 0.02), bevel=0.01)
    for k in range(4):
        b.box("Trim_Dark", (-1.3 + k * 0.3, 4.6, 16.14), (0.04, 0.9, 0.02),
              rot=Matrix.Rotation(math.radians(-14), 4, "Z"))


def markers(b):
    for name, pos in (
        ("Marker_Origin", (0, 0, 0)),
        ("Marker_Front", (0, 0, -17)),
        ("Marker_Right", (6, 0, 0)),
        ("Marker_HeadlightL", (-3.9, 1.6, HOOD_FRONT - 0.3)),
        ("Marker_HeadlightR", (3.9, 1.6, HOOD_FRONT - 0.3)),
    ):
        b.box(name, pos, (0.2, 0.2, 0.2))


def main():
    out = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
    os.makedirs(os.path.join(out, "previews"), exist_ok=True)
    rbxlib.reset_scene()

    shell_mesh = body_shell()
    b = rbxlib.Builder()
    b.add_blender_mesh("Body_Paint", shell_mesh)
    bpy.data.meshes.remove(shell_mesh)

    exterior(b)
    door(b)
    interior(b)
    interior_extra(b)
    for tag, (x, z) in WHEELS.items():
        wheel(b, tag, x, z)
    markers(b)

    objs = b.build_objects()
    total = 0
    print("Objekt, Dreiecke:")
    for o in sorted(objs, key=lambda o: o.name):
        t = rbxlib.triangle_count(o)
        total += t
        print(f"  {o.name:22s} {t:6d}")
        if t > 20000:
            raise SystemExit(f"{o.name} hat {t} Dreiecke (Roblox-Grenze 20000)")
    print(f"Gesamt: {total} Dreiecke in {len(objs)} Objekten")

    rbxlib.export_fbx(os.path.join(out, "RV.fbx"), objs)

    visible = [o for o in objs if not o.name.startswith("Marker_")]
    # Blender-Raum: x = -Roblox x, y = Roblox z, z = Roblox y (vorne = -y)
    rbxlib.render_preview(os.path.join(out, "previews", "rv_front_right.png"), visible,
                          cam_loc=(-34, -46, 12), look_at=(0, -2, 1), ground_z=-5.7, size=(1280, 800),
                          samples=48)
    rbxlib.render_preview(os.path.join(out, "previews", "rv_rear_left.png"), visible,
                          cam_loc=(30, 44, 10), look_at=(0, 2, 1), ground_z=-5.7, size=(1280, 800),
                          samples=48)
    # Innenraum von oben: Kamera schneidet alles oberhalb der Decke ab
    rbxlib.render_preview(os.path.join(out, "previews", "rv_interior_top.png"), visible,
                          cam_loc=(0, 0.5, 60), look_at=(0, 0.5, 0), lens=40, size=(700, 1100),
                          clip_start=51.3)
    # Ego-Perspektive vom Fahrersitz nach hinten
    rbxlib.render_preview(os.path.join(out, "previews", "rv_interior_firstperson.png"), visible,
                          cam_loc=(-0.5, -13.5, 5.6), look_at=(1.0, 10.0, 3.6), lens=18, samples=48)


if __name__ == "__main__":
    main()
