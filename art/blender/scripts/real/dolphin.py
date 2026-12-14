# Dolphin: the bottlenose dolphins that swim, leap and come to look at you round the rafts (SurfaceLife.client, scenery;
# also the dolphin in Iggy Rex's arrival cutscene). a/dolphins 2026-12-13, the boss: "better animations on the dolphins"
# (and the standing asks: real bones and personality, realistic, not a toy).
#   blender -b --factory-startup --python art/blender/scripts/real/dolphin.py -- <out_dir> <repo_root> [preview]
# A real bottlenose shape: short thick beak (the lower jaw a touch longer), a rounded melon over a clear crease, a
# robust body widest just behind the flippers, a tall falcate dorsal fin, small pointed flippers set low, a narrow
# peduncle with keels and wide notched flukes held flat (horizontal). Body and fins are one voxel union (fins grow out
# of the body). The lower jaw is its own piece on a Jaw bone (the "smile" line, a little chatter), the inside dark;
# tiny conical teeth. Countershading: dark grey cape over the back, mid-grey flanks with the faint eye-to-flipper
# stripe and the blowhole "blaze", a pale pinkish-white belly, darker fins and flukes; a blowhole crescent on top; a few
# pale rake scratches. Smooth wet skin (low roughness).
# Faces -Y, left = +X, 1 unit = 1 stud, length 8. Bones: Root (up, at the body axis), Spine > Chest > Head > Jaw /
# Eye_L / Eye_R / Blowhole (forward), Tail1 > Tail2 > Tail3 > Fluke (back), Fin_L / Fin_R (flippers). The body bends
# UP AND DOWN from the tail (dolphins, not fish): ranim.py dolphin clips. The Eye bones are left out of the clips, so
# SurfaceLife turns them to look at you. Weights are procedural (tent weights along the spine, flippers by side).
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
from rdetail import set_detail
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "Dolphin"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 1024
C0 = 1.5  # body axis height

# ------------------------------------------------------------------ body profile (s = 0 beak tip .. 0.88 peduncle)
S_ = np.array([0, 0.008, 0.025, 0.05, 0.075, 0.09, 0.105, 0.13, 0.17, 0.22, 0.3, 0.38, 0.46, 0.55, 0.64, 0.72, 0.79, 0.85, 0.885])
W_ = np.array([0, 0.07, 0.13, 0.165, 0.19, 0.22, 0.27, 0.38, 0.5, 0.6, 0.71, 0.76, 0.75, 0.68, 0.55, 0.4, 0.26, 0.14, 0.08])
HT = np.array([0, 0.05, 0.09, 0.12, 0.14, 0.17, 0.3, 0.42, 0.53, 0.62, 0.72, 0.78, 0.78, 0.72, 0.6, 0.47, 0.35, 0.23, 0.12])
HB = np.array([0, 0.06, 0.11, 0.14, 0.16, 0.18, 0.24, 0.34, 0.45, 0.55, 0.66, 0.72, 0.7, 0.62, 0.5, 0.38, 0.28, 0.19, 0.11])
CZ = np.array([-0.24, -0.24, -0.235, -0.225, -0.215, -0.2, -0.16, -0.11, -0.06, -0.02, 0.0, 0.02, 0.03, 0.04, 0.05,
               0.06, 0.07, 0.08, 0.08]) + C0
L = 8.0
Y0 = -4.0
yof = lambda s: Y0 + L * s
sof = lambda y: (np.asarray(y) - Y0) / L
w_at = lambda y: np.interp(sof(y), S_, W_)
ht_at = lambda y: np.interp(sof(y), S_, HT)
hb_at = lambda y: np.interp(sof(y), S_, HB)
c_at = lambda y: np.interp(sof(y), S_, CZ)
# the mouth: along the beak; the body's underside is cut up to the mouth line between the tip and the corner, the jaw
# fills it (the lower jaw reaches a little past the upper beak, like a real bottlenose)
Y_CHIN, Y_HINGE = Y0 + 0.03, -3.05


def mouth_m(y):
    return float(smooth(Y_CHIN - 0.05, Y_CHIN + 0.12, y) * smooth(Y_HINGE + 0.3, Y_HINGE - 0.08, y))


