# The alien crew (Sunny Bay enemies, realism-6, A-AI; story.md "Specimen X" and the saucer nights). Believable, kid-safe,
# not toy-like: a slim grey visitor about as tall as a 10-year-old, a large smooth cranium (not cartoon-huge), big
# glossy black almond eyes, two nostril slits, a small lipless mouth, a long neck, thin arms with three long fingers and
# a thumb, a fitted silver-teal work suit with seams and a glowing belt, soft boots, and a slim ray tool holstered on
# the hip. Skin: grey-green, faintly mottled, a little moist, paler at the throat and palms. Faces -Y, left = +X.
#   blender -b --factory-startup --python art/blender/scripts/real/alien.py -- <out_dir> <repo_root> [preview]
# Bones (BoneRig biped names; ranim.py drives them): Root, Hips, Spine, Chest, Neck, Head, Jaw, Arm_L/R_Upper/Lower/Hand,
# Leg_L/R_Upper/Lower/Foot. About 7k tris.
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
NAME = "Alien"
os.makedirs(OUT, exist_ok=True)
reset()
rng = np.random.default_rng(7)
TEX = 1024

BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 0.3)),
    ("Hips", "Root", (0, 0, 0.78), (0, 0, 0.9)),
    ("Spine", "Hips", (0, 0, 0.9), (0, 0, 1.04)),
    ("Chest", "Spine", (0, 0, 1.04), (0, 0, 1.18)),
    ("Neck", "Chest", (0, 0, 1.18), (0, -0.01, 1.3)),
    ("Head", "Neck", (0, -0.01, 1.3), (0, -0.02, 1.62)),
    ("Jaw", "Head", (0, -0.04, 1.32), (0, -0.12, 1.3)),
]
for s, x in (("L", 1), ("R", -1)):
    BONES += [
        ("Arm_%s_Upper" % s, "Chest", (0.17 * x, 0, 1.14), (0.22 * x, 0.01, 0.9)),
        ("Arm_%s_Lower" % s, "Arm_%s_Upper" % s, (0.22 * x, 0.01, 0.9), (0.24 * x, -0.03, 0.66)),
        ("Arm_%s_Hand" % s, "Arm_%s_Lower" % s, (0.24 * x, -0.03, 0.66), (0.245 * x, -0.04, 0.5)),
        ("Leg_%s_Upper" % s, "Hips", (0.085 * x, 0, 0.78), (0.09 * x, 0.0, 0.42)),
        ("Leg_%s_Lower" % s, "Leg_%s_Upper" % s, (0.09 * x, 0.0, 0.42), (0.09 * x, 0.02, 0.07)),
        ("Leg_%s_Foot" % s, "Leg_%s_Lower" % s, (0.09 * x, 0.02, 0.07), (0.09 * x, -0.12, 0.03)),
    ]
BM = {n: (Vector(h), Vector(t)) for n, p, h, t in BONES}

# ------------------------------------------------------------------ head + neck (skin)
hd = Meta("AlienHead", res=0.006)
hd.ell((0, 0.01, 1.47), (0.115, 0.13, 0.13))       # cranium (big but believable)
hd.ell((0, -0.02, 1.53), (0.105, 0.115, 0.09))      # dome top
hd.ell((0, -0.07, 1.38), (0.075, 0.07, 0.08))       # face / cheekbones
hd.ell((0, -0.085, 1.31), (0.04, 0.04, 0.04))       # small chin
hd.limb([(0, 0, 1.18), (0, -0.01, 1.26), (0, -0.03, 1.34)], [0.035, 0.03, 0.04], step=0.006)  # long thin neck
for x in (1, -1):
    hd.ball((0.06 * x, -0.105, 1.425), 0.022)      # brow above each eye socket (soft)
head = hd.to_mesh("AlienHeadMB")
# eye sockets: push the face in a little where the eyes sit so the eyes nest
P = verts_np(head)
for x in (1, -1):
    c = np.array([0.055 * x, -0.12, 1.395])
    d = np.linalg.norm((P - c) / np.array([1.0, 0.8, 1.4]), axis=1)
    P[:, 1] += 0.018 * smooth(0.055, 0.0, d)
set_verts(head, P)

# ------------------------------------------------------------------ body under the suit (skin shows at hands only)
bd = Meta("AlienBody", res=0.008)
bd.ell((0, 0, 1.08), (0.15, 0.085, 0.13))           # narrow chest
bd.ell((0, 0, 0.92), (0.12, 0.075, 0.1))            # waist
bd.ell((0, 0, 0.8), (0.13, 0.08, 0.07))             # hips
for s, x in (("L", 1), ("R", -1)):
    bd.ball((0.15 * x, 0, 1.13), 0.05)              # shoulders
    u, l, h = BM["Arm_%s_Upper" % s], BM["Arm_%s_Lower" % s], BM["Arm_%s_Hand" % s]
    bd.limb([u[0], u[1]], [0.04, 0.032], step=0.006)
    bd.limb([l[0], l[1]], [0.032, 0.026], step=0.006)
    lu, ll, lf = BM["Leg_%s_Upper" % s], BM["Leg_%s_Lower" % s], BM["Leg_%s_Foot" % s]
    bd.limb([lu[0], lu[1]], [0.058, 0.042], step=0.007)
    bd.limb([ll[0], ll[1]], [0.04, 0.032], step=0.007)
    bd.ell(lf[0] + Vector((0, -0.05, -0.02)), (0.04, 0.085, 0.035))   # soft boot
