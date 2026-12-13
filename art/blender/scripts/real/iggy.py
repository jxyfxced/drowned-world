# Iggy Rex, the day 100 boss (story.md "Day 100 boss: Iggy Rex, the lizard-man crab"). Remake 2026-12-13
# (a/remake-iggy, the boss: "I don't want them to look as stiff ... mouths and jaws ... head animations ... things on
# their body connected to their body ... the inside of their mouths visible, but mostly black").
#   blender -b --factory-startup --python art/blender/scripts/real/iggy.py -- <out_dir> <repo_root> [preview]
# Rex Marlow, the Deepwell pipe foreman, after a year in Hollow water with iguanas and crabs: a giant bright green
# iguana that stands up like a man. Human shoulders and a human left arm and hand (lizard skin, dark claws), one huge
# red crab claw for a right hand (a moving finger on top), thick bent lizard legs with long toes, a long ringed tail
# curled on the ground behind, orange crab shell plates down his back instead of spikes, a big orange throat flap
# (dewlap, its own bone), goofy yellow eyes with lids that blink, the round pale cheek scale, his dented orange hard
# hat and a bushy moustache still on, the torn orange Deepwell vest with reflective stripes painted on his chest.
# A real mouth: the lower jaw on its own bone with small blunt ivory teeth top and bottom, the palate and the floor of
# the mouth near-black and matte, a near-black mouth bag (top half on Head, bottom half on Jaw) that stretches into dark
# cheeks and throat when the jaw drops, and a dark plum tongue on 3 bones. Kid-safe: chunky, funny, no gore.
# Box (the old Studio AI Body/Head/Claw/Tail box, 36 x 50 x 33 studs): 1 unit = 10 studs, feet at z = 0, head ~5.0.
# Front = -Y (Roblox -Z), left = +X (Roblox -X); the crab claw is his right hand (-X).
# Bones: Root > Hips > Spine > Chest > Neck > Head > Jaw > Tongue1..3; Head > Lid_L/R, Dewlap;
# Chest > Arm_L_Upper > _Lower > _Hand; Chest > Arm_R_Upper > Arm_R_Lower > Claw_R_Hand > Claw_R_Pincer;
# Hips > Leg_L/R_Upper > _Lower > _Foot; Hips > Tail1..5. Every bone but Root has skin.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
import rdetail
importlib.reload(rdetail)
from rdetail import set_detail, attr_float
import numpy as np
import bmesh
from mathutils import Vector, Matrix, noise as mnoise

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "IggyRex"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 1024
V = Vector
rng = np.random.default_rng(100)

GREEN = srgb((96, 170, 64))
DKGREEN = srgb((52, 108, 40))
BELLY = srgb((196, 206, 110))
HEADC = srgb((112, 178, 132))
SHIELD = srgb((222, 226, 190))
BAND = srgb((44, 74, 34))
DEW = srgb((236, 128, 40))
VEST = srgb((240, 112, 28))
STRIPE = srgb((226, 230, 196))
CLAWBLK = srgb((34, 28, 24))
RED = srgb((188, 50, 32))
MAROON = srgb((118, 28, 22))
CREAM = srgb((238, 214, 176))
SHELLOR = srgb((226, 120, 44))
HAT = srgb((246, 132, 20))
MOUTH = srgb((13, 8, 9))
GUM = srgb((48, 20, 22))
TONGUE = srgb((70, 28, 34))
IVORY = srgb((236, 226, 202))
STACHE = srgb((86, 56, 34))

MOUTH_Z = 3.42  # the mouth line (head underside / jaw top)
HINGE = V((0, -0.56, 3.43))
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 0.3)),
    ("Hips", "Root", (0, 0.05, 1.25), (0, -0.08, 1.85)),
    ("Spine", "Hips", (0, -0.08, 1.85), (0, -0.2, 2.45)),
    ("Chest", "Spine", (0, -0.2, 2.45), (0, -0.36, 2.95)),
    ("Neck", "Chest", (0, -0.36, 2.95), (0, -0.6, 3.45)),
    ("Head", "Neck", (0, -0.6, 3.5), (0, -1.45, 3.6)),
    ("Jaw", "Head", tuple(HINGE), (0, -1.42, 3.33)),
    ("Tongue1", "Jaw", (0, -0.66, 3.38), (0, -0.86, 3.385)),
    ("Tongue2", "Tongue1", (0, -0.86, 3.385), (0, -1.06, 3.39)),
    ("Tongue3", "Tongue2", (0, -1.06, 3.39), (0, -1.26, 3.395)),
    ("Dewlap", "Head", (0, -0.78, 3.28), (0, -0.9, 2.62)),
]
EYE_R = 0.12
EYES = {"L": V((0.3, -0.97, 3.8)), "R": V((-0.3, -0.97, 3.8))}
for s, c in EYES.items():
    BONES.append(("Lid_" + s, "Head", tuple(c), tuple(c + V((0, -0.1, 0)))))
