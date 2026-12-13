# Big Sal, "the Super", the Seashell Apartments boss (story.md "The apartment boss: Big Sal"). Remake 2026-12-13
# (a/remake-sal, the boss: "I don't want them to look as stiff ... mouths and jaws ... head animations ... things on
# their body connected to their body ... the inside of their mouths visible, but mostly black").
#   blender -b --factory-startup --python art/blender/scripts/real/bigsal.py -- <out_dir> <repo_root> [preview]
# The building superintendent after months of Hollow (canal) water: a big tired man with a round belly in a stained
# white tank top, navy work pants with a brown belt, yellow rubber boots, a navy super's cap, a bushy grey moustache,
# heavy brows over droopy eyes with lids that blink, a big red nose, stubble. Huge Popeye forearms crusted with
# barnacles (each one sunk into the skin on its arm bone), big hands with fingers. On his back: a little wooden water
# tower tank (teal, glowing a little) on two straps over his shoulders, hoops, a cone roof, a flange at the back where
# the game's glowing valve sits; a green hose runs from the tank over his right shoulder down the arm to a brass nozzle
# in his right hand. A ring of brass keys hangs at his left hip.
# A real mouth: the lower jaw (chin, stubble, lower lip) on its own bone with blunt ivory teeth top and bottom, the
# palate and mouth floor near-black and matte, a near-black mouth bag (top half Head, bottom half Jaw) and a dark plum
# tongue on 3 bones; the bag and tongue get flat colour patches (no bake bleed, the iggy_fix lesson). Kid-safe.
# Units: feet at z = 0, cap top ~4.05; front = -Y (Roblox -Z), left = +X (Roblox -X). The game fits him to 11.7 studs.
# Bones: Root > Hips > Spine > Chest > Neck > Head > Jaw > Tongue1..3; Head > Lid_L/R;
# Chest > Arm_L/R_Upper > _Lower > _Hand; Hips > Leg_L/R_Upper > _Lower > _Foot. Every bone but Root has skin.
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
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "BigSal"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 1024
V = Vector
rng = np.random.default_rng(30)

SKIN = srgb((198, 160, 128))
SKIN_SEA = srgb((150, 168, 132))   # the Hollow water's tint, strongest on the forearms
CHEEK = srgb((214, 128, 112))
NOSE = srgb((206, 104, 92))
STUBBLE = srgb((92, 90, 86))
SHIRT = srgb((232, 228, 212))
STAIN = srgb((176, 150, 96))
PANTS = srgb((44, 58, 92))
BELT = srgb((96, 60, 34))
BOOT = srgb((236, 186, 34))
CAP = srgb((200, 46, 38))   # his red cap (the old look kept it)
BADGE = srgb((236, 232, 220))
STACHE = srgb((168, 164, 156))
BROW = srgb((132, 128, 122))
MOUTH = srgb((13, 8, 9))
TONGUE = srgb((70, 28, 34))
IVORY = (236, 226, 202)
TANK = srgb((70, 196, 182))
TANKD = srgb((32, 120, 120))
HOOP = srgb((58, 54, 52))
ROOF = srgb((60, 112, 120))
HOSE = srgb((62, 150, 62))
BRASS = (204, 164, 72)
BARN = srgb((214, 206, 186))

MOUTH_Z = 3.47
HINGE = V((0, -0.06, 3.5))
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 0.3)),
    ("Hips", "Root", (0, 0, 1.35), (0, -0.02, 1.9)),
    ("Spine", "Hips", (0, -0.02, 1.9), (0, 0.0, 2.5)),
    ("Chest", "Spine", (0, 0.0, 2.5), (0, 0.02, 3.02)),
    ("Neck", "Chest", (0, 0.02, 3.02), (0, -0.04, 3.36)),
    ("Head", "Neck", (0, -0.04, 3.36), (0, -0.08, 4.0)),
    ("Jaw", "Head", tuple(HINGE), (0, -0.36, 3.32)),
    ("Tongue1", "Jaw", (0, -0.12, 3.42), (0, -0.2, 3.425)),
    ("Tongue2", "Tongue1", (0, -0.2, 3.425), (0, -0.27, 3.43)),
    ("Tongue3", "Tongue2", (0, -0.27, 3.43), (0, -0.33, 3.435)),
]
EYE_R = 0.05
EYES = {"L": V((0.11, -0.33, 3.74)), "R": V((-0.11, -0.33, 3.74))}
for s, c in EYES.items():
    BONES.append(("Lid_" + s, "Head", tuple(c), tuple(c + V((0, -0.06, 0)))))
SHL = {"L": V((0.76, 0.02, 2.86)), "R": V((-0.76, 0.02, 2.86))}
ELB = {"L": V((1.02, -0.02, 2.26)), "R": V((-1.02, -0.02, 2.26))}
FMID = {"L": V((1.1, -0.18, 2.02)), "R": V((-1.1, -0.18, 2.02))}
WRI = {"L": V((1.12, -0.38, 1.78)), "R": V((-1.12, -0.38, 1.78))}
HANDT = {"L": V((1.13, -0.5, 1.58)), "R": V((-1.13, -0.5, 1.58))}
for s in ("L", "R"):
    BONES += [("Arm_%s_Upper" % s, "Chest", tuple(SHL[s]), tuple(ELB[s])),
              ("Arm_%s_Lower" % s, "Arm_%s_Upper" % s, tuple(ELB[s]), tuple(WRI[s])),
              ("Arm_%s_Hand" % s, "Arm_%s_Lower" % s, tuple(WRI[s]), tuple(HANDT[s]))]
