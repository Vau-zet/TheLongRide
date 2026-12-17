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
import rv_interior  # noqa: E402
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
    win_count = {"L": 0, "R": 0}

    def window(x, zc, length, y0=3.5, y1=6.5):
        yc = (y0 + y1) / 2
        sx = 1 if x > 0 else -1
        # jede Seitenscheibe ein eigenes Teil: das Spiel schiebt sie beim Oeffnen in die Wand
        side = "R" if sx > 0 else "L"
        win_count[side] += 1
        b.box("Glass_Win%s%d" % (side, win_count[side]), (x - sx * 0.2, yc, zc), (0.1, y1 - y0, length))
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


def markers(b):
    for name, pos in (
        ("Marker_Origin", (0, 0, 0)),
        ("Marker_Front", (0, 0, -17)),
        ("Marker_Right", (6, 0, 0)),
        ("Marker_HeadlightL", (-3.9, 1.6, HOOD_FRONT - 0.3)),
        ("Marker_HeadlightR", (3.9, 1.6, HOOD_FRONT - 0.3)),
    ):
        b.box(name, pos, (0.2, 0.2, 0.2))


# Nur fuer die Vorschau: Lampen im Innenraum (Blender-Raum: x = -x, y = z, z = y)
PREVIEW_LAMPS = [((0, z, 7.6), 900) for z in (-12, -8, -2, 3, 8, 13)]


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
    rv_interior.build(b, W, L, LEFT_WINDOWS, RIGHT_WINDOWS, DOOR)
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

    if os.environ.get("NO_PREVIEW"):
        return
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
                          clip_start=51.3, sun_energy=0.5, point_lights=PREVIEW_LAMPS)
    # Ego-Perspektive vom Fahrersitz nach hinten
    rbxlib.render_preview(os.path.join(out, "previews", "rv_interior_firstperson.png"), visible,
                          cam_loc=(-0.5, -13.5, 5.6), look_at=(1.0, 10.0, 3.6), lens=18, samples=48,
                          sun_energy=0.5, point_lights=PREVIEW_LAMPS)


    # Fahrerhaus von der Sitzecke aus und Schlafbereich von der Trennwand aus
    rbxlib.render_preview(os.path.join(out, "previews", "rv_interior_cockpit.png"), visible,
                          cam_loc=(0.5, -5.0, 5.2), look_at=(-0.5, -15.0, 3.2), lens=20, samples=48,
                          sun_energy=0.5, point_lights=PREVIEW_LAMPS)
    rbxlib.render_preview(os.path.join(out, "previews", "rv_interior_bed.png"), visible,
                          cam_loc=(0.5, 8.0, 5.8), look_at=(0.0, 16.0, 3.0), lens=20, samples=48,
                          sun_energy=0.5, point_lights=PREVIEW_LAMPS)


if __name__ == "__main__":
    main()
