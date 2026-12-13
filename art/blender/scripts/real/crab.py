# Believable Gulf blue crab for the shared Snapper look (Crab, Clawster, Tank Crab), realism pass 4 (A-AI, a/realism-4).
# Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/crab.py -- <out_dir> <repo_root> [preview]
# Reference (photos of Gulf-coast blue crabs, Callinectes sapidus, and mud crabs): a wide, low carapace about 2.3x as
# wide as long with one long sharp spine at each side and 8 small teeth along the front edge; eyes on short stalks in
# sockets at the front; long blue claws held in front, fingers pointing forward, red-orange finger tips; three pairs
# of jointed walking legs (knees up, pointed tips) and a flat swimming paddle on the last pair. Olive-brown shell on
# top with darker mottling, bluish edges, cream-white underneath. Always wet: glossy.
# Same bone names as the old Snapper (BoneRig profile "Snapper"); every piece is rigidly weighted to one bone, like a
# real exoskeleton. The right claw's moving finger (Claw_R_Pincer, the profile's Jaw) is the lower finger, so the
# rig's "jaw open" (a downward pitch) opens the pinch. Barnacles and algae sit in a second mesh, SnapperCrust, that the
# game shows only on the bigger crabs (Config.BLENDER_MODELS.Snapper.CrustOn).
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
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "Snapper"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 1024
V = Vector

OLIVE = srgb((112, 106, 70))
MOTTLE = srgb((72, 74, 50))
RIMBLUE = srgb((78, 112, 128))
CREAM = srgb((232, 226, 206))
BLUE = srgb((62, 112, 178))
PALE = srgb((226, 232, 236))
RED = srgb((198, 74, 44))
LEGTOP = srgb((92, 116, 124))

BONES = [("Root", None, (0, 0, 0), (0, 0, 0.3)), ("Body", "Root", (0, 0, 0.62), (0, 0, 1.0))]
parts = []  # (low object, bone, crust?, hi object)


def add(lo, bone, hi, crust=False):
    parts.append((lo, bone, crust, hi))


# ------------------------------------------------------------------ carapace + underside (one metaball skin)
m = Meta("CrabShell", res=0.01)
m.ell((0, 0.02, 0.63), (0.74, 0.40, 0.15))          # the wide low dome
m.ell((0, -0.2, 0.64), (0.6, 0.22, 0.12))           # front edge: straighter, broad
m.ell((0, 0.24, 0.61), (0.42, 0.22, 0.12))          # back narrows
m.ell((0, 0.03, 0.55), (0.56, 0.36, 0.09))          # flat underside (plastron)
m.ell((0, -0.38, 0.56), (0.15, 0.08, 0.06))         # mouthparts
for s in (1, -1):
    m.ell((0.66 * s, -0.1, 0.63), (0.16, 0.16, 0.08))  # widening toward the side spines
shell = m.to_mesh("CrabShellMB")
SP = verts_np(shell)

# side spines and front teeth
teeth = []
for s in (1, -1):
    teeth.append(tube("Spine", [(0.8 * s, -0.11, 0.64), (0.98 * s, -0.14, 0.655), (1.12 * s, -0.16, 0.665)],
                      [0.05, 0.022, 0.004], sides=6))
    for k in range(8):
        t = (k + 0.5) / 8
        # along the front arc from the eye socket to the side spine
        p = V((s * (0.28 + 0.5 * t), -0.43 + 0.3 * t ** 1.4, 0.655))
        out = V((s * (0.35 + 0.65 * t), -(1 - t) * 0.9 - 0.15, 0)).normalized()
        L = 0.055 + 0.015 * (k == 7)
        teeth.append(tube("Tooth", [p - out * 0.03, p + out * L * 0.5, p + out * L], [0.03, 0.014, 0.003], sides=5))
for k in range(4):  # frontal teeth between the eyes
    x = (k - 1.5) * 0.07
    p = V((x, -0.46, 0.655))
    teeth.append(tube("Front", [p, p + V((0, -0.035, 0)), p + V((0, -0.05, -0.004))], [0.022, 0.012, 0.003], sides=5))

# eyes on short stalks
EYES = []
eyes, stalks = [], []
for s, side in ((1, "L"), (-1, "R")):
    a, b = V((0.17 * s, -0.38, 0.7)), V((0.205 * s, -0.47, 0.83))
    BONES.append(("EyeStalk_" + side, "Body", tuple(a), tuple(b)))
    stalks.append((tube("Stalk", [a, (a + b) / 2, b], [0.03, 0.026, 0.024], sides=6), "EyeStalk_" + side))
    c = b + V((0.003 * s, -0.006, 0.016))
    EYES.append((c, s))
    eyes.append((uv_sphere("Eye", c, 0.027, (10, 7)), "EyeStalk_" + side))  # realism-5: small, not big black balls