HIP = {"L": V((0.3, 0.0, 1.3)), "R": V((-0.3, 0.0, 1.3))}
KNEE = {s: V((0.33 * x, -0.06, 0.72)) for s, x in (("L", 1), ("R", -1))}
ANK = {s: V((0.34 * x, 0.02, 0.18)) for s, x in (("L", 1), ("R", -1))}
TOE = {s: V((0.35 * x, -0.34, 0.06)) for s, x in (("L", 1), ("R", -1))}
for s in ("L", "R"):
    BONES += [("Leg_%s_Upper" % s, "Hips", tuple(HIP[s]), tuple(KNEE[s])),
              ("Leg_%s_Lower" % s, "Leg_%s_Upper" % s, tuple(KNEE[s]), tuple(ANK[s])),
              ("Leg_%s_Foot" % s, "Leg_%s_Lower" % s, tuple(ANK[s]), tuple(TOE[s]))]

items = []  # (low object, spec, hi object, patch); spec = ("rigid", bone) | ("chain", pts, names, centres) | ("auto",) | ("split",)


def add(lo, spec, hi, patch=0):
    items.append((lo, spec, hi, patch))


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


def cyl(name, c, r, z0, z1, sides=24, rings=6):
    """an upright closed cylinder (the tank) with rings for the hoops"""
    bm = bmesh.new()
    rs = []
    for k in range(rings + 1):
        z = z0 + (z1 - z0) * k / rings
        rs.append([bm.verts.new((c.x + r * math.cos(2 * math.pi * i / sides), c.y + r * math.sin(2 * math.pi * i / sides), z))
                   for i in range(sides)])
    for k in range(rings):
        for i in range(sides):
            bm.faces.new((rs[k][i], rs[k][(i + 1) % sides], rs[k + 1][(i + 1) % sides], rs[k + 1][i]))
    bm.faces.new(list(reversed(rs[0])))
    bm.faces.new(rs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for p in me.polygons:
        p.use_smooth = True
    return o


def cone(name, c, r, z0, z1, sides=24):
    bm = bmesh.new()
    ring = [bm.verts.new((c.x + r * math.cos(2 * math.pi * i / sides), c.y + r * math.sin(2 * math.pi * i / sides), z0))
            for i in range(sides)]
    mid = [bm.verts.new((c.x + 0.55 * r * math.cos(2 * math.pi * i / sides), c.y + 0.55 * r * math.sin(2 * math.pi * i / sides),
                         z0 + (z1 - z0) * 0.5)) for i in range(sides)]
    tip = bm.verts.new((c.x, c.y, z1))
    for i in range(sides):
        bm.faces.new((ring[i], ring[(i + 1) % sides], mid[(i + 1) % sides], mid[i]))
        bm.faces.new((mid[i], mid[(i + 1) % sides], tip))
    bm.faces.new(list(reversed(ring)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for p in me.polygons:
        p.use_smooth = True
    return o


# ------------------------------------------------------------------ body skin (one metaball family)
b = Meta("SalBody", res=0.02)
b.ell((0, 0.02, 1.42), (0.5, 0.38, 0.3))             # pelvis
b.ell((0, -0.2, 1.92), (0.6, 0.56, 0.58))            # the big round belly
b.ell((0, -0.04, 2.55), (0.64, 0.44, 0.44))          # chest
b.ell((0, 0.04, 2.84), (0.76, 0.34, 0.2))            # shoulder line
b.ell((0, 0.12, 2.98), (0.42, 0.22, 0.14))           # traps
for s in ("L", "R"):
    b.ball(tuple(SHL[s]), 0.22)                      # deltoid
b.caps((0, 0.04, 2.95), (0, -0.04, 3.42), 0.21)      # thick neck
b.ell((0, -0.08, 3.68), (0.26, 0.28, 0.32))          # skull
b.ell((0, -0.2, 3.56), (0.25, 0.2, 0.13))            # cheeks / jowls
b.ell((0, -0.32, 3.52), (0.15, 0.08, 0.06))          # upper lip under the moustache
b.ell((0, -0.39, 3.63), (0.065, 0.075, 0.08))        # the big nose
b.ball((0, -0.44, 3.6), 0.05)                        # nose tip
for s, x in (("L", 1), ("R", -1)):
    b.ell((0.11 * x, -0.31, 3.81), (0.08, 0.05, 0.035))  # heavy brow
    b.ell((0.265 * x, -0.06, 3.67), (0.04, 0.08, 0.1))   # ear
    b.ell((0.15 * x, -0.27, 3.58), (0.08, 0.07, 0.07))   # round cheek
for s in ("L", "R"):
    b.limb([SHL[s], ELB[s]], [0.2, 0.17], step=0.04)
    b.limb([ELB[s], FMID[s], WRI[s]], [0.17, 0.27, 0.15], step=0.035)  # the Popeye forearm
    b.ball(tuple(ELB[s]), 0.17)
    b.ell(tuple(WRI[s] + (HANDT[s] - WRI[s]) * 0.55), (0.13, 0.08, 0.15), rot=(-30, 0, 0))  # palm
for s, x in (("L", 1), ("R", -1)):
    b.limb([HIP[s], KNEE[s], ANK[s]], [0.27, 0.2, 0.16], step=0.04)
    b.ball(tuple(KNEE[s]), 0.2)
    b.limb([V((0.34 * x, 0.0, 0.62)), V((0.34 * x, 0.02, 0.2))], [0.2, 0.18], step=0.04)  # rubber boot shaft
    b.ell((0.35 * x, -0.12, 0.09), (0.17, 0.3, 0.1))     # boot foot
body = b.to_mesh("SalBodyMB")
j = Meta("SalJaw", res=0.012)
j.ell((0, -0.22, 3.41), (0.2, 0.17, 0.08))               # jaw
j.ell((0, -0.33, 3.38), (0.12, 0.07, 0.08))              # chin
j.ell((0, -0.33, 3.45), (0.12, 0.05, 0.03))              # lower lip
jaw = j.to_mesh("SalJawMB")
tick("metaballs")

# fingers, eyes, lids, cap, moustache, brows, teeth, tongue, mouth bag
digits = []  # (obj, bone, tip)
for s, x in (("L", 1), ("R", -1)):
    w0, h0 = WRI[s], HANDT[s]
    palm_end = h0
    for k in range(4):
        # four fingers side by side across the front of the palm (palm faces in, toward his legs)
        base = V((palm_end.x, palm_end.y - 0.02 - 0.05 * (k - 1.5), palm_end.z + 0.02))
        d = V((-0.15 * x, -0.25, -1.0)).normalized()
        ln = (0.15, 0.17, 0.16, 0.13)[k]
        digits.append((tube("Finger", [base - d * 0.03, base + d * ln * 0.5, base + d * ln], [0.042, 0.038, 0.03], sides=6),
                       "Arm_%s_Hand" % s, base + d * ln))
    tb = w0 + (h0 - w0) * 0.45 + V((-0.07 * x, -0.1, 0.0))
    td = V((-0.4 * x, -0.7, -0.45)).normalized()
    digits.append((tube("Finger", [tb, tb + td * 0.07, tb + td * 0.13], [0.048, 0.04, 0.03], sides=6),
                   "Arm_%s_Hand" % s, tb + td * 0.13))

eyes = {s: uv_sphere("Eye" + s, c, EYE_R, (16, 10)) for s, c in EYES.items()}
lids = {s: lid_cap("Lid" + s, c, EYE_R * 1.18, 0.15, (16, 10)) for s, c in EYES.items()}  # droopy: half shut at rest

CAPC = V((0, -0.08, 3.84))
cap = uv_sphere("Cap", CAPC, 1.0, (24, 12), scale=(0.285, 0.3, 0.22))
bm = bmesh.new()
bm.from_mesh(cap.data)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < CAPC.z - 0.01], context="VERTS")
bm.to_mesh(cap.data)
bm.free()
brim = uv_sphere("CapBrim", V((0, -0.36, 3.85)), 1.0, (20, 6), scale=(0.21, 0.17, 0.022))
for v in brim.data.vertices:  # bent down a little at the front
    v.co.z -= 0.25 * max(0.0, -(v.co.y + 0.36)) ** 1.0 * 0.5
stache = []
for x in (1, -1):
    pts = [V((0.0, -0.4, 3.53)), V((0.07 * x, -0.39, 3.52)), V((0.14 * x, -0.35, 3.48)), V((0.18 * x, -0.3, 3.43))]
    stache.append(tube("Stache", pts, [0.045, 0.055, 0.045, 0.015], sides=8))
brows = []
for x in (1, -1):
    pts = [V((0.04 * x, -0.355, 3.83)), V((0.11 * x, -0.355, 3.845)), V((0.18 * x, -0.32, 3.82))]
    brows.append(tube("Brow", pts, [0.022, 0.028, 0.016], sides=6))

teeth_up, teeth_lo = [], []
for k in range(6):
    xx = (k - 2.5) * 0.034
    yy = -0.33 + abs(xx) * 0.45
    p = V((xx, yy, MOUTH_Z + 0.005))
    teeth_up.append(tube("ToothU", [p + V((0, 0, 0.025)), p, p - V((0, 0, 0.018))], [0.017, 0.016, 0.01], sides=5))
    p2 = V((xx * 0.92, yy + 0.015, MOUTH_Z - 0.012))
    teeth_lo.append(tube("ToothL", [p2 - V((0, 0, 0.022)), p2, p2 + V((0, 0, 0.016))], [0.016, 0.015, 0.009], sides=5))

TONGUE_PTS = [V((0, -0.1, 3.42)), V((0, -0.2, 3.425)), V((0, -0.27, 3.43)), V((0, -0.33, 3.435))]
tongue = tube("Tongue", TONGUE_PTS, [0.07, 0.065, 0.05, 0.03], sides=8)
for v in tongue.data.vertices:
    v.co.z = 3.425 + (v.co.z - 3.425) * 0.45
bag = uv_sphere("MouthBag", V((0, -0.2, MOUTH_Z)), 1.0, (18, 12), scale=(0.15, 0.15, 0.08))

# ------------------------------------------------------------------ the water tank on his back
TK = V((0, 0.72, 0))
TR = 0.43
TZ0, TZ1 = 1.95, 3.05
tank = cyl("Tank", TK, TR, TZ0, TZ1, sides=28, rings=10)
roof = cone("Roof", TK, TR * 1.12, TZ1 - 0.02, TZ1 + 0.28, sides=28)
hoops = []
for z in (TZ0 + 0.1, (TZ0 + TZ1) / 2, TZ1 - 0.1):
    pts = [V((TK.x + (TR + 0.012) * math.cos(a), TK.y + (TR + 0.012) * math.sin(a), z)) for a in np.linspace(0, 2 * math.pi, 29)]
    hoops.append(tube("Hoop", pts, [0.018] * len(pts), sides=5))
flange = tube("Flange", [V((0, TK.y + TR - 0.03, 2.5)), V((0, TK.y + TR + 0.06, 2.5)), V((0, TK.y + TR + 0.1, 2.5))],
              [0.09, 0.09, 0.06], sides=10)
legs_t = []
for a in (0.6, 2.54, 3.74, 5.68):
    p = V((TK.x + TR * 0.8 * math.cos(a), TK.y + TR * 0.8 * math.sin(a), TZ0))
    legs_t.append(tube("TankLeg", [p, p - V((0, 0, 0.12))], [0.035, 0.03], sides=5))
BP0 = verts_np(body)
BN0 = normals_np(body)


def snap(p, off=0.025):
    """the nearest point of the body skin, pushed out a little (straps lie on him, never float)"""
    i = int(np.argmin(np.linalg.norm(BP0 - np.array(tuple(p)), axis=1)))
    return V(tuple(BP0[i] + BN0[i] * off))


straps = []
for x in (1, -1):
    pts = [V((0.24 * x, 0.5, 2.9)), snap(V((0.3 * x, 0.25, 3.1))), snap(V((0.34 * x, 0.0, 3.1))),
           snap(V((0.36 * x, -0.3, 2.85))), snap(V((0.38 * x, -0.45, 2.55)))]
    straps.append(tube("Strap", pts, [0.045] * 5, sides=6))
# hose: tank > over the right shoulder > down the outside of the arm > the brass nozzle in his right hand
HOSE_PTS = [V((-0.36, 0.62, 2.2)), V((-0.46, 0.42, 2.8)), snap(V((-0.72, 0.18, 3.1)), 0.04), snap(V((-1.0, 0.06, 2.62)), 0.04),
            snap(V((-1.2, 0.0, 2.26)), 0.04), snap(V((-1.36, -0.14, 2.02)), 0.04), snap(V((-1.24, -0.36, 1.8)), 0.04),
            V((-1.16, -0.52, 1.62))]
hose = tube("Hose", HOSE_PTS, [0.045] * len(HOSE_PTS), sides=8)
NZ = HOSE_PTS[-1]
nozzle = tube("Nozzle", [NZ, NZ + V((0.01, -0.08, -0.04)), NZ + V((0.02, -0.2, -0.1))], [0.055, 0.045, 0.03], sides=10)
# ring of keys at his left hip
KR = snap(V((0.46, -0.36, 1.4)), 0.07)
ring_pts = [KR + V((0.07 * math.cos(a), 0.02 * math.sin(a), 0.07 * math.sin(a))) for a in np.linspace(0, 2 * math.pi, 17)]
keyring = tube("KeyRing", ring_pts, [0.01] * len(ring_pts), sides=5)
keys = []
for k in range(5):
    a = -1.2 + k * 0.6
    p0 = KR + V((0.07 * math.cos(a + math.pi), 0, 0.07 * math.sin(a + math.pi) * 0.3 - 0.07))
    dd = V((0.25 * math.sin(a), -0.05, -1.0)).normalized()
    keys.append(tube("Key", [p0, p0 + dd * 0.05, p0 + dd * 0.13], [0.03, 0.012, 0.012], sides=5))
tick("parts")

BP = verts_np(body)
BN = normals_np(body)
# barnacles: sunk into the forearm / shoulder skin (each rides its arm bone), a few on the tank
barns = []  # (obj, bone, centre)
for s in ("L", "R"):
    pts_l = [ELB[s], FMID[s], WRI[s]]
    t = poly_t(BP, pts_l)
    dd = np.min(np.linalg.norm(BP[:, None, :] - np.array([tuple(p) for p in pts_l])[None], axis=2), axis=1)
    cand = np.where((dd < 0.35) & (BP[:, 2] > 1.75) & (BP[:, 2] < 2.3))[0]
    outw = np.array([1.0 if s == "L" else -1.0, 0.2, 0.3])
    cand = cand[(BN[cand] @ outw) > 0.1]
    pick = rng.choice(cand, size=min(20, len(cand)), replace=False)
    for i in pick:
        p = V(tuple(BP[i]))
        n = V(tuple(BN[i]))
        r = float(rng.uniform(0.028, 0.06))
        o = tube("Barnacle", [p - n * 0.02, p + n * r * 0.6, p + n * r * 1.1], [r, r * 0.75, r * 0.4], sides=7)
        barns.append((o, "Arm_%s_Lower" % s, p, n))
    cand2 = np.where((np.linalg.norm(BP - np.array(tuple(SHL[s])), axis=1) < 0.3) & (BP[:, 2] > 2.8))[0]
    for i in rng.choice(cand2, size=min(6, len(cand2)), replace=False):
        p = V(tuple(BP[i]))
        n = V(tuple(BN[i]))
        r = float(rng.uniform(0.025, 0.045))
        o = tube("Barnacle", [p - n * 0.02, p + n * r * 0.6, p + n * r * 1.1], [r, r * 0.75, r * 0.4], sides=7)
        barns.append((o, "Arm_%s_Upper" % s, p, n))
for k in range(7):
    a = rng.uniform(0.3, 2.8)
    z = rng.uniform(TZ0 + 0.05, TZ0 + 0.35)
    n = V((math.cos(a), math.sin(a), 0))
    p = TK + V((TR * math.cos(a), TR * math.sin(a), z))
    r = float(rng.uniform(0.025, 0.045))
    barns.append((tube("Barnacle", [p - n * 0.02, p + n * r * 0.6, p + n * r * 1.1], [r, r * 0.75, r * 0.4], sides=7),
                  "Chest", p, n))

if MODE == "preview":
    for o in [body, jaw]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "sal_shape_34.png"), (0, 0.1, 2.1), 9.0)
    preview(os.path.join(OUT, "sal_shape_head.png"), (0, -0.25, 3.6), 1.8, direction=(-0.55, -1, 0.2))
    preview(os.path.join(OUT, "sal_shape_back.png"), (0, 0.2, 2.1), 9.0, direction=(0.6, 1, 0.3))
    sys.exit(0)

