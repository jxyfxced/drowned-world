# Believable wet raccoon for the Bandit look (Coon, CoralCoon) (Sunny Bay realism pass 5, A-AI, a/realism-5). Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/coon.py -- <out_dir> <repo_root> [preview]
# Reference (photos of northern raccoons, Procyon lotor): body pear-shaped, the rump higher than the shoulders (hind
# legs longer), short legs, walks flat-footed (plantigrade); a broad head with flared cheek fur, a short pointed muzzle,
# small rounded upright ears with pale rims; the black "bandit" mask across the eyes, white brows and muzzle sides, a
# dark stripe down the nose; grizzled grey coat (guard hairs with dark bands and pale tips), browner on the neck and
# back; a bushy tail with 5-7 black rings and a black tip; front paws are long-fingered "hands" with five spread
# fingers, dark leathery skin, short claws.
# Same bone names as the old Bandit (art/blender/Bandit.json), so BONE_RIG.Profiles.Bandit drives it unchanged.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
from rdetail import set_detail, attr_float, attr_vec
from mathutils import kdtree, Vector
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "Bandit"
os.makedirs(OUT, exist_ok=True)
reset()

HI_VOX = 0.009
LO_TRIS = 3500
TEX = 1024

# ------------------------------------------------------------------ skeleton (Blender coords, faces -Y; L = +X)
FX, BX = 0.2, 0.22
TAIL = [(0, 0.74, 1.0), (0, 1.08, 0.88), (0, 1.38, 0.7), (0, 1.62, 0.52), (0, 1.8, 0.4)]
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 0.3)),
    ("Hips", "Root", (0, 0.45, 1.0), (0, -0.1, 0.98)),
    ("Spine", "Hips", (0, -0.1, 0.98), (0, -0.55, 0.92)),
    ("Chest", "Spine", (0, -0.55, 0.92), (0, -0.85, 0.93)),
    ("Neck", "Chest", (0, -0.85, 0.93), (0, -1.0, 1.02)),
    ("Head", "Neck", (0, -1.02, 1.04), (0, -1.42, 0.98)),
    ("Jaw", "Head", (0, -1.17, 0.93), (0, -1.44, 0.9)),
    ("Ear_L", "Head", (0.15, -1.02, 1.17), (0.17, -1.02, 1.33)),
    ("Ear_R", "Head", (-0.15, -1.02, 1.17), (-0.17, -1.02, 1.33)),
]
for s, x in (("L", 1), ("R", -1)):
    BONES += [
        ("Leg_F%s_Upper" % s, "Chest", (FX * x, -0.66, 0.74), (FX * x, -0.62, 0.42)),
        ("Leg_F%s_Lower" % s, "Leg_F%s_Upper" % s, (FX * x, -0.62, 0.42), (FX * x, -0.68, 0.11)),
        ("Leg_F%s_Foot" % s, "Leg_F%s_Lower" % s, (FX * x, -0.68, 0.11), (FX * x, -0.86, 0.03)),
        ("Leg_B%s_Upper" % s, "Hips", (BX * x, 0.42, 0.88), (BX * x, 0.3, 0.46)),
        ("Leg_B%s_Lower" % s, "Leg_B%s_Upper" % s, (BX * x, 0.3, 0.46), (BX * x, 0.56, 0.13)),
        ("Leg_B%s_Foot" % s, "Leg_B%s_Lower" % s, (BX * x, 0.56, 0.13), (BX * x, 0.3, 0.03)),
    ]
