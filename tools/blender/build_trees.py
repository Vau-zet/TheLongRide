"""Baut verschiedene Baeume fuer TheLongRide in Blender.

Aufruf:
    python build_trees.py <ausgabeordner>
    blender -b -P build_trees.py -- <ausgabeordner>

Ergebnis: <ausgabe>/Trees/<Name>.fbx und Vorschaubilder in <ausgabe>/previews.
Jeder Baum besteht aus einem Stamm-Objekt (Name beginnt mit "Bark") und
optional einem Laub-Objekt (Name beginnt mit "Leaves"). Fusspunkt = Ursprung.
"""

import math
import os
import random
import sys

import bpy
import bmesh  # noqa: E402  (erst nach bpy verfuegbar)
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rbxlib  # noqa: E402

UP = Vector((0, 1, 0))


def rotate_random(direction, rng, min_deg, max_deg):
    d = direction.normalized()
    helper = Vector((1, 0, 0)) if abs(d.x) < 0.9 else Vector((0, 0, 1))
    axis = d.cross(helper).normalized()
    axis = Matrix.Rotation(rng.uniform(0, 2 * math.pi), 3, d) @ axis
    return (Matrix.Rotation(math.radians(rng.uniform(min_deg, max_deg)), 3, axis) @ d).normalized()


def curve_points(start, direction, length, rng, bend=0.15, steps=6, gravity=0.0):
    pts = [Vector(start)]
    d = direction.normalized()
    seg = length / steps
    for _ in range(steps):
        d = (d + Vector((rng.uniform(-bend, bend), rng.uniform(-bend, bend) - gravity,
                         rng.uniform(-bend, bend)))).normalized()
        pts.append(pts[-1] + d * seg)
    return pts


def _leaf(bm, p, n, rng, length, width):
    """Ein einzelnes Blatt: Raute mit leicht hochgeknickter Mittelrippe, beidseitig
    (MeshParts zeigen nur Vorderseiten). p = Mitte, n = Blattnormale."""
    t = n.cross(Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))))
    if t.length < 1e-3:
        t = n.orthogonal()
    t.normalize()
    side = n.cross(t).normalized()
    fold = n * width * 0.22
    pts = (
        p - t * length * 0.5,  # Stiel
        p + side * width * 0.5 - fold,  # links
        p + fold * 0.4,  # Mittelrippe
        p + t * length * 0.5 + n * length * 0.08,  # Spitze
        p - side * width * 0.5 - fold,  # rechts
    )
    for back in (False, True):
        v = [bm.verts.new(tuple(q - n * (0.015 if back else 0))) for q in pts]
        tris = ((0, 1, 2), (2, 1, 3), (0, 2, 4), (2, 3, 4))
        for a, b2, c in tris:
            bm.faces.new((v[c], v[b2], v[a]) if back else (v[a], v[b2], v[c]))


def clump(b, group, center, size, rng, lumps=(4, 6), flat=0.75, stretch=1.0):
    """Laubbueschel aus vielen einzelnen Blaettern statt Kugeln: ein kleiner dunkler
    Kern (damit man nicht durch die Krone sieht) und darum herum Dutzende schraeg
    stehende Blaetter. Oben heller (Licht), unten und innen dunkler (Schatten)."""
    c = Vector(center)
    fy = flat * stretch
    # dunkler, kantiger Kern, etwas kleiner als die Blattwolke
    b.ico(group + "Dark", tuple(c), size * 0.62, scale=(1, fy, 1), subdiv=1, jitter=0.3, rng=rng,
          rot=Matrix.Rotation(rng.uniform(0, math.pi), 4, "Y"))
    sub = rng.randint(lumps[0], lumps[1])
    for _ in range(sub - 1):
        d = Vector((rng.uniform(-1, 1), rng.uniform(-0.5, 0.8), rng.uniform(-1, 1))).normalized()
        b.ico(group + "Dark", tuple(c + Vector((d.x, d.y * fy, d.z)) * size * 0.45), size * rng.uniform(0.3, 0.42),
              scale=(1, fy, 1), subdiv=1, jitter=0.3, rng=rng)
    bms = {"": bmesh.new(), "Light": bmesh.new(), "Dark": bmesh.new()}
    count = min(int(18 + size * size * 5), 120)
    leaf_len = max(0.8, size * 0.38) * (1.0 if size < 4.5 else 1.0 + (size - 4.5) * 0.12)
    for _ in range(count):
        # Punkt auf/nahe der Huelle eines Ellipsoids, oben dichter
        d = Vector((rng.gauss(0, 1), rng.gauss(0, 1) * 0.8 + 0.25, rng.gauss(0, 1))).normalized()
        rr = size * (0.72 + 0.38 * rng.random() ** 0.6)
        p = c + Vector((d.x * rr, d.y * rr * fy, d.z * rr))
        # Blatt zeigt grob nach aussen und etwas nach oben
        n = (d + Vector((0, 0.6, 0)) + Vector((rng.uniform(-0.7, 0.7), rng.uniform(-0.3, 0.5), rng.uniform(-0.7, 0.7)))).normalized()
        h = d.y
        roll = rng.random()
        key = "Light" if (h > 0.25 and roll < 0.8) else ("Dark" if (h < -0.15 and roll < 0.8) else "")
        _leaf(bms[key], p, n, rng, leaf_len * rng.uniform(0.75, 1.25), leaf_len * rng.uniform(0.45, 0.6))
    for key, bm in bms.items():
        if len(bm.faces):
            b.merge(group + key, bm)
        else:
            bm.free()


def tone(group, t, rng):
    """Farbton nach Hoehe t (0 unten, 1 oben)."""
    roll = rng.random() * 0.3
    if t + roll < 0.4:
        return group + "Dark"
    if t + roll > 0.95:
        return group + "Light"
    return group


def branch(b, bark, leaves, start, direction, length, radius, depth, rng, cfg):
    pts = curve_points(start, direction, length, rng, bend=cfg["bend"], gravity=cfg.get("gravity", 0))
    b.tube(bark, [tuple(p) for p in pts], radius, seg=cfg["seg"], taper_to=radius * cfg["taper"])
    if depth <= 0:
        if leaves:
            r = cfg["leaf_size"] * rng.uniform(0.8, 1.2)
            clump(b, leaves, pts[-1], r, rng, lumps=cfg.get("lumps", (3, 5)), flat=cfg.get("leaf_flat", 0.75))
        return
    children = rng.randint(cfg["children"][0], cfg["children"][1])
    for _ in range(children):
        t = rng.uniform(0.45, 1.0)
        idx = min(int(t * (len(pts) - 1)), len(pts) - 2)
        p = pts[idx].lerp(pts[idx + 1], 0.5)
        d = rotate_random(pts[-1] - pts[0], rng, cfg["spread"][0], cfg["spread"][1])
        d = (d + UP * cfg.get("up_bias", 0.2)).normalized()
        branch(b, bark, leaves, p, d, length * cfg["shrink"], radius * cfg["taper"] * 0.95, depth - 1, rng, cfg)


