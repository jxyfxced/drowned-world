# Believable Deepling (Sunny Bay realism pass 5, A-AI, a/realism-5). Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/deepling.py -- <out_dir> <repo_root> [preview]
# Keeps the Deepling's own idea and silhouette (art/blender/Deepling_build.py: a small fish-person with a big round
# head, big eyes, fan fins for ears, a crest and a back fin, a pale round belly, webbed three-finger hands, flipper
# feet; teal when calm, purple with red eyes when it attacks), but drops the toy look: wet amphibian skin with fine
# scales, dark mottling and a slime sheen; thin fins with bony rays and ragged edges; glossy fish eyes with a gold
# iris; a lipless mouth with needle teeth; kelp hanging off the shoulders and barnacles on the back.
# Same bone names and positions as the old Deepling, so BONE_RIG.Profiles.Deepling drives it unchanged.
# Two colour maps: Deepling_Color (calm) and Deepling_Angry (same UVs) for BlenderSkin.SetAngry.
# v3 (realism-6, brother's AI: "still a cartoon frog"): a deep-sea creature now: flatter longer head, an
# anglerfish mouth (jutting lower jaw, long fangs standing outside the lip), an angler lure on the brow, smaller
# wet eyes with a reflective (tapetum) sheen, translucent fin membranes (their own mesh DeeplingFins, cut out by the
# colour map's alpha), dark deep-water skin with glowing photophore dots.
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
NAME = "Deepling"
os.makedirs(OUT, exist_ok=True)
reset()
HI_VOX = 0.012
LO_TRIS = 3600
TEX = 1024

BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 0.6)),
    ("Hips", "Root", (0, 0.02, 1.35), (0, 0.02, 1.8)),
    ("Spine", "Hips", (0, 0.02, 1.8), (0, 0.0, 2.25)),
    ("Chest", "Spine", (0, 0.0, 2.25), (0, -0.04, 2.7)),
    ("Neck", "Chest", (0, -0.04, 2.7), (0, -0.08, 2.95)),
    ("Head", "Neck", (0, -0.08, 2.95), (0, -0.08, 4.35)),
    ("Jaw", "Head", (0, 0.15, 3.25), (0, -0.85, 3.05)),
]
for s, X in (("L", 1), ("R", -1)):
    BONES += [
        ("Fin_" + s, "Head", (0.78 * X, 0.05, 3.78), (1.45 * X, 0.25, 4.3)),
        ("UpperArm_" + s, "Chest", (0.6 * X, 0.0, 2.55), (0.92 * X, 0.02, 1.95)),
        ("LowerArm_" + s, "UpperArm_" + s, (0.92 * X, 0.02, 1.95), (1.05 * X, -0.18, 1.4)),
        ("Hand_" + s, "LowerArm_" + s, (1.05 * X, -0.18, 1.4), (1.12 * X, -0.32, 0.95)),
        ("UpperLeg_" + s, "Hips", (0.36 * X, 0.02, 1.4), (0.4 * X, 0.0, 0.78)),
        ("LowerLeg_" + s, "UpperLeg_" + s, (0.4 * X, 0.0, 0.78), (0.42 * X, 0.06, 0.24)),
        ("Foot_" + s, "LowerLeg_" + s, (0.42 * X, 0.06, 0.24), (0.46 * X, -0.5, 0.07)),
    ]
BMAP = {n: (Vector(h), Vector(t)) for n, p, h, t in BONES}

# ------------------------------------------------------------------ body (metaballs)
b = Meta("DeepBody", res=0.022)
b.ell((0, 0.04, 2.02), (0.62, 0.52, 0.82))         # torso
b.ell((0, -0.18, 1.9), (0.5, 0.36, 0.66))          # round belly
b.caps((0, 0.0, 2.55), (0, -0.06, 3.0), 0.4)        # neck
b.ell((0, -0.15, 3.65), (0.92, 0.85, 0.64))        # the big head (v3: flatter, longer)
for X in (1, -1):
    b.ell((0.44 * X, -0.52, 4.1), (0.2, 0.15, 0.1))  # brow over each eye socket
    b.ell((0.56 * X, -0.42, 3.36), (0.28, 0.3, 0.24))  # cheeks / gill area
    b.ell((0.72 * X, 0.05, 3.3), (0.06, 0.2, 0.18), neg=True)  # gill slit groove (negative)
