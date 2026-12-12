# Believable green iguana (Sunny Bay realism pass 1, A-AI, a/realism-1). Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/iguana.py -- <out_dir> <repo_root> [preview]
# Reference (photos of Florida / Gulf-coast green iguanas, Iguana iguana): tail ~2/3 of the total length with dark
# rings; body low and slung between sprawled legs (elbows and knees out to the side); a row of soft dorsal spines from
# the nape to the tail base; a big round pale cheek scale (subtympanic shield) under the ear; a hanging dewlap under
# the chin; small beaded scales on the body, bigger plates on the head; five long thin toes with dark claws.
# Colour: muted leaf-green back, paler yellow-green belly, blue-grey-green head, faded dark bands on the body.
# Kid-friendly: eyes ~15% bigger, mouth closed at rest, no teeth.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
from rdetail import set_detail, attr_float  # pass 2: per-pixel scales
import numpy as np
from mathutils import Vector, noise as mnoise

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "Iguana"
os.makedirs(OUT, exist_ok=True)
reset()
HI_VOX = 0.01
LO_TRIS = 2500
TEX = 1024  # pass 2 (a 512 set is saved beside it)

# ------------------------------------------------------------------ skeleton (same names the game already poses)
FX, BX = 1, 1
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 0.3)),
    ("Hips", "Root", (0, -0.05, 0.36), (0, -0.6, 0.38)),
    ("Spine", "Hips", (0, -0.6, 0.38), (0, -1.12, 0.4)),
    ("Chest", "Spine", (0, -1.12, 0.4), (0, -1.38, 0.43)),
    ("Neck", "Chest", (0, -1.38, 0.43), (0, -1.58, 0.47)),
    ("Head", "Neck", (0, -1.58, 0.5), (0, -2.0, 0.47)),
    ("Jaw", "Head", (0, -1.62, 0.42), (0, -2.0, 0.37)),
    ("Lid_L", "Head", (0.096, -1.77, 0.535), (0.096, -1.83, 0.535)),
    ("Lid_R", "Head", (-0.096, -1.77, 0.535), (-0.096, -1.83, 0.535)),
    ("Dewlap", "Head", (0, -1.52, 0.3), (0, -1.6, 0.18)),  # pass 2: the chin flap sways on its own (BoneRig Sway)
]
for s, x in (("L", 1), ("R", -1)):
    BONES += [
        ("Leg_F%s_Upper" % s, "Chest", (0.14 * x, -1.15, 0.36), (0.38 * x, -1.2, 0.3)),
        ("Leg_F%s_Lower" % s, "Leg_F%s_Upper" % s, (0.38 * x, -1.2, 0.3), (0.43 * x, -1.26, 0.06)),
        ("Leg_F%s_Foot" % s, "Leg_F%s_Lower" % s, (0.43 * x, -1.26, 0.06), (0.52 * x, -1.42, 0.02)),
        ("Leg_B%s_Upper" % s, "Hips", (0.16 * x, -0.04, 0.34), (0.46 * x, 0.0, 0.3)),
        ("Leg_B%s_Lower" % s, "Leg_B%s_Upper" % s, (0.46 * x, 0.0, 0.3), (0.5 * x, 0.14, 0.06)),
        ("Leg_B%s_Foot" % s, "Leg_B%s_Lower" % s, (0.5 * x, 0.14, 0.06), (0.6 * x, 0.36, 0.02)),
    ]
