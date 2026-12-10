"""Baut Fahrzeuge und Kulisse fuer TheLongRide in Blender.

Aufruf:
    python build_props.py <ausgabeordner>
    blender -b -P build_props.py -- <ausgabeordner>

Ergebnis: <ausgabe>/Props/<Name>.fbx und <ausgabe>/previews/props_world.png.
Alle Modelle stehen mit der Unterseite auf y = 0, vorne = -z (Roblox-Raum).

    Sedan     altes Auto mit offener Motorhaube und Warnblinkern (Panne)
    Wreck     ausgebranntes Autowrack
    GasPump   Zapfsaeule mit Schlauch auf Betoninsel
    BusStop   Wartehaeuschen mit Bank, Fahrplan und Haltestellenschild
"""

import math
import os
import random
import sys

import bpy  # noqa: F401  (laedt auch mathutils)
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rbxlib  # noqa: E402

CAR_W, CAR_L = 6.6, 15.0
TIRE_R = 1.35


def car_wheel(b, x, z, burnt):
    side = 1 if x > 0 else -1
    c = (x, TIRE_R, z)
    if not burnt:
        prof = []
        w = 0.45
        for i in range(9):
            a = math.pi * (i / 8)
            prof.append((TIRE_R - 0.18 + 0.18 * math.sin(a), -w + (1 - math.cos(a)) * w))
        prof = [(0.8, -w + 0.04)] + prof + [(0.8, w - 0.04)]
        b.lathe("WheelTire", c, prof, axis="x", seg=24)
    rim = [(0.82, -0.4), (0.78, -0.3), (0.5, -0.12), (0.2, -0.2), (0.0, -0.2)]
    rim = [(r, -t * side) for r, t in rim]
    b.lathe("Rust" if burnt else "Chrome", c, rim, axis="x", seg=20)