def palate(y):  # depth of the mouth line under the axis (+ = below): it curls up at the corner (the smile)
    t = float(smooth(Y_CHIN, Y_HINGE, y))
    return 0.03 - 0.05 * t * t


def loft(name, rings, cap0=True, cap1=True):
    bm = bmesh.new()
    vr = [[bm.verts.new(Vector(p)) for p in r] for r in rings]
    n = len(rings[0])
    for i in range(len(vr) - 1):
        for k in range(n):
            bm.faces.new((vr[i][k], vr[i][(k + 1) % n], vr[i + 1][(k + 1) % n], vr[i + 1][k]))
    for cap, r in ((cap0, rings[0]), (cap1, rings[-1])):
        if cap:
            c = bm.verts.new(Vector(np.mean(np.array(r), 0)))
            ring = vr[0] if r is rings[0] else vr[-1]
            for k in range(n):
                bm.faces.new((ring[k], ring[(k + 1) % n], c))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


NR = 44
TH = np.linspace(0, 2 * math.pi, NR, endpoint=False)


def body_ring(y):
    w, ht, hb, c = float(w_at(y)), float(ht_at(y)), float(hb_at(y)), float(c_at(y))
    m = mouth_m(y)
    hb2 = hb * (1 - m) + min(hb, palate(y)) * m
    s = float(sof(y))
    keel = float(smooth(0.66, 0.8, s))  # the peduncle: squeezed sideways, keels top and bottom
    pts = []
    for a in TH:
        ca, sa = math.cos(a), math.sin(a)
        if sa >= 0:
            z = c + ht * (sa ** (1 - 0.35 * keel))
            x = w * ca * (1 - 0.3 * keel * sa)
        else:
            z = c - hb2 * (abs(sa) ** (0.9 - 0.3 * keel))
            x = w * ca * (1 - 0.2 * m * abs(sa)) * (1 - 0.3 * keel * abs(sa))
        pts.append((x, y, z))
    return pts


ys = np.concatenate([Y0 + 0.003 + (np.linspace(0, 1, 24) ** 2) * 0.55, np.linspace(Y0 + 0.57, yof(0.885), 120)])
body = loft("DolphinBody", [body_ring(y) for y in ys])

# lower jaw: a solid under the mouth line (its top a hair under it), its bottom the old belly line
JY = np.linspace(Y_CHIN - 0.06, Y_HINGE + 0.28, 36)
jrings = []
for y in JY:
    m = mouth_m(y)
    c = float(c_at(y))
    top = c - palate(y) - 0.008
    bot = c - float(hb_at(y))
    th = max((top - bot) * m, 0.015)
    wj = float(w_at(y)) * (0.98 - 0.05 * (1 - m))
    r = []
    for a in TH:
        ca, sa = math.cos(a), math.sin(a)
        z = top + 0.02 * sa if sa >= 0 else top - th * (abs(sa) ** 0.9)
        r.append((wj * ca * (1 - 0.2 * abs(min(sa, 0))), y, z))
    jrings.append(r)
jaw = loft("DolphinJaw", jrings)


def fin_loft(name, root, tip, chord0, chord1, th0, th1, cdir, sweep=0.35, n=18, nr=20, curve=0.0):
    """A fin: airfoil sections from root to tip; chord along cdir, thickness across; sections slide back (sweep)."""
    root, tip = Vector(root), Vector(tip)
    D = (tip - root).normalized()
    Cd = Vector(cdir)
    Cd = (Cd - D * Cd.dot(D)).normalized()
    Td = D.cross(Cd).normalized()
    rings = []
    span = (tip - root).length
    for k in range(n + 1):
        t = k / n
        ch = chord0 + (chord1 - chord0) * (t ** 0.8)
        th = th0 + (th1 - th0) * t
        ctr = root + D * span * t + Cd * (sweep * chord0 * (t ** 1.6)) + Td * curve * math.sin(t * math.pi)
        r = []
        for a in np.linspace(0, 2 * math.pi, nr, endpoint=False):
            ca, sa = math.cos(a), math.sin(a)
            cc = ca * (0.42 if ca < 0 else 0.58) * ch * 2
            tt = sa * th / 2 * (1 - 0.6 * max(ca, 0))
            r.append(tuple(ctr + Cd * cc + Td * tt))
        rings.append(r)
    return loft(name, rings)


