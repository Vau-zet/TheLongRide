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
    Bridge    alte Betonbruecke ueber die Baeche (Unterseite = Flussbett)
"""

import math
import os
import random
import sys

import bpy  # noqa: F401  (laedt auch mathutils)
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rbxlib  # noqa: E402

def ry(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Y")


def rz(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Z")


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
    # Feinschliff: weisse Bauchbinde, Chromdeckel, Leuchtanzeigen, Halterung und Schlauchfuehrung
    for z in (-0.93, 0.93):
        b.box("Trim_White", (0, 3.6, z), (2.4, 0.5, 0.04))
        b.box("Light_Amber", (0.45, 5.0, z * 1.02), (0.9, 0.35, 0.03))
        b.box("Light_Amber", (-0.45, 5.0, z * 1.02), (0.5, 0.35, 0.03))
        b.box("Plate", (0, 2.2, z), (1.6, 0.7, 0.04))
    b.box("Chrome", (0, 7.2, 0), (2.8, 0.1, 2.0), bevel=0.04)
    b.box("Metal_Old", (-1.45, 3.2, 0), (0.18, 1.5, 0.5), bevel=0.05)
    b.cyl("Chrome", (-1.7, 4.6, 0.3), 0.12, 0.3, axis="x", seg=8)
    b.box("Concrete", (0, 0.65, 0), (4.6, 0.12, 9.2))
    for z in (-3.6, 3.6):
        b.torus("Stripe_Orange", (0, 2.9, z), 0.26, 0.05, axis="y", seg=10, ring=4)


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


# ---------------------------------------------------------------------------
# Orte an der Strecke. Gebaeude zeigen mit der Vorderseite nach -x (zur
# Strasse, wenn sie rechts davon stehen), Fahrzeuge nach -z.

def workshop(b):
    """Werkstatt mit zwei Toren (eins offen), Buero, Hebebuehne, Reifen und Faessern."""
    H, X0, X1, Z0, Z1 = 14.0, -11.0, 11.0, -17.0, 17.0
    b.box("Concrete", (0, 0.2, 0), (22.4, 0.4, 34.4))
    b.box("Concrete", (-14.0, 0.15, 0), (6.0, 0.3, 32.0), bevel=0.1)
    wx = X0 + 0.25

    def front(z0, z1, y0, y1, group="Wall_Plaster"):
        b.box(group, (wx, (y0 + y1) / 2, (z0 + z1) / 2), (0.5, y1 - y0, z1 - z0))

    front(Z0, -14, 0, H)
    front(-4, -2, 0, H)
    front(-14, -4, 10, H)
    front(-2, 8, 10, H)
    front(8, Z1, 0, 3)
    front(8, 10, 3, 7.5)
    front(15, Z1, 3, 7.5)
    front(8, Z1, 7.5, H)
    b.box("Wall_Plaster", (X1 - 0.25, H / 2, 0), (0.5, H, 34))
    for z in (Z0 + 0.25, Z1 - 0.25):
        b.box("Wall_Plaster", (0, H / 2, z), (22, H, 0.5))
    b.box("Wall_Plaster", (0, H / 2, 8.75), (21, H, 0.4))  # Buero abgetrennt
    b.box("Trim_Dark", (0, 0.7, 0), (22.6, 1.0, 34.6))  # Sockel
    # Buerofenster
    b.box("Glass", (wx, 5.25, 12.5), (0.1, 4.5, 5.0))
    b.box("Trim_Dark", (wx - 0.1, 5.25, 12.5), (0.15, 4.7, 0.15))
    for y in (3.0, 7.5):
        b.box("Trim_Dark", (wx - 0.15, y, 12.5), (0.25, 0.2, 5.3))
    # geschlossenes Rolltor mit Rippen
    b.box("Sheet_Metal", (wx + 0.1, 5.0, 3.0), (0.2, 10.0, 10.0))
    for i in range(16):
        b.box("Trim_Dark", (wx - 0.02, 0.4 + i * 0.6, 3.0), (0.06, 0.08, 9.9))
    b.box("Metal_Old", (wx - 0.1, 10.4, 3.0), (0.4, 0.8, 10.4), bevel=0.1)
    # offenes Tor: aufgerolltes Tor oben
    b.cyl("Sheet_Metal", (wx - 0.1, 9.5, -9.0), 0.5, 10.0, axis="z", seg=12)
    # Dach, Dachrand, Lueftungen
    b.box("Roof_Tar", (0, H + 0.25, 0), (23.0, 0.5, 35.0))
    b.box("Metal_Old", (X0 - 0.2, H + 0.1, 0), (0.3, 0.6, 35.0))
    for z in (-8, 6):
        b.cyl("Metal_Old", (3, H + 1.0, z), 0.6, 1.6, axis="y", seg=12)
        b.cyl("Metal_Old", (3, H + 1.9, z), 0.9, 0.2, axis="y", seg=12)
    # Fallrohr
    b.cyl("Metal_Old", (X0 - 0.3, H / 2, Z0 + 0.4), 0.18, H, axis="y", seg=8)
    # Schild ueber den Toren (Text setzt das Spiel davor)
    b.box("Sign_Blue", (X0 - 0.2, 12.0, -3.0), (0.3, 2.6, 20.0), bevel=0.1)
    for z in (-12.5, 6.5):
        b.box("Light_Ceiling", (X0 - 0.8, 13.6, z), (0.6, 0.25, 1.6))
        b.box("Metal_Old", (X0 - 0.4, 13.8, z), (0.8, 0.1, 0.2))
    # Innen: Oelfleck, Hebebuehne, Werkbank, Werkzeugwand, Lampen
    b.box("Roof_Tar", (-2, 0.42, -9), (5.0, 0.02, 3.5))
    for z in (-13.0, -5.0):
        b.box("Pump_Body", (0, 4.5, z), (1.0, 9.0, 1.0))
        b.box("Pump_Body", (0, 0.6, z), (2.0, 0.4, 2.0))
        b.box("Metal_Old", (-1.8, 2.2, z + (1.2 if z < -9 else -1.2)), (3.6, 0.3, 0.4))
    b.box("Wood", (9.6, 3.0, -9.0), (2.0, 0.3, 7.0))
    for z in (-12.2, -5.8):
        b.box("Metal_Old", (9.6, 1.4, z), (1.6, 2.8, 0.2))
    b.box("Wood_Dark", (10.6, 6.5, -9.0), (0.1, 3.5, 7.0))
    rng = random.Random(11)
    for _ in range(9):
        b.box("Metal_Old", (10.5, rng.uniform(5.2, 7.8), rng.uniform(-12, -6)), (0.15, rng.uniform(0.6, 1.4), 0.15))
    for z in (-12, -6):
        b.box("Light_Ceiling", (0, H - 1.0, z), (1.0, 0.15, 4.0))
    # Draussen: Reifenstapel, Faesser, Altoel-Kanister
    for k, (x, z) in enumerate(((-13.0, 12.5), (-15.2, 13.2), (-13.6, 15.2))):
        for i in range(5 - k):
            b.torus("Rubber", (x, 0.55 + i * 0.75, z), 1.05, 0.38, axis="y", seg=16, ring=8)
    for i, (x, z) in enumerate(((-13.6, -15.5), (-15.4, -15.0), (-14.4, -13.5))):
        grp = "Barrel_Red" if i != 1 else "Barrel_Blue"
        b.cyl(grp, (x, 1.7, z), 0.95, 3.1, axis="y", seg=16)
        for y in (0.9, 2.5):
            b.torus(grp, (x, y, z), 0.97, 0.06, axis="y", seg=16, ring=4)
        b.cyl("Metal_Old", (x + 0.4, 3.3, z), 0.15, 0.1, axis="y", seg=8)
    # --- Feinschliff: Ziegelsockel, Pilaster, Dachgesims, Torrahmen mit Warnstreifen, Fenster, Lampen ---
    b.box("Brick_2", (X0 - 0.3, 1.2, 0), (0.7, 2.0, 34.6))
    b.box("Brick_2", (X1 + 0.3, 1.2, 0), (0.7, 2.0, 34.6))
    for z in (Z0 - 0.3, Z1 + 0.3):
        b.box("Brick_2", (0, 1.2, z), (22.6, 2.0, 0.7))
    b.box("Trim_White", (0, 2.35, 0), (22.9, 0.25, 34.9))
    for z in (-16.6, -14.0, -2.0, 8.0, 16.6):
        b.box("Trim_White", (X0 - 0.45, H / 2, z), (0.5, H, 0.7), bevel=0.06)
    b.box("Trim_White", (0, H - 0.4, 0), (23.2, 0.7, 35.2), bevel=0.05)  # Dachgesims
    for zc in (3.0, -9.0):
        b.box("Trim_Dark", (X0 - 0.45, 5.3, zc - 5.35), (0.3, 10.6, 0.3))
        b.box("Trim_Dark", (X0 - 0.45, 5.3, zc + 5.35), (0.3, 10.6, 0.3))
        b.box("Trim_Dark", (X0 - 0.45, 10.55, zc), (0.3, 0.3, 10.7))
        for i in range(10):  # Warnstreifen am Torboden
            b.box("Stripe_Orange" if i % 2 == 0 else "Trim_Dark", (X0 - 0.5, 0.5, zc - 4.5 + i * 1.0), (0.2, 0.5, 1.0))
    # Rolltor: Sichtfensterreihe
    for i in range(6):
        b.box("Glass", (wx - 0.15, 8.7, 3.0 - 4.1 + i * 1.64), (0.06, 0.8, 1.3))
    # Seiten- und Rueckfenster
    for z in (Z0 + 0.3, Z1 - 0.3):
        for x in (-3.5, 3.5):
            b.box("Glass", (x, 8.5, z + (-0.05 if z < 0 else 0.05)), (3.2, 2.2, 0.1))
            b.box("Trim_Dark", (x, 8.5, z + (-0.12 if z < 0 else 0.12)), (3.5, 0.2, 0.18))
            b.box("Trim_Dark", (x, 7.4, z + (-0.12 if z < 0 else 0.12)), (3.5, 0.2, 0.18))
            b.box("Trim_Dark", (x, 9.6, z + (-0.12 if z < 0 else 0.12)), (3.5, 0.2, 0.18))
    # Wandlampen neben den Toren, Parapet-Kante, Satellit
    for z in (-14.8, 0.0, 7.0):
        b.box("Metal_Old", (X0 - 0.75, 9.4, z), (0.7, 0.15, 0.15))
        b.box("Light_Ceiling", (X0 - 1.1, 9.3, z), (0.3, 0.3, 0.5), bevel=0.06)
    b.cyl("Metal_Old", (X1 - 2, H + 1.4, 12), 0.9, 0.25, axis="x", seg=14, rot=ry(-30))
    # Draussen: Bollards, Palette mit Kisten, Werkzeugkasten, Schlauchtrommel, Kanalgitter
    for z in (-6.0, 1.5, 9.5, 15.0):
        b.cyl("Stripe_Orange", (X0 - 4.5, 0.8, z), 0.28, 1.6, axis="y", seg=10)
        b.torus("Trim_Dark", (X0 - 4.5, 1.2, z), 0.28, 0.05, axis="y", seg=10, ring=4)
    b.box("Wood", (-13.5, 0.25, 4.0), (2.6, 0.3, 2.6))
    for i, (dx, dz) in enumerate(((-0.5, -0.5), (0.5, 0.5), (0.4, -0.6))):
        b.box("Barrel_Blue" if i != 1 else "Barrel_Red", (-13.5 + dx, 0.95 + (i % 2) * 0.1, 4.0 + dz), (1.1, 1.0, 1.1), bevel=0.05)
    b.box("Barrel_Red", (-14.0, 0.9, 8.4), (2.4, 1.3, 1.0), bevel=0.1)  # Werkzeugwagen
    b.box("Trim_Dark", (-14.0, 1.6, 8.4), (2.5, 0.1, 1.1))
    for i in range(3):
        b.box("Metal_Old", (-14.0, 0.5 + i * 0.35, 7.9), (2.0, 0.22, 0.04))
    b.torus("Rubber", (-14.5, 1.2, -17.8), 0.7, 0.25, axis="z", seg=14, ring=6)
    for x in (-11.0, -3.0):  # Gitterrost
        b.box("Trim_Dark", (x, 0.43, -9.0), (0.1, 0.04, 3.0))
    # Reifenschild mit Reifen am Giebel
    b.torus("Rubber", (X0 - 0.9, 13.0, 8.8), 1.2, 0.45, axis="x", seg=18, ring=8)
    b.cyl("Chrome", (X0 - 0.9, 13.0, 8.8), 0.8, 0.1, axis="x", seg=14)


def phone_booth(b):
    """Telefonzelle: Rahmen mit Sprossenfenstern, Dach mit Schild, Telefon, Buch, Regal, Tuer offen."""
    b.box("Concrete", (0, 0.15, 0), (3.8, 0.3, 3.8), bevel=0.05)
    b.box("Trim_Dark", (0, 0.33, 0), (3.5, 0.06, 3.5))
    for x in (-1.55, 1.55):
        for z in (-1.55, 1.55):
            b.box("Sign_Blue", (x, 4.0, z), (0.28, 7.4, 0.28), bevel=0.04)
    def pane(x, z, sx, sz):
        b.box("Glass", (x, 4.4, z), (sx, 5.2, sz))
        b.box("Sign_Blue", (x, 0.9, z), (max(sx, 0.15), 1.0, max(sz, 0.15)))
        b.box("Sign_Blue", (x, 6.95, z), (max(sx, 0.18), 0.22, max(sz, 0.18)))
        for yy in (3.0, 4.4, 5.8):
            b.box("Sign_Blue", (x, yy, z), (max(sx, 0.12) if sx > sz else 0.12, 0.1, max(sz, 0.12) if sz > sx else 0.12))
        for off in (-0.95, 0.0, 0.95):
            if sx > sz:
                b.box("Sign_Blue", (x + off, 4.4, z), (0.1, 5.2, 0.12))
            else:
                b.box("Sign_Blue", (x, 4.4, z + off), (0.12, 5.2, 0.1))
    pane(1.55, 0, 0.1, 2.9); pane(0, -1.55, 2.9, 0.1); pane(0, 1.55, 2.9, 0.1)
    # Tuer vorn (-x), offen
    r = Matrix.Rotation(math.radians(-70), 4, "Y")
    b.box("Glass", (-2.1, 4.2, -2.1), (0.1, 5.4, 2.6), rot=r)
    b.box("Sign_Blue", (-2.1, 4.2, -2.1), (0.15, 5.8, 2.8), rot=r)
    b.box("Chrome", (-1.8, 3.8, -0.85), (0.15, 0.5, 0.08), rot=r)
    # Dach: Kasten + flache Haube + Schild
    b.box("Sign_Blue", (0, 7.75, 0), (3.7, 0.4, 3.7), bevel=0.1)
    b.box("Sign_Blue", (0, 8.2, 0), (3.1, 0.5, 3.1), bevel=0.15)
    b.box("Roof_Tar", (0, 8.55, 0), (2.6, 0.2, 2.6), bevel=0.08)
    for x, z, sx, sz in ((0, -1.88, 2.6, 0.05), (0, 1.88, 2.6, 0.05), (-1.88, 0, 0.05, 2.6)):
        b.box("Light_Ceiling", (x, 7.75, z), (sx, 0.28, sz))
    b.box("Light_Ceiling", (0, 7.5, 0), (1.0, 0.08, 1.0))
    # Telefon an der Rueckwand
    b.box("Metal_Old", (1.35, 4.6, 0), (0.3, 1.8, 1.1), bevel=0.06)
    b.box("Trim_Dark", (1.18, 5.0, 0), (0.12, 0.6, 0.6))
    for i in range(3):
        for j in range(3):
            b.box("Chrome", (1.17, 4.55 - i * 0.2, -0.3 + j * 0.3), (0.06, 0.12, 0.12))
    b.box("Chrome", (1.17, 3.9, 0.0), (0.08, 0.35, 0.7))
    b.box("Trim_Dark", (1.12, 4.3, 0.55), (0.18, 1.0, 0.22), bevel=0.06)
    b.box("Trim_Dark", (1.12, 4.8, 0.55), (0.2, 0.2, 0.3), bevel=0.05)
    b.box("Trim_Dark", (1.12, 3.8, 0.55), (0.2, 0.2, 0.3), bevel=0.05)
    b.tube("Cable", [(1.15, 3.75, 0.55), (1.0, 3.0, 0.4), (1.1, 2.8, 0.0), (1.2, 3.9, -0.2)], 0.04, seg=5)
    b.box("Metal_Old", (1.2, 2.6, 0), (0.6, 0.1, 1.4))
    b.box("Poster", (1.2, 2.75, 0), (0.45, 0.2, 1.0))
    b.box("Poster", (1.0, 2.9, -0.55), (0.1, 0.3, 0.1))
    b.box("Poster", (1.15, 5.9, 0), (0.05, 1.2, 1.4))   # Hinweisschild
    b.box("Rust", (1.45, 1.5, 0.9), (0.06, 1.0, 0.5))
    b.box("Rust", (-1.5, 0.45, 0.8), (0.3, 0.25, 0.7))


def camp(b):
    """Zeltplatz: Zelt, Feuerstelle (Glut leuchtet), Stuehle, Kuehlbox, Baumstamm."""
    rng = random.Random(21)
    tx, tz, half, h, ln = 5.0, 3.0, 3.0, 4.5, 7.0
    ang = math.atan2(half, h)
    slant = math.hypot(half, h)
    for s in (-1, 1):
        b.box("Tent_Fabric", (tx, h / 2, tz + s * half / 2), (ln, slant, 0.08),
              rot=Matrix.Rotation(-s * ang, 4, "X"))
    b.box("Tent_Fabric", (tx + ln / 2 - 0.05, h / 2 - 0.4, tz), (0.08, h - 0.8, half * 1.4))  # Rueckwand
    b.cyl("Wood_Dark", (tx, h, tz), 0.1, ln + 0.6, axis="x", seg=6)
    for x in (tx - ln / 2, tx + ln / 2):
        b.cyl("Wood_Dark", (x, h / 2, tz), 0.08, h, axis="y", seg=6)
        for s in (-1, 1):
            b.tube("Cable", [(x, h, tz), (x - 1.6 * (1 if x < tx else -1), 0.1, tz + s * 2.4)], 0.025, seg=4)
    b.box("Rubber", (tx, 0.03, tz), (ln + 0.4, 0.06, half * 2 + 0.4))
    b.box("Fabric_Blanket", (tx + 1.5, 0.3, tz), (3.0, 0.4, 2.0), bevel=0.15)
    b.box("Light_Ceiling", (tx - ln / 2 - 0.1, h - 0.6, tz), (0.3, 0.45, 0.3), bevel=0.05)
    # Feuerstelle
    fx, fz = -3.0, 0.0
    for i in range(10):
        a = i / 10 * math.tau
        b.ico("Rock", (fx + math.cos(a) * 1.6, 0.25, fz + math.sin(a) * 1.6), rng.uniform(0.35, 0.5), subdiv=1,
              jitter=0.12, rng=rng)
    b.cyl("Roof_Tar", (fx, 0.05, fz), 1.3, 0.1, axis="y", seg=16)
    for i in range(4):
        a = i / 4 * math.tau + 0.4
        b.tube("Bark_Brown", [(fx + math.cos(a) * 1.0, 0.2, fz + math.sin(a) * 1.0), (fx, 1.6, fz)], 0.18, seg=6,
               taper_to=0.08)
    for _ in range(7):
        b.ico("Ember", (fx + rng.uniform(-0.6, 0.6), 0.25, fz + rng.uniform(-0.6, 0.6)), rng.uniform(0.15, 0.3),
              subdiv=1)
    # Klappstuehle
    for (x, z, r) in ((-6.2, 1.5, 70), (-2.0, 3.6, 170)):
        rot = Matrix.Rotation(math.radians(r), 4, "Y")
        b.box("Tent_Fabric", (x, 1.6, z), (1.6, 0.1, 1.5), rot=rot)
        b.box("Tent_Fabric", (x, 2.5, z), (1.6, 1.6, 0.1), rot=rot @ Matrix.Translation((0, 0, 0.7)))
        for dx in (-0.75, 0.75):
            for dz in (-0.65, 0.65):
                b.cyl("Metal_Old", (x + dx * 0.9, 0.8, z + dz * 0.9), 0.05, 1.6, axis="y", seg=5)
    # Kuehlbox, Baumstamm als Bank, Wasserkanister
    b.box("Barrel_Red", (1.0, 0.75, -3.2), (2.0, 1.3, 1.3), bevel=0.15)
    b.box("Pump_Panel", (1.0, 1.45, -3.2), (2.05, 0.2, 1.35), bevel=0.08)
    b.cyl("Bark_Brown", (-3.0, 0.55, -3.6), 0.55, 4.5, axis="x", seg=12)
    b.cyl("Wood_Cut", (-0.73, 0.55, -3.6), 0.5, 0.05, axis="x", seg=12)
    b.box("Barrel_Blue", (2.6, 0.8, 0.0), (0.9, 1.6, 1.2), bevel=0.12)


def trailer(b):
    """Alter Wohnwagen mit Deichsel nach -z, Tuer rechts (+x)."""
    rng = random.Random(31)
    W, L, Y0, Y1 = 7.6, 16.0, 1.8, 8.6
    b.box("Trailer_Paint", (0, (Y0 + Y1) / 2, 0), (W, Y1 - Y0, L), bevel=1.1, seg=4)
    b.box("Barrel_Blue", (0, 3.6, 0), (W + 0.06, 0.5, L - 2.0))
    b.box("Barrel_Blue", (0, 3.0, 0), (W + 0.06, 0.15, L - 2.4))
    b.box("Underbody", (0, 1.5, 0), (W - 0.6, 0.4, L - 1.0))
    for s in (-1, 1):
        for z0, z1 in ((-5.5, -2.0), (3.5, 6.0)) if s > 0 else ((-5.5, -1.0), (1.5, 6.0)):
            b.box("Glass", (s * W / 2, 5.6, (z0 + z1) / 2), (0.1, 1.8, z1 - z0))
            b.box("Trim_Dark", (s * (W / 2 + 0.02), 5.6, (z0 + z1) / 2), (0.08, 2.0, z1 - z0 + 0.2))
    b.box("Glass", (0, 5.4, -L / 2), (W - 2.6, 1.4, 0.1))
    b.box("Trim_Dark", (0, 5.4, -L / 2 - 0.02), (W - 2.4, 1.6, 0.08))
    # Tuer
    b.box("Trailer_Paint", (W / 2 + 0.03, 4.6, 1.2), (0.08, 5.2, 2.2))
    b.box("Trim_Dark", (W / 2 + 0.05, 4.6, 1.2), (0.06, 5.4, 2.4))
    b.box("Glass", (W / 2 + 0.09, 6.0, 1.2), (0.05, 1.0, 1.2))
    b.box("Chrome", (W / 2 + 0.12, 4.2, 0.4), (0.1, 0.12, 0.4))
    b.box("Metal_Old", (W / 2 + 0.7, 1.0, 1.2), (1.2, 0.15, 2.0))
    b.box("Metal_Old", (0, Y1 + 0.3, 3.0), (2.2, 0.5, 2.2), bevel=0.15)
    # Achse mit Raedern
    for s in (-1, 1):
        car_wheel(b, s * (W / 2 - 0.5), 1.0, False)
        b.arc("Trim_Dark", (0, TIRE_R, 1.0), 1.55, 1.75,
              *((W / 2 - 0.1, W / 2 + 0.08) if s > 0 else (-W / 2 - 0.08, -W / 2 + 0.1)), 0, 180, seg=16)
    # Deichsel, Stuetzrad, Gasflasche
    for s in (-1, 1):
        b.tube("Metal_Old", [(s * 2.0, 1.4, -L / 2 + 0.6), (0, 1.3, -L / 2 - 3.0)], 0.15, seg=6)
    b.cyl("Metal_Old", (0, 1.3, -L / 2 - 3.2), 0.3, 0.6, axis="z", seg=10)
    b.cyl("Metal_Old", (0, 0.9, -L / 2 - 2.2), 0.12, 1.4, axis="y", seg=6)
    b.cyl("Rubber", (0, 0.3, -L / 2 - 2.2), 0.3, 0.2, axis="x", seg=10)
    b.cyl("Barrel_Red", (0, 2.2, -L / 2 - 1.0), 0.5, 1.6, axis="y", seg=12)
    for s in (-1, 1):
        b.box("Light_Tail", (s * 2.8, 2.4, L / 2 + 0.02), (0.9, 0.4, 0.08))
    # Rost und Moos (verlassen)
    for _ in range(14):
        s = rng.choice((-1, 1))
        b.box("Rust", (s * (W / 2 + 0.03), rng.uniform(2.2, 3.2), rng.uniform(-7, 7)),
              (0.04, rng.uniform(0.2, 0.6), rng.uniform(0.4, 1.2)))
    for _ in range(6):
        b.box("Moss", (rng.uniform(-3, 3), Y1 + 0.03, rng.uniform(-7, 7)), (rng.uniform(0.6, 1.6), 0.06,
              rng.uniform(0.6, 1.6)))


def hunting_stand(b):
    """Hochsitz: Stuetzen mit Kreuzstreben, Bretterwaende, Fensterluke nach -x, Dach mit Ueberstand,
    Leiter mit Podest vorne (-x), Bank, Auflage, Moos, Fundamentsteine."""
    rng = random.Random(5)
    FY = 11.0
    for sx in (-1, 1):
        for sz in (-1, 1):
            b.tube("Bark_Brown", [(sx * 2.7, 0, sz * 2.7), (sx * 2.0, FY + 4.0, sz * 2.0)], 0.28, seg=8, taper_to=0.22)
            b.ico("Rock", (sx * 2.7, 0.15, sz * 2.7), 0.55, subdiv=1, jitter=0.12, rng=rng)
    for y0, y1 in ((1.5, 6.0), (6.0, 10.5)):
        for sx in (-1, 1):
            b.tube("Bark_Brown", [(sx * (2.7 - 0.7 * y0 / 15), y0, -2.6), (sx * (2.7 - 0.7 * y1 / 15), y1, 2.6)], 0.13, seg=6)
            b.tube("Bark_Brown", [(sx * (2.7 - 0.7 * y0 / 15), y0, 2.6), (sx * (2.7 - 0.7 * y1 / 15), y1, -2.6)], 0.13, seg=6)
        b.tube("Bark_Brown", [(-2.6, y0, -2.5), (2.6, y1, -2.5)], 0.13, seg=6)
        b.tube("Bark_Brown", [(-2.6, y0, 2.5), (2.6, y1, 2.5)], 0.13, seg=6)
        b.tube("Bark_Brown", [(-2.6, y1, -2.5), (2.6, y0, -2.5)], 0.13, seg=6)
        b.tube("Bark_Brown", [(-2.6, y1, 2.5), (2.6, y0, 2.5)], 0.13, seg=6)
    for y in (1.5, 6.0, 10.5):
        for sz in (-1, 1):
            b.box("Wood", (0, y, sz * 2.4), (5.2, 0.22, 0.22))
    # Boden aus Brettern
    for i in range(10):
        b.box("Wood" if i % 3 else "Wood_Dark", (-2.25 + i * 0.5, FY, 0), (0.46, 0.3, 5.2))
    b.box("Wood_Dark", (0, FY - 0.25, 0), (5.2, 0.2, 0.3))
    # Waende: senkrechte Bretter mit Fugen
    def planks_z(z, x0, x1, y0, y1):
        n = int((x1 - x0) / 0.45)
        w = (x1 - x0) / n
        for i in range(n):
            h = (y1 - y0) * rng.uniform(0.96, 1.0)
            b.box("Wood_Dark" if i % 2 else "Wood", (x0 + (i + 0.5) * w, y0 + h / 2, z), (w - 0.04, h, 0.2), seg=1)
    for z in (-2.35, 2.35):
        planks_z(z, -2.4, 2.4, FY + 0.15, FY + 2.0)
        planks_z(z, 0.8, 2.4, FY + 2.0, FY + 3.8)
        b.box("Wood", (0, FY + 2.0, z), (4.9, 0.14, 0.3))
        b.box("Wood", (0, FY + 3.85, z), (4.9, 0.14, 0.3))
    # Rueckwand (+x) voll, Front (-x) mit Fensterluke
    for i in range(9):
        b.box("Wood_Dark" if i % 2 else "Wood", (2.35, FY + 2.0, -2.2 + i * 0.55), (0.22, 3.8, 0.5), seg=1)
    b.box("Wood_Dark", (-2.35, FY + 0.8, 0), (0.25, 1.6, 4.8))
    b.box("Wood_Dark", (-2.35, FY + 3.7, 0), (0.25, 0.6, 4.8))
    for z in (-2.3, 2.3):
        b.box("Wood", (-2.35, FY + 2.2, z), (0.3, 1.6, 0.35))
    b.box("Wood", (-2.4, FY + 1.7, 0), (0.45, 0.14, 4.8))                                   # Fensterbank
    b.box("Wood", (-2.55, FY + 2.0, 1.5), (0.1, 1.4, 1.1), rot=Matrix.Rotation(math.radians(30), 4, "Z"))  # Klappladen offen
    b.box("Wood_Dark", (-2.55, FY + 2.0, 1.5), (0.14, 1.4, 0.1), rot=Matrix.Rotation(math.radians(30), 4, "Z"))
    # Dach: Teerpappe, Ueberstand, Firstbrett, Wasserflecken
    b.box("Roof_Tar", (0, FY + 4.4, 0), (6.4, 0.25, 6.2), rot=Matrix.Rotation(math.radians(-10), 4, "Z"))
    for z in (-3.05, 3.05):
        b.box("Wood_Dark", (0, FY + 4.3, z), (6.3, 0.28, 0.12), rot=Matrix.Rotation(math.radians(-10), 4, "Z"))
    for i in range(6):
        b.box("Roof_Tar", (-2.4 + i * 1.0, FY + 4.57 - (i * 1.0 - 2.4) * 0.0 + 0.0, 0), (0.07, 0.04, 6.2), rot=Matrix.Rotation(math.radians(-10), 4, "Z"))
    b.box("Moss", (1.0, FY + 4.55, 0.8), (1.6, 0.05, 1.4), rot=Matrix.Rotation(math.radians(-10), 4, "Z"))
    # Innen: Bank, Gewehrauflage, Decke
    b.box("Wood", (1.4, FY + 1.1, 0), (1.0, 0.15, 3.0))
    b.box("Wood_Dark", (1.4, FY + 0.65, 1.3), (0.9, 0.9, 0.12))
    b.box("Wood_Dark", (1.4, FY + 0.65, -1.3), (0.9, 0.9, 0.12))
    b.box("Fabric_Blanket", (1.5, FY + 1.25, 0.3), (0.8, 0.12, 1.2), bevel=0.04)
    b.box("Wood_Dark", (-2.1, FY + 2.0, 0), (0.5, 0.2, 2.2))
    # Leiter: Holme, Sprossen, Podest, Handlauf, Fuss auf Steinen
    for z in (-0.8, 0.8):
        b.tube("Wood", [(-4.6, 0, z), (-2.4, FY + 0.2, z)], 0.12, seg=6)
    for i in range(1, 12):
        t = i / 12
        b.cyl("Wood", (-4.6 + 2.2 * t, FY * t, 0), 0.07, 1.7, axis="z", seg=6)
    b.box("Wood", (-2.9, FY - 0.15, 0), (1.4, 0.2, 2.4))
    for z in (-1.1, 1.1):
        b.box("Wood_Dark", (-3.1, FY + 0.5, z), (0.14, 1.2, 0.14))
    b.box("Wood_Dark", (-3.1, FY + 1.05, 0), (0.12, 0.12, 2.3))
    b.ico("Rock", (-4.7, 0.15, 0), 0.5, subdiv=1, jitter=0.12, rng=rng)
    b.box("Rust", (2.38, FY + 3.2, 0.9), (0.05, 0.3, 0.1))
    b.box("Moss", (-2.2, 0.2, 2.2), (0.8, 0.05, 0.8))


def power_pole(b):
    """Holzmast mit Querträger. Drahtpunkte (Roblox-Raum): (-3.2, 22.3, 0), (3.2, 22.3, 0), (0, 24.5, 0)."""
    b.cyl("Concrete", (0, 0.2, 0), 0.9, 0.4, axis="y", seg=10)
    b.cyl("Bark_Grey", (0, 12.0, 0), 0.46, 24.0, axis="y", seg=10, radius2=0.3)
    # Querträger doppelt, mit Streben
    b.box("Wood_Dark", (0, 21.6, 0.28), (8.0, 0.5, 0.2))
    b.box("Wood_Dark", (0, 21.6, -0.28), (8.0, 0.5, 0.2))
    for s in (-1, 1):
        b.tube("Metal_Old", [(0, 19.6, 0.42), (s * 2.6, 21.35, 0.42)], 0.07, seg=5)
        b.tube("Metal_Old", [(0, 19.6, -0.42), (s * 2.6, 21.35, -0.42)], 0.07, seg=5)
        b.cyl("Ceramic", (s * 3.2, 22.05, 0), 0.18, 0.5, axis="y", seg=8)
        for dy in (21.85, 22.0, 22.15):
            b.cyl("Ceramic", (s * 3.2, dy, 0), 0.28, 0.06, axis="y", seg=8)
        b.cyl("Metal_Old", (s * 3.2, 21.55, 0), 0.07, 0.3, axis="y", seg=6)
    b.cyl("Ceramic", (0, 24.25, 0), 0.18, 0.5, axis="y", seg=8)
    for dy in (24.05, 24.2, 24.35):
        b.cyl("Ceramic", (0, dy, 0), 0.28, 0.06, axis="y", seg=8)
    b.cyl("Wood_Dark", (0, 23.6, 0), 0.1, 1.2, axis="y", seg=6)
    # Trafo
    b.cyl("Metal_Old", (0.95, 17.6, 0), 0.7, 1.8, axis="y", seg=12)
    b.cyl("Trim_Dark", (0.95, 18.6, 0), 0.72, 0.15, axis="y", seg=12)
    b.cyl("Ceramic", (0.95, 18.9, 0), 0.12, 0.4, axis="y", seg=6)
    b.box("Metal_Old", (0.6, 17.6, 0), (0.3, 0.2, 1.2))
    # Steigeisen und Erdungskabel
    for i in range(6):
        y = 4.0 + i * 1.4
        b.box("Metal_Old", (0, y, 0.55 if i % 2 else -0.55), (0.12, 0.12, 0.35))
    b.tube("Cable", [(-0.4, 20.0, 0.0), (-0.5, 10.0, 0.0), (-0.5, 0.4, 0.0)], 0.04, seg=5)
    b.box("Plate", (-0.45, 9.0, 0), (0.05, 0.6, 0.4))
    b.box("Poster", (0.0, 8.0, 0.45), (0.3, 0.35, 0.03))
    b.box("Rust", (0, 5.0, 0.4), (0.4, 0.05, 0.05))


def canister(b):
    """Reservekanister (rot): Kreuzpraegung, Stege, Griff mit Gummigriff, Schraubdeckel mit Kette,
    Ausgiesser, Dellen, Rost, Etikett."""
    b.box("Barrel_Red", (0, 0.85, 0), (0.75, 1.5, 1.2), bevel=0.08)
    b.box("Barrel_Red", (0, 0.1, 0), (0.7, 0.2, 1.15), bevel=0.05)                      # Standrand
    for z in (-0.25, 0.0, 0.25):
        b.box("Barrel_Red", (0, 1.72, z), (0.2, 0.2, 0.12), bevel=0.03)
    b.box("Barrel_Red", (0, 1.83, 0), (0.22, 0.1, 0.7), bevel=0.03)
    b.box("Trim_Dark", (0, 1.95, 0), (0.1, 0.1, 0.74), bevel=0.02)                       # Gummigriff
    b.cyl("Metal_Old", (0, 1.7, 0.48), 0.13, 0.3, axis="y", seg=10)
    b.cyl("Trim_Dark", (0, 1.88, 0.48), 0.16, 0.08, axis="y", seg=10)                    # Deckel
    b.tube("Cable", [(0.12, 1.86, 0.48), (0.25, 1.7, 0.4), (0.3, 1.55, 0.2)], 0.015, seg=4)
    b.cyl("Metal_Old", (0, 1.85, -0.25), 0.07, 0.12, axis="y", seg=8)                    # Belueftung
    for s in (-1, 1):
        r = Matrix.Rotation(math.radians(40), 4, "X")
        b.box("Trim_Dark", (s * 0.39, 0.85, 0), (0.03, 1.1, 0.1), rot=r)
        b.box("Trim_Dark", (s * 0.39, 0.85, 0), (0.03, 1.1, 0.1), rot=Matrix.Rotation(math.radians(-40), 4, "X"))
        # umlaufende Stege und Randleiste
        for y in (0.3, 1.4):
            b.box("Trim_Dark", (s * 0.385, y, 0), (0.03, 0.05, 1.12))
        b.box("Trim_Dark", (s * 0.385, 0.85, 0.0), (0.03, 1.3, 0.04))
    for z in (-0.6, 0.6):
        b.box("Trim_Dark", (0, 0.85, z), (0.78, 1.4, 0.03))
    # Etikett und Zeichen
    b.box("Paint_Yellow", (0.39, 0.95, 0.0), (0.02, 0.4, 0.5))
    b.box("Trim_Dark", (0.4, 0.95, 0.0), (0.02, 0.06, 0.32))
    b.box("Trim_Dark", (0.4, 0.95, 0.0), (0.02, 0.32, 0.06))
    # Rost, Schmutz, Delle
    b.box("Rust", (-0.39, 0.25, 0.3), (0.02, 0.35, 0.5))
    b.box("Rust", (0.2, 0.05, 0.6), (0.3, 0.1, 0.02))
    b.box("Rust", (0.0, 1.5, -0.45), (0.5, 0.02, 0.35))


def _soldier(b, part, x, y, z, leader):
    """Maskierte Besatzung ab Huefte (y): Weste, Hals, bleiche Maske mit Augenhoehlen, Helm, Brille, Headset, Arme."""
    nm = lambda m: m + "_" + part
    b.box(nm("Trim_Dark"), (x, y + 0.5, z), (0.95, 1.0, 0.6), bevel=0.15)                    # Torso
    b.box(nm("Camo_Green"), (x, y + 0.65, z - 0.3), (0.8, 0.55, 0.08), bevel=0.03)           # Weste
    for sx in (-1, 1):
        b.box(nm("Trim_Dark"), (x + sx * 0.55, y + 0.85, z), (0.28, 0.28, 0.3), bevel=0.1)    # Schulter
        b.box(nm("Camo_Green"), (x + sx * 0.5, y + 0.45, z - 0.55), (0.26, 0.26, 0.9), bevel=0.08)  # Unterarm auf der Luke
    b.cyl(nm("Trim_Dark"), (x, y + 1.15, z), 0.2, 0.3, axis="y", seg=8)                       # Hals
    b.sphere(nm("Trim_White"), (x, y + 1.5, z - 0.03), 0.36, scale=(1.0, 1.1, 0.95), seg=12, rings=8)  # Maske
    for sx in (-1, 1):
        b.sphere(nm("Trim_Dark"), (x + sx * 0.14, y + 1.55, z - 0.33), 0.09, seg=6, rings=4)  # Augenhoehlen
    b.box(nm("Trim_Dark"), (x, y + 1.38, z - 0.35), (0.1, 0.22, 0.05))                        # Nasenschlitz
    for q in range(4):
        b.box(nm("Trim_Dark"), (x - 0.12 + q * 0.08, y + 1.22, z - 0.33), (0.03, 0.12, 0.03))  # Mundnaht
    b.sphere(nm("Camo_Green"), (x, y + 1.7, z + 0.02), 0.42, scale=(1.0, 0.75, 1.05), seg=12, rings=6)  # Helm
    b.cyl(nm("Trim_Dark"), (x, y + 1.62, z + 0.0), 0.44, 0.07, axis="y", seg=12)              # Helmrand
    b.box(nm("Glass"), (x, y + 1.7, z - 0.4), (0.62, 0.17, 0.06), bevel=0.02)                 # Schutzbrille
    b.box(nm("Trim_Dark"), (x, y + 1.7, z - 0.38), (0.7, 0.05, 0.05))
    for sx in (-1, 1):
        b.cyl(nm("Trim_Dark"), (x + sx * 0.4, y + 1.48, z), 0.13, 0.12, axis="x", seg=8)      # Headset
    b.tube(nm("Trim_Dark"), [(x + 0.4, y + 1.4, z), (x + 0.3, y + 1.2, z - 0.25), (x + 0.1, y + 1.2, z - 0.35)], 0.025, seg=4)
    if leader:
        b.cyl(nm("Trim_Dark"), (x - 0.15, y + 0.95, z - 0.75), 0.11, 0.35, axis="z", seg=8)   # Fernglas
        b.cyl(nm("Trim_Dark"), (x + 0.15, y + 0.95, z - 0.75), 0.11, 0.35, axis="z", seg=8)
        b.box(nm("Camo_Green"), (x, y + 0.95, z - 0.55), (0.5, 0.12, 0.1))
        b.tube(nm("Rust"), [(x, y + 0.95, z - 0.6), (x + 0.9, y + 0.95, z - 0.85)], 0.02, seg=3)
    else:
        b.sphere(nm("Trim_Dark"), (x - 0.35, y + 0.55, z - 0.65), 0.15, seg=6, rings=4)       # Hand am MG
    b.tube(nm("Rope"), [(x + 0.45, y + 0.2, z - 0.1), (x + 0.5, y - 0.1, z - 0.05)], 0.03, seg=4)


def _rider(b, part, x, y, z, side):
    """Sitzender Mitfahrer auf dem Deck: Beine ueber der Schuerze, Gewehr quer, Maske nach vorne gedreht."""
    nm = lambda m: m + "_" + part
    b.box(nm("Trim_Dark"), (x, y + 0.45, z), (0.75, 0.9, 0.55), bevel=0.12)
    b.box(nm("Camo_Green"), (x, y + 0.55, z - 0.26), (0.65, 0.5, 0.07))
    b.box(nm("Trim_Dark"), (x + side * 0.25, y + 0.2, z - 0.7), (0.3, 0.3, 0.9), bevel=0.1)    # Oberschenkel
    b.box(nm("Trim_Dark"), (x + side * 0.55, y - 0.05, z - 1.1), (0.3, 0.8, 0.3), bevel=0.08)
    b.sphere(nm("Trim_White"), (x, y + 1.15, z - 0.28), 0.3, scale=(1.0, 1.1, 0.95), seg=10, rings=6)
    for sx in (-1, 1):
        b.sphere(nm("Trim_Dark"), (x + sx * 0.11, y + 1.2, z - 0.55), 0.07, seg=6, rings=4)
    b.sphere(nm("Camo_Green"), (x, y + 1.35, z - 0.25), 0.36, scale=(1.0, 0.75, 1.05), seg=10, rings=6)
    b.box(nm("Glass"), (x, y + 1.32, z - 0.6), (0.5, 0.13, 0.05))
    b.box(nm("Metal_Old"), (x - side * 0.1, y + 0.7, z - 0.55), (0.12, 0.12, 1.5), rot=Matrix.Rotation(math.radians(side * 12), 4, "Y"))
    b.box(nm("Wood_Dark"), (x - side * 0.05, y + 0.55, z + 0.1), (0.14, 0.2, 0.5))


# Laufwerk des Panzers: Index 1-7 Laufrollen, 8 Antriebsrad (hinten), 9 Leitrad (vorne).
# Dieselben Werte stehen in Pursuers.luau (WHEELS) fuer die Drehanimation.
TANK_X = 2.6
TANK_WHEELS = {i: (-4.65 + (i - 1) * 1.55, 0.85, 0.8) for i in range(1, 8)}
TANK_WHEELS[8] = (6.45, 1.15, 0.95)
TANK_WHEELS[9] = (-6.35, 1.0, 0.85)


def pursuer(b):
    """Kampfpanzer (Leopard-2-Anmutung, Flecktarn). Front -z, Unterkante y = 0.
    Teilnamen: *_Hull fest, *_Turret dreht sich, *_Barrel dreht sich + Rueckstoss, *_W<L|R><1-9> Rollen drehen.
    Muendung bei (0, 3.7, -9.5): dort sitzt im Spiel das Muendungsfeuer (Pursuers.luau)."""
    rng = random.Random(17)
    H, T, B = "Hull", "Turret", "Barrel"
    def n(mat, part):
        return mat + "_" + part
    rot = lambda a, ax: Matrix.Rotation(math.radians(a), 4, ax)

    # ---- Laufwerk -------------------------------------------------------------------------
    for si, sx in enumerate((-1, 1)):
        side = "L" if sx < 0 else "R"
        x = sx * TANK_X
        for i, (z, y, r) in TANK_WHEELS.items():
            w = 0.5 if i <= 7 else 0.7
            b.cyl(n("Rubber", f"W{side}{i}"), (x, y, z), r, w + 0.05, axis="x", seg=18)
            b.cyl(n("Steel_Grey", f"W{side}{i}"), (x + sx * (w / 2 + 0.01), y, z), r * 0.62, 0.06, axis="x", seg=14)
            b.cyl(n("Steel_Grey", f"W{side}{i}"), (x + sx * (w / 2 + 0.06), y, z), r * 0.22, 0.1, axis="x", seg=8)
            for k in range(6 if i <= 7 else 10):
                a = k / (6 if i <= 7 else 10) * math.tau
                b.cyl(n("Steel_Grey", f"W{side}{i}"), (x + sx * (w / 2 + 0.05), y + math.sin(a) * r * 0.42, z + math.cos(a) * r * 0.42),
                      0.05, 0.06, axis="x", seg=5)
            if i == 8:                                                  # Zahnkranz des Antriebsrads
                for k in range(18):
                    a = k / 18 * math.tau
                    b.box(n("Steel_Grey", f"W{side}{i}"), (x, y + math.sin(a) * (r + 0.05), z + math.cos(a) * (r + 0.05)), (0.4, 0.22, 0.22),
                          rot=rot(-math.degrees(a), "X"))
        # Kette: obere/untere Bahn, Wickel um Rad vorne/hinten, Kettenglieder (Querstege)
        b.box(n("Rubber", "Track"), (x, 1.8, 0.05), (1.5, 0.16, 13.0))
        b.box(n("Rubber", "Track"), (x, 0.1, 0.0), (1.5, 0.2, 12.6))
        for zc, r in ((6.45, 1.15), (-6.35, 1.0)):
            b.cyl(n("Rubber", "Track"), (x, 0.95 if zc < 0 else 1.0, zc), r + 0.1, 1.5, axis="x", seg=18)
        for k in range(38):
            z = -6.2 + k * 0.33
            b.box(n("Trim_Dark", "Track"), (x, 0.0, z), (1.55, 0.1, 0.22), seg=1)
            b.box(n("Trim_Dark", "Track"), (x + sx * 0.8, 0.92, z), (0.08, 1.7, 0.05), seg=1) if abs(z) > 5.5 else None
        for k in range(4):                                              # Stuetzrollen oben
            b.cyl(n("Rubber", "Track"), (x, 1.62, -3.6 + k * 2.4), 0.28, 0.7, axis="x", seg=10)
    # ---- Wanne -----------------------------------------------------------------------------
    b.box(n("Trim_Dark", H), (0, 1.45, 0.1), (3.7, 1.7, 13.6), bevel=0.15)
    b.box(n("Camo_Green", H), (0, 2.47, 0.8), (6.2, 0.32, 12.4), bevel=0.08)                     # Oberdeck
    b.box(n("Camo_Green", H), (0, 2.073, -6.487), (6.0, 0.42, 3.2), bevel=0.06, rot=rot(-26, "X")) # Bugpanzer
    b.box(n("Camo_Green", H), (0, 2.25, -7.3), (6.0, 0.8, 0.12), rot=rot(-26, "X"))
    b.box(n("Trim_Dark", H), (0, 1.5, 7.3), (6.0, 2.0, 0.3), bevel=0.06)                        # Heck
    b.box(n("Camo_Green", H), (0, 2.5, 7.15), (6.2, 0.5, 0.35), bevel=0.05)
    for sx in (-1, 1):                                                                           # Frontkotfluegel + Schmutzfaenger
        b.box(n("Camo_Green", H), (sx * 2.75, 2.45, -6.5), (1.9, 0.12, 2.6), bevel=0.04, rot=rot(-12, "X"))
        b.box(n("Rubber", H), (sx * 2.75, 1.95, -7.65), (1.9, 0.9, 0.1))
        b.box(n("Rubber", H), (sx * 2.75, 2.0, 7.4), (1.9, 0.9, 0.1))
        b.box(n("Lamp_Glass", H), (sx * 2.4, 2.75, -6.35), (0.5, 0.35, 0.3), bevel=0.05)      # Scheinwerfer
        b.box(n("Trim_Dark", H), (sx * 2.4, 2.75, -6.5), (0.62, 0.42, 0.3), bevel=0.05)
        b.box(n("Light_Tail", H), (sx * 2.7, 2.6, 7.4), (0.5, 0.25, 0.1))                    # Ruecklichter
        b.cyl(n("Steel_Grey", H), (sx * 1.35, 1.6, 7.5), 0.3, 0.3, axis="z", seg=10)         # Abschleppoese
    # Seitenschuerzen (Segmente mit Spalt) + Haltegriffe
    for sx in (-1, 1):
        for k in range(5):
            z = -4.3 + k * 2.55
            b.box(n("Camo_Green", H), (sx * 3.385, 2.12, z), (0.14, 0.95, 2.4), bevel=0.03, seg=1)
            b.box(n("Trim_Dark", H), (sx * 3.5, 2.3, z - 1.1), (0.06, 0.12, 0.12))
            b.box(n("Trim_Dark", H), (sx * 3.5, 2.0, z + 0.9), (0.08, 0.5, 0.06))
        b.box(n("Camo_Green", H), (sx * 3.385, 2.12, -6.1), (0.14, 0.9, 1.4), bevel=0.03, rot=rot(sx * 0, "Z"))
        b.box(n("Trim_Dark", H), (sx * 3.35, 2.58, 0.8), (0.12, 0.06, 12.0))                    # Oberkante
    # Fahrerluke (offen), Winkelspiegel, Lueftergitter am Heck
    b.cyl(n("Camo_Green", H), (0, 2.85, -4.3), 0.55, 0.3, axis="y", seg=12)
    b.cyl(n("Camo_Green", H), (0, 3.02, -4.3), 0.6, 0.08, axis="y", seg=12)
    for k in (-1, 0, 1):
        b.box(n("Glass", H), (k * 0.33, 3.0, -4.75), (0.22, 0.12, 0.1))
    for k in range(7):
        b.box(n("Steel_Grey", H), (0, 2.72, 4.9 + k * 0.28), (3.6, 0.06, 0.14))
    b.box(n("Trim_Dark", H), (0, 2.68, 5.7), (3.8, 0.06, 2.2))
    for sx in (-1, 1):
        b.cyl(n("Steel_Grey", H), (sx * 1.2, 2.75, 7.0), 0.28, 0.5, axis="y", seg=8)
    # Abschleppseile vorne am Bugpanzer, Reserveglieder
    for sx in (-1, 1):
        b.tube(n("Cable", H), [(sx * 2.4, 2.9, -6.0), (sx * 2.5, 3.0, -4.9), (sx * 2.4, 2.85, -3.8), (sx * 2.2, 2.7, -4.9), (sx * 2.4, 2.9, -6.0)], 0.09, seg=5)
        b.cyl(n("Steel_Grey", H), (sx * 2.4, 2.6, -7.4), 0.14, 0.2, axis="z", seg=8)
    for k in range(9):
        b.box(n("Trim_Dark", H), (-1.8 + k * 0.45, 2.25 - k * 0.0, -6.7), (0.4, 0.14, 0.3), rot=rot(-26, "X"))
    # ---- Fracht auf dem Hinterdeck ----------------------------------------------------------
    for z in (5.0, 6.1):
        b.cyl(n("Camo_Green", H), (2.1, 3.2, z), 0.45, 1.1, axis="y", seg=12, radius2=0.42)
        for yy in (2.85, 3.5):
            b.cyl(n("Steel_Grey", H), (2.1, yy, z), 0.47, 0.07, axis="y", seg=12)
        b.cyl(n("Steel_Grey", H), (2.1, 3.77, z), 0.38, 0.04, axis="y", seg=10)
    for i in range(2):                                                                           # Munitionskisten
        b.box(n("Wood_Dark", H), (-1.9, 3.0 + i * 0.55, 5.3), (1.3, 0.5, 0.9), bevel=0.04, rot=rot(i * 7, "Y"))
        b.box(n("Metal_Old", H), (-1.9, 3.25 + i * 0.55, 5.3), (0.14, 0.04, 0.95), rot=rot(i * 7, "Y"))
    b.box(n("Tent_Fabric", H), (-1.9, 3.95, 5.4), (1.5, 0.08, 1.1), rot=rot(5, "Z"))
    for z in (5.0, 5.8):
        b.tube(n("Rope", H), [(-2.7, 2.6, z), (-1.9, 4.0, z), (-1.0, 2.6, z)], 0.04, seg=4)
    for k in range(5):                                                                           # Sandsaecke am Heck
        b.sphere(n("Fabric_Blanket", H), (-0.2 + k * 0.5, 2.9, 6.9), 0.28, scale=(1.0, 0.7, 1.2), seg=8, rings=5)
    # ---- Turm -----------------------------------------------------------------------------
    TY = 2.7
    b.cyl(n("Trim_Dark", T), (0, TY + 0.1, 0.5), 2.0, 0.25, axis="y", seg=24)
    b.box(n("Camo_Green", T), (0, TY + 0.95, 0.5), (3.84, 1.5, 4.7), bevel=0.18, seg=2)          # Rumpf
    b.box(n("Camo_Green", T), (0, TY + 1.75, 0.2), (3.6, 0.2, 4.2), bevel=0.08)                 # Dach
    for sx in (-1, 1):                                                                           # Keilfront (Pfeilform)
        b.box(n("Camo_Green", T), (sx * 1.45, TY + 0.95, -2.1), (2.2, 1.5, 0.45), bevel=0.1, rot=rot(sx * -36, "Y"))
        b.box(n("Camo_Green", T), (sx * 1.1, TY + 1.7, -1.85), (1.5, 0.3, 1.2), bevel=0.06, rot=rot(sx * -20, "Y") @ rot(8, "X"))
    b.box(n("Trim_Dark", T), (0, TY + 0.95, -2.55), (1.7, 1.4, 0.4), bevel=0.1)
    b.box(n("Camo_Green", T), (0, TY + 1.1, -2.9), (2.0, 1.25, 0.5), bevel=0.12)                # Blende
    b.box(n("Camo_Green", T), (0, TY + 1.05, 3.4), (3.64, 1.6, 2.0), bevel=0.14)                 # Turmheck/Bunker
    b.box(n("Trim_Dark", T), (0, TY + 1.0, 4.45), (3.6, 1.3, 0.12))
    # Ersatzboxen/Frachtkorb am Heck des Turms
    bz = 5.15
    b.box(n("Metal_Old", T), (0, TY + 0.25, bz), (3.5, 0.1, 1.2))
    for sx in (-1, 1):
        b.box(n("Metal_Old", T), (sx * 1.7, TY + 1.0, bz), (0.08, 1.5, 1.2))
        b.box(n("Metal_Old", T), (sx * 1.7, TY + 1.75, bz), (0.08, 0.08, 1.2))
    b.box(n("Metal_Old", T), (0, TY + 1.75, bz + 0.6), (3.5, 0.08, 0.08))
    for k in range(5):
        b.box(n("Metal_Old", T), (0, TY + 0.4 + k * 0.32, bz + 0.6), (3.5, 0.05, 0.05))
    b.cyl(n("Fabric_Blanket", T), (0.0, TY + 0.8, bz - 0.1), 0.5, 2.7, axis="x", seg=12)          # Tarnnetz-Rolle
    for k in range(3):
        b.cyl(n("Rope", T), (-1.0 + k * 1.0, TY + 0.8, bz - 0.1), 0.52, 0.06, axis="x", seg=12)
    b.sphere(n("Camo_Green", T), (-1.0, TY + 1.55, bz - 0.2), 0.5, scale=(1.1, 0.8, 1.3), seg=10, rings=6)   # Seesack
    b.sphere(n("Fabric_Blanket", T), (0.4, TY + 1.5, bz - 0.1), 0.45, scale=(1.2, 0.75, 1.2), seg=10, rings=6)
    for sx in (-1, 1):                                                                           # Kanister
        b.box(n("Camo_Green", T), (sx * 1.35, TY + 1.25, bz + 0.1), (0.55, 0.75, 0.3), bevel=0.05)
        b.box(n("Trim_Dark", T), (sx * 1.35, TY + 1.7, bz + 0.1), (0.3, 0.08, 0.15))
        b.box(n("Metal_Old", T), (sx * 1.35, TY + 1.25, bz + 0.27), (0.2, 0.45, 0.02))
    b.box(n("Wood_Dark", T), (-0.5, TY + 0.55, bz + 0.2), (0.9, 0.5, 0.6), bevel=0.04)          # Kiste
    b.tube(n("Rope", T), [(-1.3, TY + 1.9, bz + 0.5), (0.0, TY + 2.0, bz + 0.5), (1.3, TY + 1.9, bz + 0.5)], 0.04, seg=4)
    # Nebelwurfbecher (2 x 4 Rohre je Seite)
    for sx in (-1, 1):
        for k in range(4):
            b.cyl(n("Trim_Dark", T), (sx * 2.05, TY + 1.15, -1.6 + k * 0.28), 0.1, 0.55, axis="y", seg=8,
                  rot=rot(sx * -28, "Z"))
            b.cyl(n("Steel_Grey", T), (sx * 2.22, TY + 1.42, -1.6 + k * 0.28), 0.085, 0.04, axis="y", seg=8, rot=rot(sx * -28, "Z"))
        b.box(n("Trim_Dark", T), (sx * 2.0, TY + 0.95, -1.2), (0.12, 0.4, 1.3))
    # Kommandantenkuppel mit Periskopen, MG-Ring und Kommandant
    cx, cz = 0.95, 0.95
    b.cyl(n("Camo_Green", T), (cx, TY + 2.05, cz), 0.62, 0.4, axis="y", seg=14)
    for k in range(8):
        a = k / 8 * math.tau
        b.box(n("Glass", T), (cx + math.cos(a) * 0.62, TY + 2.28, cz + math.sin(a) * 0.62), (0.16, 0.14, 0.16), rot=rot(-math.degrees(a), "Y"))
    b.torus(n("Trim_Dark", T), (cx, TY + 2.4, cz), 0.62, 0.05, axis="y", seg=14, ring=5)
    b.cyl(n("Metal_Old", T), (cx - 0.35, TY + 2.55, cz - 0.4), 0.05, 1.0, axis="z", seg=6)
    _soldier(b, T, cx, TY + 2.3, cz, leader=True)
    # Ladeluke links: geschlossen (der Lader sitzt im Turm und ist nicht zu sehen)
    b.cyl(n("Camo_Green", T), (-1.0, TY + 1.9, 1.5), 0.5, 0.2, axis="y", seg=12)
    b.cyl(n("Camo_Green", T), (-1.0, TY + 2.03, 1.5), 0.54, 0.08, axis="y", seg=12)
    b.torus(n("Trim_Dark", T), (-1.0, TY + 2.08, 1.5), 0.5, 0.03, axis="y", seg=12, ring=4)
    b.box(n("Metal_Old", T), (-1.0, TY + 2.14, 1.5), (0.5, 0.05, 0.08))
    # Richtschuetzen-Optik (Turm), Laser
    b.box(n("Camo_Green", T), (-0.9, TY + 2.35, -0.5), (0.9, 1.0, 0.9), bevel=0.08)
    b.box(n("Trim_Dark", T), (-0.9, TY + 2.95, -0.5), (0.95, 0.12, 0.95))
    b.box(n("Glass", T), (-0.9, TY + 2.4, -0.96), (0.6, 0.5, 0.05))
    b.box(n("Trim_Dark", T), (0.0, TY + 1.95, -1.9), (0.6, 0.3, 0.3), bevel=0.04)               # Laser vorn
    b.box(n("Glass", T), (0.0, TY + 1.97, -2.06), (0.4, 0.18, 0.04))
    # Antennen, Turmschild, Rost
    for sx in (-1, 1):
        b.cyl(n("Trim_Dark", T), (sx * 1.6, TY + 1.9, 3.0), 0.16, 0.25, axis="y", seg=8)
        b.tube(n("Metal_Old", T), [(sx * 1.6, TY + 2.0, 3.0), (sx * 1.65, TY + 4.6, 3.1)], 0.035, seg=4)
    b.box(n("Plate", T), (-1.96, TY + 0.9, 0.9), (0.04, 0.45, 0.7))
    b.box(n("Rust", T), (0.0, TY + 1.9, 2.4), (1.4, 0.02, 0.8))
    # ---- Kanone ---------------------------------------------------------------------------
    GY = TY + 1.0
    b.cyl(n("Trim_Dark", B), (0, GY, -7.6), 0.25, 10.0, axis="z", seg=14)                        # langes Rohr
    b.cyl(n("Camo_Green", B), (0, GY, -4.4), 0.38, 3.4, axis="z", seg=14)                       # Waermeschutz
    for z in (-3.1, -3.7, -4.3, -4.9, -5.5):
        b.cyl(n("Trim_Dark", B), (0, GY, z), 0.4, 0.06, axis="z", seg=14)
    b.cyl(n("Camo_Green", B), (0, GY, -8.9), 0.43, 1.3, axis="z", seg=14)                       # Absaugung
    b.cyl(n("Trim_Dark", B), (0, GY, -8.9), 0.46, 0.08, axis="z", seg=14)
    b.cyl(n("Trim_Dark", B), (0, GY, -12.4), 0.32, 0.55, axis="z", seg=14)                      # Muendungsstueck
    b.cyl(n("Trim_Dark", B), (0, GY, -12.1), 0.36, 0.1, axis="z", seg=14)
    b.cyl(n("Light_Tail", B), (0, GY, -12.7), 0.14, 0.04, axis="z", seg=10)
    b.cyl(n("Trim_Dark", B), (0, GY, -2.9), 0.5, 0.5, axis="z", seg=14)                         # Rohrwiege in Blende
    b.box(n("Trim_Dark", B), (0, GY + 0.0, -2.7), (1.4, 0.9, 0.4), bevel=0.08)
    # ---- Flecktarn: die Farbe liegt als buendige Kachelflaeche IN der Oberflaeche (nur 1,2 cm Abstand),
    #      Muster per Rauschen (Gruen = Grundfarbe, dazu Braun und Schwarz), ohne sichtbare Hoehenunterschiede.
    import bmesh as _bm

    def _h(ix, iy, sd):
        v = math.sin(ix * 127.1 + iy * 311.7 + sd * 74.7) * 43758.5453
        return v - math.floor(v)

    def _vn(u, v, sd):
        iu, iv = math.floor(u), math.floor(v)
        fu, fv = u - iu, v - iv
        fu, fv = fu * fu * (3 - 2 * fu), fv * fv * (3 - 2 * fv)
        a, b_, c, d = _h(iu, iv, sd), _h(iu + 1, iv, sd), _h(iu, iv + 1, sd), _h(iu + 1, iv + 1, sd)
        return (a * (1 - fu) + b_ * fu) * (1 - fv) + (c * (1 - fu) + d * fu) * fv

    def _fbm(u, v, sd):
        return _vn(u, v, sd) * 0.6 + _vn(u * 2.1, v * 2.1, sd + 3) * 0.28 + _vn(u * 4.3, v * 4.3, sd + 7) * 0.12

    def camo_at(u, v, sd):
        x, y = u * 0.42, v * 0.9                                   # gestreckt in u-Richtung wie auf dem Foto
        wx = x + 1.6 * _fbm(y * 0.6, x * 0.6, sd + 5)
        brown = _fbm(wx, y, sd)
        black = _fbm(x * 1.2 + 9, y * 1.25 + 4, sd + 11)
        if black > 0.64:
            return "Camo_Black"
        if brown > 0.55:
            return "Camo_Brown"
        return "Camo_Green"

    def tiles(part, mp, u0, u1, v0, v1, sd, cell=0.1, skip=None):
        """Flecktarn als Flaeche in einer Ebene. Rundere Raender: Marching Squares auf einem Punktraster,
        Uebergaenge werden an den Kantenmitten diagonal abgeschnitten (45-Grad-Fasen statt Treppen).
        Gleiche Farben werden zeilenweise zu langen Rechtecken zusammengefasst."""
        nu, nv = max(1, round((u1 - u0) / cell)), max(1, round((v1 - v0) / cell))
        du, dv = (u1 - u0) / nu, (v1 - v0) / nv
        col = [[None] * (nv + 1) for _ in range(nu + 1)]
        for i in range(nu + 1):
            for j in range(nv + 1):
                u, v = u0 + i * du, v0 + j * dv
                col[i][j] = "Camo_Green" if (skip and skip(u, v)) else camo_at(u, v, sd)

        def emit(c, pts):
            bm = _bm.new()
            vs = [bm.verts.new(mp(p[0], p[1])) for p in pts]
            bm.faces.new(vs)
            _bm.ops.recalc_face_normals(bm, faces=bm.faces)
            b.merge(n(c, part), bm)

        for j in range(nv):
            run, start = None, 0
            for i in range(nu + 1):
                cc = None
                if i < nu:
                    q = (col[i][j], col[i + 1][j], col[i + 1][j + 1], col[i][j + 1])
                    cc = q[0] if q[0] == q[1] == q[2] == q[3] else "mixed"
                if cc != run:
                    if run and run != "mixed":
                        emit(run, [(u0 + start * du, v0 + j * dv), (u0 + i * du, v0 + j * dv),
                                   (u0 + i * du, v0 + (j + 1) * dv), (u0 + start * du, v0 + (j + 1) * dv)])
                    run, start = cc, i
                if cc == "mixed":
                    P = [(u0 + i * du, v0 + j * dv), (u0 + (i + 1) * du, v0 + j * dv),
                         (u0 + (i + 1) * du, v0 + (j + 1) * dv), (u0 + i * du, v0 + (j + 1) * dv)]
                    M = [((P[k][0] + P[(k + 1) % 4][0]) / 2, (P[k][1] + P[(k + 1) % 4][1]) / 2) for k in range(4)]
                    cs = [col[i][j], col[i + 1][j], col[i + 1][j + 1], col[i][j + 1]]
                    st = next(k for k in range(4) if cs[k] != cs[(k - 1) % 4])
                    runs, k, seen = [], st, 0
                    while seen < 4:
                        ln = 1
                        while ln < 4 - seen and cs[(k + ln) % 4] == cs[k]:
                            ln += 1
                        runs.append((k, ln))
                        k, seen = (k + ln) % 4, seen + ln
                    for (a, ln) in runs:
                        e = (a + ln - 1) % 4
                        poly = [M[(a - 1) % 4]] + [P[(a + t) % 4] for t in range(ln)] + [M[e]]
                        emit(cs[a], poly)
                    if len(runs) >= 3:                                    # Luecke in der Mitte
                        best = max(runs, key=lambda r: r[1])
                        emit(cs[best[0]], [M[(a - 1) % 4] for (a, ln) in runs])
                    run = None if False else run
        # (letzte Zeile: offener Lauf wird oben beim naechsten Wechsel geschlossen, am Zeilenende ist i == nu)
    OFF = 0.0
    # Seitenschuerzen, Segmente fortlaufend gemustert
    segs = [(-6.8, -5.4)] + [(-4.3 + k * 2.55 - 1.17, -4.3 + k * 2.55 + 1.17) for k in range(5)]
    for sx in (-1, 1):
        for (za, zb) in segs:
            x = sx * (3.49 + OFF)
            tiles(H, lambda u, v, x=x: (x, v, u), za, zb, 1.68, 2.57, 3 + (sx > 0))
        # Turmflanken und Heck-Korbseiten
        x = sx * (1.95 + OFF)
        tiles(T, lambda u, v, x=x: (x, v, u), -1.55, 2.6, TY + 0.38, TY + 1.52, 21 + (sx > 0))
        x = sx * (1.85 + OFF)
        tiles(T, lambda u, v, x=x: (x, v, u), 2.6, 4.25, TY + 0.4, TY + 1.7, 31 + (sx > 0))
    # Oberdeck (ohne Turmring, Luke, Lueftergitter-Zone), Turmdach, Bugpanzer
    deck_skip = lambda u, v: (u * u + (v - 0.5) ** 2 < 2.1 ** 2) or (u * u + (v + 4.3) ** 2 < 0.75 ** 2)
    tiles(H, lambda u, v: (u, 2.66 + OFF, v), -2.95, 2.95, -5.25, 4.75, 41, skip=deck_skip)
    roof_skip = lambda u, v: ((u - 0.95) ** 2 + (v - 0.95) ** 2 < 0.8 ** 2) or ((u + 1.0) ** 2 + (v - 1.5) ** 2 < 0.75 ** 2) or (abs(u + 0.9) < 0.6 and abs(v + 0.5) < 0.6)
    tiles(T, lambda u, v: (u, TY + 1.88 + OFF, v), -1.5, 1.5, -1.55, 2.0, 51, skip=roof_skip)
    cg, sg = math.cos(math.radians(-26)), math.sin(math.radians(-26))
    def glacis(u, v):
        ly = 0.21 + OFF
        return (u, 2.1 + ly * cg - v * sg, -6.5 + ly * sg + v * cg)
    tiles(H, glacis, -2.85, 2.85, -1.45, 1.45, 61)
    # (keine Rostflaechen auf dem Deck: alles Farbige liegt buendig in der Oberflaeche)


def _gunman(b, x, y, z, aim_x=0.0):
    """Maskierte Figur ab Huefte (y), Gewehr zeigt nach vorne (-z)."""
    b.box("Trim_Dark", (x, y + 0.9, z), (1.5, 1.7, 0.9), bevel=0.3)           # Torso
    b.box("Trim_White", (x, y + 1.0, z - 0.45), (0.5, 0.9, 0.05))              # Hemd
    b.cyl("Trim_Dark", (x, y + 1.85, z), 0.3, 0.3, axis="y", seg=8)             # Hals
    b.sphere("Trim_Dark", (x, y + 2.35, z + 0.08), 0.6)                         # Kopf
    b.sphere("Trim_White", (x, y + 2.3, z - 0.15), 0.46, scale=(1, 1.1, 0.7))   # Maske
    for ex in (-0.17, 0.17):
        b.sphere("Trim_Dark", (x + ex, y + 2.4, z - 0.5), 0.1)                  # Augenhoehlen
    b.box("Trim_Dark", (x, y + 2.15, z - 0.5), (0.1, 0.25, 0.06))
    b.cyl("Trim_Dark", (x, y + 2.85, z + 0.05), 0.72, 0.12, axis="y", seg=10)   # Hutkrempe
    b.cyl("Trim_Dark", (x, y + 3.05, z + 0.05), 0.46, 0.4, axis="y", seg=10)    # Hutkrone
    for sx in (-1, 1):                                                          # Arme zur Waffe
        b.box("Trim_Dark", (x + sx * 0.85, y + 1.3, z - 0.5), (0.38, 0.38, 1.5), bevel=0.15)
    b.box("Metal_Old", (x + aim_x, y + 1.3, z - 1.9), (0.3, 0.4, 2.6), bevel=0.05)  # Lauf
    b.box("Wood_Dark", (x + aim_x, y + 1.15, z - 0.4), (0.28, 0.5, 1.0), bevel=0.06)  # Schaft
    b.box("Trim_Dark", (x + aim_x, y + 1.55, z - 1.2), (0.2, 0.2, 0.5))              # Visier


def _window(b, x, y, z, side, broken=False, boarded=False, shutters=True, rng=None):
    """Fenster in einer Wand bei z (side=-1: Front -z, +1: Rueckseite). Breite 2.2, Hoehe 2.4."""
    off = side * 0.06
    b.box("Trim_White", (x, y, z + off), (2.6, 2.8, 0.14))
    b.box("Trim_Dark" if broken else "Glass", (x, y, z + off * 2), (2.1, 2.3, 0.06))
    if not broken:
        b.box("Trim_White", (x, y, z + off * 2.6), (0.14, 2.3, 0.06))
        b.box("Trim_White", (x, y + 0.2, z + off * 2.6), (2.1, 0.14, 0.06))
    b.box("Trim_White", (x, y - 1.5, z + side * 0.3), (2.9, 0.18, 0.55))
    if shutters:
        for sx in (-1, 1):
            if broken and rng and rng.random() < 0.5:
                b.box("Shutter", (x + sx * 2.0, y - 0.4, z + side * 0.3), (1.2, 2.5, 0.1),
                      rot=Matrix.Rotation(sx * math.radians(rng.uniform(8, 20)), 4, "Z"))
            else:
                b.box("Shutter", (x + sx * 1.95, y, z + off * 2), (1.2, 2.7, 0.1))
                for k in (-0.8, 0, 0.8):
                    b.box("Shutter", (x + sx * 1.95, y + k, z + off * 3), (1.1, 0.12, 0.06))
    if boarded:
        for ang in (25, -25):
            b.box("Wood", (x, y, z + off * 4), (3.0, 0.35, 0.1), rot=Matrix.Rotation(math.radians(ang), 4, "Z"))


def _gable_roof(b, W, D, top, pitch_deg, tile, over=0.9, missing_side=None, rng=None):
    pitch = math.radians(pitch_deg)
    half = W / 2 + over
    rise = math.tan(pitch) * (W / 2)
    run = half / math.cos(pitch)
    for sx in (-1, 1):
        rot = Matrix.Rotation(-sx * pitch, 4, "Z")
        cy = top + rise - math.tan(pitch) * half / 2 + 0.2
        if missing_side == sx:
            for z in [i * 1.6 - D / 2 for i in range(int(D / 1.6) + 1)]:
                if rng.random() < 0.75:
                    b.box("Wood_Dark", (sx * half / 2, cy, z), (run, 0.32, 0.32), rot=rot)
            continue
        b.box(tile, (sx * half / 2, cy, 0), (run, 0.3, D + 2 * over), rot=rot)
        n = 7
        for i in range(n):
            t = (i + 0.5) / n
            xx = sx * half * t
            yy = top + rise + 0.2 - math.tan(pitch) * half * t + 0.2
            b.box(tile, (xx, yy, 0), (0.12, 0.16, D + 2 * over), rot=rot)
        # Traufbrett und Dachrinne
        b.box("Trim_White", (sx * (half - 0.05), top + rise - math.tan(pitch) * half + 0.05, 0), (0.12, 0.45, D + 2 * over))
        b.cyl("Metal_Old", (sx * (half + 0.15), top + rise - math.tan(pitch) * half - 0.1, 0), 0.2, D + 2 * over, axis="z", seg=8)
    b.cyl(tile, (0, top + rise + 0.35, 0), 0.32, D + 2 * over + 0.1, axis="z", seg=8)
    return rise


def house(b, variant="A", seed=1):
    """Dorfhaus, Eingang an der Strassenseite (-z), Unterkante y = 0.
    A: Fachwerk mit Ziegeldach, B: Holzhaus mit Veranda, R: Ruine von B."""
    rng = random.Random(seed)
    ruin = variant == "R"
    W, D, H = (15.0, 11.0, 8.6) if variant == "A" else (16.0, 12.0, 8.2)
    P = 1.0
    wall = "Wall_Plaster" if variant == "A" else "Wood_Siding"
    top = P + H
    b.box("Concrete", (0, P / 2, 0), (W + 0.5, P, D + 0.5), bevel=0.08)
    b.box(wall, (0, P + H / 2, 0), (W, H, D))
    rise = _gable_roof(b, W, D, top, 40 if variant == "A" else 34, "Roof_Tile" if variant == "A" else "Roof_Tar",
                       missing_side=1 if ruin else None, rng=rng)
    for sx in (-1, 1):
        b.prism(wall, (0, top, sx * (D / 2 - 0.3)), W, rise, 0.6)
    fz = -D / 2
    if variant == "A":
        # Fachwerk: Pfosten, Riegel, Streben auf allen Seiten
        beam = "Wood_Dark"
        for z, side in ((fz, -1), (-fz, 1)):
            for x in (-W / 2 + 0.2, -W / 4, W / 4, W / 2 - 0.2):
                b.box(beam, (x, P + H / 2, z + side * 0.05), (0.4, H, 0.12))
            for y in (P + 0.2, P + H / 2, top - 0.2):
                b.box(beam, (0, y, z + side * 0.05), (W, 0.35, 0.12))
            for x0, sgn in ((-W / 2 + 0.2, 1), (W / 2 - 0.2, -1)):
                b.box(beam, (x0 + sgn * W / 8, P + H * 0.25, z + side * 0.05), (0.3, H * 0.62, 0.12),
                      rot=Matrix.Rotation(sgn * math.radians(-38), 4, "Z"))
            b.box(beam, (0, top + rise * 0.35, z + side * 0.05), (W * 0.62, 0.3, 0.12))
            b.box(beam, (0, top + rise * 0.45, z + side * 0.05), (0.3, rise * 0.9, 0.12))
        for sx in (-1, 1):
            for z in (-D / 2 + 0.2, 0, D / 2 - 0.2):
                b.box(beam, (sx * (W / 2 + 0.05), P + H / 2, z), (0.12, H, 0.4))
            for y in (P + 0.2, P + H / 2, top - 0.2):
                b.box(beam, (sx * (W / 2 + 0.05), y, 0), (0.12, 0.35, D))
        wins = [(-W / 4 - 2.0, 3.3), (W / 4 + 2.0, 3.3), (-W / 4 - 2.0, 7.4), (0, 7.4), (W / 4 + 2.0, 7.4)]
        door_x = 0
    else:
        # Holzverschalung: waagrechte Leisten
        y = P + 0.5
        while y < top - 0.2:
            for z, side in ((fz, -1), (-fz, 1)):
                b.box("Trim_Dark", (0, y, z + side * 0.04), (W, 0.07, 0.06))
            for sx in (-1, 1):
                b.box("Trim_Dark", (sx * (W / 2 + 0.04), y, 0), (0.06, 0.07, D))
            y += 0.75
        for sx in (-1, 1):
            for sz in (-1, 1):
                b.box("Trim_White", (sx * (W / 2 - 0.1), P + H / 2, sz * (D / 2 - 0.1)), (0.45, H, 0.45))
        wins = [(-4.6, 3.6), (4.6, 3.6), (-4.6, 7.4), (4.6, 7.4)]
        door_x = 0
        # Veranda mit Pultdach
        deck_d = 3.6
        b.box("Wood", (0, P - 0.15, fz - deck_d / 2), (W - 1.0, 0.3, deck_d))
        for x in (-W / 2 + 0.8, -2.0, 2.0, W / 2 - 0.8):
            if ruin and x > 0 and rng.random() < 0.6:
                b.box("Trim_White", (x + 0.5, P + 1.0, fz - deck_d + 1.2), (0.3, 3.2, 0.3), rot=Matrix.Rotation(math.radians(60), 4, "Z"))
                continue
            b.box("Trim_White", (x, P + 1.9, fz - deck_d + 0.3), (0.3, 3.8, 0.3))
        b.box("Trim_White", (0, P + 1.0, fz - deck_d + 0.3), (W - 1.0, 0.15, 0.12))
        roof_rot = Matrix.Rotation(math.radians(-14), 4, "X")
        b.box("Roof_Tar", (0, P + 4.2, fz - deck_d / 2 - 0.2), (W - 0.4, 0.22, deck_d + 1.0), rot=roof_rot)
        for x in (-1.2, 1.2):
            b.box("Wood", (x, P - 0.35 - 0.5, fz - deck_d - 0.5), (1.6, 0.25, 0.9))
    # Tuer mit Rahmen
    b.box("Trim_White", (door_x, P + 1.75, fz - 0.06), (2.6, 3.7, 0.12))
    if ruin:
        b.box("Trim_Dark", (door_x, P + 1.6, fz - 0.1), (2.0, 3.2, 0.06))
        b.box("Wood", (door_x + 1.3, P + 0.3, fz - 1.6), (2.0, 0.15, 3.2), rot=Matrix.Rotation(math.radians(8), 4, "Y"))
    else:
        b.box("Wood", (door_x, P + 1.6, fz - 0.12), (2.0, 3.2, 0.08))
        b.sphere("Chrome", (door_x + 0.7, P + 1.6, fz - 0.22), 0.09, seg=8, rings=6)
        b.box("Concrete", (door_x, P - 0.2, fz - 0.8), (3.0, 0.4, 1.4))
    # Fenster vorne, hinten und an den Seiten
    for x, y in wins:
        bro = ruin and rng.random() < 0.7
        b_ = ruin and not bro and rng.random() < 0.6
        _window(b, x, P + y - 1.0, fz, -1, broken=bro, boarded=b_, rng=rng)
        _window(b, x, P + y - 1.0, -fz, 1, broken=ruin and rng.random() < 0.5, shutters=False, rng=rng)
    for sx in (-1, 1):
        for z in (-2.5, 2.5):
            y = P + 3.0
            b.box("Trim_White", (sx * (W / 2 + 0.06), y, z), (0.14, 2.8, 2.6))
            b.box("Trim_Dark" if ruin else "Glass", (sx * (W / 2 + 0.12), y, z), (0.06, 2.3, 2.1))
    # Kamin
    cx = W / 4
    ch_y = top + rise * (1 - cx / (W / 2))
    b.box("Rock" if variant == "A" else "Concrete", (cx, ch_y + 0.6, 1.5), (1.4, 3.2, 1.4))
    b.box("Concrete", (cx, ch_y + 2.3, 1.5), (1.8, 0.25, 1.8))
    # Fallrohr
    b.cyl("Metal_Old", (W / 2 + 0.3, P + H / 2, fz + 0.3), 0.15, H + 0.5, axis="y", seg=8)
    if ruin:
        for _ in range(7):
            b.box("Car_Burnt", (rng.uniform(-W / 2 + 1, W / 2 - 1), rng.uniform(P + 2, top), fz - 0.09),
                  (rng.uniform(1.0, 3.0), rng.uniform(1.0, 2.5), 0.04))
        for _ in range(10):
            b.ico("Rock", (rng.uniform(-W / 2, W / 2), 0.5, rng.uniform(fz - 4, fz - 1)), rng.uniform(0.3, 0.8),
                  subdiv=1, jitter=0.25, rng=rng)
        for _ in range(4):
            b.box("Wood_Dark", (rng.uniform(2, W / 2 + 2), 0.3, rng.uniform(-D / 2, D / 2)), (rng.uniform(3, 6), 0.3, 0.3),
                  rot=Matrix.Rotation(rng.uniform(0, 3.1), 4, "Y"))
    else:
        for sx in (-1, 1):
            b.ico("Leaves_Bush", (door_x + sx * 2.6, 0.9, fz - 0.9), 0.9, scale=(1.2, 0.9, 0.9), subdiv=2, jitter=0.15, rng=rng)


def church(b):
    """Dorfkirche: Schiff 20 x 32, Turm mit Spitzhelm an der Strassenseite (+z)."""
    W, D, H = 20.0, 32.0, 13.0
    b.box("Concrete", (0, 0.5, 0), (W + 1, 1.0, D + 1), bevel=0.1)
    b.box("Rock", (0, 1.0 + H / 2, 0), (W, H, D), bevel=0.2)
    pitch = math.radians(45)
    half = W / 2 + 0.8
    run = half / math.cos(pitch)
    for sx in (-1, 1):
        b.box("Roof_Tar", (sx * half / 2, 1 + H + half / 2, 0), (run, 0.4, D + 1.2), rot=Matrix.Rotation(-sx * pitch, 4, "Z"))
    for i in range(8):
        w = W * (1 - (i + 0.5) / 8)
        b.box("Rock", (0, 1 + H + half * (i + 0.5) / 8, -D / 2 + 0.4), (w, half / 8, 0.8))
    for z in (-10, -3.5, 3, 9.5):
        for sx in (-1, 1):
            b.box("Glass", (sx * (W / 2 + 0.02), 7.5, z), (0.1, 6.0, 2.2))
            b.box("Wood_Dark", (sx * (W / 2 + 0.06), 10.6, z), (0.12, 0.4, 2.6))
    # Turm
    T = 9.0
    tz = D / 2 + T / 2 - 1
    b.box("Rock", (0, 1 + 15, tz), (T, 30, T), bevel=0.15)
    b.box("Concrete", (0, 31.2, tz), (T + 0.8, 0.8, T + 0.8))
    b.cyl("Roof_Tar", (0, 31.6 + 6.5, tz), T * 0.68, 13, axis="y", seg=4, radius2=0.05)
    b.cyl("Metal_Old", (0, 46, tz), 0.12, 3.0, axis="y", seg=6)
    b.box("Metal_Old", (0, 46.6, tz), (1.6, 0.18, 0.18))
    for sx in (-1, 1):
        b.box("Trim_Dark", (sx * (T / 2 + 0.02), 26, tz), (0.1, 3.2, 1.6))
    b.box("Trim_Dark", (0, 26, tz + T / 2 + 0.02), (1.6, 3.2, 0.1))
    b.box("Plate", (0, 22, tz + T / 2 + 0.05), (2.4, 2.4, 0.08))
    b.box("Wood_Dark", (0, 3.0, tz + T / 2 + 0.05), (2.6, 4.2, 0.15))


def _crate(b, x, y, z, sx, sy, sz, rot=Matrix()):
    """Holzkiste mit Latten, Eckleisten und Metallband (Muster aus Rahmen + Brettern)."""
    b.box("Wood", (x, y, z), (sx, sy, sz), rot=rot)
    for dx in (-1, 1):
        for dz in (-1, 1):
            b.box("Wood_Dark", (x + dx * (sx / 2 - 0.05), y, z + dz * (sz / 2 - 0.05)), (0.1, sy + 0.04, 0.1), rot=rot)
    for k in (-1, 0, 1):
        b.box("Wood_Dark", (x, y + k * sy * 0.3, z - sz / 2 - 0.01), (sx - 0.1, 0.07, 0.04), rot=rot)
        b.box("Wood_Dark", (x + sx / 2 + 0.01, y + k * sy * 0.3, z), (0.04, 0.07, sz - 0.1), rot=rot)
    b.box("Metal_Old", (x, y + sy / 2 + 0.01, z), (sx * 0.12, 0.03, sz + 0.02), rot=rot)


def _barrel(b, x, y, z, mat="Barrel_Red", r=0.42, h=1.1):
    b.cyl(mat, (x, y + h / 2, z), r, h, axis="y", seg=12, radius2=r * 0.92)
    for k in (0.2, 0.8):
        b.cyl("Metal_Old", (x, y + h * k, z), r * 1.02, 0.07, axis="y", seg=12)
    b.cyl("Metal_Old", (x, y + h + 0.02, z), r * 0.85, 0.05, axis="y", seg=12)


def _sack(b, x, y, z, rot=0.0):
    b.sphere("Fabric_Blanket", (x, y + 0.3, z), 0.45, scale=(1.0, 0.72, 1.35), seg=10, rings=6)
    b.sphere("Fabric_Blanket", (x, y + 0.6, z + 0.5), 0.14, seg=6, rings=4)
    b.cyl("Cable", (x, y + 0.55, z + 0.4), 0.16, 0.06, axis="z", seg=6)


def _boat_cargo(b):
    """Fracht: Kisten, Faesser, Saecke, Netz, Plane, Laterne, Tauspule, Angelruten, Fische."""
    # Bug: Kistenstapel mit Plane und Spanngurt
    _crate(b, -0.5, 0.78, -3.4, 1.2, 0.9, 1.0)
    _crate(b, 0.7, 0.78, -3.2, 1.0, 0.9, 0.9, rot=Matrix.Rotation(math.radians(8), 4, "Y"))
    _crate(b, 0.0, 1.62, -3.3, 1.0, 0.8, 0.9, rot=Matrix.Rotation(math.radians(-6), 4, "Y"))
    b.box("Tent_Fabric", (0.1, 2.1, -3.2), (1.8, 0.06, 1.7), rot=Matrix.Rotation(math.radians(6), 4, "Z"))
    b.box("Tent_Fabric", (0.9, 1.7, -3.1), (0.06, 0.9, 1.5), rot=Matrix.Rotation(math.radians(-10), 4, "Z"))
    for z in (-3.7, -2.8):
        b.tube("Cable", [(-0.9, 1.9, z), (0.1, 2.15, z), (1.0, 1.7, z), (1.0, 0.7, z)], 0.04, seg=5)
    # Mitte: Faesser (rot und blau) und Saecke
    _barrel(b, -0.7, 0.4, -0.6)
    _barrel(b, 0.6, 0.4, -0.9, "Sign_Blue")
    _barrel(b, -0.1, 0.4, -0.1, "Barrel_Red", 0.38, 1.0)
    _sack(b, 0.7, 0.4, 0.9)
    _sack(b, -0.6, 0.4, 1.0)
    _sack(b, 0.05, 0.85, 0.95)
    # Netz (Maschenmuster) ueber der hinteren Ducht, Schwimmer
    for i in range(7):
        b.box("Cable", (-0.9 + i * 0.3, 1.12, 2.4), (0.03, 0.03, 1.3), rot=Matrix.Rotation(math.radians(8), 4, "Y"))
    for j in range(5):
        b.box("Cable", (0.0, 1.13, 1.85 + j * 0.28), (1.9, 0.03, 0.03))
    for i in (-1, 0, 1):
        b.sphere("Paint_Yellow", (i * 0.7, 1.15, 3.2), 0.13, seg=6, rings=4)
    b.tube("Cable", [(-1.0, 1.1, 3.1), (0, 1.15, 3.2), (1.0, 1.1, 3.1)], 0.03, seg=4)
    # Heck: Laterne, Tauspule, Fischkiste mit Fischen
    b.cyl("Metal_Old", (-0.9, 1.25, 4.1), 0.14, 0.5, axis="y", seg=8)
    b.box("Lamp_Glass", (-0.9, 1.3, 4.1), (0.2, 0.3, 0.2))
    b.torus("Metal_Old", (-0.9, 1.6, 4.1), 0.1, 0.02, axis="y", seg=10, ring=4)
    b.torus("Cable", (0.7, 0.85, 3.9), 0.35, 0.1, axis="y", seg=14, ring=5)
    b.torus("Cable", (0.7, 1.0, 3.9), 0.3, 0.1, axis="y", seg=14, ring=5)
    _crate(b, -0.2, 0.7, 4.3, 0.9, 0.5, 0.8)
    for i in range(3):
        b.sphere("Steel_Grey", (-0.45 + i * 0.25, 0.98, 4.3), 0.1, scale=(0.7, 0.6, 2.0), seg=6, rings=4)
    # Angelruten quer ueber dem Bug
    b.tube("Wood_Cut", [(-1.4, 1.3, -1.5), (0.5, 1.5, -2.5), (1.4, 1.9, -4.2)], 0.03, seg=4)
    b.tube("Wood_Cut", [(-1.3, 1.3, -1.2), (0.3, 1.45, -2.2), (1.3, 1.75, -4.0)], 0.03, seg=4)


def boat(b):
    """Altes Ruderboot 3,6 x 10, Unterkante y = 0, Bug -z. Planken, Spanten, Dollen, Ruder, Wasserlache."""
    prof = [(-5.0, 0.2), (-4.2, 1.0), (-2.0, 1.6), (2.0, 1.7), (4.6, 1.5), (5.0, 1.3)]
    for side in (-1, 1):
        pts = [(side * w, 0.9, z) for z, w in prof]
        b.tube("Wood", pts, 0.18)
    # Klinkerplanken aussen: duenne Gaenge von der Bordkante bis zum Boden
    for side in (-1, 1):
        for k, (dy, dw) in enumerate(((0.75, 1.0), (0.58, 0.92), (0.42, 0.82), (0.28, 0.7))):
            b.tube("Wood" if k % 2 == 0 else "Wood_Dark",
                   [(side * (w * dw + 0.12), dy, z * (1.0 if k < 2 else 0.92)) for z, w in prof], 0.075, seg=5)
    for z in (-4.4, -3.2, -2.0, -0.8, 0.4, 1.6, 2.8, 4.0):                     # Bodenbretter
        b.box("Wood_Dark", (0, 0.32, z), (2.4, 0.06, 0.95))
    b.box("Wood_Dark", (0, 0.22, 0.3), (0.3, 0.3, 9.4), bevel=0.05)              # Kiel
    for z in (-3.0, -0.6, 1.8, 3.8):                                            # Spanten
        for side in (-1, 1):
            b.box("Wood_Dark", (side * 1.15, 0.7, z), (0.14, 0.7, 0.18), rot=Matrix.Rotation(side * math.radians(-35), 4, "Z"))
    for z in (-1.6, 1.2, 3.6):
        b.box("Wood", (0, 1.0, z), (3.2, 0.15, 0.9))                            # Duchten
    for side in (-1, 1):
        b.box("Wood", (side * 1.45, 0.75, 0.3), (0.2, 0.9, 8.0), rot=Matrix.Rotation(side * math.radians(-18), 4, "Z"))
    # Dollen und Ruder, Ruderblatt mit Schaftband
    for z in (0.2, 1.6):
        b.cyl("Metal_Old", (1.6, 1.45, z), 0.07, 0.35, axis="y", seg=6)
    b.cyl("Wood_Cut", (1.0, 1.3, 0.5), 0.08, 6.0, axis="z", seg=6)
    b.box("Wood_Cut", (1.0, 1.3, 3.6), (0.1, 0.5, 1.4))
    b.box("Rust", (1.0, 1.3, 1.0), (0.2, 0.2, 0.15))
    # Bug-Ring mit Tau, Heckspiegel, Wasserlache und Moos
    b.torus("Metal_Old", (0, 0.9, -5.05), 0.22, 0.05, axis="z", seg=12, ring=6)
    b.tube("Cable", [(0, 0.9, -5.2), (0.4, 0.5, -6.0), (1.0, 0.1, -6.8), (0.2, 0.05, -7.4)], 0.07, seg=5)
    b.box("Wood", (0, 0.85, 4.85), (2.6, 0.7, 0.15), rot=Matrix.Rotation(math.radians(-8), 4, "X"))
    b.box("Moss", (0, 0.52, -1.0), (2.0, 0.04, 2.6))
    b.box("Moss", (0.2, 0.53, 3.0), (1.4, 0.04, 1.6))
    _boat_cargo(b)


def _lamp(b, x, z, top, rng, mat="Metal_Old"):
    """Strassenlampe mit Arm, Glas und Sockel."""
    b.box(mat, (x, top + 0.5, z), (0.7, 1.0, 0.7), bevel=0.05)
    b.cyl(mat, (x, top + 3.2, z), 0.14, 5.4, axis="y", seg=8)
    b.box(mat, (x * 0.93, top + 5.9, z), (abs(x) * 0.14 + 0.2, 0.16, 0.16))
    b.box("Lamp_Glass", (x * 0.86, top + 5.7, z), (0.5, 0.2, 0.5), bevel=0.04)
    b.box(mat, (x * 0.86, top + 5.88, z), (0.62, 0.1, 0.62))


def _blocks(b, rng, mats, x0, x1, y0, y1, z, face, nx, ny, jit=0.04, inset=0.0):
    """Mauerwerk-Front: Raster aus einzelnen Bloecken in wechselnden Farbtoenen.
    face = +1/-1: Richtung (z), Bloecke versetzt je Reihe."""
    w, h = (x1 - x0) / nx, (y1 - y0) / ny
    for j in range(ny):
        off = (w * 0.5) if j % 2 else 0
        for i in range(-1, nx):
            cx = x0 + off + (i + 0.5) * w
            if cx - w / 2 < x0 - 0.001:
                cx, ww = x0 + (cx + w / 2 - x0) / 2, cx + w / 2 - x0
            elif cx + w / 2 > x1 + 0.001:
                ww = x1 - (cx - w / 2)
                cx = x1 - ww / 2
            else:
                ww = w
            if ww < 0.2:
                continue
            m = rng.choice(mats)
            hh = h * rng.uniform(0.9, 1.0)
            b.box(m, (cx, y0 + (j + 0.5) * h, z + face * (inset + rng.uniform(0, jit))), (ww - 0.07, hh - 0.06, 0.28), bevel=0.04, seg=1)


def _bolts(b, mat, pts, r=0.07):
    for p in pts:
        b.cyl(mat, p, r, 0.06, axis="z", seg=6)


def bridge(b):
    """Betonbruecke, verwittert: Schalungsfugen, Bewehrung, Fahrbahnmarkierung, Graffiti, Moos.
    Unterseite y = 0, Fahrbahn oben y = 3.0, Breite 40 (x), Laenge 38 (z)."""
    rng = random.Random(11)
    L, W, TOP = 38.0, 40.0, 3.0
    b.box("Concrete", (0, TOP - 0.6, 0), (W, 1.2, L), bevel=0.15)
    for s in (-1, 1):
        b.box("Concrete", (s * (W / 2 - 2.6), TOP + 0.2, 0), (5.2, 0.4, L), bevel=0.06)
        b.box("Rock", (s * (W / 2 - 5.15), TOP + 0.22, 0), (0.3, 0.46, L), bevel=0.05)
        b.box("Paint_Yellow", (s * (W / 2 - 5.0), TOP + 0.46, 0), (0.12, 0.02, L - 1.0))
    for x in (-15, -7.5, 0, 7.5, 15):
        b.box("Steel_Grey", (x, TOP - 1.7, 0), (0.7, 1.0, L - 1.0))
        for k in range(8):
            b.cyl("Rust", (x + 0.36, TOP - 1.7, -L / 2 + 3 + k * 4.5), 0.07, 0.05, axis="x", seg=6)
    for z in (-15, -7.5, 0, 7.5, 15):
        b.box("Steel_Grey", (0, TOP - 1.45, z), (W - 4, 0.5, 0.4))
    for x in (-12, 0, 12):
        b.cyl("Concrete", (x, 0.8, 0), 0.9, 1.7, axis="y", seg=14)
        b.box("Moss", (x, 0.25, 0), (1.95, 0.4, 1.95), bevel=0.2)
        for k in range(5):
            b.box("Rust", (x + rng.uniform(-0.6, 0.6), rng.uniform(0.6, 1.5), 0.92), (0.05, rng.uniform(0.3, 0.7), 0.04))
    b.box("Concrete", (0, 1.85, 0), (W - 6, 0.6, 2.0), bevel=0.1)
    for s in (-1, 1):
        b.box("Concrete", (0, 1.4, s * (L / 2 - 2.0)), (W, 2.8, 4.0), bevel=0.1)
        # Schalungsfugen auf der Stirnseite, Wasserflecken, Lichen
        for k in range(1, 8):
            b.box("Stone_2", (-W / 2 + k * W / 8, 1.4, s * (L / 2 + 0.02)), (0.05, 2.7, 0.03))
        for _ in range(9):
            b.box(rng.choice(("Moss", "Lichen")), (rng.uniform(-W / 2 + 1, W / 2 - 1), rng.uniform(0.1, 1.2), s * (L / 2 + 0.03)), (rng.uniform(0.8, 2.5), rng.uniform(0.2, 0.6), 0.03))
    # Fahrbahn: abgenutzte Spur, Mittelstreifen, Fugen, Flicken
    b.box("Asphalt_Worn", (0, TOP + 0.02, 0), (W - 11.0, 0.04, L - 0.2))
    for z in range(-17, 18, 4):
        b.box("Paint_White", (0, TOP + 0.05, z), (0.3, 0.02, 2.2))
    for z in (-L / 2 + 4.0, L / 2 - 4.0):
        b.box("Stone_2", (0, TOP + 0.045, z), (W - 11.0, 0.02, 0.14))
    for _ in range(8):
        b.box("Roof_Tar", (rng.uniform(-9, 9), TOP + 0.05, rng.uniform(-L / 2 + 3, L / 2 - 3)), (rng.uniform(0.6, 1.8), 0.015, rng.uniform(0.8, 2.4)))
    # Bruestung, Gelaender, Lampen
    for s in (-1, 1):
        x = s * (W / 2 - 0.4)
        b.box("Concrete", (x, TOP + 0.9, 0), (0.8, 1.4, L), bevel=0.12)
        for i in range(10):
            z = -L / 2 + 1.5 + i * (L - 3) / 9
            b.cyl("Steel_Green", (x, TOP + 2.2, z), 0.09, 1.2, axis="y", seg=8)
            b.box("Concrete", (x, TOP + 1.7, z), (0.9, 0.25, 0.5), bevel=0.04)
        b.cyl("Steel_Green", (x, TOP + 2.8, 0), 0.11, L - 2.6, axis="z", seg=8)
        b.cyl("Steel_Green", (x, TOP + 2.25, 0), 0.07, L - 2.6, axis="z", seg=8)
        for _ in range(8):
            z = rng.uniform(-L / 2 + 2, L / 2 - 2)
            b.box("Moss", (x + s * 0.42, TOP + rng.uniform(0.3, 0.9), z), (0.04, rng.uniform(0.3, 0.8), rng.uniform(0.8, 2.5)))
            b.box("Rust", (x + s * 0.42, TOP - 0.7, z), (0.04, rng.uniform(0.5, 1.0), rng.uniform(0.15, 0.4)))
        for z in (-L / 2 + 5, L / 2 - 5):
            _lamp(b, x, z, TOP + 1.6, rng)
    b.box("Graffiti_Red", (W / 2 - 0.4 + 0.42, TOP + 0.9, -3), (0.03, 0.5, 2.6))
    b.box("Graffiti_Blue", (W / 2 - 0.4 + 0.42, TOP + 0.9, 1.5), (0.03, 0.8, 1.2))
    b.box("Plate", (W / 2 - 0.4 + 0.42, TOP + 1.0, L / 2 - 4), (0.04, 0.5, 1.2))


def bridge_stone(b):
    """Natursteinbogen: einzelne Bloecke in vier Farbtoenen, Schlussstein, Moos, Flechten, Lampen.
    Unterseite y = 0, Fahrbahn oben y = 3.0, Breite 40, Laenge 38."""
    rng = random.Random(21)
    L, W, TOP = 38.0, 40.0, 3.0
    mats = ["Stone_1", "Stone_2", "Stone_3", "Stone_4"]
    b.box("Stone_2", (0, TOP - 0.5, 0), (W, 1.0, L), bevel=0.1)
    R = 43.8
    for i in range(18):
        a0, a1 = 71.4 + i * 37.2 / 18, 71.4 + (i + 1) * 37.2 / 18
        b.arc(rng.choice(mats), (0, 2.3 - R, 0), R - 1.4, R, -W / 2, W / 2, a0 + 0.1, a1 - 0.1, seg=2)
    b.box("Stone_3", (0, 2.35, 0), (W, 1.6, 1.0), bevel=0.06)
    for s in (-1, 1):
        b.box("Mortar", (0, 1.4, s * (L / 2 - 2.6)), (W, 2.8, 5.2))
        _blocks(b, rng, mats, -W / 2, W / 2, 0.0, 2.8, s * (L / 2 - 0.1), s, 12, 5, inset=0.0)
        _blocks(b, rng, mats, -W / 2, W / 2, 2.8, TOP, s * (L / 2 - 0.1), s, 14, 1)
        for _ in range(12):
            b.box(rng.choice(("Moss", "Lichen")), (rng.uniform(-W / 2 + 1, W / 2 - 1), rng.uniform(0.1, 2.0), s * (L / 2 + 0.32)), (rng.uniform(0.6, 2.2), rng.uniform(0.2, 0.7), 0.03))
    for s in (-1, 1):
        x = s * (W / 2 - 0.5)
        b.box("Stone_2", (s * (W / 2 - 3.2), TOP + 0.2, 0), (6.0, 0.4, L), bevel=0.06)
        for i in range(24):
            z = -L / 2 + (i + 0.5) * L / 24
            b.box(rng.choice(mats), (s * (W / 2 - 5.9) , TOP + 0.22, z), (0.5, 0.45, L / 24 - 0.08), bevel=0.03, seg=1)
        # Bruestung aus Bloecken mit Abdeckplatten
        b.box("Mortar", (x, TOP + 0.9, 0), (0.8, 1.6, L - 0.2))
        for r_ in range(3):
            for i in range(11):
                z = -L / 2 + 1.5 + (i + 0.5 * (r_ % 2)) * (L - 3) / 11
                b.box(rng.choice(mats), (x, TOP + 0.25 + r_ * 0.5, z), (1.0, 0.46, (L - 3) / 11 - 0.07), bevel=0.04, seg=1)
        for i in range(12):
            z = -L / 2 + 1 + (i + 0.5) * (L - 2) / 12
            b.box("Stone_3", (x, TOP + 1.82, z), (1.2, 0.22, (L - 2) / 12 - 0.04), bevel=0.04, seg=1)
        for _ in range(8):
            z = rng.uniform(-L / 2 + 2, L / 2 - 2)
            b.box("Moss", (x + s * 0.52, TOP + rng.uniform(0.2, 1.2), z), (0.05, rng.uniform(0.3, 0.9), rng.uniform(1, 3)))
        for z in (-L / 2 + 3, L / 2 - 3):
            for dz in (-0.4, 0.4):
                b.box("Stone_1", (x, TOP + 2.3, z + dz), (1.0, 0.6, 0.9), bevel=0.05)
            _lamp(b, x, z, TOP + 1.93, rng)
    b.box("Plate", (W / 2 - 0.4 + 0.52, TOP + 1.0, 0), (0.04, 0.5, 1.4))
    b.box("Asphalt_Worn", (0, TOP + 0.02, 0), (W - 12.0, 0.04, L - 0.2))
    for z in range(-17, 18, 4):
        b.box("Paint_White", (0, TOP + 0.05, z), (0.3, 0.02, 2.2))


def bridge_brick(b):
    """Backsteinbruecke mit Rundbogen (rote Toene), Eisen-Zuganker, Lampen.
    Unterseite y = 0, Fahrbahn oben y = 3.0, Breite 40, Laenge 38."""
    rng = random.Random(41)
    L, W, TOP = 38.0, 40.0, 3.0
    mats = ["Brick_1", "Brick_2", "Brick_3", "Brick_4"]
    b.box("Mortar", (0, TOP - 0.5, 0), (W, 1.0, L))
    R = 43.8
    for i in range(24):
        a0, a1 = 71.4 + i * 37.2 / 24, 71.4 + (i + 1) * 37.2 / 24
        b.arc(rng.choice(mats), (0, 2.3 - R, 0), R - 1.3, R, -W / 2, W / 2, a0 + 0.08, a1 - 0.08, seg=2)
    for s in (-1, 1):
        b.box("Mortar", (0, 1.4, s * (L / 2 - 2.6)), (W, 2.8, 5.2))
        _blocks(b, rng, mats, -W / 2, W / 2, 0.0, 3.0, s * (L / 2 - 0.1), s, 22, 14, jit=0.03)
        for k in range(5):
            x = -16 + k * 8
            b.box("Steel_Grey", (x, 2.2, s * (L / 2 + 0.28)), (0.9, 0.18, 0.1))
            b.cyl("Steel_Grey", (x, 2.2, s * (L / 2 + 0.36)), 0.3, 0.08, axis="z", seg=10)
    for s in (-1, 1):
        x = s * (W / 2 - 0.5)
        b.box("Stone_2", (s * (W / 2 - 3.2), TOP + 0.2, 0), (6.0, 0.4, L), bevel=0.06)
        b.box("Mortar", (x, TOP + 0.9, 0), (0.9, 1.6, L - 0.2))
        for r_ in range(8):
            for i in range(30):
                z = -L / 2 + 0.6 + (i + 0.5 * (r_ % 2)) * (L - 1.2) / 30
                b.box(rng.choice(mats), (x + s * 0.46, TOP + 0.15 + r_ * 0.2, z), (0.06, 0.18, (L - 1.2) / 30 - 0.05), seg=1)
        b.box("Stone_1", (x, TOP + 1.78, 0), (1.15, 0.2, L), bevel=0.05)
        for z in (-L / 2 + 3, 0, L / 2 - 3):
            _lamp(b, x, z, TOP + 1.88, rng, mat="Steel_Green")
        for _ in range(6):
            b.box("Lichen", (x + s * 0.5, TOP + rng.uniform(0.2, 1.3), rng.uniform(-L / 2 + 2, L / 2 - 2)), (0.05, rng.uniform(0.2, 0.6), rng.uniform(0.6, 1.8)))
    b.box("Asphalt_Worn", (0, TOP + 0.02, 0), (W - 12.0, 0.04, L - 0.2))
    for z in range(-17, 18, 4):
        b.box("Paint_White", (0, TOP + 0.05, z), (0.3, 0.02, 2.2))


def bridge_wood(b):
    """Holzbruecke: Bohlen in fuenf Farbtoenen, Stuetzpfaehle mit Streben, Seilgelaender, Laternen.
    Unterseite y = 0, Fahrbahn oben y = 3.0, Breite 40, Laenge 38."""
    rng = random.Random(31)
    L, W, TOP = 38.0, 40.0, 3.0
    pm = ["Plank_%d" % i for i in range(1, 6)]
    n = 44
    for i in range(n):
        z = -L / 2 + (i + 0.5) * L / n
        d = L / n - 0.05
        # jede Bohle aus 2-3 Stuecken in eigenem Ton, leicht versetzt
        cuts = sorted(rng.sample(range(-17, 18, 3), 2))
        xs = [-W / 2] + [c_ for c_ in cuts] + [W / 2]
        for k in range(len(xs) - 1):
            w = xs[k + 1] - xs[k] - 0.05
            b.box(rng.choice(pm), ((xs[k] + xs[k + 1]) / 2, TOP - 0.2 + rng.uniform(-0.01, 0.015), z), (w, 0.4, d), bevel=0.03, seg=1)
        if rng.random() < 0.25:
            b.cyl("Steel_Grey", (rng.uniform(-18, 18), TOP + 0.01, z), 0.05, 0.03, axis="y", seg=6)
    for x in (-16, -8, 0, 8, 16):
        b.box("Plank_4", (x, TOP - 1.0, 0), (0.8, 1.2, L), bevel=0.06)
    for z in (-14, -5, 5, 14):
        b.box("Plank_4", (0, TOP - 1.9, z), (W - 2, 0.7, 0.9), bevel=0.05)
        for x in (-17, -8.5, 0, 8.5, 17):
            b.cyl("Plank_2", (x, (TOP - 1.9) / 2, z), 0.45, TOP - 1.9, axis="y", seg=10)
            b.box("Moss", (x, 0.2, z), (1.1, 0.3, 1.1), bevel=0.1)
    # Diagonalstreben
    for z in (-14, 14):
        for x in (-12.75, -4.25, 4.25, 12.75):
            b.box("Plank_4", (x, TOP - 1.9, z + (0.9 if z < 0 else -0.9)), (0.25, 0.25, 2.4), rot=_rot_x(0.5 if z < 0 else -0.5))
    for s in (-1, 1):
        b.box("Plank_4", (0, 1.4, s * (L / 2 - 1.2)), (W, 2.8, 2.4), bevel=0.08)
    for s in (-1, 1):
        x = s * (W / 2 - 0.5)
        for i in range(10):
            z = -L / 2 + 1.0 + i * (L - 2.0) / 9
            b.box(rng.choice(pm), (x, TOP + 1.05, z), (0.4, 2.1, 0.4), bevel=0.05, seg=1)
            b.box("Plank_4", (x, TOP + 2.15, z), (0.5, 0.12, 0.5))
        b.box("Plank_3", (x, TOP + 2.0, 0), (0.5, 0.3, L - 1.0), bevel=0.05)
        # Seilgelaender: durchhaengende Seile zwischen den Pfosten
        for i in range(9):
            z0 = -L / 2 + 1.0 + i * (L - 2.0) / 9
            dz = (L - 2.0) / 9
            for lvl in (0.9, 1.45):
                b.tube("Rope", [(x, TOP + lvl, z0), (x, TOP + lvl - 0.09, z0 + dz / 2), (x, TOP + lvl, z0 + dz)], 0.04, seg=5)
        for _ in range(6):
            z = rng.uniform(-L / 2 + 2, L / 2 - 2)
            b.box("Moss", (x + s * 0.22, TOP + rng.uniform(0.2, 1.5), z), (0.04, rng.uniform(0.3, 0.7), rng.uniform(0.6, 1.6)))
        for z in (-L / 2 + 2.5, L / 2 - 2.5):
            b.cyl("Plank_4", (x, TOP + 3.0, z), 0.12, 2.0, axis="y", seg=8)
            b.box("Steel_Grey", (x, TOP + 4.1, z), (0.5, 0.08, 0.5))
            b.box("Lamp_Glass", (x, TOP + 3.85, z), (0.36, 0.4, 0.36), bevel=0.04)
            b.box("Steel_Grey", (x, TOP + 4.2, z), (0.42, 0.12, 0.42))


def bridge_truss(b):
    """Stahlfachwerkbruecke, gestrichen (gruen/blau/rot), genietet, Gehwege aus Gitterrost.
    Unterseite y = 0, Fahrbahn oben y = 3.0, Breite 40, Laenge 38."""
    rng = random.Random(51)
    L, W, TOP = 38.0, 40.0, 3.0
    paint = rng.choice(["Steel_Green", "Steel_Blue", "Steel_Red"])
    b.box("Concrete", (0, TOP - 0.45, 0), (W, 0.9, L), bevel=0.1)
    b.box("Asphalt_Worn", (0, TOP + 0.02, 0), (W - 12.0, 0.04, L - 0.2))
    for z in range(-17, 18, 4):
        b.box("Paint_White", (0, TOP + 0.05, z), (0.3, 0.02, 2.2))
    for x in (-15, -7.5, 0, 7.5, 15):
        b.box("Steel_Grey", (x, TOP - 1.4, 0), (0.6, 1.0, L - 1.0))
    for s in (-1, 1):
        b.box("Concrete", (0, 1.4, s * (L / 2 - 2.0)), (W, 2.8, 4.0), bevel=0.1)
        for k in range(8):
            b.box("Moss", (rng.uniform(-18, 18), rng.uniform(0.1, 1.2), s * (L / 2 + 0.03)), (rng.uniform(0.8, 2.2), rng.uniform(0.2, 0.5), 0.03))
    for x in (-12, 12):
        b.cyl("Concrete", (x, 0.8, 0), 0.9, 1.7, axis="y", seg=14)
    # Randwege: Gitterrost
    for s in (-1, 1):
        b.box("Steel_Grey", (s * (W / 2 - 2.6), TOP + 0.12, 0), (5.0, 0.2, L), bevel=0.03)
        for k in range(30):
            b.box("Steel_Grey", (s * (W / 2 - 2.6), TOP + 0.24, -L / 2 + 0.7 + k * 1.2), (5.0, 0.04, 0.08))
    # Fachwerktraeger: Ober-/Untergurt, Pfosten, Diagonalen, Knotenbleche mit Nieten
    H = 7.0
    n = 8
    for s in (-1, 1):
        x = s * (W / 2 - 0.4)
        b.box(paint, (x, TOP + H, 0), (0.5, 0.5, L), bevel=0.05)
        b.box(paint, (x, TOP + 0.5, 0), (0.5, 0.5, L), bevel=0.05)
        for i in range(n + 1):
            z = -L / 2 + i * L / n
            b.box(paint, (x, TOP + H / 2 + 0.25, z), (0.4, H - 0.5, 0.4), bevel=0.04)
            b.box(paint, (x - s * 0.02, TOP + 0.5, z), (0.1, 0.9, 0.9))
            b.box(paint, (x - s * 0.02, TOP + H, z), (0.1, 0.9, 0.9))
            for dy in (0.1, 0.9):
                b.cyl("Rust", (x + s * 0.06, TOP + 0.1 + dy, z), 0.06, 0.05, axis="x", seg=6)
        for i in range(n):
            z = -L / 2 + (i + 0.5) * L / n
            ang = math.atan2(L / n, H - 0.5) * (1 if i % 2 else -1)
            b.box(paint, (x, TOP + H / 2 + 0.25, z), (0.3, 0.3, math.hypot(L / n, H - 0.5)), rot=_rot_x(ang if False else math.atan2(H - 0.5, L / n) * (1 if i % 2 else -1)))
        b.box("Plate", (x + s * 0.28, TOP + 1.2, L / 2 - 1.5), (0.04, 0.4, 0.9))
    # Querverbindungen oben
    for i in (1, 3, 5, 7):
        z = -L / 2 + i * L / n
        b.box(paint, (0, TOP + H, z), (W - 0.8, 0.3, 0.3))
    # Rost und Farbabplatzer
    for _ in range(14):
        s = rng.choice((-1, 1))
        b.box("Rust", (s * (W / 2 - 0.4) + s * 0.27, TOP + rng.uniform(0.5, H), rng.uniform(-L / 2 + 1, L / 2 - 1)), (0.03, rng.uniform(0.2, 0.7), rng.uniform(0.2, 0.9)))
    b.box("Paint_Yellow", (0, TOP + 0.06, L / 2 - 0.3), (W - 12.0, 0.02, 0.2))


def _rot_x(a):
    return Matrix.Rotation(a, 4, "X")


def barn(b):
    """Rote Scheune: Bretter-Leisten-Wand, Steinsockel, Doppeltor mit Kreuzstreben, Heuluke mit Balken,
    Dachreiter mit Wetterfahne, Wellblech mit Rippen, Seitenfenster, Anbau. Front -z, Boden y = 0."""
    rng = random.Random(61)
    Wd, D, H = 14.0, 22.0, 7.0
    b.box("Rock", (0, 0.3, 0), (Wd + 0.5, 0.6, D + 0.5), bevel=0.1)                       # Steinsockel
    for i in range(-6, 7):
        b.ico("Rock", (i * Wd / 12.5, 0.55, -D / 2 - 0.3), 0.42, subdiv=1, jitter=0.1, rng=rng)
    b.box("Barn_Red", (0, H / 2 + 0.3, 0), (Wd, H - 0.4, D), bevel=0.08)
    for i in range(-14, 15):                                                              # Leisten Front/Rueck
        for z in (-D / 2 - 0.04, D / 2 + 0.04):
            b.box("Barn_RedDark", (i * Wd / 28, H / 2 + 0.3, z), (0.07, H - 0.4, 0.06), seg=1)
    for k in range(-5, 6):                                                                # Leisten Seiten
        for sx in (-1, 1):
            b.box("Barn_RedDark", (sx * (Wd / 2 + 0.04), H / 2 + 0.3, k * 1.9), (0.06, H - 0.4, 0.07), seg=1)
    for y in (2.2, 4.4):                                                                  # Querriegel
        b.box("Wood_Dark", (0, y, -D / 2 - 0.1), (Wd, 0.2, 0.08))
        for sx in (-1, 1):
            b.box("Wood_Dark", (sx * (Wd / 2 + 0.08), y, 0), (0.08, 0.2, D))
    for sx in (-1, 1):
        for sz in (-1, 1):
            b.box("Trim_White", (sx * (Wd / 2 - 0.05), H / 2 + 0.3, sz * (D / 2 - 0.05)), (0.35, H - 0.4, 0.35))
    # Tor: Rahmen, zwei Fluegel mit Kreuzstreben und Griffen, Laufschiene
    b.box("Trim_White", (0, 3.1, -D / 2 - 0.08), (5.4, 6.0, 0.16))
    for s in (-1, 1):
        b.box("Wood_Dark", (s * 1.3, 3.0, -D / 2 - 0.2), (2.4, 5.6, 0.12))
        for p in (-1, 1):
            b.box("Trim_White", (s * 1.3, 3.0, -D / 2 - 0.28), (0.14, 6.1, 0.06), rot=Matrix.Rotation(p * math.radians(38), 4, "Z"))
        b.box("Trim_White", (s * 1.3, 3.0, -D / 2 - 0.28), (2.4, 0.14, 0.06))
        b.box("Metal_Old", (s * 0.25, 3.0, -D / 2 - 0.32), (0.08, 0.7, 0.08))
    b.box("Trim_White", (0, 3.0, -D / 2 - 0.3), (0.12, 5.6, 0.06))
    b.box("Metal_Old", (0, 6.25, -D / 2 - 0.35), (6.4, 0.14, 0.14))
    # Giebel mit Heuluke, Hebebalken und Flaschenzug
    b.prism("Barn_Red", (0, H, 0), Wd, 4.2, D)
    for s in (-1, 1):
        b.box("Roof_Metal", (s * Wd * 0.27, H + 2.1 + 0.15, 0), (Wd * 0.58, 0.16, D + 1.6), rot=Matrix.Rotation(s * math.radians(-33), 4, "Z"))
        for k in range(-10, 11):                                                          # Wellblechrippen
            b.box("Steel_Grey", (s * Wd * 0.27, H + 2.1 + 0.27, k * 1.0), (Wd * 0.58, 0.05, 0.1), rot=Matrix.Rotation(s * math.radians(-33), 4, "Z"))
        b.box("Metal_Old", (s * (Wd / 2 + 0.55), H - 0.15, 0), (0.15, 0.15, D + 0.8))     # Dachrinne
    b.box("Wood_Dark", (0, H + 2.4, -D / 2 - 0.1), (1.6, 1.8, 0.15))
    b.box("Trim_White", (0, H + 2.4, -D / 2 - 0.2), (1.9, 0.14, 0.05))
    b.box("Trim_White", (0, H + 3.35, -D / 2 - 0.2), (1.9, 0.14, 0.05))
    b.box("Trim_White", (0, H + 2.4, -D / 2 - 0.22), (0.12, 1.8, 0.05))
    b.box("Wood_Dark", (0, H + 3.9, -D / 2 - 0.9), (0.2, 0.2, 1.8))
    b.cyl("Metal_Old", (0, H + 3.6, -D / 2 - 1.75), 0.2, 0.15, axis="x", seg=10)
    b.tube("Rope", [(0, H + 3.4, -D / 2 - 1.75), (0.1, H + 1.5, -D / 2 - 1.8)], 0.04, seg=4)
    b.box("Metal_Old", (0.1, H + 1.4, -D / 2 - 1.8), (0.2, 0.3, 0.2))
    # Dachreiter (Luefter) mit Wetterfahne
    b.box("Barn_RedDark", (0, H + 4.5, 0), (1.6, 1.0, 3.2), bevel=0.05)
    b.prism("Roof_Metal", (0, H + 5.0, 0), 2.0, 0.9, 3.6)
    for k in (-1, 0, 1):
        b.box("Trim_White", (0, H + 4.5, k * 1.0), (1.65, 0.5, 0.1))
    b.tube("Metal_Old", [(0, H + 5.9, 0), (0, H + 7.0, 0)], 0.04, seg=4)
    b.box("Metal_Old", (0, H + 6.9, 0.3), (0.05, 0.3, 0.8))
    b.box("Metal_Old", (0, H + 6.9, 0), (0.8, 0.05, 0.05))
    # Seitenfenster mit Rahmen, einige zerbrochen
    for s in (-1, 1):
        for k in range(3):
            z = -6 + k * 6
            b.box("Trim_White", (s * (Wd / 2 + 0.05), 4.2, z), (0.1, 1.3, 1.1))
            b.box("Trim_Dark" if (k + (s > 0)) % 2 else "Glass", (s * (Wd / 2 + 0.1), 4.2, z), (0.06, 1.0, 0.8))
            b.box("Trim_White", (s * (Wd / 2 + 0.13), 4.2, z), (0.04, 1.0, 0.08))
    # Anbau mit Tuer und Pultdach
    b.box("Barn_RedDark", (Wd / 2 + 3, 2.2, 2), (6, 4.4, 10), bevel=0.06)
    b.box("Roof_Metal", (Wd / 2 + 3, 4.6, 2), (6.8, 0.2, 10.8), rot=Matrix.Rotation(math.radians(-8), 4, "Z"))
    for k in range(-4, 5):
        b.box("Steel_Grey", (Wd / 2 + 3, 4.72, 2 + k * 1.2), (6.8, 0.05, 0.1), rot=Matrix.Rotation(math.radians(-8), 4, "Z"))
    b.box("Wood_Dark", (Wd / 2 + 3, 1.7, -3.05), (1.6, 3.2, 0.12))
    b.box("Trim_White", (Wd / 2 + 3, 1.7, -3.1), (1.9, 3.4, 0.05))
    # Heuballen vor dem Anbau, Karre, Faesser
    for i in range(3):
        b.box("Paint_Yellow", (Wd / 2 + 1.5 + i * 1.4, 0.5, -4.2), (1.2, 1.0, 1.0), bevel=0.1)
    b.cyl("Barrel_Red", (Wd / 2 + 5.7, 0.6, -4.3), 0.45, 1.2, axis="y", seg=10)
    for _ in range(14):
        b.box("Moss", (rng.uniform(-6, 6), rng.uniform(0.7, 1.6), -D / 2 - 0.06), (rng.uniform(0.6, 1.6), rng.uniform(0.2, 0.5), 0.03))
    for _ in range(8):
        b.box("Rust", (rng.uniform(-6, 6), rng.uniform(1.0, 6.0), -D / 2 - 0.05), (0.15, rng.uniform(0.8, 2.0), 0.03))
    b.box("Rust", (0, 6.6, -D / 2 - 0.05), (Wd - 1, 0.3, 0.04))


def silo(b):
    """Getreidesilo: Wellblech-Ringe mit Rippen, Kuppel mit Luefter, Leiter mit Rueckenschutz, Einstiegsluken,
    Auslaufschieber, Foerderrohr. Boden y = 0."""
    rng = random.Random(9)
    for k in range(10):                                                                  # einzelne Blechringe
        b.cyl("Sheet_Metal", (0, 0.5 + k * 1.0, 0), 3.2 + (0.03 if k % 2 else 0.0), 1.0, axis="y", seg=24)
        b.cyl("Steel_Grey", (0, 1.0 + k * 1.0, 0), 3.27, 0.1, axis="y", seg=24)
    for i in range(24):                                                                  # senkrechte Wellen
        a = i / 24 * math.tau
        b.box("Steel_Grey", (math.cos(a) * 3.24, 5.0, math.sin(a) * 3.24), (0.07, 10, 0.08), rot=Matrix.Rotation(-a, 4, "Y"))
    b.sphere("Roof_Metal", (0, 10, 0), 3.2, scale=(1, 0.55, 1), seg=20, rings=8)
    b.cyl("Steel_Grey", (0, 11.5, 0), 0.5, 0.8, axis="y", seg=10)
    b.cyl("Roof_Metal", (0, 12.0, 0), 0.8, 0.15, axis="y", seg=10, radius2=0.2)
    b.cyl("Steel_Grey", (0, 11.9, 0), 0.4, 0.8, axis="y", seg=10)
    b.box("Concrete", (0, 0.2, 0), (8, 0.4, 8), bevel=0.1)
    b.cyl("Concrete", (0, 0.55, 0), 3.5, 0.3, axis="y", seg=24)
    # Einstiegsluken, Auslaufschieber mit Handrad, Foerderrohr
    for y in (2.0, 5.5, 9.0):
        b.box("Metal_Old", (-0.9, y, -3.28), (0.9, 0.9, 0.08), bevel=0.04)
    b.box("Steel_Grey", (3.1, 1.0, 0), (0.8, 1.4, 0.9), bevel=0.05)
    b.cyl("Rust", (3.8, 0.9, 0), 0.35, 1.6, axis="y", seg=10)
    b.torus("Steel_Red", (3.1, 1.8, 0.5), 0.25, 0.04, axis="x", seg=10, ring=4)
    # Leiter mit Rueckenschutz
    for s in (-0.3, 0.3):
        b.box("Steel_Grey", (s, 5.0, -3.3), (0.08, 10, 0.08))
    for k in range(18):
        b.box("Steel_Grey", (0, 0.6 + k * 0.55, -3.3), (0.6, 0.06, 0.06))
    for y in (3.0, 4.8, 6.6, 8.4):
        b.torus("Steel_Grey", (0, y, -3.5), 0.55, 0.035, axis="z", seg=12, ring=4)
    for y0 in (3.0, 8.4):
        b.box("Steel_Grey", (0, (y0 + 1.8 / 2), -3.55), (0.04, 1.8, 0.04))
    for k in range(7):
        b.box("Rust", (rng.uniform(-2.4, 2.4), 3 + k * 1.2, -3.25), (0.4, rng.uniform(0.5, 1.4), 0.02))
    for k in range(5):
        a = rng.uniform(0, math.tau)
        b.box("Rust", (math.cos(a) * 3.3, 6 + rng.uniform(-3, 3), math.sin(a) * 3.3), (0.12, rng.uniform(1.5, 3.5), 0.03), rot=Matrix.Rotation(-a, 4, "Y"))
    b.ico("Rock", (-4.2, 0.2, 3.2), 0.5, subdiv=1, jitter=0.1, rng=rng)


def water_tower(b):
    """Wasserturm auf Stahlstuetzen mit Verstrebung, Laufsteg, Leiter mit Rueckenschutz. Boden y = 0."""
    H = 14.0
    # Stuetzen leicht nach innen geneigt (unten 3.4, oben 3.0), Fussplatten
    for sx in (-1, 1):
        for sz in (-1, 1):
            b.tube("Steel_Grey", [(sx * 3.4, 0.2, sz * 3.4), (sx * 3.0, H, sz * 3.0)], 0.22, seg=8)
            b.box("Concrete", (sx * 3.4, 0.2, sz * 3.4), (1.1, 0.4, 1.1), bevel=0.05)
            b.box("Steel_Grey", (sx * 3.4, 0.5, sz * 3.4), (0.7, 0.12, 0.7))
    # Ringtraeger und Kreuzverstrebung je Feld (alle vier Seiten)
    levels = (0.6, 4.6, 8.8, H)
    def half(y):
        return 3.4 - (3.4 - 3.0) * (y / H)
    for y in levels:
        h = half(y)
        for s in (-1, 1):
            b.box("Steel_Grey", (0, y, s * h), (2 * h, 0.22, 0.22))
            b.box("Steel_Grey", (s * h, y, 0), (0.22, 0.22, 2 * h))
    for y0, y1 in zip(levels[:-1], levels[1:]):
        h0, h1 = half(y0), half(y1)
        for s in (-1, 1):
            for p, q in ((-1, 1), (1, -1)):
                b.tube("Metal_Old", [(p * h0, y0, s * h0), (q * h1, y1, s * h1)], 0.07, seg=5)
                b.tube("Metal_Old", [(s * h0, y0, p * h0), (s * h1, y1, q * h1)], 0.07, seg=5)
    # Tank: Mantel mit Baendern, Nietreihen, Spitzdach mit Luke
    b.cyl("Rust", (0, 16.0, 0), 4.2, 4.6, axis="y", seg=28)
    for y in (14.2, 15.2, 16.0, 16.8, 17.8):
        b.cyl("Steel_Grey", (0, y, 0), 4.27, 0.16, axis="y", seg=28)
    b.cyl("Steel_Grey", (0, 13.65, 0), 4.0, 0.3, axis="y", seg=28)
    b.cyl("Roof_Metal", (0, 18.5, 0), 4.5, 0.4, axis="y", seg=28, radius2=4.3)
    b.cyl("Roof_Metal", (0, 19.9, 0), 4.3, 2.4, axis="y", seg=28, radius2=0.6)
    b.cyl("Steel_Grey", (0, 21.3, 0), 0.5, 0.5, axis="y", seg=10, radius2=0.3)
    b.cyl("Steel_Grey", (0, 22.0, 0), 0.08, 1.0, axis="y", seg=6)
    # Laufsteg mit Gelaender rund um den Tank
    b.cyl("Steel_Grey", (0, 13.9, 0), 5.4, 0.2, axis="y", seg=28)
    for k in range(20):
        a = k / 20 * math.tau
        px, pz = math.cos(a) * 5.35, math.sin(a) * 5.35
        b.box("Steel_Grey", (px, 14.5, pz), (0.1, 1.2, 0.1))
    b.torus("Steel_Grey", (0, 15.1, 0), 5.35, 0.06, axis="y", seg=28, ring=6)
    b.torus("Steel_Grey", (0, 14.5, 0), 5.35, 0.05, axis="y", seg=28, ring=6)
    # Leiter (+x) mit Rueckenschutz, Regenrohr mit Ventil (-x) als Gegengewicht
    for z in (-0.35, 0.35):
        b.box("Steel_Grey", (5.0, 7.0, z), (0.08, 14.0, 0.08))
    for k in range(28):
        b.box("Steel_Grey", (5.0, 0.7 + k * 0.5, 0), (0.07, 0.07, 0.8))
    for y in (4.0, 6.0, 8.0, 10.0, 12.0):
        b.torus("Steel_Grey", (5.15, y, 0), 0.55, 0.04, axis="x", seg=12, ring=5)
    b.tube("Steel_Grey", [(-4.4, 13.6, 0), (-5.0, 13.0, 0), (-5.0, 0.4, 0)], 0.16, seg=8)
    b.box("Steel_Red", (-5.0, 3.0, 0), (0.5, 0.3, 0.3))
    b.cyl("Steel_Grey", (-5.0, 3.0, 0), 0.2, 0.4, axis="x", seg=8)
    # Schild und Rostlaeufer
    b.box("Sign_Blue", (0, 16.2, -4.32), (3.6, 1.3, 0.06))
    b.box("Plate", (0, 16.2, -4.36), (3.0, 0.15, 0.02))
    rng = random.Random(33)
    for _ in range(14):
        a = rng.uniform(0, math.tau)
        b.box("Rust", (math.cos(a) * 4.24, rng.uniform(14.0, 17.5), math.sin(a) * 4.24), (0.25, rng.uniform(0.8, 2.2), 0.04),
              rot=Matrix.Rotation(-a + math.pi / 2, 4, "Y"))


def billboard(b):
    """Grosse Werbetafel: Stahltraeger, Rahmen, verblichenes Plakat in Bahnen, Laufsteg, Strahler. Front -z, Boden y = 0."""
    for sx in (-5.2, 5.2):
        b.box("Steel_Grey", (sx, 5.0, 0), (0.45, 10.0, 0.18))
        b.box("Steel_Grey", (sx, 5.0, 0.2), (0.18, 10.0, 0.35))
        b.box("Concrete", (sx, 0.3, 0), (1.4, 0.6, 1.4), bevel=0.05)
        b.tube("Metal_Old", [(sx, 1.0, 0.1), (sx * 0.55, 6.0, 1.9), (sx * 0.2, 8.0, 0.4)], 0.09, seg=5)
    for y in (3.0, 6.0):
        b.box("Steel_Grey", (0, y, 0.1), (10.4, 0.2, 0.2))
    # Tafelrahmen und Rueckwand
    b.box("Metal_Old", (0, 8.6, 0.35), (13.6, 6.4, 0.45), bevel=0.05)
    b.box("Steel_Grey", (0, 11.9, -0.1), (13.8, 0.3, 0.45))
    b.box("Steel_Grey", (0, 5.3, -0.1), (13.8, 0.3, 0.45))
    for sx in (-6.8, 6.8):
        b.box("Steel_Grey", (sx, 8.6, -0.1), (0.3, 6.6, 0.45))
    # Plakat in senkrechten Bahnen, jede etwas anders verblichen
    cols = ("Poster", "Plate", "Poster", "Plate", "Poster", "Plate", "Poster")
    for i in range(7):
        b.box(cols[i], (-5.4 + i * 1.8, 8.6, -0.04), (1.78, 5.9, 0.05))
    b.box("Sign_Blue", (-3.2, 9.9, -0.09), (4.6, 1.5, 0.03))
    b.box("Barrel_Red", (3.2, 8.3, -0.09), (5.0, 2.8, 0.03))
    b.box("Paint_Yellow", (-3.0, 7.4, -0.09), (3.6, 0.45, 0.03))
    b.box("Plate", (-3.0, 8.4, -0.09), (3.0, 0.2, 0.03))
    b.box("Graffiti_Blue", (4.6, 10.9, -0.1), (2.2, 0.3, 0.03), rot=Matrix.Rotation(math.radians(-6), 4, "Z"))
    # abgeloeste Streifen haengen herunter
    for x, l in ((-5.8, 1.6), (-1.2, 1.1), (2.9, 1.9), (5.9, 1.3)):
        b.box("Poster", (x, 5.8 - l / 2, -0.12), (0.55, l, 0.02), rot=Matrix.Rotation(math.radians(8), 4, "Z"))
    for k in range(9):
        b.box("Rust", (-5.6 + k * 1.4, 5.55, -0.06), (0.5, 0.6, 0.02))
    # Laufsteg unter der Tafel mit Gelaender
    b.box("Steel_Grey", (0, 4.9, -0.8), (12.6, 0.12, 1.2))
    b.box("Steel_Grey", (0, 5.9, -1.35), (12.6, 0.1, 0.1))
    b.box("Steel_Grey", (0, 5.4, -1.35), (12.6, 0.08, 0.08))
    for x in (-6.2, -3.1, 0, 3.1, 6.2):
        b.box("Steel_Grey", (x, 5.4, -1.35), (0.1, 1.1, 0.1))
        b.box("Steel_Grey", (x, 4.6, -0.8), (0.1, 0.6, 1.1))
    # Strahler an Auslegern
    for s in (-5.2, 0, 5.2):
        b.tube("Steel_Grey", [(s, 11.9, -0.1), (s, 12.5, -0.9), (s, 12.2, -2.0)], 0.07, seg=5)
        b.box("Steel_Grey", (s, 12.2, -2.1), (0.6, 0.35, 0.5), bevel=0.04)
        b.box("Lamp_Glass", (s, 12.0, -2.1), (0.5, 0.06, 0.4))
    b.box("Steel_Grey", (0, 5.0, 0.45), (11, 0.15, 0.15))




def tractor(b):
    """Alter Traktor: Motorhaube mit Grill, Auspuff, Kotfluegel, Sitz, Lenkrad, Lampen, Stollenreifen,
    Dachgestell. Front -z, Boden y = 0."""
    b.box("Wood_Dark", (0, 1.0, 0.4), (1.4, 0.5, 4.8))                                 # Rahmen
    b.box("Steel_Green", (0, 1.9, -0.8), (1.5, 1.2, 3.0), bevel=0.1)                    # Haube
    b.box("Steel_Green", (0, 2.55, -0.8), (1.1, 0.2, 2.8), bevel=0.06)
    b.box("Steel_Grey", (0, 1.9, -2.32), (1.3, 1.0, 0.1))                               # Grill
    for i in range(-3, 4):
        b.box("Chrome", (i * 0.17, 1.9, -2.4), (0.05, 0.9, 0.05))
    b.cyl("Chrome", (0, 1.8, -2.45), 0.32, 0.1, axis="z", seg=12)
    b.box("Steel_Green", (0, 2.3, 0.7), (1.8, 0.5, 2.0), bevel=0.08)                    # Getriebe
    b.cyl("Steel_Grey", (0.45, 3.3, -1.5), 0.08, 1.6, axis="y", seg=8)                  # Auspuff
    b.cyl("Rust", (0.45, 4.15, -1.5), 0.12, 0.15, axis="y", seg=8)
    b.box("Steel_Grey", (0, 3.0, 0.2), (0.12, 0.7, 0.12))                               # Lenksaeule
    b.torus("Trim_Dark", (0, 3.35, 0.0), 0.32, 0.05, axis="y", seg=12, ring=5, rot=Matrix.Rotation(math.radians(-30), 4, "X"))
    b.box("Trim_Dark", (0, 2.95, 1.3), (0.8, 0.2, 0.7), bevel=0.06)                     # Sitz
    b.box("Trim_Dark", (0, 3.4, 1.65), (0.8, 0.7, 0.14), bevel=0.05)
    for sx in (-0.75, 0.75):                                                            # Dachgestell
        for z in (0.6, 2.2):
            b.box("Steel_Green", (sx, 3.7, z), (0.1, 1.8, 0.1))
    b.box("Steel_Green", (0, 4.65, 1.4), (1.8, 0.12, 1.9))
    for s in (-1, 1):
        b.cyl("Rubber", (s * 1.15, 1.35, 1.6), 1.35, 0.7, axis="x", seg=18)
        b.cyl("Steel_Red", (s * 1.15, 1.35, 1.6), 0.7, 0.75, axis="x", seg=14)
        b.cyl("Steel_Grey", (s * 1.15, 1.35, 1.6), 0.18, 0.85, axis="x", seg=8)
        for k in range(16):                                                             # Stollen
            a = k / 16 * math.tau
            b.box("Rubber", (s * 1.15, 1.35 + math.sin(a) * 1.38, 1.6 + math.cos(a) * 1.38), (0.72, 0.16, 0.22),
                  rot=Matrix.Rotation(a, 4, "X"))
        b.cyl("Rubber", (s * 0.95, 0.65, -1.8), 0.65, 0.4, axis="x", seg=14)
        b.cyl("Steel_Red", (s * 0.95, 0.65, -1.8), 0.32, 0.45, axis="x", seg=10)
        b.box("Steel_Green", (s * 1.2, 2.55, 1.6), (0.9, 0.1, 2.0), bevel=0.04)         # Kotfluegel
        b.box("Lamp_Glass", (s * 0.6, 2.3, -2.38), (0.3, 0.3, 0.1))                    # Lampen
        b.cyl("Chrome", (s * 0.6, 2.3, -2.34), 0.22, 0.06, axis="z", seg=10)
    b.box("Steel_Grey", (0, 0.9, 2.9), (0.3, 0.2, 0.6))                                 # Anhaengerkupplung
    b.box("Rust", (0, 2.6, -0.6), (1.62, 0.06, 1.2))
    b.box("Rust", (0.76, 1.9, 0.2), (0.03, 0.5, 1.0))


def bale(b):
    """Rundballen (Heu) in Folie, auf der Seite: Folienlagen im Spiralmuster, Netz, Stirnseite mit Heuspirale."""
    b.cyl("Paint_Yellow", (0, 1.1, 0), 1.1, 1.4, axis="x", seg=18)
    b.cyl("Plank_5", (0, 1.1, 0), 1.0, 1.44, axis="x", seg=14)
    for k in range(6):
        b.cyl("Rope", (-0.62 + k * 0.25, 1.1, 0), 1.11, 0.03, axis="x", seg=18)
    for k in range(7):                                                                  # schraeg gewickelte Folie
        b.cyl("Paint_Yellow", (-0.55 + k * 0.18, 1.1, 0), 1.13, 0.05, axis="x", seg=18)
    for r in (0.25, 0.45, 0.65, 0.85):                                                  # Stirn-Spirale
        for sx in (-1, 1):
            b.torus("Plank_5", (sx * 0.74, 1.1, 0), r, 0.04, axis="x", seg=14, ring=4)
    for sx in (-1, 1):
        b.cyl("Rope", (sx * 0.72, 1.1, 0), 0.08, 0.04, axis="x", seg=8)
    b.box("Rust", (0, 0.02, 0), (1.6, 0.04, 0.4))


def fence(b):
    """Weidezaun 8 m: Pfosten mit Spitze, drei Latten mit Naegeln, ein gebrochener Pfosten, Gras. Boden y = 0, Laenge in x."""
    rng = random.Random(71)
    for i in range(5):
        x = -4 + i * 2
        m = rng.choice(("Plank_2", "Plank_4", "Plank_1"))
        lean = Matrix.Rotation(math.radians(rng.uniform(-3, 3)), 4, "Z") if i != 3 else Matrix.Rotation(math.radians(9), 4, "Z")
        b.box(m, (x, 0.75, 0), (0.22, 1.5, 0.22), bevel=0.03, rot=lean)
        b.cyl(m, (x, 1.66, 0), 0.16, 0.22, axis="y", seg=4, radius2=0.03, rot=lean)
    for y in (0.5, 0.95, 1.4):
        m = rng.choice(("Plank_1", "Plank_3", "Plank_5"))
        b.box(m, (0, y, -0.14), (8.2, 0.16, 0.06), bevel=0.02)
        for i in range(5):
            b.box("Metal_Old", (-4 + i * 2, y, -0.18), (0.05, 0.05, 0.03))
    b.box("Plank_3", (2, 0.9, -0.2), (2.2, 0.14, 0.05), rot=Matrix.Rotation(math.radians(14), 4, "Z"))
    for _ in range(10):
        x = rng.uniform(-4, 4)
        b.cyl("Moss", (x, 0.18, rng.uniform(-0.3, 0.3)), 0.1, 0.36, axis="y", seg=5, radius2=0.01)


def mailbox(b):
    """Briefkasten: Pfosten mit Streben, runde Haube, Klappe, Fahne, Zeitung. Boden y = 0."""
    b.box("Wood_Dark", (0, 0.7, 0), (0.16, 1.4, 0.16), bevel=0.02)
    b.box("Wood_Dark", (0, 1.28, -0.25), (0.1, 0.1, 0.5), rot=Matrix.Rotation(math.radians(20), 4, "X"))
    b.box("Wood_Dark", (0, 1.38, 0.0), (0.22, 0.08, 0.9))
    b.box("Steel_Blue", (0, 1.56, 0), (0.4, 0.2, 0.75), bevel=0.04)
    b.cyl("Steel_Blue", (0, 1.66, 0), 0.2, 0.75, axis="z", seg=14)
    b.box("Steel_Blue", (0, 1.62, -0.38), (0.42, 0.42, 0.05), bevel=0.03)
    b.box("Plate", (0, 1.5, -0.42), (0.2, 0.1, 0.02))
    b.box("Steel_Red", (0.24, 1.76, 0.05), (0.03, 0.3, 0.07))
    b.box("Steel_Red", (0.24, 1.9, -0.05), (0.04, 0.1, 0.16))
    b.box("Poster", (-0.05, 1.82, 0.1), (0.14, 0.02, 0.3))
    b.box("Rust", (0.1, 1.45, 0.3), (0.12, 0.2, 0.02))


# ---------------------------------------------------------------------------
# Tankstelle: Dach, Laden, Preismast (Gebaeude zeigen mit der Front nach -x)

def gas_canopy(b):
    """Tankstellendach 30 x 40 mit vier Saeulen, rot-weisser Blende und Leuchtfeldern."""
    H = 15.5
    # Betonplatte mit Oelflecken und aufgemalten Spurlinien
    b.box("Concrete", (0, 0.05, 0), (30, 0.1, 40))
    rng = random.Random(21)
    for _ in range(7):
        b.cyl("Roof_Tar", (rng.uniform(-10, 10), 0.11, rng.uniform(-14, 14)), rng.uniform(0.5, 1.2), 0.02, axis="y", seg=10)
    for z in (-6.5, 6.5):
        b.box("Plate", (-6, 0.12, z), (12, 0.02, 0.18))
    # Saeulen mit Sockel, Warnstreifen, rotem Band und Kappe
    for sx in (-12, 12):
        for sz in (-17, 17):
            b.box("Concrete", (sx, 0.5, sz), (2.0, 1.0, 2.0), bevel=0.12)
            b.box("Trim_White", (sx, H / 2 + 0.5, sz), (1.3, H - 0.4, 1.3), bevel=0.25, seg=3)
            for i in range(4):
                b.box("Stripe_Orange" if i % 2 == 0 else "Trim_Dark", (sx, 1.4 + i * 0.4, sz), (1.38, 0.4, 1.38), bevel=0.03)
            b.box("Pump_Body", (sx, 5.0, sz), (1.36, 1.4, 1.36), bevel=0.08)
            b.box("Metal_Old", (sx, H - 0.1, sz), (1.9, 0.4, 1.9), bevel=0.1)
    # Dachuntersicht mit Traegern und Leuchtfeldern
    b.box("Sheet_Metal", (0, H + 0.2, 0), (30, 0.4, 40))
    for z in (-13, -4.5, 4.5, 13):
        b.box("Metal_Old", (0, H - 0.35, z), (30, 0.5, 0.5))
    for x in (-9, 0, 9):
        for z in (-17.5, -9, 0, 9, 17.5):
            b.box("Light_Ceiling", (x, H - 0.05, z), (3.2, 0.1, 2.4), bevel=0.04)
            b.box("Trim_Dark", (x, H - 0.0, z), (3.5, 0.06, 2.7))
    # Blende rundherum: rot mit weissem Streifen und Chromkante
    for x in (-15.2, 15.2):
        b.box("Pump_Body", (x, H + 0.9, 0), (0.5, 3.0, 40.6), bevel=0.1)
        b.box("Trim_White", (x + (-0.28 if x < 0 else 0.28), H + 0.9, 0), (0.08, 0.55, 40.6))
        b.box("Chrome", (x, H - 0.65, 0), (0.55, 0.12, 40.6))
    for z in (-20.2, 20.2):
        b.box("Pump_Body", (0, H + 0.9, z), (30.6, 3.0, 0.5), bevel=0.1)
        b.box("Trim_White", (0, H + 0.9, z + (-0.28 if z < 0 else 0.28)), (30.6, 0.55, 0.08))
        b.box("Chrome", (0, H - 0.65, z), (30.6, 0.12, 0.55))
    b.box("Roof_Tar", (0, H + 2.15, 0), (29.8, 0.3, 39.8))
    b.box("Metal_Old", (0, H + 2.45, 0), (31.0, 0.12, 41.0))
    # weisse Logofelder auf der Strassenseite (Text setzt das Spiel davor)
    b.box("Trim_White", (-15.5, H + 0.9, 0), (0.1, 2.1, 14.0), bevel=0.05)
    # Rohr und Kabel auf dem Dach, Entwaesserung
    for x in (-11.5, 11.5):
        for z in (-19.4, 19.4):
            b.cyl("Metal_Old", (x, H - 0.2, z), 0.14, 3.6, axis="y", seg=8)


def gas_sign(b):
    """Preismast am Strassenrand, beidseitig beleuchtet (zur Strasse: +-z)."""
    b.box("Concrete", (0, 0.5, 0), (3.0, 1.0, 3.0), bevel=0.2)
    b.box("Sheet_Metal", (0, 8.0, 0), (1.3, 14.0, 1.3), bevel=0.15)
    # Kopf mit rotem Rahmen
    b.box("Pump_Body", (0, 17.0, 0), (1.3, 9.4, 6.6), bevel=0.25, seg=3)
    b.box("Trim_White", (0, 20.0, 0), (1.4, 2.6, 6.0), bevel=0.12)
    b.box("Trim_Dark", (0, 15.1, 0), (1.4, 5.6, 6.0), bevel=0.08)
    for i, y in enumerate((16.6, 15.1, 13.6)):
        for dx in (-0.72, 0.72):
            b.box("Light_Amber", (dx, y, 0), (0.06, 0.8, 3.0))
            b.box("Poster", (dx, y, -2.3), (0.06, 0.8, 0.8))
    b.box("Chrome", (0, 12.1, 0), (1.35, 0.15, 6.5))


def gas_shop(b):
    """Tankstellenladen 30 x 26 (Front nach -x) mit Schaufenster, Markise, Dachaufbauten, Innenraum."""
    rng = random.Random(33)
    Hh = 13.0
    b.box("Concrete", (0, 0.3, 0), (30.6, 0.6, 26.6))
    # Waende
    for z in (-12.7, 12.7):
        b.box("Wall_Plaster", (0, Hh / 2 + 0.6, z), (30, Hh, 0.6))
    b.box("Wall_Plaster", (14.7, Hh / 2 + 0.6, 0), (0.6, Hh, 26))
    for z0, z1 in ((-13, -9.3), (9.3, 13)):
        b.box("Wall_Plaster", (-14.7, Hh / 2 + 0.6, (z0 + z1) / 2), (0.6, Hh, z1 - z0))
    b.box("Wall_Plaster", (-14.7, 11.0, 0), (0.6, 4.2, 18.6))  # Sturz ueber dem Schaufenster
    b.box("Brick_1", (-14.7, 1.4, 0), (0.7, 1.6, 18.8))  # Brüstung
    # Ziegelsockel rundum
    for z in (-12.8, 12.8):
        b.box("Brick_2", (0, 2.0, z), (30.2, 2.8, 0.8))
    b.box("Brick_2", (14.8, 2.0, 0), (0.8, 2.8, 26))
    for z0, z1 in ((-13, -9.3), (9.3, 13)):
        b.box("Brick_2", (-14.8, 2.0, (z0 + z1) / 2), (0.8, 2.8, z1 - z0))
    b.box("Trim_White", (0, 3.55, 0), (30.8, 0.3, 26.8))  # Sockelabschluss
    # Pilaster an den Ecken
    for x in (-14.9, 14.9):
        for z in (-12.9, 12.9):
            b.box("Trim_White", (x, Hh / 2 + 0.6, z), (0.9, Hh, 0.9), bevel=0.1)
    # Schaufenster mit Sprossen, Doppeltuer und Blende
    b.box("Glass", (-14.75, 6.2, 0), (0.12, 6.2, 18.4))
    for z in (-9.0, -6.0, -3.0, 3.0, 6.0, 9.0):
        b.box("Trim_Dark", (-14.85, 6.2, z), (0.2, 6.3, 0.22))
    for y in (3.05, 9.35):
        b.box("Trim_Dark", (-14.85, y, 0), (0.25, 0.25, 18.8))
    b.box("Trim_Dark", (-14.85, 6.2, -9.3), (0.3, 6.4, 0.3))
    b.box("Trim_Dark", (-14.85, 6.2, 9.3), (0.3, 6.4, 0.3))
    b.box("Trim_Dark", (-14.9, 3.6, 0), (0.3, 1.0, 3.8))  # Tuerrahmen unten
    b.box("Chrome", (-15.05, 6.0, -0.35), (0.12, 2.2, 0.12))
    b.box("Chrome", (-15.05, 6.0, 0.35), (0.12, 2.2, 0.12))
    # Fensterplakate und OPEN-Schild
    for i, z in enumerate((-8.0, -6.4, 6.4, 8.0)):
        b.box("Poster" if i % 2 == 0 else "Sign_Blue", (-14.92, 7.7 - (i % 2) * 1.2, z), (0.05, 1.5, 1.0))
    b.box("Trim_Dark", (-14.9, 8.6, 3.8), (0.12, 0.9, 2.6))
    b.box("Light_Amber", (-14.96, 8.6, 3.8), (0.06, 0.6, 2.3))
    # rot-weisse Markise ueber dem Eingang
    for i in range(13):
        z = -12.0 + i * 2.0
        grp = "Pump_Body" if i % 2 == 0 else "Trim_White"
        b.box(grp, (-17.0, 10.3, z), (4.4, 0.18, 2.0), rot=rz(9))
    b.box("Pump_Body", (-19.1, 9.55, 0), (0.12, 0.7, 26.0))
    for z in (-12.4, 12.4):
        b.box("Metal_Old", (-17.0, 10.4, z), (4.4, 0.12, 0.12), rot=rz(9))
    # Dach: Teerpappe, Attika, Klimageraet, Lueftung, Dachfenster
    b.box("Roof_Tar", (0, Hh + 0.85, 0), (30.8, 0.5, 26.8))
    for x in (-15.2, 15.2):
        b.box("Trim_White", (x, Hh + 1.35, 0), (0.5, 1.2, 27.0), bevel=0.06)
    for z in (-13.2, 13.2):
        b.box("Trim_White", (0, Hh + 1.35, z), (30.0, 1.2, 0.5), bevel=0.06)
    b.box("Metal_Old", (6, Hh + 2.0, 6), (4.0, 1.6, 3.0), bevel=0.1)
    b.cyl("Trim_Dark", (6, Hh + 2.85, 6), 1.0, 0.15, axis="y", seg=16)
    b.box("Metal_Old", (6, Hh + 2.0, -6), (3.0, 1.2, 2.2), bevel=0.1)
    for z in (-1.5, 3.5):
        b.cyl("Metal_Old", (-5, Hh + 2.1, z), 0.4, 2.6, axis="y", seg=10)
        b.cyl("Metal_Old", (-5, Hh + 3.4, z), 0.65, 0.2, axis="y", seg=10)
    b.box("Glass", (-8, Hh + 1.6, 8), (3.4, 0.5, 3.4), bevel=0.1)
    b.box("Trim_Dark", (-8, Hh + 1.3, 8), (3.7, 0.2, 3.7))
    # Seitenfenster mit Rahmen und Laeden
    for z in (-13.05, 13.05):
        for x in (-7.0, 5.0):
            b.box("Glass", (x, 7.5, z), (4.0, 3.6, 0.1))
            b.box("Trim_White", (x, 7.5, z + (-0.1 if z < 0 else 0.1)), (4.4, 0.25, 0.2))
            b.box("Trim_White", (x, 9.4, z + (-0.1 if z < 0 else 0.1)), (4.4, 0.25, 0.2))
            b.box("Trim_White", (x, 5.6, z + (-0.1 if z < 0 else 0.1)), (4.4, 0.25, 0.2))
            b.box("Trim_White", (x, 7.5, z + (-0.1 if z < 0 else 0.1)), (0.2, 3.8, 0.2))
            for sx in (-2.6, 2.6):
                b.box("Shutter", (x + sx, 7.5, z + (-0.25 if z < 0 else 0.25)), (0.9, 3.8, 0.12))
    # Hintertuer und Wandlampen
    b.box("Sheet_Metal", (15.15, 5.0, 8.0), (0.2, 7.0, 3.2))
    b.box("Trim_Dark", (15.2, 5.0, 8.0), (0.12, 7.4, 3.6))
    for z in (-9.0, 9.0):
        b.box("Metal_Old", (-15.55, 9.6, z), (0.8, 0.15, 0.15))
        b.box("Light_Ceiling", (-15.95, 9.5, z), (0.3, 0.3, 0.5), bevel=0.06)
    b.box("Metal_Old", (15.5, 9.0, 8.0), (0.8, 0.15, 0.15))
    b.box("Light_Ceiling", (15.95, 8.9, 8.0), (0.3, 0.3, 0.5), bevel=0.06)
    # Innenraum (durch das Schaufenster sichtbar): Boden, Regale, Theke, Kuehlregal, Deckenlicht
    b.box("Plate", (0, 0.65, 0), (28.6, 0.05, 24.8))
    for x in (-8.0, -3.0):
        b.box("Metal_Old", (x, 2.3, 0), (1.2, 3.4, 12.0))
        for y in (1.2, 2.4, 3.6):
            for z in range(-5, 6):
                if rng.random() < 0.8:
                    grp = rng.choice(("Barrel_Red", "Barrel_Blue", "Poster", "Plant_Green", "Light_Amber", "Trim_White"))
                    h = rng.uniform(0.5, 0.9)
                    b.box(grp, (x + rng.choice((-0.35, 0.35)), y + h / 2 + 0.1, z + rng.uniform(-0.2, 0.2)), (0.5, h, 0.5))
    b.box("Wood", (-10.5, 1.8, -8.0), (3.0, 2.4, 6.5), bevel=0.06)  # Theke
    b.box("Trim_Dark", (-10.5, 3.05, -8.0), (3.3, 0.14, 6.8))
    b.box("Dash", (-10.8, 3.5, -7.0), (0.9, 0.7, 0.8), bevel=0.05)  # Kasse
    b.box("Fridge", (13.6, 3.6, 2.0), (1.8, 6.0, 14.0), bevel=0.06)  # Kuehlregal
    b.box("Light_Ceiling", (12.65, 3.6, 2.0), (0.06, 5.4, 13.0))
    for k in range(3):
        b.box("Trim_Dark", (12.62, 1.8 + k * 1.8, 2.0), (0.08, 0.1, 13.0))
    for z in (-6.0, 0.0, 6.0):
        b.box("Light_Ceiling", (0, Hh + 0.3, z), (10.0, 0.12, 1.0))
    # Draussen: Bank, Muelleimer, Tiefkuehltruhe, Zeitungsstaender, Gasflaschen-Kaefig (hinten, gleicht die Tiefe aus)
    b.box("Wood", (-16.6, 1.15, 11.0), (1.4, 0.2, 4.0))
    b.box("Wood_Dark", (-16.9, 1.8, 11.0), (0.2, 1.4, 4.0))
    for z in (9.4, 12.6):
        b.box("Metal_Old", (-16.6, 0.65, z), (1.3, 1.1, 0.2))
    b.cyl("Metal_Old", (-16.7, 1.2, -11.2), 0.6, 1.2, axis="y", seg=12)
    b.torus("Trim_Dark", (-16.7, 1.85, -11.2), 0.6, 0.06, axis="y", seg=12, ring=5)
    b.box("Fridge", (-16.2, 1.5, -9.0), (2.0, 1.8, 3.4), bevel=0.08)
    b.box("Sign_Blue", (-17.25, 1.5, -9.0), (0.06, 1.0, 2.6))
    b.box("Trim_Dark", (-16.3, 0.8, -6.6), (1.3, 1.4, 1.0), bevel=0.06)
    b.box("Poster", (-16.95, 1.2, -6.6), (0.05, 0.6, 0.8))
    for z in (-3.6, 3.6):
        b.box("Metal_Old", (18.0, 2.4, z), (4.0, 0.12, 0.12))
        b.box("Metal_Old", (18.0, 4.2, z), (4.0, 0.12, 0.12))
        b.box("Metal_Old", (20.0, 2.4, z), (0.12, 4.0, 0.12))
    b.box("Metal_Old", (20.0, 4.2, 0), (0.12, 0.12, 7.2))
    for i in range(6):
        b.cyl("Barrel_Blue" if i % 2 == 0 else "Barrel_Red", (17.0 + (i % 2) * 1.8, 1.9, -2.7 + (i // 2) * 2.7), 0.55, 2.8, axis="y", seg=12)


PROPS = [
    ("Sedan", lambda b: car(b, burnt=False, hood_open=True)),
    ("Wreck", lambda b: car(b, burnt=True)),
    ("GasPump", gas_pump),
    ("GasCanopy", gas_canopy),
    ("GasShop", gas_shop),
    ("GasSign", gas_sign),
    ("BusStop", bus_stop),
    ("Workshop", workshop),
    ("Trailer", trailer),
    ("Camp", camp),
    ("HuntingStand", hunting_stand),
    ("PowerPole", power_pole),
    ("PhoneBooth", phone_booth),
    ("Canister", canister),
    ("Bridge", bridge),
    ("Bridge_Stone", bridge_stone),
    ("Bridge_Wood", bridge_wood),
    ("Bridge_Brick", bridge_brick),
    ("Bridge_Truss", bridge_truss),
    ("Barn", barn),
    ("Silo", silo),
    ("WaterTower", water_tower),
    ("Billboard", billboard),
    ("Tractor", tractor),
    ("Bale", bale),
    ("Fence", fence),
    ("Mailbox", mailbox),
    ("Pursuer", pursuer),
    ("House_A", lambda b: house(b, "A", 1)),
    ("House_B", lambda b: house(b, "B", 2)),
    ("House_Ruin", lambda b: house(b, "R", 3)),
    ("Church", church),
    ("Boat", boat),
]

# Gebaeude zeigen nach -x; fuer die Vorschau zur Kamera drehen (Grad um die Hochachse)
PREVIEW_TURN_F = {"props_tank_side.png": 90, "props_tank_close.png": 90}
PREVIEW_DISTF = {"props_tank_side.png": 1.15, "props_tank_close.png": 0.55}
PREVIEW_TURN = {"GasShop": -90, "Workshop": -90, "Camp": -90, "HuntingStand": -90, "PhoneBooth": -90, "Trailer": 145, "Pursuer": 35, "Boat": 40}

# Vorschaubilder: welche Modelle zusammen auf ein Bild kommen
PREVIEWS = [
    ("props_world.png", ["Sedan", "Wreck", "GasPump", "BusStop"]),
    ("props_station.png", ["GasCanopy", "GasShop", "GasSign", "GasPump"]),
    ("props_places.png", ["Workshop", "Trailer", "Camp"]),
    ("props_small.png", ["HuntingStand", "PowerPole", "PhoneBooth", "Canister"]),
    ("props_bridge.png", ["Bridge", "Bridge_Stone", "Bridge_Wood"]),
    ("props_bridge2.png", ["Bridge_Brick", "Bridge_Truss"]),
    ("props_farm.png", ["Barn", "Silo", "Tractor", "Bale"]),
    ("props_roadside.png", ["WaterTower", "Billboard", "Fence", "Mailbox"]),
    ("props_town.png", ["House_A", "House_B", "House_Ruin"]),
    ("props_cars2.png", ["Pursuer"]),
    ("props_tank_side.png", ["Pursuer"]),
    ("props_tank_close.png", ["Pursuer"]),
    ("props_boat.png", ["Boat"]),
]


def main():
    from mathutils import Vector

    out = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
    prop_dir = os.path.join(out, "Props")
    os.makedirs(prop_dir, exist_ok=True)
    os.makedirs(os.path.join(out, "previews"), exist_ok=True)

    built = {}
    only = os.environ.get("PROPS_ONLY")
    only = set(only.split(",")) if only else None
    for name, fn in PROPS:
        if only and name not in only:
            built[name] = fn
            continue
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
        print(f"  {name:12s} {total:6d} Dreiecke in {len(objs)} Teilen")
        rbxlib.export_fbx(os.path.join(prop_dir, name + ".fbx"), objs)
        built[name] = fn

    for fname, names in PREVIEWS:
        if only and not (only & set(names)):
            continue
        rbxlib.reset_scene()
        shown, x, top = [], 0.0, 0.0
        for name in names:
            b = rbxlib.Builder()
            built[name](b)
            objs = b.build_objects(prefix=name + "_")
            for o in objs:
                o.rotation_euler.z += math.radians(PREVIEW_TURN_F.get(fname, PREVIEW_TURN.get(name, 0)))
            bpy.context.view_layer.update()
            pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
            x0, x1 = min(p.x for p in pts), max(p.x for p in pts)
            top = max(top, max(p.z for p in pts))
            for o in objs:
                o.location.x += x - x0
            x += (x1 - x0) + 3.0
            shown += objs
        width = x - 3.0
        cx = width / 2
        dist = max(width * 1.05, top * 2.4) * PREVIEW_DISTF.get(fname, 1.55 if names == ["Pursuer"] else 1.0)
        rbxlib.render_preview(os.path.join(out, "previews", fname), shown,
                              cam_loc=(cx - dist * 0.25, -dist * 0.95, top * 0.5 + dist * 0.2),
                              look_at=(cx, 0, top * 0.35), lens=32, size=(1400, 700),
                              samples=48, sun_angle=(55, 0, -40), ground_z=0)


if __name__ == "__main__":
    main()