def car(b, burnt=False, hood_open=False):
    paint = "Car_Burnt" if burnt else "Car_Paint"
    trim = "Car_Burnt" if burnt else "Trim_Dark"
    chrome = "Rust" if burnt else "Chrome"
    rng = random.Random(7 if burnt else 3)
    W, L = CAR_W, CAR_L

    # Unterteil mit Radkaesten (aus Einzelteilen, damit die Raeder frei bleiben)
    b.box(paint, (0, 1.95, 0), (W, 1.5, L), bevel=0.45, seg=3)
    for sz in (-1, 1):
        b.box(paint, (0, 1.05, sz * 6.55), (W - 0.2, 0.6, 1.9), bevel=0.25)  # Schuerze vorne/hinten
    for sx in (-1, 1):
        b.box(paint, (sx * (W / 2 - 0.25), 1.05, 0), (0.5, 0.6, 6.6), bevel=0.2)  # Schweller
        for wz in (-4.6, 4.6):
            b.arc(trim, (0, TIRE_R, wz), 1.55, 1.75,
                  *((W / 2 - 0.1, W / 2 + 0.08) if sx > 0 else (-W / 2 - 0.08, -W / 2 + 0.1)), 0, 180, seg=16)
    # Motorhaube, Kofferraum (leicht geneigt)
    if hood_open:
        # um das Scharnier an der Windschutzscheibe (y 2.75, z -2.6) hochgeklappt
        ang = math.radians(58)
        dy, dz = 0.1, -2.4
        center = (0, 2.75 + dy * math.cos(ang) - dz * math.sin(ang), -2.6 + dy * math.sin(ang) + dz * math.cos(ang))
        b.box(paint, center, (W - 0.4, 0.2, 4.8), bevel=0.15, rot=Matrix.Rotation(ang, 4, "X"))
        # Motor sichtbar
        b.box("Metal_Old", (0, 2.4, -5.0), (3.0, 1.0, 3.0), bevel=0.15)
        b.box("Underbody", (0.9, 2.95, -4.6), (1.0, 0.3, 1.4), bevel=0.1)
        b.cyl("Underbody", (-1.2, 2.9, -5.8), 0.45, 0.3, axis="y", seg=14)
        b.box("Rubber", (0, 2.7, -6.8), (3.6, 0.6, 0.3))
    else:
        b.box(paint, (0, 2.78, -5.0), (W - 0.4, 0.2, 4.8), bevel=0.15,
              rot=Matrix.Rotation(math.radians(-2), 4, "X"))
    b.box(paint, (0, 2.78, 5.6), (W - 0.4, 0.2, 3.6), bevel=0.15)

    # Fahrgastraum: Saeulen, Dach, Scheiben
    if not burnt:
        b.box("Glass", (0, 3.75, 0.6), (W - 0.75, 1.75, 6.4), bevel=0.3)
    roof_y = 4.75
    b.box(paint, (0, roof_y, 0.8), (W - 0.6, 0.3, 4.8), bevel=0.2)
    for sx in (-1, 1):
        for z0, z1, tilt in ((-2.45, -2.45, 32), (3.9, 3.9, -30)):
            b.box(paint, (sx * (W / 2 - 0.45), 3.8, z0), (0.3, 2.0, 0.3),
                  rot=Matrix.Rotation(math.radians(tilt), 4, "X"))
        b.box(paint, (sx * (W / 2 - 0.42), 3.8, 1.0), (0.25, 1.9, 0.25))  # B-Saeule
        # Tuerfugen, Griffe, Spiegel, Zierleiste
        for z in (-2.2, 1.0, 3.6):
            b.box(trim, (sx * (W / 2 + 0.02), 1.95, z), (0.04, 1.4, 0.05))
        for z in (-0.3, 2.4):
            b.box(chrome, (sx * (W / 2 + 0.05), 2.35, z), (0.08, 0.12, 0.5))
        b.box(chrome, (sx * (W / 2 + 0.03), 1.6, 0), (0.05, 0.1, L - 1.6))
        b.box(trim, (sx * (W / 2 + 0.25), 3.2, -2.1), (0.4, 0.4, 0.5), bevel=0.08)

    # Front: Grill, Scheinwerfer, Stossstange, Kennzeichen
    fz = -L / 2
    b.box(trim, (0, 2.0, fz - 0.02), (3.6, 0.9, 0.1), bevel=0.05)
    for i in range(4):
        b.box(chrome, (0, 1.7 + i * 0.2, fz - 0.06), (3.4, 0.05, 0.05))
    for sx in (-1, 1):
        if burnt:
            b.cyl(trim, (sx * 2.3, 2.05, fz - 0.02), 0.45, 0.1, axis="z", seg=14)
        else:
            b.cyl("Light_Head", (sx * 2.3, 2.05, fz - 0.03), 0.42, 0.1, axis="z", seg=16)
            b.torus(chrome, (sx * 2.3, 2.05, fz - 0.06), 0.46, 0.06, axis="z", seg=16, ring=5)
            b.box("Light_Amber", (sx * 2.95, 1.45, fz - 0.03), (0.5, 0.3, 0.1), bevel=0.04)
    b.box(chrome, (0, 1.1, fz - 0.25), (W + 0.2, 0.5, 0.45), bevel=0.2)
    b.box("Plate", (0, 1.1, fz - 0.5), (2.2, 0.55, 0.06), bevel=0.03)

    # Heck: Ruecklichter, Stossstange
    rz = L / 2
    for sx in (-1, 1):
        if not burnt:
            b.box("Light_Tail", (sx * 2.5, 2.1, rz + 0.02), (1.2, 0.5, 0.1), bevel=0.04)
            b.box("Light_Amber", (sx * 2.5, 1.7, rz + 0.02), (1.2, 0.25, 0.1), bevel=0.04)
    b.box(chrome, (0, 1.1, rz + 0.25), (W + 0.2, 0.5, 0.45), bevel=0.2)
    b.box("Plate", (0, 2.0, rz + 0.05), (2.2, 0.55, 0.06), bevel=0.03)

    # Innenraum (durch die Scheiben sichtbar)
    for z in (-0.6, 2.4):
        b.box("Fabric_Seat", (0, 2.9, z), (W - 1.4, 0.5, 1.6), bevel=0.15)
        b.box("Fabric_Seat", (0, 3.6, z + 0.8), (W - 1.4, 1.4, 0.4), bevel=0.15)
    b.box("Dash", (0, 3.0, -2.0), (W - 1.0, 0.6, 0.8), bevel=0.15)
    b.torus("Dash", (-1.4, 3.5, -1.6), 0.45, 0.06, axis="z", seg=16, ring=5,
            rot=Matrix.Rotation(math.radians(25), 4, "X"))

    for sx in (-1, 1):
        for wz in (-4.6, 4.6):
            car_wheel(b, sx * (W / 2 - 0.4), wz, burnt)

    if burnt:
        # Rostflecken, eingedelltes Dach, Glutreste
        for _ in range(22):
            sx = rng.choice((-1, 1))
            b.box("Rust", (sx * (W / 2 + 0.03), rng.uniform(1.4, 2.6), rng.uniform(-6.5, 6.5)),
                  (0.04, rng.uniform(0.2, 0.6), rng.uniform(0.3, 1.0)))
        for _ in range(8):
            b.box("Rust", (rng.uniform(-2.5, 2.5), 2.9, rng.uniform(-6.5, 6.8)),
                  (rng.uniform(0.4, 1.2), 0.04, rng.uniform(0.3, 1.0)))
        for _ in range(5):
            b.ico("Ember", (rng.uniform(-1.5, 1.5), 2.95, rng.uniform(-6, -3.5)), rng.uniform(0.12, 0.25),
                  subdiv=1)


