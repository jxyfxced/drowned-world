# Real-looking tool and gear looks (a/real-tools-2, A-AI 2026-12-14; boss: every item looks like what it really is).
# Headless (one Blender job at a time on this PC):
#   blender -b --factory-startup --python art/blender/scripts/real/tools2.py -- <out_dir> [preview.jpg]
# FishingRod.fbx   - a classic rod: rubber butt cap, cork grips, chrome reel seat, round reel with a crank handle,
#                    bright blue tapered blank, 4 guides with red thread wraps and a tip-top, line through the guides.
#                    Long side = Roblox +Y (tip up), held in the rear cork grip (Grip about -0.36 of the length).
# BigSack.fbx      - a lumpy canvas sack, gathered neck, drawstring cord with knotted tails, a sewn patch and a belt
#                    loop on top. Hangs at the hip (top of the loop = top of the mesh).
# LifeJacket.fbx   - an orange foam vest: puffy front and back chambers, collar pillow, 3 black webbing straps with
#                    grey clip buckles, side straps, silver reflective tape, zip. Fits a 2 x 1.6 x 1 stud torso.
# BarnacleArmor.fbx - salvaged scrap plates (rusty steel, chipped teal and yellow sign metal) riveted on leather
#                    straps, hubcap shoulder guards, buckles, barnacle clusters. Fits the same torso.
# Worn ones: centre of the upper torso at the origin, front = Blender -Y (-> Roblox -Z). Units = studs.
# One 512 px colour atlas per item (8 x 8 cells of 64 px, each a small painted pattern: canvas weave, cork speckle,
# rust, chipped paint); every part's UVs are fitted into its cell. Outputs <Name>.fbx + <Name>.png + tools2.json.
import sys, os, json, math, random
import bpy
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
PREVIEW = argv[1] if len(argv) > 1 else None
os.makedirs(OUT, exist_ok=True)
random.seed(7)
rng = np.random.default_rng(7)
H = math.pi / 2

# name: (rgb, pattern, variation)
PAL = {
    "foam": ((255, 120, 20), "foam", 0.06), "foamdark": ((215, 85, 10), "foam", 0.06),
    "web": ((30, 32, 36), "weave", 0.25), "clip": ((90, 95, 102), "plain", 0.05),
    "tape": ((215, 220, 225), "tape", 0.08), "zip": ((40, 40, 44), "teeth", 0.2),
    "canvas": ((222, 196, 140), "weave", 0.12), "canvasdark": ((176, 140, 92), "weave", 0.12),
    "cord": ((150, 105, 60), "rope", 0.2), "cork": ((196, 150, 98), "speckle", 0.25),
    "rubber": ((32, 32, 34), "plain", 0.06), "chrome": ((210, 214, 220), "brushed", 0.1),
    "blank": ((30, 110, 230), "plain", 0.04), "wrap": ((220, 30, 40), "thread", 0.15),
    "reel": ((40, 160, 90), "plain", 0.05), "reeldark": ((24, 90, 52), "plain", 0.05),
    "line": ((250, 250, 230), "plain", 0.0), "gold": ((235, 180, 50), "brushed", 0.1),
    "steel": ((140, 148, 156), "rust", 0.12), "rust": ((176, 92, 44), "rust", 0.22),
    "teal": ((40, 170, 170), "chipped", 0.1), "yellow": ((245, 196, 40), "chipped", 0.1),
    "leather": ((120, 72, 40), "leather", 0.15), "barnacle": ((236, 228, 206), "speckle", 0.12),
    "barnhole": ((60, 52, 46), "plain", 0.05), "brass": ((210, 160, 60), "brushed", 0.1),
    "patch": ((60, 120, 200), "weave", 0.1), "stitch": ((245, 240, 225), "plain", 0.0),
}
NAMES = list(PAL)
CELL, SIZE = 64, 512


