# Specimen X, the lab-grown dragon of the Hatchery (Sunny Bay boss, realism-6, A-AI; story.md "Specimen X").
#   blender -b --factory-startup --python art/blender/scripts/real/specimenx.py -- <out_dir> <repo_root> [preview]
# The aliens grew it in a tank from the Deepwell core sample: a big four-legged dragon with leathery bat wings, a long
# neck, a horned crocodile-like head and a thick tail. Lab-grown, not mythic: pale grey-violet hairless skin with dark
# mottling, faint glowing teal veins (the alien gel) and a glowing throat sac (the weak spot shows there), stitched
# surgical scars, a steel brace collar with a tag "SPECIMEN X", tube ports on its back, membrane wings veined and a bit
# see-through in colour (thin, pale where the light comes through). Faces -Y, left = +X. Bones: BoneRig quad names
# (Leg_FL/FR/BL/BR_Upper/Lower/Foot), Wing_L/R_Upper/Lower/Hand (sway), Neck, Head, Jaw, Tail1..5. About 16k tris.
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
NAME = "SpecimenX"
os.makedirs(OUT, exist_ok=True)
reset()
rng = np.random.default_rng(31)
TEX = 1024

TAIL = [(0, 3.2, 4.6), (0, 5.8, 4.0), (0, 8.4, 3.2), (0, 10.8, 2.4), (0, 13.0, 1.7), (0, 14.8, 1.3)]
TAILR = [1.25, 0.95, 0.7, 0.48, 0.28, 0.06]
NECK = [(0, -3.6, 5.6), (0, -4.8, 6.9), (0, -5.6, 8.0), (0, -6.6, 8.6)]
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 1.0)),
    ("Hips", "Root", (0, 2.6, 4.7), (0, 0.0, 5.0)),
    ("Spine", "Hips", (0, 0.0, 5.0), (0, -2.6, 5.3)),
    ("Chest", "Spine", (0, -2.6, 5.3), (0, -3.6, 5.6)),
    ("Neck", "Chest", (0, -3.6, 5.6), (0, -6.6, 8.6)),
    ("Head", "Neck", (0, -6.6, 8.6), (0, -8.6, 8.5)),
    ("Jaw", "Head", (0, -7.2, 8.2), (0, -10.0, 7.9)),
]
for s, x in (("L", 1), ("R", -1)):
    BONES += [
        ("Leg_F%s_Upper" % s, "Chest", (1.5 * x, -2.8, 4.6), (1.9 * x, -3.2, 2.6)),
        ("Leg_F%s_Lower" % s, "Leg_F%s_Upper" % s, (1.9 * x, -3.2, 2.6), (1.9 * x, -3.0, 0.5)),
        ("Leg_F%s_Foot" % s, "Leg_F%s_Lower" % s, (1.9 * x, -3.0, 0.5), (1.9 * x, -4.0, 0.15)),
        ("Leg_B%s_Upper" % s, "Hips", (1.6 * x, 2.6, 4.2), (2.0 * x, 1.6, 2.4)),
        ("Leg_B%s_Lower" % s, "Leg_B%s_Upper" % s, (2.0 * x, 1.6, 2.4), (2.0 * x, 2.6, 0.5)),
        ("Leg_B%s_Foot" % s, "Leg_B%s_Lower" % s, (2.0 * x, 2.6, 0.5), (2.0 * x, 1.4, 0.15)),
        ("Wing_%s_Upper" % s, "Chest", (1.0 * x, -2.0, 6.2), (4.2 * x, -0.8, 8.6)),
        ("Wing_%s_Lower" % s, "Wing_%s_Upper" % s, (4.2 * x, -0.8, 8.6), (7.6 * x, 0.6, 7.8)),
        ("Wing_%s_Hand" % s, "Wing_%s_Lower" % s, (7.6 * x, 0.6, 7.8), (8.6 * x, 1.4, 8.4)),
    ]