def top_z(y):
    return float(c_at(y) + ht_at(y))


def bot_z(y):
    return float(c_at(y) - hb_at(y))


FWD = (0, 1, 0)
fins = []
# the tall falcate dorsal fin over the middle of the back
fins.append(fin_loft("Dorsal", (0, -0.5, top_z(-0.5) - 0.18), (0, 0.32, top_z(0.0) + 0.84), 0.64, 0.04, 0.2, 0.04, FWD,
                     sweep=0.8, n=22, curve=0.0))
for x in (1, -1):  # the flippers: low on the sides behind the head, pointed, swept back and down
    fins.append(fin_loft("Pect" + ("L" if x > 0 else "R"), (0.42 * x, -2.05, C0 - 0.42), (1.2 * x, -1.5, C0 - 0.84),
                         0.26, 0.035, 0.12, 0.035, FWD, sweep=0.7, n=14, curve=0.03))
# the flukes: flat, wide, swept back, a notch between them
YF = yof(0.875)
for x in (1, -1):
    fins.append(fin_loft("Fluke" + ("L" if x > 0 else "R"), (0.02 * x, YF - 0.12, float(c_at(YF))),
                         (1.05 * x, YF + 0.5, float(c_at(YF)) + 0.03), 0.52, 0.08, 0.14, 0.03, FWD, sweep=0.6, n=18))

# eyes (small, dark, friendly), teeth (tiny cones along the mouth)
EY = -3.08
EYES = []
for x in (1, -1):
    ez = float(c_at(EY)) + 0.02
    ex = float(w_at(EY)) * 0.76
    EYES.append(((ex * x, EY, ez), x))
ER = 0.085
eyes = [uv_sphere("Eye%d" % i, c, ER, (14, 10)) for i, (c, x) in enumerate(EYES)]
teeth = []
for sx in (1, -1):
    for k in range(10):
        y = Y_CHIN + 0.08 + (Y_HINGE - 0.15 - Y_CHIN - 0.08) * k / 9
        c = float(c_at(y))
        wx = float(w_at(y)) * 0.78
        ln = 0.045
        root = Vector((wx * sx, y, c - palate(y) + 0.012))
        teeth.append((tube("Tooth", [root, root + Vector((0, 0, -ln))], [0.016, 0.003], sides=4), "Head"))
        root2 = Vector((wx * 0.95 * sx, y + 0.03, c - palate(y) - 0.02))
        teeth.append((tube("ToothL", [root2, root2 + Vector((0, 0, ln))], [0.016, 0.003], sides=4), "Jaw"))
BH = (0.0, -2.42, top_z(-2.42))  # the blowhole, on top of the head behind the melon
tick("parts")

if MODE == "preview":
    pv = join([body] + fins, "PreviewBody")
    for o in [pv, jaw] + eyes:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "dolphin_shape_34.png"), (0, 0, C0), 13)
    preview(os.path.join(OUT, "dolphin_shape_top.png"), (0, 0, C0), 12, direction=(0.001, 0.001, 1))
    preview(os.path.join(OUT, "dolphin_shape_side.png"), (0, 0, C0), 12, direction=(1, 0.001, 0.05))
    preview(os.path.join(OUT, "dolphin_shape_head.png"), (0, -3.2, C0), 3.2, direction=(-0.7, -1, 0.15))
    sys.exit(0)

# ------------------------------------------------------------------ hi / lo
whole = join([body] + fins, NAME + "Hi")
body_lo = duplicate(whole, NAME + "Lo")
remesh(whole, 0.018, smooth_iters=2, smooth_factor=0.35)
remesh(body_lo, 0.032, smooth_iters=1, smooth_factor=0.3)
jaw_lo = duplicate(jaw, "JawLo")
remesh(jaw, 0.014)
remesh(jaw_lo, 0.028, smooth_iters=1, smooth_factor=0.3)
tick("remesh")

# ================================================================== colour
CAPE = srgb((58, 68, 82))      # the dark dorsal cape
BACK = srgb((86, 98, 112))
FLANK = srgb((132, 142, 154))
BELLY = srgb((236, 232, 230))
PINK = srgb((238, 220, 220))
FIN_D = srgb((70, 80, 94))
MOUTH_IN = srgb((40, 26, 30))
LINE = srgb((52, 58, 66))