TAIL = [(0, 0.08, 0.36), (0, 0.75, 0.22), (0, 1.5, 0.12), (0, 2.3, 0.08), (0, 3.1, 0.06), (0, 3.95, 0.05)]
for i in range(5):
    BONES.append(("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, TAIL[i], TAIL[i + 1]))

# ------------------------------------------------------------------ body skin (metaballs)
b = Meta("IgBody", res=0.012)
b.ell((0, -0.62, 0.34), (0.24, 0.62, 0.17))        # trunk: low, a bit flattened
b.ell((0, -0.6, 0.28), (0.27, 0.45, 0.12))         # belly sags between the legs
b.ell((0, -0.06, 0.34), (0.19, 0.24, 0.15))        # pelvis
for x in (1, -1):
    b.ball((0.14 * x, -1.12, 0.35), 0.12)          # shoulder
    b.limb([(0.14 * x, -1.15, 0.36), (0.38 * x, -1.2, 0.3), (0.43 * x, -1.26, 0.07)], [0.075, 0.055, 0.04], step=0.03)
    b.ell((0.45 * x, -1.3, 0.035), (0.05, 0.07, 0.03))   # hand
    b.limb([(0.15 * x, -0.05, 0.34), (0.46 * x, 0.0, 0.3), (0.5 * x, 0.14, 0.07)], [0.1, 0.065, 0.045], step=0.03)
    b.ell((0.53 * x, 0.2, 0.035), (0.05, 0.09, 0.03))    # foot
b.caps((0, -1.15, 0.39), (0, -1.55, 0.46), 0.115)  # neck
b.ell((0, -1.53, 0.3), (0.022, 0.18, 0.1), stiff=1.3)  # dewlap (hangs under the throat)
b.ell((0, -1.74, 0.5), (0.105, 0.24, 0.095))       # head: long, narrow
b.ell((0, -1.97, 0.465), (0.066, 0.12, 0.058))     # snout tapers
for x in (1, -1):
    b.ell((0.11 * x, -1.6, 0.43), (0.025, 0.06, 0.06))  # subtympanic shield (the big round cheek scale)
    b.ell((0.07 * x, -1.78, 0.565), (0.04, 0.06, 0.022))   # brow ridge over the eye
b.limb(TAIL, [0.14, 0.095, 0.065, 0.045, 0.028, 0.01], step=0.03)
body = b.to_mesh("IgBodyMB")
j = Meta("IgJaw", res=0.012)
j.ell((0, -1.83, 0.4), (0.08, 0.19, 0.033))
jaw = j.to_mesh("IgJawMB")
tick("metaballs")

# eyes on the sides of the head, lids, toes, dorsal spines
EYE_R = 0.036
EYES = [((0.096 * x, -1.77, 0.535), x) for x in (1, -1)]
eyes = [uv_sphere("Eye%d" % i, c, EYE_R, (12, 8)) for i, (c, x) in enumerate(EYES)]
lids = [lid_cap("Lid%d" % i, c, EYE_R * 1.15, 0.55, (12, 8)) for i, (c, x) in enumerate(EYES)]
toes = []
for x in (1, -1):
    for base, fwd, spread in (((0.45 * x, -1.32, 0.03), -1, 0.3), ((0.54 * x, 0.25, 0.03), 1, 0.35)):
        for k in range(5):
            a = (k - 2) * spread + (0.5 * x if fwd > 0 else 0.25 * x)
            ln = (0.1, 0.14, 0.17, 0.15, 0.1)[k] * (1.25 if fwd > 0 else 1)
            dx, dy = math.sin(a), fwd * math.cos(a)
            p0 = Vector(base)
            pts = [p0, p0 + Vector((dx, dy, 0)) * ln * 0.5 + Vector((0, 0, -0.008)), p0 + Vector((dx, dy, 0)) * ln + Vector((0, 0, -0.02))]
            toes.append(tube("Toe", pts, [0.016, 0.012, 0.006], sides=5))
BP = verts_np(body)
spines = []
for k in range(26):
    t = k / 25
    y = -1.5 + t * 1.75
    near = BP[(np.abs(BP[:, 1] - y) < 0.02) & (np.abs(BP[:, 0]) < 0.03)]
    zb = float(near[:, 2].max()) if len(near) else 0.45
    h = 0.07 * (1 - abs(t - 0.25) * 0.9) + 0.015
    spines.append(tube("Spine", [(0, y, zb - 0.02), (0, y + 0.01, zb + h * 0.6), (0, y + 0.025, zb + h)],
                       [0.012, 0.007, 0.002], sides=4))
tick("parts")

if MODE == "preview":
    for o in [body, jaw]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "ig_shape_34.png"), (0, 0.6, 0.3), 9)
    preview(os.path.join(OUT, "ig_shape_head.png"), (0, -1.7, 0.45), 1.6, direction=(-0.7, -1, 0.35))
    sys.exit(0)

# ------------------------------------------------------------------ high / low poly
body_lo = duplicate(body, NAME)
remesh(body, HI_VOX)
remesh(body_lo, 0.025, smooth_iters=1, smooth_factor=0.4)
jaw_lo = duplicate(jaw, "IgJawLo")
remesh(jaw_lo, 0.02, smooth_iters=1, smooth_factor=0.4)