b.ell((0, -0.6, 3.36), (0.6, 0.3, 0.18))           # upper lip / snout
for X in (1, -1):
    ua, la, hd = BMAP["UpperArm_%s" % ("L" if X > 0 else "R")], BMAP["LowerArm_%s" % ("L" if X > 0 else "R")], BMAP["Hand_%s" % ("L" if X > 0 else "R")]
    b.limb([ua[0], ua[1], la[1]], [0.18, 0.14, 0.11], step=0.04)
    ul, ll, ft = BMAP["UpperLeg_%s" % ("L" if X > 0 else "R")], BMAP["LowerLeg_%s" % ("L" if X > 0 else "R")], BMAP["Foot_%s" % ("L" if X > 0 else "R")]
    b.limb([ul[0], ul[1], ll[1]], [0.22, 0.16, 0.13], step=0.04)
    b.ell(ft[0] + Vector((0, -0.08, -0.1)), (0.15, 0.2, 0.11))
body = b.to_mesh("DeepBodyMB")

j = Meta("DeepJaw", res=0.018)
j.ell((0, -0.45, 3.1), (0.8, 0.7, 0.27))          # v3: an angler's jutting lower jaw
j.ell((0, -0.95, 3.16), (0.6, 0.26, 0.2))
jaw = j.to_mesh("DeepJawMB")