def pattern(rgb, kind, var):
    n = CELL
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    noise = rng.normal(0, 1, (n, n)).astype(np.float32)
    # a soft blur for blotches
    soft = noise.copy()
    for _ in range(4):
        soft = (soft + np.roll(soft, 1, 0) + np.roll(soft, -1, 0) + np.roll(soft, 1, 1) + np.roll(soft, -1, 1)) / 5
    soft /= max(soft.std(), 1e-5)
    k = np.ones((n, n), np.float32) + noise * var * 0.35
    c = np.array(rgb, np.float32) / 255.0
    img = np.ones((n, n, 3), np.float32) * c
    if kind == "weave":
        k += var * (0.6 * np.sin(x * 1.6) * np.sign(np.sin(y * 0.8)) + 0.6 * np.sin(y * 1.6) * np.sign(np.sin(x * 0.8)))
    elif kind == "rope":
        k += var * 1.2 * np.sin((x + y) * 0.9)
    elif kind == "speckle":
        k -= (noise > 1.6) * var * 1.6
        k += soft * var * 0.3
    elif kind == "foam":
        k += soft * var * 0.6 - (np.abs(((x % 16) - 8)) < 0.6) * 0.12
    elif kind == "tape":
        k += (np.abs(y - n / 2) < 6) * 0.08
    elif kind == "teeth":
        k += 0.35 * (np.sin(y * 1.6) > 0) * (np.abs(x - n / 2) < 10)
    elif kind == "brushed":
        k += var * 0.8 * np.sin(y * 0.4 + noise * 0.3) + 0.15 * (1 - y / n)
    elif kind == "thread":
        k += var * np.sin(y * 2.4)
    elif kind == "leather":
        k += soft * var * 0.8
    elif kind in ("rust", "chipped"):
        k += soft * var * 0.8
    if kind == "rust":
        spots = np.clip(soft - 0.6, 0, 1)[..., None]
        img = img * (1 - spots) + spots * np.array((0.55, 0.26, 0.1), np.float32)
    if kind == "chipped":  # paint chipped off to bare rusty metal at the blotches
        chip = (soft > 1.1)[..., None]
        img = np.where(chip, np.array((0.5, 0.33, 0.22), np.float32), img)
    img = np.clip(img * k[..., None], 0, 1)
    return img


def atlas_png(path):
    img = np.zeros((SIZE, SIZE, 4), np.float32)
    img[..., 3] = 1
    for i, nm in enumerate(NAMES):
        rgb, kind, var = PAL[nm]
        cx, cy = (i % 8) * CELL, (i // 8) * CELL
        img[cy:cy + CELL, cx:cx + CELL, :3] = pattern(rgb, kind, var)
    im = bpy.data.images.get("atlas") or bpy.data.images.new("atlas", SIZE, SIZE, alpha=True)
    im.pixels = img[::-1].ravel()  # Blender rows go bottom-up
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    return im


def cell_rect(name):
    i = NAMES.index(name)
    m = 4 / SIZE
    u0 = (i % 8) * CELL / SIZE + m
    v1 = 1.0 - (i // 8) * CELL / SIZE - m
    return u0, v1 - CELL / SIZE + 2 * m, u0 + CELL / SIZE - 2 * m, v1


def finish(o, color, bevel=0.0, seg=2, smooth=False):
    bpy.context.view_layer.objects.active = o
    if bevel > 0:
        m = o.modifiers.new("b", "BEVEL")
        m.width = bevel
        m.segments = seg
        m.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier="b")
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    me = o.data
    if not me.uv_layers:
        me.uv_layers.new()
    # UVs: smart project, then squeeze the islands into this colour's cell
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = me.uv_layers.active.data
    co = np.zeros(len(uv) * 2, np.float32)
    uv.foreach_get("uv", co)
    co = co.reshape(-1, 2)
    lo, hi = co.min(0), co.max(0)
    span = np.maximum(hi - lo, 1e-5)
    u0, v0, u1, v1 = cell_rect(color)
    co = (co - lo) / span
    co[:, 0] = u0 + co[:, 0] * (u1 - u0)
    co[:, 1] = v0 + co[:, 1] * (v1 - v0)
    uv.foreach_set("uv", co.ravel())
    for p in me.polygons:
        p.use_smooth = smooth
    PARTS.append(o)
    return o


def box(size, at, color, rot=(0, 0, 0), bevel=0.03, seg=2, smooth=False):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    return finish(o, color, bevel, seg, smooth)


def cyl(r, depth, at, color, rot=(0, 0, 0), verts=12, bevel=0.0, smooth=True, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, location=at, rotation=rot, vertices=verts)
    else:
        bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=depth, location=at, rotation=rot, vertices=verts)
    return finish(bpy.context.active_object, color, bevel, 1, smooth)


