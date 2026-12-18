"""Build the Puff critter (Bounce To The Clouds) from scratch in Blender.

Run headless:
  blender -b --python build_puff.py -- [--render]

Outputs (next to this script):
  Puff.blend        source scene
  Puff.fbx          default look (Happy face), ready for the Studio 3D Importer
  Puff_Parts.fbx    swappable parts: other expressions, alternate tufts
  renders/*.png     turnaround + expressions previews (with --render)

Units: 1 Blender unit = 1 Roblox stud (Roblox's documented Blender setup:
Unit System None, Unit Scale 0.01, FBX "Apply Scalings: FBX Units Scale").
Every object has its origin at world (0,0,0) = ground under Puff's centre,
facing -Y, so any part lines up with any other part when swapped.

Variants: change SHAPE / COLORS below and re-run, or recolor in Roblox
(see puff-variants.md).
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

# --------------------------------------------------------------------------
# Tunables
# --------------------------------------------------------------------------

# sRGB hex, eyeballed from the reference sheet palette.
COLORS = {
    "Body": "F7F9FD",
    "Outline": "A3B4D4",
    "Feet": "7E9DDA",
    "Blush": "F8B4C4",
    "Eyes": "232B3D",
    "Highlight": "FFFFFF",
    "Mouth": "2A2F45",
}

BODY_CENTER = Vector((0.0, 0.0, 1.40))
DEPTH_SCALE = 0.86  # body is a bit shallower front-to-back than it is wide
# (x, y, z) offset from BODY_CENTER, radius. Union of soft spheres = cloud.
BODY_LOBES = [
    ((0.00, 0.00, 0.00), 0.95),   # core
    ((0.00, 0.05, 0.55), 0.62),   # top centre (under the nub)
    ((-0.60, 0.00, 0.40), 0.55),  # upper shoulders
    ((0.60, 0.00, 0.40), 0.55),
    ((-0.80, 0.00, -0.12), 0.55),  # sides
    ((0.80, 0.00, -0.12), 0.55),
    ((-0.45, -0.05, -0.50), 0.60),  # lower lobes / belly
    ((0.45, -0.05, -0.50), 0.60),
    ((0.00, 0.00, -0.55), 0.55),  # bottom centre
    ((0.00, 0.30, 0.15), 0.82),   # back
    ((0.00, -0.28, 0.38), 0.58),  # forehead (rounds the side profile)
    ((0.00, 0.35, 0.45), 0.60),   # upper back
]
BLEND_K = 0.13       # soft-union radius: lower = deeper creases between lobes
BODY_GRID = 20       # quads per cube-face edge -> 6*16*16 quads
OUTLINE_WIDTH = 0.035

NUB_RADIUS = 0.21
FEET = [(-0.40, -0.12), (0.40, -0.12)]  # x, y
FOOT_SIZE = (0.26, 0.36, 0.14)          # half-extents

EYE_X, EYE_Z = 0.36, 1.38
EYE_SIZE = (0.125, 0.08, 0.19)         # half-extents: oval, slightly tall
BLUSH_X, BLUSH_Z = 0.66, 1.08
MOUTH_Z = 1.10


# --------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------

def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(h, a=1.0):
    return tuple(srgb_to_linear(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4)) + (a,)


def make_material(name, hexcol, alpha=1.0, rough=0.75, spec=0.25):
    m = bpy.data.materials.new("M_" + name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_rgba(hexcol)
    bsdf.inputs["Roughness"].default_value = rough
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        try:
            m.surface_render_method = "BLENDED"
        except AttributeError:
            pass
    m.diffuse_color = hex_rgba(hexcol, alpha)
    m.use_backface_culling = True  # matches Roblox (needed for the outline hull)
    return m


def get_collection(name, parent=None):
    col = bpy.data.collections.new(name)
    (parent or bpy.context.scene.collection).children.link(col)
    return col


def bm_to_object(bm, name, material, collection, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if smooth:
        me.shade_smooth()
    me.materials.append(material)
    ob = bpy.data.objects.new(name, me)
    collection.objects.link(ob)
    return ob


def smart_uv(ob):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.select_set(False)


def ellipsoid_bm(center, half, rot=Matrix.Identity(3), segs=16, rings=10, bm=None):
    """Add a UV ellipsoid to bm (or a new bmesh). rot maps local axes to world."""
    bm = bm or bmesh.new()
    tmp = bmesh.new()
    bmesh.ops.create_uvsphere(tmp, u_segments=segs, v_segments=rings, radius=1.0)
    m = rot.to_4x4() @ Matrix.Diagonal(Vector(half)).to_4x4()
    m.translation = center
    bmesh.ops.transform(tmp, matrix=m, verts=tmp.verts)
    me = bpy.data.meshes.new("_tmp")
    tmp.to_mesh(me)
    tmp.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    return bm


def facing_rot(normal):
    """Rotation whose local -Y points along the surface normal, local Z ~ up."""
    return normal.to_track_quat("-Y", "Z").to_matrix()


# --------------------------------------------------------------------------
# Body: quad-sphere projected onto a soft union of spheres (clean all-quad
# topology, no booleans or remesh).
# --------------------------------------------------------------------------

def smin(a, b, k):
    h = max(k - abs(a - b), 0.0) / k
    return min(a, b) - h * h * k * 0.25


def body_sdf(p):
    q = Vector((p.x, p.y / DEPTH_SCALE, p.z)) - BODY_CENTER
    d = None
    for off, r in BODY_LOBES:
        di = (q - Vector(off)).length - r
        d = di if d is None else smin(d, di, BLEND_K)
    return d


def surface_along(direction, center=BODY_CENTER, tmax=4.0):
    lo, hi = 0.0, tmax
    for _ in range(40):
        mid = (lo + hi) * 0.5
        if body_sdf(center + direction * mid) < 0:
            lo = mid
        else:
            hi = mid
    return center + direction * lo


def build_body(col, mat):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=BODY_GRID - 1, use_grid_fill=True)
    for v in bm.verts:
        x, y, z = v.co
        # equal-area-ish cube -> sphere mapping keeps quads evenly sized
        s = Vector((
            x * math.sqrt(1 - y * y / 2 - z * z / 2 + y * y * z * z / 3),
            y * math.sqrt(1 - z * z / 2 - x * x / 2 + z * z * x * x / 3),
            z * math.sqrt(1 - x * x / 2 - y * y / 2 + x * x * y * y / 3),
        )).normalized()
        v.co = surface_along(s)
    # one pass of smoothing to even out the creases a little
    for _ in range(2):
        bmesh.ops.smooth_vert(bm, verts=bm.verts[:], factor=0.3,
                              use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm_to_object(bm, "Puff_Body", mat, col)


def raycast_front(body, x, z):
    """Hit point + normal on the body's front surface at (x, z)."""
    ok, loc, nrm, _ = body.ray_cast(Vector((x, -6.0, z)), Vector((0, 1, 0)))
    assert ok, (x, z)
    return loc, nrm.normalized()