for i in range(4):
    BONES.append(("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, TAIL[i], TAIL[i + 1]))

# ------------------------------------------------------------------ body: one smooth skin (metaballs)
b = Meta("CoonBody", res=0.014)
b.ell((0, -0.4, 0.76), (0.31, 0.5, 0.3))           # ribcage
b.ell((0, -0.66, 0.84), (0.25, 0.22, 0.25))        # shoulders
b.ell((0, 0.25, 0.86), (0.36, 0.48, 0.37))         # the big round rump (higher than the shoulders)
b.ell((0, 0.55, 0.92), (0.28, 0.25, 0.28))         # croup
for x in (1, -1):
    b.ell((0.22 * x, 0.4, 0.66), (0.15, 0.27, 0.3), rot=(-10, 0, 0))  # thigh
    b.ell((0.2 * x, -0.64, 0.62), (0.12, 0.17, 0.22), rot=(10, 0, 0))  # upper arm
    b.limb([(FX * x, -0.63, 0.5), (FX * x, -0.62, 0.34), (FX * x, -0.66, 0.16), (FX * x, -0.69, 0.08)],
           [0.105, 0.085, 0.066, 0.058], step=0.03)  # forearm to the wrist
    b.limb([(BX * x, 0.32, 0.52), (BX * x, 0.42, 0.3), (BX * x, 0.55, 0.15), (BX * x, 0.56, 0.08)],
           [0.12, 0.09, 0.07, 0.06], step=0.03)  # shin to the heel (the hind sole is the hand mesh below)
b.caps((0, -0.78, 0.88), (0, -1.0, 1.0), 0.2)        # neck
b.ell((0, -1.1, 1.04), (0.235, 0.21, 0.18))          # broad skull
for x in (1, -1):
    b.ell((0.17 * x, -1.1, 0.97), (0.12, 0.12, 0.11))  # flared cheek fur
b.ell((0, -1.3, 0.98), (0.1, 0.15, 0.085))           # muzzle, tapering
b.ell((0, -1.42, 0.98), (0.055, 0.07, 0.055))
b.ell((0, -1.49, 0.99), (0.038, 0.03, 0.033))        # nose leather
for x in (1, -1):
    b.ell((0.155 * x, -1.02, 1.25), (0.085, 0.032, 0.09), rot=(0, -20 * x, 0), stiff=1.4)  # rounded upright ear
b.limb(TAIL, [0.11, 0.135, 0.13, 0.11, 0.06], step=0.03)  # bushy tail
body = b.to_mesh("CoonBodyMB")

j = Meta("CoonJaw", res=0.01)
j.ell((0, -1.33, 0.915), (0.07, 0.12, 0.04))
j.ball((0, -1.2, 0.93), 0.06)
jaw = j.to_mesh("CoonJawMB")


# hands: five long spread fingers on a narrow palm, short claws (front); the hind feet are longer flat soles
def hand(x, wrist, palm, toward, finger_len, name):
    h = Meta(name, res=0.006)
    w, p = Vector(wrist), Vector(palm)
    h.limb([w, p], [0.05, 0.045], step=0.012)
    h.ell(p, (0.055, 0.06, 0.028))
    claws = []
    for k, ang in enumerate((-55, -25, 0, 25, 50)):
        a = math.radians(ang * (1 if x > 0 else -1))
        d = Vector((math.sin(a) * 0.9, -math.cos(a), 0.0)).normalized()
        L = finger_len * (0.65 if k in (0, 4) else 1.0 if k == 2 else 0.88)
        root = p + Vector((d.x * 0.04, d.y * 0.04 + toward, -0.005))
        mid = root + d * L * 0.55 + Vector((0, 0, 0.006))
        tipp = root + d * L + Vector((0, 0, -0.012))
        h.limb([root, mid, tipp], [0.017, 0.014, 0.011], step=0.006)
        h.ball(mid, 0.016)  # knuckle
        claws.append((tipp, d))
    return h.to_mesh(name), claws


hands, claw_list = [], []
for s, x in (("L", 1), ("R", -1)):
    o, cl = hand(x, (FX * x, -0.69, 0.07), (FX * x, -0.76, 0.03), -0.0, 0.085, "HandF" + s)
    hands.append((o, "Leg_F%s_Foot" % s))
    claw_list += [(c, d, "Leg_F%s_Foot" % s) for c, d in cl]
    o, cl = hand(x, (BX * x, 0.55, 0.05), (BX * x, 0.42, 0.03), -0.02, 0.075, "HandB" + s)
    # the hind sole: a long flat heel-to-toe pad under the palm
    hands.append((o, "Leg_B%s_Foot" % s))
    claw_list += [(c, d, "Leg_B%s_Foot" % s) for c, d in cl]
claws = []
for c, d, bn in claw_list:
    claws.append((tube("Claw", [c - d * 0.004, c + d * 0.014 + Vector((0, 0, -0.004)), c + d * 0.026 + Vector((0, 0, -0.012))],
                       [0.009, 0.006, 0.0015], sides=4), bn))

EYE_R = 0.036
EYES = [((0.1 * x, -1.255, 1.075), x) for x in (1, -1)]
eyes = [uv_sphere("Eye%d" % i, c, EYE_R, (12, 8)) for i, (c, x) in enumerate(EYES)]
tongue = uv_sphere("Tongue", (0, -1.33, 0.935), 1.0, (10, 5), scale=(0.05, 0.1, 0.018))
tick("parts")

if MODE == "preview":
    for o in [body, jaw] + [h for h, _ in hands]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "coon_shape_34.png"), (0, -0.3, 0.75), 4.2)
    preview(os.path.join(OUT, "coon_shape_side.png"), (0, -0.2, 0.75), 4.2, direction=(-1, 0, 0.05))
    preview(os.path.join(OUT, "coon_shape_head.png"), (0, -1.25, 1.0), 1.3, direction=(-0.5, -1, 0.2))
    sys.exit(0)