SHL = {"L": V((0.52, -0.3, 2.78)), "R": V((-0.52, -0.3, 2.78))}
ELB = {"L": V((0.8, -0.38, 2.18)), "R": V((-0.84, -0.42, 2.22))}
WRI = {"L": V((0.84, -0.76, 1.82)), "R": V((-0.98, -0.82, 2.08))}
BONES += [
    ("Arm_L_Upper", "Chest", tuple(SHL["L"]), tuple(ELB["L"])),
    ("Arm_L_Lower", "Arm_L_Upper", tuple(ELB["L"]), tuple(WRI["L"])),
    ("Arm_L_Hand", "Arm_L_Lower", tuple(WRI["L"]), (0.85, -0.98, 1.7)),
    ("Arm_R_Upper", "Chest", tuple(SHL["R"]), tuple(ELB["R"])),
    ("Arm_R_Lower", "Arm_R_Upper", tuple(ELB["R"]), tuple(WRI["R"])),
]
HIP = {"L": V((0.33, 0.08, 1.2)), "R": V((-0.33, 0.08, 1.2))}
KNEE = {s: V((0.5 * x, -0.32, 0.74)) for s, x in (("L", 1), ("R", -1))}
ANK = {s: V((0.5 * x, 0.08, 0.2)) for s, x in (("L", 1), ("R", -1))}
TOE = {s: V((0.58 * x, -0.3, 0.05)) for s, x in (("L", 1), ("R", -1))}
for s in ("L", "R"):
    BONES += [("Leg_%s_Upper" % s, "Hips", tuple(HIP[s]), tuple(KNEE[s])),
              ("Leg_%s_Lower" % s, "Leg_%s_Upper" % s, tuple(KNEE[s]), tuple(ANK[s])),
              ("Leg_%s_Foot" % s, "Leg_%s_Lower" % s, tuple(ANK[s]), tuple(TOE[s]))]
TAIL = [(0, 0.3, 1.18), (0, 0.78, 0.86), (0.08, 1.22, 0.46), (0.32, 1.58, 0.18), (0.74, 1.78, 0.08), (1.22, 1.8, 0.06)]
for i in range(5):
    BONES.append(("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, TAIL[i], TAIL[i + 1]))

items = []  # (low object, spec, hi object); spec = ("rigid", bone) | ("chain", pts, names, centres) | ("auto",) | ("split",)


def add(lo, spec, hi):
    items.append((lo, spec, hi))


def poly_t(P, pts):
    pts = np.array([tuple(p) for p in pts], dtype=np.float64)
    seg = pts[1:] - pts[:-1]
    L = np.linalg.norm(seg, axis=1)
    cum = np.concatenate([[0], np.cumsum(L)])
    best_d = np.full(len(P), 1e9)
    best_t = np.zeros(len(P))
    for i in range(len(seg)):
        s = np.clip(((P - pts[i]) @ seg[i]) / max(L[i] ** 2, 1e-9), 0, 1)
        d = np.linalg.norm(P - (pts[i] + s[:, None] * seg[i]), axis=1)
        sel = d < best_d
        best_d[sel] = d[sel]
        best_t[sel] = (cum[i] + s[sel] * L[i]) / cum[-1]
    return best_t


def t_of(pts, q):
    return float(poly_t(np.array([tuple(q)]), pts)[0])


def oriented_ell(name, c, radii, normal, seg=(12, 8)):
    """an ellipsoid (a shell plate) whose short axis lies along normal"""
    o = uv_sphere(name, (0, 0, 0), 1.0, seg, scale=radii)
    q = V((0, 0, 1)).rotation_difference(V(normal).normalized())
    o.data.transform(Matrix.Translation(V(c)) @ q.to_matrix().to_4x4())
    return o


# ------------------------------------------------------------------ body skin (one metaball family)
b = Meta("IgBody", res=0.02)
b.ell((0, 0.05, 1.3), (0.42, 0.36, 0.34))            # pelvis
b.ell((0, -0.1, 1.82), (0.48, 0.42, 0.48))           # belly
b.ell((0, -0.26, 2.42), (0.56, 0.4, 0.42))           # chest, a man's broad chest
b.ell((0, -0.3, 2.72), (0.62, 0.3, 0.2))             # shoulder line
for s in ("L", "R"):
    b.ball(tuple(SHL[s]), 0.21)                      # deltoid
b.caps((0, -0.32, 2.82), (0, -0.62, 3.34), 0.25)     # thick neck
b.ell((0, -0.86, 3.05), (0.05, 0.26, 0.34), stiff=1.4)  # the throat flap (dewlap) hangs under the chin
b.ell((0, -0.8, 3.68), (0.33, 0.44, 0.27))           # skull
b.ell((0, -1.24, 3.6), (0.23, 0.32, 0.17))           # long snout
b.ell((0, -1.46, 3.57), (0.15, 0.12, 0.12))          # nose end
for s, x in (("L", 1), ("R", -1)):
    b.ell((0.3 * x, -0.62, 3.52), (0.06, 0.12, 0.12))   # cheek shield (subtympanic scale)
    b.ell((0.2 * x, -0.93, 3.9), (0.09, 0.13, 0.04))  # brow ridge over the goofy eyes
    b.ell((0.11 * x, -1.47, 3.66), (0.03, 0.03, 0.025))  # nostril bump
# left arm (human, scaly) and the right arm (human to the wrist, the claw goes on there)
for s in ("L", "R"):
    b.limb([SHL[s], ELB[s], WRI[s]], [0.17, 0.13, 0.11], step=0.05)
    b.ball(tuple(ELB[s]), 0.135)
b.ell((0.85, -0.9, 1.74), (0.09, 0.13, 0.06), rot=(-30, 0, 0))  # left hand palm
b.ball(tuple(WRI["R"]), 0.13)
# legs: thick lizard thighs, bent knees, long feet
for s, x in (("L", 1), ("R", -1)):
    b.limb([HIP[s], KNEE[s], ANK[s]], [0.26, 0.17, 0.12], step=0.05)
    b.ball(tuple(KNEE[s]), 0.18)
    b.ell((0.55 * x, -0.12, 0.07), (0.13, 0.24, 0.07))  # foot
b.limb(TAIL, [0.3, 0.24, 0.17, 0.11, 0.065, 0.02], step=0.05)
body = b.to_mesh("IgBodyMB")
j = Meta("IgJaw", res=0.012)
j.ell((0, -1.0, 3.34), (0.27, 0.44, 0.1))
j.ell((0, -1.38, 3.36), (0.15, 0.13, 0.08))
j.ell((0, -0.7, 3.3), (0.25, 0.2, 0.1))
jaw = j.to_mesh("IgJawMB")
tick("metaballs")

# fingers (left hand), toes, eyes, lids, hat, moustache, teeth, shell plates, tongue, mouth bag
digits = []  # (obj, bone)
for k in range(4):
    a = (k - 1.5) * 0.28
    base = V((0.85 + 0.06 * math.sin(a), -0.98, 1.7))
    d = V((math.sin(a) * 0.5, -0.6, -0.62)).normalized()
    ln = (0.16, 0.2, 0.19, 0.15)[k]
    digits.append((tube("Finger", [base - d * 0.04, base + d * ln * 0.5, base + d * ln], [0.04, 0.032, 0.02], sides=6),
                   "Arm_L_Hand", base + d * ln))
thumb_b = V((0.78, -0.84, 1.74))
td = V((-0.4, -0.7, -0.3)).normalized()
digits.append((tube("Finger", [thumb_b, thumb_b + td * 0.08, thumb_b + td * 0.15], [0.045, 0.034, 0.02], sides=6),
               "Arm_L_Hand", thumb_b + td * 0.15))
for s, x in (("L", 1), ("R", -1)):
    fb = V((0.55 * x, -0.3, 0.05))
    for k in range(5):
        a = (k - 2) * 0.32 + 0.12 * x
        ln = (0.14, 0.2, 0.24, 0.21, 0.15)[k]
        d = V((math.sin(a), -math.cos(a), -0.08)).normalized()
        digits.append((tube("Toe", [fb - d * 0.04, fb + d * ln * 0.5, fb + d * ln], [0.045, 0.034, 0.016], sides=6),
                       "Leg_%s_Foot" % s, fb + d * ln))
claws_dark = []
for o, bn, tipp in digits:
    dd = (tipp - V(o.data.vertices[0].co)).normalized()
    claws_dark.append((tube("Nail", [tipp - dd * 0.03, tipp + dd * 0.03, tipp + dd * 0.06], [0.022, 0.014, 0.004], sides=5), bn))

eyes = {s: uv_sphere("Eye" + s, c, EYE_R, (16, 10)) for s, c in EYES.items()}
lids = {s: lid_cap("Lid" + s, c, EYE_R * 1.14, 0.5, (16, 10)) for s, c in EYES.items()}
lowlids = {}
for s, c in EYES.items():  # the lower lid ring, part of the head skin (no bone)
    o = uv_sphere("LowLid" + s, c, EYE_R * 1.12, (16, 10))
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if (v.co - c).z > -EYE_R * 0.45], context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    lowlids[s] = o

# hard hat: dome + brim + ridge, dented on the left
HATC = V((0, -0.74, 3.96))
hat = uv_sphere("Hat", HATC, 1.0, (24, 14), scale=(0.37, 0.42, 0.3))
bm = bmesh.new()
bm.from_mesh(hat.data)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < HATC.z - 0.02], context="VERTS")
bm.to_mesh(hat.data)
bm.free()
for v in hat.data.vertices:  # the dent
    d = (v.co - V((0.22, -0.7, 4.1))).length
    if d < 0.14:
        v.co.z -= 0.05 * (1 - d / 0.14) ** 2
