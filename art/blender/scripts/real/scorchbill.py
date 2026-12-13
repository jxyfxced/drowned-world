# Scorchbill, the heron-iguana wyvern (Sunny Bay boss, realism-6, A-AI, a/realism-6; story.md "The fire bosses").
#   blender -b --factory-startup --python art/blender/scripts/real/scorchbill.py -- <out_dir> <repo_root> [preview]
# A great blue heron (Ardea herodias: long S-curved neck, white face with a black stripe over the eye and a black
# plume, a long yellow dagger bill, blue-grey wings with slate flight feathers, long yellow-olive legs) joined with a
# green iguana (scaly grey-green body, dark tail bands, a crest of spines down the back and tail, long claws): a wyvern
# that walks on its wing-bends and legs like a bat. The bill has grown small teeth. The soft pale chest plumes under
# the wings are the weak spot. Faces -Y, left = +X. Bones: BoneRig quad names with the wings as front legs
# (Wing_L/R_Upper/Lower/Hand), the heron legs as back legs, Tail1..4, Jaw = the lower bill. About 15k triangles.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
from rdetail import set_detail, attr_float
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "Scorchbill"
os.makedirs(OUT, exist_ok=True)
reset()
rng = np.random.default_rng(21)
TEX = 1024

TAIL = [(0, 2.6, 5.4), (0, 4.9, 4.7), (0, 7.2, 3.7), (0, 9.3, 2.7), (0, 11.2, 1.9)]
TAILR = [0.95, 0.7, 0.48, 0.3, 0.08]
NECK = [(0, -3.4, 7.0), (0, -4.0, 8.4), (0, -3.6, 9.6), (0, -4.2, 10.7), (0, -5.0, 11.2)]  # heron S-curve
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 1.0)),
    ("Hips", "Root", (0, 2.4, 5.5), (0, 0.0, 5.8)),
    ("Spine", "Hips", (0, 0.0, 5.8), (0, -2.4, 6.2)),
    ("Chest", "Spine", (0, -2.4, 6.2), (0, -3.4, 7.0)),
    ("Neck", "Chest", (0, -3.4, 7.0), (0, -4.2, 10.7)),
    ("Head", "Neck", (0, -4.2, 10.7), (0, -6.0, 11.1)),
    ("Jaw", "Head", (0, -5.4, 10.85), (0, -9.2, 10.5)),
]
for s, x in (("L", 1), ("R", -1)):
    BONES += [
        ("Wing_%s_Upper" % s, "Chest", (1.4 * x, -2.8, 7.0), (4.6 * x, -1.6, 8.8)),
        ("Wing_%s_Lower" % s, "Wing_%s_Upper" % s, (4.6 * x, -1.6, 8.8), (5.8 * x, -3.4, 3.4)),
        ("Wing_%s_Hand" % s, "Wing_%s_Lower" % s, (5.8 * x, -3.4, 3.4), (6.0 * x, -4.4, 0.3)),
        ("Leg_B%s_Upper" % s, "Hips", (1.0 * x, 2.0, 5.0), (1.5 * x, 1.0, 3.3)),
        ("Leg_B%s_Lower" % s, "Leg_B%s_Upper" % s, (1.5 * x, 1.0, 3.3), (1.6 * x, 2.0, 0.6)),
        ("Leg_B%s_Foot" % s, "Leg_B%s_Lower" % s, (1.6 * x, 2.0, 0.6), (1.6 * x, 0.6, 0.1)),
    ]
