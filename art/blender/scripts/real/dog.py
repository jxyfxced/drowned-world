# Believable stray dog (Sunny Bay realism pass 1, A-AI, a/realism-1). Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/dog.py -- <out_dir> <repo_root> [preview]
# Reference (proportions measured from side-view photos of medium mixed-breed / lab-shepherd strays, AKC breed
# standards): height at withers ~= body length (point of shoulder -> buttock) / 1.1; chest depth ~= half the withers
# height (elbow level); clear tuck-up at the loin; neck at ~45 deg; head ~= 0.43 x withers height, muzzle ~= 45% of
# the head, a visible stop; front legs straight columns under the shoulder, elbow behind the chest; hind leg angled
# (thigh forward to the stifle, back to the hock, hock ~ 1/4 of the height); tail hangs to about the hock.
# Kid-friendly tweaks only: eyes ~15% bigger, soft rounded teeth hidden, a warm fawn coat.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
from rdetail import set_detail, attr_float, attr_vec  # pass 2: per-pixel fur
from mathutils import kdtree
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "Dog"
os.makedirs(OUT, exist_ok=True)
reset()

HI_VOX = 0.014  # high poly detail (studs)
LO_TRIS = 4300  # body budget (dog: 3000-6000 in all, research pass 2)
TEX = 1024  # pass 2: 1024 (strands); a 512 set is saved beside it (Dog_*_512.png)

# ------------------------------------------------------------------ skeleton (Blender coords, faces -Y)
FX, BX = 0.205, 0.215  # front / hind leg spread
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 0.5)),
    ("Hips", "Root", (0, 0.85, 1.95), (0, 0.2, 1.98)),
    ("Spine", "Hips", (0, 0.2, 1.98), (0, -0.45, 2.02)),
    ("Chest", "Spine", (0, -0.45, 2.02), (0, -0.95, 2.05)),
    ("Neck", "Chest", (0, -0.95, 2.05), (0, -1.45, 2.55)),
    ("Head", "Neck", (0, -1.5, 2.62), (0, -1.95, 2.66)),  # points forward (a straight-up head bone imported tilted)
    ("Jaw", "Head", (0, -1.76, 2.5), (0, -2.26, 2.44)),
    ("Ear_L", "Head", (0.22, -1.58, 2.86), (0.3, -1.64, 2.5)),
    ("Ear_R", "Head", (-0.22, -1.58, 2.86), (-0.3, -1.64, 2.5)),
    ("Lid_L", "Head", (0.122, -1.925, 2.755), (0.122, -2.0, 2.755)),
    ("Lid_R", "Head", (-0.122, -1.925, 2.755), (-0.122, -2.0, 2.755)),
]
for s, x in (("L", 1), ("R", -1)):
    BONES += [
        ("Leg_F%s_Upper" % s, "Chest", (FX * x, -0.86, 1.62), (FX * x, -0.93, 1.06)),
        ("Leg_F%s_Lower" % s, "Leg_F%s_Upper" % s, (FX * x, -0.93, 1.06), (FX * x, -0.97, 0.3)),
        ("Leg_F%s_Foot" % s, "Leg_F%s_Lower" % s, (FX * x, -0.97, 0.3), (FX * x, -1.14, 0.06)),
        ("Leg_B%s_Upper" % s, "Hips", (BX * x, 0.92, 1.78), (BX * x, 0.68, 1.14)),
        ("Leg_B%s_Lower" % s, "Leg_B%s_Upper" % s, (BX * x, 0.68, 1.14), (BX * x, 1.1, 0.5)),
        ("Leg_B%s_Foot" % s, "Leg_B%s_Lower" % s, (BX * x, 1.1, 0.5), (BX * x, 1.02, 0.06)),
    ]