def fan(name, root, u, v, L, W, nS=7, nT=9, tip=0.85, thick=0.022):
    """A thin fin: a fan of membrane from root, length L along u, width W across v (both unit Vectors)."""
    bm = bmesh.new()
    rows = []
    for i in range(nS + 1):
        s = i / nS
        row = []
        for k in range(nT + 1):
            t = -1 + 2 * k / nT
            Ls = L * (1 - (1 - tip) * t * t)
            p = root + u * (Ls * s) + v * (W * t * (0.2 + 0.8 * math.sin(min(s, 0.9) / 0.9 * math.pi / 2)))
            row.append(bm.verts.new(p))
        rows.append(row)
    for i in range(nS):
        for k in range(nT):
            bm.faces.new([rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    uvs = np.array([(i / nS, k / nT) for i in range(nS + 1) for k in range(nT + 1)])
    select_only(o)
    m = o.modifiers.new("Sol", "SOLIDIFY")
    m.thickness = thick
    m.offset = 0
    bpy.ops.object.modifier_apply(modifier=m.name)
    return o, uvs


fins = []  # (object, bone, kind)
for s, X in (("L", 1), ("R", -1)):
    h0, t0 = BMAP["Fin_" + s]
    u = (t0 - h0).normalized()
    v = Vector((0, 0, 1)).cross(u).normalized()
    v = (v + Vector((0, 0, 0.6))).normalized()
    o, _ = fan("EarFin" + s, h0 - u * 0.1, u, v, 0.95, 0.42)
    fins.append((o, "Fin_" + s, "ear"))
    ft_h, ft_t = BMAP["Foot_" + s]
    fu = Vector((0.05 * X, -1, 0)).normalized()
    o, _ = fan("Flipper" + s, ft_h + Vector((0, -0.12, -0.17)), fu, Vector((1, 0, 0)), 0.62, 0.3, tip=0.7)
    fins.append((o, "Foot_" + s, "flip"))
o, _ = fan("Crest", Vector((0, 0.35, 4.3)), Vector((0, 0.35, 1)).normalized(), Vector((0, 1, -0.1)).normalized(), 0.5, 0.42)
fins.append((o, "Head", "crest"))
o, _ = fan("Dorsal", Vector((0, 0.5, 2.0)), Vector((0, 0.8, 0.6)).normalized(), Vector((0, -0.4, 1)).normalized(), 0.55, 0.5)
fins.append((o, "Spine", "dorsal"))

# hands: palm, three long fingers with round pads, a web between them
hands = []
for s, X in (("L", 1), ("R", -1)):
    hd = BMAP["Hand_" + s]
    hdir = (hd[1] - hd[0]).normalized()
    side = Vector((X, 0, 0))
    sd = (side * 0.75 + Vector((0, -0.65, 0))).normalized()
    flat_n = (sd - hdir * sd.dot(hdir)).normalized()
    wide = hdir.cross(flat_n).normalized()
    hm = Meta("Hand" + s, res=0.012)
    pc = hd[0] + hdir * 0.16
    hm.limb([hd[0] - hdir * 0.05, pc], [0.11, 0.1], step=0.02)
    hm.ell(pc, (0.1, 0.1, 0.06))
    tips = []
    for ang in (-28, 0, 28):
        a = math.radians(ang)
        fd = (hdir * math.cos(a) + wide * math.sin(a)).normalized()
        f0, f1 = pc + fd * 0.08, pc + fd * 0.46
        hm.limb([f0, (f0 + f1) / 2, f1], [0.055, 0.045, 0.04], step=0.015)
        hm.ball(f1 + fd * 0.02, 0.055)  # sticky toe pad
        tips.append(f1)
    hands.append((hm.to_mesh("Hand" + s), "Hand_" + s))
    # web membrane between the fingers
    o, _ = fan("Web" + s, pc + hdir * 0.05, hdir, wide, 0.38, 0.22, nS=4, nT=6, tip=0.75, thick=0.015)
    fins.append((o, "Hand_" + s, "web"))

EYE_R = 0.2  # v3: smaller, set deeper
EYES = []
for X in (1, -1):
    ed = Vector((0.32 * X, -1, 0.08)).normalized()
    EYES.append((Vector((0.42 * X, -0.8, 3.92)), X, ed))  # v3.1: on the face, not inside the flatter head
eyes = [uv_sphere("Eye%d" % i, c, EYE_R, (14, 10)) for i, (c, X, d) in enumerate(EYES)]

teeth = []
for k in range(14):
    xx = -0.42 + 0.84 * k / 13
    yy = -0.87 + 0.25 * (xx / 0.42) ** 2  # v2: forward so they hang over the lip and show
    r = 0.022 + 0.01 * (k % 2)
    root = Vector((xx, yy, 3.3))
    teeth.append((tube("Tooth", [root, root + Vector((0, 0.0, -0.1)), root + Vector((0, 0.03, -0.2 - 0.06 * (k % 2)))], [r, r * 0.5, 0.004], sides=4), "Head"))
for k in range(16):  # v3: the angler's long lower fangs, standing up in front of the upper lip, curving back
    xx = -0.62 + 1.24 * k / 15
    yy = -1.12 + 0.5 * (xx / 0.62) ** 2
    root = Vector((xx, yy, 3.28))
    L = 0.22 + 0.16 * (1 - abs(xx) / 0.62) + 0.08 * (k % 3 == 0)
    inw = Vector((-xx * 0.15, 0, 0))
    teeth.append((tube("Fang", [root, root + Vector((0, -0.02, L * 0.5)) + inw * 0.5, root + Vector((0, 0.06, L)) + inw],
                       [0.03, 0.018, 0.003], sides=5), "Jaw"))
# v3: the angler lure: a thin stalk from the brow, curving forward, with a round bait bulb
lure = tube("Lure", [Vector((0, -0.45, 4.18)), Vector((0, -0.55, 4.5)), Vector((0, -0.85, 4.68)), Vector((0, -1.12, 4.6))],
            [0.04, 0.032, 0.025, 0.02], sides=6)
bulb = uv_sphere("LureBulb", (0, -1.16, 4.52), 0.1, (10, 8))

# kelp ribbons hanging off the shoulders and the head fin, barnacles on the back
rng = np.random.default_rng(5)
kelp = []
for (x, y, z, bn) in ((0.5, 0.15, 2.72, "Chest"), (0.42, 0.3, 2.62, "Chest"), (-0.55, 0.1, 2.7, "Chest"), (0.3, 0.5, 3.9, "Head"),
                      (-0.25, 0.55, 3.7, "Head")):
    p = Vector((x, y, z))
    out = Vector((x, y * 0.5, 0)).normalized()
    pts, w = [], []
    L = rng.uniform(0.6, 1.0)
    for k in range(7):
        t = k / 6
        pts.append(p + out * (0.12 * t) + Vector((0.05 * math.sin(t * 7 + x * 5), 0.04 * math.cos(t * 5), -L * t)))
    o = tube("Kelp", pts, [0.05, 0.06, 0.06, 0.055, 0.05, 0.04, 0.015], sides=4)
    sc = verts_np(o)
    c = np.array(p)
    rel = sc - c
    rel[:, 1] *= 0.3  # flat ribbon
    set_verts(o, c + rel)
    kelp.append((o, bn))
barn = []
for (x, y, z, r) in ((0.4, 0.42, 2.5, 0.08), (0.25, 0.5, 2.32, 0.065), (0.48, 0.3, 2.25, 0.055), (-0.3, 0.48, 2.15, 0.05)):
    n = Vector((x, y - 0.02, z - 2.0)).normalized()
    base = Vector((x, y, z)) - n * 0.04
    barn.append((tube("Barnacle", [base, base + n * r * 0.7, base + n * r * 1.1], [r, r * 0.75, r * 0.45], sides=7), "Chest"))
tick("parts")

if MODE == "preview":
    for o in [body, jaw]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "deep_shape_34.png"), (0, 0, 2.3), 8)
    preview(os.path.join(OUT, "deep_shape_front.png"), (0, 0, 2.3), 8, direction=(0, -1, 0.1))
    sys.exit(0)