# ================================================================== high / low and paint
body_lo = duplicate(body, "BodyLo")
remesh(body, 0.011)
remesh(body_lo, 0.032, smooth_iters=1, smooth_factor=0.4)
P = verts_np(body)
x, y, z = P[:, 0], P[:, 1], P[:, 2]
folds = np.zeros(len(P))
for jx, jy, jz in ((1.02, -0.02, 2.26), (0.33, -0.06, 0.72)):  # elbow and knee creases
    for sx in (1, -1):
        dd = np.sqrt((x - jx * sx) ** 2 + (y - jy) ** 2 + (z - jz) ** 2)
        folds += smooth(0.2, 0.06, dd) * np.sin(dd * 80.0) ** 2 * 0.8
# pant creases round the knees, a fold under the belly
folds += smooth(0.06, 0.0, np.abs(z - 1.4)) * smooth(-0.3, -0.5, y) * 0.8
displace(body, -0.008 * np.clip(folds, 0, 1))
tick("hi body")


def regions(P, N):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n = noise3(P, 6.0)
    ax = np.abs(x)
    torso = smooth(0.66, 0.58, ax)
    arm_hole = smooth(2.5, 2.7, z) * smooth(0.36, 0.46, ax)
    shirt = smooth(1.5, 1.54, z) * smooth(2.98, 2.9, z) * torso * (1 - arm_hole)
    shirt *= 1 - smooth(2.7, 2.82, z) * smooth(0.18, 0.12, ax) * smooth(-0.1, -0.3, y)  # the scoop neck
    shirt *= 1 - smooth(2.86, 2.94, z) * smooth(0.12, 0.2, ax) * smooth(0.2, 0.0, ax - 0.25) * (y > -0.05)  # straps only up top
    belt = smooth(1.42, 1.45, z) * smooth(1.55, 1.52, z) * smooth(0.8, 0.72, ax)
    pants = smooth(0.6, 0.64, z) * smooth(1.52, 1.48, z) * smooth(0.8, 0.72, ax)
    boots = smooth(0.66, 0.6, z + 0.015 * n)
    return np.clip(shirt, 0, 1), np.clip(belt, 0, 1), np.clip(pants, 0, 1), np.clip(boots, 0, 1)


