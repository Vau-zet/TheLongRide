"""Realistischere Baeume fuer TheLongRide (von build_trees.py eingebunden).

Statt glatter Kugelballen:
  * Staemme mit Laengsrillen, Wurzelanlauf (Brettwurzeln) und Borkenplatten,
  * echte Verzweigung (Hauptast -> Aeste -> Zweige) mit Verjuengung,
  * tausende einzelne Blaetter / Nadelfedern, nach Licht getoent
    (oben hell, innen dunkel, vereinzelt welkes Laub),
  * Moos an den Wurzeln.
Jeder Baum bleibt je Materialgruppe unter 20000 Dreiecken.
Alle Teile stecken ineinander (nichts liegt buendig) -> kein Flackern.
"""

import math

import bmesh
from mathutils import Matrix, Vector

UP = Vector((0, 1, 0))


# ------------------------------------------------------------------ Grundlagen
def frame(d):
    up = Vector((0, 1, 0)) if abs(d.y) < 0.95 else Vector((1, 0, 0))
    s = d.cross(up).normalized()
    return s, s.cross(d).normalized()


def rot_dir(d, rng, lo, hi):
    d = d.normalized()
    helper = Vector((1, 0, 0)) if abs(d.x) < 0.9 else Vector((0, 0, 1))
    axis = d.cross(helper).normalized()
    axis = Matrix.Rotation(rng.uniform(0, 2 * math.pi), 3, d) @ axis
    return (Matrix.Rotation(math.radians(rng.uniform(lo, hi)), 3, axis) @ d).normalized()


def path(start, d, length, rng, bend=0.12, steps=6, gravity=0.0, lift=0.0):
    pts = [Vector(start)]
    d = d.normalized()
    seg = length / steps
    for i in range(steps):
        u = i / max(steps - 1, 1)
        d = (d + Vector((rng.uniform(-bend, bend), rng.uniform(-bend, bend) - gravity * u + lift * (1 - u) * 0.3,
                         rng.uniform(-bend, bend)))).normalized()
        pts.append(pts[-1] + d * seg)
    return pts


def trunk_mesh(b, group, pts, radii, seg, rng, groove=0.1, lobes=0, flare=0.7, flare_h=3.0, cap=True):
    """Rohr mit Laengsrillen (groove) und Wurzelanlauf (lobes) -> wirkt wie echte Rinde."""
    bm = bmesh.new()
    ph1, ph2, a0 = rng.uniform(0, 6.28), rng.uniform(0, 6.28), rng.uniform(0, 6.28)
    n1, n2 = rng.choice((3, 4, 5)), rng.choice((6, 7))
    rings = []
    for i, p in enumerate(pts):
        d = (pts[i + 1] - p) if i < len(pts) - 1 else (p - pts[i - 1])
        s, u = frame(d.normalized())
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            r = radii[i] * (1 + groove * (0.6 * math.sin(a * n1 + ph1) + 0.4 * math.sin(a * n2 + ph2)))
            if lobes and p.y < flare_h:
                f = (1 - max(p.y, 0) / flare_h) ** 2
                r *= 1 + flare * f * (0.5 + 0.5 * math.cos(lobes * (a - a0)))
            ring.append(bm.verts.new(p + (s * math.cos(a) + u * math.sin(a)) * r))
        rings.append(ring)
    for i in range(len(pts) - 1):
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    if cap:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    b.merge(group, bm, Matrix())


def add_leaf(bm, base, tip, width):
    """Blatt als gewoelbte Raute, 6 Dreiecke, von beiden Seiten sichtbar."""
    d = tip - base
    ln = d.length
    dn = d / ln
    s, u = frame(dn)
    mid = base + dn * ln * 0.42
    v0 = bm.verts.new(base)
    v1 = bm.verts.new(mid + s * width)
    v2 = bm.verts.new(mid - s * width)
    vt = bm.verts.new(tip)
    vb = bm.verts.new(mid + u * width * 0.35)
    for a, c in ((v0, v1), (v1, vt), (vt, v2), (v2, v0)):
        bm.faces.new((a, c, vb))
    bm.faces.new((v0, v2, vt, v1))
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if v0 in f.verts or vt in f.verts or vb in f.verts])