# ------------------------------------------------------------------ claws (chelipeds)
def claw_meshes(s, side):
    # realism-5 (boss: "claws too smooth and oversized"): 20% smaller about the shoulder, bumpy knuckles on the
    # wrist and palm, a row of blunt teeth along the inner edge of both fingers
    K = 0.8
    S = V((0.42 * s, -0.3, 0.57))

    def k(p):
        return S + (V(p) - S) * K
    E = k((0.86 * s, -0.5, 0.61))
    W = k((0.8 * s, -0.8, 0.62))
    P = k((0.72 * s, -1.08, 0.62))
    tip = k((0.63 * s, -1.42, 0.62))
    c = Meta("Claw" + side, res=0.007)
    c.limb([S, E], [0.06 * K, 0.07 * K], step=0.02)          # merus (the long arm)
    c.ball(E, 0.075 * K)
    c.limb([E, W], [0.07 * K, 0.08 * K], step=0.02)          # carpus (wrist)
    c.ball(W, 0.085 * K)
    c.ell((W + P) / 2, (0.085 * K, 0.17 * K, 0.11 * K), rot=(0, 0, 15 * s))  # the palm
    for j in range(7):  # knuckles: two rows of bumps along the top of the palm, a few on the wrist
        t = 0.1 + 0.13 * j
        q = W.lerp(P, t)
        for side_off in (-1, 1):
            c.ball(q + V((0.035 * side_off, 0.0, 0.075 * K + 0.01)), 0.022)
    for j in range(4):
        q = E.lerp(W, 0.25 + 0.2 * j) + V((0.0, 0.0, 0.06 * K))
        c.ball(q, 0.02)
    c.limb([P + V((0, 0, 0.032)), (P + tip) / 2 + V((0, 0, 0.028)), tip + V((0, 0, 0.016))], [0.04, 0.027, 0.01], step=0.012)
    arm_o = c.to_mesh("ClawArm" + side)
    d = Meta("Dactyl" + side, res=0.007)
    hinge = P + V((0, 0.016, -0.04))
    d.limb([hinge, (hinge + tip) / 2 + V((0, 0, -0.028)), tip + V((0, -0.008, -0.016))], [0.04, 0.027, 0.01], step=0.012)
    dac = d.to_mesh("Dactyl" + side)
    spines, dteeth = [], []
    for j in range(6):  # blunt teeth on the inner edges: down from the fixed finger, up from the moving one
        t = 0.12 + 0.13 * j
        a = (P + V((0, 0, 0.032))).lerp(tip + V((0, 0, 0.016)), t)
        r = 0.013 * (1 - 0.4 * t)
        spines.append(tube("ClawTooth", [a, a + V((0, 0, -0.022)), a + V((0, -0.004, -0.032))], [r, r * 0.6, r * 0.2], sides=5))
        b = hinge.lerp(tip + V((0, -0.008, -0.016)), t + 0.05) + V((0, 0, -0.015))
        dteeth.append(tube("ClawTooth", [b, b + V((0, 0, 0.022)), b + V((0, -0.004, 0.032))], [r, r * 0.6, r * 0.2], sides=5))
    for j in range(5):  # sharp spines along the merus and on the wrist (blue crabs have them)
        q = S.lerp(E, 0.2 + 0.15 * j) + V((0, -0.04, 0.035))
        spines.append(tube("ClawSpine", [q, q + V((0.0, -0.025, 0.025)), q + V((0, -0.04, 0.04))], [0.014, 0.007, 0.002], sides=4))
    q = W + V((0.05 * s, -0.016, 0.04))
    spines.append(tube("ClawSpine", [q, q + V((0.035 * s, 0, 0.025)), q + V((0.06 * s, 0, 0.04))], [0.018, 0.008, 0.002], sides=4))
    BONES.append(("Claw_%s_Upper" % side, "Body", tuple(S), tuple(P)))
    BONES.append(("Claw_%s_Pincer" % side, "Claw_%s_Upper" % side, tuple(hinge), tuple(tip + V((0, -0.01, -0.02)))))
    return arm_o, dac, (spines, dteeth), (S, E, W, P, tip)


claws = {}
for s, side in ((1, "L"), (-1, "R")):
    claws[side] = claw_meshes(s, side)

