"""Innenraum des Wohnmobils (von build_rv.py aufgerufen).

Regeln gegen Flackern (Z-Fighting) - gelten fuer ALLES in diesem Modul:
  * Keine zwei Flaechen liegen in (fast) derselben Ebene. Aufgelegte Dinge
    ("Decals": Bilder, Schilder, Zeiger, Fliesen) haben echte Dicke, sind
    mindestens 0.04 hoch und stecken mit ihrer Rueckseite im Untergrund.
  * Gestapelte Lagen (Teppiche usw.) unterscheiden sich um >= 0.04.
  * Dinge, die auf Boden/Wand/Decke stehen, ragen 0.03-0.06 in diese hinein.

Namen, die das Spiel braucht, bleiben unveraendert:
  CabDoor_<R|L><n>, CabHandle_<R|L><n>, Light_Amber*, Light_Ceiling, Glass.
Innenmasse: x +-5.5, y 0..9, z -16.5..16.5. Fahrtrichtung = -z.
"""

import math
import random

from mathutils import Matrix, Vector

IX = 5.5  # halbe Innenbreite
IZ = 16.5  # halbe Innenlaenge
H = 9.0
FY = 0.12  # Oberkante Bodenbelag


def rx(a):
    return Matrix.Rotation(math.radians(a), 4, "X")


def ry(a):
    return Matrix.Rotation(math.radians(a), 4, "Y")


def rz(a):
    return Matrix.Rotation(math.radians(a), 4, "Z")