def add_card(bm, base, tip, width):
    """Nadelfeder: flache Raute, beidseitig (4 Dreiecke)."""
    d = tip - base
    ln = d.length
    dn = d / ln
    s, _u = frame(dn)
    mid = base + dn * ln * 0.38
    for flip in (1, -1):
        v0 = bm.verts.new(base)
        v1 = bm.verts.new(mid + s * width * flip)
        v2 = bm.verts.new(mid - s * width * flip)
        vt = bm.verts.new(tip)
        bm.faces.new((v0, v1, vt, v2))


class Leaves:
    """Sammelt Blaetter je Farbgruppe und schreibt sie am Ende in einem Rutsch."""

    def __init__(self, base, crown_c, crown_r, y0, y1, dry=0.0):
        self.base, self.c, self.r, self.y0, self.y1, self.dry = base, Vector(crown_c), max(crown_r, 1.0), y0, y1, dry
        self.bm = {}

    def group(self, pos, up_dir, rng):
        h = (pos.y - self.y0) / max(self.y1 - self.y0, 0.1)
        rad = math.hypot(pos.x - self.c.x, pos.z - self.c.z) / self.r
        score = h * 0.6 + rad * 0.5 + up_dir * 0.25 + rng.uniform(-0.18, 0.18)
        if self.dry and rng.random() < self.dry:
            return "Leaves_Dry"
        if score < 0.42:
            return self.base + "Dark"
        if score > 0.95:
            return self.base + "Light"
        return self.base

    def put(self, pos, d, length, rng, wide=0.36):
        g = self.group(pos, d.y, rng)
        bm = self.bm.get(g)
        if bm is None:
            bm = self.bm[g] = bmesh.new()
        add_leaf(bm, pos, pos + d * length, length * wide)

    def tuft(self, pos, out, count, size, rng, spread=75, droop=0.3, wide=0.36):
        """Blattbuschel um einen Zweigpunkt: faechert nach aussen und leicht nach unten."""
        for _ in range(count):
            d = rot_dir(out + Vector((0, 0.15, 0)), rng, 0, spread)
            d = (d + Vector((0, -droop * rng.random(), 0))).normalized()
            base = pos + Vector((rng.gauss(0, 1), rng.gauss(0, 0.7), rng.gauss(0, 1))) * size * 0.45
            self.put(base, d, size * rng.uniform(0.8, 1.3), rng, wide)

    def flush(self, b):
        for g, bm in self.bm.items():
            b.merge(g, bm, Matrix())


def bark_plates(b, trunk, r0, r1, group, rng, count, t0=0.03, t1=0.8, flare=1.0):
    """Borkenplatten/Risse: jede steckt zur Haelfte im Stamm."""
    n = len(trunk) - 1
    for _ in range(count):
        t = rng.uniform(t0, t1)
        idx = min(int(t * n), n - 1)
        p = trunk[idx].lerp(trunk[idx + 1], t * n - idx)
        r = r0 + (r1 - r0) * t
        a = rng.uniform(0, 2 * math.pi)
        out = Vector((math.cos(a), 0, math.sin(a)))
        ln = rng.uniform(1.0, 2.6) * flare
        w = rng.uniform(0.12, 0.3) * max(r, 0.4) ** 0.5
        b.box(group, tuple(p + out * (r - 0.03)), (0.2, ln, w), bevel=0.0, seg=1,
              rot=Matrix.Rotation(-a, 4, "Y") @ Matrix.Rotation(math.radians(rng.uniform(-8, 8)), 4, "Z"))


def moss(b, radius, rng, count=4):
    for _ in range(count):
        a = rng.uniform(0, 2 * math.pi)
        d = radius * rng.uniform(1.0, 1.7)
        b.ico("Moss", (math.cos(a) * d, 0.3, math.sin(a) * d), radius * rng.uniform(0.3, 0.55),
              scale=(1.0, 0.4, 1.0), subdiv=1, jitter=0.2, rng=rng)


