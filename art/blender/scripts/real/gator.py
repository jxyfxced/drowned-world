# Believable American alligator (Sunny Bay realism pass 5, v2 in realism-6, A-AI). Headless:
# v2 (realism-6): the v1 snout read as a gharial in game. Now a broad U snout ~1/6 of the body, a heavy jaw, a
# thicker body with a raised armoured back, off-white matte teeth, a grey-black hide, drier and lighter on top.
#   blender -b --factory-startup --python art/blender/scripts/real/gator.py -- <out_dir> <repo_root> [preview]
# Reference (photos of Gulf-coast / Florida alligators, Alligator mississippiensis): a broad rounded U-shaped snout,
# eyes and nostrils on top (they float with only those out of the water); armoured back of bony plates (osteoderms)
# in transverse rows, each with a raised keel, the central rows highest; a cluster of big plates behind the head;
# the tail is tall and flat side to side with a double row of upright crest scales that joins into one row; short
# sprawled legs, five toes in front, four webbed toes behind; the upper teeth show along the closed jaw; skin
# blackish olive on top, paler on the flanks, a cream belly of neat rectangular scales; wet and shiny out of water.
# Same bone names and roughly the same bone positions as the old toy gator (art/blender/scripts/quad/gator.py), so
# BONE_RIG.Profiles.Gator drives it unchanged (Jaw opens about 40 degrees on its X axis).
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
from rdetail import set_detail, attr_float
import numpy as np
from mathutils import Vector, noise as mnoise

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "Gator"
os.makedirs(OUT, exist_ok=True)
reset()
HI_VOX = 0.024
LO_TRIS = 4600
TEX = 1024

# ------------------------------------------------------------------ skeleton (L = +X, faces -Y)
TAIL = [(0, 2.6, 1.3), (0, 3.7, 1.12), (0, 4.75, 0.92), (0, 5.7, 0.74), (0, 6.5, 0.6), (0, 7.5, 0.48)]
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 1.0)),
    ("Hips", "Root", (0, 1.6, 1.4), (0, 0.0, 1.45)),
    ("Spine", "Hips", (0, 0.0, 1.45), (0, -1.6, 1.45)),
    ("Chest", "Spine", (0, -1.6, 1.45), (0, -2.8, 1.5)),
    ("Neck", "Chest", (0, -2.8, 1.5), (0, -3.6, 1.6)),
    ("Head", "Neck", (0, -3.6, 1.6), (0, -5.6, 1.55)),
    ("Jaw", "Head", (0, -3.75, 1.28), (0, -6.8, 1.15)),
]
for s, x in (("L", 1), ("R", -1)):
    BONES += [
        ("Leg_F%s_Upper" % s, "Chest", (1.1 * x, -2.2, 1.25), (2.0 * x, -2.3, 0.95)),
        ("Leg_F%s_Lower" % s, "Leg_F%s_Upper" % s, (2.0 * x, -2.3, 0.95), (2.2 * x, -2.4, 0.28)),
        ("Leg_F%s_Foot" % s, "Leg_F%s_Lower" % s, (2.2 * x, -2.4, 0.28), (2.3 * x, -3.0, 0.08)),
        ("Leg_B%s_Upper" % s, "Hips", (1.1 * x, 1.8, 1.2), (2.15 * x, 1.6, 0.95)),
        ("Leg_B%s_Lower" % s, "Leg_B%s_Upper" % s, (2.15 * x, 1.6, 0.95), (2.35 * x, 1.9, 0.28)),
        ("Leg_B%s_Foot" % s, "Leg_B%s_Lower" % s, (2.35 * x, 1.9, 0.28), (2.45 * x, 1.2, 0.08)),
    ]