TAIL = [(0, 1.22, 2.1), (0, 1.52, 2.02), (0, 1.76, 1.8), (0, 1.9, 1.48), (0, 1.95, 1.16)]
for i in range(4):
    BONES.append(("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, TAIL[i], TAIL[i + 1]))

# ------------------------------------------------------------------ body: one smooth skin (metaballs)
b = Meta("DogBody", res=0.018)
# torso
b.ell((0, -0.5, 1.66), (0.37, 0.62, 0.58))         # ribcage: deep chest, bottom ~1.08 (elbow level)
b.ell((0, -0.86, 2.0), (0.29, 0.3, 0.3))           # withers / shoulder blades
b.ball((0, -1.1, 1.62), 0.31)                      # prosternum (front of chest)
b.ell((0, 0.32, 1.86), (0.28, 0.5, 0.3))           # loin: tuck-up under it
b.ell((0, 0.92, 1.95), (0.29, 0.36, 0.29))         # croup / pelvis
for x in (1, -1):
    b.ell((0.21 * x, 0.88, 1.56), (0.17, 0.36, 0.42), rot=(-12, 0, 0))  # thigh muscle
    b.ell((0.21 * x, -0.84, 1.56), (0.16, 0.26, 0.4), rot=(18, 0, 0))  # shoulder + upper arm
    # front leg: elbow, forearm, wrist, pastern, paw
    b.limb([(FX * x, -0.9, 1.3), (FX * x, -0.94, 1.02), (FX * x, -0.96, 0.62), (FX * x, -0.97, 0.3),
            (FX * x, -1.02, 0.15)], [0.165, 0.14, 0.118, 0.1, 0.1], step=0.05)
    b.ell((FX * x, -1.09, 0.08), (0.125, 0.16, 0.085))   # paw: round, toes ahead
    # hind leg: thigh, stifle, gaskin, hock, metatarsus, paw
    b.limb([(BX * x, 0.86, 1.45), (BX * x, 0.7, 1.12), (BX * x, 0.88, 0.82), (BX * x, 1.1, 0.5),
            (BX * x, 1.06, 0.15)], [0.2, 0.15, 0.115, 0.095, 0.095], step=0.05)
    b.ell((BX * x, 0.99, 0.08), (0.12, 0.155, 0.082))
# neck + ruff
b.caps((0, -0.98, 2.0), (0, -1.45, 2.52), 0.24)
b.ell((0, -1.18, 2.12), (0.27, 0.26, 0.33), rot=(-30, 0, 0))
# head (upper): cranium, cheeks, stop, muzzle, nose
b.ell((0, -1.66, 2.7), (0.235, 0.28, 0.22))       # broad skull
b.ell((0, -1.6, 2.83), (0.09, 0.2, 0.08))          # occipital ridge, a low crest
for x in (1, -1):
    b.ball((0.14 * x, -1.84, 2.62), 0.14)          # cheek / zygomatic arch
    b.ell((0.085 * x, -1.9, 2.83), (0.06, 0.05, 0.035))  # brow, low
    b.ell((0.065 * x, -2.08, 2.53), (0.075, 0.21, 0.075))  # upper lip (flews)
b.ell((0, -2.06, 2.61), (0.145, 0.27, 0.125))      # muzzle: wide, blunt
b.ell((0, -2.29, 2.665), (0.07, 0.045, 0.05))      # nose leather
# ears: soft drop ears hanging flat on the sides of the skull
for x in (1, -1):
    b.ell((0.265 * x, -1.6, 2.68), (0.035, 0.15, 0.21), rot=(10, -16 * x, 0), stiff=1.3)
# tail: tapering
b.limb(TAIL, [0.1, 0.088, 0.075, 0.06, 0.04], step=0.05)
body = b.to_mesh("DogBodyMB")

j = Meta("DogJaw", res=0.014)
j.ell((0, -2.02, 2.465), (0.105, 0.25, 0.058))
j.ball((0, -1.82, 2.48), 0.085)
jaw = j.to_mesh("DogJawMB")
tick("metaballs")

# eyes, lids, mouth inside: plain meshes
def uv_sphere(name, loc, r, seg=(20, 12), scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg[0], v_segments=seg[1], radius=r)
    for v in bm.verts:
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2])) + Vector(loc)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for p in me.polygons:
        p.use_smooth = True
    return o

EYE_R = 0.052
EYES = [((0.122 * x, -1.925, 2.755), x) for x in (1, -1)]
eyes = [uv_sphere("Eye%d" % i, c, EYE_R, (16, 10)) for i, (c, x) in enumerate(EYES)]
# upper lids: a cap of a slightly larger sphere over the top of each eye (open = only the top third covered)
lids = []
for i, (c, x) in enumerate(EYES):
    o = uv_sphere("Lid%d" % i, c, EYE_R * 1.12, (16, 10))
    bm = bmesh.new()
    bm.from_mesh(o.data)
    kill = [v for v in bm.verts if (v.co - Vector(c)).z < EYE_R * 0.74]  # open, alert eyes
    bmesh.ops.delete(bm, geom=kill, context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    lids.append(o)
tongue = uv_sphere("Tongue", (0, -2.02, 2.5), 1.0, (12, 6), scale=(0.078, 0.2, 0.028))
palate = uv_sphere("Palate", (0, -2.02, 2.528), 1.0, (12, 6), scale=(0.1, 0.24, 0.022))
tick("parts")

if MODE == "preview":
    for o in [body, jaw]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "dog_shape_34.png"), (0, -0.3, 1.5), 7.5)
    preview(os.path.join(OUT, "dog_shape_side.png"), (0, -0.3, 1.5), 7.5, direction=(-1, 0, 0.05), lens=50)
    preview(os.path.join(OUT, "dog_shape_head.png"), (0, -1.9, 2.65), 2.0, direction=(-0.5, -1, 0.2))
    sys.exit(0)


# ================================================================== high poly + low poly
def srgb(c):
    c = np.asarray(c, dtype=np.float64) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t, dtype=np.float64)
    if t.ndim:
        t = t[..., None]
    return a * (1 - t) + b * t


body_lo = duplicate(body, "Dog")
remesh(body, HI_VOX)
remesh(body_lo, 0.04, smooth_iters=2, smooth_factor=0.4)
jaw_lo = duplicate(jaw, "DogJawLo")
remesh(jaw, HI_VOX)
remesh(jaw_lo, 0.03, smooth_iters=1, smooth_factor=0.4)
tick("remesh")