brim = uv_sphere("HatBrim", HATC + V((0, -0.06, 0.0)), 1.0, (28, 6), scale=(0.47, 0.56, 0.035))
ridge = tube("HatRidge", [HATC + V((0, 0.4, 0.06)), HATC + V((0, 0.1, 0.3)), HATC + V((0, -0.28, 0.24)),
                          HATC + V((0, -0.42, 0.04))], [0.035, 0.04, 0.04, 0.03], sides=6)
stache = []
for x in (1, -1):
    pts = [V((0.0, -1.56, 3.53)), V((0.09 * x, -1.53, 3.5)), V((0.18 * x, -1.46, 3.44)), V((0.24 * x, -1.38, 3.36))]
    stache.append(tube("Stache", pts, [0.06, 0.075, 0.06, 0.02], sides=8))

BP = verts_np(body)


def rim_x(y, z0, z1, src):
    sel = src[(np.abs(src[:, 1] - y) < 0.025) & (src[:, 2] > z0) & (src[:, 2] < z1)]
    return float(np.abs(sel[:, 0]).max()) if len(sel) else 0.0


teeth_up, teeth_lo = [], []
JP = verts_np(jaw)
for k in range(7):
    y = -1.5 + k * 0.1
    for x in (1, -1):
        xu = rim_x(y, MOUTH_Z - 0.02, MOUTH_Z + 0.06, BP) - 0.065
        if xu > 0.03:
            p = V((xu * x, y, MOUTH_Z + 0.025))
            teeth_up.append(tube("ToothU", [p + V((0, 0, 0.03)), p - V((0, 0, 0.0)), p - V((0, 0, 0.02))], [0.022, 0.017, 0.006], sides=5))
        xl = rim_x(y, 3.36, 3.46, JP) - 0.07
        if xl > 0.03 and k < 6:
            p = V((xl * x, y + 0.05, MOUTH_Z - 0.02))
            teeth_lo.append(tube("ToothL", [p - V((0, 0, 0.02)), p + V((0, 0, 0.012)), p + V((0, 0, 0.032))], [0.02, 0.015, 0.005], sides=5))

