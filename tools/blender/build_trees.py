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


def branch(b, bark, leaves, start, direction, length, radius, depth, rng, cfg):
    pts = curve_points(start, direction, length, rng, bend=cfg["bend"], gravity=cfg.get("gravity", 0))
    b.tube(bark, [tuple(p) for p in pts], radius, seg=cfg["seg"], taper_to=radius * cfg["taper"])
    if depth <= 0:
        if leaves:
            r = cfg["leaf_size"] * rng.uniform(0.8, 1.2)
            b.ico(leaves, tuple(pts[-1]), r, scale=(1, cfg.get("leaf_flat", 0.75), 1), subdiv=2,
                  jitter=0.22, rng=rng)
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

def spruce(b, rng):
    h = rng.uniform(32, 40)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.02, steps=8)
    b.tube("Bark_Brown", [tuple(p) for p in trunk], 1.0, seg=10, taper_to=0.12)
    roots(b, "Bark_Brown", 1.0, rng, count=4)
    layers = 10
    for i in range(layers):
        t = i / (layers - 1)
        y = h * (0.22 + 0.72 * t)
        radius = (1 - t) * rng.uniform(7.5, 9.0) + 1.2
        depth = 5.5 - 2.5 * t
        bm_center = (rng.uniform(-0.3, 0.3), y, rng.uniform(-0.3, 0.3))
        b.cyl("Leaves_Spruce", bm_center, radius, depth, axis="y", seg=11, radius2=0.25,
              rot=Matrix.Rotation(rng.uniform(0, math.pi), 4, "Y"))
        # Zweigspitzen, damit der Rand nicht glatt wirkt
        for k in range(7):
            a = 2 * math.pi * k / 7 + rng.uniform(-0.2, 0.2)
            tip = Vector((math.cos(a) * radius * 1.02, y - depth * 0.45, math.sin(a) * radius * 1.02))
            b.cyl("Leaves_Spruce", tuple(tip), 0.9, 1.8, axis="y", seg=5, radius2=0.1,
                  rot=Matrix.Rotation(-a, 4, "Y") @ Matrix.Rotation(math.radians(-35), 4, "X"))
    b.cyl("Leaves_Spruce", (0, h + 1.0, 0), 1.0, 3.5, axis="y", seg=7, radius2=0.05)


def pine(b, rng):
    h = rng.uniform(34, 42)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.05, steps=8)
    b.tube("Bark_Brown", [tuple(p) for p in trunk], 1.1, seg=10, taper_to=0.25)
    roots(b, "Bark_Brown", 1.1, rng, count=4)
    # abgestorbene Aststummel unten
    for _ in range(6):
        y = rng.uniform(h * 0.2, h * 0.6)
        d = rotate_random(UP, rng, 70, 100)
        p = Vector((0, y, 0))
        b.tube("Bark_Brown", [tuple(p), tuple(p + d * rng.uniform(1.2, 2.5))], 0.18, seg=5, taper_to=0.05)
    cfg = dict(bend=0.12, seg=6, taper=0.55, children=(1, 2), spread=(25, 45), shrink=0.6,
               leaf_size=4.2, leaf_flat=0.45, up_bias=0.3)
    for _ in range(rng.randint(6, 8)):
        y = rng.uniform(h * 0.68, h * 0.95)
        d = rotate_random(UP, rng, 55, 85)
        branch(b, "Bark_Brown", "Leaves_Pine", Vector((0, y, 0)), d, rng.uniform(6, 9), 0.45, 1, rng, cfg)
    b.ico("Leaves_Pine", (0, h + 0.5, 0), 4.5, scale=(1, 0.5, 1), subdiv=2, jitter=0.2, rng=rng)