body_lo = duplicate(body, NAME)
remesh(body, HI_VOX)
remesh(body_lo, 0.04, smooth_iters=2, smooth_factor=0.4)
jaw_lo = duplicate(jaw, "DeepJawLo")
remesh(jaw, HI_VOX)
remesh(jaw_lo, 0.035, smooth_iters=1, smooth_factor=0.4)
hand_lo = []
for o, bn in hands:
    lo_ = duplicate(o, o.name + "Lo")
    remesh(o, 0.008)
    remesh(lo_, 0.02, smooth_iters=1, smooth_factor=0.3)
    hand_lo.append((lo_, bn))
tick("remesh")
# skin folds: a soft wrinkled neck, little bumps (tubercles) on the back and head
P = verts_np(body)
N = normals_np(body)
x, y, z = P[:, 0], P[:, 1], P[:, 2]
bumps = np.clip(noise3(P, 9.0) - 0.25, 0, 1) * smooth(-0.1, 0.4, y + 0.3 * N[:, 2])
neck = smooth(2.55, 2.7, z) * smooth(3.05, 2.9, z) * np.sin(z * 70) ** 2
displace(body, 0.012 * bumps - 0.006 * neck)
tick("skin detail")

# ================================================================== colour: calm + angry (same UVs)
PAL = dict(
    # v2: less saturated, like a real fish/amphibian (sea-green back, olive sides, pale grey-cream belly)
    # v3: deep water: dark blue-green back, grey-green sides, dull pale belly, glowing photophore dots
    calm=dict(back=(30, 54, 58), spot=(12, 26, 28), side=(58, 84, 84), belly=(156, 164, 152), fin=(150, 112, 104),
              ray=(70, 40, 38), edge=(190, 160, 150), iris=(120, 96, 40), ring=(40, 30, 14), photo=(170, 230, 220)),
    angry=dict(back=(58, 30, 70), spot=(24, 10, 34), side=(96, 60, 110), belly=(176, 150, 180), fin=(160, 60, 90),
               ray=(80, 16, 40), edge=(220, 120, 150), iris=(206, 30, 24), ring=(86, 10, 10), photo=(255, 120, 110)),
)