TONGUE_PTS = [V((0, -0.62, 3.37)), V((0, -0.86, 3.385)), V((0, -1.06, 3.39)), V((0, -1.28, 3.395))]
tongue = tube("Tongue", TONGUE_PTS, [0.085, 0.08, 0.065, 0.04], sides=8)
for v in tongue.data.vertices:  # flatten it
    v.co.z = 3.38 + (v.co.z - 3.38) * 0.45
BAG_C = V((0, -0.92, MOUTH_Z))
bag = uv_sphere("MouthBag", BAG_C, 1.0, (18, 12), scale=(0.17, 0.36, 0.13))

# orange crab shell plates down the back (overlapping, sunk into the skin)
plates = []
back_line = [V((0, -0.42, 3.22)), V((0, -0.2, 2.95)), V((0, 0.0, 2.55)), V((0, 0.12, 2.1)), V((0, 0.2, 1.6)),
             V((0, 0.36, 1.25)), V((0, 0.66, 1.02))]
for k in range(len(back_line)):
    q = back_line[k]
    near = BP[(np.abs(BP[:, 2] - q.z) < 0.04) & (np.abs(BP[:, 0]) < 0.05)]
    yb = float(near[:, 1].max()) if len(near) else q.y
    nrm = V((0, 1.0, 0.35 + 0.3 * (k > 4))).normalized()
    w = 0.32 - 0.02 * abs(k - 3)
    c = V((0, yb - 0.035, q.z))
    plates.append((oriented_ell("Plate", c, (w, 0.22, 0.07), nrm), c))
    for x in (1, -1):
        if 1 <= k <= 4:
            cs = V((0.26 * x, yb - 0.1, q.z - 0.02))
            near2 = BP[(np.abs(BP[:, 2] - cs.z) < 0.04) & (np.abs(BP[:, 0] - cs.x) < 0.05)]
            if len(near2):
                cs.y = float(near2[:, 1].max()) - 0.04
            plates.append((oriented_ell("Plate", cs, (0.16, 0.13, 0.05), V((0.6 * x, 1, 0.3))), cs))
for k, t in enumerate((0.25, 0.42, 0.58)):  # little plates down the tail
    i = int(t * (len(TAIL) - 1))
    p = V(TAIL[i]).lerp(V(TAIL[i + 1]), t * (len(TAIL) - 1) - i)
    r = 0.3 - 0.4 * t * 0.5
    plates.append((oriented_ell("Plate", p + V((0, 0, r * 0.62)), (0.14 - 0.03 * k, 0.12, 0.04), V((0, 0.3, 1))),
                   p + V((0, 0, r * 0.62))))

# ------------------------------------------------------------------ the crab claw (his right hand)
CS = WRI["R"]
CE = CS + V((-0.05, -0.26, 0.0))      # carpus end
CP = CS + V((-0.03, -0.92, 0.08))     # palm front
CT = CS + V((0.15, -1.5, 0.03))       # finger tips
c = Meta("Claw", res=0.012)
c.limb([CS + V((0, 0.08, 0)), CE], [0.13, 0.19], step=0.02)
c.ball(tuple(CE), 0.21)
c.ell(tuple((CE + CP) / 2), (0.28, 0.38, 0.26))        # the big palm (propodus)
low = [CP + V((0, 0, -0.09)), (CP + CT) / 2 + V((0, 0, -0.08)), CT + V((0, 0, -0.05))]
c.limb(low, [0.13, 0.09, 0.025], step=0.015)          # fixed finger, below
for jj in range(5):
    q = CE.lerp(CP, 0.15 + 0.17 * jj)
    for o_ in (-1, 1):
        c.ball(tuple(q + V((0.11 * o_, 0, 0.23))), 0.05)   # knobby rows along the top
claw = c.to_mesh("ClawMB")
PHINGE = CP + V((0, 0.02, 0.1))
up = [PHINGE, (PHINGE + CT) / 2 + V((0, 0, 0.09)), CT + V((0, -0.02, 0.04))]
d_ = Meta("Dactyl", res=0.011)
d_.limb(up, [0.12, 0.085, 0.025], step=0.014)
dac = d_.to_mesh("DactylMB")
ct_fix, ct_dac = [], []
for jj in range(5):
    t = 0.15 + 0.15 * jj
    r = 0.03 * (1 - 0.4 * t)
    a = V(low[0]).lerp(V(low[2]), t) + V((0, 0, 0.05))
    ct_fix.append(tube("CTooth", [a - V((0, 0, 0.02)), a + V((0, 0, 0.015)), a + V((0, 0, 0.04))], [r, r * 0.7, r * 0.25], sides=6))
    b2 = V(up[0]).lerp(V(up[2]), t + 0.04) - V((0, 0, 0.05))
    ct_dac.append(tube("CTooth", [b2 + V((0, 0, 0.02)), b2 - V((0, 0, 0.015)), b2 - V((0, 0, 0.04))], [r, r * 0.7, r * 0.25], sides=6))
BONES.append(("Claw_R_Hand", "Arm_R_Lower", tuple(CS), tuple(CP)))
BONES.append(("Claw_R_Pincer", "Claw_R_Hand", tuple(PHINGE), tuple(up[2])))
CLAW_PTS = [ELB["R"], CS, CE, CP, CT]
tick("parts")