def torus(R, r, at, color, rot=(0, 0, 0), seg=(16, 6)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=at, rotation=rot,
                                     major_segments=seg[0], minor_segments=seg[1])
    return finish(bpy.context.active_object, color, 0, 1, True)


def sphere(r, at, color, scale=(1, 1, 1), seg=(12, 8), rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=at, segments=seg[0], ring_count=seg[1], rotation=rot)
    o = bpy.context.active_object
    o.scale = scale
    return finish(o, color, 0, 1, True)


def strip(a, b, w, t, color):
    """A thin box from point a to point b (cords, line, straps)."""
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    L = float(np.linalg.norm(d))
    bpy.ops.mesh.primitive_cube_add(size=1, location=tuple((a + b) / 2))
    o = bpy.context.active_object
    o.scale = (w, t, L)
    z = d / L
    o.rotation_mode = "QUATERNION"
    from mathutils import Vector
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector(tuple(z)))
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return finish(o, color, 0)


def barnacle(at, r, tilt):
    h = r * 1.1
    o = cyl(r, h, at, "barnacle", rot=tilt, verts=7, r2=r * 0.45, smooth=False)
    from mathutils import Euler, Vector
    top = np.array(at) + np.array(Euler(tilt).to_matrix() @ Vector((0, 0, h / 2)))
    cyl(r * 0.2, 0.02, tuple(top), "barnhole", rot=tilt, verts=6, smooth=False)
    return o


def build(name):
    """Join this item's parts into one mesh with the atlas material; export FBX + PNG."""
    objs = list(PARTS)
    PARTS.clear()
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)  # origin = the authored origin
    png = os.path.join(OUT, name + ".png")
    img = atlas_png(png)
    img = bpy.data.images.load(png, check_existing=False)
    mat = bpy.data.materials.new(name + "_Mat")
    try:
        mat.use_nodes = True
    except Exception:
        pass
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.7
    o.data.materials.clear()
    o.data.materials.append(mat)
    dims = list(o.dimensions)
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, name + ".fbx"), use_selection=True, object_types={"MESH"},
                             global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
                             axis_forward="Z", axis_up="Y", bake_anim=False, mesh_smooth_type="FACE",
                             use_tspace=False, use_triangles=True, path_mode="STRIP")
    co = np.array([v.co[:] for v in o.data.vertices])
    c = (co.min(0) + co.max(0)) / 2  # box centre; Roblox axes: X = -X, Y = Z, Z = Y (front -Y -> -Z)
    INFO[name] = {"size_roblox_xyz": [round(d, 2) for d in (dims[0], dims[2], dims[1])], "tris": tris,
                  "centre_roblox_xyz": [round(float(-c[0]), 3), round(float(c[2]), 3), round(float(c[1]), 3)]}
    return o


bpy.ops.wm.read_factory_settings(use_empty=True)
PARTS: list = []
INFO: dict = {}
ITEMS = []

