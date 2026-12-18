"""Galaxy ("dark matter" style) texture prototype for Puff.

Rebuilds Puff with build_puff.build() (same meshes and UVs as Puff.fbx), then
bakes an original procedural pattern into per-part textures for Roblox
SurfaceAppearance:
  - deep indigo nebula base, domain-warped
  - thin swirling violet veins (marbled wave texture)
  - two layers of star specks
The pattern is evaluated in object space (all Puff parts share the origin), so
it flows across UV seams and across body / nub / feet with no visible joins.

Run headless:
  blender -b --python build_puff_galaxy.py -- [--out DIR] [--res 1024] [--render] [cpu]

Outputs (default DIR = art/puff/galaxy/):
  textures/Puff_Body_Galaxy_Color.png  (+ _Rough)   -> SurfaceAppearance on Puff_Body
  textures/Tuft_Nub_Galaxy_Color.png   (+ _Rough)   -> Tuft_Nub (and Tuft_Triple)
  textures/Puff_Feet_Galaxy_Color.png  (+ _Rough)   -> Puff_Feet
  renders/puff-galaxy-*.png (with --render)
"""

import math
import os
import sys

import bpy  # noqa: E402  (bpy before bmesh with pip bpy)

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_puff as P  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(name, default):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


OUT = os.path.abspath(arg("--out", os.path.join(HERE, "art", "puff", "galaxy")))
RES = int(arg("--res", "1024"))

# --------------------------------------------------------------------------
# Look (sRGB hex). Galaxy in-game = deep indigo body, violet B98CFF accents.
# --------------------------------------------------------------------------
NEBULA = [(0.32, "08061A"), (0.48, "150F3D"), (0.62, "2C1B78"), (0.74, "5A2CB8"), (0.86, "B04FD8")]
VEIN_DIM, VEIN_HOT = "8F5CFF", "E9DCFF"
STAR = "FFFFFF"
OUTLINE_HEX = "B98CFF"      # violet rim; Neon in Roblox, pulsed by script
EYES_HEX = "F3ECFF"         # dark eyes vanish on indigo, so Galaxy eyes go pale
MOUTH_HEX = "F3ECFF"
HIGHLIGHT_HEX = "B98CFF"
BLUSH_HEX = "FF8AD8"

WARP_SCALE = 0.55       # size of the big swirl shapes (smaller = bigger swirls)
WARP_AMOUNT = 2.2       # how hard the pattern is twisted
SWIRL_SCALE = 1.1       # bigger = more vein rings on the body
SWIRL_DISTORT = 2.5     # small-scale wobble on the veins
VEIN_WIDTH = 0.07       # 0..1, width of the bright vein peak
STAR_SCALE = (12.0, 30.0)
STAR_KEEP = (0.72, 0.6)  # fraction of voronoi cells WITHOUT a star

# per-part texture size (fraction of RES)
TARGETS = {"Puff_Body": 1.0, "Tuft_Nub": 0.25, "Puff_Feet": 0.25, "Tuft_Triple": 0.25}


# --------------------------------------------------------------------------
# Procedural node graph
# --------------------------------------------------------------------------

def ramp(nt, stops, x=0, y=0):
    r = nt.nodes.new("ShaderNodeValToRGB")
    r.location = (x, y)
    els = r.color_ramp.elements
    while len(els) > 1:
        els.remove(els[-1])
    for i, (pos, col) in enumerate(stops):
        e = els[0] if i == 0 else els.new(pos)
        e.position = pos
        e.color = P.hex_rgba(col) if isinstance(col, str) else col
    return r