for i in range(5):
    BONES.append(("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, TAIL[i], TAIL[i + 1]))
BM = {n: (Vector(h), Vector(t)) for n, p, h, t in BONES}

# ------------------------------------------------------------------ body (metaballs)
b = Meta("SpecBody", res=0.05)
b.ell((0, 0.0, 5.0), (2.1, 3.4, 1.6))            # barrel
b.ell((0, -2.8, 5.2), (1.9, 1.6, 1.7))           # deep chest
b.ell((0, -3.6, 4.4), (0.9, 0.9, 0.9))           # throat sac (glows; the weak spot)
b.ell((0, 2.6, 4.7), (1.7, 1.5, 1.35))           # hips
b.limb(NECK, [0.92, 0.72, 0.6, 0.55], step=0.08)
b.ell((0, -7.3, 8.6), (0.8, 1.3, 0.62))          # skull
b.ell((0, -8.9, 8.45), (0.55, 1.2, 0.42))        # snout (upper jaw)
for x in (1, -1):
    b.ball((0.5 * x, -7.0, 9.05), 0.32)          # brow ridges
    for leg in ("F", "B"):
        n = "Leg_%s%s_" % (leg, "L" if x > 0 else "R")
        b.limb([BM[n + "Upper"][0], BM[n + "Upper"][1]], [0.9, 0.6], step=0.08)
        b.limb([BM[n + "Lower"][0], BM[n + "Lower"][1]], [0.55, 0.38], step=0.07)
        b.ell(BM[n + "Foot"][0] + Vector((0, -0.3, -0.15)), (0.5, 0.75, 0.25))
    b.ball((1.2 * x, -2.2, 6.1), 0.7)             # wing shoulders
b.limb(TAIL, TAILR, step=0.08)
body = b.to_mesh("SpecBodyMB")
j = Meta("SpecJaw", res=0.03)
j.limb([(0, -7.0, 8.05), (0, -8.4, 7.95), (0, -9.7, 7.85)], [0.5, 0.38, 0.22], step=0.03)
jaw = j.to_mesh("SpecJawMB")
P = verts_np(jaw)
P[:, 0] *= 1.15
set_verts(jaw, P)

# wings: bone arm (upper, forearm, three long fingers) + a thin membrane fanned between the fingers and the flank
wings, membranes = [], []
for s, x in (("L", 1), ("R", -1)):
    up, lw, hd = BM["Wing_%s_Upper" % s], BM["Wing_%s_Lower" % s], BM["Wing_%s_Hand" % s]
    w = Meta("Wing" + s, res=0.035)
    w.limb([up[0], up[1], lw[1]], [0.55, 0.38, 0.24], step=0.06)
    tips = [Vector((11.0 * x, 3.0, 9.0)), Vector((10.0 * x, 6.5, 6.4)), Vector((6.5 * x, 8.0, 4.6))]
    for t in tips:
        w.limb([lw[1], lw[1].lerp(t, 0.5) + Vector((0, 0, 0.4)), t], [0.2, 0.13, 0.05], step=0.05)
    wings.append((w.to_mesh("Wing" + s), s))
    # membrane: a fan of quads between the finger lines and the body edge, sagging a little between fingers
    edge = [Vector((1.4 * x, -1.6, 6.0)), Vector((1.8 * x, 2.4, 5.2)), Vector((1.3 * x, 5.0, 4.3))]
    ribs = [up[1]] + [lw[1].lerp(t, 1.0) for t in tips] + [edge[2]]
    bm = bmesh.new()
    rows = 8
    grid = []
    lines = [[lw[1].lerp(t, k / rows) for k in range(rows + 1)] for t in tips]
    lines = [[up[0].lerp(up[1], k / rows) for k in range(rows + 1)]] + lines + [[edge[0].lerp(edge[2], k / rows) for k in range(rows + 1)]]
    for li in lines:
        grid.append([bm.verts.new(v) for v in li])
    for a in range(len(grid) - 1):
        for k in range(rows):
            bm.faces.new([grid[a][k], grid[a][k + 1], grid[a + 1][k + 1], grid[a + 1][k]])
    me = bpy.data.meshes.new("Membrane" + s)
    bm.to_mesh(me)
    bm.free()
    mo = bpy.data.objects.new("Membrane" + s, me)
    bpy.context.scene.collection.objects.link(mo)
    select_only(mo)
    bpy.ops.object.modifier_add(type="SUBSURF")
    mo.modifiers[-1].levels = 1
    bpy.ops.object.modifier_add(type="SOLIDIFY")
    mo.modifiers[-1].thickness = 0.06
    bpy.ops.object.convert(target="MESH")
    Pm = verts_np(mo)
    Pm[:, 2] -= 0.35 * np.sin(np.clip((Pm[:, 1] + 2) / 10, 0, 1) * math.pi) * smooth(1.5, 4.0, np.abs(Pm[:, 0]))  # sag
    set_verts(mo, Pm)
    membranes.append((mo, s))

# horns, back spikes, claws, teeth, collar, tubes, eyes
horns, spikes, claws, teeth, gear = [], [], [], [], []
for x in (1, -1):
    horns.append(tube("Horn", [(0.5 * x, -6.6, 9.2), (0.8 * x, -5.6, 9.9), (1.0 * x, -4.4, 10.1), (1.05 * x, -3.6, 9.8)], [0.24, 0.17, 0.1, 0.01], sides=7))
    horns.append(tube("Horn", [(0.75 * x, -7.0, 8.85), (1.1 * x, -6.4, 9.1), (1.3 * x, -5.9, 9.0)], [0.1, 0.07, 0.01], sides=5))
for k in range(22):
    t = k / 21
    yy = -5.6 + 20.0 * t
    if yy < 2.6:
        zz = float(np.interp(yy, [-5.6, -3.6, 0, 2.6], [8.3, 6.6, 6.6, 6.0]))
    else:
        tp = np.array(TAIL)
        zz = float(np.interp(yy, tp[:, 1], tp[:, 2])) + float(np.interp(yy, tp[:, 1], TAILR)) * 0.9
    h = 0.7 * (1 - abs(t - 0.3)) + 0.12
    c = Vector((0, yy, zz))
    spikes.append(tube("Spike", [c, c + Vector((0, 0.18, h * 0.6)), c + Vector((0, 0.35, h))], [0.2 * (1 - 0.5 * t), 0.1, 0.01], sides=5))
for x in (1, -1):
    for leg in ("F", "B"):
        ft = BM["Leg_%s%s_Foot" % (leg, "L" if x > 0 else "R")][0]
        for k in range(3):
            a = math.radians(-25 + 25 * k)
            d = Vector((math.sin(a) * x, -math.cos(a), 0)).normalized()
            c0 = Vector((ft.x, ft.y - 0.6, 0.2)) + d * 0.3
            claws.append((tube("Claw", [c0, c0 + d * 0.35 + Vector((0, 0, -0.05)), c0 + d * 0.6 + Vector((0, 0, -0.2))], [0.11, 0.07, 0.01], sides=5), "Leg_%s%s_Foot" % (leg, "L" if x > 0 else "R")))
for sx in (1, -1):
    for k in range(10):
        yy = -7.4 - 2.4 * k / 9
        w = 0.5 - 0.25 * k / 9
        root = Vector((w * sx, yy, 8.15))
        teeth.append((tube("Tooth", [root, root + Vector((0, 0, -0.2)), root + Vector((0, 0.03, -0.42))], [0.08, 0.05, 0.006], sides=4), "Head"))
        root2 = Vector((w * 0.95 * sx, yy - 0.05, 8.05))
        teeth.append((tube("ToothL", [root2, root2 + Vector((0, 0, 0.16)), root2 + Vector((0, 0.03, 0.32))], [0.07, 0.045, 0.006], sides=4), "Jaw"))
collar = tube("Collar", [(1.2 * math.cos(a), -4.6, 6.55 + 1.05 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 17)], [0.16] * 17, sides=6)
tag = tube("Tag", [(0, -4.75, 5.45), (0, -4.8, 5.0)], [0.28, 0.28], sides=4)
gear.extend([collar, tag])
for k in range(3):  # tube ports on its back, cut tubes hanging
    y0 = -1.0 + 1.6 * k
    gear.append(tube("Port", [(0.0, y0, 6.45), (0.0, y0, 6.75)], [0.28, 0.24], sides=8))
    gear.append(tube("Hose", [(0.0, y0, 6.75), (0.5, y0 + 0.4, 7.0), (1.4, y0 + 0.8, 6.2), (1.9, y0 + 1.0, 5.2)], [0.1, 0.1, 0.09, 0.08], sides=6))
EYES = [((0.6 * x, -7.9, 8.95), x) for x in (1, -1)]
eyes = [uv_sphere("Eye%d" % i, c, 0.17, (12, 8)) for i, (c, x) in enumerate(EYES)]
tick("parts")

if MODE == "preview":
    for o in [body, jaw] + [w for w, _ in wings] + [m for m, _ in membranes]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "specx_shape_34.png"), (0, 0, 4.5), 40)
    preview(os.path.join(OUT, "specx_shape_head.png"), (0, -8, 8.4), 9, direction=(-0.6, -1, 0.2))
    sys.exit(0)