def roots(b, bark, radius, rng, count=5):
    for k in range(count):
        a = 2 * math.pi * k / count + rng.uniform(-0.3, 0.3)
        out = Vector((math.cos(a), 0, math.sin(a)))
        pts = [Vector((0, 1.6, 0)) + out * radius * 0.4,
               Vector((0, 0.6, 0)) + out * radius * 1.2,
               Vector((0, -0.3, 0)) + out * radius * 2.2]
        b.tube(bark, [tuple(p) for p in pts], radius * 0.45, seg=6, taper_to=radius * 0.12)


# --- Baumarten ---------------------------------------------------------------

def needle_spray(b, group, p0, p1, width, rng, droop=0.35):
    """Nadelzweig: flache, haengende Polster entlang eines Astes (statt Kegel)."""
    d = (p1 - p0)
    ln = d.length
    a = math.atan2(d.z, d.x)
    n = max(2, int(ln / 1.6))
    for k in range(n):
        t = (k + 0.6) / n
        c = p0.lerp(p1, t) + Vector((0, -droop * t * t * ln * 0.3, 0))
        w = width * (1.15 - 0.55 * t) * rng.uniform(0.85, 1.15)
        b.ico(group, tuple(c), w, scale=(1.3, 0.34, 1.05), subdiv=1, jitter=0.22, rng=rng,
              rot=Matrix.Rotation(-a, 4, "Y") @ Matrix.Rotation(math.radians(rng.uniform(-14, 6)), 4, "Z"))


def conifer(b, rng, h, base_r, bark, leaves, whorls, per, droop, gap=0.12, top_len=3.0):
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.02, steps=9)
    b.tube(bark, [tuple(p) for p in trunk], base_r, seg=10, taper_to=0.1)
    roots(b, bark, base_r, rng, count=5)
    # dunkler Innenkegel: keine Durchsicht durch die Krone
    y0 = h * gap + 1.0
    b.cyl(leaves + "Dark", (0, (y0 + h) / 2, 0), h * 0.15, h - y0, axis="y", seg=9, radius2=0.3)
    for i in range(whorls):
        t = i / (whorls - 1)
        y = h * (gap + (0.97 - gap) * t) + rng.uniform(-0.4, 0.4)
        reach = ((1 - t) ** 0.85) * rng.uniform(0.85, 1.1) * h * 0.2 + 0.9
        n = per + rng.randint(-1, 1)
        rot0 = rng.uniform(0, 2 * math.pi)
        for k in range(n):
            if rng.random() < 0.12 and t < 0.8:
                continue  # Luecken machen die Silhouette unregelmaessig
            a = rot0 + 2 * math.pi * k / n + rng.uniform(-0.25, 0.25)
            ln = reach * rng.uniform(0.75, 1.1)
            d = Vector((math.cos(a), -droop * rng.uniform(0.6, 1.2), math.sin(a))).normalized()
            p0 = Vector((0, y, 0))
            p1 = p0 + d * ln + Vector((0, ln * 0.12, 0))  # Spitze wieder leicht nach oben
            b.tube(bark, [tuple(p0), tuple(p0.lerp(p1, 0.5) - Vector((0, ln * 0.06, 0))), tuple(p1)],
                   0.14 + 0.1 * (1 - t), seg=4, taper_to=0.03)
            g = tone(leaves, t, rng)
            needle_spray(b, g, p0 + d * 0.4, p1, 0.8 + 1.2 * (1 - t) ** 0.6, rng, droop)
            # Seitenzweige im unteren Teil
            if t < 0.7 and ln > 3:
                for sgn in (-1, 1):
                    q0 = p0.lerp(p1, rng.uniform(0.35, 0.6))
                    sd = Vector((math.cos(a + sgn * 0.9), -droop, math.sin(a + sgn * 0.9))).normalized()
                    needle_spray(b, tone(leaves, t, rng), q0, q0 + sd * ln * 0.45, 0.7 + 0.6 * (1 - t), rng, droop)
    b.tube(tone(leaves, 1.0, rng), [(0, h - 0.5, 0), (0, h + top_len * 0.5, 0), (0, h + top_len, 0)], 0.35, seg=5,
           taper_to=0.02)


