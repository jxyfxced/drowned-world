# Shellback, The Scoreboard crab (story.md Act I). Remake 2026-12-13 (a/remake-shellback, the boss: "I don't want them
# to look as stiff ... mouths and jaws ... head animations ... things on their body connected to their body ... the
# inside of their mouths visible, but mostly black").
#   blender -b --factory-startup --python art/blender/scripts/real/shellback.py -- <out_dir> <repo_root> [preview]
# A real giant crab (a king / box crab build): a wide spiny red-orange carapace, cream underneath, one huge crusher claw
# (its right) and a smaller cutter claw, four pairs of jointed walking legs, two long eye stalks that turn (each with an
# old stadium floodlight grown onto it: the left one is the server's glowing Eye), two pairs of antennae, and a real
# crab mouth: two hinged mouth plates (the third maxillipeds) that swing open like doors over a near-black matte mouth
# with dark mandibles inside. Barnacles, algae strands and a wet shell. The stadium scoreboard it carries as its shell
# is the server's Scoreboard model (stuck on MARCH 14), planted in its back, so the carapace top stays low at the back.
# Built in the old CrabBodyHD box (90 x 48 x 65 studs) at 1/33.3 scale: x +-1.35, front y -1.10 .. back 0.85,
# z 0 (leg tips, under water) .. 1.44 (lamps on the eye stalks). Front = -Y (Roblox -Z), left = +X (Roblox -X).
# Bones: Root, Body > EyeStalk_L/R, Antenna_L/R, Mouth (mandibles), Mouth_L/R (mouth plates, hinged on the outer edge),
# Claw_L/R_Upper (merus) > Claw_*_Hand (carpus + palm + fixed finger) > Claw_*_Pincer (moving finger, on top),
# Leg_L1..L4/R1..R4_Upper > _Lower. Every bone except Root has skin; joints blend over the joint (no gaps), every piece
# is sunk into the piece it grows from.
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
NAME = "Shellback"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 1024
V = Vector
rng = np.random.default_rng(14)  # MARCH 14

RED = srgb((176, 58, 34))
MAROON = srgb((112, 30, 26))
ORANGE = srgb((214, 104, 52))
CREAM = srgb((236, 216, 182))
IVORY = srgb((240, 228, 204))
TIPBLK = srgb((22, 16, 14))
MOUTH = srgb((13, 8, 8))
GUM = srgb((46, 20, 18))
MANDI = srgb((40, 24, 20))
BARN = srgb((206, 198, 176))
ALGAE = srgb((52, 92, 40))
IRON = srgb((52, 54, 56))
RUST = srgb((128, 70, 40))

BONES = [("Root", None, (0, 0, 0), (0, 0, 0.3)), ("Body", "Root", (0, -0.05, 0.55), (0, -0.05, 0.9))]
items = []  # (low object, weight spec, hi object) ; spec = ("rigid", bone) | ("chain", pts, names, centres)


def add(lo, spec, hi):
    items.append((lo, spec, hi))


def poly_t(P, pts):
    """0..1 along the polyline pts for each point of P (nearest segment)."""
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


def mk(name, verts, faces):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def rbox(name, c, size, bev=0.02):
    """a rounded box (lamp housings) centred at c, size (x, y, z)"""
    hx, hy, hz = (s / 2 for s in size)
    v = [(c[0] + sx * hx, c[1] + sy * hy, c[2] + sz * hz) for sz in (-1, 1) for sy in (-1, 1) for sx in (-1, 1)]
    f = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    o = mk(name, v, f)
    select_only(o)
    m = o.modifiers.new("Bv", "BEVEL")
    m.width = bev
    m.segments = 2
    bpy.ops.object.modifier_apply(modifier=m.name)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def barnacle(base, axis, r):
    ax = V(axis).normalized()
    b = V(base) - ax * 0.012
    return tube("Barnacle", [b, b + ax * r * 0.7, b + ax * r * 1.05], [r, r * 0.78, r * 0.42], sides=7)


# ------------------------------------------------------------------ carapace (one metaball skin)
def dome_z(x, y):
    q = 1 - (x / 0.92) ** 2 - ((y + 0.05) / 0.62) ** 2
    return 0.66 + 0.22 * math.sqrt(max(q, 0))