def gas_pump(b):
    b.box("Concrete", (0, 0.3, 0), (4.4, 0.6, 9.0), bevel=0.25)
    b.box("Pump_Panel", (0, 0.65, 0), (4.5, 0.1, 9.1))
    # Saeule
    b.box("Pump_Body", (0, 3.6, 0), (2.6, 5.4, 1.8), bevel=0.25, seg=3)
    b.box("Pump_Panel", (0, 5.0, -0.92), (2.0, 1.6, 0.05), bevel=0.1)  # Anzeige vorne
    b.box("Pump_Panel", (0, 5.0, 0.92), (2.0, 1.6, 0.05), bevel=0.1)
    for i in range(3):
        b.box("Trim_Dark", (0, 5.35 - i * 0.35, -0.96), (1.6, 0.18, 0.03))
        b.box("Trim_Dark", (0, 5.35 - i * 0.35, 0.96), (1.6, 0.18, 0.03))
    b.box("Light_Ceiling", (0, 6.6, 0), (2.4, 0.6, 1.7), bevel=0.2)  # Leuchtkopf
    b.box("Pump_Body", (0, 7.0, 0), (2.7, 0.25, 1.9), bevel=0.08)
    # Zapfpistole und Schlauch auf der Strassenseite (-x)
    b.box("Trim_Dark", (-1.35, 3.8, 0), (0.25, 1.2, 0.8), bevel=0.08)
    b.box("Metal_Old", (-1.55, 3.7, 0), (0.3, 0.3, 0.9), bevel=0.05)
    pts = [(-1.4, 4.6, 0.3), (-1.9, 4.2, 0.6), (-2.1, 2.6, 0.7), (-1.8, 1.4, 0.6), (-1.4, 1.2, 0.3)]
    b.tube("Rubber", pts, 0.1, seg=6)
    # Anfahrschutz
    for z in (-3.6, 3.6):
        b.cyl("Pump_Body", (0, 1.9, z), 0.25, 2.6, axis="y", seg=10)
        b.cyl("Plate", (0, 2.6, z), 0.26, 0.4, axis="y", seg=10)
    # Eimer mit Wischer
    b.cyl("Metal_Old", (1.6, 1.3, -2.2), 0.4, 1.2, axis="y", seg=12)