# ------------------------------------------------------------------ walking legs + swimming paddles
legs = []
for s, side in ((1, "L"), (-1, "R")):
    for i, (y, dy) in enumerate(((-0.13, -0.16), (0.04, 0.0), (0.2, 0.14))):
        cx = V((0.52 * s, y, 0.56))
        knee = V((0.95 * s, y + dy * 0.35, 0.76))
        ank = V((1.18 * s, y + dy * 0.75, 0.42))
        tipp = V((1.3 * s, y + dy, 0.0))
        up = tube("LegU", [cx, cx.lerp(knee, 0.5), knee.lerp(cx, 0.08), knee], [0.05, 0.05, 0.048, 0.04], sides=7)
        lo_ = tube("LegL", [knee, knee.lerp(ank, 0.1), ank.lerp(knee, 0.12), ank, ank.lerp(tipp, 0.5), tipp],
                   [0.045, 0.04, 0.036, 0.038, 0.025, 0.005], sides=7)
        n = "Leg_%s%d" % (side, i + 1)
        BONES.append((n + "_Upper", "Body", tuple(cx), tuple(knee)))
        BONES.append((n + "_Lower", n + "_Upper", tuple(knee), tuple(tipp)))
        legs.append((up, n + "_Upper"))
        legs.append((lo_, n + "_Lower"))
    # the last pair: flat swimming paddles (blue crabs swim), held up behind
    a, b = V((0.45 * s, 0.32, 0.55)), V((0.78 * s, 0.52, 0.64))
    legs.append((tube("Paddle", [a, a.lerp(b, 0.5), b], [0.04, 0.035, 0.03], sides=6), "Body"))
    pad = uv_sphere("PaddleBlade", (0.93 * s, 0.64, 0.64), 1.0, (10, 6), scale=(0.13, 0.085, 0.014))
    legs.append((pad, "Body"))

# ------------------------------------------------------------------ crust: barnacles + algae (shown on the big crabs)
rng = np.random.default_rng(11)
crust = []
top = SP[SP[:, 2] > 0.7]
spots = []
for _ in range(400):
    p = top[rng.integers(len(top))]
    if abs(p[0]) < 0.6 and p[1] > -0.25 and all(np.linalg.norm(p - q) > 0.11 for q in spots):
        spots.append(p)
    if len(spots) >= 13:
        break
for p in spots:
    r = rng.uniform(0.035, 0.06)
    base = V(p) + V((0, 0, -0.01))
    crust.append((tube("Barnacle", [base, base + V((0, 0, r * 0.7)), base + V((0, 0, r * 1.1))], [r, r * 0.75, r * 0.45], sides=7), "Body"))
S_, E_, W_, P_, T_ = claws["R"][3]
for k in range(4):  # a few on the right claw's palm
    q = W_.lerp(P_, 0.2 + 0.2 * k) + V((0, 0, 0.085))
    r = 0.028
    crust.append((tube("Barnacle", [q, q + V((0, 0, r * 0.7)), q + V((0, 0, r * 1.1))], [r, r * 0.75, r * 0.45], sides=6), "Claw_R_Upper"))
back = SP[(SP[:, 1] > 0.33) & (SP[:, 2] > 0.58) & (SP[:, 2] < 0.66)]
for k in range(9):  # algae strands trailing off the back edge
    p = V(back[rng.integers(len(back))])
    sx = rng.uniform(-0.03, 0.03)
    L = rng.uniform(0.12, 0.22)
    crust.append((tube("Algae", [p, p + V((sx, L * 0.5, -0.03)), p + V((sx * 2, L, -0.08))], [0.014, 0.01, 0.003], sides=4), "Body"))
tick("parts")

if MODE == "preview":
    preview(os.path.join(OUT, "crab_shape_34.png"), (0, -0.2, 0.5), 6)
    sys.exit(0)

# ------------------------------------------------------------------ high / low, paint, per-pixel detail
shell_lo = duplicate(shell, "ShellLo")
remesh(shell, 0.008)
remesh(shell_lo, 0.03, smooth_iters=1, smooth_factor=0.4)
P = verts_np(shell)
x, y, z = P[:, 0], P[:, 1], P[:, 2]
# the carapace's regions: shallow grooves (the H between the gastric and cardiac areas, the branchial ridges)
groove = smooth(0.03, 0.0, np.abs(np.abs(x) - 0.22)) * smooth(-0.3, -0.1, y) * smooth(0.3, 0.15, y)
groove += smooth(0.025, 0.0, np.abs(y - 0.06)) * smooth(0.24, 0.18, np.abs(x))
groove += smooth(0.03, 0.0, np.abs(np.abs(x) - 0.48 - 0.25 * y)) * smooth(-0.15, 0.0, y) * smooth(0.3, 0.2, y)
displace(shell, -0.008 * np.clip(groove, 0, 1) * (z > 0.66))
tick("shell")