def skin_paint(o, clothes=True):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n1 = noise3(P, 3.0, octaves=3)
    n2 = noise3(P + 3.1, 14.0, octaves=1)
    ax = np.abs(x)
    c = np.tile(SKIN, (len(P), 1))
    sea = smooth(0.8, 1.05, ax) * smooth(2.4, 2.1, z)  # the forearms went sea-green round the barnacles
    c = mix(c, SKIN_SEA, np.clip(sea * (0.7 + 0.3 * n1), 0, 1))
    c = mix(c, SKIN_SEA, 0.12)
    face = smooth(3.4, 3.5, z) * (y < -0.2)
    ch = smooth(0.09, 0.03, np.sqrt((ax - 0.15) ** 2 + (y + 0.3) ** 2 + (z - 3.6) ** 2))
    c = mix(c, CHEEK, ch * 0.55)
    nose = smooth(0.1, 0.04, np.sqrt(x ** 2 + (y + 0.42) ** 2 + (z - 3.61) ** 2))
    c = mix(c, NOSE, nose * 0.8)
    stub = smooth(3.62, 3.55, z) * smooth(3.3, 3.38, z) * (y < -0.1) * (1 - nose)
    c = mix(c, STUBBLE, stub * 0.4 * (0.7 + 0.3 * np.clip(n2, 0, 1)))
    c = c * (1 + 0.07 * n2[:, None] + 0.05 * n1[:, None])
    rough = 0.55 + 0.06 * n2
    inside = np.zeros(len(P))
    if clothes:
        sh, be, pa, bo = regions(P, N)
        st = np.clip(smooth(0.3, 0.75, noise3(P, 4.0)) * smooth(1.6, 2.2, z), 0, 1)  # old stains
        shirt_c = mix(np.tile(SHIRT, (len(P), 1)), STAIN, st * 0.5)
        shirt_c = shirt_c * (1 + 0.05 * np.sin(x * 160)[:, None])  # ribbed knit
        c = mix(c, shirt_c, sh)
        c = mix(c, np.tile(PANTS, (len(P), 1)) * (1 + 0.1 * n1[:, None]), pa)
        c = mix(c, np.tile(BELT, (len(P), 1)), be)
        buckle = smooth(0.06, 0.04, np.sqrt(x ** 2 + (z - 1.485) ** 2)) * (y < -0.3)
        c = mix(c, np.tile(srgb(BRASS), (len(P), 1)), buckle * be)
        boot_c = np.tile(BOOT, (len(P), 1)) * (1 + 0.06 * n2[:, None])
        mud = smooth(0.2, 0.05, z) * (0.6 + 0.4 * np.clip(n1, 0, 1))
        boot_c = mix(boot_c, srgb((110, 96, 70)), mud * 0.7)
        c = mix(c, boot_c, bo)
        rough = rough * (1 - sh) + 0.85 * sh
        rough = rough * (1 - pa) + 0.8 * pa
        rough = rough * (1 - be) + 0.5 * be
        rough = rough * (1 - bo) + 0.28 * bo
        inside = np.clip(sh + pa, 0, 1)
    return np.clip(c, 0, 1), np.clip(rough, 0, 1), inside