if MODE == "preview":
    for o in [body, jaw, claw, dac]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "iggy_shape_34.png"), (0.1, 0.1, 2.4), 9.5)
    preview(os.path.join(OUT, "iggy_shape_head.png"), (0, -1.0, 3.55), 2.6, direction=(-0.55, -1, 0.25))
    preview(os.path.join(OUT, "iggy_shape_side.png"), (0, 0.2, 2.4), 9.5, direction=(-1, 0, 0.15))
    sys.exit(0)

# ================================================================== high / low and paint
body_lo = duplicate(body, "BodyLo")
remesh(body, 0.011)
remesh(body_lo, 0.034, smooth_iters=1, smooth_factor=0.4)
P = verts_np(body)
x, y, z = P[:, 0], P[:, 1], P[:, 2]
# skin folds that catch the light: neck rings, creases at the elbows, knees and armpits
neck = smooth(2.85, 2.95, z) * smooth(3.35, 3.25, z) * smooth(0.3, 0.2, np.abs(x)) * (y > -0.75)
folds = neck * np.sin(z * 70.0) ** 2
for jx, jy, jz in ((0.8, -0.38, 2.18), (0.5, -0.32, 0.74), (0.45, -0.2, 2.55), (0.33, 0.0, 1.05)):
    for sx in (1, -1):
        dd = np.sqrt((x - jx * sx) ** 2 + (y - jy) ** 2 + (z - jz) ** 2)
        folds += smooth(0.2, 0.06, dd) * np.sin(dd * 80.0) ** 2 * 0.8
displace(body, -0.008 * np.clip(folds, 0, 1))
tick("hi body")


def in_vest(P, N):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n = noise3(P, 6.0)
    bottom = 1.62 + 0.07 * n + 0.05 * np.sin(x * 23)  # torn hem
    v = smooth(bottom - 0.01, bottom + 0.02, z) * smooth(2.98, 2.9, z)
    v *= smooth(0.66, 0.58, np.abs(x))  # not the arms
    v *= 1 - smooth(2.45, 2.6, z) * smooth(0.42, 0.5, np.abs(x))  # arm holes
    v *= 1 - smooth(0.16, 0.1, np.abs(x + 0.02 * n)) * smooth(-0.3, -0.42, y)  # open down the front
    v *= 1 - smooth(-0.5, -0.62, y) * smooth(2.8, 2.9, z)  # not up the neck
    return np.clip(v, 0, 1)


def skin_paint(o, vest=True):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n1 = noise3(P, 3.0, octaves=3)
    n2 = noise3(P + 3.1, 14.0, octaves=1)
    front = -N[:, 1]
    up = N[:, 2]
    c = mix(np.tile(GREEN, (len(P), 1)), DKGREEN, smooth(0.2, 0.8, -front + 0.4 * up) * np.clip(0.55 + 0.5 * n1, 0, 1))
    belly = smooth(0.2, 0.75, front) * smooth(0.4, 0.2, np.abs(x)) * smooth(3.0, 2.8, z) * smooth(0.9, 1.1, z)
    c = mix(c, BELLY, belly)
    head = smooth(3.15, 3.35, z) * (y < -0.45)
    c = mix(c, HEADC, head * 0.65)
    c = mix(c, BELLY, head * smooth(-0.2, -0.7, up) * 0.6)  # pale under the snout
    sh = smooth(0.13, 0.08, np.sqrt((np.abs(x) - 0.33) ** 2 + (y + 0.62) ** 2 + (z - 3.52) ** 2))
    c = mix(c, SHIELD, sh)
    # tail rings, bolder toward the tip; faded bars on the flanks
    tl = (y > 0.35) & (z < 1.3)
    ring = smooth(0.3, 0.7, np.sin(np.hypot(y - 0.3, x) * 10.0)) * tl
    c = mix(c, BAND, ring * 0.8)
    bars = (np.sin(z * 9.0 + 0.4) > 0.6) * smooth(0.25, 0.4, np.abs(x)) * smooth(1.0, 1.2, z) * smooth(2.6, 2.4, z)
    c = mix(c, DKGREEN, bars * 0.4)
    dew = smooth(0.09, 0.05, np.abs(x)) * smooth(-0.7, -0.78, y) * smooth(3.25, 3.15, z) * smooth(2.6, 2.75, z)
    c = mix(c, DEW, dew)
    c = c * (1 + 0.08 * n2[:, None] + 0.05 * n1[:, None])
    wet = smooth(0.25, 0.02, z)
    c = mix(c, c * 0.72, wet)
    rough = 0.5 + 0.08 * n2 - 0.22 * wet
    vm = np.zeros(len(P))
    if vest:
        vm = in_vest(P, N)
        vc = np.tile(VEST, (len(P), 1)) * (1 + 0.07 * noise3(P, 30.0)[:, None])
        st = (smooth(0.03, 0.0, np.abs(z - 2.05)) + smooth(0.03, 0.0, np.abs(z - 2.32))) * smooth(-0.1, -0.3, y + 0.0 * x)
        st = np.maximum(st, smooth(0.03, 0.0, np.abs(np.abs(x) - 0.27)) * smooth(2.45, 2.55, z) * (y < -0.1))
        vc = mix(vc, STRIPE, np.clip(st, 0, 1))
        dirt = smooth(0.2, 0.7, noise3(P, 8.0))
        vc = mix(vc, vc * 0.55, dirt * 0.4)
        c = mix(c, vc, vm)
        rough = rough * (1 - vm) + (0.75 - 0.4 * np.clip(st, 0, 1)) * vm
    return np.clip(c, 0, 1), np.clip(rough, 0, 1), vm