for i in range(4):
    BONES.append(("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, TAIL[i], TAIL[i + 1]))
BM = {n: (Vector(h), Vector(t)) for n, p, h, t in BONES}

# ------------------------------------------------------------------ body (metaballs)
b = Meta("ScorchBody", res=0.045)
b.ell((0, 0.0, 5.8), (1.8, 3.0, 1.35))            # scaly iguana body
b.ell((0, -2.6, 6.4), (1.6, 1.4, 1.45))           # deep chest (heron breast)
b.ell((0, -2.9, 5.9), (1.0, 0.9, 1.0))            # chest plumes (the weak spot)
b.ell((0, 2.2, 5.5), (1.25, 1.2, 1.0))            # hips
b.limb(NECK, [0.72, 0.5, 0.42, 0.4, 0.42], step=0.08)
b.ell((0, -5.3, 11.15), (0.5, 0.75, 0.5))         # head
for x in (1, -1):
    # shoulders where the wings come out, thighs
    b.ball((1.3 * x, -2.8, 7.0), 0.65)
    b.limb([BM["Leg_B%s_Upper" % ("L" if x > 0 else "R")][0], BM["Leg_B%s_Upper" % ("L" if x > 0 else "R")][1]], [0.6, 0.38], step=0.08)
    lw = "Leg_B%s_" % ("L" if x > 0 else "R")
    b.limb([BM[lw + "Lower"][0], BM[lw + "Lower"][1]], [0.2, 0.14], step=0.06)  # thin heron shank
    b.ball(BM[lw + "Foot"][0], 0.16)
b.limb(TAIL, TAILR, step=0.08)
body = b.to_mesh("ScorchBodyMB")
# bill: upper on Head (part of the head mesh), lower on Jaw
u = Meta("ScorchBill", res=0.025)
u.limb([(0, -5.6, 11.05), (0, -7.2, 10.85), (0, -8.6, 10.6), (0, -9.5, 10.42)], [0.3, 0.2, 0.12, 0.03], step=0.03)
bill = u.to_mesh("ScorchBillMB")
l = Meta("ScorchJaw", res=0.025)
l.limb([(0, -5.5, 10.75), (0, -7.1, 10.6), (0, -8.5, 10.42), (0, -9.3, 10.32)], [0.26, 0.17, 0.1, 0.03], step=0.03)
jaw = l.to_mesh("ScorchJawMB")
for o in (bill, jaw):
    P = verts_np(o)
    P[:, 0] *= 0.75  # a narrow dagger
    set_verts(o, P)

# wings: an arm (upper + forearm + hand with three iguana claws on the bend at the ground)
wings, claws, feathers = [], [], []
for s, x in (("L", 1), ("R", -1)):
    up, lw, hd = BM["Wing_%s_Upper" % s], BM["Wing_%s_Lower" % s], BM["Wing_%s_Hand" % s]
    w = Meta("Wing" + s, res=0.035)
    w.limb([up[0], up[1], lw[1], hd[1]], [0.72, 0.5, 0.34, 0.26], step=0.07)
    wings.append((w.to_mesh("Wing" + s), s))
    for k in range(3):
        a = math.radians(-35 + 35 * k)
        d = Vector((math.sin(a) * x * 0.6, -math.cos(a), -0.3)).normalized()
        c0 = Vector(hd[1]) + Vector((0, 0, 0.15))
        claws.append((tube("Claw", [c0, c0 + d * 0.5, c0 + d * 0.85 + Vector((0, 0, -0.25))], [0.13, 0.09, 0.01], sides=6), "Wing_%s_Hand" % s))
    # flight feathers: long slate primaries from the hand and forearm sweeping back and down to the flank;
    # blue-grey secondaries from the upper arm (a half-open heron wing)
    n_p = 18
    for k in range(n_p):
        t = k / (n_p - 1)
        root = Vector(lw[1]).lerp(Vector(lw[0]), t * 0.85) + Vector((0, 0.2, 0))
        tip_dir = Vector((0.15 * x * (1 - t), 1.0, -0.35 - 0.4 * (1 - t))).normalized()
        L = 6.2 - 2.4 * t
        f = tube("Primary", [root, root + tip_dir * L * 0.5 + Vector((0, 0, -0.1)), root + tip_dir * L], [0.75, 0.7, 0.22], sides=6)
        P = verts_np(f)
        rel = P - np.array(root)
        side = np.array([x, 0, 0.25])
        side /= np.linalg.norm(side)
        rel -= np.outer(rel @ side, side) * 0.85  # flatten across the wing (thin vane)
        set_verts(f, np.array(root) + rel)
        feathers.append((f, "Wing_%s_Lower" % s if t > 0.2 else "Wing_%s_Hand" % s, "P", t))
    n_s = 12
    for k in range(n_s):
        t = k / (n_s - 1)
        root = Vector(up[0]).lerp(Vector(up[1]), 0.15 + 0.85 * t) + Vector((0, 0.25, -0.1))
        tip_dir = Vector((0.05 * x, 1.0, -0.5)).normalized()
        L = 4.0 - 0.8 * t
        f = tube("Secondary", [root, root + tip_dir * L * 0.5, root + tip_dir * L], [0.85, 0.75, 0.22], sides=6)
        P = verts_np(f)
        rel = P - np.array(root)
        side = np.array([x * 0.3, 0, 1.0])
        side /= np.linalg.norm(side)
        rel -= np.outer(rel @ side, side) * 0.85
        set_verts(f, np.array(root) + rel)
        feathers.append((f, "Wing_%s_Upper" % s, "S", t))
# heron toes: three forward, one back
toes = []
for x in (1, -1):
    ft = BM["Leg_B%s_Foot" % ("L" if x > 0 else "R")][0]
    for ang in (-30, 0, 30, 180):
        a = math.radians(ang)
        d = Vector((math.sin(a) * x, -math.cos(a), 0)).normalized()
        r0 = Vector((ft.x, ft.y, 0.12))
        L = 1.4 if ang != 180 else 0.8
        toes.append(tube("Toe", [r0, r0 + d * L * 0.6, r0 + d * L, r0 + d * (L + 0.25) + Vector((0, 0, -0.08))], [0.09, 0.07, 0.05, 0.01], sides=5))
# iguana crest: spines down the back and the tail
spines = []
for k in range(26):
    t = k / 25
    yy = -1.8 + 13.0 * t
    if yy < 2.4:
        zz = 6.95 - 0.05 * yy
    else:
        tp = np.array(TAIL)
        zz = float(np.interp(yy, tp[:, 1], tp[:, 2])) + float(np.interp(yy, tp[:, 1], TAILR)) * 0.9
    h = 0.75 * (1 - t) + 0.12
    c = Vector((0, yy, zz))
    spines.append(tube("Spine", [c, c + Vector((0, 0.08, h * 0.55)), c + Vector((0, 0.2, h))], [0.14 * (1 - 0.6 * t), 0.08, 0.008], sides=4))
# teeth along the bill edges (the mutation), a black head plume, yellow eyes
teeth = []
for sx in (1, -1):
    for k in range(9):
        yy = -6.0 - 2.8 * k / 8
        w = 0.2 - 0.15 * k / 8
        zz = 10.85 - 0.12 * (k / 8) * 2.4
        root = Vector((w * sx, yy, zz))
        teeth.append(tube("Tooth", [root, root + Vector((0, 0, -0.07)), root + Vector((0, 0.01, -0.14))], [0.035, 0.022, 0.004], sides=4))
plume = tube("Plume", [(0, -4.9, 11.55), (0, -4.0, 11.7), (0, -2.9, 11.5), (0, -2.2, 11.2)], [0.08, 0.07, 0.05, 0.01], sides=5)
EYES = [((0.36 * x, -5.55, 11.3), x) for x in (1, -1)]
eyes = [uv_sphere("Eye%d" % i, c, 0.12, (12, 8)) for i, (c, x) in enumerate(EYES)]
tick("parts")

if MODE == "preview":
    for o in [body, bill, jaw] + [w for w, _ in wings]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "scorch_shape_34.png"), (0, -1, 5.5), 34)
    preview(os.path.join(OUT, "scorch_shape_head.png"), (0, -6.5, 10.8), 8, direction=(-0.6, -1, 0.2))
    sys.exit(0)

