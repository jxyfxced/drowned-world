# Believable mimic sea chest (Sunny Bay realism pass 1, A-AI, a/realism-1). Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/mimic.py -- <out_dir> <repo_root> [preview]
# Reference: old wooden sea chests / steamer trunks washed up on Gulf beaches: plank sides with gaps, end boards,
# a rounded (barrel) lid, wrought-iron straps over the lid and down the front with round rivets, corner brackets, a
# hasp plate; salt-bleached grey-brown wood on top, dark wet wood and a green algae line at the bottom; iron black
# with orange rust and rust streaks running down from every rivet.
# The mimic: a dark, wet mouth inside, a few blunt peg teeth on the rims, a long wet tongue lolling over the front.
# Three rigid pieces that Mutations.client poses (no bones): ChestBody, ChestLid (made SHUT, 0 deg; hinge = the back
# top edge of the body), ChestTongue. One texture set for all three. Kid-friendly: no gore, blunt teeth.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
from rdetail import set_detail, attr_float  # pass 2: per-pixel grain, cracks, rot, pitting, papillae
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "MimicChest"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 512
W, D, H, T = 1.0, 0.65, 1.1, 0.08  # half width, half depth, body height, wall
LR, LT = 0.66, 0.07  # lid radius, lid thickness
BAND_X = (-0.6, 0.6)


def box(name, lo, hi):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    c = (Vector(lo) + Vector(hi)) / 2
    s = Vector(hi) - Vector(lo)
    for v in bm.verts:
        v.co = Vector((v.co.x * s.x, v.co.y * s.y, v.co.z * s.z)) + c
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def cyl_x(name, r, x0, x1, seg=32, center=(0, 0, H)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=x1 - x0,
                                        location=((x0 + x1) / 2 + center[0], center[1], center[2]),
                                        rotation=(0, math.radians(90), 0))
    o = bpy.context.active_object
    o.name = o.data.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def boolean(o, cutter, op="DIFFERENCE"):
    select_only(o)
    m = o.modifiers.new("B", "BOOLEAN")
    m.operation = op
    m.object = cutter
    m.solver = "EXACT"
    bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cutter)


def bevel(o, w=0.025, seg=2):
    select_only(o)
    m = o.modifiers.new("Bv", "BEVEL")
    m.width = w
    m.segments = seg
    m.limit_method = "ANGLE"
    bpy.ops.object.modifier_apply(modifier=m.name)


def make_body(seg):
    o = box("ChestBody", (-W, -D, 0), (W, D, H))
    boolean(o, box("cut", (-W + T, -D + T, T), (W - T, D - T, H + 0.5)))
    return o


def make_lid(seg):
    o = cyl_x("ChestLid", LR, -W - 0.01, W + 0.01, seg)
    boolean(o, cyl_x("cut", LR - LT, -W + T, W - T, seg))
    boolean(o, box("cut", (-W - 1, -1, H - 1), (W + 1, 1, H)))  # keep the top half
    return o


def straps(hi):
    """Iron: two straps over the lid and down the body, corner brackets, a hasp. Returns (body bits, lid bits)."""
    bb, lb = [], []
    for x in BAND_X:
        bb.append(box("BandF", (x - 0.07, -D - 0.025, 0.0), (x + 0.07, -D + 0.005, H)))
        bb.append(box("BandB", (x - 0.07, D - 0.005, 0.0), (x + 0.07, D + 0.025, H)))
        bb.append(box("BandU", (x - 0.07, -D - 0.025, -0.02), (x + 0.07, D + 0.025, 0.005)))
        o = cyl_x("BandL", LR + 0.025, x - 0.07, x + 0.07, 40 if hi else 14)
        boolean(o, cyl_x("cut", LR - 0.005, x - 0.08, x + 0.08, 40 if hi else 14))
        boolean(o, box("cut", (x - 1, -1, H - 1), (x + 1, 1, H)))
        lb.append(o)
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * W, sy * D
            bb.append(box("Corner", (cx - 0.035, cy - 0.035, 0.0), (cx + 0.035, cy + 0.035, 0.24)))
    lb.append(box("Hasp", (-0.13, -LR - 0.03, H - 0.28), (0.13, -LR + 0.01, H + 0.12)))
    return bb, lb