suit = bd.to_mesh("AlienSuitMB")

# hands: palm + three long fingers + thumb (skin)
hands = []
for s, x in (("L", 1), ("R", -1)):
    h0 = BM["Arm_%s_Hand" % s][0]
    hm = Meta("Hand" + s, res=0.004)
    hm.ell(h0 + Vector((0, -0.005, -0.04)), (0.018, 0.03, 0.04))
    for k, dx in enumerate((-0.014, 0.0, 0.014)):
        base = h0 + Vector((dx * x * 0.6, -0.01 + dx, -0.075))
        hm.limb([base, base + Vector((0, -0.006, -0.05)), base + Vector((0, -0.012, -0.095 - 0.01 * (k == 1)))], [0.007, 0.006, 0.0045], step=0.003)
        hm.ball(base + Vector((0, -0.012, -0.098 - 0.01 * (k == 1))), 0.007)  # soft finger pads
    tb = h0 + Vector((-0.015 * x, -0.025, -0.045))
    hm.limb([tb, tb + Vector((-0.01 * x, -0.02, -0.03))], [0.007, 0.005], step=0.003)
    hands.append((hm.to_mesh("Hand" + s + "MB"), s))

# eyes: big glossy black almonds, set in the sockets, tilted up at the outer corner
eyes = []
for x in (1, -1):
    e = uv_sphere("Eye", (0.055 * x, -0.112, 1.398), 1.0, (20, 14))
    P = verts_np(e) - np.array([0.055 * x, -0.112, 1.398])
    P *= np.array([0.042, 0.014, 0.026])
    ang = math.radians(22) * x
    R = np.array([[math.cos(ang), 0, -math.sin(ang)], [0, 1, 0], [math.sin(ang), 0, math.cos(ang)]])
    P = P @ R.T
    set_verts(e, P + np.array([0.055 * x, -0.112, 1.398]))
    eyes.append(e)
# suit gear: collar ring, belt with a glowing strip, a holster and the ray tool, shoulder seams
gear = []
collar = tube("Collar", [(0.05 * math.cos(a), -0.005 + 0.045 * math.sin(a), 1.2) for a in np.linspace(0, 2 * math.pi, 17)], [0.012] * 17, sides=6)
belt = tube("Belt", [(0.128 * math.cos(a), 0.078 * math.sin(a), 0.86) for a in np.linspace(0, 2 * math.pi, 25)], [0.014] * 25, sides=6)
glowb = tube("BeltGlow", [(0.131 * math.cos(a), 0.081 * math.sin(a), 0.86) for a in np.linspace(-2.2, -0.9, 9)], [0.006] * 9, sides=5)
holster = tube("Holster", [(-0.14, 0.0, 0.84), (-0.145, 0.0, 0.74)], [0.022, 0.02], sides=8)
tool = tube("RayTool", [(-0.15, -0.01, 0.85), (-0.15, -0.012, 0.92)], [0.012, 0.009], sides=8)
tip = uv_sphere("RayTip", (-0.15, -0.012, 0.925), 0.011, (10, 6))
gear += [collar, belt, glowb, holster, tool, tip]
tick("parts")

if MODE == "preview":
    for o in [head, suit] + [h for h, _ in hands]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "alien_shape_34.png"), (0, 0, 0.8), 2.0)
    preview(os.path.join(OUT, "alien_shape_head.png"), (0, -0.05, 1.42), 0.5, direction=(-0.5, -1, 0.1))
    sys.exit(0)

head_lo = duplicate(head, "AlienHeadLo")
remesh(head, 0.0025)
remesh(head_lo, 0.01, smooth_iters=2, smooth_factor=0.4)
suit_lo = duplicate(suit, NAME)
remesh(suit, 0.004)
remesh(suit_lo, 0.014, smooth_iters=2, smooth_factor=0.4)
hand_lo = []
for o, s in hands:
    lo_ = duplicate(o, o.name + "Lo")
    remesh(o, 0.002)
    remesh(lo_, 0.006, smooth_iters=1, smooth_factor=0.3)
    hand_lo.append((lo_, s))
tick("remesh")

# ================================================================== colour
SKIN = srgb((150, 160, 152))    # grey-green
SKIN_D = srgb((104, 114, 110))
PALE = srgb((186, 192, 184))
SUIT = srgb((176, 184, 192))    # silver
SUIT_T = srgb((70, 150, 150))   # teal panels
his = []