def mouth_mask(o, top):
    P = verts_np(o)
    N = normals_np(o)
    y, z = P[:, 1], P[:, 2]
    region = smooth(-0.5, -0.62, y) * smooth(3.25, 3.3, z) * smooth(3.56, 3.5, z)
    face = smooth(-0.35, -0.75, N[:, 2]) if top else smooth(0.35, 0.75, N[:, 2])
    return region * face


col, rough, vm = skin_paint(body)
mo = mouth_mask(body, True)
col = mix(col, MOUTH * (1 + 0.5 * np.clip(noise3(verts_np(body), 30.0), 0, 1))[:, None], mo)
rough = np.where(mo > 0.5, 0.92, rough)
paint(body, "Col", col)
paint(body, "Rough", np.repeat(rough[:, None], 3, 1))
Nb = normals_np(body)
Pb = verts_np(body)
big = np.clip(smooth(0.3, 0.8, Nb[:, 2]) * 0.6 + smooth(3.2, 3.4, Pb[:, 2]) + smooth(0.6, 0.9, -Nb[:, 1]) * 0.2, 0, 1)
attr_float(body, "ScaleMix", np.clip(1 - big, 0, 1))
attr_float(body, "Inside", np.clip(vm, 0, 1))
set_detail(body, "scales", alt="cloth", alt_mask="Inside", alt_p=dict(), big=26.0, fine=70.0, crease_dark=0.5,
           sheen=0.2, grime=(0.03, 0.04, 0.02), bump=1.0, dist=0.012)
decimate(body_lo, 8600)
add(body_lo, ("auto",), body)

jaw_lo = duplicate(jaw, "JawLo")
remesh(jaw, 0.009)
remesh(jaw_lo, 0.026, smooth_iters=1, smooth_factor=0.3)
jc, jr, _ = skin_paint(jaw, vest=False)
jm = mouth_mask(jaw, False)
jc = mix(jc, MOUTH, jm)
jc = mix(jc, GUM, smooth(0.25, 0.6, verts_np(jaw)[:, 2] - 3.0) * 0 + 0)  # (kept simple)
paint(jaw, "Col", jc)
paint(jaw, "Rough", np.repeat(np.where(jm > 0.5, 0.92, jr)[:, None], 3, 1))
attr_float(jaw, "ScaleMix", np.full(len(jaw.data.vertices), 0.2))
set_detail(jaw, "scales", big=40.0, fine=100.0, crease_dark=0.4, sheen=0.15, bump=0.8, dist=0.006)
decimate(jaw_lo, 700)
add(jaw_lo, ("rigid", "Jaw"), jaw)


def hard(h, rgb, r=0.3, det=None):
    paint_flat(h, rgb, r, var=0.08)
    if det:
        set_detail(h, det[0], **det[1])


for s in ("L", "R"):
    h = hi_copy(eyes[s], 2)
    eye_paint(h, tuple(EYES[s]), (0.75 * (1 if s == "L" else -1), -0.65, 0.1), iris=(250, 210, 40), ring=(196, 128, 20),
              sclera=(236, 220, 150), iris_cos=0.42, pupil_cos=0.86)
    add(eyes[s], ("rigid", "Head"), h)
    h = hi_copy(lids[s], 2)
    lc, lr, _ = skin_paint(h, vest=False)
    paint(h, "Col", lc)
    paint(h, "Rough", np.repeat(lr[:, None], 3, 1))
    attr_float(h, "ScaleMix", np.full(len(h.data.vertices), 1.0))
    set_detail(h, "scales", big=60.0, fine=140.0, crease_dark=0.6, sheen=0.12, bump=0.7, dist=0.004)
    add(lids[s], ("rigid", "Lid_" + s), h)
    h = hi_copy(lowlids[s], 1)
    lc, lr, _ = skin_paint(h, vest=False)
    paint(h, "Col", lc)
    paint(h, "Rough", np.repeat(lr[:, None], 3, 1))
    add(lowlids[s], ("rigid", "Head"), h)

for o in (hat, brim, ridge):
    h = hi_copy(o, 1)
    P = verts_np(h)
    n = noise3(P, 10.0, octaves=2)
    cc = np.tile(HAT, (len(P), 1)) * (1 + 0.06 * n[:, None])
    scuff = smooth(0.35, 0.8, noise3(P, 18.0))
    cc = mix(cc, srgb((150, 110, 70)), scuff * 0.35)
    if o is hat:  # a white sticker on the front with a dark "R"
        st = smooth(0.09, 0.07, np.hypot(P[:, 0], P[:, 2] - 4.04)) * (P[:, 1] < -0.9)
        cc = mix(cc, srgb((240, 236, 226)), st)
        cc = mix(cc, srgb((30, 30, 34)), st * smooth(0.02, 0.0, np.abs(np.abs(P[:, 0]) - 0.03)) * smooth(0.06, 0.05, np.abs(P[:, 2] - 4.04)))
    paint(h, "Col", np.clip(cc, 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.38))
    add(o, ("rigid", "Head"), h)
for o in stache:
    h = hi_copy(o, 1)
    P = verts_np(h)
    paint(h, "Col", np.clip(np.tile(STACHE, (len(P), 1)) * (1 + 0.25 * noise3(P * np.array([1, 1, 4.0]), 40.0)[:, None]), 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.85))
    set_detail(h, "fur") if False else None
    add(o, ("rigid", "Head"), h)