def mouth_mask(o, top):
    P = verts_np(o)
    N = normals_np(o)
    y, z = P[:, 1], P[:, 2]
    region = smooth(-0.05, -0.15, y) * smooth(3.36, 3.42, z) * smooth(3.56, 3.5, z) * smooth(0.22, 0.17, np.abs(P[:, 0]))
    face = smooth(-0.35, -0.75, N[:, 2]) if top else smooth(0.35, 0.75, N[:, 2])
    return region * face


col, rough, inside = skin_paint(body)
mo = mouth_mask(body, True)
col = mix(col, MOUTH, mo)
rough = np.where(mo > 0.5, 0.92, rough)
paint(body, "Col", col)
paint(body, "Rough", np.repeat(rough[:, None], 3, 1))
attr_float(body, "Inside", inside)
set_detail(body, "skin", alt="cloth", alt_mask="Inside", alt_p=dict(weave=380.0), wk=0.25, bump=0.55)
decimate(body_lo, 9000)
add(body_lo, ("auto",), body)

jaw_lo = duplicate(jaw, "JawLo")
remesh(jaw, 0.008)
remesh(jaw_lo, 0.022, smooth_iters=1, smooth_factor=0.3)
jc, jr, _ = skin_paint(jaw, clothes=False)
JP = verts_np(jaw)
jc = mix(jc, STUBBLE, 0.35 * smooth(3.46, 3.4, JP[:, 2]))
jm = mouth_mask(jaw, False)
jc = mix(jc, MOUTH, jm)
paint(jaw, "Col", jc)
paint(jaw, "Rough", np.repeat(np.where(jm > 0.5, 0.92, jr)[:, None], 3, 1))
set_detail(jaw, "skin", wk=0.2, bump=0.5)
decimate(jaw_lo, 800)
add(jaw_lo, ("rigid", "Jaw"), jaw)


