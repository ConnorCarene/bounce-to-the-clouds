"""Galaxy mutation textures for every critter except Puff (Puff: build_puff_galaxy.py).

Opens <Species>.blend from the project root (same meshes and UVs as <Species>.fbx, checked
2026-12-18), then bakes the same procedural Galaxy pattern as Puff (galaxy_nodes() from
build_puff_galaxy.py) into a ColorMap + RoughnessMap per skin part, for Roblox
SurfaceAppearance. All parts share the origin, so the pattern is continuous across parts.

Skin parts = every mesh in <Species>_Default that is not face, outline or blush.
Parts that were the main body colour get the deep nebula; the other colour (bellies, bands,
wings, beak...) gets a lighter violet nebula so two-tone critters keep their pattern.

Run headless:
  python build_critter_galaxy.py [Species ...] [--res 1024] [--render]
Outputs: art/critters/<species>/galaxy/textures/<Part>_Galaxy_{Color,Rough}.png
         art/critters/<species>/galaxy/renders/<species>-galaxy-turnaround.png (--render)
"""

import math
import os
import sys

import bpy  # noqa: E402  (bpy before bmesh with pip bpy)

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ARGS = [a for a in sys.argv[1:] if a != "--"]
sys.argv = [sys.argv[0]]  # build_puff_galaxy reads its own args at import
import build_puff_galaxy as G  # noqa: E402
import build_puff as P  # noqa: E402
from mathutils import Vector  # noqa: E402


def arg(name, default):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


RES = int(arg("--res", "1024"))
ALL = ["Drifflet", "Fluffkin", "Flitwing", "Ribboneel", "Diamondback"]
SPECIES = [a for a in ARGS if a in ALL] or ALL

# The material of each species' main body colour; every other skin part is an accent.
MAIN_MATERIAL = {
    "Drifflet": "M_Body",
    "Fluffkin": "M_Body",
    "Flitwing": "M_Coral",
    "Ribboneel": "M_Body",
    "Diamondback": "M_Shell",
}
NEBULA_MAIN = list(G.NEBULA)
NEBULA_ACCENT = [(0.28, "3A2478"), (0.46, "5A38B0"), (0.6, "7A52D6"), (0.74, "A478EE"), (0.88, "DDA0F6")]

FACE_WORDS = ("eye", "pupil", "iris", "shine", "highlight", "gloss", "mouth", "brow", "lash",
              "tongue", "teeth", "tooth", "face")


def kind_of(name):
    low = name.lower()
    if any(w in low for w in FACE_WORDS):
        return "face"
    if "outline" in low:
        return "outline"
    if "blush" in low or "cheek" in low:
        return "blush"
    return "skin"


def area(ob):
    m = ob.matrix_world
    return sum(p.area for p in ob.data.polygons) * abs(m.determinant()) ** (2 / 3)


def tex_size(a, biggest):
    # texel density follows the biggest part; power of two, 128..RES
    s = RES * math.sqrt(a / biggest)
    p = 128
    while p < s and p < RES:
        p *= 2
    return p


def bake_species(sp, render):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, f"{sp}.blend"))
    out = os.path.join(HERE, "art", "critters", sp.lower(), "galaxy")
    tex_dir = os.path.join(out, "textures")
    os.makedirs(tex_dir, exist_ok=True)
    G.OUT = out
    default = bpy.data.collections[f"{sp}_Default"]
    for lc in bpy.context.view_layer.layer_collection.children:
        lc.exclude = lc.name != default.name
        lc.hide_viewport = False
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 4

    skins = [o for o in default.objects if o.type == "MESH" and kind_of(o.name) == "skin"]
    biggest = max(area(o) for o in skins)
    report = []
    for ob in skins:
        mat = ob.data.materials[0].name if ob.data.materials else ""
        accent = mat != MAIN_MATERIAL[sp]
        G.NEBULA = NEBULA_ACCENT if accent else NEBULA_MAIN
        size = tex_size(area(ob), biggest)
        G.TARGETS[ob.name] = size / RES
        G.RES = RES
        baked = G.bake_part(ob, tex_dir)
        ob.data.materials.clear()
        ob.data.materials.append(G.textured_material(ob.name, baked))
        report.append((ob.name, size, "accent" if accent else "main"))
    for ob in default.objects:
        if ob.type != "MESH":
            continue
        ob.hide_render = False  # some .blends were saved mid expression-render with the face hidden
        k = kind_of(ob.name)
        if k == "outline":
            G.recolor(ob, G.OUTLINE_HEX, emissive=0.6)
            G.hull_cull(ob)
        elif k == "face":
            if "highlight" in ob.name.lower():
                G.recolor(ob, G.HIGHLIGHT_HEX)
            elif "tongue" not in ob.name.lower():
                G.recolor(ob, G.EYES_HEX)
        elif k == "blush":
            G.recolor(ob, G.BLUSH_HEX)
    for name, size, kind in report:
        print(f"PART {sp} {name} {size} {kind}")
    if render:
        render_turnaround(sp, default, out)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, f"{sp}_Galaxy.blend"))


def render_turnaround(sp, default, out):
    rdir = os.path.join(out, "renders")
    os.makedirs(rdir, exist_ok=True)
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for ob in default.objects:
        if ob.type != "MESH":
            continue
        for c in ob.bound_box:
            w = ob.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    cam = P.setup_render()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 32
    sc.cycles.use_denoising = True
    sc.cycles.transparent_max_bounces = 32
    sc.render.resolution_x = sc.render.resolution_y = 560
    cam.data.ortho_scale = max(hi - lo) * 1.25
    target = (lo + hi) / 2
    shots = []
    for i, yaw in enumerate((0, 35, 90, 180)):
        P.aim(cam, yaw, target=target)
        p = os.path.join(rdir, f"_g{i}.png")
        P.render_to(p)
        shots.append(p)
    P.stitch(shots, os.path.join(rdir, f"{sp.lower()}-galaxy-turnaround.png"))
    for p in shots:
        if os.path.exists(p):
            os.remove(p)


if __name__ == "__main__":
    for sp in SPECIES:
        bake_species(sp, "--render" in ARGS)
    print("DONE")