# ------------------------------------------------------------------ Fishing Rod (5.5 studs, tip at +Z)
Z0 = -2.75
cyl(0.075, 0.1, (0, 0, Z0 + 0.05), "rubber", verts=12)                          # butt cap
cyl(0.068, 0.72, (0, 0, Z0 + 0.46), "cork", verts=12, bevel=0.02)                # rear cork grip
cyl(0.05, 0.36, (0, 0, Z0 + 1.0), "chrome", verts=12)                            # reel seat
cyl(0.062, 0.05, (0, 0, Z0 + 0.84), "gold", verts=12)                            # seat nuts
cyl(0.062, 0.05, (0, 0, Z0 + 1.16), "gold", verts=12)
cyl(0.058, 0.34, (0, 0, Z0 + 1.36), "cork", verts=12, bevel=0.02, r2=0.045)      # fore grip
cyl(0.045, 0.04, (0, 0, Z0 + 1.55), "chrome", verts=10)                          # winding check
cyl(0.04, 4.0, (0, 0, Z0 + 1.55 + 2.0), "blank", verts=8, r2=0.012)              # blank (tapered)
# reel under the seat (-Y): foot, round body, spool rim, crank with knob
box((0.05, 0.16, 0.24), (0, -0.1, Z0 + 1.0), "chrome", bevel=0.01)
cyl(0.17, 0.16, (0, -0.3, Z0 + 1.0), "reel", rot=(0, H, 0), verts=18, bevel=0.015)
cyl(0.13, 0.17, (0, -0.3, Z0 + 1.0), "line", rot=(0, H, 0), verts=18)             # line on the spool
torus(0.17, 0.02, (0.085, -0.3, Z0 + 1.0), "reeldark", rot=(0, H, 0), seg=(18, 4))
torus(0.17, 0.02, (-0.085, -0.3, Z0 + 1.0), "reeldark", rot=(0, H, 0), seg=(18, 4))
cyl(0.05, 0.06, (0.11, -0.3, Z0 + 1.0), "gold", rot=(0, H, 0), verts=10)          # crank hub
box((0.03, 0.05, 0.24), (0.14, -0.3, Z0 + 0.9), "chrome", bevel=0.01)              # crank arm
cyl(0.035, 0.1, (0.19, -0.3, Z0 + 0.8), "rubber", rot=(0, H, 0), verts=10)         # crank knob
box((0.04, 0.1, 0.06), (0, -0.44, Z0 + 1.08), "chrome", bevel=0.01)                # line roller
# guides (rings on stalks, -Y side) with red thread wraps
guides = [(Z0 + 2.2, 0.06), (Z0 + 3.1, 0.045), (Z0 + 3.95, 0.035), (Z0 + 4.7, 0.028)]
line_pts = [(0, -0.46, Z0 + 1.08)]
for z, gr in guides:
    rr = 0.04 - (z - Z0 - 1.55) / 4.0 * 0.028 + 0.003
    cyl(rr + 0.008, 0.08, (0, 0, z), "wrap", verts=8)
    box((0.012, gr + 0.03, 0.012), (0, -(rr + (gr + 0.03) / 2), z), "chrome", bevel=0)
    torus(gr, 0.008, (0, -(rr + gr + 0.03), z), "chrome", rot=(H, 0, 0), seg=(10, 4))
    line_pts.append((0, -(rr + gr + 0.03), z))
cyl(0.018, 0.05, (0, 0, Z0 + 5.48), "chrome", verts=8)                            # tip-top
torus(0.02, 0.006, (0, -0.03, Z0 + 5.5), "chrome", rot=(H, 0, 0), seg=(8, 4))
line_pts.append((0, -0.03, Z0 + 5.5))
for a, b in zip(line_pts, line_pts[1:]):
    strip(a, b, 0.012, 0.012, "line")
ITEMS.append(build("FishingRod"))

# ------------------------------------------------------------------ Big Sack (about 1.3 x 1.7 studs)
body = sphere(0.62, (0, 0, -1.05), "canvas", scale=(1.0, 0.78, 1.0), seg=(20, 14))
me = body.data
for v in me.vertices:  # lumpy: things inside push the canvas out; flat-ish bottom; narrows to the neck
    x, y, z = v.co
    zz = z  # local: the body is centred on its object
    lump = 0.05 * math.sin(x * 9 + 1) * math.cos(z * 7) + 0.04 * math.sin(y * 11 + z * 5)
    k = 1 + lump
    if zz > 0.25:
        k *= 1 - (zz - 0.25) * 1.1
    v.co = (x * k, y * k, -0.45 + (z + 0.45) * 0.3 if zz < -0.45 else z)
cyl(0.2, 0.22, (0, 0, -0.42), "canvas", verts=14, r2=0.13, smooth=True)          # gathered neck
cyl(0.13, 0.18, (0, 0, -0.24), "canvas", verts=14, r2=0.24, smooth=True)          # ruffle above the tie
for i in range(7):  # gathered folds
    a = i / 7 * 2 * math.pi
    box((0.05, 0.05, 0.3), (0.19 * math.cos(a), 0.19 * math.sin(a), -0.4), "canvasdark",
        rot=(0.25 * math.sin(a), -0.25 * math.cos(a), a), bevel=0.015, smooth=True)
torus(0.15, 0.03, (0, 0, -0.33), "cord", seg=(16, 6))                              # drawstring
strip((0.1, -0.12, -0.33), (0.18, -0.2, -0.62), 0.04, 0.04, "cord")                 # cord tails
strip((0.06, -0.14, -0.33), (0.02, -0.24, -0.66), 0.04, 0.04, "cord")
sphere(0.05, (0.18, -0.2, -0.64), "cord", seg=(8, 6))                                # knots
sphere(0.05, (0.02, -0.24, -0.68), "cord", seg=(8, 6))
box((0.42, 0.04, 0.36), (0.08, -0.5, -1.1), "patch", rot=(0.12, 0, 0.1), bevel=0.02)   # sewn patch
for dx in (-0.12, 0.28):
    strip((dx, -0.53, -0.95), (dx, -0.51, -1.27), 0.015, 0.012, "stitch")