def rivets():
    bb, lb = [], []
    for x in BAND_X:
        for z in (0.15, 0.45, 0.75, 1.0):
            for y in (-D - 0.03, D + 0.03):
                bb.append(uv_sphere("Rivet", (x, y, z), 0.028, (8, 6)))
        for a in (25, 60, 90, 120, 155):
            r = LR + 0.03
            lb.append(uv_sphere("Rivet", (x, -math.cos(math.radians(a)) * r, H + math.sin(math.radians(a)) * r), 0.028, (8, 6)))
    for x in (-0.08, 0.08):
        lb.append(uv_sphere("Rivet", (x, -LR - 0.035, H + 0.06), 0.022, (8, 6)))
    return bb, lb


def teeth():
    bt, lt = [], []
    for k, x in enumerate((-0.62, -0.3, 0.02, 0.34, 0.66)):
        h = 0.11 + 0.03 * ((k * 7) % 3)
        bt.append(tube("Tooth", [(x, -D + T + 0.02, H - 0.06), (x, -D + T + 0.03, H + h * 0.6), (x, -D + T + 0.04, H + h)],
                       [0.045, 0.035, 0.012], sides=7))
    for k, x in enumerate((-0.46, -0.14, 0.18, 0.5)):
        h = 0.1 + 0.02 * (k % 2)
        lt.append(tube("Tooth", [(x, -LR + LT + 0.02, H + 0.05), (x, -LR + LT + 0.03, H - h * 0.6), (x, -LR + LT + 0.04, H - h)],
                       [0.04, 0.03, 0.01], sides=7))
    return bt, lt


def make_tongue():
    m = Meta("Tongue", res=0.012)
    pts = [(0, -0.25, 0.95), (0, -0.48, 1.07), (0, -0.66, 1.12), (0, -0.84, 1.05), (0, -0.95, 0.88), (0, -0.98, 0.66)]
    wid = [0.19, 0.2, 0.2, 0.18, 0.16, 0.12]
    for i in range(len(pts) - 1):
        a, b = Vector(pts[i]), Vector(pts[i + 1])
        n = max(1, int((b - a).length / 0.04))
        for k in range(n + (1 if i == len(pts) - 2 else 0)):
            t = k / n
            p = a.lerp(b, t)
            d = (b - a).normalized()
            ang = math.degrees(math.atan2(d.z, -d.y))  # pitch of the tongue here
            w = wid[i] + (wid[i + 1] - wid[i]) * t
            m.ell(p, (w, 0.07, 0.045), rot=(-ang, 0, 0))
    return m.to_mesh("ChestTongue")


# ------------------------------------------------------------------ build
body_lo, lid_lo = make_body(16), make_lid(20)
bevel(body_lo, 0.02, 2)
bevel(lid_lo, 0.015, 1)
sbb_lo, slb_lo = straps(False)
rb_lo, rl_lo = rivets()
tb_lo, tl_lo = teeth()
tongue_lo = make_tongue()
tick("lo shapes")
body_hi, lid_hi = make_body(64), make_lid(64)
for o in (body_hi, lid_hi):
    remesh(o, 0.01)
sbb_hi, slb_hi = straps(True)
for o in sbb_hi + slb_hi:
    remesh(o, 0.008)
rb_hi = [hi_copy(o, 2) for o in rb_lo]
rl_hi = [hi_copy(o, 2) for o in rl_lo]
tb_hi = [hi_copy(o, 2) for o in tb_lo]
tl_hi = [hi_copy(o, 2) for o in tl_lo]
tongue_hi = duplicate(tongue_lo, "TongueHi")
remesh(tongue_lo, 0.03, smooth_iters=1, smooth_factor=0.4)
remesh(tongue_hi, 0.008)
tick("hi shapes")