def skirt(b, group, center, r, height, rng, points=14, jag=0.38, droop=0.25, under=0.45, tilt=0.0):
    """Zackiger Nadel-Kranz: von der Mitte schraeg nach unten, Rand mit Spitzen
    (statt flacher Scheiben). Oben Spitze, unten eine flache Unterseite zum Stamm.
    center = Spitze des Kranzes (Roblox-Raum)."""
    bm = bmesh.new()
    cx, cy, cz = center
    top = bm.verts.new((cx, cy, cz))
    rim = []
    inner = []
    n = points * 2
    rot0 = rng.uniform(0, 2 * math.pi)
    for i in range(n):
        a = rot0 + 2 * math.pi * i / n + rng.uniform(-0.08, 0.08)
        tip = i % 2 == 0
        rr = r * (1.0 if tip else 1.0 - jag) * rng.uniform(0.86, 1.12)
        # Spitzen haengen etwas tiefer als die Kerben
        y = cy - height - (droop * height * rng.uniform(0.6, 1.3) if tip else 0.0)
        y += math.cos(a) * tilt * r
        rim.append(bm.verts.new((cx + math.cos(a) * rr, y, cz + math.sin(a) * rr)))
        ri = rr * under
        inner.append(bm.verts.new((cx + math.cos(a) * ri, cy - height * 0.62, cz + math.sin(a) * ri)))
    bottom = bm.verts.new((cx, cy - height * 0.55, cz))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((top, rim[j], rim[i]))
        bm.faces.new((rim[i], rim[j], inner[j], inner[i]))
        bm.faces.new((bottom, inner[i], inner[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    b.merge(group, bm)


def tiered_conifer(b, rng, h, base_r, bark, leaves, tiers, width, droop=0.3, gap=0.14, points=13, jag=0.4,
                   lean=0.0, slim=1.0):
    """Nadelbaum aus uebereinanderliegenden, zackigen Kraenzen. Unten breit und dunkel,
    oben schmal und heller, jeder Kranz leicht gedreht und unregelmaessig."""
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.02, steps=9)
    b.tube(bark, [tuple(p) for p in trunk], base_r, seg=10, taper_to=0.12)
    roots(b, bark, base_r, rng, count=5)
    y0 = h * gap
    span = h - y0
    for i in range(tiers):
        t = i / (tiers - 1)
        # Kranz-Spitze sitzt etwas ueber der Mitte der Etage, Etagen ueberlappen
        y = y0 + span * (t ** 0.92) + span / tiers * 0.9
        r = (width * (1 - t) ** 0.9 * slim + 0.9) * rng.uniform(0.9, 1.08)
        height = span / tiers * rng.uniform(1.55, 1.9)
        off = Vector((rng.uniform(-0.25, 0.25), 0, rng.uniform(-0.25, 0.25))) * (1 - t)
        g = tone(leaves, t, rng)
        skirt(b, g, (off.x + lean * y, y, off.z), r, height, rng, points=max(7, int(points * (0.55 + 0.45 * (1 - t)))),
              jag=jag, droop=droop)
        # zweiter, kleinerer Kranz darunter versetzt: mehr Tiefe, keine Durchsicht
        if t < 0.85:
            skirt(b, tone(leaves, max(0.0, t - 0.25), rng), (off.x + lean * y, y - height * 0.45, off.z),
                  r * 0.78, height * 0.8, rng, points=max(6, int(points * 0.7)), jag=jag * 0.9, droop=droop)
    # Spitze
    tip_y = y0 + span + span / tiers * 0.9
    skirt(b, tone(leaves, 1.0, rng), (lean * tip_y, tip_y + 2.2, 0), 1.0, 3.2, rng, points=6, jag=0.45, droop=0.1)
    b.tube(bark, [(lean * tip_y, tip_y, 0), (lean * tip_y, tip_y + 2.6, 0)], 0.12, seg=4, taper_to=0.03)


def spruce(b, rng):
    """Fichte: kegelfoermig, viele zackige, leicht haengende Etagen, dunkel."""
    tiered_conifer(b, rng, rng.uniform(30, 38), 0.95, "Bark_Brown", "Leaves_Spruce", tiers=rng.randint(11, 13),
                   width=rng.uniform(8.5, 10.0), droop=0.42, gap=0.1, points=14, jag=0.42)


def pine(b, rng):
    """Kiefer: hoher kahler Stamm, lockere Schirmkrone aus Nadelbueschen."""
    h = rng.uniform(32, 40)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.06, steps=9)
    b.tube("Bark_Brown", [tuple(p) for p in trunk], 1.0, seg=10, taper_to=0.22)
    roots(b, "Bark_Brown", 1.0, rng, count=5)
    for _ in range(9):  # abgestorbene Aststummel
        y = rng.uniform(h * 0.2, h * 0.62)
        d = rotate_random(UP, rng, 65, 105)
        p = Vector((0, y, 0))
        b.tube("Bark_Dark", [tuple(p), tuple(p + d * rng.uniform(0.8, 2.8))], 0.16, seg=4, taper_to=0.04)
    for _ in range(rng.randint(9, 12)):
        y = rng.uniform(h * 0.66, h * 0.97)
        d = rotate_random(UP, rng, 50, 85)
        pts = curve_points((0, y, 0), d, rng.uniform(4.5, 8.5), rng, bend=0.2, steps=4)
        b.tube("Bark_Brown", [tuple(p) for p in pts], 0.38, seg=6, taper_to=0.1)
        for p in pts[2:]:
            for _ in range(rng.randint(2, 3)):
                c = p + Vector((rng.uniform(-1, 1), rng.uniform(0.1, 0.8), rng.uniform(-1, 1)))
                # Nadelbueschel: zackige Schirmchen statt Kugeln
                g = tone("Leaves_Pine", rng.uniform(0.3, 1.0), rng)
                skirt(b, g, (c.x, c.y + 0.7, c.z), rng.uniform(1.8, 2.6), 1.3, rng, points=9, jag=0.5, droop=0.3)
                skirt(b, g, (c.x, c.y + 0.2, c.z), rng.uniform(1.3, 1.9), 1.0, rng, points=7, jag=0.5, droop=0.3)
    skirt(b, "Leaves_PineLight", (0, h + 1.6, 0), 3.0, 2.0, rng, points=10, jag=0.5, droop=0.25)


def oak(b, rng):
    """Eiche: kurzer dicker Stamm, knorrige Aeste, breite lockere Krone aus vielen Bueschen."""
    h = rng.uniform(7, 9.5)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.1, steps=5)
    b.tube("Bark_Grey", [tuple(p) for p in trunk], 2.1, seg=14, taper_to=1.3)
    roots(b, "Bark_Grey", 2.1, rng, count=7)
    cfg = dict(bend=0.25, seg=7, taper=0.6, children=(2, 3), spread=(25, 55), shrink=0.66,
               leaf_size=2.6, leaf_flat=0.6, up_bias=0.3, lumps=(2, 4))
    for _ in range(rng.randint(5, 6)):
        d = rotate_random(UP, rng, 30, 70)
        branch(b, "Bark_Grey", "Leaves_Oak", trunk[-1], d, rng.uniform(8, 11), 1.0, 3, rng, cfg)


def birch(b, rng):
    """Birke: weisser schlanker Stamm mit Flecken, feine haengende Zweige."""
    h = rng.uniform(24, 30)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.07, steps=9)
    b.tube("Bark_Birch", [tuple(p) for p in trunk], 0.7, seg=10, taper_to=0.1)
    for _ in range(70):
        t = rng.uniform(0.02, 0.85)
        idx = int(t * (len(trunk) - 1))
        p = trunk[idx].lerp(trunk[idx + 1], rng.random())
        r = 0.7 + (0.1 - 0.7) * t
        a = rng.uniform(0, 2 * math.pi)
        pos = p + Vector((math.cos(a), 0, math.sin(a))) * (r + 0.01)
        b.box("Bark_Dark", tuple(pos), (0.06, rng.uniform(0.06, 0.2), rng.uniform(0.2, 0.7)),
              rot=Matrix.Rotation(-a, 4, "Y"))
    cfg = dict(bend=0.22, seg=5, taper=0.5, children=(2, 3), spread=(20, 45), shrink=0.62,
               leaf_size=1.6, leaf_flat=0.9, up_bias=0.05, gravity=0.1, lumps=(2, 3))
    for _ in range(rng.randint(10, 13)):
        y = rng.uniform(h * 0.4, h * 0.95)
        idx = min(int(y / h * (len(trunk) - 1)), len(trunk) - 2)
        d = rotate_random(UP, rng, 35, 70)
        branch(b, "Bark_Birch", "Leaves_Birch", trunk[idx], d, rng.uniform(4, 7), 0.2, 2, rng, cfg)