m = Meta("Shell", res=0.012)
m.ell((0, -0.05, 0.66), (0.92, 0.62, 0.22))          # the wide dome
m.ell((0, -0.42, 0.66), (0.62, 0.26, 0.17))          # the front: broad and blunt
m.ell((0, 0.32, 0.63), (0.72, 0.32, 0.15))           # the back narrows (the scoreboard stands here)
m.ell((0, -0.02, 0.53), (0.7, 0.5, 0.1))             # flat underside
m.ell((0, -0.66, 0.73), (0.11, 0.08, 0.05))          # rostrum between the eyes
LEGY = [-0.3, -0.08, 0.14, 0.34]
LEGDY = [-0.24, -0.07, 0.1, 0.3]
for s in (1, -1):
    for y in LEGY:
        m.ball((0.64 * s, y, 0.55), 0.1)               # leg sockets under the edge
    m.ball((0.5 * s, -0.45, 0.56), 0.12)              # claw sockets
MOUTHC = V((0, -0.64, 0.585))
m.ell(tuple(MOUTHC), (0.16, 0.1, 0.085), neg=True)    # the mouth: a pocket under the front edge
shell = m.to_mesh("ShellMB")

# spines: king-crab cones over the top, and teeth along the front side edges
spines = []
for _ in range(400):
    x, y = rng.uniform(-0.8, 0.8), rng.uniform(-0.6, 0.15)
    if (x / 0.86) ** 2 + ((y + 0.05) / 0.58) ** 2 > 1:
        continue
    if any((x - a) ** 2 + (y - b) ** 2 < 0.028 for a, b, _ in spines):
        continue
    spines.append((x, y, rng.uniform(0.025, 0.045)))
    if len(spines) >= 26:
        break
spine_objs = []
for x, y, r in spines:
    z = dome_z(x, y)
    n = V((x / 0.92 ** 2 * 0.22, (y + 0.05) / 0.62 ** 2 * 0.22, 0.6)).normalized()
    b = V((x, y, z)) - n * 0.02
    spine_objs.append(tube("Spine", [b, b + n * r * 0.9, b + n * r * 1.7], [r, r * 0.55, r * 0.12], sides=6))
for s in (1, -1):
    for k in range(5):
        t = (k + 0.5) / 5
        a = -0.95 + 1.0 * t  # angle round the front-side edge
        p = V((s * (0.3 + 0.62 * math.sin(a + 0.95)), -0.58 + 0.52 * t, 0.7 - 0.02 * k))
        out = V((s * (0.5 + 0.5 * t), -(1 - t) * 0.8 - 0.1, 0.15)).normalized()
        L = 0.07 + 0.02 * (k == 4)
        spine_objs.append(tube("Tooth", [p - out * 0.03, p + out * L * 0.5, p + out * L], [0.034, 0.016, 0.004], sides=6))

# ------------------------------------------------------------------ eye stalks, floodlights, antennae
eyes, stalk_objs, lamps, EYEC = [], [], [], {}
for s, side in ((1, "L"), (-1, "R")):
    a, b = V((0.15 * s, -0.55, 0.7)), V((0.42 * s, -0.68, 1.26))
    BONES.append(("EyeStalk_" + side, "Body", tuple(a), tuple(b)))
    pts = [a, a.lerp(b, 0.33) + V((0.02 * s, -0.02, 0)), a.lerp(b, 0.66), b]
    stalk_objs.append((tube("Stalk", pts, [0.06, 0.05, 0.045, 0.045], sides=8), side, pts))
    d = (b - a).normalized()
    c = b + d * 0.035
    EYEC[side] = c
    eyes.append((uv_sphere("Eye", c, 1.0, (14, 10), scale=(0.07, 0.07, 0.085)), side))
    # the floodlight grown onto the stalk, facing forward (the left one = the server's glowing Eye)
    lc = a.lerp(b, 0.52) + V((0.06 * s, -0.075, 0.0))
    hous = rbox("Lamp", lc, (0.24, 0.07, 0.16), 0.02)
    brk = tube("LampArm", [a.lerp(b, 0.5), lc + V((0, 0.025, 0))], [0.028, 0.032], sides=6)
    lamps.append((hous, brk, side, lc))