def hard(h, rgb, r=0.3, det=None):
    paint_flat(h, rgb, r, var=0.08)
    if det:
        set_detail(h, det[0], **det[1])


for s in ("L", "R"):
    h = hi_copy(eyes[s], 2)
    eye_paint(h, tuple(EYES[s]), (0.18 * (1 if s == "L" else -1), -1, 0.0), iris=(92, 120, 150), ring=(40, 60, 84),
              sclera=(236, 228, 214), iris_cos=0.72, pupil_cos=0.9)
    add(eyes[s], ("rigid", "Head"), h)
    h = hi_copy(lids[s], 2)
    lc, lr, _ = skin_paint(h, clothes=False)
    paint(h, "Col", lc)
    paint(h, "Rough", np.repeat(lr[:, None], 3, 1))
    set_detail(h, "skin", wk=0.3, bump=0.4)
    add(lids[s], ("rigid", "Lid_" + s), h)

for o in (cap, brim):
    h = hi_copy(o, 1)
    Pc = verts_np(h)
    n = noise3(Pc, 10.0, octaves=2)
    cc = np.tile(CAP, (len(Pc), 1)) * (1 + 0.08 * n[:, None])
    if o is cap:  # a white badge on the front
        bd = smooth(0.06, 0.05, np.hypot(Pc[:, 0] * 0.8, Pc[:, 2] - 3.93)) * (Pc[:, 1] < -0.25)
        cc = mix(cc, BADGE, bd)
        cc = mix(cc, srgb((200, 60, 40)), bd * smooth(0.012, 0.0, np.abs(Pc[:, 2] - 3.93)))
    paint(h, "Col", np.clip(cc, 0, 1))
    paint(h, "Rough", np.full((len(Pc), 3), 0.8))
    set_detail(h, "cloth", weave=300.0)
    add(o, ("rigid", "Head"), h)
for o in stache + brows:
    h = hi_copy(o, 1)
    Pc = verts_np(h)
    base_c = STACHE if o.name.startswith("Stache") else BROW
    paint(h, "Col", np.clip(np.tile(base_c, (len(Pc), 1)) * (1 + 0.25 * noise3(Pc * np.array([1, 1, 4.0]), 40.0)[:, None]), 0, 1))
    paint(h, "Rough", np.full((len(Pc), 3), 0.85))
    add(o, ("rigid", "Head"), h)
for o in teeth_up:
    h = hi_copy(o, 1)
    hard(h, IVORY, 0.3)
    add(o, ("rigid", "Head"), h)
for o in teeth_lo:
    h = hi_copy(o, 1)
    hard(h, IVORY, 0.3)
    add(o, ("rigid", "Jaw"), h)
h = hi_copy(tongue, 1)
paint_flat(h, (70, 28, 34), 0.6)
add(tongue, ("chain", TONGUE_PTS, ["Jaw", "Tongue1", "Tongue2", "Tongue3"], [0.0, 0.15, 0.5, 1.0]), h, patch=2)
h = hi_copy(bag, 1)
paint_flat(h, (13, 8, 9), 0.95)
add(bag, ("split",), h, patch=1)