for i in range(5):
    BONES.append(("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, TAIL[i], TAIL[i + 1]))

# ------------------------------------------------------------------ body (metaballs)
b = Meta("GatorBody", res=0.03)
b.ell((0, -0.2, 1.36), (1.35, 2.3, 0.62))          # barrel (v2: thicker)
b.ell((0, -0.2, 1.66), (0.85, 2.2, 0.34))          # raised armoured back
b.ell((0, -2.3, 1.4), (1.05, 0.85, 0.55))           # chest / shoulders
b.ell((0, 1.7, 1.36), (1.05, 0.85, 0.56))             # hips
b.ell((0, -3.2, 1.48), (0.8, 0.7, 0.42))            # thick neck
b.ell((0, -3.95, 1.62), (0.74, 0.6, 0.38))          # skull table
for x in (1, -1):
    b.ball((0.42 * x, -4.12, 1.95), 0.19)           # raised eye turrets
    b.ell((0.6 * x, -3.75, 1.45), (0.22, 0.35, 0.26))  # jaw muscles
b.ell((0, -4.75, 1.52), (0.74, 0.75, 0.3))          # snout (v2): broad, flat, short rounded U
b.ell((0, -5.4, 1.5), (0.68, 0.6, 0.26))
b.ell((0, -5.85, 1.49), (0.56, 0.32, 0.23))
b.ball((0, -5.95, 1.66), 0.14)                      # nostril mound
for x in (1, -1):
    b.limb([(1.0 * x, -2.2, 1.25), (2.0 * x, -2.3, 0.95), (2.2 * x, -2.4, 0.3), (2.25 * x, -2.5, 0.13)],
           [0.33, 0.24, 0.18, 0.15], step=0.06)
    b.ell((2.28 * x, -2.75, 0.08), (0.28, 0.33, 0.075))
    b.limb([(1.0 * x, 1.8, 1.15), (2.15 * x, 1.6, 0.95), (2.35 * x, 1.9, 0.32), (2.4 * x, 1.8, 0.13)],
           [0.42, 0.3, 0.2, 0.16], step=0.06)
    b.ell((2.45 * x, 1.35, 0.08), (0.3, 0.5, 0.075))
b.limb(TAIL, [0.74, 0.6, 0.46, 0.32, 0.2, 0.07], step=0.06)
body = b.to_mesh("GatorBodyMB")

j = Meta("GatorJaw", res=0.025)
j.ball((0, -3.75, 1.1), 0.42)                     # v2: a heavy jaw
j.ell((0, -4.5, 1.1), (0.72, 0.75, 0.25))
j.ell((0, -5.3, 1.12), (0.66, 0.65, 0.2))
j.ell((0, -5.85, 1.14), (0.52, 0.32, 0.17))
jaw = j.to_mesh("GatorJawMB")


# toes (with claws on the inner three), as one mesh per foot so they skin with the legs
def toes_for(foot, n, spread, L, fwd):
    out = []
    for k in range(n):
        a = math.radians(-spread / 2 + spread * k / (n - 1))
        d = Vector((math.sin(a), -math.cos(a) * fwd, 0)).normalized()
        r0 = Vector(foot) + d * 0.18
        out.append(tube("Toe", [r0, r0 + d * L * 0.5 + Vector((0, 0, 0.02)), r0 + d * L], [0.07, 0.055, 0.025], sides=6))
        if k < 3:
            c = r0 + d * L
            out.append(tube("ToeClaw", [c, c + d * 0.08, c + d * 0.13 + Vector((0, 0, -0.04))], [0.03, 0.02, 0.004], sides=4))
    return out


toes = []
for x in (1, -1):
    toes += toes_for((2.28 * x, -2.8, 0.07), 5, 110 * x, 0.32, 1)
    toes += toes_for((2.45 * x, 1.1, 0.07), 4, 70 * x, 0.38, 1)

# tail crest: a double row of upright scales that joins into one row toward the tip
crest = []
tp = np.array(TAIL)
cum = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(tp, axis=0), axis=1))])


def tail_at(t):
    s = t * cum[-1]
    i = min(int(np.searchsorted(cum, s) - 1), len(tp) - 2)
    i = max(i, 0)
    u = (s - cum[i]) / (cum[i + 1] - cum[i])
    return Vector(tp[i] + (tp[i + 1] - tp[i]) * u), [0.74, 0.6, 0.46, 0.32, 0.2, 0.07][i] * (1 - u) + [0.74, 0.6, 0.46, 0.32, 0.2, 0.07][i + 1] * u


for k in range(24):
    t = 0.04 + 0.92 * k / 23
    c, r = tail_at(t)
    h = 0.2 * (1 - t) + 0.07
    rows = (-1, 1) if t < 0.45 else (0,)
    for sx in rows:
        top = c + Vector((0.16 * sx * (1 - t / 0.45) if sx else 0, 0, r * 0.82 * (0.72 if sx else 1)))
        crest.append(tube("Crest", [top - Vector((0, 0, 0.06)), top + Vector((0, 0.02, h * 0.55)), top + Vector((0, 0.05, h))],
                          [0.09 * (1 - t * 0.5), 0.05, 0.006], sides=4))