# ---------------------------------------------------------------- Laubbaeume
def grow(b, ctx, leaves, p0, d, length, r0, level, rng):
    """Ast -> Unteraeste -> Zweige. Am Ende und entlang der Zweige sitzen Blattbuschel."""
    steps = 6 if level == 0 else (4 if level == 1 else 3)
    pts = path(p0, d, length, rng, bend=ctx["bend"], steps=steps, gravity=ctx["gravity"] * (level + 1),
               lift=ctx["lift"])
    r1 = r0 * ctx["taper"]
    radii = [r0 + (r1 - r0) * i / steps for i in range(steps + 1)]
    seg = 8 if level == 0 else (5 if level == 1 else 3)
    trunk_mesh(b, ctx["bark"], pts, radii, seg, rng, groove=0.05 if level == 0 else 0.0, cap=True)
    out = (pts[-1] - ctx["center"])
    out.y = 0
    out = out.normalized() if out.length > 0.01 else Vector((1, 0, 0))
    if level >= ctx["levels"]:
        leaves.tuft(pts[-1], (out + (pts[-1] - pts[-2]).normalized()).normalized(), ctx["tuft"], ctx["leaf"], rng,
                    wide=ctx["wide"])
        for i in range(2, len(pts) - 1):
            leaves.tuft(pts[i], out, ctx["tuft"] // 3, ctx["leaf"], rng, wide=ctx["wide"])
        return
    lo, hi = ctx["children"]
    for _ in range(rng.randint(lo, hi)):
        t = rng.uniform(0.35, 0.95)
        idx = min(int(t * (len(pts) - 1)), len(pts) - 2)
        p = pts[idx].lerp(pts[idx + 1], 0.5)
        nd = rot_dir(pts[-1] - pts[0], rng, ctx["spread"][0], ctx["spread"][1])
        nd = (nd + UP * ctx["up_bias"]).normalized()
        grow(b, ctx, leaves, p, nd, length * ctx["shrink"], r1 * 0.8, level + 1, rng)
    # kleine Zweige entlang des Astes, damit die Krone nicht hohl wirkt
    if level >= 1:
        leaves.tuft(pts[-2], out, ctx["tuft"] // 2, ctx["leaf"], rng, wide=ctx["wide"])


def broadleaf(b, rng, bark, leaf, trunk_h, trunk_r, top_r, limbs, limb_len, crown_r, leaf_len, tuft, levels=2,
              lobes=6, groove=0.12, children=(2, 3), spread=(28, 58), limb_angle=(30, 66), shrink=0.7,
              up_bias=0.25, gravity=0.02, dry=0.06, wide=0.36, ridges=40, mossy=True, lean=0.05):
    trunk = path((0, -0.5, 0), UP, trunk_h, rng, bend=lean, steps=7)
    radii = [trunk_r * (1 - 0.6 * (i / 7) ** 0.8) if i else trunk_r * 1.05 for i in range(8)]
    radii[-1] = top_r
    trunk_mesh(b, bark, trunk, radii, 16, rng, groove=groove, lobes=lobes, flare=0.9, flare_h=3.2)
    if ridges:
        bark_plates(b, trunk, trunk_r, top_r, "Bark_Dark", rng, ridges, 0.02, 0.95, flare=1.2)
    if mossy:
        moss(b, trunk_r, rng, 4)
    top = trunk[-1]
    cy0 = trunk_h * 0.7
    leaves = Leaves(leaf, (top.x, trunk_h, top.z), crown_r, cy0, trunk_h + crown_r * 1.4, dry)
    ctx = dict(bark=bark, bend=0.2, gravity=gravity, lift=0.0, taper=0.62, levels=levels, tuft=tuft, leaf=leaf_len,
               children=children, spread=spread, up_bias=up_bias, shrink=shrink, center=Vector((top.x, 0, top.z)),
               wide=wide)
    for i in range(limbs):
        start = trunk[-1].lerp(trunk[-3], rng.uniform(0, 0.6)) if i else top
        d = rot_dir(UP, rng, limb_angle[0], limb_angle[1])
        grow(b, ctx, leaves, start, d, limb_len * rng.uniform(0.85, 1.15), trunk_r * 0.5, 0, rng)
    leaves.tuft(top + Vector((0, 1.0, 0)), UP, tuft, leaf_len, rng, spread=90, wide=wide)
    leaves.flush(b)


def oak(b, rng):
    broadleaf(b, rng, "Bark_Grey", "Leaves_Oak", trunk_h=rng.uniform(5.5, 7.5), trunk_r=2.0, top_r=1.2, limbs=6,
              limb_len=9.5, crown_r=11, leaf_len=2.2, tuft=34, levels=2, groove=0.14, lobes=7, children=(3, 4),
              spread=(30, 62), limb_angle=(34, 70), up_bias=0.2, gravity=0.03, ridges=56)


def beech(b, rng):
    broadleaf(b, rng, "Bark_Grey", "Leaves_Beech", trunk_h=rng.uniform(10, 13), trunk_r=1.7, top_r=0.9, limbs=6,
              limb_len=9.0, crown_r=8, leaf_len=1.9, tuft=30, levels=2, groove=0.05, lobes=5,
              spread=(24, 50), limb_angle=(22, 52), up_bias=0.32, ridges=10, dry=0.03)


def maple(b, rng):
    broadleaf(b, rng, "Bark_Grey", "Leaves_Maple", trunk_h=rng.uniform(6.5, 9), trunk_r=1.5, top_r=0.9, limbs=5,
              limb_len=8.5, crown_r=9, leaf_len=2.2, tuft=26, levels=2, groove=0.08, lobes=5,
              spread=(24, 52), limb_angle=(24, 56), up_bias=0.42, wide=0.5, dry=0.1, ridges=22)


def birch(b, rng):
    h = rng.uniform(22, 28)
    trunk = path((0, -0.5, 0), UP, h, rng, bend=0.06, steps=9)
    radii = [0.72 * (1 - 0.85 * (i / 9)) + 0.05 for i in range(10)]
    trunk_mesh(b, "Bark_Birch", trunk, radii, 14, rng, groove=0.04, lobes=4, flare=0.5, flare_h=1.6)
    for _ in range(90):  # dunkle Querstreifen der Birkenrinde
        t = rng.uniform(0.02, 0.9)
        idx = min(int(t * 9), 8)
        p = trunk[idx].lerp(trunk[idx + 1], t * 9 - idx)
        r = 0.72 * (1 - 0.85 * t) + 0.05
        a = rng.uniform(0, 2 * math.pi)
        b.box("Bark_Dark", tuple(p + Vector((math.cos(a), 0, math.sin(a))) * (r - 0.02)),
              (0.12, rng.uniform(0.05, 0.16), rng.uniform(0.25, 0.8)), bevel=0.0, seg=1,
              rot=Matrix.Rotation(-a, 4, "Y"))
    moss(b, 0.7, rng, 2)
    leaves = Leaves("Leaves_Birch", (0, h * 0.8, 0), 4.5, h * 0.4, h * 1.02, 0.08)
    ctx = dict(bark="Bark_Birch", bend=0.22, gravity=0.12, lift=0.0, taper=0.5, levels=2, tuft=20, leaf=0.95,
               children=(2, 3), spread=(18, 42), up_bias=0.0, shrink=0.64, center=Vector((0, 0, 0)), wide=0.4)
    for _ in range(rng.randint(11, 14)):
        y = rng.uniform(h * 0.36, h * 0.96)
        idx = min(int(y / h * 9), 8)
        start = trunk[idx].lerp(trunk[idx + 1], 0.5)
        d = rot_dir(UP, rng, 32, 68)
        grow(b, ctx, leaves, start, d, rng.uniform(4.0, 6.5), 0.18, 0, rng)
    leaves.tuft(trunk[-1], UP, 20, 0.95, rng, spread=80)
    leaves.flush(b)


# ------------------------------------------------------------------ Nadelbaeume
def conifer(b, rng, h, base_r, bark, leaf, whorls, per, droop, gap, width, spray, twigs, cards=2, min_reach=0.9):
    trunk = path((0, -0.5, 0), UP, h, rng, bend=0.015, steps=10)
    radii = [base_r * (1 - 0.93 * (i / 10) ** 0.75) + 0.08 for i in range(11)]
    trunk_mesh(b, bark, trunk, radii, 16, rng, groove=0.1, lobes=6, flare=0.8, flare_h=2.4)
    bark_plates(b, trunk, base_r, 0.1, "Bark_Dark", rng, 34, 0.02, 0.4)
    moss(b, base_r, rng, 3)
    y0 = h * gap + 1.0
    b.cyl(leaf + "Dark", (0, (y0 + h) / 2, 0), h * 0.045, h - y0, axis="y", seg=9, radius2=0.3)
    bms = {}

    def put(g, base, tip, w):
        bm = bms.get(g)
        if bm is None:
            bm = bms[g] = bmesh.new()
        add_card(bm, base, tip, w)

    for i in range(whorls):
        t = i / (whorls - 1)
        y = h * (gap + (0.97 - gap) * t) + rng.uniform(-0.3, 0.3)
        reach = ((1 - t) ** 0.85) * rng.uniform(0.9, 1.1) * h * width + min_reach
        n = per + rng.randint(-1, 1)
        rot0 = rng.uniform(0, 2 * math.pi)
        for k in range(n):
            if rng.random() < 0.1 and t < 0.8:
                continue
            a = rot0 + 2 * math.pi * k / n + rng.uniform(-0.25, 0.25)
            hd = Vector((math.cos(a), 0, math.sin(a)))
            p0 = Vector((0, y, 0))
            ln = reach * rng.uniform(0.78, 1.1)
            mid = p0 + hd * ln * 0.5 + Vector((0, -droop * ln * 0.35, 0))
            tip = p0 + hd * ln + Vector((0, ln * (0.1 - droop * 0.4), 0))
            b.tube(bark, [tuple(p0), tuple(mid), tuple(tip)], 0.13 + 0.09 * (1 - t), seg=4, taper_to=0.03)
            side = Vector((-hd.z, 0, hd.x))
            for j in range(twigs):
                u = 0.22 + 0.74 * (j + 0.5) / twigs
                bp = p0.lerp(mid, min(u * 2, 1)) if u < 0.5 else mid.lerp(tip, (u - 0.5) * 2)
                tl = ln * (0.5 * (1 - u) + 0.14) + 0.4 + 0.9 * t
                for sg in (-1, 1):
                    td = (hd * 0.62 + side * sg * 0.78 + Vector((0, -droop * 0.8, 0))).normalized()
                    for c in range(cards):
                        cd = (td + side * sg * (c - (cards - 1) / 2) * 0.35 + Vector((0, 0.05, 0))).normalized()
                        base = bp + td * tl * 0.15
                        g = leaf
                        r = rng.random()
                        if (t < 0.25 and r < 0.6) or u < 0.28:
                            g = leaf + "Dark"
                        elif u > 0.7 and r < 0.6:
                            g = leaf + "Light"
                        put(g, base, base + cd * max(tl, 0.6) * rng.uniform(0.85, 1.15) * spray,
                            max(tl, 0.6) * spray * 0.26)
            # Astspitze: dichter Fuesschel
            for c in range(3):
                cd = rot_dir((tip - mid).normalized() + Vector((0, 0.1, 0)), rng, 0, 35)
                put(leaf + "Light" if rng.random() < 0.5 else leaf, tip, tip + cd * spray * 1.3, spray * 0.3)
    top = Vector((0, h, 0))
    for c in range(7):
        d = rot_dir(UP, rng, 0, 28)
        put(leaf + "Light", top + Vector((0, -1.5, 0)), top + d * 3.0, 0.5)
    trunk_mesh(b, bark, [Vector((0, h - 0.5, 0)), Vector((0, h + 1.4, 0)), Vector((0, h + 3.0, 0))],
               [0.3, 0.16, 0.02], 5, rng, groove=0.0)
    for g, bm in bms.items():
        b.merge(g, bm, Matrix())


def spruce(b, rng):
    conifer(b, rng, rng.uniform(30, 38), 1.0, "Bark_Brown", "Leaves_Spruce", whorls=19, per=6, droop=0.5, gap=0.1,
            width=0.2, spray=1.25, twigs=5, cards=3, min_reach=1.4)


def fir(b, rng):
    conifer(b, rng, rng.uniform(36, 44), 1.1, "Bark_Grey", "Leaves_Fir", whorls=20, per=6, droop=0.15, gap=0.16,
            width=0.17, spray=1.3, twigs=6, cards=3, min_reach=2.3)


def pine(b, rng):
    """Kiefer: hoher, roetlicher Stamm mit Schuppenborke, Schirmkrone aus Nadelbuescheln."""
    h = rng.uniform(32, 40)
    trunk = path((0, -0.5, 0), UP, h, rng, bend=0.05, steps=10)
    radii = [1.0 * (1 - 0.8 * (i / 10) ** 0.9) + 0.1 for i in range(11)]
    trunk_mesh(b, "Bark_Brown", trunk, radii, 16, rng, groove=0.14, lobes=6, flare=0.8, flare_h=2.6)
    bark_plates(b, trunk, 1.0, 0.2, "Bark_Dark", rng, 70, 0.02, 0.7, flare=1.5)
    bark_plates(b, trunk, 1.0, 0.2, "Bark_Grey", rng, 16, 0.02, 0.4)
    moss(b, 1.0, rng, 3)
    for _ in range(9):  # tote Aststummel
        y = rng.uniform(h * 0.2, h * 0.62)
        d = rot_dir(UP, rng, 65, 105)
        p = Vector((0, y, 0))
        b.tube("Bark_Dark", [tuple(p), tuple(p + d * rng.uniform(0.8, 2.6))], 0.15, seg=4, taper_to=0.04)
    bms = {}

    def put(g, base, tip, w):
        bm = bms.get(g)
        if bm is None:
            bm = bms[g] = bmesh.new()
        add_card(bm, base, tip, w)

    def tuft(c, r):
        for _ in range(44):
            d = Vector((rng.gauss(0, 1), rng.gauss(0, 0.6), rng.gauss(0, 1))).normalized()
            base = c + d * r * 0.2
            g = "Leaves_Pine"
            if d.y < -0.15:
                g = "Leaves_PineDark"
            elif d.y > 0.3 and rng.random() < 0.7:
                g = "Leaves_PineLight"
            put(g, base, base + d * r * rng.uniform(0.8, 1.15), r * 0.085)

    for _ in range(rng.randint(9, 12)):
        y = rng.uniform(h * 0.66, h * 0.96)
        d = rot_dir(UP, rng, 50, 85)
        pts = path((0, y, 0), d, rng.uniform(4.5, 8.5), rng, bend=0.2, steps=4)
        trunk_mesh(b, "Bark_Brown", pts, [0.4, 0.34, 0.26, 0.18, 0.1], 6, rng, groove=0.0)
        for p in pts[2:]:
            for _ in range(rng.randint(2, 3)):
                tuft(p + Vector((rng.uniform(-1, 1), rng.uniform(0.1, 0.9), rng.uniform(-1, 1))), rng.uniform(1.6, 2.2))
    tuft(Vector((0, h + 0.5, 0)), 2.2)
    for g, bm in bms.items():
        b.merge(g, bm, Matrix())


REPLACE = {"Oak": oak, "Beech": beech, "Maple": maple, "Birch": birch, "Spruce": spruce, "Fir": fir, "Pine": pine}