def scales_disp(o, big):
    """Beaded scales: raised cells (Voronoi edges sink), bigger on the head and along the back."""
    P = verts_np(o)
    out = np.empty(len(P))
    for i, p in enumerate(P):
        s = 55.0 if not big[i] else 28.0
        out[i] = mnoise.noise(Vector(p) * s, noise_basis="VORONOI_F2F1")
    return out


P = verts_np(body)
big = (P[:, 1] < -1.55) | (P[:, 2] > 0.47)
cells = scales_disp(body, big)
displace(body, 0.0035 * np.clip(cells * 3.0, 0, 1) - 0.0015)
# pass 2: skin folds that catch the light: rings round the neck, creases at the armpits / elbows / knees / groin
P = verts_np(body)
x, y, z = P[:, 0], P[:, 1], P[:, 2]
neck = smooth(-1.28, -1.36, y) * smooth(-1.6, -1.52, y)
folds = neck * np.sin((y + 1.3) * 95.0) ** 2
for jx, jy, jz in ((0.16, -1.1, 0.3), (0.38, -1.2, 0.3), (0.17, -0.05, 0.3), (0.46, 0.0, 0.28)):
    for sx in (1, -1):
        d = np.sqrt((x - jx * sx) ** 2 + (y - jy) ** 2 + (z - jz) ** 2)
        folds += smooth(0.12, 0.05, d) * np.sin(d * 120.0) ** 2 * 0.8
displace(body, -0.006 * np.clip(folds, 0, 1))
tick("scales")

GREEN = srgb((92, 128, 66))
DARK = srgb((58, 84, 46))
BELLY = srgb((176, 178, 116))
HEAD = srgb((112, 142, 118))
SHIELD = srgb((206, 214, 186))
BAND = srgb((52, 60, 44))
CLAW = srgb((40, 34, 30))