LAMP_L = lamps[0][3] + V((0, -0.04, 0))  # the face of the left lamp: the Eye panel rides here
ant = []
for s, side in ((1, "L"), (-1, "R")):
    a = V((0.06 * s, -0.66, 0.66))
    pts = [a, a + V((0.04 * s, -0.12, 0.05)), a + V((0.12 * s, -0.24, 0.14)), a + V((0.22 * s, -0.34, 0.26)),
           a + V((0.3 * s, -0.42, 0.36))]
    BONES.append(("Antenna_" + side, "Body", tuple(pts[1]), tuple(pts[-1])))
    ant.append((tube("Antenna", pts, [0.022, 0.016, 0.011, 0.007, 0.003], sides=6), side, pts))
    a2 = V((0.11 * s, -0.66, 0.64))  # the short pair (antennules), folded
    pts2 = [a2, a2 + V((0.03 * s, -0.08, 0.02)), a2 + V((0.07 * s, -0.13, 0.07))]
    ant.append((tube("Antennule", pts2, [0.016, 0.011, 0.005], sides=5), side, pts2))

# ------------------------------------------------------------------ the mouth: mandibles + two hinged plates
BONES.append(("Mouth", "Body", (0, -0.56, 0.585), (0, -0.68, 0.585)))
mandibles = [uv_sphere("Mandible", (0.055 * s, -0.6, 0.585), 1.0, (12, 8), scale=(0.06, 0.05, 0.065)) for s in (1, -1)]
plates, HINGE = [], {}
for s, side in ((1, "L"), (-1, "R")):
    h = V((0.17 * s, -0.69, 0.585))
    HINGE[side] = h
    BONES.append(("Mouth_" + side, "Body", tuple(h), tuple(h + V((-0.15 * s, 0, 0)))))
    pm = Meta("Plate" + side, res=0.006)
    pm.ell((0.09 * s, -0.705, 0.59), (0.095, 0.02, 0.085), rot=(0, 0, -8 * s))
    pm.ell((0.16 * s, -0.69, 0.585), (0.035, 0.03, 0.07))  # the hinge knuckle, sunk in the shell rim
    po = pm.to_mesh("Plate" + side)
    bristles = []
    plates.append((po, bristles, side))


# ------------------------------------------------------------------ claws (big crusher on its right = -X)
def claw(s, side, K):
    S = V((0.5 * s, -0.45, 0.56))

    def k(p):
        return S + (V(p) - S) * K
    E = k((0.88 * s, -0.6, 0.6))
    W = k((0.8 * s, -0.86, 0.63))
    P = k((0.58 * s, -1.0, 0.64))
    tip = k((0.34 * s, -1.1, 0.6))
    c = Meta("Claw" + side, res=0.008)
    c.limb([S, E], [0.075 * K, 0.085 * K], step=0.02)          # merus
    c.ball(E, 0.09 * K)
    c.limb([E, W], [0.085 * K, 0.105 * K], step=0.02)          # carpus
    c.ball(W, 0.11 * K)
    mid = (W + P) / 2
    yaw = math.degrees(math.atan2((P - W).x, -(P - W).y))
    c.ell(mid, (0.13 * K, 0.17 * K, 0.135 * K), rot=(0, 0, -yaw))  # the palm (propodus)
    low = [P + V((0, 0, -0.04 * K)), (P + tip) / 2 + V((0, 0, -0.035 * K)), tip + V((0, 0, -0.02 * K))]
    c.limb(low, [0.06 * K, 0.04 * K, 0.014 * K], step=0.014)    # the fixed finger (pollex), below
    for j in range(6):  # knuckle rows along the palm top
        q = W.lerp(P, 0.1 + 0.15 * j)
        for o in (-1, 1):
            c.ball(q + V((0.05 * o * K, 0, 0.12 * K)), 0.026 * K)
    arm_o = c.to_mesh("ClawArm" + side)
    hinge = P + V((0, 0.01, 0.045 * K))
    up = [hinge, (hinge + tip) / 2 + V((0, 0, 0.04 * K)), tip + V((0, -0.01, 0.015 * K))]
    d = Meta("Dactyl" + side, res=0.007)
    d.limb(up, [0.058 * K, 0.04 * K, 0.013 * K], step=0.013)
    dac = d.to_mesh("Dactyl" + side)
    teeth_fix, teeth_dac = [], []
    for j in range(5):  # blunt crushing teeth on the inner edges
        t = 0.15 + 0.16 * j
        r = 0.022 * K * (1 - 0.4 * t)
        a = V(low[0]).lerp(V(low[2]), t) + V((0, 0, 0.03 * K))
        teeth_fix.append(tube("ClawTooth", [a - V((0, 0, 0.012)), a + V((0, 0, 0.012 * K)), a + V((0, 0, 0.026 * K))],
                              [r, r * 0.7, r * 0.25], sides=6))
        b = V(up[0]).lerp(V(up[2]), t + 0.04) - V((0, 0, 0.03 * K))
        teeth_dac.append(tube("ClawTooth", [b + V((0, 0, 0.012)), b - V((0, 0, 0.012 * K)), b - V((0, 0, 0.026 * K))],
                              [r, r * 0.7, r * 0.25], sides=6))
    sp = []
    for j in range(4):  # spines along the merus top
        q = S.lerp(E, 0.3 + 0.18 * j) + V((0, -0.03, 0.07 * K))
        sp.append(tube("ClawSpine", [q - V((0, 0, 0.02)), q + V((0, -0.015, 0.03 * K)), q + V((0, -0.025, 0.05 * K))],
                       [0.02 * K, 0.01 * K, 0.002], sides=5))
    BONES.append(("Claw_%s_Upper" % side, "Body", tuple(S), tuple(E)))
    BONES.append(("Claw_%s_Hand" % side, "Claw_%s_Upper" % side, tuple(E), tuple(P)))
    BONES.append(("Claw_%s_Pincer" % side, "Claw_%s_Hand" % side, tuple(hinge), tuple(up[2])))
    return dict(arm=arm_o, dac=dac, tf=teeth_fix, td=teeth_dac, sp=sp, pts=[S, E, W, P, tip], tip=tip, K=K)