def dead(b, rng):
    """Toter Baum: schiefer Stamm, verdrehte, verzweigte Aeste ohne Laub, abgebrochene Spitze."""
    h = rng.uniform(15, 21)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.2, steps=8)
    b.tube("Bark_Dark", [tuple(p) for p in trunk], 1.3, seg=10, taper_to=0.35)
    roots(b, "Bark_Dark", 1.3, rng, count=6)
    cfg = dict(bend=0.4, seg=5, taper=0.5, children=(2, 3), spread=(25, 70), shrink=0.6,
               leaf_size=0, up_bias=0.05, gravity=0.04)
    for _ in range(rng.randint(6, 8)):
        t = rng.uniform(0.35, 0.98)
        idx = min(int(t * (len(trunk) - 1)), len(trunk) - 2)
        d = rotate_random(UP, rng, 35, 85)
        branch(b, "Bark_Dark", None, trunk[idx], d, rng.uniform(5, 9), 0.42, 3, rng, cfg)
    for _ in range(5):  # Rindenrisse
        t = rng.uniform(0.05, 0.6)
        idx = int(t * (len(trunk) - 1))
        a = rng.uniform(0, 2 * math.pi)
        p = trunk[idx] + Vector((math.cos(a), 0, math.sin(a))) * 1.15
        b.box("Bark_Grey", tuple(p), (0.1, rng.uniform(1.5, 3.5), 0.25), rot=Matrix.Rotation(-a, 4, "Y"))

def fir(b, rng):
    """Tanne: schlanker, waagrechte Etagen (wenig haengend), sehr dunkel."""
    tiered_conifer(b, rng, rng.uniform(36, 44), 1.05, "Bark_Grey", "Leaves_Fir", tiers=rng.randint(13, 15),
                   width=rng.uniform(7.0, 8.0), droop=0.15, gap=0.16, points=12, jag=0.38)


def maple(b, rng):
    """Ahorn: breite, runde Krone mit vielen Blattbuescheln."""
    h = rng.uniform(9, 12)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.06, steps=5)
    b.tube("Bark_Grey", [tuple(p) for p in trunk], 1.6, seg=11, taper_to=1.0)
    roots(b, "Bark_Grey", 1.6, rng, count=5)
    cfg = dict(bend=0.14, seg=6, taper=0.58, children=(2, 3), spread=(20, 45), shrink=0.62,
               leaf_size=4.2, leaf_flat=0.8, up_bias=0.55)
    top = trunk[-1]
    for _ in range(rng.randint(4, 6)):
        d = rotate_random(UP, rng, 15, 50)
        branch(b, "Bark_Grey", "Leaves_Maple", top, d, rng.uniform(8, 11), 0.9, 2, rng, cfg)


def willow(b, rng):
    """Trauerweide: dicker, schiefer Stamm, haengende Zweige."""
    h = rng.uniform(10, 13)
    lean = rotate_random(UP, rng, 5, 14)
    trunk = curve_points((0, -0.5, 0), lean, h, rng, bend=0.1, steps=5)
    b.tube("Bark_Dark", [tuple(p) for p in trunk], 2.0, seg=11, taper_to=1.2)
    roots(b, "Bark_Dark", 2.0, rng, count=6)
    top = trunk[-1]
    for _ in range(rng.randint(5, 6)):
        d = rotate_random(UP, rng, 30, 65)
        arm = curve_points(top, d, rng.uniform(7, 10), rng, bend=0.1, steps=4)
        b.tube("Bark_Dark", [tuple(p) for p in arm], 0.8, seg=7, taper_to=0.3)
        tip = arm[-1]
        clump(b, "Leaves_Willow", tip + Vector((0, 1.0, 0)), 4.0, rng, lumps=(4, 6), flat=0.6)
        # haengende Vorhaenge: duenne Ruten mit vielen kleinen Blaettern
        for _ in range(8):
            off = Vector((rng.uniform(-3.5, 3.5), 0, rng.uniform(-3.5, 3.5)))
            start = tip + off + Vector((0, rng.uniform(-0.5, 1.0), 0))
            drop = rng.uniform(5, max(5.5, start.y - 1.0))
            sway = Vector((rng.uniform(-0.6, 0.6), 0, rng.uniform(-0.6, 0.6)))
            b.tube("Bark_Dark", [tuple(start), tuple(start + sway * 0.5 - Vector((0, drop * 0.5, 0))),
                                 tuple(start + sway - Vector((0, drop, 0)))], 0.06, seg=3, taper_to=0.02)
            g = rng.choice(("Leaves_Willow", "Leaves_WillowDark", "Leaves_WillowLight"))
            bm = bmesh.new()
            steps = int(drop / 0.45)
            for k in range(steps):
                u = k / max(steps - 1, 1)
                p = start + sway * u - Vector((0, drop * u, 0))
                for _ in range(2):
                    n = Vector((rng.uniform(-1, 1), rng.uniform(-0.2, 0.2), rng.uniform(-1, 1))).normalized()
                    _leaf(bm, p + n * 0.15, n, rng, rng.uniform(0.7, 1.0), rng.uniform(0.22, 0.3))
            b.merge(g, bm)


def poplar(b, rng):
    """Pappel: hohe, schlanke Saeulenkrone aus vielen kleinen Bueschen,
    Stamm und steile Aeste schauen zwischen dem Laub hervor."""
    h = rng.uniform(30, 36)
    trunk = curve_points((0, -0.5, 0), UP, h * 0.92, rng, bend=0.03, steps=9)
    b.tube("Bark_Grey", [tuple(p) for p in trunk], 0.95, seg=9, taper_to=0.12)
    roots(b, "Bark_Grey", 0.95, rng, count=4)
    # steile Aeste
    for _ in range(9):
        t = rng.uniform(0.2, 0.8)
        idx = min(int(t * (len(trunk) - 1)), len(trunk) - 2)
        d = rotate_random(UP, rng, 12, 28)
        arm = curve_points(trunk[idx], d, rng.uniform(4, 7), rng, bend=0.05, steps=3)
        b.tube("Bark_Grey", [tuple(p) for p in arm], 0.22, seg=5, taper_to=0.06)
    levels = 13
    for i in range(levels):
        t = i / (levels - 1)
        y = h * (0.22 + 0.76 * t)
        # Umriss: unten schmal, Mitte am breitesten, oben spitz
        r = (math.sin(math.pi * (0.12 + 0.88 * t)) ** 0.8) * 3.4 + 0.5
        for k in range(rng.randint(2, 3)):
            a = rng.uniform(0, 2 * math.pi)
            off = Vector((math.cos(a), 0, math.sin(a))) * r * rng.uniform(0.25, 0.6)
            clump(b, "Leaves_Poplar", Vector((0, y, 0)) + off, max(r * 0.75, 1.0), rng,
                  lumps=(3, 4), flat=1.0, stretch=1.35)