# --- fur on the high poly: strands follow the coat (head -> tail on the body, down the legs, out along the tail),
# soft clumps on top; deeper on the ruff, the backs of the thighs and the tail (where real coats are longest)
P = verts_np(body)
x, y, z = P[:, 0], P[:, 1], P[:, 2]
leg = smooth(1.35, 1.05, z) * (np.abs(x) > 0.08)
tailw = smooth(1.15, 1.3, y) * smooth(2.35, 2.2, z) * (np.abs(x) < 0.14)
flow = np.zeros_like(P)
flow[:, 1] = 1.0
flow[:, 2] = -0.25
flow = mix(flow, np.array([0, 0.15, -1.0]), leg)
flow = mix(flow, np.array([0, 0.5, -0.85]), tailw)
# pass 2: the face combs back from the nose over the skull, ears hang down, the chest ruff falls down and forward
headw = smooth(-1.45, -1.62, y) * smooth(2.35, 2.5, z)
flow = mix(flow, np.array([0, 1.0, 0.12]), headw)
earw = smooth(0.22, 0.26, np.abs(x)) * smooth(-1.42, -1.5, y) * smooth(-1.8, -1.72, y) * smooth(2.4, 2.5, z)
flow = mix(flow, np.array([0, 0.15, -1.0]), earw)
chestw = smooth(-0.85, -1.05, y) * smooth(2.25, 1.95, z) * smooth(1.1, 1.3, z) * (1 - earw)
flow = mix(flow, np.array([0, -0.15, -1.0]), chestw)
flow /= np.linalg.norm(flow, axis=1)[:, None]
along = (P * flow).sum(1)
perp = P - flow * along[:, None]
q = perp * 30.0 + flow * (along * 4.0)[:, None]
strands = noise3(q, 1.0, octaves=2)
clumps = noise3(P, 7.0, octaves=2)
longfur = (smooth(-0.95, -1.25, y) * smooth(1.85, 2.2, z)  # neck ruff
           + smooth(0.75, 1.05, y) * smooth(1.1, 1.4, z) * smooth(1.9, 1.7, z)  # thigh "trousers"
           + tailw)
amp = 0.007 * strands + 0.006 * clumps + 0.01 * np.clip(longfur, 0, 1) * (0.5 + 0.5 * clumps)
head = smooth(-1.45, -1.6, y) * smooth(2.4, 2.55, z)
amp *= 1 - 0.65 * head  # short fur on the face
displace(body, amp)
tick("fur detail")

# ================================================================== colour + roughness (per vertex, high poly)
FAWN = srgb((158, 112, 72))  # a sun-faded fawn: the game grade adds saturation, keep it calm
FAWN_L = srgb((198, 158, 114))
SADDLE = srgb((104, 72, 46))
CREAM = srgb((238, 226, 204))
NOSE = srgb((34, 28, 27))
LIP = srgb((52, 36, 34))
MUD = srgb((92, 70, 50))
EAR = srgb((96, 66, 44))