def skin(o, pal):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n1 = noise3(P, 2.2, octaves=3)
    sp = noise3(P + 5.0, 5.5, octaves=2)
    back = smooth(-0.3, 0.5, N[:, 1] * 0.7 + N[:, 2] * 0.5 + 0.2 * n1)
    c = mix(srgb(pal["side"]), srgb(pal["back"]), back)
    c = mix(c, srgb(pal["spot"]), np.clip(sp - 0.3, 0, 1) * 2.2 * (0.4 + 0.6 * back))  # dark mottling
    belly = smooth(-0.15, -0.55, N[:, 1] + 0.1 * n1) * smooth(1.1, 1.3, z) * smooth(2.75, 2.5, z) * smooth(0.55, 0.35, np.abs(x))
    throat = smooth(-0.2, -0.6, N[:, 2]) * smooth(2.95, 3.2, z) * smooth(3.5, 3.3, z)
    c = mix(c, srgb(pal["belly"]), np.clip(belly + throat, 0, 1))
    c = c * (1 + 0.06 * noise3(P, 14.0)[:, None])
    dots = smooth(0.42, 0.55, noise3(P * np.array([1, 1, 0.5]) + 9.0, 16.0)) * smooth(0.6, 0.1, np.abs(N[:, 2])) \
        * smooth(1.6, 1.9, z) * smooth(3.0, 2.7, z)
    c = mix(c, srgb(pal["photo"]), dots)  # photophores: rows of little light organs along the flanks
    rough = 0.34 + 0.18 * np.clip(sp, 0, 1) + 0.12 * belly + 0.08 * np.clip(n1, -1, 1)  # v2: wet but not glassy
    return np.clip(c, 0, 1), np.clip(rough, 0.12, 1)


def fin_paint(h, pal, uvs_axis):
    P = verts_np(h)
    o_root, u_ax = uvs_axis
    rel = P - np.array(o_root)
    s = np.clip(rel @ np.array(u_ax) / max(np.abs(rel @ np.array(u_ax)).max(), 1e-4), 0, 1)
    side = np.cross(np.array(u_ax), np.array([0, 0, 1.0]))
    if np.linalg.norm(side) < 1e-3:
        side = np.array([1.0, 0, 0])
    side /= np.linalg.norm(side)
    ang = np.arctan2(rel @ side, rel @ np.array(u_ax) + 1e-4)
    ray = smooth(0.75, 0.95, np.cos(ang * 22.0)) * smooth(0.05, 0.25, s)
    n = noise3(P, 20.0)
    c = mix(np.tile(srgb(pal["fin"]), (len(P), 1)), srgb(pal["ray"]), ray * 0.8)
    c = mix(c, srgb(pal["edge"]), smooth(0.75, 0.98, s + 0.05 * n) * 0.7)
    c = c * (1 + 0.08 * n[:, None])
    alpha = np.clip(0.38 + 0.5 * ray - 0.2 * smooth(0.8, 1.0, s), 0.15, 1)  # v3: thin see-through membrane, bony rays
    return np.clip(c, 0, 1), np.clip(0.28 + 0.1 * ray, 0, 1), alpha


his = []
for o in (body, jaw):
    cc, rr = skin(o, PAL["calm"])
    ca, _ = skin(o, PAL["angry"])
    if o is jaw:
        Pj, Nj = verts_np(o), normals_np(o)
        inside = smooth(0.2, 0.6, Nj[:, 2]) * smooth(3.2, 3.3, Pj[:, 2])
        cc = mix(cc, srgb((34, 18, 22)), inside)  # v3.1: a deep-sea mouth is black inside
        ca = mix(ca, srgb((44, 12, 24)), inside)
    paint(o, "Col", cc)
    paint(o, "ColA", ca)
    paint(o, "Rough", np.repeat(rr[:, None], 3, 1))
    attr_float(o, "ScaleMix", np.full(len(o.data.vertices), 1.0))
    set_detail(o, "scales", big=26.0, fine=60.0, crease_dark=0.5, sheen=0.0, bump=0.5, dist=0.006)  # v2: no glitter
    his.append(o)