P = verts_np(head)
N = normals_np(head)
n1 = noise3(P, 18.0, octaves=3)
n2 = noise3(P, 60.0, octaves=2)
c = mix(SKIN, SKIN_D, smooth(0.25, 0.7, n1) * 0.5 + smooth(0.3, 0.9, N[:, 2]) * 0.2)
c = mix(c, PALE, smooth(1.36, 1.24, P[:, 2]) * smooth(-0.2, -0.8, N[:, 1]) * 0.6)     # pale throat
c = c * (1 + 0.05 * n2[:, None])
# nostril slits and the mouth line: thin darker marks
for x in (1, -1):
    d = np.linalg.norm((P - np.array([0.012 * x, -0.142, 1.36])) / np.array([0.5, 1.0, 1.6]), axis=1)
    c = mix(c, srgb((60, 66, 64)), smooth(0.008, 0.002, d)[:, None] * np.ones((1, 3)) * 0.9)
mouth = smooth(0.005, 0.0, np.abs(P[:, 2] - 1.33)) * smooth(0.03, 0.02, np.abs(P[:, 0])) * smooth(-0.1, -0.13, P[:, 1])
c = mix(c, srgb((84, 80, 82)), mouth * 0.9)
paint(head, "Col", np.clip(c, 0, 1))
paint(head, "Rough", np.repeat(np.clip(0.42 + 0.1 * n1, 0.25, 0.7)[:, None], 3, 1))
set_detail(head, "skin", pores=900.0, wrinkle=160.0, wk=0.05, bump=0.25, dist=0.001)
his.append(head)

P = verts_np(suit)
N = normals_np(suit)
panel = (smooth(0.02, 0.0, np.abs(np.abs(P[:, 0]) - 0.07)) * smooth(0.75, 0.8, P[:, 2]) * smooth(1.18, 1.1, P[:, 2]))
seams = smooth(0.004, 0.0, np.abs(P[:, 0])) + smooth(0.004, 0.0, np.abs(P[:, 2] - 0.42))
c = mix(SUIT, SUIT_T, smooth(0.95, 0.9, P[:, 2]) * smooth(0.6, 0.66, P[:, 2]) * 0.0 + panel * 0.9)
c = mix(c, srgb((150, 154, 160)), np.clip(seams, 0, 1) * 0.6)
c = mix(c, srgb((70, 74, 80)), smooth(0.12, 0.06, P[:, 2]) * 0.8)    # dark boots
c = c * (1 + 0.04 * noise3(P, 30.0, octaves=2)[:, None])
paint(suit, "Col", np.clip(c, 0, 1))
paint(suit, "Rough", np.full((len(P), 3), 0.38))
set_detail(suit, "cloth", weave=1500.0, dist=0.0008, tint=(0.0, 0.0, 0.0))
his.append(suit)

for o, s in hands:
    P = verts_np(o)
    c = mix(np.tile(SKIN, (len(P), 1)), PALE, 0.35)
    paint(o, "Col", c)
    paint(o, "Rough", np.full((len(P), 3), 0.45))
    set_detail(o, "skin", pores=1200.0, wrinkle=260.0, wk=0.08, bump=0.25, dist=0.0008)
    his.append(o)


def flat(objs, rgb, r, kind=None, **kp):
    for o in objs:
        hh = hi_copy(o, 1)
        paint_flat(hh, rgb, r)
        if kind:
            set_detail(hh, kind, **kp)
        his.append(hh)


for e in eyes:  # glossy black with a soft dark-blue depth
    hh = hi_copy(e, 1)
    P = verts_np(hh)
    paint(hh, "Col", mix(np.tile(srgb((8, 10, 16)), (len(P), 1)), srgb((20, 34, 60)), 0.3))
    paint(hh, "Rough", np.full((len(P), 3), 0.04))
    his.append(hh)
flat([collar, belt, holster], (90, 96, 106), 0.35)
flat([glowb, tip], (80, 230, 210), 0.3)
flat([tool], (150, 156, 166), 0.25)
tick("paint")

decimate(suit_lo, 3200)
decimate(head_lo, 2200)
arm = armature(NAME, BONES)
skin_auto(suit_lo, arm, exclude=("Root", "Jaw", "Head"))
skin_auto(head_lo, arm, exclude=tuple(n for n, p, h, t in BONES if n not in ("Neck", "Head", "Chest")))
parts = [suit_lo, head_lo]
for o, s in hand_lo:
    decimate(o, 500)
    skin_rigid(o, arm, "Arm_%s_Hand" % s)
    parts.append(o)
for o, bn in [(eyes[0], "Head"), (eyes[1], "Head"), (collar, "Neck"), (belt, "Hips"), (glowb, "Hips"), (holster, "Hips"),
              (tool, "Hips"), (tip, "Hips")]:
    skin_rigid(o, arm, bn)
    select_only(o)
    bpy.ops.object.shade_smooth()
    parts.append(o)
lo = join(parts, NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.003)
scale_uv_islands(lo, lambda c: c.z > 1.25, 1.8)  # the head and face get more texture
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.006, ray=0.012)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "Alien.json"), NAME, [lo], BONES,
               dict(version="realism-6", script="art/blender/scripts/real/alien.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 3) for v in lo.dimensions]))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "alien_lo_34.png"), (0, 0, 0.8), 2.0)
preview(os.path.join(OUT, "alien_lo_head.png"), (0, -0.05, 1.42), 0.5, direction=(-0.5, -1, 0.1))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "AlienReal.blend"), compress=True)
tick("done")