def body_paint(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    c = c_at(y)
    n1 = noise3(P, 0.9, octaves=3)
    n2 = noise3(P, 3.5, octaves=2)
    # countershading: a soft wavy line along the lower flank, the pale belly
    line = c - 0.3 * hb_at(y) + 0.05 * n1 + 0.08 * smooth(-1.0, -2.6, y)  # higher on the throat
    under = smooth(line + 0.08, line - 0.1, z) * smooth(0.3, -0.3, N[:, 2])
    under = np.maximum(under, smooth(-0.5, -0.82, N[:, 2]) * (np.abs(x) < w_at(y) + 0.05))
    up = smooth(0.0, 0.8, N[:, 2])
    col = mix(np.tile(FLANK, (len(P), 1)), BACK, 0.35 + 0.65 * up)
    # the cape: dark over the back from the melon to past the dorsal fin, dipping down the flank under the fin
    capez = c + ht_at(y) * (0.55 - 0.25 * smooth(-1.8, -0.2, y) * smooth(1.8, 0.4, y)) + 0.04 * n1
    cape = smooth(capez - 0.05, capez + 0.1, z) * smooth(-2.9, -2.4, y) * smooth(2.6, 1.6, y)
    col = mix(col, CAPE, cape * 0.85)
    col = mix(col, srgb((96, 108, 120)), smooth(0.25, 0.7, n1) * 0.25)
    # the blaze: a pale stripe from the blowhole down to the melon's side; the eye-to-flipper stripe
    side = np.abs(x)
    blaze = smooth(0.06, 0.0, np.abs(z - (c + ht_at(y) * (0.9 - 0.9 * smooth(-2.4, -3.4, y))))) * smooth(-2.3, -2.6, y) * smooth(-3.5, -3.2, y)
    col = mix(col, srgb((150, 160, 170)), blaze * smooth(0.05, 0.2, side) * 0.5)
    t = np.clip((y - EY) / (-2.0 - EY), 0, 1)
    sz = (c_at(EY) + 0.02) * (1 - t) + (C0 - 0.42) * t
    stripe = smooth(0.06, 0.0, np.abs(z - sz)) * smooth(EY - 0.05, EY + 0.1, y) * smooth(-1.9, -2.15, y) * smooth(0.2, 0.4, side / np.maximum(w_at(y), 0.1))
    col = mix(col, LINE, stripe * 0.35)
    # the eye patch: darker round the eye
    for (ec, sx) in EYES:
        d = np.linalg.norm((P - np.array(ec)) * np.array([1, 0.7, 1.2]), axis=1)
        col = mix(col, LINE, smooth(0.2, 0.09, d) * 0.5)
    # the beak: grey above, pale under the chin; the mouth line dark
    beak = smooth(-3.3, -3.6, y)
    col = mix(col, mix(col, FLANK, 0.5), beak * 0.4)
    mm = np.array([mouth_m(v) for v in y])
    mz = c - np.array([palate(v) for v in y])
    col = mix(col, LINE, smooth(0.035, 0.0, np.abs(z - mz)) * smooth(0.05, 0.3, mm) * smooth(0.8, 0.95, np.abs(x) / np.maximum(w_at(y), 0.05)))
    roof = smooth(0.15, 0.45, mm) * smooth(mz + 0.06, mz + 0.01, z) * smooth(1.02, 0.85, np.abs(x) / np.maximum(w_at(y), 0.05)) * smooth(-0.2, -0.5, N[:, 2])
    col = mix(col, BELLY, under)
    col = mix(col, PINK, under * smooth(-1.0, 0.8, y) * smooth(2.0, 0.8, y) * 0.5)
    # fins and flukes: darker, the flipper undersides a bit paler
    far = np.abs(x) - w_at(y)
    flip = smooth(0.08, 0.3, far) * smooth(-2.3, -2.0, y) * smooth(-1.1, -1.4, y)
    flukes = smooth(yof(0.86), yof(0.89), y)
    dors = smooth(top_z_np(y) + 0.05, top_z_np(y) + 0.25, z)
    col = mix(col, FIN_D, np.maximum(np.maximum(flip, flukes), dors) * 0.75)
    col = mix(col, FLANK, flip * smooth(-0.2, -0.7, N[:, 2]) * 0.5)
    col = mix(col, FLANK, flukes * smooth(-0.2, -0.7, N[:, 2]) * 0.45)
    # the blowhole: a dark crescent on top
    bh = np.linalg.norm((P - np.array(BH)) * np.array([1.0, 2.2, 1.0]), axis=1)
    hole = smooth(0.075, 0.04, bh) * (N[:, 2] > 0.5)
    col = mix(col, srgb((24, 26, 30)), hole)
    # a few pale rake scratches (old play with the pod), fine skin variation
    rake = smooth(0.985, 1.0, np.abs(np.sin(P[:, 1] * 38 + P[:, 2] * 9 + 2.0 * n1))) * smooth(0.55, 0.75, noise3(P, 0.7, octaves=1)) * (1 - under)
    col = mix(col, srgb((176, 184, 192)), rake * 0.45)
    col = col * (1 + 0.035 * n2[:, None])
    col = mix(col, MOUTH_IN, roof)
    rough = 0.24 + 0.05 * n1 + 0.08 * rake + 0.06 * under - 0.08 * roof
    return np.clip(col, 0, 1), np.clip(rough, 0.15, 0.7), hole


def top_z_np(y):
    return c_at(y) + ht_at(y)


col, rough, hole = body_paint(whole)
paint(whole, "Col", col)
paint(whole, "Rough", np.repeat(rough[:, None], 3, 1))
displace(whole, -0.025 * hole)  # the blowhole is a groove
set_detail(whole, "leather", scale=90.0)  # faint skin ridges
his = [whole]
P = verts_np(jaw)
N = normals_np(jaw)
jc = mix(np.tile(BELLY, (len(P), 1)), FLANK, smooth(0.1, 0.6, N[:, 2]) * smooth(0.6, 0.95, np.abs(P[:, 0]) / np.maximum(w_at(P[:, 1]), 0.05)) * 0.5)
jt = np.array([c_at(v) - palate(v) - 0.008 for v in P[:, 1]])
jin = smooth(jt - 0.06, jt - 0.015, P[:, 2]) * smooth(1.05, 0.9, np.abs(P[:, 0]) / np.maximum(w_at(P[:, 1]), 0.05)) * smooth(0.2, 0.5, N[:, 2])
jc = mix(jc, srgb((150, 96, 104)), jin * 0.6)  # a pink tongue / gum line inside
jc = mix(jc, MOUTH_IN, jin * 0.4)
paint(jaw, "Col", jc)
paint(jaw, "Rough", np.full((len(P), 3), 0.3))
set_detail(jaw, "leather", scale=90.0)
his.append(jaw)


def flat(objs, rgb, r):
    for o in objs:
        hh = hi_copy(o, 1)
        paint_flat(hh, rgb, r)
        his.append(hh)


flat([t for t, _ in teeth], (238, 234, 222), 0.3)
for i, (c, sx) in enumerate(EYES):  # a warm dark-brown eye, big pupil, a bright catchlight: friendly
    hh = hi_copy(eyes[i], 2)
    eye_paint(hh, c, (0.95 * sx, -0.25, 0.08), iris=(92, 62, 40), ring=(46, 30, 20), pupil=(8, 6, 6), sclera=(40, 34, 32),
              iris_cos=0.35, pupil_cos=0.7)
    his.append(hh)
tick("paint")

# ------------------------------------------------------------------ rig
TOP_BH = BH[2]
BONES = [
    ("Root", None, (0, 0, C0), (0, 0, C0 + 1.0)),
    ("Spine", "Root", (0, 0.4, C0 + 0.04), (0, -1.3, C0 + 0.02)),
    ("Chest", "Spine", (0, -1.3, C0 + 0.02), (0, -2.55, C0 - 0.04)),
    ("Head", "Chest", (0, -2.55, C0 - 0.04), (0, -3.95, C0 - 0.22)),
    ("Jaw", "Head", (0, Y_HINGE, C0 - 0.12), (0, Y_CHIN, C0 - 0.27)),
    ("Blowhole", "Head", (0, BH[1], TOP_BH - 0.15), (0, BH[1] - 0.02, TOP_BH + 0.2)),
    ("Eye_L", "Head", EYES[0][0], (EYES[0][0][0] + 0.2, EYES[0][0][1] - 0.02, EYES[0][0][2])),
    ("Eye_R", "Head", EYES[1][0], (EYES[1][0][0] - 0.2, EYES[1][0][1] - 0.02, EYES[1][0][2])),
    ("Tail1", "Root", (0, 0.4, C0 + 0.04), (0, 1.45, C0 + 0.06)),
    ("Tail2", "Tail1", (0, 1.45, C0 + 0.06), (0, 2.35, C0 + 0.08)),
    ("Tail3", "Tail2", (0, 2.35, C0 + 0.08), (0, 2.95, C0 + 0.08)),
    ("Fluke", "Tail3", (0, 2.95, C0 + 0.08), (0, 3.9, C0 + 0.1)),
    ("Fin_L", "Chest", (0.5, -2.02, C0 - 0.45), (1.15, -1.5, C0 - 0.8)),
    ("Fin_R", "Chest", (-0.5, -2.02, C0 - 0.45), (-1.15, -1.5, C0 - 0.8)),
]
decimate(body_lo, 8200)
decimate(jaw_lo, 900)
arm = armature(NAME, BONES)

SPINE_C = [("Head", -3.0), ("Chest", -1.95), ("Spine", -0.55), ("Tail1", 0.95), ("Tail2", 1.9), ("Tail3", 2.6), ("Fluke", 3.25)]


def spine_w(y):
    ys_ = np.array([c for _, c in SPINE_C])
    out = {n: np.zeros(len(y)) for n, _ in SPINE_C}
    yc = np.clip(y, ys_[0], ys_[-1])
    i = np.clip(np.searchsorted(ys_, yc) - 1, 0, len(ys_) - 2)
    t = (yc - ys_[i]) / (ys_[i + 1] - ys_[i])
    t = t * t * (3 - 2 * t)
    for k in range(len(ys_) - 1):
        sel = i == k
        out[SPINE_C[k][0]][sel] += 1 - t[sel]
        out[SPINE_C[k + 1][0]][sel] += t[sel]
    return out


def weigh(o):
    P = verts_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    W = spine_w(y)
    far = np.abs(x) - w_at(y) * 0.8
    f = smooth(0.0, 0.25, far) * smooth(C0 - 0.2, C0 - 0.4, z) * smooth(-2.25, -2.08, y) * smooth(-1.2, -1.45, y)
    bh = np.linalg.norm(P - np.array(BH), axis=1)
    b = smooth(0.16, 0.06, bh) * (z > TOP_BH - 0.1)
    for k in W:
        W[k] = W[k] * (1 - f) * (1 - b)
    W["Fin_L"] = f * (x > 0)
    W["Fin_R"] = f * (x < 0)
    W["Blowhole"] = b
    o.vertex_groups.clear()
    for n, w in W.items():
        g = o.vertex_groups.new(name=n)
        for i in np.nonzero(w > 1e-3)[0]:
            g.add([int(i)], float(w[i]), "REPLACE")
    o.parent = arm
    m = o.modifiers.new("Armature", "ARMATURE")
    m.object = arm


weigh(body_lo)
parts = [body_lo]
rigid = [(t, bn) for t, bn in teeth] + [(jaw_lo, "Jaw"), (eyes[0], "Eye_L"), (eyes[1], "Eye_R")]
for o, bn in rigid:
    skin_rigid(o, arm, bn)
    select_only(o)
    bpy.ops.object.shade_smooth()
    parts.append(o)
lo = join(parts, NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.003)
scale_uv_islands(lo, lambda c: c.y < -2.4, 1.6)  # the face gets more texels
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.04, ray=0.08)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "DolphinReal.json"), NAME, [lo], BONES,
               dict(version="a/dolphins", script="art/blender/scripts/real/dolphin.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 2) for v in lo.dimensions]))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "dolphin_lo_34.png"), (0, 0, C0), 13)
preview(os.path.join(OUT, "dolphin_lo_head.png"), (0, -3.2, C0), 3.2, direction=(-0.7, -1, 0.15))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "DolphinReal.blend"), compress=True)
tick("done")