def coat(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    n1 = noise3(P, 3.0, octaves=3)
    n2 = noise3(P + 7.3, 11.0, octaves=2)
    up = np.clip(N[:, 2], -1, 1)
    # countershading: the sun side darker and richer, the belly paler
    c = mix(FAWN_L, FAWN, smooth(-0.3, 0.6, up))
    c = mix(c, SADDLE, smooth(0.45, 0.95, up) * smooth(1.85, 2.15, z) * smooth(-1.1, -0.7, y) * smooth(1.35, 1.0, y)
            * np.clip(0.75 + 0.5 * n1, 0, 1))
    # white blaze on the chest and belly, cream muzzle, white socks (front two + back left: not symmetric)
    edge = 0.06 * n2
    blaze = smooth(-0.82, -1.02, y + edge) * smooth(2.25, 2.0, z + edge) * smooth(0.22, 0.12, ax + edge) * smooth(0.9, 1.2, z)
    belly = smooth(-0.35, -0.75, N[:, 2] + edge) * smooth(1.3, 0.4, y) * smooth(1.9, 1.6, z)
    muzzle = smooth(-1.98, -2.12, y + edge * 0.5) * smooth(2.4, 2.5, z)
    socks = smooth(0.3, 0.18, z + edge) * ((y < 0) | ((x > 0) & (y > 0)))
    chin = smooth(-1.7, -1.85, y) * smooth(2.58, 2.5, z) * smooth(2.1, 2.3, z)
    white = np.clip(blaze + belly + muzzle * 0.85 + socks + chin, 0, 1)
    c = mix(c, CREAM, white)
    # ears darker, tips darkest; a soft dark line round the lips; the nose leather
    ear = smooth(0.22, 0.27, ax) * smooth(-1.42, -1.5, y) * smooth(-1.8, -1.72, y) * smooth(2.4, 2.5, z)
    c = mix(c, EAR, ear * smooth(2.9, 2.55, z))
    nose = smooth(-2.25, -2.3, y) * smooth(2.58, 2.62, z) * smooth(0.11, 0.07, ax)
    lips = smooth(-1.85, -1.95, y) * smooth(2.56, 2.5, z) * smooth(2.42, 2.46, z)
    c = mix(c, LIP, np.clip(lips * 0.85, 0, 1))
    c = mix(c, NOSE, nose)
    # coat variation: clumps and warmer / cooler patches
    c = c * (1 + 0.08 * n2[:, None] + 0.05 * n1[:, None])
    # flood: wet, muddy lower legs (darker, glossier), a noisy waterline
    wl = 0.42 + 0.06 * n1
    wet = smooth(wl, wl - 0.12, z)
    c = mix(c, c * 0.62 + MUD * 0.18, wet * 0.85)
    rough = 0.86 + 0.05 * n2 - 0.32 * wet
    rough = np.where(nose > 0.5, 0.32 + 0.08 * n2, rough)
    rough = np.where(lips > 0.5, 0.45, rough)
    return np.clip(c, 0, 1), np.clip(rough, 0, 1)


col, rough = coat(body)
paint(body, "Col", col)
paint(body, "Rough", np.repeat(rough[:, None], 3, 1))
jc, jr = coat(jaw)
jc = mix(jc, srgb((70, 46, 44)), smooth(2.44, 2.5, verts_np(jaw)[:, 2]))  # inner lip line dark
paint(jaw, "Col", jc)
paint(jaw, "Rough", np.repeat(jr[:, None], 3, 1))


# ---- pass 2: per-pixel fur (rdetail): strands that follow the coat, clumps, dark roots / light tips; bare skin
# (nose leather, lips, paw pads, inner ears) gets a smoother, wetter cobbled leather instead
def hair_dir(o, f):
    N = normals_np(o)
    f = f - N * (f * N).sum(1)[:, None]
    ln = np.linalg.norm(f, axis=1)
    f = np.where(ln[:, None] > 1e-4, f / np.maximum(ln, 1e-4)[:, None], np.array([0, 1.0, 0]))
    attr_vec(o, "HairDir", f)


def bare_mask(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    nose = smooth(-2.24, -2.29, y) * smooth(2.57, 2.62, z) * smooth(0.12, 0.08, ax)
    lips = smooth(-1.85, -1.95, y) * smooth(2.56, 2.5, z) * smooth(2.42, 2.46, z)
    pads = smooth(0.06, 0.025, z) * smooth(-0.2, -0.6, N[:, 2])
    ear = smooth(0.22, 0.26, ax) * smooth(-1.42, -1.5, y) * smooth(-1.8, -1.72, y) * smooth(2.4, 2.5, z)
    inner = ear * smooth(0.0, -0.4, np.sign(x) * N[:, 0]) * smooth(2.85, 2.6, z)
    return np.clip(nose + lips + pads + inner * 0.8, 0, 1)


FUR = dict(scale=46.0, clump=9.0, root=0.74, tip=1.14, along=0.07)  # strands ~4 px wide, ~60 px long at 1024
hair_dir(body, flow)
attr_float(body, "Bare", bare_mask(body))
set_detail(body, "fur", alt="leather", alt_mask="Bare", **FUR)
hair_dir(jaw, np.tile(np.array([0, 1.0, -0.15]), (len(jaw.data.vertices), 1)))
attr_float(jaw, "Bare", bare_mask(jaw))
set_detail(jaw, "fur", alt="leather", alt_mask="Bare", **dict(FUR, scale=60.0))
tick("fur recipe")

# where the alpha fur cards go (a ragged outline), coded on the low poly before the warp: 1 chest ruff, 2 backs of the
# thighs, 3 elbows (backs of the front legs), 4 tail underside, 5 ear edges, 6 cheeks
def regions(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    r = np.zeros(len(P))
    r[(y > -1.28) & (y < -0.95) & (z > 1.5) & (z < 2.2) & (N[:, 1] < -0.35) & (ax < 0.24)] = 1
    r[(y > 0.95) & (y < 1.32) & (z > 1.05) & (z < 1.7) & (N[:, 1] > 0.35)] = 2
    r[(y > -0.98) & (y < -0.78) & (z > 0.95) & (z < 1.35) & (N[:, 1] > 0.35) & (ax > 0.1) & (ax < 0.36)] = 3
    tl = (y > 1.25) & (z < 2.25) & (z > 1.0) & (ax < 0.14) & (N[:, 2] < -0.15)
    r[tl] = 4
    ear = (ax > 0.22) & (y < -1.42) & (y > -1.8) & (z > 2.4) & (z < 2.58)
    r[ear & (N[:, 2] < 0.2)] = 5
    r[(y > -1.86) & (y < -1.68) & (z > 2.45) & (z < 2.66) & (ax > 0.17) & (np.abs(N[:, 0]) > 0.6) & ~ear] = 6
    return r


attr_float(body_lo, "Region", regions(body_lo))


def hi_copy(o, levels=2):
    h = duplicate(o, o.name + "_Hi")
    select_only(h)
    m = h.modifiers.new("Sub", "SUBSURF")
    m.levels = levels
    bpy.ops.object.modifier_apply(modifier=m.name)
    return h


his = [body, jaw]
# eyes: dark-brown iris filling most of the eye (dogs show little white), black pupil, painted catchlight
for i, (c, sx) in enumerate(EYES):
    h = hi_copy(eyes[i], 3)
    P = verts_np(h) - np.array(c)
    d = P / np.linalg.norm(P, axis=1)[:, None]
    fwd = np.array([0.32 * sx, -1.0, 0.05])
    fwd /= np.linalg.norm(fwd)
    cosang = d @ fwd
    ecol = np.tile(srgb((44, 30, 24)), (len(P), 1))
    ecol = mix(ecol, srgb((128, 74, 30)), smooth(0.62, 0.7, cosang))  # iris (amber brown)
    ecol = mix(ecol, srgb((86, 50, 22)), smooth(0.9, 0.82, cosang) * smooth(0.7, 0.8, cosang))  # iris ring
    ecol = mix(ecol, srgb((10, 8, 8)), smooth(0.86, 0.9, cosang))  # pupil
    hl = np.array([fwd[0] - 0.35, fwd[1], fwd[2] + 0.45])
    hl /= np.linalg.norm(hl)
    ecol = mix(ecol, np.array([1.0, 1.0, 1.0]), smooth(0.975, 0.99, d @ hl))  # catchlight (up-left on both eyes)
    paint(h, "Col", ecol)
    paint(h, "Rough", np.full((len(P), 3), 0.05))
    his.append(h)
for i, (c, sx) in enumerate(EYES):
    h = hi_copy(lids[i], 2)
    lc, lr = coat(h)
    P = verts_np(h) - np.array(c)
    rim = smooth(0.7 * EYE_R, 0.62 * EYE_R, P[:, 2])
    lc = mix(lc, LIP, rim)  # dark eyelid rim, like a real dog
    paint(h, "Col", lc)
    paint(h, "Rough", np.repeat(lr[:, None], 3, 1))
    hair_dir(h, np.tile(np.array([0, 1.0, 0.2]), (len(h.data.vertices), 1)))
    set_detail(h, "fur", **dict(FUR, scale=80.0))
    his.append(h)
for o, rgb, r in ((tongue, (206, 104, 112), 0.28), (palate, (150, 70, 76), 0.4)):
    h = hi_copy(o, 2)
    n = noise3(verts_np(h), 25.0)
    paint(h, "Col", np.clip(np.tile(srgb(rgb), (len(n), 1)) * (1 + 0.1 * n[:, None]), 0, 1))
    paint(h, "Rough", np.repeat((r + 0.05 * n)[:, None], 3, 1))
    set_detail(h, "flesh", scale=220.0)
    his.append(h)
tick("paint")

# ================================================================== proportions warp (coordinator review: "reads as a
# greyhound or deer"). A medium lab/pit-mix stray: legs about half the height, a longer back. Everything is modelled
# and painted in the old frame, then warped: legs shortened (z 0.15-1.35 squeezed), body + head lowered, back
# stretched. Coat masks, eyes and bones all move with it.
LEG_TOP, DROP, STRETCH = 1.35, 0.27, 0.1
HEAD_DROP, HEAD_FWD = 0.22, 0.12


def warp_np(P):
    P = np.array(P, dtype=np.float64).copy()
    # head carried lower and further forward: the neck leans ~45 deg, the head level with the back, looking ahead
    hw = smooth(-1.0, -1.55, P[:, 1]) * smooth(1.75, 2.15, P[:, 2])
    P[:, 2] -= HEAD_DROP * hw
    P[:, 1] -= HEAD_FWD * hw
    z = P[:, 2]
    k = (LEG_TOP - DROP - 0.15) / (LEG_TOP - 0.15)
    P[:, 2] = np.where(z < 0.15, z, np.where(z < LEG_TOP, 0.15 + (z - 0.15) * k, z - DROP))
    y = P[:, 1]
    P[:, 1] = np.where(y < -1.0, y - STRETCH, np.where(y > 1.0, y + STRETCH, y * (1 + STRETCH)))
    return P


def warp_v(v):
    return tuple(float(c) for c in warp_np([v])[0])


for o in set([body, jaw, body_lo, jaw_lo, tongue, palate] + eyes + lids + his):
    set_verts(o, warp_np(verts_np(o)))
BONES = [(n, par, warp_v(h), warp_v(t)) for n, par, h, t in BONES]
EYES = [(warp_v(c), sx) for c, sx in EYES]
tick("warp")

# ================================================================== low poly: decimate, rig, join, UV
decimate(body_lo, LO_TRIS)
decimate(jaw_lo, 260)
arm = armature(NAME, BONES)
skin_auto(body_lo, arm, exclude=("Root", "Jaw", "Lid_L", "Lid_R"))
for o, bn in ((jaw_lo, "Jaw"), (tongue, "Jaw"), (palate, "Head"), (eyes[0], "Head"), (eyes[1], "Head"),
              (lids[0], "Lid_L"), (lids[1], "Lid_R")):
    skin_rigid(o, arm, bn)
    select_only(o)
    bpy.ops.object.shade_smooth()
lo = join([body_lo, jaw_lo, tongue, palate, eyes[0], eyes[1], lids[0], lids[1]], NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.006)
# more texels for the eyes and the nose (what a player looks at): scale their UV islands up, then pack again
bm = bmesh.new()
bm.from_mesh(lo.data)
uvl = bm.loops.layers.uv.active
eyeset = set()
for f in bm.faces:
    cc = f.calc_center_median()
    for ec, _ in EYES:
        if (cc - Vector(ec)).length < EYE_R * 1.3:
            eyeset.add(f)
    if cc.y < -2.3 and cc.z > 2.28:
        eyeset.add(f)
for f in eyeset:
    for l in f.loops:
        l[uvl].uv *= 2.2
bm.to_mesh(lo.data)
bm.free()
select_only(lo)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
try:
    bpy.ops.uv.pack_islands(margin=0.006, rotate=True, shape_method="CONCAVE", scale=True)
except Exception:
    bpy.ops.uv.pack_islands(margin=0.006)
bpy.ops.object.mode_set(mode="OBJECT")
STRIP = 0.905  # pass 2: the top of the atlas holds the fur-tuft cells (alpha) for the cards
uvd = np.zeros(len(lo.data.loops) * 2)
lo.data.uv_layers.active.data.foreach_get("uv", uvd)
uvd = uvd.reshape(-1, 2)
uvd[:, 1] *= STRIP - 0.01
lo.data.uv_layers.active.data.foreach_set("uv", uvd.ravel())
tick("uv")

# ================================================================== bake
BAKE = 1024  # baked at 2x, saved at TEX (cleaner fur detail, no aliasing)
base = os.path.join(OUT, NAME)
nimg = bake(lo, his, "NORMAL", BAKE, base + "_Normal_full.png", samples=4, extrusion=0.05, ray=0.1)
aoimg = bake(lo, his, "AO", BAKE, base + "_AO_full.png", samples=48, extrusion=0.05, ray=0.1)
cimg = bake(lo, his, "EMIT", BAKE, base + "_Col_full.png", attr="Col", samples=2, extrusion=0.05, ray=0.1,
            colorspace="sRGB")
rimg = bake(lo, his, "EMIT", BAKE, base + "_Rough_full.png", attr="Rough", samples=2, extrusion=0.05, ray=0.1)
ao = img_np(aoimg)[:, :, :1]
colr = img_np(cimg)[:, :, :3]
colr = colr * (0.55 + 0.45 * np.clip(ao, 0, 1))  # light AO multiply (art-style realism rule)
rr = img_np(rimg)[:, :, :1]
nrm = img_np(nimg)[:, :, :3]
rr3 = np.repeat(rr, 3, 2)

# ---- pass 2: alpha fur cards along the outline. Each card is a two-sided quad rooted in the skin, combed along the
# coat, mapped to a tuft cell in the atlas strip; the cell's colour is sampled from the baked coat where the cards sit.
Hpx = colr.shape[0]
regv = np.zeros(len(lo.data.vertices))
lo.data.attributes["Region"].data.foreach_get("value", regv) if "Region" in lo.data.attributes else None
uvd = np.zeros(len(lo.data.loops) * 2)
lo.data.uv_layers.active.data.foreach_get("uv", uvd)
uvd = uvd.reshape(-1, 2)
lv = np.zeros(len(lo.data.loops), dtype=np.int64)
lo.data.loops.foreach_get("vertex_index", lv)
vuv = np.zeros((len(lo.data.vertices), 2))
vuv[lv] = uvd
Plo = verts_np(lo)
Nlo = normals_np(lo)
CARD = {1: ((0, -0.1, -1.0), 0.17, 10), 2: ((0, 0.4, -1.0), 0.15, 12), 3: ((0, 0.45, -1.0), 0.1, 6),
        4: ((0, 0.35, -1.0), 0.15, 6), 5: ((0, 0.05, -1.0), 0.08, 6), 6: ((0, 0.7, -0.55), 0.08, 4)}
NCELL = len(CARD)
alpha = np.ones((Hpx, Hpx, 1))
y0 = int(Hpx * STRIP)
alpha[y0:] = 0.0
rng = np.random.default_rng(7)
cards = []
for ci, (code, (dv, L, count)) in enumerate(sorted(CARD.items())):
    idx = np.where(np.abs(regv - code) < 0.12)[0]
    if len(idx) == 0:
        print("rlib: no verts for fur region", code)
        continue
    px = np.clip((vuv[idx] * Hpx).astype(int), 0, Hpx - 1)
    base_c = np.median(colr[px[:, 1], px[:, 0]], axis=0)
    base_c = np.clip(base_c * (1.18 if code == 4 else 1.06), 0, 1)  # undersides bake dark (AO): lift the tufts a bit
    base_r = float(np.median(rr[px[:, 1], px[:, 0], 0]))
    # draw the tuft cell: tapering strands, dark roots, light tips, a little curl
    x0, x1 = int(Hpx * ci / NCELL) + 2, int(Hpx * (ci + 1) / NCELL) - 2
    cw, ch = x1 - x0, Hpx - y0 - 4
    sx = (np.arange(cw) + 0.5) / cw
    tt = (np.arange(ch) + 0.5) / ch
    S_, T_ = np.meshgrid(sx, tt)
    a = np.zeros_like(S_)
    shade = np.zeros_like(S_)
    for k in range(22):
        xi = rng.uniform(0.2, 0.8)
        li = rng.uniform(0.5, 0.95)
        curl = rng.uniform(-0.12, 0.12)
        cx = xi + curl * T_ ** 2 + (0.5 - xi) * 0.55 * T_  # strands gather to a point (a clump)
        w = 0.03 * (1 - np.clip(T_ / li, 0, 1)) ** 0.6 + 0.004  # realism-4: thin strands with gaps between them
        s_ = np.clip(1 - np.abs(S_ - cx) / w, 0, 1) * smooth(li, li - 0.18, T_)  # each strand tapers to its tip
        a = np.maximum(a, s_)
        shade = np.maximum(shade, s_ * (0.95 + 0.2 * T_ / li) * rng.uniform(0.94, 1.06))  # light roots (boss: softer)
    # realism-4: a flame-shaped tuft (wide at the root, a point at the tip), soft at every edge: never a rectangle
    half = 0.36 * (1 - T_) ** 0.8 + 0.02
    env = smooth(half, half * 0.6, np.abs(S_ - 0.5)) * smooth(0.0, 0.2, T_)
    a = np.clip(a * 1.15, 0, 1) * env
    cell = base_c[None, None, :] * np.clip(shade, 0.92, 1.15)[:, :, None]
    colr[y0 + 2:y0 + 2 + ch, x0:x1] = np.where(a[:, :, None] > 0.02, cell, base_c[None, None, :])
    alpha[y0 + 2:y0 + 2 + ch, x0:x1, 0] = a
    nrm[y0:, x0:x1] = (0.5, 0.5, 1.0)
    rr3[y0:, x0:x1] = min(base_r + 0.05, 1.0)
    u0, u1 = (x0 + 1) / Hpx, (x1 - 1) / Hpx
    v0, v1 = (y0 + 3) / Hpx, (Hpx - 3) / Hpx
    # pick card roots: spread out over the region
    rng.shuffle(idx)
    chosen = []
    for i in idx:
        if all(np.linalg.norm(Plo[i] - Plo[j]) > 0.07 for j in chosen):
            chosen.append(i)
        if len(chosen) >= count:
            break
    for i in chosen:
        n = Nlo[i]
        d = np.array(dv, dtype=np.float64)
        d = d - n * (d @ n)
        d = d / max(np.linalg.norm(d), 1e-4)
        t = d + n * 0.45  # lifted off the coat so it breaks the outline
        t /= np.linalg.norm(t)
        b = np.cross(n, d)
        b /= max(np.linalg.norm(b), 1e-4)
        Li = L * rng.uniform(0.8, 1.15)
        w = Li * 0.7
        root = Plo[i] - t * 0.015
        q = [root - b * w / 2, root + b * w / 2, root + b * w / 2 + t * Li, root - b * w / 2 + t * Li]
        cards.append((q, (u0, u1, v0, v1), i))
print("rlib: fur cards", len(cards))
fur = None
if cards:
    import bmesh as _bm
    bmf = _bm.new()
    uvl = bmf.loops.layers.uv.new("UVMap")
    for q, (u0, u1, v0, v1), i in cards:
        for flip in (False, True):  # two-sided: a back face with its own verts
            vs = [bmf.verts.new(tuple(c)) for c in q]
            order = [0, 1, 2, 3] if not flip else [1, 0, 3, 2]
            f = bmf.faces.new([vs[o] for o in order])
            uvs = {0: (u0, v0), 1: (u1, v0), 2: (u1, v1), 3: (u0, v1)}
            for lp, o in zip(f.loops, order):
                lp[uvl].uv = uvs[o]
    mef = bpy.data.meshes.new("DogFur")
    bmf.to_mesh(mef)
    bmf.free()
    fur = bpy.data.objects.new("DogFur", mef)
    bpy.context.scene.collection.objects.link(fur)
    # weights: copied from the nearest skin vertex
    kd = kdtree.KDTree(len(Plo))
    for i, c in enumerate(Plo):
        kd.insert(c, i)
    kd.balance()
    vgs = {g.index: g.name for g in lo.vertex_groups}
    for nm in vgs.values():
        fur.vertex_groups.new(name=nm)
    for v in fur.data.vertices:
        _, j, _ = kd.find(v.co)
        for gr in lo.data.vertices[j].groups:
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
save_np(col4, base + "_Color_512.png", 512, "sRGB")
save_np(nrm, base + "_Normal_512.png", 512, "Non-Color")
save_np(rr3, base + "_Rough_512.png", 512, "Non-Color")
tick("maps")

# low poly material for the FBX (the importer's fallback texture = the colour map)
mat = bpy.data.materials.new("M_" + NAME)
mat.use_nodes = True
nt = mat.node_tree
bsdf = nt.nodes.get("Principled BSDF")
tx = nt.nodes.new("ShaderNodeTexImage")
tx.image = bpy.data.images.load(base + "_Color.png")
nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
lo.data.materials.clear()
lo.data.materials.append(mat)

# ================================================================== collar + tag (own meshes, tinted per dog kind in game)
Pn = verts_np(lo)
NC0 = Vector((0, -1.3, 2.3))
AX0 = (Vector((0, -1.45, 2.52)) - Vector((0, -0.98, 2.0))).normalized()
nc = Vector(warp_v(NC0))
nax = (Vector(warp_v(NC0 + AX0 * 0.05)) - Vector(warp_v(NC0 - AX0 * 0.05))).normalized()  # local neck direction
rel = Pn - np.array(nc)
dist_ax = rel @ np.array(nax)
ringsel = np.abs(dist_ax) < 0.03
radial = rel[ringsel] - np.outer(dist_ax[ringsel], np.array(nax))
R = float(np.percentile(np.linalg.norm(radial, axis=1), 15)) + 0.012  # snug on the neck, not on the ruff
bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=0.03, major_segments=28, minor_segments=6, location=nc)
collar = bpy.context.active_object
collar.name = collar.data.name = "Collar"
collar.rotation_euler = Vector((0, 0, 1)).rotation_difference(nax).to_euler()
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
co = verts_np(collar)
da = (co - np.array(nc)) @ np.array(nax)
set_verts(collar, co - np.outer(da * 0.45, np.array(nax)))  # a flat band, not a round tube
bpy.ops.object.shade_smooth()
cz = verts_np(collar)
lowest = Vector(cz[np.argmin(cz[:, 2] + cz[:, 1] * 0.6)])
bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.045, depth=0.012, location=lowest + Vector((0, -0.02, -0.05)))
tag = bpy.context.active_object
tag.name = tag.data.name = "CollarTag"
tag.rotation_euler = (math.radians(90), 0, 0)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.object.shade_smooth()
for o in (collar, tag):
    o.data.materials.clear()
    skin_rigid(o, arm, "Neck")
tick("collar (R=%.3f)" % R)

# ================================================================== export + manifest
lo_tris = tris_of(lo)
export_fbx([lo, collar, tag] + ([fur] if fur else []), arm, os.path.join(OUT, NAME + ".fbx"))
man = dict(
    name=NAME, version="realism-2",
    script="art/blender/scripts/real/dog.py (+ rlib.py)",
    size_studs=dict(length_nose_to_tail_tip=round(float(Pn[:, 1].max() - Pn[:, 1].min()), 2),
                    height=round(float(Pn[:, 2].max()), 2)),
    meshes=dict(Dog=lo_tris, Collar=tris_of(collar), CollarTag=tris_of(tag), DogFur=tris_of(fur) if fur else 0),
    tris_total=lo_tris + tris_of(collar) + tris_of(tag) + (tris_of(fur) if fur else 0),
    max_influences=max_influences(lo), unweighted_verts=bad,
    maps=dict(color=NAME + "_Color.png", normal=NAME + "_Normal.png (OpenGL tangent)", roughness=NAME + "_Rough.png",
              size=TEX),
    bones=[dict(name=n, parent=p, head=fbxspace(h)) for n, p, h, t in BONES],
    front="Blender -Y -> Roblox -Z (axis_forward Z, axis_up Y, FBX unit scale)",
    times_s=TIMES,
)
with open(os.path.join(REPO, "art", "blender", "DogReal.json"), "w") as f:
    json.dump(man, f, indent=1)
print("MANIFEST", json.dumps({k: man[k] for k in ("meshes", "tris_total", "max_influences", "unweighted_verts", "size_studs")}))

# preview with the baked maps on the low poly (what Roblox will show)
for h in his:
    h.hide_render = True
m2 = bpy.data.materials.new("M_Preview")
m2.use_nodes = True
nt = m2.node_tree
bs = nt.nodes.get("Principled BSDF")
t1 = nt.nodes.new("ShaderNodeTexImage"); t1.image = bpy.data.images.load(base + "_Color.png")
t2 = nt.nodes.new("ShaderNodeTexImage"); t2.image = bpy.data.images.load(base + "_Normal.png")
t2.image.colorspace_settings.name = "Non-Color"
t3 = nt.nodes.new("ShaderNodeTexImage"); t3.image = bpy.data.images.load(base + "_Rough.png")
t3.image.colorspace_settings.name = "Non-Color"
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(t1.outputs["Color"], bs.inputs["Base Color"])
nt.links.new(t2.outputs["Color"], nm.inputs["Color"])
nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
nt.links.new(t3.outputs["Color"], bs.inputs["Roughness"])
lo.data.materials.clear()
lo.data.materials.append(m2)
if fur:  # the cards cut out by the colour map's alpha
    nt.links.new(t1.outputs["Alpha"], bs.inputs["Alpha"])
    fur.data.materials.append(m2)
for o, rgb in ((collar, (0.05, 0.2, 0.8, 1)), (tag, (0.8, 0.6, 0.2, 1))):
    mc = bpy.data.materials.new("Mc")
    mc.use_nodes = True
    mc.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = rgb
    o.data.materials.append(mc)
preview(os.path.join(OUT, "dog_lo_34.png"), (0, -0.3, 1.5), 7.5)
preview(os.path.join(OUT, "dog_lo_head.png"), (0, -1.9, 2.65), 2.2, direction=(-0.6, -1, 0.25))
preview(os.path.join(OUT, "dog_lo_side.png"), (0, -0.3, 1.5), 7.5, direction=(1, 0.1, 0.1))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "DogReal.blend"), compress=True)
tick("done")