def skin(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n1 = noise3(P, 4.0, octaves=3)
    n2 = noise3(P + 3.1, 18.0, octaves=1)
    up = N[:, 2]
    c = mix(BELLY, GREEN, smooth(-0.6, 0.1, up))
    c = mix(c, DARK, smooth(0.5, 0.95, up) * np.clip(0.6 + 0.5 * n1, 0, 1))
    head = smooth(-1.5, -1.62, y)
    c = mix(c, HEAD, head * 0.75)
    # faded vertical bands on the flanks (adults keep a ghost of the juvenile bars)
    bars = (np.sin(y * 9.0 + 0.6) > 0.55) * smooth(-1.25, -1.1, y) * smooth(0.0, -0.15, y) * smooth(-0.2, 0.3, up)
    c = mix(c, DARK, bars * 0.45)
    # tail rings, sharper toward the tip
    ring = smooth(0.35, 0.65, np.sin(y * 8.5)) * smooth(0.4, 0.9, y)
    c = mix(c, BAND, ring * np.clip(0.4 + 0.25 * y, 0, 0.85))
    # cheek shield, dewlap a bit orange-yellow
    shield = smooth(0.11, 0.155, np.abs(x)) * smooth(0.075, 0.05, np.sqrt((y + 1.6) ** 2 + (z - 0.42) ** 2))
    c = mix(c, SHIELD, shield)
    dew = smooth(0.32, 0.22, z) * smooth(-1.32, -1.4, y) * smooth(-1.75, -1.68, y)
    c = mix(c, srgb((170, 160, 96)), dew * 0.7)
    c = c * (1 + 0.1 * n2[:, None] + 0.06 * n1[:, None])
    wet = smooth(0.12, 0.03, z)
    c = mix(c, c * 0.7, wet)
    rough = 0.55 + 0.08 * n2 - 0.25 * wet
    return np.clip(c, 0, 1), np.clip(rough, 0, 1)


col, rough = skin(body)
paint(body, "Col", col)
paint(body, "Rough", np.repeat(rough[:, None], 3, 1))
# pass 2: per-pixel scales: big plates on the head and along the back, fine beads on the belly and inner legs; dark
# grime in the creases and folds, a slight sheen on each scale (wetter near the ground)
Nb = normals_np(body)
Pb = verts_np(body)
mixm = np.clip(1 - (smooth(0.2, 0.7, Nb[:, 2]) * 0.8 + smooth(-1.5, -1.62, Pb[:, 1])), 0, 1)
attr_float(body, "ScaleMix", mixm)
set_detail(body, "scales", big=34.0, fine=95.0, crease_dark=0.5, sheen=0.18, grime=(0.025, 0.03, 0.015), bump=1.0,
           dist=0.008)
decimate(jaw_lo, 240)  # decimate first, so the bake source matches the final jaw (else the jaw bakes blank)
jaw_hi = hi_copy(jaw_lo, 1)
jc, jr = skin(jaw_hi)
jc = mix(jc, srgb((150, 120, 96)), smooth(0.395, 0.42, verts_np(jaw_hi)[:, 2]))  # inner lip
paint(jaw_hi, "Col", jc)
paint(jaw_hi, "Rough", np.repeat(jr[:, None], 3, 1))
his = [body]  # the jaw bakes from the head's underside (a separate jaw source overlapped the head and baked glossy white)
jaw_hi.hide_render = True
jaw.hide_render = True  # the metaball source (not exported) would show white in the previews
for i, (c, sx) in enumerate(EYES):
    h = hi_copy(eyes[i], 3)
    eye_paint(h, c, (sx, -0.35, 0.1), iris=(196, 150, 60), ring=(120, 86, 40), sclera=(150, 130, 70),
              iris_cos=0.45, pupil_cos=0.88)
    his.append(h)
for i, (c, sx) in enumerate(EYES):
    h = hi_copy(lids[i], 2)
    lc, lr = skin(h)
    paint(h, "Col", lc)
    paint(h, "Rough", np.repeat(lr[:, None], 3, 1))
    attr_float(h, "ScaleMix", np.full(len(h.data.vertices), 1.0))
    set_detail(h, "scales", big=60.0, fine=140.0, crease_dark=0.6, sheen=0.12, bump=0.7, dist=0.004)
    his.append(h)
for o in toes:
    h = hi_copy(o, 1)
    P = verts_np(h)
    t = np.linalg.norm(P[:, :2] - P[:, :2].mean(0), axis=1)
    paint_flat(h, (104, 112, 80), 0.6)
    his.append(h)
for o in spines:
    h = hi_copy(o, 1)
    paint_flat(h, (150, 168, 104), 0.5)
    his.append(h)
tick("paint")

decimate(body_lo, LO_TRIS)
toe_lo = join(toes, "IgToes")
spine_lo = join(spines, "IgSpines")
arm = armature(NAME, BONES)
body_all = join([body_lo, toe_lo, spine_lo], NAME)
skin_auto(body_all, arm, exclude=("Root", "Jaw", "Lid_L", "Lid_R", "Dewlap"))
# the dewlap: the throat skin under the chin follows the Dewlap bone (a soft blend into the neck)
Pd = verts_np(body_all)
wd = smooth(0.3, 0.2, Pd[:, 2]) * smooth(-1.36, -1.44, Pd[:, 1]) * smooth(-1.76, -1.68, Pd[:, 1]) *     smooth(0.12, 0.05, np.abs(Pd[:, 0]))
gd = body_all.vertex_groups.new(name="Dewlap")
for i in np.where(wd > 0.02)[0]:
    w = float(wd[i])
    for gr in body_all.data.vertices[i].groups:
        gr.weight *= (1 - w)
    gd.add([int(i)], w, "REPLACE")
for o, bn in ((jaw_lo, "Jaw"), (eyes[0], "Head"), (eyes[1], "Head"), (lids[0], "Lid_L"), (lids[1], "Lid_R")):
    skin_rigid(o, arm, bn)
    select_only(o)
    bpy.ops.object.shade_smooth()
lo = join([body_all, jaw_lo, eyes[0], eyes[1], lids[0], lids[1]], NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.006)
scale_uv_islands(lo, lambda c: any((c - Vector(e)).length < EYE_R * 1.4 for e, _ in EYES) or c.y < -1.5, 1.8)
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 1024, ext=0.04, ray=0.12)
save_512(base)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "IguanaReal.json"), NAME, [lo], BONES,
               dict(script="art/blender/scripts/real/iguana.py (+ rlib.py)", unweighted_verts=bad, texture=TEX,
                    size_studs=[round(v, 2) for v in lo.dimensions]))
for h in his:
    h.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "ig_lo_34.png"), (0, 0.4, 0.3), 8)
preview(os.path.join(OUT, "ig_lo_head.png"), (0, -1.7, 0.45), 1.7, direction=(-0.7, -1, 0.35))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "IguanaReal.blend"), compress=True)
tick("done")