if MODE == "preview":
    preview(os.path.join(OUT, "mimic_shape_34.png"), (0, 0, 0.8), 6.5, direction=(-0.6, -1, 0.55))
    sys.exit(0)


# ------------------------------------------------------------------ surface detail (hi)
def wood_detail(o, lid=False):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    side = (np.abs(N[:, 2]) < 0.6)
    if lid:
        ang = np.arctan2(z - H, -y)  # around the lid: planks run along x
        gap = np.abs(((ang / 0.33) % 1.0) - 0.5) * 2
    else:
        gap = np.abs(((z / 0.22) % 1.0) - 0.5) * 2  # horizontal planks
    groove = smooth(0.9, 0.97, gap) * (side | lid)
    grain = noise3(np.stack([x * 0.6, y * 6, z * 6], 1) if not lid else np.stack([x * 0.6, y * 5, z * 5], 1), 6.0, octaves=3)
    dents = np.clip(noise3(P + 3.3, 7.0, octaves=2) - 0.25, 0, 1)
    displace(o, -0.014 * groove + 0.004 * grain - 0.01 * dents)
    return groove, grain


gb, grb = wood_detail(body_hi)
gl, grl = wood_detail(lid_hi, lid=True)
for o in sbb_hi + slb_hi:
    P = verts_np(o)
    displace(o, 0.004 * noise3(P, 14.0, octaves=2) - 0.003 * np.clip(noise3(P + 1.7, 30.0) - 0.2, 0, 1))  # pitted iron
P = verts_np(tongue_hi)
displace(tongue_hi, -0.012 * smooth(0.03, 0.0, np.abs(P[:, 0])) + 0.0025 * noise3(P, 60.0))  # mid groove + papillae
tick("detail")

WOOD = srgb((150, 110, 74))
WOOD_SUN = srgb((184, 160, 128))
WOOD_WET = srgb((84, 62, 44))
ALGAE = srgb((96, 120, 58))
IRON = srgb((62, 56, 54))
RUST = srgb((168, 84, 38))
MOUTH = srgb((92, 30, 38))
GUM = srgb((176, 70, 84))
TOOTH = srgb((236, 226, 196))
TONGUE = srgb((222, 96, 112))


def paint_wood(o, groove, grain, lid=False):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n2 = noise3(P + 5.1, 3.0, octaves=2)
    c = mix(WOOD, WOOD_SUN, np.clip(smooth(0.2, 1.0, N[:, 2]) * 0.8 + 0.3 * n2, 0, 1))
    c = c * (1 + 0.16 * grain[:, None])
    c = mix(c, c * 0.45, groove)
    wl = 0.28 + 0.06 * noise3(P, 5.0)
    wet = smooth(wl, wl - 0.14, z) if not lid else np.zeros(len(P))
    c = mix(c, WOOD_WET, wet * 0.85)
    c = mix(c, ALGAE, smooth(0.13, 0.04, z + 0.03 * n2) * (1 - lid))
    inside = (np.abs(x) < W - T + 0.01) & (np.abs(y) < (D - T + 0.01 if not lid else LR - LT + 0.01)) & \
        ((z > T - 0.01) if not lid else (np.hypot(y, z - H) < LR - LT + 0.01))
    c = mix(c, MOUTH, inside * 1.0)
    if not lid:
        gum = inside * smooth(H - 0.25, H - 0.05, z)
        c = mix(c, GUM, gum * 0.7)
    rough = 0.84 + 0.05 * n2 - 0.4 * wet - 0.45 * inside
    paint(o, "Col", np.clip(c, 0, 1))
    paint(o, "Rough", np.repeat(np.clip(rough, 0, 1)[:, None], 3, 1))
    attr_float(o, "Wet", np.clip(wet + 0.35 * smooth(0.6, 0.2, z) * (1 - lid), 0, 1))  # rot creeps up from the wet
    attr_float(o, "Inside", inside * 1.0)
    set_detail(o, "wood", alt="flesh", alt_mask="Inside", along=0, alt_p=dict(scale=90.0))