def shell_paint(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n1 = noise3(P, 5.0, octaves=3)
    n2 = noise3(P + 2.3, 16.0, octaves=2)
    up = N[:, 2]
    c = mix(np.tile(CREAM, (len(P), 1)), OLIVE, smooth(-0.15, 0.25, up))
    c = mix(c, MOTTLE, smooth(0.15, 0.6, n1) * smooth(0.2, 0.5, up) * 0.7)
    rim = smooth(0.55, 0.8, np.hypot(x / 0.95, y / 0.5)) * smooth(-0.1, 0.3, up)
    c = mix(c, RIMBLUE, rim * 0.55)
    c = c * (1 + 0.08 * n2[:, None])
    # underside: the abdomen apron (a T shape) a touch yellower; mouthparts brownish
    apron = smooth(0.0, -0.4, up) * smooth(0.12, 0.08, np.abs(x)) * smooth(-0.15, 0.05, y)
    c = mix(c, srgb((220, 206, 170)), apron * 0.6)
    mouth = smooth(0.0, -0.3, up) * smooth(-0.3, -0.38, y)
    c = mix(c, srgb((150, 110, 80)), mouth * 0.6)
    rough = 0.32 + 0.08 * n2 + 0.15 * smooth(0.0, -0.5, up)
    return np.clip(c, 0, 1), np.clip(rough, 0, 1)


col, rough = shell_paint(shell)
paint(shell, "Col", col)
paint(shell, "Rough", np.repeat(rough[:, None], 3, 1))
set_detail(shell, "shell", gran=120.0, pits=34.0, wet=0.2, bump=0.9, dist=0.006)
decimate(shell_lo, 1250)
add(shell_lo, "Body", shell)


def limb_paint(h, tipred=0.0, tip_at=None, tip_len=0.2, topc=BLUE):
    P = verts_np(h)
    N = normals_np(h)
    n = noise3(P, 14.0, octaves=2)
    up = N[:, 2]
    c = mix(np.tile(PALE, (len(P), 1)), topc, smooth(-0.3, 0.35, up))
    if tip_at is not None:
        d = np.linalg.norm(P - np.array(tip_at), axis=1)
        c = mix(c, RED, smooth(tip_len, tip_len * 0.35, d) * tipred)
    c = c * (1 + 0.07 * n[:, None])
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.repeat(np.clip(0.3 + 0.06 * n, 0, 1)[:, None], 3, 1))


for side, (arm_o, dac, spines, (S, E, W, Pp, tip)) in claws.items():
    alo = duplicate(arm_o, "ClawLo" + side)
    remesh(arm_o, 0.007)
    remesh(alo, 0.022, smooth_iters=1, smooth_factor=0.3)
    limb_paint(arm_o, 1.0, tip, 0.22)
    set_detail(arm_o, "shell", gran=220.0, pits=70.0, wet=0.22, bump=1.0, dist=0.007)
    decimate(alo, 380)
    add(alo, "Claw_%s_Upper" % side, arm_o)
    dlo = duplicate(dac, "DacLo" + side)
    remesh(dac, 0.006)
    remesh(dlo, 0.02, smooth_iters=1, smooth_factor=0.3)
    limb_paint(dac, 1.0, tip, 0.22)
    set_detail(dac, "shell", gran=220.0, pits=70.0, wet=0.22, bump=1.0, dist=0.007)
    decimate(dlo, 110)
    add(dlo, "Claw_%s_Pincer" % side, dac)
    for o in spines[0]:
        h = hi_copy(o, 1)
        paint_flat(h, (226, 214, 196), 0.3)
        add(o, "Claw_%s_Upper" % side, h)
    for o in spines[1]:
        h = hi_copy(o, 1)
        paint_flat(h, (226, 214, 196), 0.3)
        add(o, "Claw_%s_Pincer" % side, h)
for o in teeth:
    h = hi_copy(o, 1)
    P = verts_np(h)
    c = np.tile(OLIVE, (len(P), 1))
    tipd = np.linalg.norm(P - P[np.argmax(np.linalg.norm(P[:, :2], axis=1))], axis=1)
    c = mix(c, RED, smooth(0.05, 0.015, tipd) * 0.8)
    paint(h, "Col", c)
    paint(h, "Rough", np.full((len(P), 3), 0.3))
    set_detail(h, "shell", gran=200.0, pits=80.0, wet=0.2, bump=0.6, dist=0.004)
    add(o, "Body", h)