def galaxy_nodes(nt):
    """Returns (color_socket, roughness_socket)."""
    N, L = nt.nodes, nt.links
    tc = N.new("ShaderNodeTexCoord")

    # domain warp: p2 = p + (noise - 0.5) * 0.7
    warp = N.new("ShaderNodeTexNoise")
    warp.inputs["Scale"].default_value = WARP_SCALE
    warp.inputs["Detail"].default_value = 2.0
    L.new(tc.outputs["Object"], warp.inputs["Vector"])
    centred = N.new("ShaderNodeVectorMath")
    centred.operation = "SUBTRACT"
    centred.inputs[1].default_value = (0.5, 0.5, 0.5)
    L.new(warp.outputs["Color"], centred.inputs[0])
    p2 = N.new("ShaderNodeVectorMath")
    p2.operation = "MULTIPLY_ADD"
    p2.inputs[1].default_value = (WARP_AMOUNT,) * 3
    L.new(centred.outputs[0], p2.inputs[0])
    L.new(tc.outputs["Object"], p2.inputs[2])

    # nebula base
    neb = N.new("ShaderNodeTexNoise")
    neb.inputs["Scale"].default_value = 1.3
    neb.inputs["Detail"].default_value = 6.0
    neb.inputs["Roughness"].default_value = 0.55
    L.new(p2.outputs[0], neb.inputs["Vector"])
    neb_r = ramp(nt, NEBULA)
    L.new(neb.outputs["Fac"], neb_r.inputs[0])

    # swirling veins: marbled wave, keep only the crest
    wave = N.new("ShaderNodeTexWave")
    wave.wave_type = "RINGS"
    wave.rings_direction = "SPHERICAL"
    wave.wave_profile = "SIN"
    wave.inputs["Scale"].default_value = SWIRL_SCALE
    wave.inputs["Distortion"].default_value = SWIRL_DISTORT
    wave.inputs["Detail"].default_value = 3.0
    wave.inputs["Detail Scale"].default_value = 1.2
    L.new(p2.outputs[0], wave.inputs["Vector"])
    vein = ramp(nt, [(0.0, (0, 0, 0, 1)), (1 - VEIN_WIDTH * 4.0, (0, 0, 0, 1)),
                     (1 - VEIN_WIDTH * 1.2, (0.22, 0.22, 0.22, 1)),
                     (1 - VEIN_WIDTH * 0.35, (0.7, 0.7, 0.7, 1)), (1.0, (1, 1, 1, 1))])
    L.new(wave.outputs["Fac"], vein.inputs[0])
    vein_col = ramp(nt, [(0.0, VEIN_DIM), (1.0, VEIN_HOT)])
    L.new(vein.outputs["Color"], vein_col.inputs[0])
    # fade veins in patches so they don't cover the whole body evenly
    patch = N.new("ShaderNodeTexNoise")
    patch.inputs["Scale"].default_value = 0.9
    patch.inputs["Detail"].default_value = 1.0
    L.new(tc.outputs["Object"], patch.inputs["Vector"])
    patch_r = ramp(nt, [(0.35, (0.25, 0.25, 0.25, 1)), (0.6, (1, 1, 1, 1))])
    L.new(patch.outputs["Fac"], patch_r.inputs[0])
    vein_amt = N.new("ShaderNodeMath")
    vein_amt.operation = "MULTIPLY"
    L.new(vein.outputs["Color"], vein_amt.inputs[0])
    L.new(patch_r.outputs["Color"], vein_amt.inputs[1])

    mix = N.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    L.new(vein_amt.outputs[0], mix.inputs["Factor"])
    L.new(neb_r.outputs["Color"], mix.inputs["A"])
    L.new(vein_col.outputs["Color"], mix.inputs["B"])
    col = mix.outputs["Result"]

    # stars: voronoi cells, keep a random subset, point-ish falloff
    star_total = None
    for scale, keep, strength in ((STAR_SCALE[0], STAR_KEEP[0], 1.0), (STAR_SCALE[1], STAR_KEEP[1], 0.6)):
        vor = N.new("ShaderNodeTexVoronoi")
        vor.inputs["Scale"].default_value = scale
        L.new(tc.outputs["Object"], vor.inputs["Vector"])
        dot = ramp(nt, [(0.0, (strength,) * 3 + (1,)), (0.13, (0, 0, 0, 1))])
        L.new(vor.outputs["Distance"], dot.inputs[0])
        sel = N.new("ShaderNodeMath")
        sel.operation = "GREATER_THAN"
        sel.inputs[1].default_value = keep
        L.new(vor.outputs["Color"], sel.inputs[0])  # color -> bw (random per cell)
        s = N.new("ShaderNodeMath")
        s.operation = "MULTIPLY"
        L.new(dot.outputs["Color"], s.inputs[0])
        L.new(sel.outputs[0], s.inputs[1])
        if star_total is None:
            star_total = s
        else:
            add = N.new("ShaderNodeMath")
            add.operation = "MAXIMUM"
            L.new(star_total.outputs[0], add.inputs[0])
            L.new(s.outputs[0], add.inputs[1])
            star_total = add
    mix2 = N.new("ShaderNodeMix")
    mix2.data_type = "RGBA"
    L.new(star_total.outputs[0], mix2.inputs["Factor"])
    L.new(col, mix2.inputs["A"])
    mix2.inputs["B"].default_value = P.hex_rgba(STAR)
    color = mix2.outputs["Result"]

    # roughness: matte nebula, glossy veins and stars
    glossy = N.new("ShaderNodeMath")
    glossy.operation = "MAXIMUM"
    L.new(vein_amt.outputs[0], glossy.inputs[0])
    L.new(star_total.outputs[0], glossy.inputs[1])
    rough = N.new("ShaderNodeMapRange")
    rough.inputs["To Min"].default_value = 0.6
    rough.inputs["To Max"].default_value = 0.2
    L.new(glossy.outputs[0], rough.inputs["Value"])
    return color, rough.outputs["Result"]


# --------------------------------------------------------------------------
# Bake
# --------------------------------------------------------------------------