# --------------------------------------------------------------------------
# Face parts (all conform to the body surface)
# --------------------------------------------------------------------------

def build_eyes(body, col, mat, name, scale=1.0):
    bm = bmesh.new()
    for sx in (-1, 1):
        loc, n = raycast_front(body, sx * EYE_X, EYE_Z)
        half = (EYE_SIZE[0] * scale, EYE_SIZE[1], EYE_SIZE[2] * scale)
        ellipsoid_bm(loc + n * 0.01, half, facing_rot(n), bm=bm)
    return bm_to_object(bm, name, mat, col)


def build_highlights(body, col, mat, name):
    bm = bmesh.new()
    for sx in (-1, 1):
        loc, n = raycast_front(body, sx * EYE_X + 0.045, EYE_Z + 0.08)
        ellipsoid_bm(loc + n * 0.075, (0.042, 0.022, 0.048), facing_rot(n), segs=10, rings=6, bm=bm)
    return bm_to_object(bm, name, mat, col)


def build_tube(body, col, mat, name, paths, radius=0.022, lift=0.012):
    """paths: list of [(x, z), ...] in front-view coordinates."""
    cu = bpy.data.curves.new(name + "_crv", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius
    cu.bevel_resolution = 2
    cu.use_fill_caps = True
    for path in paths:
        sp = cu.splines.new("POLY")
        sp.points.add(len(path) - 1)
        for p, (x, z) in zip(sp.points, path):
            loc, n = raycast_front(body, x, z)
            c = loc + n * lift
            p.co = (c.x, c.y, c.z, 1.0)
    tmp = bpy.data.objects.new("_tmp", cu)
    col.objects.link(tmp)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    bpy.data.objects.remove(tmp)
    bpy.data.curves.remove(cu)
    me.name = name
    me.shade_smooth()
    me.materials.clear()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    return ob


def arc(cx, cz, w, h, n=12, up=False):
    """Smile-style arc (dips down) or ^-style arc (rises up) through (cx, cz)."""
    pts = []
    for i in range(n + 1):
        t = -1 + 2 * i / n
        dz = (1 - t * t) * h
        pts.append((cx + t * w / 2, cz + (dz if up else -dz)))
    return pts


def build_patch(body, col, mat, name, outlines, thickness=0.02, lift=0.008, rings=4):
    """Flat shapes (blush, open mouths) drawn in front view and wrapped onto
    the body. outlines: list of closed [(x, z), ...] polygons, centre first-guess
    is the polygon average."""
    bm = bmesh.new()
    for outline in outlines:
        cx = sum(p[0] for p in outline) / len(outline)
        cz = sum(p[1] for p in outline) / len(outline)
        grid = [[(cx, cz)]] + [
            [(cx + (x - cx) * r / rings, cz + (z - cz) * r / rings) for x, z in outline]
            for r in range(1, rings + 1)
        ]
        front, back = [], []
        for ring in grid:
            fr, br = [], []
            for x, z in ring:
                loc, n = raycast_front(body, x, z)
                fr.append(bm.verts.new(loc + n * (lift + thickness)))
                br.append(bm.verts.new(loc + n * (lift - thickness)))
            front.append(fr)
            back.append(br)
        m = len(outline)
        for layer, flip in ((front, False), (back, True)):
            for i in range(m):
                j = (i + 1) % m
                f = [layer[0][0], layer[1][i], layer[1][j]]
                bm.faces.new(f[::-1] if flip else f)
            for r in range(1, rings):
                for i in range(m):
                    j = (i + 1) % m
                    f = [layer[r][i], layer[r + 1][i], layer[r + 1][j], layer[r][j]]
                    bm.faces.new(f[::-1] if flip else f)
        for i in range(m):  # rim
            j = (i + 1) % m
            bm.faces.new([front[-1][j], front[-1][i], back[-1][i], back[-1][j]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm_to_object(bm, name, mat, col)


def ellipse(cx, cz, rx, rz, n=20):
    return [(cx + rx * math.cos(2 * math.pi * i / n), cz + rz * math.sin(2 * math.pi * i / n))
            for i in range(n)]


def half_ellipse_down(cx, cz, rx, rz, n=16):
    """D-shape: flat top edge, rounded bottom (open happy mouth)."""
    pts = [(cx + rx * math.cos(math.pi + math.pi * i / n), cz - rz * math.sin(math.pi * i / n))
           for i in range(n + 1)]
    return pts[::-1]


# --------------------------------------------------------------------------
# Other parts
# --------------------------------------------------------------------------

def body_top_z():
    return surface_along(Vector((0, 0, 1))).z


def build_nub(col, mat, name="Tuft_Nub"):
    z = body_top_z() + NUB_RADIUS * 0.45
    bm = ellipsoid_bm(Vector((0, 0, z)), (NUB_RADIUS,) * 3, segs=20, rings=12)
    return bm_to_object(bm, name, mat, col)


def build_tuft_triple(col, mat, name="Tuft_Triple"):
    top = body_top_z()
    bm = bmesh.new()
    for x, y, z, r in ((0, 0, top + 0.12, 0.17), (-0.17, 0.04, top - 0.02, 0.13),
                       (0.17, 0.04, top - 0.02, 0.13)):
        ellipsoid_bm(Vector((x, y, z)), (r,) * 3, segs=16, rings=10, bm=bm)
    return bm_to_object(bm, name, mat, col)


def build_feet(col, mat):
    bm = bmesh.new()
    for x, y in FEET:
        ellipsoid_bm(Vector((x, y, FOOT_SIZE[2])), FOOT_SIZE, segs=16, rings=10, bm=bm)
    return bm_to_object(bm, "Puff_Feet", mat, col)


def build_outline(sources, col, mat, name="Puff_Outline"):
    """Inverted hull: grow along normals, flip faces. Renders as an outline in
    Roblox because MeshParts cull back faces (keep DoubleSided off)."""
    bm = bmesh.new()
    for ob in sources:
        bm.from_mesh(ob.data)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * OUTLINE_WIDTH
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    ob = bm_to_object(bm, name, mat, col)
    ob.visible_shadow = False  # in Roblox: CastShadow = false
    return ob


# --------------------------------------------------------------------------
# Build
# --------------------------------------------------------------------------

def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "NONE"
    sc.unit_settings.scale_length = 0.01

    mats = {k: make_material(k, v) for k, v in COLORS.items()}
    mats["Blush"] = make_material("Blush_Soft", COLORS["Blush"], alpha=0.75)
    mats["Eyes"] = make_material("Eyes_Gloss", COLORS["Eyes"], rough=0.3, spec=0.5)

    default = get_collection("Puff_Default")
    parts = get_collection("Puff_Parts")

    body = build_body(default, mats["Body"])
    bpy.context.view_layer.update()
    nub = build_nub(default, mats["Body"])
    feet = build_feet(default, mats["Feet"])
    build_outline([body, nub], default, mats["Outline"])

    build_eyes(body, default, mats["Eyes"], "Eyes_Open")
    build_highlights(body, default, mats["Highlight"], "Eyes_Highlights")
    build_patch(body, default, mats["Blush"], "Puff_Blush",
                [ellipse(-BLUSH_X, BLUSH_Z, 0.13, 0.085), ellipse(BLUSH_X, BLUSH_Z, 0.13, 0.085)])
    build_tube(body, default, mats["Mouth"], "Mouth_Smile", [arc(0, MOUTH_Z + 0.03, 0.3, 0.09)], radius=0.026)

    # Swappable alternatives (same origin, drop-in replacements)
    build_tube(body, parts, mats["Eyes"], "Eyes_Closed",          # blink: ^ ^
               [arc(-EYE_X, EYE_Z - 0.04, 0.24, 0.08, up=True), arc(EYE_X, EYE_Z - 0.04, 0.24, 0.08, up=True)],
               radius=0.024)
    build_tube(body, parts, mats["Eyes"], "Eyes_Sleepy",          # sleepy: u u
               [arc(-EYE_X, EYE_Z - 0.06, 0.24, 0.05), arc(EYE_X, EYE_Z - 0.06, 0.24, 0.05)],
               radius=0.02)
    build_eyes(body, parts, mats["Eyes"], "Eyes_Wide", scale=1.15)  # surprised
    build_patch(body, parts, mats["Mouth"], "Mouth_O", [ellipse(0, MOUTH_Z - 0.01, 0.055, 0.07, n=16)])
    build_patch(body, parts, mats["Mouth"], "Mouth_Grin", [half_ellipse_down(0, MOUTH_Z + 0.04, 0.12, 0.12)])
    build_tube(body, parts, mats["Mouth"], "Mouth_SmallSmile", [arc(0, MOUTH_Z + 0.01, 0.14, 0.04)])
    triple = build_tuft_triple(parts, mats["Body"])
    build_outline([body, triple], parts, mats["Outline"], "Puff_Outline_Triple")

    for ob in list(default.objects) + list(parts.objects):
        smart_uv(ob)

    # Reference-only attach points (Roblox ignores empties; recreate as
    # Attachments in Studio at these positions for hats/accessories).
    refs = get_collection("Attach_Refs")
    for nm, loc in (("Attach_Head", (0, 0, nub.bound_box[1][2] if False else body_top_z() + 0.3)),
                    ("Attach_Face", (0, raycast_front(body, 0, EYE_Z)[0].y, EYE_Z)),
                    ("Attach_Carry", (0, 0, body_top_z() + 0.6))):
        e = bpy.data.objects.new(nm, None)
        e.empty_display_type = "ARROWS"
        e.empty_display_size = 0.3
        e.location = loc
        refs.objects.link(e)

    bpy.context.view_layer.layer_collection.children["Puff_Parts"].hide_viewport = True
    for ob in parts.objects:
        ob.hide_render = True
    return default, parts


def report(cols):
    total = 0
    for col in cols:
        for ob in col.objects:
            if ob.type != "MESH":
                continue
            tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
            print(f"TRIS {col.name:14s} {ob.name:22s} {tris:6d}")
            if col.name == "Puff_Default":
                total += tris
    dims = [ob for ob in cols[0].objects]
    zmax = max((ob.matrix_world @ Vector(c)).z for ob in dims for c in ob.bound_box)
    xmax = max((ob.matrix_world @ Vector(c)).x for ob in dims for c in ob.bound_box)
    ymin = min((ob.matrix_world @ Vector(c)).y for ob in dims for c in ob.bound_box)
    ymax = max((ob.matrix_world @ Vector(c)).y for ob in dims for c in ob.bound_box)
    print(f"TRIS default total {total}")
    print(f"SIZE studs: height {zmax:.2f} width {2 * xmax:.2f} depth {ymax - ymin:.2f}")


def export_fbx(col, path):
    bpy.ops.object.select_all(action="DESELECT")
    lc = bpy.context.view_layer.layer_collection.children[col.name]
    was = lc.hide_viewport
    lc.hide_viewport = False
    for ob in col.objects:
        ob.hide_set(False)
        ob.select_set(True)
    bpy.ops.export_scene.fbx(
        filepath=path, use_selection=True, object_types={"MESH"},
        apply_scale_options="FBX_SCALE_UNITS", add_leaf_bones=False,
        mesh_smooth_type="FACE", use_mesh_modifiers=True, bake_anim=False,
        axis_forward="-Z", axis_up="Y",
    )
    lc.hide_viewport = was


# --------------------------------------------------------------------------
# Preview renders
# --------------------------------------------------------------------------

def setup_render():
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = sc.render.resolution_y = 640
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("W")
    sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = hex_rgba("EEF3FB")
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 2.2
    sun.rotation_euler = (math.radians(40), math.radians(10), math.radians(-25))
    sc.collection.objects.link(sun)
    ground = bpy.data.meshes.new("Ground")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=8)
    bm.to_mesh(ground)
    bm.free()
    g = bpy.data.objects.new("Ground", ground)
    g.data.materials.append(make_material("Ground", "EEF3FB", rough=1))
    sc.collection.objects.link(g)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 3.9
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def aim(cam, yaw_deg, pitch_deg=8, target=Vector((0, 0, 1.45)), dist=12):
    yaw, pitch = math.radians(yaw_deg), math.radians(pitch_deg)
    d = Vector((math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch)))
    cam.location = target + d * dist
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()


def render_to(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def stitch(paths, out):
    import numpy as np
    imgs = []
    for p in paths:
        im = bpy.data.images.load(p)
        w, h = im.size
        imgs.append(np.array(im.pixels[:]).reshape(h, w, 4))
        bpy.data.images.remove(im)
    row = np.concatenate(imgs, axis=1)
    h, w = row.shape[:2]
    im = bpy.data.images.new("stitch", w, h, alpha=True)
    im.pixels = row.ravel()
    im.filepath_raw = out
    im.file_format = "PNG"
    im.save()
    for p in paths:
        os.remove(p)


def render_previews(default, parts):
    out = os.path.join(HERE, "renders")
    os.makedirs(out, exist_ok=True)
    cam = setup_render()
    bpy.context.view_layer.layer_collection.children["Puff_Parts"].hide_viewport = False
    shots = []
    for i, yaw in enumerate((0, 35, 90, 180, 215)):
        aim(cam, yaw)
        p = os.path.join(out, f"_t{i}.png")
        render_to(p)
        shots.append(p)
    stitch(shots, os.path.join(out, "puff-turnaround.png"))

    obj = bpy.data.objects
    swaps = {
        "happy": {},
        "blink": {"Eyes_Open": "Eyes_Closed", "Eyes_Highlights": None},
        "surprised": {"Eyes_Open": "Eyes_Wide", "Mouth_Smile": "Mouth_O", "Eyes_Highlights": None},
        "sleepy": {"Eyes_Open": "Eyes_Sleepy", "Mouth_Smile": "Mouth_SmallSmile", "Eyes_Highlights": None},
        "excited": {"Mouth_Smile": "Mouth_Grin"},
        "tuft-triple": {"Tuft_Nub": "Tuft_Triple", "Puff_Outline": "Puff_Outline_Triple"},
    }
    aim(cam, 0, pitch_deg=4)
    cam.data.ortho_scale = 3.6
    shots = []
    for i, (label, sw) in enumerate(swaps.items()):
        for ob in list(default.objects) + list(parts.objects):
            ob.hide_render = ob.name not in default.objects.keys()
        for a, b in sw.items():
            obj[a].hide_render = True
            if b:
                obj[b].hide_render = False
        p = os.path.join(out, f"_e{i}.png")
        render_to(p)
        shots.append(p)
    stitch(shots, os.path.join(out, "puff-expressions.png"))
    for ob in parts.objects:
        ob.hide_render = True
    # restore so the saved .blend is clean
    for nm in ("Sun", "Ground", "Cam"):
        bpy.data.objects.remove(bpy.data.objects[nm])
    bpy.context.view_layer.layer_collection.children["Puff_Parts"].hide_viewport = True


if __name__ == "__main__":
    default, parts = build()
    report([default, parts])
    export_fbx(default, os.path.join(HERE, "Puff.fbx"))
    export_fbx(parts, os.path.join(HERE, "Puff_Parts.fbx"))
    if "--render" in ARGS:
        render_previews(default, parts)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "Puff.blend"))
    print("DONE")