for o, bn in stalks:
    h = hi_copy(o, 1)
    paint_flat(h, (110, 112, 84), 0.35)
    add(o, bn, h)
for o, bn in eyes:
    h = hi_copy(o, 2)
    P = verts_np(h)
    c = np.tile(srgb((62, 38, 22)), (len(P), 1))  # realism-5: glossy dark brown
    c = mix(c, srgb((112, 84, 52)), smooth(0.0, -0.025, P[:, 2] - P[:, 2].mean()) * 0.5)  # paler underneath
    paint(h, "Col", c)
    paint(h, "Rough", np.full((len(P), 3), 0.05))  # glossy wet eye
    add(o, bn, h)
for o, bn in legs:
    h = hi_copy(o, 1)
    P = verts_np(h)
    tipz = P[np.argmin(P[:, 2])]
    limb_paint(h, 0.5 if "Paddle" not in o.name else 0.0, tipz, 0.12, topc=LEGTOP)
    set_detail(h, "shell", gran=180.0, pits=60.0, wet=0.2, bump=0.6, dist=0.004)
    add(o, bn, h)
for o, bn in crust:
    h = hi_copy(o, 1)
    P = verts_np(h)
    if "Algae" in o.name:
        paint_flat(h, (58, 96, 40), 0.55, var=0.2)
    else:
        zt = P[:, 2] - P[:, 2].min()
        c = mix(np.tile(srgb((200, 194, 172)), (len(P), 1)), srgb((60, 56, 50)), smooth(0.8, 1.0, zt / max(zt.max(), 1e-4)))
        paint(h, "Col", c)
        paint(h, "Rough", np.full((len(P), 3), 0.8))
    set_detail(h, "crust", scale=70.0)
    add(o, bn, h, crust=True)
tick("paint")

# ------------------------------------------------------------------ rig: every piece rigid on its bone
arm = armature(NAME, BONES)
los = []
for lo, bn, cr, hi in parts:
    skin_rigid(lo, arm, bn)
    lo.data.materials.clear()
    lo.data.materials.append(bpy.data.materials.get("M_Crust") or bpy.data.materials.new("M_Crust") if cr else
                             bpy.data.materials.get("M_Shell") or bpy.data.materials.new("M_Shell"))
    select_only(lo)
    bpy.ops.object.shade_smooth()
    los.append(lo)
his = [hi for _, _, _, hi in parts]
lo = join(los, NAME)
crust_faces = [p.index for p in lo.data.polygons if lo.data.materials[p.material_index].name == "M_Crust"]
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.005)
scale_uv_islands(lo, lambda c: c.y < -0.75 or (c.z > 0.8 and abs(c.x) < 0.3), 1.5)  # claws and eyes get more texels
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 1024, ext=0.03, ray=0.08)
save_512(base)
fbx_material(lo, base, NAME)

# split the crust off into its own mesh (same atlas, same bones)
cr_o = duplicate(lo, NAME + "Crust")
cr_o.parent = arm
for o, keep_crust in ((lo, False), (cr_o, True)):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.faces.ensure_lookup_table()
    cs = set(crust_faces)
    kill = [f for f in bm.faces if (f.index in cs) != keep_crust]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(o.data)
    bm.free()
if not any(md.type == "ARMATURE" for md in cr_o.modifiers):
    md = cr_o.modifiers.new("Armature", "ARMATURE")
    md.object = arm
export_fbx([lo, cr_o], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "SnapperReal.json"), NAME, [lo, cr_o], BONES,
               dict(script="art/blender/scripts/real/crab.py (+ rlib.py, rdetail.py)", unweighted_verts=bad,
                    texture=TEX, version="realism-4", size_studs=[round(v, 2) for v in lo.dimensions],
                    notes="Rigid exoskeleton weights (1 bone per piece). Claw_R_Pincer = the lower (moving) finger: "
                          "a downward pitch opens the pinch. SnapperCrust = barnacles + algae, shown on big crabs."))
for h in his:
    h.hide_render = True
pbr_preview_material(lo, base)
pbr_preview_material(cr_o, base)
preview(os.path.join(OUT, "crab_lo_34.png"), (0, -0.3, 0.5), 5.5)
preview(os.path.join(OUT, "crab_lo_front.png"), (0, -0.7, 0.55), 2.6, direction=(-0.45, -1, 0.45))
cr_o.hide_render = True
preview(os.path.join(OUT, "crab_lo_clean.png"), (0, -0.3, 0.5), 5.5)
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "SnapperReal.blend"), compress=True)
tick("done")