def paint_iron(o):
    P = verts_np(o)
    n = noise3(P, 6.0, octaves=3)
    streak = np.clip(noise3(np.stack([P[:, 0] * 12, P[:, 1] * 12, P[:, 2] * 1.5], 1), 3.0, octaves=2), 0, 1)
    r = np.clip(0.35 + 0.8 * n + 0.6 * streak, 0, 1)
    c = mix(np.tile(IRON, (len(P), 1)), RUST, r)
    paint(o, "Col", np.clip(c, 0, 1))
    paint(o, "Rough", np.repeat((0.5 + 0.35 * r)[:, None], 3, 1))
    set_detail(o, "iron")


paint_wood(body_hi, gb, grb)
paint_wood(lid_hi, gl, grl, lid=True)
for o in sbb_hi + slb_hi + rb_hi + rl_hi:
    paint_iron(o)
for o in tb_hi + tl_hi:
    P = verts_np(o)
    n = noise3(P, 20.0)
    c = mix(np.tile(TOOTH, (len(P), 1)), srgb((196, 176, 130)), np.clip(0.3 + n, 0, 1) * 0.5)
    paint(o, "Col", c)
    paint(o, "Rough", np.full((len(P), 3), 0.35))
P = verts_np(tongue_hi)
n = noise3(P, 25.0)
ct = mix(np.tile(TONGUE, (len(P), 1)), srgb((176, 66, 84)), smooth(0.04, 0.0, np.abs(P[:, 0])) * 0.6)
ct = mix(ct, srgb((236, 130, 140)), smooth(0.85, 0.97, -P[:, 1]) * 0.4)
paint(tongue_hi, "Col", np.clip(ct * (1 + 0.06 * n[:, None]), 0, 1))
paint(tongue_hi, "Rough", np.repeat((0.12 + 0.05 * n)[:, None], 3, 1))  # wet
set_detail(tongue_hi, "flesh", scale=160.0)
tick("paint")

# ------------------------------------------------------------------ low poly pieces, one atlas
body = join([body_lo] + sbb_lo + rb_lo + tb_lo, "ChestBody")
lid = join([lid_lo] + slb_lo + rl_lo + tl_lo, "ChestLid")
tongue = tongue_lo
tongue.name = tongue.data.name = "ChestTongue"
decimate(tongue, 500)
for o in (body, lid, tongue):
    select_only(o)
    bpy.ops.object.shade_smooth()
    try:
        o.data.set_sharp_from_angle(angle=math.radians(40))
    except Exception:
        pass
allp = join([body, lid, tongue], "All")
smart_uv(allp, margin=0.006)
scale_uv_islands(allp, lambda c: c.y < -0.62 and c.z > 0.6 and abs(c.x) < 0.25, 1.6)  # tongue tip / hasp: more texels
tick("uv")
his = [body_hi, lid_hi, tongue_hi] + sbb_hi + slb_hi + rb_hi + rl_hi + tb_hi + tl_hi
base = os.path.join(OUT, NAME)
bake_set(allp, his, base, 1024, 1024, ext=0.025, ray=0.05)
for k in ("Color", "Normal", "Rough"):  # the phone-budget 512 set beside the 1024 one (choose per creature)
    im = bpy.data.images.load(base + "_" + k + ".png")
    if k != "Color":
        im.colorspace_settings.name = "Non-Color"
    im.scale(512, 512)
    im.filepath_raw = base + "_" + k + "_512.png"
    im.file_format = "PNG"
    im.save()
tick("bake")
# split back into the three pieces (same UVs, one texture set), each with its origin at its own centre
select_only(allp)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="DESELECT")
bpy.ops.object.mode_set(mode="OBJECT")
import bmesh as _bm
pieces = {}
bm = _bm.new()
bm.from_mesh(allp.data)
bm.verts.ensure_lookup_table()
# classify faces: tongue = in front of / above the rim with tongue shape, lid = above H (and teeth hanging from lid),
# by connected islands: each island's centre decides
islands = []
seen = set()
for f in bm.faces:
    if f.index in seen:
        continue
    stack, isl = [f], []
    seen.add(f.index)
    while stack:
        g = stack.pop()
        isl.append(g.index)
        for e in g.edges:
            for h in e.link_faces:
                if h.index not in seen:
                    seen.add(h.index)
                    stack.append(h)
    islands.append(isl)