body_lo = duplicate(body, NAME)
remesh(body, 0.032)
remesh(body_lo, 0.11, smooth_iters=2, smooth_factor=0.4)
billj = []
for o in (bill, jaw):
    lo_ = duplicate(o, o.name + "Lo")
    remesh(o, 0.016)
    remesh(lo_, 0.05, smooth_iters=1, smooth_factor=0.3)
    billj.append(lo_)
wing_lo = []
for o, s in wings:
    lo_ = duplicate(o, o.name + "Lo")
    remesh(o, 0.025)
    remesh(lo_, 0.08, smooth_iters=1, smooth_factor=0.3)
    wing_lo.append((lo_, s))
tick("remesh")

# ================================================================== colour
SCALE = srgb((96, 112, 84))
BAND = srgb((52, 60, 44))
GREY = srgb((128, 140, 152))
WHITE = srgb((226, 226, 218))
BLACK = srgb((30, 32, 36))
CHEST = srgb((196, 196, 188))
BILL = srgb((214, 168, 62))
LEG = srgb((150, 140, 70))
SLATE = srgb((62, 70, 84))


def body_paint(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n1 = noise3(P, 0.7, octaves=3)
    # where the heron is: the neck, the head and the breast (feathers); the rest is iguana scales
    feather = np.clip(smooth(-2.0, -2.8, y) + smooth(7.6, 8.0, z) * smooth(-1.5, -2.5, y), 0, 1)
    sc = mix(SCALE, BAND, smooth(0.55, 0.85, np.sin(y * 1.6 + 0.5 * n1)) * smooth(1.0, 3.0, y))
    sc = mix(sc, srgb((150, 160, 120)), smooth(-0.3, -0.7, N[:, 2]) * 0.6)
    fe = mix(GREY, WHITE, smooth(-0.2, -0.6, N[:, 1] + 0.3 * N[:, 2]) * smooth(7.0, 8.5, z))  # white throat
    streak = smooth(0.82, 0.95, np.sin(x * 22 + 0.6 * n1)) * smooth(-0.3, -0.6, N[:, 1]) * smooth(7.5, 9.5, z) * smooth(10.6, 10.0, z)
    fe = mix(fe, BLACK, streak * 0.8)  # the black streaks down the front of the neck
    fe = mix(fe, CHEST, smooth(7.2, 6.6, z) * smooth(-2.4, -2.9, y))  # soft pale breast plumes
    head = smooth(10.4, 10.7, z) * smooth(-4.6, -4.9, y)
    fe = mix(fe, WHITE, head)
    stripe = head * smooth(0.18, 0.1, np.abs(z - 11.42 - 0.18 * (y + 5.3))) * smooth(0.2, 0.32, np.abs(x))
    fe = mix(fe, BLACK, stripe)
    legs = smooth(3.4, 3.0, z) * smooth(0.6, 0.9, np.abs(x))
    c = mix(sc, fe, feather[:, None] if False else feather)
    c = mix(c, LEG, legs)
    c = c * (1 + 0.06 * noise3(P, 5.0)[:, None])
    rough = 0.55 + 0.1 * n1 + 0.15 * feather
    return np.clip(c, 0, 1), np.clip(rough, 0.3, 1), feather


col, rough, feather = body_paint(body)
paint(body, "Col", col)
paint(body, "Rough", np.repeat(rough[:, None], 3, 1))
attr_float(body, "Feather", feather)
attr_float(body, "ScaleMix", np.clip(smooth(-0.2, -0.6, normals_np(body)[:, 2]) * 0.7 + 0.3, 0, 1))
set_detail(body, "scales", alt="softfeathers", alt_mask="Feather", alt_p=dict(scale=30.0, bump=0.5),
           big=14.0, fine=30.0, crease_dark=0.5, sheen=0.05, bump=0.9, dist=0.014)
his = [body]
for o, lo_ in ((bill, billj[0]), (jaw, billj[1])):
    P = verts_np(o)
    c = mix(np.tile(BILL, (len(P), 1)), srgb((90, 80, 50)), smooth(-6.0, -5.6, P[:, 1]) * 0.6)  # darker at the base
    c = mix(c, srgb((70, 66, 50)), smooth(-8.8, -9.4, P[:, 1]) * 0.5)
    paint(o, "Col", c)
    paint(o, "Rough", np.full((len(P), 3), 0.42))
    set_detail(o, "leather", scale=120.0)
    his.append(o)
for o, s in wings:
    P = verts_np(o)
    c = mix(np.tile(GREY, (len(P), 1)), SCALE, smooth(4.0, 2.5, P[:, 2]))  # scaly iguana hand near the ground
    paint(o, "Col", c)
    paint(o, "Rough", np.full((len(P), 3), 0.6))
    attr_float(o, "Feather", smooth(2.5, 4.0, P[:, 2]))
    attr_float(o, "ScaleMix", np.full(len(P), 0.6))
    set_detail(o, "scales", alt="softfeathers", alt_mask="Feather", alt_p=dict(scale=34.0, bump=0.5), big=20.0, fine=40.0)
    his.append(o)
for f, bn, kind, t in feathers:
    hh = hi_copy(f, 1)
    P = verts_np(hh)
    base = SLATE if kind == "P" else GREY
    c = np.tile(base, (len(P), 1)) * (1 + 0.15 * noise3(P, 3.0)[:, None])
    paint(hh, "Col", np.clip(c, 0, 1))
    paint(hh, "Rough", np.full((len(P), 3), 0.6))
    set_detail(hh, "softfeathers", scale=24.0, bump=0.6)
    his.append(hh)


def flat(objs, rgb, r, kind=None, **kp):
    for o in objs:
        hh = hi_copy(o, 1)
        paint_flat(hh, rgb, r)
        if kind:
            set_detail(hh, kind, **kp)
        his.append(hh)


flat([o for o, _ in claws], (44, 40, 34), 0.45)
flat(toes, (150, 140, 70), 0.5, "scales", big=40.0, fine=80.0)
flat(spines, (110, 120, 86), 0.5)
flat(teeth, (214, 206, 186), 0.45)
flat([plume], (24, 26, 30), 0.5)
for i, (c, sx) in enumerate(EYES):  # heron: a yellow eye, black round pupil
    hh = hi_copy(eyes[i], 2)
    eye_paint(hh, c, (0.9 * sx, -0.4, 0.1), iris=(232, 200, 60), ring=(150, 110, 30), sclera=(200, 170, 60), iris_cos=0.3,
              pupil_cos=0.82)
    his.append(hh)
tick("paint")

decimate(body_lo, 6000)
for o in billj:
    decimate(o, 500)
arm = armature(NAME, BONES)
toe_lo = join(toes, "ScorchToes")
spine_lo = join(spines, "ScorchSpines")
body_all = join([body_lo, toe_lo, spine_lo], NAME)
skin_auto(body_all, arm, exclude=("Root", "Jaw") + tuple("Wing_%s_%s" % (s, p) for s in "LR" for p in ("Upper", "Lower", "Hand")))
parts = [body_all]
for o, s in wing_lo:
    decimate(o, 900)
    cl = join([c for c, bn in claws if bn.startswith("Wing_%s" % s)], "Claws" + s)
    wo = join([o, cl], "Wing" + s)
    skin_auto(wo, arm, exclude=tuple(n for n, p, h, t in BONES if not n.startswith("Wing_%s" % s)))
    parts.append(wo)
for f, bn, kind, t in feathers:
    skin_rigid(f, arm, bn)
    parts.append(f)
for o, bn in ((billj[0], "Head"), (join(teeth, "ScorchTeeth"), "Head"), (plume, "Head"), (eyes[0], "Head"),
              (eyes[1], "Head"), (billj[1], "Jaw")):
    skin_rigid(o, arm, bn)
    select_only(o)
    bpy.ops.object.shade_smooth()
    parts.append(o)
lo = join(parts, NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.003)
scale_uv_islands(lo, lambda c: c.z > 9.8, 1.6)  # the head and bill
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.08, ray=0.16)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "Scorchbill.json"), NAME, [lo], BONES,
               dict(version="realism-6", script="art/blender/scripts/real/scorchbill.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 2) for v in lo.dimensions]))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "scorch_lo_34.png"), (0, -1, 5.5), 34)
preview(os.path.join(OUT, "scorch_lo_head.png"), (0, -6.5, 10.8), 8, direction=(-0.6, -1, 0.2))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "ScorchbillReal.blend"), compress=True)
tick("done")