torus(0.12, 0.035, (0, 0, -0.08), "web", rot=(H, 0, 0), seg=(14, 5))               # belt loop
box((0.1, 0.06, 0.12), (0, 0, -0.2), "chrome", bevel=0.01)                          # loop clip
ITEMS.append(build("BigSack"))

# ------------------------------------------------------------------ Life Jacket (fits a 2 x 1.6 x 1 torso)
box((2.1, 0.3, 1.78), (0, 0.64, -0.14), "foam", bevel=0.15, seg=4, smooth=True)       # back panel
for x in (-0.55, 0.0, 0.55):
    box((0.04, 0.04, 1.6), (x, 0.8, -0.14), "foamdark", bevel=0)                        # back chambers
for s in (-1, 1):
    box((0.96, 0.34, 1.62), (s * 0.53, -0.65, -0.22), "foam", bevel=0.15, seg=4, smooth=True)  # front panels
    box((0.04, 0.04, 1.4), (s * 0.53, -0.83, -0.22), "foamdark", bevel=0)               # front chamber seam
    box((0.55, 1.36, 0.24), (s * 0.66, -0.02, 0.84), "foam", bevel=0.1, seg=3, smooth=True)  # over the shoulders
    box((0.36, 0.02, 0.12), (s * 0.55, -0.83, 0.45), "tape", bevel=0)                   # reflective tape
    box((0.36, 0.02, 0.12), (s * 0.66, -0.71, 0.86), "tape", rot=(-0.5, 0, 0), bevel=0)
    for z in (-0.25, -0.75):                                                             # side straps
        box((0.08, 1.28, 0.12), (s * 1.08, 0, z), "web", bevel=0.01)
        box((0.1, 0.18, 0.2), (s * 1.1, -0.3, z), "clip", bevel=0.02)
box((1.0, 0.36, 0.42), (0, 0.5, 0.95), "foam", bevel=0.14, seg=3, smooth=True)          # collar pillow
box((0.05, 0.03, 1.5), (0, -0.82, -0.2), "zip", bevel=0)                                 # zip
for z in (0.3, -0.25, -0.8):                                                             # front straps + clips
    box((2.08, 0.05, 0.13), (0, -0.84, z), "web", bevel=0.01)
    box((0.32, 0.09, 0.22), (0, -0.88, z), "clip", bevel=0.03)
    box((0.12, 0.1, 0.1), (0, -0.92, z), "web", bevel=0.01)
ITEMS.append(build("LifeJacket"))

# ------------------------------------------------------------------ Barnacle Armor (fits a 2 x 1.6 x 1 torso)
plates = [  # (size, at, colour, rot): overlapping scrap on the chest and back
    ((0.95, 0.1, 0.72), (-0.45, -0.6, 0.35), "teal", (0.05, 0.08, 0.06)),
    ((0.95, 0.1, 0.7), (0.47, -0.62, 0.3), "steel", (0.04, -0.06, -0.05)),
    ((1.1, 0.1, 0.62), (-0.3, -0.63, -0.3), "rust", (-0.04, 0.05, -0.08)),
    ((0.9, 0.1, 0.66), (0.5, -0.6, -0.4), "yellow", (0.03, -0.04, 0.07)),
    ((1.0, 0.1, 0.78), (-0.45, 0.6, 0.2), "steel", (0.03, 0.05, 0.04)),
    ((1.0, 0.1, 0.8), (0.48, 0.62, -0.1), "rust", (-0.03, -0.04, -0.06)),
]
for size, at, col, rot in plates:
    box(size, at, col, rot=rot, bevel=0.025)
    sy = -1 if at[1] < 0 else 1
    for cx in (-0.38, 0.38):                                                             # rivets
        for cz in (0.26,):
            cyl(0.035, 0.05, (at[0] + cx * size[0] / 0.95, at[1] + sy * 0.07, at[2] + cz),
                "chrome", rot=(H, 0, 0), verts=6, smooth=False)