body_lo = duplicate(body, NAME)
remesh(body, HI_VOX)
remesh(body_lo, 0.028, smooth_iters=2, smooth_factor=0.4)
jaw_lo = duplicate(jaw, "CoonJawLo")
remesh(jaw, HI_VOX)
remesh(jaw_lo, 0.02, smooth_iters=1, smooth_factor=0.4)
hand_lo = []
for o, bn in hands:
    lo_ = duplicate(o, o.name + "Lo")
    remesh(o, 0.005)
    remesh(lo_, 0.012, smooth_iters=1, smooth_factor=0.3)
    hand_lo.append((lo_, bn))
tick("remesh")

# ---- fur flow: nose -> tail on the body, down the legs, along the tail, back from the nose over the head
P = verts_np(body)
x, y, z = P[:, 0], P[:, 1], P[:, 2]
ax = np.abs(x)
leg = smooth(0.62, 0.45, z) * (ax > 0.1)
tailw = smooth(0.7, 0.85, y) * smooth(1.15, 1.0, z)
flow = np.zeros_like(P)
flow[:, 1] = 1.0
flow[:, 2] = -0.15
flow = mix(flow, np.array([0, 0.1, -1.0]), leg)
flow = mix(flow, np.array([0, 0.8, -0.55]), tailw)
headw = smooth(-0.95, -1.05, y)
flow = mix(flow, np.array([0, 1.0, 0.15]), headw)
cheek = headw * smooth(0.1, 0.18, ax) * smooth(1.08, 0.95, z)
flow = mix(flow, np.array([0, 0.4, -0.5]) + np.c_[np.sign(x), np.zeros_like(x), np.zeros_like(x)] * 0.9, cheek)
flow /= np.linalg.norm(flow, axis=1)[:, None]
along = (P * flow).sum(1)
perp = P - flow * along[:, None]
strands = noise3(perp * 40.0 + flow * (along * 5.0)[:, None], 1.0, octaves=2)
clumps = noise3(P, 9.0, octaves=2)
longfur = np.clip(tailw * 1.2 + cheek + smooth(0.3, 0.6, y) * smooth(0.6, 0.9, z) * 0.5, 0, 1)
amp = 0.005 * strands + 0.005 * clumps + 0.01 * longfur * (0.5 + 0.5 * clumps)
amp *= 1 - 0.7 * smooth(-1.25, -1.38, y)  # short fur on the muzzle
displace(body, amp)
tick("fur detail")

# ================================================================== colour + roughness
GREY = srgb((118, 118, 120))  # realism-5 v3: cooler (the game grade warms everything)
GREY_L = srgb((172, 170, 168))
BROWN = srgb((104, 92, 80))
DARK = srgb((40, 36, 33))
BLACK = srgb((22, 20, 19))
WHITE = srgb((226, 222, 214))
BUFF = srgb((168, 158, 140))
SKIN = srgb((46, 40, 38))
MUD = srgb((80, 66, 52))