# tank: wooden staves painted teal, hoops, roof, flange, legs
h = hi_copy(tank, 1)
Pt = verts_np(h)
ang = np.arctan2(Pt[:, 1] - TK.y, Pt[:, 0] - TK.x)
stave = smooth(0.85, 0.98, np.abs(np.sin(ang * 14)))
n = noise3(Pt, 8.0, octaves=2)
tc = mix(np.tile(TANK, (len(Pt), 1)), TANKD, stave * 0.6 + 0.2 * np.clip(n, 0, 1))
drip = smooth(0.35, 0.75, noise3(Pt * np.array([6, 6, 0.6]), 3.0)) * smooth(TZ1, TZ0, Pt[:, 2])
tc = mix(tc, srgb((40, 90, 60)), drip * 0.35)
paint(h, "Col", np.clip(tc, 0, 1))
paint(h, "Rough", np.full((len(Pt), 3), 0.55))
attr_float(h, "Wet", np.clip(drip, 0, 1))
set_detail(h, "wood", along=2, grain=10.0)
add(tank, ("rigid", "Chest"), h)
h = hi_copy(roof, 1)
paint_flat(h, (60, 112, 120), 0.5)
set_detail(h, "iron", pits=70.0)
add(roof, ("rigid", "Chest"), h)
for o in hoops + legs_t:
    h = hi_copy(o, 1)
    hard(h, (58, 54, 52), 0.45, ("iron", dict(pits=90.0)))
    add(o, ("rigid", "Chest"), h)
h = hi_copy(flange, 1)
hard(h, (150, 54, 40), 0.4, ("iron", dict(pits=90.0)))
add(flange, ("rigid", "Chest"), h)
for o in straps:
    h = hi_copy(o, 1)
    hard(h, (96, 66, 40), 0.6, ("leather", dict()))
    add(o, ("rigid", "Chest"), h)
h = hi_copy(hose, 1)
Ph = verts_np(h)
paint(h, "Col", np.clip(np.tile(HOSE, (len(Ph), 1)) * (1 + 0.12 * np.sin(poly_t(Ph, HOSE_PTS) * 160)[:, None]), 0, 1))
paint(h, "Rough", np.full((len(Ph), 3), 0.4))
tH = [t_of(HOSE_PTS, p) for p in HOSE_PTS]
add(hose, ("chain", HOSE_PTS, ["Chest", "Chest", "Chest", "Arm_R_Upper", "Arm_R_Lower", "Arm_R_Lower", "Arm_R_Hand", "Arm_R_Hand"], tH), h)
h = hi_copy(nozzle, 1)
hard(h, BRASS, 0.25, ("iron", dict(pits=120.0)))
add(nozzle, ("rigid", "Arm_R_Hand"), h)
for o in [keyring] + keys:
    h = hi_copy(o, 1)
    hard(h, BRASS, 0.25)
    add(o, ("rigid", "Hips"), h)

for o, bn, tipp in digits:
    h = hi_copy(o, 1)
    lc, lr, _ = skin_paint(h, clothes=False)
    paint(h, "Col", lc)
    paint(h, "Rough", np.repeat(lr[:, None], 3, 1))
    add(o, ("rigid", bn), h)  # on its hand bone (heat weights threw some fingers onto the hips)
for o, bn, p, nrm in barns:
    h = hi_copy(o, 1)
    Pb_ = verts_np(h)
    along = (Pb_ - np.array(tuple(p))) @ np.array(tuple(nrm))
    cc = mix(np.tile(BARN, (len(Pb_), 1)), srgb((150, 160, 130)), smooth(0.02, -0.01, along) * 0.6)
    cc = mix(cc, srgb((30, 26, 24)), smooth(0.8, 1.0, along / max(along.max(), 1e-4)))  # dark hole on top
    paint(h, "Col", np.clip(cc * (1 + 0.1 * noise3(Pb_, 60.0)[:, None]), 0, 1))
    paint(h, "Rough", np.full((len(Pb_), 3), 0.8))
    set_detail(h, "crust", scale=90.0)
    add(o, ("rigid", bn), h)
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


def set_patch(o, val):
    a = o.data.attributes.new("Patch", "INT", "FACE")
    a.data.foreach_set("value", [val] * len(o.data.polygons))


autos = [lo for lo, spec, _, _ in items if spec[0] == "auto"]
body_all = join(autos, NAME + "Body")
skin_auto(body_all, arm, exclude=("Root", "Jaw", "Lid_L", "Lid_R", "Tongue1", "Tongue2", "Tongue3"))
Pd = verts_np(body_all)
# any vertex heat weighting missed (finger tips, boot toes) rides its nearest bone
segs = [(n, np.array(h), np.array(t)) for n, p_, h, t in BONES if n not in ("Root", "Jaw", "Lid_L", "Lid_R", "Tongue1", "Tongue2", "Tongue3")]
nfix = 0
for v in body_all.data.vertices:
    if sum(g.weight for g in v.groups) > 1e-3:
        continue
    q = np.array(tuple(v.co))
    best = min(segs, key=lambda sg: np.linalg.norm(q - (sg[1] + np.clip(np.dot(q - sg[1], sg[2] - sg[1]) / max(np.dot(sg[2] - sg[1], sg[2] - sg[1]), 1e-9), 0, 1) * (sg[2] - sg[1]))))
    g = body_all.vertex_groups.get(best[0]) or body_all.vertex_groups.new(name=best[0])
    g.add([v.index], 1.0, "REPLACE")
    nfix += 1