for s in (-1, 1):
    sphere(0.48, (s * 1.02, 0, 0.72), "teal" if s < 0 else "steel", scale=(0.95, 1.0, 0.45), seg=(14, 7),
           rot=(0, s * 0.35, 0))                                                         # hubcap shoulder guards
    cyl(0.12, 0.12, (s * 1.18, 0, 0.84), "chrome", rot=(0, s * 0.35, 0), verts=10)       # hubcap centre
    box((0.3, 1.34, 0.08), (s * 0.55, 0, 0.84), "leather", bevel=0.02)                   # shoulder straps
    for z in (0.1, -0.55):                                                               # side straps + buckles
        box((0.08, 1.3, 0.16), (s * 1.06, 0, z), "leather", bevel=0.02)
        box((0.1, 0.2, 0.22), (s * 1.1, -0.3, z), "brass", bevel=0.02)
        box((0.11, 0.08, 0.1), (s * 1.12, -0.3, z), "leather", bevel=0)
for size, at in (((2.1, 0.08, 0.16), (0, -0.62, -0.85)), ((2.1, 0.08, 0.16), (0, 0.62, -0.85)),
                 ((0.08, 1.3, 0.16), (-1.06, 0, -0.85)), ((0.08, 1.3, 0.16), (1.06, 0, -0.85))):
    box(size, at, "leather", bevel=0.02)                                                  # belt (a ring)
box((0.26, 0.08, 0.22), (0, -0.67, -0.85), "brass", bevel=0.03)                           # belt buckle
for i in range(16):                                                                       # barnacle clusters
    side = random.choice([-1, -1, 1])
    cxz = random.choice([(-0.6, 0.5), (0.55, -0.55), (-0.2, -0.45), (0.6, 0.1), (-0.5, 0.0)])
    x = cxz[0] + random.uniform(-0.18, 0.18)
    z = cxz[1] + random.uniform(-0.16, 0.16)
    r = random.uniform(0.035, 0.08)
    barnacle((x, side * 0.7, z), r, (side * -H + random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), 0))
for i in range(6):                                                                        # a few on the shoulders
    s = -1 if i < 3 else 1
    a = random.uniform(0, 2 * math.pi)
    barnacle((s * (1.02 + 0.22 * math.cos(a)), 0.25 * math.sin(a), 0.9), random.uniform(0.04, 0.07),
             (random.uniform(-0.3, 0.3), s * 0.4, 0))
ITEMS.append(build("BarnacleArmor"))

with open(os.path.join(OUT, "tools2.json"), "w") as f:
    json.dump(INFO, f, indent=1)
print("TOOLS2", json.dumps(INFO))

# ------------------------------------------------------------------ preview (final render, not for upload)
if PREVIEW:
    xs = {"FishingRod": -4.2, "BigSack": -1.9, "LifeJacket": 0.9, "BarnacleArmor": 4.0}
    for o in ITEMS:
        o.location = (xs[o.name], 0, 0.0 if o.name != "BigSack" else 0.6)
        if o.name == "FishingRod":
            o.rotation_euler = (0, 0.25, 0.5)
        if o.name in ("LifeJacket", "BarnacleArmor"):
            o.rotation_euler = (0, 0, 0.35)
    scn = bpy.context.scene
    world = bpy.data.worlds.new("w")
    try:
        world.use_nodes = True
    except Exception:
        pass
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.78, 1.0, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    scn.world = world
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 2.4
    sun.rotation_euler = (math.radians(50), 0, math.radians(-30))
    scn.collection.objects.link(sun)
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, -2.9))
    floor = bpy.context.active_object
    fm = bpy.data.materials.new("floor")
    try:
        fm.use_nodes = True
    except Exception:
        pass
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.62, 0.5, 0.32, 1)
    floor.data.materials.append(fm)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 34
    cam.location = (0, -13, 3.2)
    cam.rotation_euler = (math.radians(77), 0, 0)
    scn.collection.objects.link(cam)
    scn.camera = cam
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scn.render.engine = eng
            break
        except TypeError:
            pass
    scn.render.resolution_x, scn.render.resolution_y = 1600, 900
    scn.render.image_settings.file_format = "JPEG"
    scn.render.image_settings.quality = 88
    scn.render.filepath = PREVIEW
    try:
        scn.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    bpy.ops.render.render(write_still=True)
    print("PREVIEW", PREVIEW)
