"""Texturiertes Reh (realistischer): Hautform aus build_wildlife.py, Fellfarben als Vertexfarben + Fell-Rauschen,
in EINE Textur (UV-Atlas) gebacken. Kein Haarbuendel mehr.

Aufruf:  python build_deer_tex.py <ausgabeordner>
Ergebnis: <aus>/Props/Deer.fbx, <aus>/Deer_Color.png (2048x2048), <aus>/DeerRig.luau, <aus>/previews/wildlife*.png
Die PNG muss einmal in Roblox Studio hochgeladen werden (Asset Manager > Bilder); die Bild-ID kommt in
src/server/Systems/Wildlife.luau (DEER_TEXTURE). Ohne ID bleibt das Reh einfarbig (Materialfarben).
"""
import math
import os
import sys

import bpy
from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rbxlib  # noqa: E402
import build_wildlife as bw  # noqa: E402

TEX = 2048


def lin(r, g, b):
    return Vector((rbxlib.srgb(r), rbxlib.srgb(g), rbxlib.srgb(b)))


def smooth(a, b, x):
    if a == b:
        return 0.0
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def mix(c1, c2, t):
    return c1 * (1 - t) + c2 * t


BACK = lin(138, 84, 44)
FLANK = lin(176, 112, 62)
BELLY = lin(226, 204, 168)
RUMP = lin(244, 232, 210)
LEG = lin(168, 124, 80)
LEGDARK = lin(110, 76, 48)
FACE = lin(120, 80, 48)
CHEEK = lin(158, 128, 96)
MUZZLE = lin(214, 190, 150)
NOSE = lin(22, 18, 16)
EAR_OUT = lin(150, 92, 52)
EAR_IN = lin(214, 170, 150)
HOOF = lin(34, 28, 26)
ANTLER = lin(172, 146, 104)
EYE = lin(18, 10, 6)
CREAM = lin(222, 204, 176)


def vcol(name, p, n):
    """Farbe an Punkt p (Roblox-Raum, x Seite, y oben, z hinten) mit Normale n."""
    v = noise.noise(p * 2.2) * 0.5 + noise.noise(p * 7.0) * 0.25
    if name.startswith("Eye_Dark"):
        return EYE
    if name.startswith("Hoof"):
        return HOOF
    if name.startswith("Antler"):
        base = ANTLER
        return mix(lin(120, 92, 60), base, smooth(6.0, 6.5, p.y))
    if name.startswith("Fur_Light_HeadEarIn"):
        return EAR_IN
    if name.startswith("Fur_Light"):
        return CREAM
    if name.startswith("Fur_Dark"):
        return FACE
    if "HeadEars" in name:
        return mix(EAR_OUT, lin(90, 60, 40), smooth(0.3, 1.0, abs(n.x)) * 0.3)
    # Grundfell: Ruecken dunkler, Flanke heller, Unterseite creme
    c = mix(FLANK, BACK, smooth(0.2, 0.95, n.y) * 0.85)
    c = mix(c, FLANK * 1.12, max(0.0, v) * 0.5)
    belly = smooth(0.05, -0.55, n.y)
    if "Leg" not in name and "Head" not in name:
        c = mix(c, BELLY, belly * smooth(5.2, 3.9, p.y + 0.0) * 0.95 + belly * 0.0)
    if "Body" in name:
        # Kehle/Hals-Unterseite heller, Kruppe weiss (Spiegel, herzfoermig von hinten)
        c = mix(c, BELLY, smooth(0.35, -0.3, n.y) * smooth(-1.9, -2.7, p.z))
        sx = abs(p.x)
        rump = smooth(2.05, 2.45, p.z) * smooth(0.62, 0.3, sx) * smooth(3.8, 4.1, p.y) * smooth(-0.1, 0.5, n.z)
        c = mix(c, RUMP, rump)
    if "Tail" in name:
        c = mix(c, RUMP, 0.9)
    if "Leg" in name:
        h = smooth(2.9, 1.6, p.y)
        c = mix(c, LEG, h * 0.8)
        if "Low" in name:
            c = mix(c, LEGDARK, smooth(0.9, 0.6, p.y) * 0.7)
        # Innenseite heller
        c = mix(c, BELLY, smooth(0.2, 0.9, -abs(n.x)) * 0.0)
    if "Head" in name:
        z = p.z
        c = mix(FACE, CHEEK, smooth(-3.55, -3.95, z) * 0.9)
        c = mix(c, EAR_OUT, smooth(0.6, 1.0, n.y) * smooth(-3.5, -3.1, z) * 0.6)
        c = mix(c, MUZZLE, smooth(-3.9, -4.2, z) * 0.85)
        c = mix(c, lin(60, 40, 28), smooth(0.7, 1.0, n.y) * smooth(-3.85, -4.15, z) * 0.7)  # Nasenruecken
        chin = smooth(-0.2, -0.8, n.y) * smooth(-3.95, -4.15, z)
        c = mix(c, lin(240, 236, 228), chin)
        c = mix(c, NOSE, smooth(-4.3, -4.45, z) * smooth(0.0, 0.5, n.y + 0.5))
        c = mix(c, BELLY, smooth(0.3, -0.6, n.y) * smooth(-3.3, -3.0, z) * 0.9)  # Kehlfleck
    return c * (0.92 + 0.16 * (v + 0.5))


def paint(o):
    me = o.data
    attr = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    M = o.matrix_world
    M3 = M.to_3x3()
    for v in me.vertices:
        pb = M @ v.co
        nb = (M3 @ v.normal).normalized()
        p = Vector((-pb.x, pb.z, pb.y))
        n = Vector((-nb.x, nb.z, nb.y))
        c = vcol(o.name, p, n)
        attr.data[v.index].color = (min(c.x, 1.0), min(c.y, 1.0), min(c.z, 1.0), 1.0)