fin_axes = {}
for o, bn, kind in fins:
    hh = hi_copy(o, 2)
    root = verts_np(o)[0]
    tipv = verts_np(o)[len(verts_np(o)) // 2]
    ax = tipv - root
    ax /= max(np.linalg.norm(ax), 1e-4)
    cc, rr, al = fin_paint(hh, PAL["calm"], (root, ax))
    ca, _, _ = fin_paint(hh, PAL["angry"], (root, ax))
    paint(hh, "Alpha", np.repeat(al[:, None], 3, 1))
    paint(hh, "Col", cc)
    paint(hh, "ColA", ca)
    paint(hh, "Rough", np.repeat(rr[:, None], 3, 1))
    set_detail(hh, "flesh", scale=60.0)
    his.append(hh)
for o, bn in hands:
    cc, rr = skin(o, PAL["calm"])
    ca, _ = skin(o, PAL["angry"])
    paint(o, "Col", cc)
    paint(o, "ColA", ca)
    paint(o, "Rough", np.repeat(rr[:, None], 3, 1))
    attr_float(o, "ScaleMix", np.full(len(o.data.vertices), 1.0))
    set_detail(o, "scales", big=40.0, fine=90.0, crease_dark=0.5, sheen=0.0, bump=0.45, dist=0.004)
    his.append(o)
def col_of(o, name="Col"):
    a = o.data.color_attributes[name]
    v = np.zeros(len(a.data) * 4)
    a.data.foreach_get("color", v)
    return v.reshape(-1, 4)[:, :3]


for i, (c, X, d) in enumerate(EYES):  # angry eye (red, slit) into ColA, then the calm gold eye into Col
    hh = hi_copy(eyes[i], 2)
    eye_paint(hh, c, d, iris=PAL["angry"]["iris"], ring=PAL["angry"]["ring"], sclera=(18, 14, 14), iris_cos=0.35,
              slit=0.1, pupil_cos=0.62)
    paint(hh, "ColA", col_of(hh))
    # v3: a big dark pupil with a green-silver reflective layer (tapetum) behind it, a thin bronze iris
    eye_paint(hh, c, d, iris=PAL["calm"]["iris"], ring=PAL["calm"]["ring"], pupil=(52, 96, 88), sclera=(18, 20, 22),
              iris_cos=0.42, pupil_cos=0.62)
    his.append(hh)
for o, bn in teeth:
    hh = hi_copy(o, 1)
    paint_flat(hh, (236, 230, 210), 0.2)
    paint(hh, "ColA", np.tile(srgb((236, 230, 210)), (len(hh.data.vertices), 1)))
    his.append(hh)
for o, cl, ca_, r in ((lure, (40, 60, 62), (60, 34, 70), 0.3), (bulb, (190, 240, 230), (255, 140, 120), 0.1)):
    hh = hi_copy(o, 1)
    paint_flat(hh, cl, r)
    paint(hh, "ColA", np.tile(srgb(ca_), (len(hh.data.vertices), 1)))
    his.append(hh)
for o, bn in kelp:
    hh = hi_copy(o, 1)
    Pk = verts_np(hh)
    n = noise3(Pk, 6.0)
    ck = mix(np.tile(srgb((96, 84, 30)), (len(Pk), 1)), srgb((60, 70, 24)), np.clip(n + 0.5, 0, 1))
    paint(hh, "Col", ck)
    paint(hh, "ColA", ck)
    paint(hh, "Rough", np.full((len(Pk), 3), 0.22))
    set_detail(hh, "flesh", scale=40.0)
    his.append(hh)
for o, bn in barn:
    hh = hi_copy(o, 1)
    paint_flat(hh, (200, 192, 170), 0.7)
    paint(hh, "ColA", col_of(hh))
    set_detail(hh, "crust", scale=60.0)
    his.append(hh)
tick("paint")

decimate(body_lo, LO_TRIS)
decimate(jaw_lo, 300)
for o, bn in hand_lo:
    decimate(o, 220)
arm = armature(NAME, BONES)
skin_auto(body_lo, arm, exclude=("Root", "Jaw", "Fin_L", "Fin_R"))
rig_list = [(jaw_lo, "Jaw"), (eyes[0], "Head"), (eyes[1], "Head"), (lure, "Head"), (bulb, "Head")] + [(o, bn) for o, bn, k in fins] + hand_lo + teeth + kelp + barn
fin_objs = [o for o, bn, k in fins]
for o, bn in rig_list:
    skin_rigid(o, arm, bn)
    if o in fin_objs:  # tagged so the fins can be split off into their own see-through mesh after the bake
        g = o.vertex_groups.new(name="IsFin")
        g.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    select_only(o)
    bpy.ops.object.shade_smooth()
lo = join([body_lo] + [o for o, _ in rig_list], NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.005)
scale_uv_islands(lo, lambda c: c.z > 3.0 and c.y < -0.3, 1.8)  # face and eyes
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 1024, ext=0.04, ray=0.1)
# the angry colour map: same UVs, ColA, same AO
aimg = bake(lo, his, "EMIT", 1024, base + "_ColA_full.png", attr="ColA", samples=2, extrusion=0.04, ray=0.1, colorspace="sRGB")
ao = img_np(bpy.data.images.load(base + "_AO_full.png"))[:, :, :1]
for hh in his:  # everything but the fins is opaque
    if "Alpha" not in hh.data.color_attributes:
        paint(hh, "Alpha", np.ones((len(hh.data.vertices), 3)))