bm.faces.ensure_lookup_table()


def which(isl):
    cs = [bm.faces[i].calc_center_median() for i in isl]
    c = sum(cs, Vector()) / len(cs)
    zs = [v.z for v in cs]
    if abs(c.x) < 0.25 and c.y < -0.2 and min(zs) > 0.55 and max(abs(v.x) for v in cs) < 0.24 and len(isl) > 60:
        return "ChestTongue"
    if c.z > H + 0.001 or (min(zs) > H - 0.2 and c.y < -LR + LT + 0.08 and c.z < H + 0.01 and max(zs) <= H + 0.06 and False):
        return "ChestLid"
    return "ChestBody"


label = {}
for isl in islands:
    k = which(isl)
    # lid teeth hang below H: an island whose top touches the lid underside and whose centre is under it
    cs = [bm.faces[i].calc_center_median() for i in isl]
    if k == "ChestBody" and len(isl) < 80 and max(v.z for v in cs) > H + 0.02:
        k = "ChestLid"
    for i in isl:
        label[i] = k
bm.free()
for nm in ("ChestBody", "ChestLid", "ChestTongue"):
    o = duplicate(allp, nm)
    bm = _bm.new()
    bm.from_mesh(o.data)
    bm.faces.ensure_lookup_table()
    kill = [f for f in bm.faces if label[f.index] != nm]
    _bm.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(o.data)
    bm.free()
    select_only(o)
    bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
    pieces[nm] = o
bpy.data.objects.remove(allp)
for o in pieces.values():
    fbx_material(o, base, NAME)
select_only(pieces["ChestBody"])
for o in pieces.values():
    o.select_set(True)
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, NAME + ".fbx"), use_selection=True, object_types={"MESH"},
                         global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
                         axis_forward="Z", axis_up="Y", bake_anim=False, mesh_smooth_type="OFF", use_tspace=True,
                         use_triangles=True, path_mode="COPY", embed_textures=True)
tick("export")
man = dict(name=NAME, version="realism-2", meshes={k: tris_of(o) for k, o in pieces.items()},
           tris_total=sum(tris_of(o) for o in pieces.values()),
           centres_fbx={k: fbxspace(o.location) for k, o in pieces.items()},
           hinge_fbx=fbxspace((0, D, H)), lid_made="shut (0 deg)", times_s=TIMES,
           script="art/blender/scripts/real/mimic.py (+ rlib.py)")
with open(os.path.join(REPO, "art", "blender", "MimicChestReal.json"), "w") as f:
    import json
    json.dump(man, f, indent=1)
print("MANIFEST", man["meshes"], man["tris_total"])
for h in his:
    h.hide_render = True
for o in pieces.values():
    pbr_preview_material(o, base)
lidp = pieces["ChestLid"]
lidp.rotation_mode = "XYZ"
# preview with the lid a little open (as in the game: never fully shut)
piv = Vector((0, D, H))
from mathutils import Matrix
lidp.matrix_world = Matrix.Translation(piv) @ Matrix.Rotation(math.radians(-14), 4, "X") @ Matrix.Translation(-piv) @ lidp.matrix_world
preview(os.path.join(OUT, "mimic_lo_34.png"), (0, 0, 0.8), 6.5, direction=(-0.6, -1, 0.55))
preview(os.path.join(OUT, "mimic_lo_front.png"), (0, -0.4, 0.9), 4.2, direction=(-0.2, -1, 0.3))
preview(os.path.join(OUT, "mimic_lo_close.png"), (0.45, -0.66, 0.75), 1.6, direction=(-0.35, -1, 0.25))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "MimicChestReal.blend"), compress=True)
tick("done")