def burnt(b, rng):
    """Verbrannter Baum: schwarzer, abgebrochener Stamm mit wenigen Stummeln."""
    h = rng.uniform(12, 20)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.08, steps=6)
    b.tube("Bark_Burnt", [tuple(p) for p in trunk], 1.2, seg=8, taper_to=0.45)
    roots(b, "Bark_Burnt", 1.2, rng, count=5)
    # abgebrochene Spitze
    b.cyl("Bark_Burnt", tuple(trunk[-1] + Vector((0, 0.6, 0))), 0.45, 1.4, axis="y", seg=5, radius2=0.05)
    cfg = dict(bend=0.3, seg=4, taper=0.4, children=(0, 1), spread=(40, 80), shrink=0.5,
               leaf_size=0, up_bias=0.1, gravity=0.04)
    for _ in range(rng.randint(3, 5)):
        t = rng.uniform(0.3, 0.9)
        idx = min(int(t * (len(trunk) - 1)), len(trunk) - 2)
        d = rotate_random(UP, rng, 50, 100)
        branch(b, "Bark_Burnt", None, trunk[idx], d, rng.uniform(2, 4.5), 0.3, 1, rng, cfg)
    # Glut-Reste am Fuss
    for _ in range(4):
        a = rng.uniform(0, 2 * math.pi)
        b.ico("Ember", (math.cos(a) * 1.3, 0.2, math.sin(a) * 1.3), rng.uniform(0.15, 0.3), subdiv=1)


def bush(b, rng, group="Leaves_Bush"):
    """Strauch: mehrere Blattballen auf kurzen Zweigen."""
    for _ in range(rng.randint(4, 6)):
        d = rotate_random(UP, rng, 15, 60)
        L = rng.uniform(2.0, 3.5)
        p1 = Vector((0, -0.3, 0)) + d * L
        b.tube("Bark_Brown", [(0, -0.3, 0), tuple(p1)], 0.18, seg=4, taper_to=0.06)
        clump(b, group, p1, rng.uniform(2.0, 2.8), rng, lumps=(3, 5), flat=0.75)
    if rng.random() < 0.6:
        for _ in range(rng.randint(5, 9)):
            a = rng.uniform(0, 2 * math.pi)
            r = rng.uniform(1.0, 3.0)
            b.ico("Berry", (math.cos(a) * r, rng.uniform(1.5, 3.2), math.sin(a) * r), 0.22, subdiv=1)


def rock(b, rng):
    """Felsbrocken (zaehlt mit in den Wald)."""
    for k in range(rng.randint(1, 3)):
        r = rng.uniform(2.5, 5.0) if k == 0 else rng.uniform(1.2, 2.5)
        off = Vector((rng.uniform(-3, 3), 0, rng.uniform(-3, 3))) if k else Vector()
        b.ico("Rock", tuple(off + Vector((0, r * 0.35, 0))), r, scale=(1.2, 0.7, rng.uniform(0.8, 1.1)),
              subdiv=2, jitter=0.18, rng=rng)
        if rng.random() < 0.7:
            b.ico("Moss", tuple(off + Vector((0, r * 0.82, 0))), r * 0.7, scale=(1.1, 0.2, 0.9), subdiv=2,
                  jitter=0.2, rng=rng)


def log(b, rng):
    """Umgestuerzter Baumstamm mit Stumpf."""
    L = rng.uniform(14, 20)
    a = rng.uniform(0, math.pi)
    d = Vector((math.cos(a), 0, math.sin(a)))
    pts = [Vector((0, 0.9, 0)) + d * (2.5 + L * t / 4) + Vector((0, rng.uniform(-0.1, 0.1), 0)) for t in range(5)]
    b.tube("Bark_Dark", [tuple(p) for p in pts], 1.0, seg=9, taper_to=0.7)
    b.cyl("Wood_Cut", tuple(pts[0] - d * 0.03), 0.95, 0.05, axis="y", seg=9,
          rot=UP.rotation_difference(d).to_matrix().to_4x4())
    b.ico("Moss", tuple(pts[2] + Vector((0, 0.9, 0))), 1.2, scale=(2.2, 0.3, 1), subdiv=1, jitter=0.2, rng=rng)
    b.cyl("Bark_Dark", (0, 1.0, 0), 1.1, 2.6, axis="y", seg=9)
    b.cyl("Wood_Cut", (0, 2.31, 0), 1.05, 0.04, axis="y", seg=9)
    roots(b, "Bark_Dark", 1.1, rng, count=4)


def grass(b, rng):
    """Grasbueschel: dichte, leicht gebogene Halme, 1 Material (ein Mesh, billig)."""
    for _ in range(rng.randint(34, 46)):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(0.0, 1.4) ** 1.1
        h = rng.uniform(1.6, 3.4)
        lean = math.radians(rng.uniform(5, 32))
        d = Vector((math.cos(a) * math.sin(lean), math.cos(lean), math.sin(a) * math.sin(lean)))
        base = Vector((math.cos(a + 1) * r, 0, math.sin(a + 1) * r))
        tip = base + d * h
        mid = base + d * h * 0.5 + Vector((0, 0, 0))
        b.tube("Grass_Blade", [tuple(base), tuple(mid), tuple(tip)], 0.1, seg=3, taper_to=0.01)


def reed(b, rng):
    """Schilfbuescheln mit Rohrkolben: hohe, schlanke Halme, einzelne Halme mit braunem Kolben."""
    for k in range(rng.randint(16, 22)):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(0.0, 1.1) ** 1.2
        h = rng.uniform(4.0, 7.0)
        lean = math.radians(rng.uniform(3, 20))
        d = Vector((math.cos(a) * math.sin(lean), math.cos(lean), math.sin(a) * math.sin(lean)))
        base = Vector((math.cos(a + 1) * r, 0, math.sin(a + 1) * r))
        tip = base + d * h
        mid = base + d * h * 0.5
        b.tube("Grass_Blade", [tuple(base), tuple(mid), tuple(tip)], 0.09, seg=3, taper_to=0.04)
        if k % 3 == 0:
            c0 = base + d * h * 0.78
            c1 = base + d * h * 0.97
            b.tube("Wheat_Cattail", [tuple(c0), tuple(c1)], 0.2, seg=5, taper_to=0.12)


def fern(b, rng):
    """Farn: Wedel als gebogene, flache Blaetter."""
    for k in range(rng.randint(9, 13)):
        a = 2 * math.pi * k / 11 + rng.uniform(-0.2, 0.2)
        L = rng.uniform(2.4, 3.6)
        up = rng.uniform(0.7, 1.4)
        pts = [Vector((0, 0.1, 0)), Vector((math.cos(a) * L * 0.4, up, math.sin(a) * L * 0.4)),
               Vector((math.cos(a) * L * 0.8, up * 0.9, math.sin(a) * L * 0.8)),
               Vector((math.cos(a) * L, up * 0.2, math.sin(a) * L))]
        b.tube("Fern_Leaf", [tuple(p) for p in pts], 0.2, seg=4, taper_to=0.04)
        for t in (0.35, 0.55, 0.75):
            p = pts[1].lerp(pts[3], t)
            for s in (-1, 1):
                side = Vector((-math.sin(a), 0, math.cos(a))) * s
                b.tube("Fern_Leaf", [tuple(p), tuple(p + side * 0.8 + Vector((0, -0.25, 0)))], 0.1, seg=3, taper_to=0.02)