alimg = bake(lo, his, "EMIT", 1024, base + "_Alpha_full.png", attr="Alpha", samples=2, extrusion=0.04, ray=0.1)
alpha = img_np(alimg)[:, :, :1]
save_np(img_np(aimg)[:, :, :3] * (0.55 + 0.45 * np.clip(ao, 0, 1)), base + "_Angry.png", TEX, "sRGB")
for k in ("_Color.png", "_Angry.png"):  # v3: RGBA maps: the fin membranes are see-through
    im = img_np(bpy.data.images.load(base + k))
    save_np(np.concatenate([im[:, :, :3], alpha], 2), base + k, TEX, "sRGB")
# split the fins into their own mesh (DeeplingFins: BlenderModels cuts it out by alpha)
select_only(lo)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="DESELECT")
lo.vertex_groups.active_index = lo.vertex_groups["IsFin"].index
bpy.ops.object.vertex_group_select()
bpy.ops.mesh.separate(type="SELECTED")
bpy.ops.object.mode_set(mode="OBJECT")
fins_lo = [o for o in bpy.context.selected_objects if o is not lo][0]
fins_lo.name = "DeeplingFins"
for o in (lo, fins_lo):
    o.vertex_groups.remove(o.vertex_groups["IsFin"])
fbx_material(lo, base, NAME)
export_fbx([lo, fins_lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "DeeplingReal.json"), NAME, [lo, fins_lo], BONES,
               dict(version="realism-6 (v3)", script="art/blender/scripts/real/deepling.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, maps=["Deepling_Color.png (calm)", "Deepling_Angry.png (attacking)"],
                    size_studs=[round(v, 2) for v in lo.dimensions]))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
pbr_preview_material(fins_lo, base)
preview(os.path.join(OUT, "deep_lo_34.png"), (0, 0, 2.3), 8)
preview(os.path.join(OUT, "deep_lo_head.png"), (0, -0.4, 3.6), 3.2, direction=(-0.5, -1, 0.15))
nt = lo.data.materials[0].node_tree
for n in nt.nodes:
    if n.type == "TEX_IMAGE" and n.image and "_Color" in n.image.filepath:
        n.image = bpy.data.images.load(base + "_Angry.png")
preview(os.path.join(OUT, "deep_lo_angry.png"), (0, -0.4, 3.6), 3.2, direction=(-0.5, -1, 0.15))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "DeeplingReal.blend"), compress=True)
tick("done")