# the nuchal plates: four big keeled plates on the neck behind the head
for sx in (-1, 1):
    for dy in (0.0, 0.32):
        c = Vector((0.2 * sx, -3.05 + dy, 1.86))
        crest.append(tube("Nuchal", [c - Vector((0, 0, 0.05)), c + Vector((0, 0, 0.06)), c + Vector((0, 0.02, 0.12))],
                          [0.13, 0.09, 0.02], sides=6))

# teeth: the upper row shows outside the closed jaw (an alligator's overbite), a few big lower ones poke up
WU = np.array([[-3.9, 0.74], [-4.6, 0.72], [-5.3, 0.66], [-5.8, 0.52], [-6.08, 0.28]])
teeth_up, teeth_lo = [], []
for sx in (1, -1):
    for k in range(13):
        yy = -4.0 - 1.98 * k / 12
        w = float(np.interp(-yy, -WU[:, 0], WU[:, 1])) - 0.05
        r = 0.035 + 0.02 * math.sin(k * 1.7) ** 2
        L = 0.14 + 0.08 * math.sin(k * 1.3 + 0.5) ** 2
        root = Vector((w * sx, yy, 1.33))
        teeth_up.append(tube("ToothU", [root, root + Vector((0.01 * sx, 0, -L * 0.6)), root + Vector((0.015 * sx, -0.01, -L))],
                             [r, r * 0.6, 0.006], sides=5))
    for yy in (-4.3, -5.0, -5.75):
        w = float(np.interp(-yy, -WU[:, 0], WU[:, 1])) - 0.12
        root = Vector((w * sx, yy, 1.22))
        teeth_lo.append(tube("ToothL", [root, root + Vector((0, 0, 0.12)), root + Vector((0, 0, 0.2))], [0.045, 0.028, 0.006], sides=5))

EYE_R = 0.1
EYES = [((0.42 * x, -4.18, 2.04), x) for x in (1, -1)]
eyes = [uv_sphere("Eye%d" % i, c, EYE_R, (12, 8)) for i, (c, x) in enumerate(EYES)]
tongue = uv_sphere("Tongue", (0, -4.7, 1.27), 1.0, (10, 5), scale=(0.46, 0.8, 0.05))
palate = uv_sphere("Palate", (0, -4.9, 1.33), 1.0, (10, 5), scale=(0.58, 1.0, 0.04))
tick("parts")


def tail_flatten(o):
    P = verts_np(o)
    P[:, 0] *= 1 - 0.38 * smooth(2.4, 4.5, P[:, 1])  # the tail is tall and flat side to side
    set_verts(o, P)


for o in [body] + crest:
    tail_flatten(o)

if MODE == "preview":
    for o in [body, jaw]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "gator_shape_34.png"), (0, 0, 1.0), 17)
    preview(os.path.join(OUT, "gator_shape_head.png"), (0, -5.0, 1.5), 4.5, direction=(-0.6, -1, 0.35))
    sys.exit(0)

body_lo = duplicate(body, NAME)
remesh(body, HI_VOX)
remesh(body_lo, 0.07, smooth_iters=2, smooth_factor=0.4)
jaw_lo = duplicate(jaw, "GatorJawLo")
remesh(jaw, HI_VOX * 0.8)
remesh(jaw_lo, 0.05, smooth_iters=1, smooth_factor=0.4)
tick("remesh")