def flowers(b, rng, color="Flower_White"):
    grass(b, rng)
    for _ in range(rng.randint(5, 8)):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(0.2, 1.3)
        h = rng.uniform(2.2, 3.6)
        base = Vector((math.cos(a) * r, 0, math.sin(a) * r))
        top = base + Vector((rng.uniform(-0.3, 0.3), h, rng.uniform(-0.3, 0.3)))
        b.tube("Grass_Blade", [tuple(base), tuple(top)], 0.07, seg=3, taper_to=0.05)
        b.ico(color, tuple(top), 0.32, scale=(1, 0.5, 1), subdiv=1)


def stump(b, rng):
    h = rng.uniform(2.0, 3.2)
    b.tube("Bark_Brown", [(0, -0.4, 0), (0, h, 0)], 1.4, seg=10, taper_to=1.0)
    b.cyl("Wood_Cut", (0, h, 0), 1.0, 0.1, axis="y", seg=10)
    roots(b, "Bark_Brown", 1.4, rng, count=5)
    if rng.random() < 0.7:
        b.ico("Moss", (0.5, h * 0.5, 0.4), 0.7, scale=(1, 0.5, 1), subdiv=1, jitter=0.2, rng=rng)


def beech(b, rng):
    """Buche: glatter grauer Stamm, grosse dichte, dunkle Krone."""
    h = rng.uniform(14, 18)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.05, steps=6)
    b.tube("Bark_Grey", [tuple(p) for p in trunk], 1.9, seg=12, taper_to=1.0)
    roots(b, "Bark_Grey", 1.9, rng, count=6)
    cfg = dict(bend=0.14, seg=7, taper=0.6, children=(2, 3), spread=(20, 45), shrink=0.7,
               leaf_size=6.5, leaf_flat=0.8, up_bias=0.3, lumps=(4, 6))
    top = trunk[-1]
    for _ in range(rng.randint(5, 6)):
        d = rotate_random(UP, rng, 30, 70)
        branch(b, "Bark_Grey", "Leaves_Beech", trunk[rng.randint(3, 5)].lerp(top, 0.5), d, rng.uniform(10, 14), 1.0, 2, rng, cfg)


def larch(b, rng):
    """Laerche: kegelig, lichte, hellgelbgruene Nadelbueschel auf waagrechten Aesten."""
    h = rng.uniform(30, 38)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.03, steps=8)
    b.tube("Bark_Brown", [tuple(p) for p in trunk], 0.9, seg=8, taper_to=0.1)
    roots(b, "Bark_Brown", 0.9, rng, count=4)
    for i in range(11):
        t = i / 10
        y = h * (0.25 + 0.7 * t)
        reach = (1 - t) * rng.uniform(5.5, 7.0) + 0.8
        for k in range(rng.randint(5, 7)):
            a = 2 * math.pi * k / 6 + rng.uniform(-0.4, 0.4)
            d = Vector((math.cos(a), rng.uniform(-0.15, 0.1), math.sin(a))).normalized()
            p0, p1 = Vector((0, y, 0)), Vector((0, y, 0)) + d * reach
            b.tube("Bark_Brown", [tuple(p0), tuple(p1)], 0.12, seg=4, taper_to=0.03)
            for u in (0.45, 0.8):
                m = p0.lerp(p1, u)
                skirt(b, tone("Leaves_Larch", t, rng), (m.x, m.y + 0.5, m.z), reach * 0.3, 1.0, rng, points=8,
                      jag=0.45, droop=0.35)


def cypress(b, rng):
    """Zypresse/Wacholder: schmale dunkle Saeule aus dichten, zackigen Kraenzen."""
    h = rng.uniform(16, 24)
    tiered_conifer(b, rng, h, 0.6, "Bark_Dark", "Leaves_Cypress", tiers=rng.randint(10, 12),
                   width=rng.uniform(2.2, 2.8), droop=0.2, gap=0.06, points=10, jag=0.32, slim=1.0)


def sapling(b, rng):
    """Jungbaum mit duennem Stamm und lichter Krone."""
    h = rng.uniform(7, 10)
    trunk = curve_points((0, -0.3, 0), UP, h, rng, bend=0.1, steps=5)
    b.tube("Bark_Birch", [tuple(p) for p in trunk], 0.35, seg=6, taper_to=0.12)
    top = trunk[-1]
    clump(b, "Leaves_Birch", tuple(top + Vector((0, 0.5, 0))), 2.6, rng, lumps=(4, 5), flat=0.8)
    for k in range(rng.randint(2, 3)):
        p = trunk[rng.randint(2, 4)]
        d = rotate_random(UP, rng, 50, 80)
        clump(b, "Leaves_Birch", tuple(p + d * 1.8), 1.5, rng, lumps=(2, 3), flat=0.8)


def gnarled(b, rng):
    """Verdrehter Horrorbaum: schiefer, krummer Stamm, Astknoten, lange krallenartige Aeste, hohle Stelle."""
    h = rng.uniform(11, 16)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.32, steps=8)
    b.tube("Bark_Pale", [tuple(p) for p in trunk], 1.5, seg=9, taper_to=0.3)
    roots(b, "Bark_Pale", 1.5, rng, count=5)
    # Knoten und Hohlraum
    kp = trunk[2]
    b.ico("Bark_Dark", (kp[0] + 0.9, kp[1], kp[2]), 0.7, scale=(0.5, 1.2, 0.8), subdiv=1, jitter=0.1, rng=rng)
    for _ in range(rng.randint(2, 3)):
        t = rng.uniform(0.3, 0.8)
        q = trunk[min(int(t * (len(trunk) - 1)), len(trunk) - 2)]
        b.ico("Bark_Dark", (q[0] + rng.uniform(-1, 1), q[1], q[2] + rng.uniform(-1, 1)), 0.45, scale=(1, 0.8, 1), subdiv=1, jitter=0.2, rng=rng)
    cfg = dict(bend=0.55, seg=4, taper=0.4, children=(2, 2), spread=(35, 80), shrink=0.7,
               leaf_size=0, up_bias=-0.1, gravity=0.18)
    for _ in range(rng.randint(5, 7)):
        t = rng.uniform(0.3, 1.0)
        idx = min(int(t * (len(trunk) - 1)), len(trunk) - 2)
        d = rotate_random(UP, rng, 50, 120)
        branch(b, "Bark_Pale", None, trunk[idx], d, rng.uniform(6, 12), 0.5, 2, rng, cfg)
    # herabhaengende Moos-/Flechtenfaeden
    for _ in range(rng.randint(8, 14)):
        t = rng.uniform(0.4, 0.95)
        q = trunk[min(int(t * (len(trunk) - 1)), len(trunk) - 2)]
        x, z = q[0] + rng.uniform(-3, 3), q[2] + rng.uniform(-3, 3)
        y0 = q[1] + rng.uniform(-1, 1)
        b.tube("Lichen", [(x, y0, z), (x + rng.uniform(-0.3, 0.3), y0 - 1.2, z), (x + rng.uniform(-0.5, 0.5), y0 - rng.uniform(2.2, 3.6), z + 0.2)], 0.06, seg=3, taper_to=0.01)