claws = {"L": claw(1, "L", 0.74), "R": claw(-1, "R", 1.0)}

# ------------------------------------------------------------------ four pairs of walking legs
legs = []
for s, side in ((1, "L"), (-1, "R")):
    for i, (y, dy) in enumerate(zip(LEGY, LEGDY)):
        c0 = V((0.56 * s, y, 0.55))
        knee = V((1.0 * s, y + dy * 0.35, 0.86))
        ank = V((1.22 * s, y + dy * 0.72, 0.5))
        tipp = V((1.33 * s, y + dy, 0.02))
        pts = [c0, c0.lerp(knee, 0.3), c0.lerp(knee, 0.62), knee.lerp(c0, 0.08), knee, knee.lerp(ank, 0.08),
               knee.lerp(ank, 0.5), ank.lerp(knee, 0.08), ank, ank.lerp(tipp, 0.08), ank.lerp(tipp, 0.55), tipp]
        rad = [0.07, 0.068, 0.066, 0.058, 0.064, 0.056, 0.058, 0.05, 0.054, 0.044, 0.03, 0.006]
        o = tube("Leg", pts, rad, sides=8)
        n = "Leg_%s%d" % (side, i + 1)
        BONES.append((n + "_Upper", "Body", tuple(c0.lerp(knee, 0.25)), tuple(knee)))
        BONES.append((n + "_Lower", n + "_Upper", tuple(knee), tuple(tipp)))
        legs.append((o, n, pts, t_of(pts, knee)))

# ------------------------------------------------------------------ crust: barnacles + algae
crust = []  # (object, bone)
top = verts_np(shell)
top = top[(top[:, 2] > 0.74) & (top[:, 1] < 0.2)]
spots = []
for _ in range(600):
    p = top[rng.integers(len(top))]
    if all(np.linalg.norm(p - q) > 0.12 for q in spots) and all((p[0] - x) ** 2 + (p[1] - y) ** 2 > 0.006 for x, y, _ in spines):
        spots.append(p)
    if len(spots) >= 14:
        break
for p in spots:
    n = V((p[0] / 0.92 ** 2 * 0.22, (p[1] + 0.05) / 0.62 ** 2 * 0.22, 0.6)).normalized()
    crust.append((barnacle(V(p), n, rng.uniform(0.03, 0.055)), "Body"))
for side, cl in claws.items():
    S_, E_, W_, P_, T_ = cl["pts"]
    for k in range(4 if side == "R" else 2):
        q = W_.lerp(P_, 0.15 + 0.22 * k) + V((0.06 * (1 if k % 2 else -1) * cl["K"], 0, 0.14 * cl["K"]))
        crust.append((barnacle(q, (0.1 * (1 if k % 2 else -1), 0, 1), 0.03 * cl["K"]), "Claw_%s_Hand" % side))