body_lo = duplicate(body, NAME)
remesh(body, 0.035)
remesh(body_lo, 0.12, smooth_iters=2, smooth_factor=0.4)
jaw_lo = duplicate(jaw, "JawLo")
remesh(jaw, 0.02)
remesh(jaw_lo, 0.06, smooth_iters=1, smooth_factor=0.3)
wing_lo = []
for o, s in wings:
    lo_ = duplicate(o, o.name + "Lo")
    remesh(o, 0.025)
    remesh(lo_, 0.08, smooth_iters=1, smooth_factor=0.3)
    wing_lo.append((lo_, s))
tick("remesh")

# ================================================================== colour
SKIN = srgb((150, 140, 160))   # pale grey-violet
DARK = srgb((78, 70, 92))
BELLY = srgb((196, 186, 196))
VEIN = srgb((70, 220, 200))
SCAR = srgb((120, 70, 80))


def body_paint(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n1 = noise3(P, 0.6, octaves=3)
    n2 = noise3(P, 2.2, octaves=2)
    c = mix(SKIN, DARK, smooth(0.15, 0.55, n1) * 0.7 + smooth(0.2, 0.7, N[:, 2]) * 0.3)
    c = mix(c, BELLY, smooth(-0.2, -0.7, N[:, 2]) * 0.8)
    veins = smooth(0.035, 0.0, np.abs(noise3(P, 1.4, octaves=2) - 0.5)) * smooth(0.4, -0.2, N[:, 2])
    c = mix(c, VEIN, veins * 0.75)
    sac = smooth(1.2, 0.6, np.linalg.norm(P - np.array([0, -3.6, 4.2]), axis=1))
    c = mix(c, srgb((120, 230, 210)), sac * 0.7)
    scar = smooth(0.06, 0.0, np.abs(x - 0.15 * np.sin(y * 2))) * smooth(-1.0, 1.5, y) * smooth(0.3, 0.7, N[:, 2])
    c = mix(c, SCAR, scar * 0.8)
    c = c * (1 + 0.07 * n2[:, None])
    rough = 0.5 + 0.12 * n1 - 0.15 * sac
    glow = np.clip(veins * 0.6 + sac, 0, 1)
    return np.clip(c, 0, 1), np.clip(rough, 0.3, 0.9), glow


col, rough, glow = body_paint(body)
paint(body, "Col", col)
paint(body, "Rough", np.repeat(rough[:, None], 3, 1))
set_detail(body, "leather", scale=60.0)
his = [body]
P = verts_np(jaw)
paint(jaw, "Col", mix(np.tile(SKIN, (len(P), 1)), BELLY, 0.5))
paint(jaw, "Rough", np.full((len(P), 3), 0.5))
set_detail(jaw, "leather", scale=80.0)
his.append(jaw)
for o, s in wings:
    P = verts_np(o)
    paint(o, "Col", np.tile(DARK, (len(P), 1)))
    paint(o, "Rough", np.full((len(P), 3), 0.5))
    set_detail(o, "leather", scale=90.0)
    his.append(o)
for mo, s in membranes:
    hh = hi_copy(mo, 1)
    P = verts_np(hh)
    vein = smooth(0.04, 0.0, np.abs(noise3(P, 0.9, octaves=2) - 0.5))
    c = mix(np.tile(srgb((176, 150, 168)), (len(P), 1)), srgb((110, 80, 110)), vein * 0.8)
    paint(hh, "Col", c)
    paint(hh, "Rough", np.full((len(P), 3), 0.55))
    set_detail(hh, "flesh")
    his.append(hh)


def flat(objs, rgb, r, kind=None, **kp):
    for o in objs:
        hh = hi_copy(o, 1)
        paint_flat(hh, rgb, r)
        if kind:
            set_detail(hh, kind, **kp)
        his.append(hh)


flat(horns, (70, 64, 70), 0.45)
flat(spikes, (90, 80, 100), 0.5)
flat([c for c, _ in claws], (40, 36, 40), 0.4)
flat([t for t, _ in teeth], (214, 208, 190), 0.45)
flat([collar], (150, 150, 156), 0.3, "iron")
flat([tag], (200, 200, 190), 0.3)
flat([g for g in gear if g.name.startswith("Port")], (160, 164, 170), 0.3, "iron")
flat([g for g in gear if g.name.startswith("Hose")], (60, 170, 160), 0.35)
for i, (c, sx) in enumerate(EYES):  # slit-pupil gold eye
    hh = hi_copy(eyes[i], 2)
    eye_paint(hh, c, (0.9 * sx, -0.4, 0.1), iris=(230, 190, 60), ring=(140, 90, 20), sclera=(210, 170, 60), iris_cos=0.3, pupil_cos=0.9)
    his.append(hh)
tick("paint")

decimate(body_lo, 7000)
decimate(jaw_lo, 600)
arm = armature(NAME, BONES)
spike_lo = join(spikes, "SpecSpikes")
body_all = join([body_lo, spike_lo], NAME)
skin_auto(body_all, arm, exclude=("Root", "Jaw") + tuple("Wing_%s_%s" % (s, p) for s in "LR" for p in ("Upper", "Lower", "Hand")))
parts = [body_all]
for (o, s), (mo, _) in zip(wing_lo, membranes):
    decimate(o, 1000)
    decimate(mo, 900)
    wo = join([o, mo], "Wing" + s)
    skin_auto(wo, arm, exclude=tuple(n for n, p, h, t in BONES if not n.startswith("Wing_%s" % s)))
    parts.append(wo)
for c, bn in claws:
    skin_rigid(c, arm, bn)
    parts.append(c)
rigid = [(t, bn) for t, bn in teeth] + [(h, "Head") for h in horns] + [(jaw_lo, "Jaw"), (eyes[0], "Head"), (eyes[1], "Head"),
                                                                          (collar, "Neck"), (tag, "Neck")]
rigid += [(g, "Spine") for g in gear if g.name.startswith(("Port", "Hose"))]
for o, bn in rigid:
    skin_rigid(o, arm, bn)
    select_only(o)
    bpy.ops.object.shade_smooth()
    parts.append(o)
lo = join(parts, NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.003)
scale_uv_islands(lo, lambda c: c.y < -6.5, 1.5)  # the head
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.08, ray=0.16)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "SpecimenX.json"), NAME, [lo], BONES,
               dict(version="realism-6", script="art/blender/scripts/real/specimenx.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 2) for v in lo.dimensions]))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "specx_lo_34.png"), (0, 0, 4.5), 40)
preview(os.path.join(OUT, "specx_lo_head.png"), (0, -8, 8.4), 9, direction=(-0.6, -1, 0.2))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "SpecimenXReal.blend"), compress=True)
tick("done")