def swamp_dead(b, rng):
    """Toter Sumpfbaum auf Stelzwurzeln, Wurzeln im Wasser, Moos."""
    h = rng.uniform(13, 18)
    trunk = curve_points((0, 1.5, 0), UP, h, rng, bend=0.14, steps=7)
    b.tube("Bark_Dark", [tuple(p) for p in trunk], 1.0, seg=9, taper_to=0.2)
    for k in range(rng.randint(6, 9)):
        a = 2 * math.pi * k / 8 + rng.uniform(-0.3, 0.3)
        L = rng.uniform(2.5, 4.5)
        pts = [(0, 3.2, 0), (math.cos(a) * L * 0.4, 2.4, math.sin(a) * L * 0.4), (math.cos(a) * L, 0.0, math.sin(a) * L)]
        b.tube("Bark_Dark", pts, 0.45, seg=6, taper_to=0.1)
    b.box("Moss", (0, 3.4, 0), (1.5, 0.3, 1.5), bevel=0.1)
    cfg = dict(bend=0.35, seg=5, taper=0.45, children=(2, 3), spread=(30, 70), shrink=0.62,
               leaf_size=0, up_bias=0.0, gravity=0.1)
    for _ in range(rng.randint(5, 7)):
        t = rng.uniform(0.4, 0.95)
        idx = min(int(t * (len(trunk) - 1)), len(trunk) - 2)
        branch(b, "Bark_Dark", None, trunk[idx], rotate_random(UP, rng, 40, 100), rng.uniform(4, 8), 0.4, 2, rng, cfg)
    for _ in range(rng.randint(10, 16)):
        t = rng.uniform(0.35, 0.95)
        q = trunk[min(int(t * (len(trunk) - 1)), len(trunk) - 2)]
        x, z = q[0] + rng.uniform(-2.5, 2.5), q[2] + rng.uniform(-2.5, 2.5)
        b.tube("Moss", [(x, q[1], z), (x, q[1] - 1.5, z), (x + 0.2, q[1] - rng.uniform(2.5, 4.5), z)], 0.07, seg=3, taper_to=0.01)


def corn(b, rng):
    """Vertrocknetes Maisfeld-Stueck: hohe Stengel mit Blaettern und Kolben, teils geknickt."""
    for _ in range(rng.randint(14, 20)):
        x, z = rng.uniform(-2.6, 2.6), rng.uniform(-2.6, 2.6)
        h = rng.uniform(5.5, 8.0)
        lean = rng.uniform(-0.5, 0.5)
        broken = rng.random() < 0.2
        top_h = h * (0.55 if broken else 1.0)
        pts = [(x, 0, z), (x + lean * 0.25, top_h * 0.5, z), (x + lean * (1.6 if broken else 0.6), top_h, z + lean * 0.4)]
        b.tube("Corn_Stalk", pts, 0.14, seg=4, taper_to=0.06)
        for k in range(rng.randint(4, 6)):
            y = top_h * (0.2 + 0.14 * k)
            a = rng.uniform(0, 2 * math.pi)
            d = Vector((math.cos(a), 0, math.sin(a)))
            base = Vector((x + lean * 0.3 * y / h, y, z))
            tipp = base + d * rng.uniform(1.4, 2.4) + Vector((0, -rng.uniform(0.5, 1.4), 0))
            b.tube("Corn_Stalk", [tuple(base), tuple(base + d * 0.9 + Vector((0, 0.3, 0))), tuple(tipp)], 0.16, seg=3, taper_to=0.02)
        if not broken and rng.random() < 0.8:
            cy = top_h * 0.6
            b.ico("Corn_Cob", (x + 0.3, cy, z), 0.28, scale=(0.7, 1.6, 0.7), subdiv=1)


def wheat(b, rng):
    """Weizen: dichte Halme mit Aehren."""
    for _ in range(rng.randint(60, 80)):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(0, 2.6)
        h = rng.uniform(2.6, 3.8)
        lean = rng.uniform(-0.3, 0.3)
        base = Vector((math.cos(a) * r, 0, math.sin(a) * r))
        top = base + Vector((lean, h, rng.uniform(-0.3, 0.3)))
        b.tube("Wheat_Stalk", [tuple(base), tuple(base.lerp(top, 0.5)), tuple(top)], 0.05, seg=3, taper_to=0.03)
        b.ico("Wheat_Ear", tuple(top + Vector((0, 0.3, 0))), 0.16, scale=(0.6, 2.4, 0.6), subdiv=1)


def bones(b, rng):
    """Knochenhaufen: Schaedel, Rippen, Langknochen."""
    b.sphere("Bone", (0, 0.45, 0), 0.5, scale=(1, 0.9, 1.1), seg=10, rings=6)
    b.box("Bone", (0, 0.1, -0.5), (0.4, 0.22, 0.4), bevel=0.04)
    for s in (-1, 1):
        b.sphere("Trim_Dark", (s * 0.18, 0.5, -0.42), 0.13, seg=6, rings=4)
    for k in range(6):
        x = 1.4 + k * 0.28
        b.tube("Bone", [(x, 0.0, -0.7), (x, 0.55, -0.35), (x, 0.55, 0.35), (x, 0.0, 0.7)], 0.05, seg=4)
    b.tube("Bone", [(-1.4, 0.1, 0.8), (-0.4, 0.15, 1.4)], 0.09, seg=5)
    b.tube("Bone", [(-1.0, 0.1, -0.9), (-0.2, 0.12, -1.6)], 0.08, seg=5)
    b.box("Moss", (0.5, 0.02, 0.3), (1.2, 0.04, 0.8))


def scarecrow(b, rng):
    """Vogelscheuche im Feld: schiefer Pfahl, Arme, Sack-Kopf, zerlumpter Mantel."""
    b.box("Wood_Dark", (0, 3.5, 0), (0.3, 7.0, 0.3), rot=Matrix.Rotation(math.radians(rng.uniform(-6, 6)), 4, "Z"))
    b.box("Wood_Dark", (0, 5.3, 0), (5.2, 0.25, 0.25), rot=Matrix.Rotation(math.radians(rng.uniform(-10, 10)), 4, "Z"))
    b.box("Fabric_Curtain", (0, 4.2, 0), (1.6, 2.6, 0.5), bevel=0.05)
    for k in range(5):
        b.box("Fabric_Curtain", (-0.7 + k * 0.35, 2.6, 0.05), (0.22, rng.uniform(0.5, 1.2), 0.04))
    for s in (-1, 1):
        b.box("Fabric_Curtain", (s * 2.5, 4.8, 0), (0.3, 1.0, 0.1))
    b.sphere("Tent_Fabric", (0, 6.1, 0), 0.65, scale=(1, 1.15, 1), seg=10, rings=6)
    for s in (-1, 1):
        b.sphere("Trim_Dark", (s * 0.22, 6.2, -0.55), 0.1, seg=6, rings=4)
    b.box("Trim_Dark", (0, 5.85, -0.58), (0.5, 0.07, 0.05))
    b.cyl("Wood_Dark", (0, 6.85, 0), 0.75, 0.12, axis="y", seg=10)
    b.cyl("Wood_Dark", (0, 7.2, 0), 0.4, 0.6, axis="y", seg=10)