for o, n, pts, kt in legs[::3]:
    q = V(pts[2]) + V((0, 0, 0.05))
    crust.append((barnacle(q, (0, 0, 1), 0.026), n + "_Upper"))
algae = []
edge = verts_np(shell)
edge = edge[(edge[:, 2] > 0.5) & (edge[:, 2] < 0.62) & (np.hypot(edge[:, 0] / 0.9, (edge[:, 1] + 0.05) / 0.6) > 0.9)]
for k in range(14):
    p = V(edge[rng.integers(len(edge))])
    out = V((p.x, p.y + 0.05, 0)).normalized()
    L = rng.uniform(0.12, 0.26)
    algae.append(tube("Algae", [p - out * 0.02, p + out * 0.03 + V((0, 0, -L * 0.4)), p + out * 0.05 + V((rng.uniform(-0.03, 0.03), 0, -L))],
                      [0.016, 0.011, 0.003], sides=4))
tick("parts")

if MODE == "preview":
    preview(os.path.join(OUT, "shellback_shape_34.png"), (0, -0.2, 0.6), 6.2)
    preview(os.path.join(OUT, "shellback_shape_front.png"), (0, -0.7, 0.62), 1.9, direction=(-0.25, -1, 0.15))
    sys.exit(0)

# ================================================================== high / low and paint
shell_lo = duplicate(shell, "ShellLo")
remesh(shell, 0.0085)
remesh(shell_lo, 0.028, smooth_iters=1, smooth_factor=0.4)
P = verts_np(shell)
x, y, z = P[:, 0], P[:, 1], P[:, 2]
groove = smooth(0.03, 0.0, np.abs(np.abs(x) - 0.24)) * smooth(-0.4, -0.15, y) * smooth(0.25, 0.1, y)
groove += smooth(0.025, 0.0, np.abs(y - 0.02)) * smooth(0.26, 0.18, np.abs(x))
displace(shell, -0.01 * np.clip(groove, 0, 1) * (z > 0.7))
tick("shell")


def in_mouth(P):
    q = (P - np.array(tuple(MOUTHC))) / np.array([0.2, 0.13, 0.11])
    return np.linalg.norm(q, axis=1)


def shell_paint(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n1 = noise3(P, 4.0, octaves=3)
    n2 = noise3(P + 2.3, 14.0, octaves=2)
    up = N[:, 2]
    c = mix(np.tile(CREAM, (len(P), 1)), ORANGE, smooth(-0.35, 0.05, up))
    c = mix(c, RED, smooth(0.0, 0.45, up))
    c = mix(c, MAROON, smooth(0.15, 0.6, n1) * smooth(0.25, 0.6, up) * 0.65)
    c = c * (1 + 0.08 * n2[:, None])
    wl = 0.56 + 0.03 * n1  # an old green water stain low on the sides
    c = mix(c, c * 0.6 + ALGAE * 0.4, smooth(wl + 0.04, wl - 0.02, z) * smooth(0.6, 0.85, np.hypot(x / 0.9, (y + 0.05) / 0.6)) * 0.6)
    mr = in_mouth(P)
    mo = smooth(1.05, 0.75, mr) * smooth(-0.1, -0.5, N[:, 1] * -1 + 0.0)  # inside the pocket, facing in
    mo = np.maximum(mo, smooth(0.95, 0.7, mr))
    c = mix(c, GUM, smooth(1.25, 1.0, mr) * 0.7)
    c = mix(c, MOUTH * (1 + 0.6 * np.clip(n2, 0, 1))[:, None], mo)
    rough = 0.3 + 0.08 * n2 + 0.2 * smooth(0.0, -0.6, up)
    rough = np.where(mo > 0.5, 0.92, rough)
    return np.clip(c, 0, 1), np.clip(rough, 0, 1), mo


col, rough, mo = shell_paint(shell)
paint(shell, "Col", col)
paint(shell, "Rough", np.repeat(rough[:, None], 3, 1))
attr_float(shell, "Inside", mo)
set_detail(shell, "shell", alt="flesh", alt_mask="Inside", alt_p=dict(scale=40.0), gran=95.0, pits=26.0, wet=0.22,
           bump=0.9, dist=0.007)
decimate(shell_lo, 4400)
add(shell_lo, ("rigid", "Body"), shell)


def limb_paint(h, tip_at=None, tip_len=0.2, tipc=TIPBLK, rough=0.3):
    P = verts_np(h)
    N = normals_np(h)
    n = noise3(P, 12.0, octaves=2)
    up = N[:, 2]
    c = mix(np.tile(CREAM, (len(P), 1)), ORANGE, smooth(-0.4, 0.1, up))
    c = mix(c, RED, smooth(0.05, 0.5, up))
    c = mix(c, MAROON, smooth(0.2, 0.7, noise3(P, 5.0)) * smooth(0.2, 0.6, up) * 0.5)
    if tip_at is not None:
        d = np.linalg.norm(P - np.array(tuple(tip_at)), axis=1)
        c = mix(c, tipc, smooth(tip_len, tip_len * 0.4, d))
    c = c * (1 + 0.07 * n[:, None])
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.repeat(np.clip(rough + 0.06 * n, 0, 1)[:, None], 3, 1))