def armour(P, N, lo=False):
    """The bony plates: transverse rows of keeled osteoderms on the back and the top of the tail, a pebbly flank,
    neat rectangular belly scales, a rough pitted head."""
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    nz = N[:, 2]
    dors = smooth(0.25, 0.6, nz) * smooth(-3.35, -3.0, y) * smooth(5.2, 4.2, y)
    fu = (x / 0.21 + 0.5) % 1.0 - 0.5
    fv = (y / 0.3) % 1.0 - 0.5
    plate = smooth(0.5, 0.36, np.abs(fu)) * smooth(0.5, 0.34, np.abs(fv))
    keel = smooth(0.16, 0.0, np.abs(fu)) * smooth(0.48, 0.05, np.abs(fv)) * smooth(0.95, 0.25, ax)
    h = dors * (0.04 * plate + 0.08 * keel)
    if lo:
        return dors * 0.05 * keel
    belly = smooth(-0.3, -0.65, nz) * smooth(-3.9, -3.5, y)
    bu = (x / 0.15) % 1.0 - 0.5
    bv = (y / 0.13) % 1.0 - 0.5
    groove = np.maximum(smooth(0.42, 0.5, np.abs(bu)), smooth(0.38, 0.5, np.abs(bv)))
    h -= belly * 0.01 * groove
    return h, dors, plate, keel, belly, groove


P = verts_np(body)
N = normals_np(body)
h, dors, plate, keel, belly, groove = armour(P, N)
peb = np.empty(len(P))
for i, p in enumerate(P):
    peb[i] = mnoise.noise(Vector(p) * 7.0, noise_basis="VORONOI_F2F1")
flank = (1 - dors) * (1 - belly)
h += flank * 0.016 * np.clip(peb * 2.5, 0, 1)
head = smooth(-3.4, -3.7, P[:, 1])
h += head * 0.006 * noise3(P, 18.0)
displace(body, h)
Pl = verts_np(body_lo)
displace(body_lo, armour(Pl, normals_np(body_lo), lo=True))  # the keels break the low-poly outline a little
tick("armour")

# ================================================================== colour + roughness
TOP = srgb((70, 72, 66))     # v2: grey-black hide, a little lighter and drier on top in the sun
SIDE = srgb((38, 40, 37))
CREAM = srgb((190, 184, 162))
KEEL = srgb((92, 92, 84))
ALGAE = srgb((58, 72, 42))
MUD = srgb((70, 60, 48))
MOUTH = srgb((168, 132, 118))  # v2: dim pinkish gums, not a bright cream strip


def skin(o, P=None, N=None):
    P = verts_np(o) if P is None else P
    N = normals_np(o) if N is None else N
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    nz = N[:, 2]
    n1 = noise3(P, 0.9, octaves=3)
    n2 = noise3(P + 4.4, 3.5, octaves=2)
    c = mix(SIDE, TOP, smooth(-0.2, 0.55, nz + 0.15 * n1))
    c = mix(c, CREAM, smooth(-0.35, -0.7, nz + 0.12 * n1))
    # faint pale crossbands on the tail and flanks (left from its youth)
    band = smooth(0.55, 0.85, np.sin(y * 2.3 + 0.5 * n1)) * smooth(-0.3, 0.3, y) * smooth(0.7, -0.2, nz) * smooth(-0.6, 0.1, nz)
    c = mix(c, SIDE * 1.35, band * 0.6)
    _, dors, plate, keel, belly, groove = armour(P, N)
    c = mix(c, KEEL, keel * dors * 0.7)
    c = c * (1 - 0.35 * dors[:, None] * (1 - plate)[:, None]) * (1 - 0.25 * belly[:, None] * groove[:, None])
    c = mix(c, ALGAE, np.clip(n2 - 0.45, 0, 1) * 1.4 * smooth(0.2, 0.6, nz) * 0.5)  # a little algae on the back
    c = mix(c, MUD, smooth(0.45, 0.2, z) * 0.6)
    c = c * (1 + 0.06 * noise3(P, 9.0)[:, None])
    rough = 0.46 + 0.2 * smooth(0.0, 0.7, nz) + 0.08 * n2 + 0.1 * belly - 0.12 * smooth(-4.4, -5.0, y)  # v2: dry top, wet sides
    return np.clip(c, 0, 1), np.clip(rough, 0.35, 1)


col, rough = skin(body)
paint(body, "Col", col)
paint(body, "Rough", np.repeat(rough[:, None], 3, 1))
Pj, Nj = verts_np(jaw), normals_np(jaw)
jc, jr = skin(jaw)
mouth = smooth(0.3, 0.6, Nj[:, 2]) * smooth(1.22, 1.26, Pj[:, 2])
jc = mix(jc, MOUTH, mouth)
jr = np.where(mouth > 0.5, 0.5, jr)
paint(jaw, "Col", jc)
paint(jaw, "Rough", np.repeat(jr[:, None], 3, 1))
for o in (body, jaw):
    attr_float(o, "ScaleMix", np.full(len(o.data.vertices), 1.0))
    set_detail(o, "scales", big=20.0, fine=55.0, crease_dark=0.55, sheen=0.05, grime=(0.02, 0.025, 0.012), bump=0.9,
               dist=0.012)