TREES = [
    ("Spruce_A", spruce, 11), ("Spruce_B", spruce, 12),
    ("Pine_A", pine, 21), ("Pine_B", pine, 22),
    ("Oak_A", oak, 31), ("Oak_B", oak, 32),
    ("Birch_A", birch, 41), ("Birch_B", birch, 42),
    ("Dead_A", dead, 51), ("Dead_B", dead, 52),
    ("Spruce_C", spruce, 13), ("Pine_C", pine, 23), ("Birch_C", birch, 43),
    ("Reed_A", reed, 201), ("Reed_B", reed, 202), ("Reed_C", reed, 203),
    ("Fir_A", fir, 61), ("Fir_B", fir, 62), ("Fir_C", fir, 63),
    ("Maple_A", maple, 71), ("Maple_B", maple, 72),
    ("Willow_A", willow, 81), ("Willow_B", willow, 82),
    ("Poplar_A", poplar, 91), ("Poplar_B", poplar, 92),
    ("Burnt_A", burnt, 101), ("Burnt_B", burnt, 102), ("Burnt_C", burnt, 103),
    ("Bush_A", bush, 111), ("Bush_B", bush, 112), ("Bush_C", bush, 113),
    ("Rock_A", rock, 121), ("Rock_B", rock, 122), ("Rock_C", rock, 123),
    ("Log_A", log, 131), ("Log_B", log, 132),
    ("Beech_A", beech, 141), ("Beech_B", beech, 142), ("Beech_C", beech, 143),
    ("Larch_A", larch, 151), ("Larch_B", larch, 152),
    ("Cypress_A", cypress, 161), ("Cypress_B", cypress, 162), ("Cypress_C", cypress, 163),
    ("Sapling_A", sapling, 171), ("Sapling_B", sapling, 172), ("Sapling_C", sapling, 173),
    ("Stump_A", stump, 181), ("Stump_B", stump, 182),
    ("Grass_A", grass, 191), ("Grass_B", grass, 192), ("Grass_C", grass, 193), ("Grass_D", grass, 194),
    ("Fern_A", fern, 201), ("Fern_B", fern, 202), ("Fern_C", fern, 203),
    ("Flowers_A", lambda b, r: flowers(b, r, "Flower_White"), 211),
    ("Flowers_B", lambda b, r: flowers(b, r, "Flower_Yellow"), 212),
    ("Flowers_C", lambda b, r: flowers(b, r, "Flower_Purple"), 213),
    ("Gnarled_A", gnarled, 221), ("Gnarled_B", gnarled, 222), ("Gnarled_C", gnarled, 223), ("Gnarled_D", gnarled, 224),
    ("Swamp_A", swamp_dead, 231), ("Swamp_B", swamp_dead, 232), ("Swamp_C", swamp_dead, 233),
    ("Corn_A", corn, 241), ("Corn_B", corn, 242), ("Corn_C", corn, 243), ("Corn_D", corn, 244),
    ("Wheat_A", wheat, 251), ("Wheat_B", wheat, 252), ("Wheat_C", wheat, 253),
    ("Bones_A", bones, 261), ("Bones_B", bones, 262),
    ("Scarecrow_A", scarecrow, 271), ("Scarecrow_B", scarecrow, 272),
]


import trees_real  # noqa: E402

# Hauptbaumarten kommen aus trees_real.py (realistischere Neuentwicklung)
TREES = [(n, trees_real.REPLACE.get(n.split("_")[0], f), sd) for n, f, sd in TREES]


def main():
    out = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
    tree_dir = os.path.join(out, "Trees")
    os.makedirs(tree_dir, exist_ok=True)
    os.makedirs(os.path.join(out, "previews"), exist_ok=True)
    rbxlib.reset_scene()

    only = os.environ.get("TREES_ONLY")
    trees = [t for t in TREES if not only or t[0].split("_")[0] in only.split(",")]
    all_objs = []
    for i, (name, fn, seed) in enumerate(trees):
        rng = random.Random(seed)
        b = rbxlib.Builder()
        fn(b, rng)
        objs = b.build_objects()
        for o in objs:
            t = rbxlib.triangle_count(o)
            print(f"  {name:10s} {o.name:15s} {t:6d}")
            if t > 20000:
                raise SystemExit(f"{name}/{o.name}: {t} Dreiecke (Roblox-Grenze 20000)")
        rbxlib.export_fbx(os.path.join(tree_dir, name + ".fbx"), objs)
        # Fuer die Vorschau nebeneinander stellen (nur Vorschau, nicht im Export)
        for o in objs:
            o.location.x = -(i % 5) * 28 + 56
            o.name = name + "_" + o.name
        all_objs.append(objs)

    if os.environ.get("NO_PREVIEW"):
        return
    # Nahaufnahme der kleinen Teile (Straeucher, Felsen, Staemme)
    small = [(name, group) for (name, _, _), group in zip(trees, all_objs)
             if name.split("_")[0] in ("Bush", "Rock", "Log", "Stump", "Grass", "Fern", "Flowers", "Corn", "Wheat", "Bones", "Scarecrow")]
    props = []
    for k, (_, group) in enumerate(small):
        for o in group:
            o.location.x = -(k - (len(small) - 1) / 2) * 14
            props.append(o)
    rbxlib.render_preview(os.path.join(out, "previews", "props.png"), props,
                          cam_loc=(0, -75, 22), look_at=(0, 0, 2), lens=30, size=(1400, 600),
                          sun_angle=(55, 0, -40), ground_z=-0.2)
    for k, (_, group) in enumerate(small):
        idx = all_objs.index(group)
        for o in group:
            o.location.x = -(idx % 5) * 28 + 56

    rows = (len(all_objs) + 4) // 5
    for row in range(rows):
        objs = [o for group in all_objs[row * 5:(row + 1) * 5] for o in group]
        rbxlib.render_preview(os.path.join(out, "previews", f"trees_{row + 1}.png"), objs,
                              cam_loc=(0, -105, 30), look_at=(0, 0, 17), lens=32, size=(1400, 650),
                              sun_angle=(55, 0, -40), ground_z=-0.2)


if __name__ == "__main__":
    main()