def oak(b, rng):
    h = rng.uniform(8, 11)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.08, steps=5)
    b.tube("Bark_Grey", [tuple(p) for p in trunk], 2.0, seg=12, taper_to=1.4)
    roots(b, "Bark_Grey", 2.0, rng, count=6)
    cfg = dict(bend=0.18, seg=7, taper=0.6, children=(2, 3), spread=(25, 50), shrink=0.65,
               leaf_size=5.0, leaf_flat=0.7, up_bias=0.35)
    top = trunk[-1]
    for _ in range(rng.randint(4, 5)):
        d = rotate_random(UP, rng, 25, 60)
        branch(b, "Bark_Grey", "Leaves_Oak", top, d, rng.uniform(9, 12), 1.1, 2, rng, cfg)


def birch(b, rng):
    h = rng.uniform(24, 30)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.06, steps=8)
    b.tube("Bark_Birch", [tuple(p) for p in trunk], 0.75, seg=9, taper_to=0.12)
    # schwarze Rindenflecken
    for _ in range(40):
        t = rng.uniform(0.05, 0.8)
        idx = int(t * (len(trunk) - 1))
        p = trunk[idx].lerp(trunk[idx + 1], rng.random())
        r = 0.75 + (0.12 - 0.75) * t
        a = rng.uniform(0, 2 * math.pi)
        pos = p + Vector((math.cos(a), 0, math.sin(a))) * (r + 0.01)
        b.box("Bark_Dark", tuple(pos), (0.08, rng.uniform(0.08, 0.25), rng.uniform(0.3, 0.8)),
              rot=Matrix.Rotation(-a, 4, "Y"))
    cfg = dict(bend=0.2, seg=5, taper=0.5, children=(1, 2), spread=(20, 40), shrink=0.6,
               leaf_size=2.8, leaf_flat=0.8, up_bias=0.1, gravity=0.06)
    for _ in range(rng.randint(8, 11)):
        y = rng.uniform(h * 0.45, h * 0.95)
        idx = min(int(y / h * (len(trunk) - 1)), len(trunk) - 2)
        d = rotate_random(UP, rng, 40, 70)
        branch(b, "Bark_Birch", "Leaves_Birch", trunk[idx], d, rng.uniform(4, 7), 0.22, 1, rng, cfg)


def dead(b, rng):
    h = rng.uniform(16, 22)
    trunk = curve_points((0, -0.5, 0), UP, h, rng, bend=0.22, steps=7)
    b.tube("Bark_Dark", [tuple(p) for p in trunk], 1.3, seg=9, taper_to=0.2)
    roots(b, "Bark_Dark", 1.3, rng, count=5)
    cfg = dict(bend=0.35, seg=5, taper=0.45, children=(2, 3), spread=(30, 70), shrink=0.62,
               leaf_size=0, up_bias=0.0, gravity=0.05)
    for _ in range(rng.randint(5, 7)):
        t = rng.uniform(0.35, 0.95)
        idx = min(int(t * (len(trunk) - 1)), len(trunk) - 2)
        d = rotate_random(UP, rng, 35, 95)
        branch(b, "Bark_Dark", None, trunk[idx], d, rng.uniform(5, 9), 0.45, 2, rng, cfg)


TREES = [
    ("Spruce_A", spruce, 11), ("Spruce_B", spruce, 12),
    ("Pine_A", pine, 21), ("Pine_B", pine, 22),
    ("Oak_A", oak, 31), ("Oak_B", oak, 32),
    ("Birch_A", birch, 41), ("Birch_B", birch, 42),
    ("Dead_A", dead, 51), ("Dead_B", dead, 52),
]


def main():
    out = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
    tree_dir = os.path.join(out, "Trees")
    os.makedirs(tree_dir, exist_ok=True)
    os.makedirs(os.path.join(out, "previews"), exist_ok=True)
    rbxlib.reset_scene()

    all_objs = []
    for i, (name, fn, seed) in enumerate(TREES):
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

    for row in range(2):
        objs = [o for group in all_objs[row * 5:(row + 1) * 5] for o in group]
        rbxlib.render_preview(os.path.join(out, "previews", f"trees_{row + 1}.png"), objs,
                              cam_loc=(0, -105, 30), look_at=(0, 0, 17), lens=32, size=(1400, 650),
                              sun_angle=(55, 0, -40))


if __name__ == "__main__":
    main()