def hard(h, rgb, r=0.3, det=("shell", dict(gran=200.0, pits=60.0, wet=0.2, bump=0.6, dist=0.004))):
    paint_flat(h, rgb, r, var=0.08)
    set_detail(h, det[0], **det[1])


for o in spine_objs:
    h = hi_copy(o, 1)
    P = verts_np(h)
    zr = (P[:, 2] - P[:, 2].min()) / max(1e-4, np.ptp(P[:, 2]))
    c = mix(np.tile(RED, (len(P), 1)), IVORY, smooth(0.55, 0.95, zr))
    paint(h, "Col", c)
    paint(h, "Rough", np.full((len(P), 3), 0.3))
    set_detail(h, "shell", gran=220.0, pits=80.0, wet=0.2, bump=0.5, dist=0.003)
    add(o, ("rigid", "Body"), h)

for side, cl in claws.items():
    pts = cl["pts"]
    tE = t_of(pts, pts[1])
    ub, hb, pb_ = "Claw_%s_Upper" % side, "Claw_%s_Hand" % side, "Claw_%s_Pincer" % side
    alo = duplicate(cl["arm"], "ClawLo" + side)
    remesh(cl["arm"], 0.008)
    remesh(alo, 0.024, smooth_iters=1, smooth_factor=0.3)
    limb_paint(cl["arm"], cl["tip"] + V((0, 0, -0.03)), 0.2 * cl["K"])
    set_detail(cl["arm"], "shell", gran=160.0, pits=50.0, wet=0.22, bump=1.0, dist=0.007)
    decimate(alo, 1500 if side == "R" else 1100)
    add(alo, ("chain", pts, ["Body", ub, ub, hb, hb], [0.0, 0.07, tE - 0.035, tE + 0.035, 1.0]), cl["arm"])
    dlo = duplicate(cl["dac"], "DacLo" + side)
    remesh(cl["dac"], 0.007)
    remesh(dlo, 0.02, smooth_iters=1, smooth_factor=0.3)
    limb_paint(cl["dac"], cl["tip"], 0.22 * cl["K"])
    set_detail(cl["dac"], "shell", gran=160.0, pits=50.0, wet=0.22, bump=1.0, dist=0.007)
    decimate(dlo, 360 if side == "R" else 260)
    add(dlo, ("rigid", pb_), cl["dac"])
    for o in cl["tf"]:
        h = hi_copy(o, 1)
        hard(h, (236, 222, 196), 0.28)
        add(o, ("rigid", hb), h)
    for o in cl["td"]:
        h = hi_copy(o, 1)
        hard(h, (236, 222, 196), 0.28)
        add(o, ("rigid", pb_), h)
    for o in cl["sp"]:
        h = hi_copy(o, 1)
        P = verts_np(h)
        zr = (P[:, 2] - P[:, 2].min()) / max(1e-4, np.ptp(P[:, 2]))
        paint(h, "Col", mix(np.tile(RED, (len(P), 1)), IVORY, smooth(0.5, 0.95, zr)))
        paint(h, "Rough", np.full((len(P), 3), 0.3))
        add(o, ("rigid", ub), h)