his = [body, jaw]
for o in toes:
    hh = hi_copy(o, 1)
    paint_flat(hh, (40, 40, 32) if "Claw" not in o.name else (54, 48, 40), 0.4)
    his.append(hh)
for o in crest:
    hh = hi_copy(o, 1)
    Pc = verts_np(hh)
    paint(hh, "Col", np.clip(np.tile(TOP, (len(Pc), 1)) * (1 + 0.5 * smooth(0.0, 0.25, Pc[:, 2] - Pc[:, 2].min())[:, None]), 0, 1))
    paint(hh, "Rough", np.full((len(Pc), 3), 0.45))
    set_detail(hh, "scales", big=30.0, fine=80.0, crease_dark=0.6, sheen=0.15, bump=0.6, dist=0.006)
    attr_float(hh, "ScaleMix", np.full(len(hh.data.vertices), 1.0))
    his.append(hh)
for o in teeth_up + teeth_lo:
    hh = hi_copy(o, 1)
    Pt = verts_np(hh)
    tipd = np.abs(Pt[:, 2] - (1.33 if o in teeth_up else 1.22))
    paint(hh, "Col", mix(np.tile(srgb((170, 160, 138)), (len(Pt), 1)), srgb((214, 210, 196)), smooth(0.03, 0.12, tipd)))
    paint(hh, "Rough", np.full((len(Pt), 3), 0.5))  # v2: off-white, matte (v1 read as glowing yellow)
    his.append(hh)
for i, (c, sx) in enumerate(EYES):  # yellow-green iris, a vertical slit pupil
    hh = hi_copy(eyes[i], 2)
    eye_paint(hh, c, (0.7 * sx, -0.8, 0.35), iris=(176, 150, 60), ring=(110, 86, 36), sclera=(60, 54, 30), iris_cos=0.35,
              slit=0.18, pupil_cos=0.6)
    his.append(hh)
for o, rgb, r in ((tongue, (222, 196, 150), 0.25), (palate, (230, 208, 166), 0.3)):
    hh = hi_copy(o, 2)
    paint_flat(hh, rgb, r)
    set_detail(hh, "flesh", scale=120.0)
    his.append(hh)
tick("paint")

decimate(body_lo, LO_TRIS)
decimate(jaw_lo, 420)
toe_lo = join(toes, "GatorToes")
crest_lo = join(crest, "GatorCrest")
arm = armature(NAME, BONES)
body_all = join([body_lo, toe_lo, crest_lo], NAME)
skin_auto(body_all, arm, exclude=("Root", "Jaw"))
up_lo = join(teeth_up, "GatorTeethU")
dn_lo = join(teeth_lo, "GatorTeethL")
for o, bn in ((jaw_lo, "Jaw"), (tongue, "Jaw"), (dn_lo, "Jaw"), (up_lo, "Head"), (palate, "Head"),
              (eyes[0], "Head"), (eyes[1], "Head")):
    skin_rigid(o, arm, bn)
    select_only(o)
    bpy.ops.object.shade_smooth()
lo = join([body_all, jaw_lo, tongue, dn_lo, up_lo, palate, eyes[0], eyes[1]], NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.004)
scale_uv_islands(lo, lambda c: c.y < -3.6 or (c.z > 1.6 and abs(c.x) < 1.0 and c.y < 3.0), 1.6)  # head + back plates
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 1536, ext=0.06, ray=0.14)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "GatorReal.json"), NAME, [lo], BONES,
               dict(version="realism-6 (v2)", script="art/blender/scripts/real/gator.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 2) for v in lo.dimensions]))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "gator_lo_34.png"), (0, 0, 1.0), 17)
preview(os.path.join(OUT, "gator_lo_head.png"), (0, -5.0, 1.5), 4.5, direction=(-0.6, -1, 0.35))
preview(os.path.join(OUT, "gator_lo_back.png"), (0, 0.5, 1.4), 6.0, direction=(0.3, 0.5, 1.0))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "GatorReal.blend"), compress=True)
tick("done")