def bake_material(o, image):
    mat = bpy.data.materials.new("bake_" + o.name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    col = nt.nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Col"
    # Fell-Rauschen (Strichel + Sprenkel), nur Helligkeit
    pos = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (70, 22, 70)
    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = 1.0
    n1.inputs["Detail"].default_value = 6.0
    n2 = nt.nodes.new("ShaderNodeTexVoronoi")
    n2.inputs["Scale"].default_value = 130.0
    ramp = nt.nodes.new("ShaderNodeMapRange")
    ramp.inputs["From Min"].default_value = 0.2
    ramp.inputs["From Max"].default_value = 0.8
    ramp.inputs["To Min"].default_value = 0.6
    ramp.inputs["To Max"].default_value = 1.3
    ramp2 = nt.nodes.new("ShaderNodeMapRange")
    ramp2.inputs["From Min"].default_value = 0.0
    ramp2.inputs["From Max"].default_value = 0.35
    ramp2.inputs["To Min"].default_value = 0.8
    ramp2.inputs["To Max"].default_value = 1.15
    mul1 = nt.nodes.new("ShaderNodeMix")
    mul1.data_type = "RGBA"
    mul1.blend_type = "MULTIPLY"
    mul1.inputs[0].default_value = 1.0
    mul2 = nt.nodes.new("ShaderNodeMix")
    mul2.data_type = "RGBA"
    mul2.blend_type = "MULTIPLY"
    mul2.inputs[0].default_value = 1.0
    nt.links.new(pos.outputs["Position"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], n1.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], n2.inputs["Vector"])
    nt.links.new(n1.outputs["Fac"], ramp.inputs["Value"])
    nt.links.new(n2.outputs["Distance"], ramp2.inputs["Value"])
    nt.links.new(col.outputs["Color"], mul1.inputs[6])
    nt.links.new(ramp.outputs["Result"], mul1.inputs[7]) if False else None
    # Helligkeit als Grauwert
    g1 = nt.nodes.new("ShaderNodeCombineColor")
    nt.links.new(ramp.outputs["Result"], g1.inputs[0])
    nt.links.new(ramp.outputs["Result"], g1.inputs[1])
    nt.links.new(ramp.outputs["Result"], g1.inputs[2])
    g2 = nt.nodes.new("ShaderNodeCombineColor")
    nt.links.new(ramp2.outputs["Result"], g2.inputs[0])
    nt.links.new(ramp2.outputs["Result"], g2.inputs[1])
    nt.links.new(ramp2.outputs["Result"], g2.inputs[2])
    nt.links.new(g1.outputs["Color"], mul1.inputs[7])
    nt.links.new(mul1.outputs[2], mul2.inputs[6])
    nt.links.new(g2.outputs["Color"], mul2.inputs[7])
    nt.links.new(mul2.outputs[2], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    nt.nodes.active = tex
    o.data.materials.clear()
    o.data.materials.append(mat)
    return mat


def preview_material(o, image):
    mat = bpy.data.materials.new("pv_" + o.name)
    mat.use_nodes = True
    nt = mat.node_tree
    b = nt.nodes["Principled BSDF"]
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = image
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    o.data.materials.clear()
    o.data.materials.append(mat)


def main():
    out = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
    os.makedirs(os.path.join(out, "Props"), exist_ok=True)
    os.makedirs(os.path.join(out, "previews"), exist_ok=True)
    rbxlib.reset_scene()
    b = rbxlib.Builder()
    bw.deer(b)
    objs = b.build_objects() + bw.deer_skins()
    for o in objs:
        o.data.materials.clear()
    total = sum(rbxlib.triangle_count(o) for o in objs)
    print("  Deer %d Dreiecke in %d Teilen" % (total, len(objs)))
    for o in objs:
        if rbxlib.triangle_count(o) > 20000:
            raise SystemExit(o.name + " zu gross")
        paint(o)
    parts, joints = bw.rig_data(objs)
    bw.write_rig(os.path.join(out, "DeerRig.luau"), parts, joints)

    # UV-Atlas ueber alle Teile
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(70), island_margin=0.004)
    bpy.ops.uv.pack_islands(margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Backen
    img = bpy.data.images.new("Deer_Color", TEX, TEX)
    for o in objs:
        bake_material(o, img)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 4
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.bake(type="EMIT", margin=6, use_clear=True)
    png = os.path.join(out, "Deer_Color.png")
    img.filepath_raw = png
    img.file_format = "PNG"
    img.save()
    print("Textur", png)

    # Export mit schlichten Materialien (Namensvorsilbe), Textur setzt das Spiel
    for o in objs:
        o.data.materials.clear()
        o.data.materials.append(rbxlib.material(o.name))
        for p in o.data.polygons:
            p.use_smooth = True
    rbxlib.export_fbx(os.path.join(out, "Props", "Deer.fbx"), objs)

    for o in objs:
        preview_material(o, img)
        o.rotation_euler.z += math.radians(-35)
    bpy.context.view_layer.update()
    rbxlib.render_preview(os.path.join(out, "previews", "wildlife.png"), objs, cam_loc=(14, -16, 7),
                          look_at=(0, 0, 4), lens=40, size=(1000, 700), samples=48, sun_angle=(55, 0, -40), ground_z=0)
    rbxlib.render_preview(os.path.join(out, "previews", "wildlife_head.png"), objs, cam_loc=(-6.5, -12.5, 7.4),
                          look_at=(-1.6, -2.4, 5.3), lens=55, size=(1000, 700), samples=32, sun_angle=(55, 0, -40), ground_z=0)


if __name__ == "__main__":
    main()