def bus_stop(b):
    """Offene Seite zeigt nach -z (im Spiel zur Strasse gedreht)."""
    b.box("Concrete", (0, 0.2, 0), (10.0, 0.4, 5.0), bevel=0.1)
    # Rueckwand aus Glas mit Rahmen, Seitenwaende
    b.box("Glass", (0, 3.5, 1.8), (8.6, 5.0, 0.1))
    b.box("Metal_Old", (0, 1.0, 1.8), (8.8, 0.15, 0.2))
    b.box("Metal_Old", (0, 6.0, 1.8), (8.8, 0.15, 0.2))
    for x in (-4.4, 4.4):
        b.box("Metal_Old", (x, 3.5, 1.8), (0.2, 5.6, 0.2))
        b.box("Glass", (x, 3.5, 0.6), (0.1, 5.0, 2.4))
        b.box("Metal_Old", (x, 3.5, -0.6), (0.2, 5.6, 0.2))
    # Dach mit Ueberstand
    b.box("Metal_Old", (0, 6.35, 0.4), (9.6, 0.3, 3.6), bevel=0.1)
    b.box("Trim_Dark", (0, 6.15, 0.4), (9.4, 0.12, 3.4))
    # Bank
    b.box("Wood", (0, 1.65, 1.2), (6.0, 0.15, 0.9), bevel=0.05)
    for x in (-2.6, 2.6):
        b.box("Metal_Old", (x, 1.0, 1.2), (0.15, 1.2, 0.8))
    # Fahrplan / Plakat an der Rueckwand
    b.box("Poster", (-2.6, 3.6, 1.72), (2.0, 2.6, 0.05))
    b.box("Trim_Dark", (-2.6, 3.6, 1.74), (2.2, 2.8, 0.03))
    b.box("Poster", (2.4, 3.0, 1.72), (1.4, 1.0, 0.05))
    # Mast mit Haltestellenschild (rund, gelb-gruen) vor dem Haeuschen
    b.cyl("Metal_Old", (5.6, 3.6, -1.6), 0.12, 7.2, axis="y", seg=8)
    b.cyl("Light_Amber", (5.6, 6.6, -1.6), 0.75, 0.1, axis="x", seg=20)
    b.torus("Leaves_Birch", (5.6, 6.6, -1.6), 0.78, 0.08, axis="x", seg=20, ring=5)
    b.box("Plate", (5.6, 5.4, -1.6), (0.06, 0.8, 1.2))
    # Muelleimer
    b.cyl("Metal_Old", (-5.3, 0.9, -0.8), 0.45, 1.2, axis="y", seg=12)
    b.torus("Trim_Dark", (-5.3, 1.5, -0.8), 0.45, 0.06, axis="y", seg=12, ring=5)


PROPS = [
    ("Sedan", lambda b: car(b, burnt=False, hood_open=True)),
    ("Wreck", lambda b: car(b, burnt=True)),
    ("GasPump", gas_pump),
    ("BusStop", bus_stop),
]


def main():
    out = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
    prop_dir = os.path.join(out, "Props")
    os.makedirs(prop_dir, exist_ok=True)
    os.makedirs(os.path.join(out, "previews"), exist_ok=True)
    rbxlib.reset_scene()

    shown = []
    for i, (name, fn) in enumerate(PROPS):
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
            o.location.x = -(i - 1.5) * 13
            o.name = name + "_" + o.name
        shown += objs

    rbxlib.render_preview(os.path.join(out, "previews", "props_world.png"), shown,
                          cam_loc=(-8, -40, 14), look_at=(0, 0, 2.5), lens=30, size=(1400, 700),
                          samples=48, sun_angle=(55, 0, -40), ground_z=0)


if __name__ == "__main__":
    main()