for o, n, pts, kt in legs:
    h = hi_copy(o, 1)
    limb_paint(h, pts[-1], 0.1)
    set_detail(h, "shell", gran=180.0, pits=60.0, wet=0.2, bump=0.7, dist=0.004)
    u, l = n + "_Upper", n + "_Lower"
    add(o, ("chain", pts, ["Body", u, u, l, l], [0.0, 0.08, kt - 0.04, kt + 0.04, 1.0]), h)

for o, side, pts in stalk_objs:
    h = hi_copy(o, 1)
    P = verts_np(h)
    t = poly_t(P, pts)
    c = mix(np.tile(RED, (len(P), 1)), ORANGE, 0.5 + 0.5 * np.sin(t * 28))  # ringed
    c = mix(c, CREAM, smooth(0.0, -0.6, normals_np(h)[:, 2]) * 0.4)
    paint(h, "Col", np.clip(c * (1 + 0.06 * noise3(P, 20.0)[:, None]), 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.32))
    set_detail(h, "shell", gran=240.0, pits=80.0, wet=0.25, bump=0.5, dist=0.003)
    add(o, ("chain", pts, ["Body", "EyeStalk_" + side, "EyeStalk_" + side], [0.0, 0.18, 1.0]), h)
for o, side in eyes:
    h = hi_copy(o, 1)
    P = verts_np(h)
    c0 = np.array(tuple(EYEC[side]))
    rel = P - c0
    zr = rel[:, 2] / 0.085
    c = mix(np.tile(srgb((20, 18, 24)), (len(P), 1)), srgb((70, 60, 74)), smooth(0.3, 1.0, np.abs(noise3(P, 60.0))) * 0.4)  # facets
    c = mix(c, RED, smooth(-0.55, -0.9, zr))  # the stalk colour round the bottom of the eye
    hl = smooth(0.95, 0.985, (rel / np.linalg.norm(rel, axis=1)[:, None]) @ np.array([0.3, -0.6, 0.74]))
    c = mix(c, np.array([1.0, 1.0, 1.0]), hl * 0.8)
    paint(h, "Col", c)
    paint(h, "Rough", np.full((len(P), 3), 0.06))
    add(o, ("rigid", "EyeStalk_" + side), h)
for hous, brk, side, lc in lamps:
    h = hi_copy(hous, 1)
    P = verts_np(h)
    N = normals_np(h)
    n = noise3(P, 9.0, octaves=2)
    c = mix(np.tile(IRON, (len(P), 1)), RUST, np.clip(0.3 + 0.7 * n, 0, 1))
    face = (N[:, 1] < -0.7) & (np.abs(P[:, 0] - lc.x) < 0.1) & (np.abs(P[:, 2] - lc.z) < 0.062)
    glass = srgb((236, 228, 196)) if side == "L" else srgb((40, 44, 48))
    c = np.where(face[:, None], glass, c)
    if side == "R":  # a cracked dark lens
        crack = smooth(0.04, 0.0, np.abs(noise3(P * np.array([1, 1, 3]), 7.0)))
        c = np.where(face[:, None], mix(c, srgb((200, 200, 190)), crack * 0.7), c)
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.repeat(np.where(face, 0.15, 0.55 + 0.3 * np.clip(n, 0, 1))[:, None], 3, 1))
    set_detail(h, "iron")
    add(hous, ("rigid", "EyeStalk_" + side), h)
    h2 = hi_copy(brk, 1)
    paint_flat(h2, (60, 58, 56), 0.6)
    set_detail(h2, "iron")
    add(brk, ("rigid", "EyeStalk_" + side), h2)
for o, side, pts in ant:
    h = hi_copy(o, 1)
    t = poly_t(verts_np(h), pts)
    paint(h, "Col", np.clip(mix(np.tile(ORANGE, (len(t), 1)), RED, 0.5 + 0.5 * np.sin(t * 40)), 0, 1))
    paint(h, "Rough", np.full((len(t), 3), 0.35))
    bone = "Antenna_" + side if o.name.startswith("Antenna") else "Body"
    add(o, ("chain", pts, ["Body", bone, bone], [0.0, 0.2, 1.0]) if bone != "Body" else ("rigid", "Body"), h)
for o in mandibles:
    h = hi_copy(o, 1)
    P = verts_np(h)
    c = np.tile(MANDI, (len(P), 1))
    paint(h, "Col", np.clip(c * (1 + 0.15 * noise3(P, 30.0)[:, None]), 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.55))
    add(o, ("rigid", "Mouth"), h)