for o in teeth_up:
    h = hi_copy(o, 1)
    hard(h, (236, 226, 202), 0.3)
    add(o, ("rigid", "Head"), h)
for o in teeth_lo:
    h = hi_copy(o, 1)
    hard(h, (236, 226, 202), 0.3)
    add(o, ("rigid", "Jaw"), h)
h = hi_copy(tongue, 1)
P = verts_np(h)
tc = np.tile(TONGUE, (len(P), 1)) * (1 + 0.2 * noise3(P, 40.0)[:, None])
tc = mix(tc, tc * 0.6, smooth(0.0, -0.6, normals_np(h)[:, 2]))
paint(h, "Col", np.clip(tc, 0, 1))
paint(h, "Rough", np.full((len(P), 3), 0.55))
set_detail(h, "flesh")
add(tongue, ("chain", TONGUE_PTS, ["Jaw", "Tongue1", "Tongue2", "Tongue3"], [0.0, 0.15, 0.5, 1.0]), h)
h = hi_copy(bag, 1)
P = verts_np(h)
paint(h, "Col", np.clip(np.tile(MOUTH, (len(P), 1)) * (1 + 0.3 * noise3(P, 30.0)[:, None]), 0, 1))
paint(h, "Rough", np.full((len(P), 3), 0.95))
add(bag, ("split",), h)

for o, cc in plates:
    h = hi_copy(o, 1)
    P = verts_np(h)
    N = normals_np(h)
    n = noise3(P, 9.0, octaves=2)
    col_ = mix(np.tile(SHELLOR, (len(P), 1)), RED, smooth(-0.2, 0.6, n) * 0.6)
    col_ = mix(col_, CREAM, smooth(0.035, 0.0, np.linalg.norm(P - np.array(tuple(cc)), axis=1) - 0.0) * 0)
    rim = smooth(0.4, 0.0, np.abs(N @ np.array([0, 0.6, 0.8])))
    col_ = mix(col_, MAROON, rim * 0.5)
    paint(h, "Col", np.clip(col_, 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.32))
    set_detail(h, "shell", gran=160.0, pits=50.0, wet=0.2, bump=0.7, dist=0.004)
    bn = "Chest" if cc.z > 2.5 else "Spine" if cc.z > 1.9 else "Hips" if cc.y < 0.5 else "Tail1" if cc.y < 1.0 else "Tail2" if cc.y < 1.4 else "Tail3"
    if cc.z > 3.0:
        bn = "Neck"
    add(o, ("rigid", bn), h)

for o, bn, tipp in digits:
    h = hi_copy(o, 1)
    lc, lr, _ = skin_paint(h, vest=False)
    paint(h, "Col", lc)
    paint(h, "Rough", np.repeat(lr[:, None], 3, 1))
    add(o, ("auto",), h)
for o, bn in claws_dark:
    h = hi_copy(o, 1)
    hard(h, (34, 28, 24), 0.35)
    add(o, ("rigid", bn), h)


def claw_paint(h, tip_at, tip_len):
    P = verts_np(h)
    N = normals_np(h)
    n = noise3(P, 10.0, octaves=2)
    up_ = N[:, 2]
    cc = mix(np.tile(CREAM, (len(P), 1)), SHELLOR, smooth(-0.5, 0.0, up_))
    cc = mix(cc, RED, smooth(-0.05, 0.45, up_))
    cc = mix(cc, MAROON, smooth(0.2, 0.7, noise3(P, 4.0)) * smooth(0.2, 0.6, up_) * 0.5)
    d = np.linalg.norm(P - np.array(tuple(tip_at)), axis=1)
    cc = mix(cc, CLAWBLK, smooth(tip_len, tip_len * 0.4, d))
    cc = mix(cc, GREEN, smooth(0.1, 0.0, np.linalg.norm(P - np.array(tuple(CS)), axis=1) - 0.12))  # skin at the wrist
    cc = cc * (1 + 0.07 * n[:, None])
    paint(h, "Col", np.clip(cc, 0, 1))
    paint(h, "Rough", np.repeat(np.clip(0.3 + 0.06 * n, 0, 1)[:, None], 3, 1))


claw_lo = duplicate(claw, "ClawLo")
remesh(claw, 0.01)
remesh(claw_lo, 0.028, smooth_iters=1, smooth_factor=0.3)
claw_paint(claw, CT + V((0, 0, -0.04)), 0.3)
set_detail(claw, "shell", gran=140.0, pits=45.0, wet=0.22, bump=1.0, dist=0.008)
decimate(claw_lo, 1700)
tCS = t_of(CLAW_PTS, CS)
add(claw_lo, ("chain", CLAW_PTS, ["Arm_R_Lower", "Arm_R_Lower", "Claw_R_Hand", "Claw_R_Hand"], [0.0, tCS - 0.02, tCS + 0.06, 1.0]), claw)
dac_lo = duplicate(dac, "DacLo")
remesh(dac, 0.009)
remesh(dac_lo, 0.024, smooth_iters=1, smooth_factor=0.3)
claw_paint(dac, CT, 0.3)
set_detail(dac, "shell", gran=140.0, pits=45.0, wet=0.22, bump=1.0, dist=0.008)
decimate(dac_lo, 480)
add(dac_lo, ("rigid", "Claw_R_Pincer"), dac)
for o in ct_fix:
    h = hi_copy(o, 1)
    hard(h, (236, 222, 196), 0.28)
    add(o, ("rigid", "Claw_R_Hand"), h)