def ring_t(P):
    """distance along the tail from its base (0) to the tip (1), and the ring mask (1 = black ring)."""
    pts = np.array(TAIL)
    seg = np.diff(pts, axis=0)
    L = np.linalg.norm(seg, axis=1)
    cum = np.concatenate([[0], np.cumsum(L)])
    best = np.full(len(P), 1e9)
    tt = np.zeros(len(P))
    for i in range(len(seg)):
        d = seg[i] / L[i]
        u = np.clip(((P - pts[i]) @ d) / L[i], 0, 1)
        q = pts[i] + np.outer(u * L[i], d)
        dist = np.linalg.norm(P - q, axis=1)
        m = dist < best
        best[m] = dist[m]
        tt[m] = (cum[i] + u[m] * L[i]) / cum[-1]
    return tt


def coat(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    n1 = noise3(P, 4.0, octaves=3)
    n2 = noise3(P + 3.1, 14.0, octaves=2)
    salt = noise3(P + 9.7, 26.0, octaves=1)  # grizzle: dark-banded guard hairs with pale tips, salt and pepper
    up = np.clip(N[:, 2], -1, 1)
    c = mix(GREY_L, GREY, smooth(-0.4, 0.5, up))
    c = mix(c, BROWN, smooth(0.2, 0.9, up) * smooth(-1.0, -0.6, y) * smooth(0.7, 0.2, y) * 0.7)  # brownish neck + back
    c = mix(c, DARK, np.clip(salt - 0.25, 0, 1) * 0.45)
    c = mix(c, WHITE, np.clip(-salt - 0.35, 0, 1) * 0.35)
    c = mix(c, BUFF, smooth(-0.3, -0.8, up) * smooth(0.6, 0.35, z) * 0.5 * (y < 0.6))  # paler belly
    # legs darker toward the paws
    c = mix(c, DARK, smooth(0.42, 0.18, z) * (ax > 0.1) * 0.85)
    # tail rings, black tip
    tw = smooth(0.7, 0.8, y) * smooth(1.12, 0.98, z) * (ax < 0.2)
    tt = ring_t(P)
    ring = smooth(-0.25, 0.25, np.sin(tt * 2 * math.pi * 5.0 + 0.6 + 0.4 * n1)) + smooth(0.88, 0.94, tt)
    c = mix(c, mix(BUFF, BLACK, np.clip(ring, 0, 1)), tw)
    # face (realism-5 v2): a black patch round each eye that runs down and back onto the cheek, a dark stripe from
    # between the eyes down the top of the nose, white brows over the patches, a white muzzle and chin
    head = smooth(-0.98, -1.06, y)
    edge = 0.012 * n2
    mask = np.zeros(len(P))
    for ex in (0.1, -0.1):
        d = np.sqrt(((x - ex * 1.15) / 0.115) ** 2 + ((y + 1.215) / 0.135) ** 2 + ((z - 1.055 + 0.25 * (y + 1.215)) / 0.066) ** 2)
        mask = np.maximum(mask, smooth(1.0, 0.72, d + edge * 8))
    brow = head * smooth(1.1, 1.125, z + edge) * smooth(1.17, 1.14, z) * smooth(0.035, 0.06, ax) * smooth(0.19, 0.13, ax)         * smooth(-1.08, -1.16, y) * smooth(-1.32, -1.26, y)
    stripe = head * smooth(0.035, 0.018, ax + edge * 0.5) * smooth(-1.12, -1.18, y) * smooth(-1.46, -1.4, y) * smooth(1.0, 1.04, z)
    muzzle = head * smooth(-1.3, -1.36, y + edge) * smooth(0.02, 0.04, ax)
    chin = head * smooth(0.97, 0.93, z) * smooth(-1.16, -1.24, y)
    c = mix(c, WHITE, np.clip(brow + muzzle * 0.9 + chin * 0.85, 0, 1))
    c = mix(c, BLACK, np.clip(mask, 0, 1))
    c = mix(c, DARK, stripe * 0.9)
    nose = smooth(-1.47, -1.5, y) * smooth(0.06, 0.035, ax)
    c = mix(c, BLACK, nose)
    # ears: grey-brown with a white rim and a dark base
    ear = smooth(1.17, 1.21, z) * smooth(-0.97, -1.0, y) * (ax > 0.08)
    c = mix(c, mix(BROWN, WHITE, smooth(1.29, 1.31, z)), ear)
    c = mix(c, DARK, smooth(1.2, 1.17, z) * smooth(1.13, 1.16, z) * smooth(0.12, 0.15, ax) * head * 0.7)
    c = c * (1 + 0.07 * n2[:, None] + 0.05 * n1[:, None])
    # flood: wet, darker, spikier lower legs and belly
    wl = 0.3 + 0.05 * n1
    wet = smooth(wl, wl - 0.12, z)
    c = mix(c, c * 0.6 + MUD * 0.2, wet * 0.85)
    rough = 0.84 + 0.05 * n2 - 0.3 * wet
    rough = np.where(nose > 0.5, 0.3, rough)
    return np.clip(c, 0, 1), np.clip(rough, 0, 1), tt * tw, np.clip(ring, 0, 1) * tw


col, rough, _, ringm = coat(body)
paint(body, "Col", col)
paint(body, "Rough", np.repeat(rough[:, None], 3, 1))
jc, jr, _, _ = coat(jaw)
jc = mix(jc, srgb((60, 40, 40)), smooth(0.9, 0.93, verts_np(jaw)[:, 2]))
paint(jaw, "Col", jc)
paint(jaw, "Rough", np.repeat(jr[:, None], 3, 1))


def hair_dir(o, f):
    N = normals_np(o)
    f = f - N * (f * N).sum(1)[:, None]
    ln = np.linalg.norm(f, axis=1)
    f = np.where(ln[:, None] > 1e-4, f / np.maximum(ln, 1e-4)[:, None], np.array([0, 1.0, 0]))
    attr_vec(o, "HairDir", f)


def bare_mask(o):
    P = verts_np(o)
    y, z, ax = P[:, 1], P[:, 2], np.abs(P[:, 0])
    return np.clip(smooth(-1.46, -1.49, y) * smooth(0.06, 0.04, ax), 0, 1)


FUR = dict(scale=70.0, clump=12.0, root=0.62, tip=1.25, along=0.07)  # grizzled: strong dark roots, pale tips
hair_dir(body, flow)
attr_float(body, "Bare", bare_mask(body))
set_detail(body, "fur", alt="leather", alt_mask="Bare", **FUR)
hair_dir(jaw, np.tile(np.array([0, 1.0, -0.1]), (len(jaw.data.vertices), 1)))
attr_float(jaw, "Bare", bare_mask(jaw))
set_detail(jaw, "fur", alt="leather", alt_mask="Bare", **dict(FUR, scale=90.0))

his = [body, jaw]
for o, bn in hands:  # dark leathery skin: fingers and palms bare, a little fur on the backs of the hands
    P = verts_np(o)
    N = normals_np(o)
    n = noise3(P, 40.0)
    c = np.tile(SKIN, (len(P), 1)) * (1 + 0.12 * n[:, None])
    c = mix(c, DARK * 1.3, smooth(0.0, 0.6, N[:, 2]) * smooth(0.035, 0.06, P[:, 2]) * 0.6)
    paint(o, "Col", np.clip(c, 0, 1))
    paint(o, "Rough", np.repeat((0.45 + 0.08 * n)[:, None], 3, 1))
    set_detail(o, "leather", scale=320.0)
    his.append(o)
for o, bn in claws:
    h = hi_copy(o, 1)
    paint_flat(h, (60, 54, 48), 0.35)
    his.append(h)
for i, (c, sx) in enumerate(EYES):  # raccoon eyes: almost black, a dark brown iris, a wet catchlight
    h = hi_copy(eyes[i], 2)
    eye_paint(h, c, (0.45 * sx, -1.0, 0.1), iris=(60, 38, 24), ring=(34, 22, 16), sclera=(30, 22, 18), iris_cos=0.5,
              pupil_cos=0.8)
    his.append(h)
h = hi_copy(tongue, 2)
paint_flat(h, (190, 96, 104), 0.25)
set_detail(h, "flesh", scale=220.0)
his.append(h)
tick("paint")

# ================================================================== low poly: decimate, rig, join, UV
decimate(body_lo, LO_TRIS)
decimate(jaw_lo, 180)
for o, bn in hand_lo:
    decimate(o, 150)
arm = armature(NAME, BONES)
regions_P = verts_np(body_lo)
skin_auto(body_lo, arm, exclude=("Root", "Jaw"))
rig_list = [(jaw_lo, "Jaw"), (tongue, "Jaw"), (eyes[0], "Head"), (eyes[1], "Head")] + hand_lo + claws
for o, bn in rig_list:
    skin_rigid(o, arm, bn)
    select_only(o)
    bpy.ops.object.shade_smooth()


# fur card regions on the low poly: 1 cheek ruffs, 2 tail (pale rings), 3 tail (black rings), 4 rump + thighs, 5 chest
def regions(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    r = np.zeros(len(P))
    r[(y > -1.2) & (y < -1.0) & (z > 0.88) & (z < 1.03) & (ax > 0.17) & (np.abs(N[:, 0]) > 0.55)] = 1
    tl = (y > 0.85) & (z < 1.0) & (ax < 0.2)
    tt = ring_t(P)
    ring = smooth(-0.25, 0.25, np.sin(tt * 2 * math.pi * 5.0 + 0.6)) + smooth(0.88, 0.94, tt)
    r[tl & (ring < 0.4)] = 2
    r[tl & (ring > 0.6)] = 3
    r[(y > 0.3) & (y < 0.75) & (z > 0.45) & (z < 0.95) & (N[:, 1] > 0.3) & (ax > 0.1)] = 4
    r[(y > -0.95) & (y < -0.7) & (z > 0.5) & (z < 0.85) & (N[:, 1] < -0.4) & (ax < 0.18)] = 5
    return r


attr_float(body_lo, "Region", regions(body_lo))
lo = join([body_lo] + [o for o, _ in rig_list], NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.006)
scale_uv_islands(lo, lambda c: c.y < -1.2 and c.z > 0.95, 2.0)  # face + eyes get more texels
STRIP = 0.905
uvd = np.zeros(len(lo.data.loops) * 2)
lo.data.uv_layers.active.data.foreach_get("uv", uvd)
uvd = uvd.reshape(-1, 2)
uvd[:, 1] *= STRIP - 0.01
lo.data.uv_layers.active.data.foreach_set("uv", uvd.ravel())
tick("uv")

# ================================================================== bake
BAKE = 1024
base = os.path.join(OUT, NAME)
nimg = bake(lo, his, "NORMAL", BAKE, base + "_Normal_full.png", samples=4, extrusion=0.04, ray=0.08)
aoimg = bake(lo, his, "AO", BAKE, base + "_AO_full.png", samples=48, extrusion=0.04, ray=0.08)
cimg = bake(lo, his, "EMIT", BAKE, base + "_Col_full.png", attr="Col", samples=2, extrusion=0.04, ray=0.08,
            colorspace="sRGB")
rimg = bake(lo, his, "EMIT", BAKE, base + "_Rough_full.png", attr="Rough", samples=2, extrusion=0.04, ray=0.08)
ao = img_np(aoimg)[:, :, :1]
colr = img_np(cimg)[:, :, :3]
colr = colr * (0.55 + 0.45 * np.clip(ao, 0, 1))
rr = img_np(rimg)[:, :, :1]
nrm = img_np(nimg)[:, :, :3]
rr3 = np.repeat(rr, 3, 2)

# ---- alpha fur cards (the dog's trick, realism-4 tufts: pointed strand clumps, clear at every edge)
Hpx = colr.shape[0]
regv = np.zeros(len(lo.data.vertices))
lo.data.attributes["Region"].data.foreach_get("value", regv)
uvd = np.zeros(len(lo.data.loops) * 2)
lo.data.uv_layers.active.data.foreach_get("uv", uvd)
uvd = uvd.reshape(-1, 2)
lv = np.zeros(len(lo.data.loops), dtype=np.int64)
lo.data.loops.foreach_get("vertex_index", lv)
vuv = np.zeros((len(lo.data.vertices), 2))
vuv[lv] = uvd
Plo = verts_np(lo)
Nlo = normals_np(lo)
CARD = {1: ((0.0, 0.5, -0.6), 0.08, 6), 2: ((0, 0.6, -0.6), 0.11, 12), 3: ((0, 0.6, -0.6), 0.11, 10),
        4: ((0, 0.5, -1.0), 0.08, 8), 5: ((0, -0.1, -1.0), 0.07, 4)}
NCELL = len(CARD)
alpha = np.ones((Hpx, Hpx, 1))
y0 = int(Hpx * STRIP)
alpha[y0:] = 0.0
rng = np.random.default_rng(11)
cards = []
for ci, (code, (dv, L, count)) in enumerate(sorted(CARD.items())):
    idx = np.where(np.abs(regv - code) < 0.12)[0]
    if len(idx) == 0:
        print("rlib: no verts for fur region", code)
        continue
    px = np.clip((vuv[idx] * Hpx).astype(int), 0, Hpx - 1)
    base_c = np.clip(np.median(colr[px[:, 1], px[:, 0]], axis=0) * 1.08, 0, 1)
    base_r = float(np.median(rr[px[:, 1], px[:, 0], 0]))
    x0, x1 = int(Hpx * ci / NCELL) + 2, int(Hpx * (ci + 1) / NCELL) - 2
    cw, ch = x1 - x0, Hpx - y0 - 4
    S_, T_ = np.meshgrid((np.arange(cw) + 0.5) / cw, (np.arange(ch) + 0.5) / ch)
    a = np.zeros_like(S_)
    shade = np.zeros_like(S_)
    for k in range(24):
        xi = rng.uniform(0.2, 0.8)
        li = rng.uniform(0.5, 0.95)
        curl = rng.uniform(-0.12, 0.12)
        cx = xi + curl * T_ ** 2 + (0.5 - xi) * 0.55 * T_
        w = 0.03 * (1 - np.clip(T_ / li, 0, 1)) ** 0.6 + 0.004
        s_ = np.clip(1 - np.abs(S_ - cx) / w, 0, 1) * smooth(li, li - 0.18, T_)
        a = np.maximum(a, s_)
        # grizzled guard hairs: a dark band, then a pale tip
        band = 0.95 + 0.3 * smooth(li * 0.75, li * 0.9, T_) - 0.2 * smooth(li * 0.45, li * 0.6, T_) * smooth(li * 0.8, li * 0.65, T_)
        shade = np.maximum(shade, s_ * band * rng.uniform(0.94, 1.06))
    half = 0.36 * (1 - T_) ** 0.8 + 0.02
    env = smooth(half, half * 0.6, np.abs(S_ - 0.5)) * smooth(0.0, 0.2, T_)
    a = np.clip(a * 1.15, 0, 1) * env
    cell = base_c[None, None, :] * np.clip(shade, 0.8, 1.3)[:, :, None]
    colr[y0 + 2:y0 + 2 + ch, x0:x1] = np.where(a[:, :, None] > 0.02, cell, base_c[None, None, :])
    alpha[y0 + 2:y0 + 2 + ch, x0:x1, 0] = a
    nrm[y0:, x0:x1] = (0.5, 0.5, 1.0)
    rr3[y0:, x0:x1] = min(base_r + 0.05, 1.0)
    u0, u1 = (x0 + 1) / Hpx, (x1 - 1) / Hpx
    v0, v1 = (y0 + 3) / Hpx, (Hpx - 3) / Hpx
    rng.shuffle(idx)
    chosen = []
    for i in idx:
        if all(np.linalg.norm(Plo[i] - Plo[j]) > 0.05 for j in chosen):
            chosen.append(i)
        if len(chosen) >= count:
            break
    for i in chosen:
        n = Nlo[i]
        d = np.array(dv, dtype=np.float64)
        if code == 1:
            d = d + np.array([np.sign(Plo[i][0]) * 0.8, 0, 0])
        d = d - n * (d @ n)
        d = d / max(np.linalg.norm(d), 1e-4)
        t = d + n * 0.5
        t /= np.linalg.norm(t)
        bb = np.cross(n, d)
        bb /= max(np.linalg.norm(bb), 1e-4)
        Li = L * rng.uniform(0.8, 1.15)
        w = Li * 0.7
        root = Plo[i] - t * 0.01
        q = [root - bb * w / 2, root + bb * w / 2, root + bb * w / 2 + t * Li, root - bb * w / 2 + t * Li]
        cards.append((q, (u0, u1, v0, v1), i))
print("rlib: fur cards", len(cards))
fur = None
if cards:
    import bmesh as _bm
    bmf = _bm.new()
    uvl = bmf.loops.layers.uv.new("UVMap")
    for q, (u0, u1, v0, v1), i in cards:
        for flip in (False, True):
            vs = [bmf.verts.new(tuple(c)) for c in q]
            order = [0, 1, 2, 3] if not flip else [1, 0, 3, 2]
            f = bmf.faces.new([vs[o] for o in order])
            uvs = {0: (u0, v0), 1: (u1, v0), 2: (u1, v1), 3: (u0, v1)}
            for lp, o in zip(f.loops, order):
                lp[uvl].uv = uvs[o]
    mef = bpy.data.meshes.new("BanditFur")
    bmf.to_mesh(mef)
    bmf.free()
    fur = bpy.data.objects.new("BanditFur", mef)
    bpy.context.scene.collection.objects.link(fur)
    kd = kdtree.KDTree(len(Plo))
    for i, c in enumerate(Plo):
        kd.insert(c, i)
    kd.balance()
    vgs = {g.index: g.name for g in lo.vertex_groups}
    for nm in vgs.values():
        fur.vertex_groups.new(name=nm)
    for v in fur.data.vertices:
        _, jj, _ = kd.find(v.co)
        for gr in lo.data.vertices[jj].groups:
            fur.vertex_groups[vgs[gr.group]].add([v.index], gr.weight, "REPLACE")
    md = fur.modifiers.new("Armature", "ARMATURE")
    md.object = arm
    fur.parent = arm
    select_only(fur)
    bpy.ops.object.shade_flat()

col4 = np.concatenate([colr, alpha], 2)
save_np(col4, base + "_Color.png", TEX, "sRGB")
save_np(nrm, base + "_Normal.png", TEX, "Non-Color")
save_np(rr3, base + "_Rough.png", TEX, "Non-Color")
tick("maps")

fbx_material(lo, base, NAME)
lo_tris = tris_of(lo)
export_fbx([lo] + ([fur] if fur else []), arm, os.path.join(OUT, NAME + ".fbx"))
Pn = verts_np(lo)
man = dict(
    name=NAME, version="realism-5", script="art/blender/scripts/real/coon.py (+ rlib.py, rdetail.py)",
    size_studs=dict(length_nose_to_tail_tip=round(float(Pn[:, 1].max() - Pn[:, 1].min()), 2),
                    height=round(float(Pn[:, 2].max()), 2)),
    meshes=dict(Bandit=lo_tris, BanditFur=tris_of(fur) if fur else 0),
    tris_total=lo_tris + (tris_of(fur) if fur else 0),
    max_influences=max_influences(lo), unweighted_verts=bad,
    maps=dict(color=NAME + "_Color.png (alpha = fur cards)", normal=NAME + "_Normal.png", roughness=NAME + "_Rough.png", size=TEX),
    bones=[dict(name=n, parent=p, head=fbxspace(h)) for n, p, h, t in BONES],
    times_s=TIMES,
)
with open(os.path.join(REPO, "art", "blender", "BanditReal.json"), "w") as f:
    json.dump(man, f, indent=1)
print("MANIFEST", json.dumps({k: man[k] for k in ("meshes", "tris_total", "max_influences", "unweighted_verts", "size_studs")}))

for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
if fur:
    fur.data.materials.append(lo.data.materials[0])
    nt = lo.data.materials[0].node_tree
    tx = [n for n in nt.nodes if n.type == "TEX_IMAGE" and n.image and n.image.name.endswith("_Color.png")]
    bs = nt.nodes.get("Principled BSDF")
    if tx and bs:
        nt.links.new(tx[0].outputs["Alpha"], bs.inputs["Alpha"])
preview(os.path.join(OUT, "coon_lo_34.png"), (0, -0.3, 0.75), 4.2)
preview(os.path.join(OUT, "coon_lo_head.png"), (0, -1.25, 1.0), 1.4, direction=(-0.5, -1, 0.2))
preview(os.path.join(OUT, "coon_lo_side.png"), (0, 0.1, 0.75), 4.6, direction=(1, 0.1, 0.1))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "BanditReal.blend"), compress=True)
tick("done")