print("FIXED unweighted", nfix)
# the head skin is all Head above the neck (no neck creep into the face)
hw = smooth(3.36, 3.48, Pd[:, 2]) * (np.abs(Pd[:, 0]) < 0.32)
gh = body_all.vertex_groups.get("Head")
for i in np.where(hw > 0.02)[0]:
    w = float(hw[i])
    for gr in body_all.data.vertices[i].groups:
        gr.weight *= (1 - w)
    gh.add([int(i)], w, "ADD")
select_only(body_all)
bpy.ops.object.shade_smooth()
set_patch(body_all, 0)
los = [body_all]
for lo, spec, hi, patch in items:
    if spec[0] == "auto":
        continue
    if spec[0] == "rigid":
        skin_rigid(lo, arm, spec[1])
    elif spec[0] == "split":  # the mouth bag: top half on the Head, bottom half on the Jaw
        Pz = verts_np(lo)[:, 2]
        f = smooth(MOUTH_Z - 0.03, MOUTH_Z + 0.03, Pz)
        apply_w(lo, {"Head": f, "Jaw": 1 - f})
    else:
        _, pts, names_, cs = spec
        apply_w(lo, chain_w(poly_t(verts_np(lo), pts), names_, cs))
    select_only(lo)
    bpy.ops.object.shade_smooth()
    set_patch(lo, patch)
    los.append(lo)
for lo in los:
    lo.data.materials.clear()
his = [hi for _, _, hi, _ in items]
lo = join(los, NAME)
bad = limit_weights(lo, 4)
used = {g.name for g in lo.vertex_groups}
print("TRIS", tris_of(lo), "unweighted", bad, "bones without skin", [n for n, *_ in BONES if n not in used and n != "Root"])
tick("rig")
smart_uv(lo, margin=0.003)
EC = list(EYES.values())
scale_uv_islands(lo, lambda c: any((c - e).length < 0.08 for e in EC) or (c.z > 3.3 and c.y < -0.15 and abs(c.x) < 0.35), 1.8)
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.02, ray=0.05)


# ------------------------------------------------------------------ flat patches: mouth bag near-black, tongue dark plum
def patch_pass():
    me = lo.data
    uvl = me.uv_layers.active.data
    pv = np.zeros(len(me.polygons), dtype=np.int32)
    me.attributes["Patch"].data.foreach_get("value", pv)
    paths = {k: base + "_%s.png" % k for k in ("Color", "Normal", "Rough")}
    imgs = {k: bpy.data.images.load(p) for k, p in paths.items()}
    w, h_ = imgs["Color"].size
    used_ = np.zeros((h_, w), bool)
    for poly in me.polygons:
        if pv[poly.index]:
            continue
        for li in poly.loop_indices:
            u, v = uvl[li].uv
            xx, yy = int(u * (w - 1)), int(v * (h_ - 1))
            if 0 <= xx < w and 0 <= yy < h_:
                used_[max(0, yy - 3):yy + 4, max(0, xx - 3):xx + 4] = True
    S = 14
    spots = []
    for yy in range(4, h_ - S - 4, 6):
        for xx in range(4, w - S - 4, 6):
            if not used_[yy - 3:yy + S + 3, xx - 3:xx + S + 3].any():
                spots.append((xx, yy))
                used_[yy - 4:yy + S + 4, xx - 4:xx + S + 4] = True
                if len(spots) == 2:
                    break
        if len(spots) == 2:
            break
    assert len(spots) == 2, "no free space"
    s2 = lambda c: [cc / 255.0 for cc in c]
    patch = {0: (s2((13, 8, 9)), 0.95), 1: (s2((70, 28, 34)), 0.6)}
    for k, img in imgs.items():
        px = np.array(img.pixels[:]).reshape(h_, w, 4)
        for i, (xx, yy) in enumerate(spots):
            c_, r_ = patch[i]
            if k == "Color":
                px[yy:yy + S, xx:xx + S, :3] = c_
            elif k == "Rough":
                px[yy:yy + S, xx:xx + S, :3] = r_
            else:
                px[yy:yy + S, xx:xx + S, :3] = (0.5, 0.5, 1.0)
        img.pixels[:] = px.ravel()
        img.filepath_raw = paths[k]
        img.file_format = "PNG"
        img.save()
    centre = [((xx + S / 2) / w, (yy + S / 2) / h_) for xx, yy in spots]
    nn = [0, 0]
    for poly in me.polygons:
        if pv[poly.index] in (1, 2):
            c_ = centre[pv[poly.index] - 1]
            nn[pv[poly.index] - 1] += 1
            for li in poly.loop_indices:
                uvl[li].uv = c_
    print("PATCH bag faces", nn[0], "tongue faces", nn[1], spots)


patch_pass()
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "BigSalReal.json"), NAME, [lo], BONES,
               dict(version="remake-sal", script="art/blender/scripts/real/bigsal.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 3) for v in lo.dimensions],
                    box="feet z 0, cap top ~4.05; the game fits him to 11.7 studs tall; front -Z"))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "sal_lo_34.png"), (0, 0.1, 2.1), 8.5)
preview(os.path.join(OUT, "sal_lo_head.png"), (0, -0.25, 3.6), 1.8, direction=(-0.55, -1, 0.2))
preview(os.path.join(OUT, "sal_lo_back.png"), (0, 0.2, 2.1), 8.5, direction=(0.6, 1, 0.3))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "BigSalReal.blend"), compress=True)
tick("done")