for po, bristles, side in plates:
    lo = duplicate(po, "PlateLo" + side)
    remesh(po, 0.005)
    remesh(lo, 0.016, smooth_iters=1, smooth_factor=0.3)
    P = verts_np(po)
    N = normals_np(po)
    front = smooth(0.1, -0.5, N[:, 1])  # outward face: shell-coloured; inward: dark
    c = mix(np.tile(GUM, (len(P), 1)), mix(np.tile(CREAM, (len(P), 1)), ORANGE, 0.35), front)
    seg = smooth(0.006, 0.0, np.abs(((P[:, 2] - 0.5) * 18) % 1 - 0.5) / 18)  # segment lines across the plate
    c = mix(c, c * 0.6, seg * front)
    paint(po, "Col", np.clip(c * (1 + 0.06 * noise3(P, 30.0)[:, None]), 0, 1))
    paint(po, "Rough", np.repeat((0.4 + 0.45 * (1 - front))[:, None], 3, 1))
    set_detail(po, "shell", gran=260.0, pits=90.0, wet=0.2, bump=0.5, dist=0.003)
    decimate(lo, 260)
    add(lo, ("rigid", "Mouth_" + side), po)
    for o in bristles:
        h = hi_copy(o, 1)
        paint_flat(h, (196, 150, 110), 0.6)
        add(o, ("rigid", "Mouth_" + side), h)
for o, bn in crust:
    h = hi_copy(o, 1)
    P = verts_np(h)
    zt = P[:, 2] - P[:, 2].min()
    c = mix(np.tile(BARN, (len(P), 1)), srgb((54, 50, 46)), smooth(0.8, 1.0, zt / max(zt.max(), 1e-4)))
    paint(h, "Col", np.clip(c * (1 + 0.08 * noise3(P, 40.0)[:, None]), 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.82))
    set_detail(h, "crust", scale=60.0)
    add(o, ("rigid", bn), h)
for o in algae:
    h = hi_copy(o, 1)
    paint_flat(h, (52, 92, 40), 0.45, var=0.25)
    add(o, ("rigid", "Body"), h)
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
    out = {nme: np.zeros(len(t)) for nme in names}
    tc = np.clip(t, cs[0], cs[-1])
    i = np.clip(np.searchsorted(cs, tc) - 1, 0, len(cs) - 2)
    f = (tc - cs[i]) / np.maximum(cs[i + 1] - cs[i], 1e-6)
    f = f * f * (3 - 2 * f)
    for k in range(len(cs) - 1):
        sel = i == k
        out[names[k]][sel] += 1 - f[sel]
        out[names[k + 1]][sel] += f[sel]
    return out


los = []
for lo, spec, hi in items:
    if spec[0] == "rigid":
        skin_rigid(lo, arm, spec[1])
    else:
        _, pts, names_, cs = spec
        apply_w(lo, chain_w(poly_t(verts_np(lo), pts), names_, cs))
    select_only(lo)
    bpy.ops.object.shade_smooth()
    lo.data.materials.clear()
    los.append(lo)
his = [hi for _, _, hi in items]
lo = join(los, NAME)
bad = limit_weights(lo, 4)
print("TRIS", tris_of(lo), "unweighted", bad)
tick("rig")
smart_uv(lo, margin=0.003)
EC = list(EYEC.values())
scale_uv_islands(lo, lambda c: any((c - e).length < 0.12 for e in EC) or (c - MOUTHC).length < 0.2 or c.y < -0.9, 1.6)
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.03, ray=0.08)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "ShellbackReal.json"), NAME, [lo], BONES,
               dict(version="remake-shellback", script="art/blender/scripts/real/shellback.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 3) for v in lo.dimensions],
                    lamp_left_fbx=fbxspace(tuple(LAMP_L)), eye_stalk_tips={k: fbxspace(tuple(v)) for k, v in EYEC.items()},
                    box="CrabBodyHD box 90x48x65 studs at 1/33.3: x +-1.35, y -1.10..0.85, z 0..1.44; front -Z"))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "shellback_lo_34.png"), (0, -0.2, 0.6), 6.0)
preview(os.path.join(OUT, "shellback_lo_front.png"), (0, -0.7, 0.62), 1.6, direction=(-0.25, -1, 0.1))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "ShellbackReal.blend"), compress=True)
tick("done")