def bake_part(ob, tex_dir):
    size = max(128, int(RES * TARGETS[ob.name]))
    m = bpy.data.materials.new("M_Galaxy_Bake_" + ob.name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    color, rough = galaxy_nodes(nt)
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    img_node = nt.nodes.new("ShaderNodeTexImage")
    ob.data.materials.clear()
    ob.data.materials.append(m)

    bpy.ops.object.select_all(action="DESELECT")
    ob.hide_set(False)
    ob.hide_render = False
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    paths = {}
    for kind, sock, cs in (("Color", color, "sRGB"), ("Rough", rough, "Non-Color")):
        img = bpy.data.images.new(f"{ob.name}_Galaxy_{kind}", size, size, alpha=False)
        img.colorspace_settings.name = cs
        img_node.image = img
        nt.nodes.active = img_node
        nt.links.new(sock, emit.inputs["Color"])
        bpy.ops.object.bake(type="EMIT", margin=max(4, size // 128), use_clear=True)
        p = os.path.join(tex_dir, f"{img.name}.png")
        img.filepath_raw = p
        img.file_format = "PNG"
        img.save()
        paths[kind] = img
        print("BAKED", p)
    ob.select_set(False)
    return paths


def textured_material(name, paths):
    m = bpy.data.materials.new("M_Galaxy_" + name)
    m.use_nodes = True
    m.use_backface_culling = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    c = nt.nodes.new("ShaderNodeTexImage")
    c.image = paths["Color"]
    r = nt.nodes.new("ShaderNodeTexImage")
    r.image = paths["Rough"]
    nt.links.new(c.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(r.outputs["Color"], bsdf.inputs["Roughness"])
    return m


def recolor(ob, hexcol, emissive=0.0):
    m = P.make_material(ob.name + "_Galaxy", hexcol, rough=0.4)
    if emissive:
        bsdf = m.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Emission Color"].default_value = P.hex_rgba(hexcol)
        bsdf.inputs["Emission Strength"].default_value = emissive
    ob.data.materials.clear()
    ob.data.materials.append(m)


def hull_cull(ob):
    """Cycles ignores backface culling; emulate it so the inverted-hull
    outline previews the way Roblox draws it."""
    nt = ob.data.materials[0].node_tree
    out = nt.nodes["Material Output"]
    shader = out.inputs["Surface"].links[0].from_socket
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(geo.outputs["Backfacing"], mix.inputs[0])
    nt.links.new(shader, mix.inputs[1])
    nt.links.new(tr.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])


def apply_galaxy(default, parts):
    tex_dir = os.path.join(OUT, "textures")
    os.makedirs(tex_dir, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 4
    bpy.context.view_layer.layer_collection.children["Puff_Parts"].hide_viewport = False
    obs = {ob.name: ob for ob in list(default.objects) + list(parts.objects)}
    for name in TARGETS:
        baked = bake_part(obs[name], tex_dir)
        obs[name].data.materials.clear()
        obs[name].data.materials.append(textured_material(name, baked))
    for name, ob in obs.items():
        if name.startswith("Puff_Outline"):
            recolor(ob, OUTLINE_HEX, emissive=0.6)
            hull_cull(ob)
        elif name.startswith("Eyes_Highlights"):
            recolor(ob, HIGHLIGHT_HEX)
        elif name.startswith("Eyes_"):
            recolor(ob, EYES_HEX)
        elif name.startswith("Mouth_"):
            recolor(ob, MOUTH_HEX)
        elif name == "Puff_Blush":
            recolor(ob, BLUSH_HEX)
    for ob in parts.objects:
        ob.hide_render = True


# --------------------------------------------------------------------------
# Preview
# --------------------------------------------------------------------------

def render_previews(default):
    rdir = os.path.join(OUT, "renders")
    os.makedirs(rdir, exist_ok=True)
    cam = P.setup_render()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = True
    sc.render.resolution_x = sc.render.resolution_y = 640
    shots = []
    for i, yaw in enumerate((0, 35, 90, 180)):
        P.aim(cam, yaw)
        p = os.path.join(rdir, f"_g{i}.png")
        P.render_to(p)
        shots.append(p)
    P.stitch(shots, os.path.join(rdir, "puff-galaxy-turnaround.png"))
    # close-up of the texture
    P.aim(cam, 20, pitch_deg=12, target=P.Vector((0.25, 0, 1.6)))
    cam.data.ortho_scale = 1.6
    sc.render.resolution_x = sc.render.resolution_y = 900
    P.render_to(os.path.join(rdir, "puff-galaxy-closeup.png"))


if __name__ == "__main__":
    default, parts = P.build()
    apply_galaxy(default, parts)
    if "--render" in ARGS:
        render_previews(default)
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "Puff_Galaxy.blend"))
    print("DONE")