def build(b, W, L, LEFT_WINDOWS, RIGHT_WINDOWS, DOOR):
    rng = random.Random(2026)

    def bx(g, c, s, bev=0.03, seg=2, rot=None):
        b.box(g, c, s, bevel=bev, seg=seg, rot=rot if rot is not None else Matrix())

    # Decals: auf eine Flaeche gelegt, 0.05 sichtbar, 0.04 eingebettet -------------
    def dz(g, x, y, zs, sx, sy, face, proud=0.05, emb=0.04, bev=0.0):
        bx(g, (x, y, zs + face * (proud - emb) / 2), (sx, sy, proud + emb), bev)

    def dx_(g, xs, y, z, sy, sz, face, proud=0.05, emb=0.04, bev=0.0):
        bx(g, (xs + face * (proud - emb) / 2, y, z), (proud + emb, sy, sz), bev)

    def dy(g, x, ys, z, sx, sz, face=1, proud=0.05, emb=0.04, bev=0.0):
        bx(g, (x, ys + face * (proud - emb) / 2, z), (sx, proud + emb, sz), bev)

    # =============================================================== BODEN
    bx("Wood_Inner", (0, 0.01, 0), (2 * IX + 0.1, 0.12, 2 * IZ + 0.1), 0)
    for i in range(11):
        x = -5.0 + i
        z = -IZ + 0.05
        cut = rng.uniform(2.5, 7.5)
        while z < IZ - 0.1:
            ln = min(rng.uniform(5.5, 9.5) if z > -IZ + 0.1 else cut, IZ - 0.05 - z)
            if IZ - 0.05 - (z + ln) < 2.0:
                ln = IZ - 0.05 - z
            g = "Wood_Dark" if rng.random() < 0.22 else "Floor"
            bx(g, (x, (0.05 + FY) / 2, z + ln / 2 - 0.03), (0.92, FY - 0.05, ln - 0.06), 0.02, 1)
            z += ln

    # Teppiche: Lagen mit >= 0.04 Abstand, jeweils in die untere eingebettet ---------
    def rug(cx, cz, sx, sz, tone, top, th=0.07):
        bx(tone, (cx, top - th / 2, cz), (sx, th, sz), 0.025, 2)

    rug(-1.0, -6.3, 4.4, 8.0, "Rug_Red", 0.17)
    rug(-1.0, -6.3, 3.8, 7.4, "Rug_Cream", 0.21)
    rug(-1.0, -6.3, 3.3, 6.9, "Rug_Red", 0.25)
    for k in range(6):
        rug(-1.0, -9.3 + k * 1.2, 2.5, 0.16, "Rug_Cream", 0.29, 0.07)
    for k in range(10):  # Fransen
        for s in (-1, 1):
            bx("Rug_Cream", (-1.0, 0.15, -6.3 + s * 4.12), (0.06, 0.08, 0.06), 0.0)
        bx("Rug_Cream", (-3.05 + k * 0.45, 0.14, -6.3 - 4.12), (0.06, 0.07, 0.35), 0.0)
        bx("Rug_Cream", (-3.05 + k * 0.45, 0.14, -6.3 + 4.12), (0.06, 0.07, 0.35), 0.0)
    rug(IX - 1.6, (DOOR[0] + DOOR[1]) / 2, 2.4, 3.2, "Fabric_Curtain", 0.18, 0.07)  # Fussmatte
    rug(IX - 1.6, (DOOR[0] + DOOR[1]) / 2, 2.0, 2.8, "Rubber", 0.22, 0.07)
    rug(0, 11.0, 3.2, 1.6, "Fabric_Curtain", 0.18, 0.07)  # Bettvorleger
    rug(0, 11.0, 2.7, 1.1, "Rug_Cream", 0.22, 0.07)
    rug(-0.1, 4.2, 2.4, 5.5, "Fabric_Blanket", 0.17, 0.07)  # Laeufer im Gang
    rug(-0.1, 4.2, 1.9, 5.0, "Rug_Cream", 0.21, 0.07)

    # ============================================= WAENDE, RAHMEN, DECKE
    for sx in (-1, 1):
        if sx < 0:
            spans = [(-10.5, 1.0), (8.0, 16.3)]
        else:
            spans = [(-10.5, DOOR[0] - 0.3), (DOOR[1] + 0.3, -1.0), (7.8, 16.3)]
        for z0, z1 in spans:
            zc, ln = (z0 + z1) / 2, z1 - z0
            bx("Wood_Dark", (sx * (IX - 0.06), 1.52, zc), (0.16, 2.95, ln), 0)  # Paneel
            bx("Wood", (sx * (IX - 0.10), 3.1, zc), (0.30, 0.20, ln + 0.04), 0.04, 2)  # Handleiste
            bx("Wood", (sx * (IX - 0.10), 0.29, zc), (0.30, 0.46, ln + 0.04), 0.04, 2)  # Sockelleiste
            z = z0 + 0.8
            while z < z1 - 0.3:
                bx("Wood", (sx * (IX - 0.10), 1.78, z), (0.24, 2.6, 0.14), 0.03, 2)
                z += 1.6
        # Deckenleiste und Kabelkanal
        bx("Wood", (sx * (IX - 0.15), H - 0.17, 0), (0.40, 0.40, 2 * IZ - 0.2), 0.05, 2)
    for z in (-13.0, -5.0, 0.5, 6.0, 15.8):  # Deckenbalken
        bx("Wood_Dark", (0, H - 0.1, z), (2 * IX - 0.2, 0.24, 0.34), 0.04, 2)
    # Querleiste an der Stirnwand (Fahrerhaus) und Rueckwand
    for zz, fz in ((-IZ, 1), (IZ, -1)):
        bx("Wood", (0, H - 0.17, zz + fz * 0.06), (2 * IX - 0.2, 0.40, 0.40), 0.05, 2)

    # Fensterrahmen innen mit Fensterbank ------------------------------------------
    def window_frame(sx, z0, z1):
        zc, ln = (z0 + z1) / 2, z1 - z0
        x = sx * (IX - 0.12)
        bx("Wood", (sx * (IX - 0.225), 6.62, zc), (0.31, 0.46, ln + 0.7), 0.04, 2)  # oben
        for zz, s in ((z0 - 0.12, -1), (z1 + 0.12, 1)):
            bx("Wood", (sx * (IX - 0.225), 5.18, zz + s * 0.0), (0.31, 3.34, 0.46), 0.04, 2)
        bx("Wood", (sx * (IX - 0.4), 3.48, zc), (0.65, 0.2, ln + 0.9), 0.05, 3)  # Fensterbank

    for z0, z1 in LEFT_WINDOWS:
        window_frame(-1, z0, z1)
    for z0, z1 in RIGHT_WINDOWS:
        window_frame(1, z0, z1)

    # Vorhaenge mit Stange, Ringen und Raffhalter ------------------------------------
    def curtains(sx, z0, z1):
        x = sx * (IX - 0.75)
        zc = (z0 + z1) / 2
        b.cyl("Brass", (x, 7.12, zc), 0.055, z1 - z0 + 1.0, axis="z", seg=10)
        for z in (z0 - 0.45, z1 + 0.45):
            b.sphere("Brass", (x, 7.12, z), 0.12, seg=8, rings=6)
            bx("Brass", (x + sx * 0.36, 7.12, z), (0.7, 0.06, 0.06), 0.0)
        for side, z_edge in ((-1, z0 - 0.35), (1, z1 + 0.35)):
            for k in range(4):  # Falten
                zf = z_edge - side * 0.0 + side * 0.0 + (k - 1.5) * 0.3 * (-side) * -1
                off = 0.08 if k % 2 else -0.08
                # endet ueber Fensterbank und Arbeitsplatte (sonst ragt er in die Schraenke)
                bx("Fabric_Curtain", (x + sx * off, 5.47, zf), (0.17, 3.2 - 0.15 * (k % 2), 0.31), 0.07, 2)

            for k in range(5):  # Falten: duenn, wellig, nach unten breiter
                zf = z_edge + side * (k - 2) * 0.2
                off = 0.07 * (1 if k % 2 else -1)
                for seg_i in range(2):  # drei Abschnitte -> Wellenform
                    y0 = 5.4 - seg_i * 1.8 + 0.9
                    wob = 0.05 * (1 if (k + seg_i) % 2 else -1)
                    bx("Fabric_Curtain", (x + sx * (off + wob), y0 - 0.6, zf),
                       (0.08, 1.85, 0.2 + 0.04 * seg_i), 0.03, 2)
                b.torus("Brass", (x, 7.12, zf), 0.1, 0.022, axis="z", seg=10, ring=4,
                        rot=ry(90) @ Matrix())
            bx("Fabric_Curtain", (x, 4.95, z_edge), (0.26, 0.2, 1.4), 0.08, 2)  # Raffung
            bx("Brass", (x - sx * 0.12, 4.0, z_edge - side * 0.4), (0.07, 0.07, 0.07), 0.0)

    for z0, z1 in LEFT_WINDOWS:
        curtains(-1, z0, z1)
    for z0, z1 in RIGHT_WINDOWS:
        curtains(1, z0, z1)

    # Deckenlampen (Gehaeuse umschliesst Linse, nichts liegt buendig) ------------------
    for z in (-8, 3, 13):
        bx("Trim_Dark", (0, H - 0.1, z), (2.2, 0.18, 2.2), 0.06, 2)
        bx("Light_Ceiling", (0, H - 0.22, z), (1.7, 0.14, 1.7), 0.05, 2)

    # Dachluke / Lueftung ----------------------------------------------------------------
    bx("Trim_Dark", (0, H - 0.1, -2.0), (2.3, 0.18, 2.3), 0.06, 2)
    for k in range(-3, 4):
        bx("Chrome", (k * 0.28, H - 0.19, -2.0), (0.1, 0.1, 1.8), 0.02, 2)
    bx("Plate", (0, H - 0.2, -2.0), (0.9, 0.06, 0.06), 0)

    # Rauchmelder, Feuerloescher, Thermostat, Steckdosen ----------------------------------------
    b.cyl("Plate", (-3.0, H - 0.08, 6.2), 0.4, 0.14, axis="y", seg=16)
    b.cyl("Trim_Dark", (-3.0, H - 0.17, 6.2), 0.11, 0.06, axis="y", seg=10)
    b.cyl("Light_Amber", (-2.65, H - 0.17, 6.2), 0.045, 0.06, axis="y", seg=8)
    # Feuerloescher an der Wand neben der Tuer (Wandhalter, rot)
    fx, fz = IX - 0.35, -1.9
    b.cyl("Barrel_Red", (fx, 2.1, fz), 0.28, 1.4, axis="y", seg=14)
    b.sphere("Barrel_Red", (fx, 2.78, fz), 0.28, scale=(1, 0.7, 1), seg=14, rings=6)
    b.cyl("Chrome", (fx, 3.0, fz), 0.1, 0.18, axis="y", seg=8)
    bx("Trim_Dark", (fx - 0.12, 2.9, fz), (0.1, 0.4, 0.12), 0.03)
    for y in (1.6, 2.5):
        bx("Trim_Dark", (IX - 0.15, y, fz), (0.36, 0.1, 0.7), 0.03)
    for sx, z, y in ((-1, 6.0, 1.6), (1, 12.0, 1.6), (-1, -10.2, 1.3), (1, 9.0, 1.4)):
        dx_("Plate", sx * (IX - 0.06), y, z, 0.5, 0.34, -sx, 0.05, 0.05, 0.02)
        for dzz in (-0.07, 0.07):
            dx_("Trim_Dark", sx * (IX - 0.06) - sx * 0.05, y + 0.05, z + dzz, 0.12, 0.05, -sx, 0.04, 0.04)
    # Thermostat und Kasten neben der Trennwand
    dx_("Plate", IX - 0.06, 4.6, 10.5, 0.55, 0.55, -1, 0.07, 0.05, 0.05)
    dx_("Light_Amber", IX - 0.06 - 0.07, 4.6, 10.5, 0.2, 0.3, -1, 0.04, 0.04)

    # =========================================================== FAHRERHAUS
    # Armaturenbrett: Korpus, abgeschraegte Oberseite, Instrumentenhaube
    bx("Dash", (0, 1.55, -15.5), (2 * IX - 0.2, 3.1, 2.0), 0.3, 3)
    bx("Dash", (0, 3.3, -15.85), (2 * IX - 0.5, 0.5, 1.7), 0.2, 3, rx(-12))
    bx("Dash", (-2.8, 3.62, -15.0), (3.2, 0.55, 1.1), 0.22, 3, rx(-8))  # Instrumentenhaube
    # Radiogehaeuse mit Display, Reglern und Klappe
    bx("Trim_Dark", (0.2, 2.3, -14.45), (2.0, 0.85, 0.12), 0.06, 2)
    dz("Light_Amber", 0.2, 2.45, -14.51, 0.8, 0.22, 1, 0.05, 0.04)
    for k in (-0.75, 0.75):
        b.cyl("Chrome", (0.2 + k, 2.15, -14.5), 0.1, 0.12, axis="z", seg=10)
    for k in range(4):
        dz("Chrome", -0.15 + k * 0.28, 2.15, -14.51, 0.14, 0.1, 1, 0.05, 0.04)
    # Lueftungsduesen
    for sx in (-1, 1):
        bx("Trim_Dark", (sx * 4.7, 2.75, -14.5), (0.9, 0.5, 0.14), 0.05, 2)
        for k in range(4):
            dz("Chrome", sx * 4.7, 2.6 + k * 0.1, -14.57, 0.74, 0.03, 1, 0.04, 0.04)
    # Handschuhfach
    bx("Trim_Dark", (2.9, 1.9, -14.45), (2.3, 1.1, 0.14), 0.07, 2)
    dz("Chrome", 2.9, 2.2, -14.52, 0.5, 0.1, 1, 0.05, 0.04, 0.02)
    # Instrumente links: Tacho und Drehzahl. Nur Gehaeuse und Ring: Zifferblatt,
    # Zahlen und Nadeln zeichnet das Spiel (client/Controllers/Cockpit), damit sie sich bewegen.
    for cx_ in (-3.15, -2.45):
        b.cyl("Trim_Dark", (cx_, 3.55, -14.55), 0.4, 0.16, axis="z", seg=24)
        b.cyl("Trim_Dark", (cx_, 3.55, -14.47), 0.34, 0.04, axis="z", seg=24)
        b.torus("Chrome", (cx_, 3.55, -14.45), 0.37, 0.04, axis="z", seg=24, ring=6)
    # Lenkrad (38 Grad geneigt) mit Speichen und Hupenpolster. Eigene Gruppen
    # (*_Steer): das Spiel dreht sie um die Lenksaeule (Motor6D "SteerMotor").
    tilt = rx(-38)
    sw = Vector((-2.8, 3.9, -13.95))
    b.torus("Dash_Steer", tuple(sw), 0.92, 0.12, axis="z", seg=40, ring=8, rot=tilt)
    b.torus("Rubber_Steer", tuple(sw), 0.92, 0.135, axis="z", seg=40, ring=6, rot=tilt)
    for k in range(3):
        rot = tilt @ rz(90 + k * 120)
        off = rot @ Vector((0.46, 0, 0))
        bx("Dash_Steer", tuple(sw + off), (0.9, 0.13, 0.1), 0.03, 2, rot)
    b.cyl("Chrome_Steer", tuple(sw), 0.26, 0.16, axis="z", seg=16, rot=tilt)
    b.cyl("Trim_Dark_Steer", tuple(sw + tilt @ Vector((0, 0, -0.06))), 0.2, 0.1, axis="z", seg=16, rot=tilt)
    b.cyl("Dash", (-2.8, 3.1, -14.75), 0.2, 1.6, axis="z", seg=12, rot=tilt)
    b.cyl("Trim_Dark", (-2.8, 3.25, -14.6), 0.27, 0.5, axis="z", seg=12, rot=tilt)
    # Schalthebel und Handbremse
    b.cyl("Chrome", (-0.75, 1.5, -13.4), 0.055, 1.7, axis="y", seg=8, rot=rx(-12))
    b.sphere("Trim_Dark", (-0.7, 2.35, -13.55), 0.19, seg=12, rings=8)
    b.cyl("Rubber", (-0.78, 1.0, -13.35), 0.3, 0.34, axis="y", seg=12, radius2=0.2)
    b.cyl("Chrome", (0.9, 1.05, -13.2), 0.06, 1.4, axis="y", seg=8, rot=rx(25))
    b.cyl("Trim_Dark", (0.9, 1.7, -13.7), 0.1, 0.5, axis="z", seg=8, rot=rx(25))
    # Rueckspiegel an der Scheibe, Sonnenblenden
    b.cyl("Chrome", (0, 7.7, -16.0), 0.04, 0.55, axis="y", seg=6)
    bx("Trim_Dark", (0, 7.2, -15.85), (1.2, 0.46, 0.2), 0.08, 2)
    dz("Chrome", 0, 7.2, -15.75, 1.0, 0.32, 1, 0.05, 0.04, 0.03)
    for sx in (-1, 1):
        bx("Fabric_Bed", (sx * 2.8, 8.25, -15.2), (2.0, 0.14, 1.0), 0.06, 2, rx(8))
        b.cyl("Chrome", (sx * 3.8, 8.6, -15.7), 0.04, 0.6, axis="y", seg=6)
    # Wackelfigur, Becher, Zettel, Karte
    b.cyl("Kitchen_Metal", (1.4, 3.68, -15.0), 0.11, 0.18, axis="y", seg=10)
    b.sphere("Light_Amber", (1.4, 3.95, -15.0), 0.17, seg=10, rings=6)
    b.cyl("Kitchen_Metal", (-0.9, 3.7, -15.55), 0.2, 0.46, axis="y", seg=14, radius2=0.17)
    b.cyl("Plate", (-0.9, 3.97, -15.55), 0.15, 0.06, axis="y", seg=12)
    b.torus("Kitchen_Metal", (-0.6, 3.75, -15.55), 0.1, 0.035, axis="x", seg=10, ring=4)
    dy("Plate", 3.0, 3.45, -15.4, 1.5, 1.0, 1, 0.06, 0.05)  # Karte auf der Ablage
    dy("Rust", 3.4, 3.51, -15.5, 0.35, 0.35, 1, 0.045, 0.01)

    def captain_chair(x):
        z = -12.5
        b.cyl("Trim_Dark", (x, 0.38, z), 0.55, 0.64, axis="y", seg=14, radius2=0.35)
        b.cyl("Chrome", (x, 0.82, z), 0.22, 0.4, axis="y", seg=12)
        bx("Trim_Dark", (x, 1.05, z), (2.5, 0.28, 2.5), 0.1, 2)
        bx("Fabric_Seat", (x, 1.65, z), (2.6, 0.72, 2.6), 0.25, 3)
        for s in (-1, 1):  # Seitenwangen
            bx("Fabric_Seat", (x + s * 1.1, 1.97, z), (0.5, 0.45, 2.4), 0.16, 3)
        dy("Trim_Dark", x, 2.0, z, 0.06, 2.3, 1, 0.04, 0.03)  # Naht in der Mitte
        bx("Fabric_Seat", (x, 3.45, -11.15), (2.5, 3.2, 0.7), 0.26, 3, rx(-6))
        for k in (-0.62, 0.62):  # gesteppte Kanaele
            dz("Trim_Dark", x + k, 3.45, -10.76, 0.06, 2.7, 1, 0.04, 0.03)
        bx("Fabric_Seat", (x, 5.3, -11.05), (1.7, 1.0, 0.55), 0.22, 3, rx(-6))  # Kopfstuetze
        for k in (-0.5, 0.5):
            b.cyl("Chrome", (x + k, 4.75, -11.1), 0.05, 0.6, axis="y", seg=6)
        for s in (-1, 1):  # Armlehnen
            bx("Trim_Dark", (x + s * 1.5, 2.45, -12.0), (0.26, 0.2, 1.7), 0.05, 2)
            bx("Fabric_Seat", (x + s * 1.5, 2.65, -12.0), (0.34, 0.2, 1.6), 0.08, 2)
            bx("Trim_Dark", (x + s * 1.5, 2.1, -11.6), (0.2, 0.7, 0.3), 0.04, 2)
        # Sicherheitsgurt
        b.tube("Rubber", [(x - 0.9, 5.4, -11.0), (x - 0.4, 4.2, -10.7), (x + 0.5, 3.0, -10.7), (x + 1.2, 2.3, -11.2)], 0.05, seg=4)
        bx("Chrome", (x + 1.25, 2.35, -11.9), (0.14, 0.34, 0.28), 0.04, 2)

    captain_chair(-2.8)
    captain_chair(2.8)

    # Kuehlbox mit Verschluessen und Thermoskanne zwischen den Sitzen
    bx("Fridge", (0, 0.7, -12.6), (1.4, 1.24, 1.0), 0.1, 3)
    bx("Trim_Dark", (0, 1.37, -12.6), (1.5, 0.14, 1.1), 0.05, 2)
    for s in (-1, 1):
        bx("Chrome", (s * 0.45, 1.04, -12.07), (0.22, 0.3, 0.07), 0.02, 1)
    b.lathe("Kitchen_Metal", (0.05, 1.45, -12.6), [(0.0, -0.04), (0.17, -0.02), (0.18, 0.0), (0.18, 0.62), (0.13, 0.7), (0.0, 0.7)], axis="y", seg=14, rot=Matrix())

    # ============================================================ SITZECKE
    def bench(z, back_z, face):
        x = -4.1
        bx("Wood", (x, 0.82, z), (2.5, 1.6, 2.6), 0.04, 2)  # Truhe
        bx("Wood_Dark", (x + 1.25, 0.8, z), (0.06, 1.3, 2.3), 0.02, 2)  # Fuellung vorn
        dx_("Wood_Dark", x + 1.25, 1.45, z, 0.07, 2.1, 1, 0.05, 0.03)
        bx("Brass", (x + 1.31, 0.85, z), (0.08, 0.5, 0.08), 0.03, 2)
        bx("Fabric_Seat", (x, 1.98, z), (2.46, 0.5, 2.5), 0.2, 3)  # Sitzpolster
        bx("Fabric_Seat", (x + 0.62, 2.25, z), (1.1, 0.22, 2.3), 0.1, 3)
        bx("Fabric_Seat", (x - 0.62, 2.25, z), (1.1, 0.22, 2.3), 0.1, 3)
        bx("Fabric_Seat", (x, 3.62, back_z), (2.46, 3.0, 0.62), 0.22, 3, rx(face * 5))
        for k in (-0.62, 0.62):
            dz("Trim_Dark", x + k, 3.6, back_z - face * 0.35, 0.05, 2.6, -face, 0.04, 0.03)
        for k in (-0.65, 0.65):  # Knoepfe
            for yy in (2.9, 3.9):
                b.sphere("Trim_Dark", (x + k, yy, back_z - face * 0.33), 0.07, seg=6, rings=4)

    bench(-8.5, -10.0, 1)
    bench(-4.1, -2.6, -1)
    # Kissen
    bx("Fabric_Blanket", (-4.7, 2.6, -9.3), (0.8, 0.8, 0.28), 0.12, 3, ry(18) @ rx(-70))
    bx("Rug_Red", (-3.5, 2.6, -3.5), (0.8, 0.8, 0.28), 0.12, 3, ry(-20) @ rx(70))

    # Tisch
    tz = -6.3
    bx("Wood", (-4.0, 3.15, tz), (3.0, 0.22, 2.3), 0.08, 3)
    bx("Wood_Dark", (-4.0, 2.97, tz), (2.6, 0.2, 1.9), 0.04, 2)  # Zarge
    dy("Wood_Dark", -4.0, 3.26, tz, 2.5, 1.8, 1, 0.05, 0.03, 0.02)  # Einlage
    b.cyl("Chrome", (-4.0, 1.5, tz), 0.14, 3.0, axis="y", seg=12)
    b.cyl("Chrome", (-4.0, 0.18, tz), 0.7, 0.14, axis="y", seg=20, radius2=0.5)
    b.cyl("Trim_Dark", (-4.0, 0.1, tz), 0.76, 0.1, axis="y", seg=20)
    # Tasse mit Henkel, Buch, Taschenlampe, Teller mit Brot
    b.lathe("Fridge", (-3.35, 3.32, tz + 0.5), [(0, 0), (0.17, 0.0), (0.2, 0.04), (0.21, 0.4), (0.18, 0.42), (0.0, 0.34)], axis="y", seg=14)
    # Henkel steht seitlich ab (Ring in der x-y-Ebene, innen leicht in der Wand)
    b.torus("Fridge", (-3.35 + 0.21 + 0.07, 3.53, tz + 0.5), 0.1, 0.03, axis="z", seg=10, ring=4)
    bx("Wood_Dark", (-4.6, 3.34, tz - 0.4), (0.9, 0.12, 1.2), 0.03, 2, ry(-12))
    bx("Plate", (-4.6, 3.36, tz - 0.4), (0.78, 0.07, 1.08), 0.02, 1, ry(-12))
    b.cyl("Trim_Dark", (-4.8, 3.42, tz + 0.55), 0.09, 0.62, axis="z", seg=10)
    b.cyl("Chrome", (-4.8, 3.42, tz + 0.18), 0.12, 0.1, axis="z", seg=10)
    b.cyl("Plate", (-3.3, 3.31, tz - 0.55), 0.46, 0.06, axis="y", seg=20)
    b.sphere("Rust", (-3.3, 3.43, tz - 0.55), 0.26, scale=(1.2, 0.7, 0.9), seg=10, rings=6)

    # Haengelampe
    b.cyl("Trim_Dark", (-4.0, 8.0, tz), 0.025, 2.0, axis="y", seg=4)
    b.lathe("Trim_Dark", (-4.0, 6.55, tz), [(0.0, 0.0), (0.24, 0.0), (0.7, 0.28), (0.66, 0.34), (0.2, 0.08), (0.0, 0.08)], axis="y", seg=20)
    b.sphere("Light_Amber", (-4.0, 6.5, tz), 0.23, seg=12, rings=8)

    # Lichterkette (zwischen den Deckenbalken, haengt durch)
    pts = []
    for i in range(11):
        t = i / 10
        pts.append((-5.1 + 10.2 * t, H - 0.7 - 0.55 * math.sin(math.pi * t), -9.0))
    b.tube("Trim_Dark", pts, 0.022, seg=4)
    for p in pts[1:-1]:
        b.sphere("Light_Amber", (p[0], p[1] - 0.15, p[2]), 0.1, seg=8, rings=5)

    # Bilder an der Trennwand (Wohnseite z = 8.8)
    for x, y, w_, h_, mot in ((-3.6, 5.4, 1.4, 1.0, 1), (3.4, 5.9, 1.0, 1.3, 2)):
        bx("Wood_Dark", (x, y, 8.8 - 0.06), (w_ + 0.3, h_ + 0.3, 0.14), 0.04, 2)
        dz("Plate", x, y, 8.8 - 0.13, w_, h_, -1, 0.05, 0.03)
        if mot == 1:
            dz("Plant_Green", x - 0.2, y - 0.15, 8.8 - 0.18, 0.9, 0.35, -1, 0.04, 0.02)
            dz("Rust", x + 0.3, y + 0.2, 8.8 - 0.18, 0.4, 0.3, -1, 0.04, 0.02)
        else:
            dz("Book_Red", x, y - 0.1, 8.8 - 0.18, 0.7, 0.8, -1, 0.04, 0.02)
    b.cyl("Plate", (3.4, 3.4, 8.8 - 0.1), 0.42, 0.1, axis="z", seg=24)
    b.torus("Trim_Dark", (3.4, 3.4, 8.8 - 0.14), 0.46, 0.05, axis="z", seg=24, ring=5)
    bx("Trim_Dark", (3.4 + 0.1, 3.5, 8.8 - 0.22), (0.2, 0.025, 0.03), 0, 1, rz(25))  # Zeiger
    bx("Trim_Dark", (3.4, 3.45, 8.8 - 0.22), (0.03, 0.3, 0.03), 0, 1, rz(-12))

    # ================================================================ KUECHE
    kx = IX - 1.3 - 0.0

    def cabinet(tag, xc, depth, z0, z1, y0, y1, face, doors):
        t = 0.12
        xf = xc + face * depth / 2
        zc, ln = (z0 + z1) / 2, z1 - z0
        yb = y0 + 0.06
        hh = y1 - yb
        yc = (yb + y1) / 2
        bx("Wood", (xc - face * (depth / 2 - t / 2), yc, zc), (t, hh, ln), 0)
        bx("Wood", (xc, yb + 0.18, zc), (depth, 0.3, ln), 0)
        bx("Wood", (xc, y1 - t / 2, zc), (depth, t, ln), 0)
        for z in (z0 + t / 2, z1 - t / 2):
            bx("Wood", (xc, yc, z), (depth, hh, t), 0)
        bx("Wood_Inner", (xc - face * (depth / 2 - t - 0.02), yc, zc), (0.06, hh - 0.46, ln - 0.3), 0)
        bx("Wood_Inner", (xc, yb + 0.37, zc), (depth - 0.3, 0.06, ln - 0.3), 0)
        bx("Wood_Inner", (xc + face * 0.02, yc + 0.2, zc), (depth - 0.34, 0.1, ln - 0.3), 0)  # Zwischenboden
        for k in range(1, doors):  # Zwischenwaende
            bx("Wood", (xc + face * 0.08, yc, z0 + k * ln / doors), (depth - 0.16, hh, 0.1), 0)
        # Sockel vorn (Fussleiste)
        bx("Trim_Dark", (xf - face * 0.16, yb + 0.14, zc), (0.08, 0.34, ln), 0.0)
        dw = ln / doors
        for k in range(doors):
            dzc = z0 + dw * (k + 0.5)
            d = "CabDoor_%s%d" % (tag, k + 1)
            dh = hh - 0.62
            dyc = yb + 0.5 + dh / 2
            bx(d, (xf + face * 0.03, dyc, dzc), (0.08, dh, dw - 0.14), 0.035, 3)
            # erhabene Fuellung und Rahmen (gleiches Objekt, kein Flackern: je 0.04 hoeher)
            bx(d, (xf + face * 0.075, dyc, dzc), (0.06, dh - 0.55, dw - 0.7), 0.03, 2)
            hz = dzc + dw / 2 - 0.5
            h = "CabHandle_%s%d" % (tag, k + 1)
            hx = xf + face * 0.2
            bx(h, (hx, dyc + dh / 2 - 0.7, hz), (0.08, 0.7, 0.09), 0.03, 2)
            for yy in (-0.28, 0.28):
                bx(h, (xf + face * 0.115, dyc + dh / 2 - 0.7 + yy, hz), (0.14, 0.08, 0.08), 0.02, 1)
            # Vorraete (nur bei offener Tuer zu sehen)
            b.cyl("Kitchen_Metal", (xc - face * 0.4, yb + 0.69, dzc - 0.4), 0.22, 0.6, axis="y", seg=12)
            b.cyl("Chrome", (xc - face * 0.4, yb + 1.02, dzc - 0.4), 0.2, 0.06, axis="y", seg=12)
            bx("Book_Red" if k % 2 else "Book_Green", (xc - face * 0.3, yb + 0.78, dzc + 0.35), (0.7, 0.8, 0.45), 0.04, 2)
            b.cyl("Glass", (xc - face * 0.4, yc + 0.78, dzc), 0.18, 0.7, axis="y", seg=12)
            bx("Plate", (xc - face * 0.3, yc + 0.35, dzc + 0.3), (0.6, 0.14, 0.7), 0.03, 2)

    cabinet("R", kx, 2.6, -1.0, 7.8, 0.0, 3.5, -1, 4)
    # Arbeitsplatte mit Ausschnitt fuer Spuele (Platten rundherum)
    top_y = 3.58
    cz0, cz1 = -1.06, 7.86
    sink = (0.6, 1.0)  # z-Mitte, Halbbreite
    sx0, sx1 = sink[0] - 0.85, sink[0] + 0.85
    cw = 2.9
    cc = kx + 0.0
    bx("Trim_Dark", (cc, top_y, (cz0 + sx0) / 2), (cw, 0.24, sx0 - cz0), 0.04, 2)
    bx("Trim_Dark", (cc, top_y, (sx1 + cz1) / 2), (cw, 0.24, cz1 - sx1), 0.04, 2)
    for xs in (-1, 1):
        bx("Trim_Dark", (cc + xs * (cw / 2 - 0.45), top_y, (sx0 + sx1) / 2), (0.9, 0.24, sx1 - sx0 + 0.02), 0.03, 2)
    # Spuelbecken: Wannenwaende und Boden (Boden 0.06 ueber dem Schrankdeckel)
    bx("Kitchen_Metal", (cc, 3.54, sink[0]), (1.6, 0.06, 1.5), 0.02, 1)
    for s in (-1, 1):
        bx("Kitchen_Metal", (cc + s * 0.78, 3.6, sink[0]), (0.07, 0.34, 1.62), 0.0)
        bx("Kitchen_Metal", (cc, 3.6, sink[0] + s * 0.78), (1.6, 0.34, 0.07), 0.0)
    b.cyl("Trim_Dark", (cc, 3.58, sink[0]), 0.1, 0.05, axis="y", seg=10)
    bx("Kitchen_Metal", (cc, 3.74, sink[0] - 0.9), (1.9, 0.04, 0.06), 0.0)
    # Wasserhahn
    bx("Chrome", (cc + 1.0, 3.9, sink[0]), (0.18, 0.5, 0.18), 0.05, 2)
    b.tube("Chrome", [(cc + 1.0, 4.1, sink[0]), (cc + 1.0, 4.55, sink[0]), (cc + 0.7, 4.7, sink[0]), (cc + 0.4, 4.55, sink[0]), (cc + 0.4, 4.35, sink[0])], 0.06, seg=8)
    bx("Chrome", (cc + 1.0, 4.4, sink[0] + 0.28), (0.1, 0.1, 0.26), 0.03, 2)
    # Abtropffeld mit Geschirr
    for k in range(5):
        bx("Kitchen_Metal", (cc - 0.4 + k * 0.2, 3.75, 2.0), (0.04, 0.06, 1.3), 0.0)
    for k in range(3):
        b.cyl("Plate", (cc - 0.2 + k * 0.25, 3.98, 2.0), 0.36, 0.045, axis="x", seg=18, rot=ry(0) @ Matrix())
    # Herd: Kochfeld, Brennerringe, Roste, Knebel
    hz = 4.0
    bx("Kitchen_Metal", (cc, 3.74, hz), (2.1, 0.07, 2.1), 0.08, 2)
    for dx, dzz in ((-0.5, -0.5), (0.5, -0.5), (-0.5, 0.5), (0.5, 0.5)):
        b.cyl("Trim_Dark", (cc + dx, 3.8, hz + dzz), 0.3, 0.08, axis="y", seg=16)
        b.torus("Kitchen_Metal", (cc + dx, 3.9, hz + dzz), 0.2, 0.035, axis="y", seg=14, ring=4)
    for dzz in (-0.5, 0.5):
        bx("Trim_Dark", (cc, 3.93, hz + dzz), (1.7, 0.06, 0.06), 0.0)
    for dx in (-0.5, 0.5):
        bx("Trim_Dark", (cc + dx, 3.93, hz), (0.06, 0.06, 1.7), 0.0)
    for k in range(4):
        b.cyl("Chrome", (cc - 1.05 + 0.0, 3.55, hz - 0.75 + k * 0.5), 0.08, 0.14, axis="x", seg=8)
    b.cyl("Kitchen_Metal", (cc - 0.5, 4.2, hz - 0.5), 0.3, 0.5, axis="y", seg=16)  # Topf
    b.cyl("Trim_Dark", (cc - 0.5, 4.5, hz - 0.5), 0.32, 0.06, axis="y", seg=16)
    b.torus("Trim_Dark", (cc - 0.5, 4.2, hz - 0.5 - 0.35), 0.06, 0.03, axis="x", seg=8, ring=4)
    b.lathe("Kitchen_Metal", (cc + 0.5, 3.96, hz + 0.5), [(0, 0), (0.28, 0.0), (0.3, 0.05), (0.2, 0.5), (0.1, 0.6), (0.0, 0.64)], axis="y", seg=14)  # Kessel
    b.tube("Trim_Dark", [(cc + 0.3, 4.55, hz + 0.5), (cc + 0.5, 4.7, hz + 0.5), (cc + 0.7, 4.55, hz + 0.5)], 0.03, seg=4)
    # Arbeitsflaeche: Brotkasten, Schneidebrett, Messerblock, Toaster, Gewuerze
    bx("Wood_Dark", (cc + 0.2, 4.2, 6.65), (1.5, 1.0, 1.7), 0.18, 3)
    bx("Wood", (cc + 0.2, 4.4, 6.65 - 0.87), (1.1, 0.5, 0.05), 0.02, 1)
    dy("Wood", cc - 0.5, 3.7, 5.4, 1.1, 1.5, 1, 0.07, 0.05, 0.03)
    bx("Wood_Dark", (cc - 0.5, 3.96, 5.5), (0.25, 0.4, 0.5), 0.05, 2, rz(0))
    bx("Trim_Dark", (cc + 0.1, 3.92, 5.0), (0.16, 0.7, 0.4), 0.05, 2)
    for k in range(3):
        bx("Trim_Dark", (cc + 0.1, 4.3, 4.88 + k * 0.12), (0.1, 0.25, 0.05), 0.0)
    bx("Kitchen_Metal", (cc + 0.9, 4.05, 5.2), (0.7, 0.55, 0.9), 0.1, 3)
    for k in (-0.2, 0.2):
        bx("Trim_Dark", (cc + 0.9, 4.33, 5.2 + k), (0.5, 0.03, 0.08), 0, 1)
    # Flaschen und Dosen
    for i, (z, r, h, g) in enumerate(((-0.55, 0.14, 0.9, "Glass"), (-0.2, 0.12, 0.6, "Kitchen_Metal"), (0.0, 0.16, 0.45, "Book_Red"))):
        b.cyl(g, (cc + 1.0, 3.7 + h / 2, 2.8 + z + 0.0), r, h, axis="y", seg=12)
        if i == 0:
            b.cyl("Kitchen_Metal", (cc + 1.0, 3.7 + h + 0.1, 2.25), 0.07, 0.2, axis="y", seg=8)
    # Rueckwand-Fliesen (Fugen dunkel, Fliesen proud), Fensterbereich bleibt frei
    for z0, z1 in ((-1.0, -0.15), (4.25, 7.8)):
        dx_("Trim_Dark", IX - 0.0, 4.45, (z0 + z1) / 2, 1.5, z1 - z0, -1, 0.04, 0.05)
        z = z0
        while z < z1 - 0.2:
            for row in range(3):
                zz = z + (0.4 if row % 2 else 0.0)
                if zz + 0.7 > z1 + 0.05:
                    continue
                dx_("Plate", IX - 0.0 - 0.04, 3.95 + row * 0.5, zz + 0.4, 0.44, 0.76, -1, 0.04, 0.03, 0.01)
            z += 0.8
    # Dunstabzugshaube mit Lampe + Schalter
    bx("Chrome", (cc, 5.35, hz), (2.2, 0.28, 2.2), 0.08, 3)
    bx("Chrome", (cc, 6.35, hz), (0.8, 1.8, 0.8), 0.05, 2)
    bx("Trim_Dark", (cc, 5.17, hz), (1.8, 0.05, 1.8), 0.04, 2)
    for dzz in (-0.45, 0.45):
        bx("Light_Amber", (cc, 5.14, hz + dzz), (0.28, 0.05, 0.28), 0.03, 1)
    # Gewuerzregal an der Seite
    bx("Wood_Dark", (kx - 1.12, 4.3, 1.1), (0.34, 0.07, 2.2), 0.02, 1)
    for k in range(5):
        g = ("Fabric_Blanket", "Rust", "Plate", "Book_Green", "Book_Red")[k]
        b.cyl(g, (kx - 1.12, 4.55, 0.25 + k * 0.42), 0.12, 0.38, axis="y", seg=10)
        b.cyl("Trim_Dark", (kx - 1.12, 4.78, 0.25 + k * 0.42), 0.12, 0.05, axis="y", seg=10)
    # Geschirrtuch am Griff, Bratpfanne an Haken
    bx("Fabric_Curtain", (kx - 1.43, 2.75, -0.2), (0.05, 1.0, 0.55), 0.02, 1)
    b.cyl("Kitchen_Metal", (IX - 0.2, 5.4, 6.9), 0.55, 0.06, axis="x", seg=24)
    b.cyl("Trim_Dark", (IX - 0.35, 5.4, 6.9), 0.5, 0.06, axis="x", seg=24)
    bx("Trim_Dark", (IX - 0.35, 4.55, 6.9), (0.08, 0.7, 0.14), 0.02, 1)
    # Kuehlschrank links neben dem Durchgang (an der Rueckwand der Kueche)
    fz = 8.15
    bx("Fridge", (kx + 0.1, 2.5, fz), (2.4, 5.0, 1.3), 0.12, 3)
    dx_("Trim_Dark", kx - 1.1, 3.95, fz, 0.06, 1.2, -1, 0.04, 0.04)
    bx("Chrome", (kx - 1.28, 3.4, fz - 0.4), (0.1, 1.0, 0.1), 0.04, 2)
    bx("Chrome", (kx - 1.28, 4.4, fz - 0.4), (0.1, 0.9, 0.1), 0.04, 2)
    # (Kuehlschrank steht an der Trennwand, dort ist Platz: Kueche reicht bis z 7.8)

    # Schraenke links
    cx = -(IX - 1.2)
    cabinet("L", cx, 2.4, 1.0, 8.0, 0.0, 3.6, 1, 3)
    bx("Trim_Dark", (cx + 0.05, 3.76, 4.5), (2.6, 0.24, 7.2), 0.04, 2)
    # Dinge auf der Arbeitsflaeche: Radio, Kaffeemaschine, Lampe
    bx("Fridge", (cx - 0.3, 4.05, 6.6), (0.9, 0.7, 0.8), 0.1, 3)
    dx_("Trim_Dark", cx - 0.3 + 0.45, 4.1, 6.6, 0.25, 0.5, 1, 0.04, 0.04)
    b.cyl("Chrome", (cx - 0.3, 4.55, 6.6), 0.08, 0.3, axis="y", seg=8)
    b.cyl("Kitchen_Metal", (cx + 0.5, 3.95, 2.0), 0.3, 0.4, axis="y", seg=14, radius2=0.2)
    b.sphere("Light_Amber", (cx + 0.5, 4.3, 2.0), 0.22, seg=10, rings=6)

    # Haengeschraenke mit Tueren, Griffen, LED-Streifen
    for sxw, zc_, ln in ((-1, 4.5, 7.0), (1, 2.0, 6.0)):
        x = sxw * (IX - 1.0)
        bx("Wood", (x + sxw * 0.03, 8.0, zc_), (2.1, 2.0, ln), 0.05, 3)
        inner = -sxw
        n = max(2, int(ln // 2.0))
        pitch = ln / n
        for k in range(n):
            z = zc_ - ln / 2 + pitch * (k + 0.5)
            dx_("Wood_Dark", x + inner * 1.05, 8.0, z, 1.7, pitch - 0.18, inner, 0.05, 0.05, 0.03)
            dx_("Wood", x + inner * 1.05 + inner * 0.05, 8.0, z, 1.2, pitch - 0.7, inner, 0.04, 0.0, 0.02)
            bx("Brass", (x + inner * 1.2, 7.55, z + pitch / 2 - 0.45), (0.1, 0.5, 0.09), 0.03, 2)
        bx("Light_Amber", (x + inner * 0.3, 6.93, zc_), (0.5, 0.05, ln - 0.8), 0.02, 1)

    # =================================================== TRENNWAND / DURCHGANG
    gap = 3.4
    side_len = (2 * IX - gap) / 2
    for s in (-1, 1):
        bx("Wood", (s * (gap / 2 + side_len / 2), H / 2, 9.0), (side_len + 0.06, H, 0.4), 0.0)
        # Sockel/Fuellung
        for zf in (8.78, 9.22):
            fzf = -1 if zf < 9 else 1
            dz("Wood_Dark", s * (gap / 2 + side_len / 2), 4.4, zf + fzf * 0.0 + (0.0), side_len - 0.8, H - 1.8, fzf, 0.05, 0.03, 0.02)
        for zf, fzf in ((8.8, -1), (9.2, 1)):
            bx("Wood", (s * (gap / 2 + 0.14), H / 2 - 0.4, zf + fzf * 0.05), (0.32, H - 0.8, 0.14), 0.04, 2)
    bx("Wood", (0, (7.5 + H) / 2, 9.0), (gap + 0.3, H - 7.5, 0.4), 0.0)
    bx("Wood", (0, 7.55, 9.0), (gap + 0.4, 0.22, 0.62), 0.05, 2)  # Sturz
    # Vorhang im Durchgang (zur Seite gerafft)
    for k in range(5):
        bx("Fabric_Curtain", (-1.3 + (0.06 if k % 2 else -0.06), 4.0, 8.65 - 0.0), (0.3, 6.6, 0.16), 0.07, 2)
        bx("Fabric_Curtain", (-1.3 + k * 0.28 - 0.56, 4.0, 8.62 + (0.07 if k % 2 else 0)), (0.3, 6.6 - 0.12 * (k % 2), 0.16), 0.07, 2)
    b.cyl("Brass", (0, 7.55, 8.55), 0.05, 3.6, axis="x", seg=8)
    bx("Fabric_Curtain", (-0.95, 3.7, 8.6), (1.7, 0.18, 0.2), 0.07, 2)
    # Handabdruck + Kratzer (Horror) an der Trennwand
    dz("Rust", 2.2, 3.3, 8.8, 0.4, 0.5, -1, 0.05, 0.03, 0.02)
    for k in range(4):
        dz("Rust", 2.04 + k * 0.1, 3.7 + (0.07 if k in (1, 2) else 0), 8.8, 0.07, 0.32, -1, 0.05, 0.03, 0.01)
    dz("Rust", 2.05, 3.05, 8.8, 0.35, 0.12, -1, 0.05, 0.03, 0.03)

    # Regale an der Trennwand: Buecher, Glaeser, Pflanze
    def shelf(x0):
        bx("Wood", (x0, 3.95, 8.45), (2.4, 0.14, 0.62), 0.03, 2)
        for s in (-1, 1):
            bx("Wood_Dark", (x0 + s * 1.0, 3.6, 8.5), (0.12, 0.62, 0.5), 0.02, 1)
        cols = ["Book_Red", "Book_Green", "Fabric_Blanket", "Wood_Dark", "Rug_Cream", "Rust"]
        for k in range(7):
            h = rng.uniform(0.6, 0.9)
            bx(rng.choice(cols), (x0 - 0.95 + k * 0.24, 4.02 + h / 2, 8.4), (0.2, h, 0.44), 0.02, 1,
               rz(rng.uniform(-3, 3)))
        b.cyl("Glass", (x0 + 0.65, 4.3, 8.4), 0.17, 0.5, axis="y", seg=12)
        b.cyl("Kitchen_Metal", (x0 + 0.95, 4.2, 8.4), 0.12, 0.3, axis="y", seg=10)

    shelf(-3.6)
    shelf(4.2)

    # ==================================================================== BETT
    bx("Wood", (0, 1.15, 13.6), (2 * IX - 0.1, 2.2, 5.8), 0.05, 3)
    for k in range(3):  # Schubladenfronten im Bettkasten
        zf = 11.3
        bx("Wood_Dark", (-3.6 + k * 3.6, 1.1, 10.7), (3.2, 1.5, 0.1), 0.03, 2)
        bx("Brass", (-3.6 + k * 3.6, 1.6, 10.62), (0.8, 0.08, 0.08), 0.03, 2)
    bx("Fabric_Bed", (0, 2.85, 13.6), (2 * IX - 0.6, 0.85, 5.5), 0.3, 3)
    bx("Fabric_Blanket", (0, 3.38, 12.4), (2 * IX - 0.9, 0.34, 3.7), 0.14, 3)
    bx("Fabric_Blanket", (0, 3.42, 10.6), (2 * IX - 0.9, 0.46, 0.6), 0.2, 3)  # Umschlag
    for k in range(4):  # Steppmuster der Decke
        bx("Fabric_Bed", (-3.6 + k * 2.4, 3.6, 12.4), (0.07, 0.07, 3.4), 0.0, 1)
    for s in (-2.8, 2.8):  # Kissen
        b.sphere("Fabric_Bed", (s, 3.65, 15.6), 1.15, scale=(1.15, 0.28, 0.65), seg=18, rings=10, rot=rz(0) @ Matrix())
        b.sphere("Fabric_Blanket", (s, 3.85, 15.55), 0.75, scale=(0.9, 0.2, 0.6), seg=14, rings=8)
    bx("Wood_Dark", (0, 4.8, 16.2), (2 * IX - 0.1, 2.6, 0.5), 0.1, 3)  # Kopfteil
    for k in range(-2, 3):
        dz("Wood", k * 2.0, 4.8, 15.95, 1.7, 2.1, -1, 0.06, 0.03, 0.05)
    # Wandlampen am Kopfteil
    for sx in (-1, 1):
        bx("Brass", (sx * (IX - 0.9), 6.3, 15.2), (0.1, 0.1, 0.9), 0.03, 2)
        b.lathe("Trim_Dark", (sx * (IX - 0.9), 6.4, 14.75), [(0.0, 0.0), (0.2, 0.0), (0.34, 0.5), (0.0, 0.5)], axis="y", seg=14, rot=Matrix())
        b.sphere("Light_Amber", (sx * (IX - 0.9), 6.55, 14.75), 0.14, seg=8, rings=5)
    # Kinderzeichnung ueber dem Bett
    bx("Wood_Dark", (-2.0, 6.5, 16.4), (1.5, 1.2, 0.16), 0.03, 1)
    dz("Plate", -2.0, 6.5, 16.31, 1.2, 0.9, -1, 0.05, 0.03)
    dz("Rust", -2.2, 6.4, 16.25, 0.3, 0.5, -1, 0.04, 0.02)
    dz("Book_Green", -1.8, 6.3, 16.25, 0.3, 0.35, -1, 0.04, 0.02)
    dz("Rust", -2.0, 6.75, 16.25, 0.7, 0.07, -1, 0.04, 0.02)
    # Kratzer am Kopfteil (Horror)
    for k in range(4):
        dz("Trim_Dark", -1.3 + k * 0.3, 4.9, 15.95, 0.05, 1.0, -1, 0.04, 0.02, 0.0)
    # Nachttisch mit Lampe und Buechern
    bx("Wood", (-(IX - 0.95), 3.2, 14.2), (1.7, 0.16, 1.6), 0.03, 2)
    bx("Wood_Dark", (-(IX - 0.95), 1.55, 14.2), (1.5, 3.2, 1.4), 0.04, 2)
    bx("Brass", (-(IX - 0.95) + 0.82, 2.0, 14.2), (0.08, 0.1, 0.5), 0.03, 2)
    b.cyl("Brass", (-(IX - 0.95), 3.4, 14.2), 0.22, 0.12, axis="y", seg=12)
    b.cyl("Trim_Dark", (-(IX - 0.95), 3.8, 14.2), 0.06, 0.8, axis="y", seg=8)
    b.lathe("Light_Amber", (-(IX - 0.95), 4.1, 14.2), [(0.2, 0.0), (0.34, 0.5), (0.3, 0.55), (0.18, 0.04)], axis="y", seg=14)
    bx("Book_Red", (-(IX - 0.95) - 0.1, 3.38, 13.6), (0.6, 0.12, 0.45), 0.02, 1, ry(15))
    bx("Wood_Dark", (-(IX - 0.95) - 0.1, 3.5, 13.6), (0.5, 0.12, 0.38), 0.02, 1, ry(-5))
    # Schuhe vor dem Bett
    for dxs, a in ((-0.4, 12), (0.4, -8)):
        bx("Trim_Dark", (1.9 + dxs, 0.3, 10.1), (0.42, 0.34, 0.9), 0.12, 2, ry(a))
        bx("Rubber", (1.9 + dxs, 0.14, 10.1), (0.46, 0.14, 0.95), 0.05, 1, ry(a))

    # Teddy auf dem Bett (schief, ein Auge fehlt)
    tx, tz_ = 0.4, 14.9
    b.sphere("Fabric_Seat", (tx, 3.95, tz_), 0.52, scale=(1, 1.1, 0.9), seg=14, rings=10)
    b.sphere("Fabric_Seat", (tx + 0.05, 4.7, tz_ - 0.1), 0.38, seg=14, rings=10)
    b.sphere("Rug_Cream", (tx + 0.05, 4.6, tz_ - 0.38), 0.17, scale=(1, 0.8, 0.8), seg=10, rings=6)
    for s in (-1, 1):
        b.sphere("Fabric_Seat", (tx + s * 0.3, 5.0, tz_ - 0.05), 0.13, seg=8, rings=5)
        b.sphere("Fabric_Seat", (tx + s * 0.6, 4.0, tz_ - 0.1), 0.17, scale=(0.8, 1.4, 0.8), seg=8, rings=5)
        b.sphere("Fabric_Seat", (tx + s * 0.28, 3.5, tz_ - 0.3), 0.2, scale=(0.9, 0.8, 1.4), seg=8, rings=5)
    b.sphere("Trim_Dark", (tx - 0.12, 4.78, tz_ - 0.44), 0.06, seg=8, rings=5)
    b.sphere("Trim_Dark", (tx + 0.0, 4.64, tz_ - 0.5), 0.05, seg=6, rings=4)
    bx("Rust", (tx + 0.2, 4.76, tz_ - 0.44), (0.2, 0.04, 0.05), 0, 1, rz(10))  # Naht statt Auge

    # ================================================= RUCKSACK, JACKE, KRAM
    bx("Chrome", (IX - 0.18, 6.2, -1.9), (0.3, 0.1, 0.8), 0.03, 2)
    for k in (-0.25, 0.25):
        b.sphere("Chrome", (IX - 0.3, 6.2, -1.9 + k), 0.07, seg=6, rings=4)
    bx("Fabric_Blanket", (IX - 0.62, 5.0, -2.0), (0.45, 2.3, 1.1), 0.16, 3)  # Jacke
    bx("Fabric_Blanket", (IX - 0.58, 3.9, -1.5), (0.35, 1.0, 0.3), 0.1, 2, rz(8))
    bx("Fabric_Seat", (IX - 0.9, 0.78, -2.0), (0.95, 1.46, 1.25), 0.3, 3)  # Rucksack
    bx("Trim_Dark", (IX - 1.4, 0.95, -2.0), (0.14, 0.9, 0.9), 0.04, 2)
    bx("Brass", (IX - 1.4, 1.3, -2.0), (0.16, 0.14, 0.3), 0.03, 1)
    # Erste-Hilfe-Kasten, Taschenlampe
    bx("Plate", (-(IX - 0.3), 6.0, -1.0), (0.4, 0.9, 1.1), 0.07, 2)
    dx_("Barrel_Red", -(IX - 0.3) + 0.2, 6.0, -1.0, 0.45, 0.14, 1, 0.04, 0.0)
    dx_("Barrel_Red", -(IX - 0.3) + 0.2, 6.0, -1.0, 0.14, 0.45, 1, 0.04, 0.0)
    # Kaffeebecher/Flasche am Boden, Werkzeugkasten unter dem Sitz
    bx("Rust", (-3.0, 0.35, -15.0), (1.0, 0.45, 0.5), 0.06, 2, ry(10))
    b.cyl("Fridge", (-1.9, 0.4, -15.1), 0.18, 0.7, axis="y", seg=10)

    # Pflanzen
    def plant(x, y, z, s=1.0):
        b.lathe("Rust", (x, y, z), [(0.0, 0.0), (0.18 * s, 0.0), (0.26 * s, 0.4 * s), (0.28 * s, 0.44 * s), (0.2 * s, 0.4 * s), (0.0, 0.36 * s)], axis="y", seg=12)
        for k in range(6):
            a = k * 1.05 + rng.uniform(-0.2, 0.2)
            b.ico("Plant_Green", (x + math.cos(a) * 0.2 * s, y + (0.62 + 0.07 * k) * s, z + math.sin(a) * 0.2 * s),
                  0.28 * s, scale=(0.9, 0.55, 0.9), subdiv=1, jitter=0.2, rng=rng,
                  rot=rz(rng.uniform(-30, 30)))
    plant(-4.65, 3.26, -6.8, 1.0)
    plant(IX - 1.0, top_y + 0.1, 7.0, 0.85)
    plant(-(IX - 0.95), 3.55, 12.6, 0.8)
    b.cyl("Trim_Dark", (3.8, 8.3, -10.0), 0.02, 1.4, axis="y", seg=4)
    plant(3.8, 6.9, -10.0, 0.9)