for o in ct_dac:
    h = hi_copy(o, 1)
    hard(h, (236, 222, 196), 0.28)
    add(o, ("rigid", "Claw_R_Pincer"), h)
tick("paint")

# ================================================================== rig
arm = armature(NAME, BONES)


def apply_w(o, W_):
    o.vertex_groups.clear()
    for nme, w in W_.items():
        g = o.vertex_groups.get(nme) or o.vertex_groups.new(name=nme)
        for i in np.nonzero(w > 1e-3)[0]:
            g.add([int(i)], float(w[i]), "REPLACE")
    o.parent = arm
    md = o.modifiers.new("Armature", "ARMATURE")
    md.object = arm


def chain_w(t, names, centres):
    cs = np.array(centres)
    out = {}
    for nme in names:
        out.setdefault(nme, np.zeros(len(t)))
    tc = np.clip(t, cs[0], cs[-1])
    i = np.clip(np.searchsorted(cs, tc) - 1, 0, len(cs) - 2)
    f = (tc - cs[i]) / np.maximum(cs[i + 1] - cs[i], 1e-6)
    f = f * f * (3 - 2 * f)
    for k in range(len(cs) - 1):
        sel = i == k
        out[names[k]][sel] += 1 - f[sel]
        out[names[k + 1]][sel] += f[sel]
    return out


autos = [lo for lo, spec, _ in items if spec[0] == "auto"]
body_all = join(autos, NAME + "Body")
skin_auto(body_all, arm, exclude=("Root", "Jaw", "Lid_L", "Lid_R", "Dewlap", "Tongue1", "Tongue2", "Tongue3",
                                   "Claw_R_Hand", "Claw_R_Pincer"))
# the throat flap follows the Dewlap bone (a soft blend into the neck)
Pd = verts_np(body_all)
wd = smooth(0.11, 0.05, np.abs(Pd[:, 0])) * smooth(-0.68, -0.78, Pd[:, 1]) * smooth(3.12, 3.0, Pd[:, 2]) * smooth(2.6, 2.75, Pd[:, 2])
gd = body_all.vertex_groups.new(name="Dewlap")
for i in np.where(wd > 0.02)[0]:
    w = float(wd[i])
    for gr in body_all.data.vertices[i].groups:
        gr.weight *= (1 - w)
    gd.add([int(i)], w, "REPLACE")
# the flap's thin top edge sits up inside the closed jaw: it rides the Jaw, so it never pokes into the open mouth
gj = body_all.vertex_groups.new(name="Jaw")
for i in np.where((np.abs(Pd[:, 0]) < 0.075) & (Pd[:, 1] > -1.15) & (Pd[:, 1] < -0.66) & (Pd[:, 2] > 3.08) & (Pd[:, 2] < 3.33))[0]:
    k = float(np.clip((Pd[i, 2] - 3.08) / 0.1, 0, 1))
    for gr in body_all.data.vertices[i].groups:
        gr.weight *= (1 - k)
    gj.add([int(i)], k, "REPLACE")
# the head skin is all Head (no neck creep into the snout), the snout tip never on the arms
hw = smooth(3.3, 3.45, Pd[:, 2]) * smooth(-0.62, -0.72, Pd[:, 1])
gh = body_all.vertex_groups.get("Head")
for i in np.where(hw > 0.02)[0]:
    w = float(hw[i])
    for gr in body_all.data.vertices[i].groups:
        gr.weight *= (1 - w)
    gh.add([int(i)], w, "ADD")
select_only(body_all)
bpy.ops.object.shade_smooth()
los = [body_all]
for lo, spec, hi in items:
    if spec[0] == "auto":
        continue
    if spec[0] == "rigid":
        skin_rigid(lo, arm, spec[1])
    elif spec[0] == "split":  # the mouth bag: top half on the Head, bottom half on the Jaw
        Pz = verts_np(lo)[:, 2]
        f = smooth(MOUTH_Z - 0.035, MOUTH_Z + 0.035, Pz)
        apply_w(lo, {"Head": f, "Jaw": 1 - f})
    else:
        _, pts, names_, cs = spec
        apply_w(lo, chain_w(poly_t(verts_np(lo), pts), names_, cs))
    select_only(lo)
    bpy.ops.object.shade_smooth()
    los.append(lo)
for lo in los:
    lo.data.materials.clear()
his = [hi for _, _, hi in items]
lo = join(los, NAME)
bad = limit_weights(lo, 4)
used = {g.name for g in lo.vertex_groups}
print("TRIS", tris_of(lo), "unweighted", bad, "bones without skin", [n for n, *_ in BONES if n not in used and n != "Root"])
tick("rig")
smart_uv(lo, margin=0.003)
EC = list(EYES.values())
scale_uv_islands(lo, lambda c: any((c - e).length < 0.16 for e in EC) or (c.z > 3.2 and c.y < -0.5), 1.7)
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.03, ray=0.08)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "IggyRexReal.json"), NAME, [lo], BONES,
               dict(version="remake-iggy", script="art/blender/scripts/real/iggy.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 3) for v in lo.dimensions],
                    box="old Iggy Body/Head/Claw/Tail box ~36x50x33 studs at 1/10: feet z 0, head ~5.0; front -Z"))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "iggy_lo_34.png"), (0.1, 0.1, 2.4), 9.0)
preview(os.path.join(OUT, "iggy_lo_head.png"), (0, -1.0, 3.55), 2.6, direction=(-0.55, -1, 0.25))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "IggyRexReal.blend"), compress=True)
tick("done")
