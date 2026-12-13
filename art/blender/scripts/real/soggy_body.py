# A Soggy's real body (Sunny Bay realism pass 6, A-AI, a/realism-6). Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/soggy_body.py -- <out_dir> <repo_root> [preview]
# The brother's AI: "still a blocky Roblox avatar with junk on it". A Soggy is a flood-sick person, so this is a
# waterlogged human: soaked torn shirt and trousers clinging to the body, pale wrinkled skin (washerwoman hands and
# feet), wet hair plastered down with a few strands over the face, sunken milky eyes, slack mouth, a hunched slumped
# posture (back rounded, head hanging forward). Kept kid-safe: no wounds, no gore.
# It is cut into the 15 R15 body parts (same names), one static FBX with 15 meshes sharing one 1024 PBR map set
# (Shared.Looks.SoggyBody). MutantService swaps them onto the Soggy's R15 avatar: each part's box (size + centre in
# root space) and the joint spots come from SoggyBody.json -> Config.MUTANTS.SoggyBody, so the Humanoid, its
# animations, the hit boxes, the head weak spot and the mutation parts all stay.
# Axes: Roblox root space (X right, Y up, -Z front) -> Blender (-X, Z, Y + FOOT): faces -Y like every rig here.
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
from rdetail import set_detail, attr_float, attr_vec
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "SoggyBody"
os.makedirs(OUT, exist_ok=True)
reset()
FOOT = 3.0
TEX = 1024
rng = np.random.default_rng(6)


def R(x, y, z):
    return Vector((-x, z, y + FOOT))


def toR(P):  # Blender points (N,3) -> Roblox root space
    return np.stack([-P[:, 0], P[:, 2] - FOOT, P[:, 1]], 1)


def E(m, c, r, rot=(0, 0, 0), **kw):  # ellipsoid with Roblox centre and Roblox (x, y, z) radii
    return m.ell(R(*c), (r[0], r[2], r[1]), rot=rot, **kw)


def B(m, c, r, **kw):
    return m.ball(R(*c), r, **kw)


# joints in Roblox root space (a real human, 4.9 studs tall, slumped: neck and hands forward)
J = {"Neck": (0, 0.92, -0.2), "Waist": (0, -0.62, 0), "Root": (0, -1.0, 0)}
for s, X in (("Left", -1), ("Right", 1)):
    J[s + "Shoulder"] = (0.6 * X, 0.7, -0.12)
    J[s + "Elbow"] = (0.72 * X, -0.05, -0.2)
    J[s + "Wrist"] = (0.76 * X, -0.76, -0.32)
    J[s + "Hip"] = (0.3 * X, -0.95, 0.0)
    J[s + "Knee"] = (0.32 * X, -1.8, -0.05)
    J[s + "Ankle"] = (0.32 * X, -2.74, 0.03)
V = {k: np.array(v, dtype=float) for k, v in J.items()}

parts = {}  # name -> Meta
extra = {}  # name -> [objects joined into that part]


def meta(name, res=0.016):
    parts[name] = Meta(name, res=res)
    extra[name] = []
    return parts[name]


def lim(m, a, b, ra, rb, step=0.03):
    m.limb([R(*a), R(*b)], [ra, rb], step=step)


# ---------------------------------------------------------------- torso (hunched)
m = meta("UpperTorso")
E(m, (0, 0.3, -0.02), (0.45, 0.5, 0.27), rot=(18, 0, 0))   # ribcage (hunched)
E(m, (0, 0.58, 0.14), (0.42, 0.33, 0.26), rot=(30, 0, 0))   # rounded upper back
E(m, (0, 0.36, -0.14), (0.37, 0.28, 0.19), rot=(18, 0, 0))  # chest
for X in (-1, 1):
    B(m, (0.3 * X, 0.74, -0.04), 0.16)                     # trapezius
    B(m, (0.58 * X, 0.68, -0.12), 0.18)                    # deltoid (shoulders rolled forward)
    E(m, (0.24 * X, 0.4, -0.17), (0.17, 0.13, 0.1))        # pectoral
E(m, (0, -0.25, -0.05), (0.39, 0.38, 0.27))                # soft belly
E(m, (0, -0.58, 0.0), (0.37, 0.12, 0.24))                  # waist overlap
m.caps(R(0, 0.7, -0.04), R(0, 0.92, -0.18), 0.15)           # neck stub
m = meta("LowerTorso")
E(m, (0, -0.82, 0.02), (0.41, 0.23, 0.26))                 # pelvis
E(m, (0, -0.6, 0.0), (0.38, 0.13, 0.25))                   # waist overlap
for X in (-1, 1):
    B(m, (0.17 * X, -0.92, 0.12), 0.19)                    # seat
    B(m, (0.3 * X, -0.97, 0.0), 0.2)                       # hip joint
# the torn shirt tail hanging off the hem (front-left and back-right), flat wet cloth strips
for (x, z, L) in ((-0.2, -0.3, 0.5), (0.02, -0.31, 0.34), (0.24, 0.28, 0.46), (0.04, 0.3, 0.3)):
    pts, k = [], 0
    for k in range(6):
        t = k / 5
        pts.append(R(x + 0.02 * math.sin(t * 6 + x * 9), -0.6 - L * t, z * (1 + 0.15 * t)))
    o = tube("ShirtTail", pts, [0.11, 0.12, 0.115, 0.1, 0.08, 0.03], sides=6)
    P = verts_np(o)
    c = np.array(R(x, -0.6, z))
    rel = P - c
    rel[:, 1] *= 0.18  # flat
    set_verts(o, c + rel)
    extra["LowerTorso"].append(o)

# ---------------------------------------------------------------- head (hanging forward)
m = meta("Head", res=0.012)
HD = np.array([0, -0.07, -0.12])  # the head hangs forward and down (slumped)


def H(c):
    return tuple(np.array(c) + HD)


m.caps(R(0, 0.82, -0.12), R(*H((0, 1.12, -0.15))), 0.135)   # neck, from the hunched shoulders
E(m, H((0, 1.42, -0.22)), (0.28, 0.33, 0.32), rot=(28, 0, 0))  # skull
E(m, H((0, 1.47, -0.14)), (0.29, 0.3, 0.3), rot=(28, 0, 0))    # wet hair plastered on the crown and back
E(m, H((0, 1.2, -0.38)), (0.2, 0.13, 0.17), rot=(28, 0, 0))    # jaw
for X in (-1, 1):
    B(m, H((0.15 * X, 1.33, -0.43)), 0.085)                # cheekbones
    E(m, H((0.285 * X, 1.37, -0.22)), (0.035, 0.085, 0.06))  # ears
    B(m, H((0.1 * X, 1.41, -0.5)), 0.065, neg=True)        # sunken eye sockets
    E(m, H((0.1 * X, 1.355, -0.5)), (0.06, 0.025, 0.03))   # eye bags
E(m, H((0, 1.37, -0.55)), (0.042, 0.08, 0.06))             # nose
E(m, H((0, 1.485, -0.5)), (0.21, 0.045, 0.07))             # brow
E(m, H((0, 1.1, -0.43)), (0.085, 0.06, 0.07))              # chin
E(m, H((0, 1.19, -0.51)), (0.075, 0.022, 0.05), neg=True)  # slack open mouth
eyes = []
for X in (-1, 1):
    eyes.append(uv_sphere("Eye", R(*H((0.1 * X, 1.41, -0.47))), 0.045, (12, 8)))
extra["Head"] += eyes
# three wet strands stuck flat down the forehead
for (x, L) in ((-0.12, 0.2), (0.02, 0.26), (0.13, 0.18)):
    pts = []
    for k in range(5):
        t = k / 4
        ang = 0.25 + 1.0 * t  # follows the skull front down to the brow
        pts.append(R(*H((x * (1 + 0.15 * t), 1.42 + 0.33 * math.cos(ang) * 0.95 - 0.02 * t, -0.22 - 0.335 * math.sin(ang)))))
    o = tube("HairStrand", pts, [0.03, 0.03, 0.026, 0.018, 0.005], sides=5)
    P = verts_np(o)
    c = np.array(R(*H((0, 1.42, -0.22))))
    rel = P - c
    rn = np.linalg.norm(rel, axis=1)[:, None]
    set_verts(o, c + rel * (1 - 0.012 / np.maximum(rn, 1e-3)))  # pressed flat onto the skin
    extra["Head"].append(o)

# ---------------------------------------------------------------- arms, legs, hands, feet
for s, X in (("Left", -1), ("Right", 1)):
    sh, el, wr = V[s + "Shoulder"], V[s + "Elbow"], V[s + "Wrist"]
    m = meta(s + "UpperArm")
    B(m, sh, 0.165)
    lim(m, sh, el, 0.15, 0.11)
    E(m, sh + (el - sh) * 0.4 + np.array([0, 0, -0.03]), (0.12, 0.2, 0.12))  # biceps
    B(m, el, 0.105)
    m = meta(s + "LowerArm")
    B(m, el, 0.11)
    lim(m, el, wr, 0.11, 0.075)
    E(m, el + (wr - el) * 0.3, (0.105, 0.2, 0.1))
    B(m, wr, 0.075)
    # hand: hangs limp, palm toward the body, fingers loosely curled
    m = meta(s + "Hand", res=0.01)
    d = (wr - el) / np.linalg.norm(wr - el)
    inward = np.array([-X, 0, 0], dtype=float)
    fwd = np.array([0, 0, -1.0])
    palm = wr + d * 0.14
    B(m, wr, 0.07)
    E(m, palm, (0.045, 0.12, 0.09))
    tips = []
    for k, (dz, L) in enumerate(((-0.07, 0.2), (-0.025, 0.23), (0.02, 0.22), (0.06, 0.18))):
        base = palm + d * 0.1 + fwd * (-dz)
        mid = base + d * L * 0.5 + inward * 0.03
        tip = mid + d * L * 0.35 + inward * 0.07
        m.limb([R(*base), R(*mid), R(*tip)], [0.03, 0.026, 0.022], step=0.012)
        B(m, tip, 0.022)
    th0 = palm + fwd * 0.08 + inward * 0.03
    th1 = th0 + fwd * 0.06 + d * 0.1 + inward * 0.03
    m.limb([R(*(wr + d * 0.05 + fwd * 0.05)), R(*th0), R(*th1)], [0.04, 0.032, 0.025], step=0.012)
    hp, kn, an = V[s + "Hip"], V[s + "Knee"], V[s + "Ankle"]
    m = meta(s + "UpperLeg")
    B(m, hp, 0.2)
    lim(m, hp, kn, 0.2, 0.14)
    E(m, hp + (kn - hp) * 0.35 + np.array([0, 0, -0.03]), (0.19, 0.3, 0.19))
    B(m, kn, 0.135)
    m = meta(s + "LowerLeg")
    B(m, kn, 0.14)
    lim(m, kn, an, 0.13, 0.08)
    E(m, kn + (an - kn) * 0.3 + np.array([0, 0, 0.05]), (0.12, 0.25, 0.12))  # calf
    B(m, an, 0.085)
    m = meta(s + "Foot", res=0.01)
    B(m, an, 0.085)
    E(m, an + np.array([0, -0.17, 0.04]), (0.08, 0.07, 0.09))           # heel
    E(m, an + np.array([0.01 * X, -0.19, -0.16]), (0.1, 0.06, 0.19))    # sole
    for k in range(5):
        tx = an + np.array([(-0.06 + 0.03 * k) * X * -1 + 0.01 * X, -0.215, -0.34 + 0.012 * abs(k - 1)])
        B(m, tx, 0.03 if k else 0.04)

if MODE == "preview":
    objs = []
    for n, mm in parts.items():
        o = mm.to_mesh(n)
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "soggy_shape_34.png"), R(0, 0, 0), 9)
    preview(os.path.join(OUT, "soggy_shape_side.png"), R(0, 0, 0), 9, direction=(-1, 0, 0.1))
    preview(os.path.join(OUT, "soggy_shape_head.png"), R(0, 1.35, -0.3), 2.4, direction=(-0.4, -1, 0.15))
    sys.exit(0)

# ================================================================== meshes
his, los = [], []
BUDGET = {"Head": 1500, "UpperTorso": 1300, "LowerTorso": 600}
for n, mm in parts.items():
    o = mm.to_mesh(n)
    o.name = n  # the metaball object held the name until to_mesh removed it
    o.data.name = n
    hi = duplicate(o, n + "_Hi")
    remesh(hi, 0.0065 if n == "Head" or n.endswith("Hand") else 0.009)
    remesh(o, 0.03 if not (n == "Head" or n.endswith("Hand") or n.endswith("Foot")) else 0.018, smooth_iters=1, smooth_factor=0.4)
    tb = BUDGET.get(n, 300 if ("Hand" in n or "Foot" in n) else 340)
    o["budget"] = tb
    his.append(hi)
    los.append(o)
tick("remesh")

# ---------------------------------------------------------------- clothes mask, wrinkles, colour
SKIN = srgb((178, 182, 166))
SKIN2 = srgb((150, 160, 156))
VEIN = srgb((112, 128, 150))
LIP = srgb((132, 112, 124))
SHIRT = srgb((86, 116, 128))    # a faded teal work shirt, soaked darker
SHIRT2 = srgb((128, 146, 140))
PANTS = srgb((70, 74, 82))      # soaked grey-blue jeans
MUD = srgb((92, 80, 60))
HAIR = srgb((34, 30, 26))


def cloth_mask(Q, name):
    """1 where cloth covers the body. Q = Roblox points. Torn, ragged edges (noise on the boundary)."""
    x, y, z = Q[:, 0], Q[:, 1], Q[:, 2]
    n = noise3(Q, 6.0, octaves=2) * 0.09 + noise3(Q + 3.3, 22.0) * 0.03
    shirt = np.zeros(len(Q))
    pants = np.zeros(len(Q))
    if name == "UpperTorso":
        shirt[:] = 1 - smooth(0.82, 0.9, y + n) * smooth(0.12, 0.2, np.abs(x) - 0.05 + n)  # open collar
    elif name == "LowerTorso":
        shirt = smooth(-0.74, -0.7, y + n)
        pants = 1 - shirt
    elif "UpperArm" in name:
        a = V[("Left" if "Left" in name else "Right") + "Shoulder"][1]
        shirt = smooth(a - 0.48, a - 0.42, y + n * 1.4)  # torn short sleeve
    elif "UpperLeg" in name:
        pants[:] = 1
    elif "LowerLeg" in name:
        pants = smooth(-2.18, -2.1, y + n * 1.6)  # trousers torn off below the knee
    holes = smooth(0.62, 0.7, noise3(Q + 7.0, 4.5, octaves=2) + 0.3 * n) * (shirt > 0.5)  # rips: skin shows through
    shirt = shirt * (1 - holes)
    return np.clip(shirt, 0, 1), np.clip(pants, 0, 1)


for hi in his:
    name = hi.name[:-3]
    P = verts_np(hi)
    N = normals_np(hi)
    Q = toR(P)
    NQ = toR(N + np.array([0, 0, FOOT]))  # normals: rotate only
    NQ = np.stack([-N[:, 0], N[:, 2], N[:, 1]], 1)
    x, y, z = Q[:, 0], Q[:, 1], Q[:, 2]
    shirt, pants = cloth_mask(Q, name)
    cloth = np.clip(shirt + pants, 0, 1)
    # clothes: a thin layer over the skin, soaked and clinging, with heavy folds and a lip at the torn edges
    folds = np.sin(y * 34 + 3 * noise3(Q, 3.0)) * 0.006 + noise3(Q + 1.7, 9.0, octaves=2) * 0.008
    if name in ("UpperTorso", "LowerTorso"):
        folds = np.sin((y + 0.5 * x) * 26 + 3 * noise3(Q, 2.5)) * 0.007 + noise3(Q + 1.7, 8.0, octaves=2) * 0.008
    h = cloth * (0.022 + folds)
    # skin: wrinkled (waterlogged), the most on hands and feet, little ridges along the neck
    wr = noise3(Q * np.array([1, 3.0, 1]), 30.0) * 0.0025
    if "Hand" in name or "Foot" in name:
        wr = np.sin(noise3(Q, 14.0) * 18) * 0.004
    h += (1 - cloth) * wr
    displace(hi, h)
    n1 = noise3(Q, 3.0, octaves=3)
    n2 = noise3(Q + 9.1, 11.0, octaves=2)
    c = mix(SKIN, SKIN2, np.clip(0.5 + n1, 0, 1))
    vein = smooth(0.06, 0.0, np.abs(noise3(Q * np.array([1, 0.4, 1]), 7.0, octaves=2))) * 0.35
    c = mix(c, VEIN, vein)
    sh = mix(SHIRT, SHIRT2, np.clip(n2 * 0.7 + 0.3, 0, 1))
    plaid = (smooth(0.8, 0.9, np.sin(x * 40)) + smooth(0.8, 0.9, np.sin(y * 40))) * 0.12  # faded check pattern
    sh = sh * (1 - plaid[:, None])
    pa = PANTS * (1 + 0.15 * n2[:, None])
    c = mix(c, sh, shirt)
    c = mix(c, pa, pants)
    mud = smooth(-1.9, -2.7, y) * 0.7 + smooth(0.3, 0.6, n1) * 0.25  # mud splashed up the legs, stains
    c = mix(c, MUD, np.clip(mud, 0, 0.8) * np.clip(0.4 + n2, 0, 1))
    rough = 0.55 - 0.18 * cloth + 0.1 * n2  # soaked cloth dark and shiny, skin damp
    if name == "Head":
        # wet hair plastered on the scalp, a hairline; eye bags and lips a little purple; dark sunken sockets
        Qh = Q - HD
        y, z = Qh[:, 1], Qh[:, 2]
        top = smooth(1.42, 1.52, y + 0.12 * (z + 0.3) + 0.03 * noise3(Q, 20.0)) * smooth(-0.46, -0.36, z + 0.05 * n2)
        back = smooth(-0.1, 0.05, z) * smooth(1.05, 1.2, y)
        hair = np.clip(top + back, 0, 1)
        c = mix(c, HAIR * (1 + 0.3 * noise3(Q * np.array([3, 0.4, 3]), 40.0))[:, None], hair)
        rough = np.where(hair > 0.5, 0.3, rough)
        for X in (-1, 1):
            dd = np.linalg.norm((Qh - np.array([0.1 * X, 1.4, -0.47])) * np.array([1, 1.3, 1]), axis=1)
            c = mix(c, srgb((96, 92, 100)), smooth(0.12, 0.06, dd) * 0.7)
        lips = smooth(0.06, 0.02, np.linalg.norm((Qh - np.array([0, 1.19, -0.53])) * np.array([0.8, 2.5, 1.5]), axis=1))
        c = mix(c, LIP, lips)
        attr_vec(hi, "HairDir", np.tile(np.array([0, 0, -1.0]), (len(P), 1)))
        attr_float(hi, "Hair", hair)
    paint(hi, "Col", np.clip(c, 0, 1))
    paint(hi, "Rough", np.repeat(np.clip(rough, 0.15, 1)[:, None], 3, 1))
    attr_float(hi, "Cloth", cloth)
    if name == "Head":
        set_detail(hi, "skin", alt="fur", alt_mask="Hair", alt_p=dict(scale=160, clump=30, bump=0.5), pores=300.0, wrinkle=22.0, wk=0.1, bump=0.3)
    else:
        set_detail(hi, "skin", alt="cloth", alt_mask="Cloth", pores=260.0, wrinkle=70.0 if "Hand" in name else 45.0)
tick("paint")
# small pieces: eyes (milky, clouded), hair strands, shirt tails
for n, objs in extra.items():
    for o in objs:
        hh = hi_copy(o, 2)
        if o.name.startswith("Eye"):
            Pc = np.array(o.matrix_world.translation if False else verts_np(o).mean(0))
            eye_paint(hh, Pc, (0, -1, -0.15), iris=(120, 126, 118), ring=(90, 96, 92), pupil=(70, 74, 72),
                      sclera=(196, 196, 182), iris_cos=0.82, pupil_cos=0.93)
            paint(hh, "Rough", np.full((len(hh.data.vertices), 3), 0.12))
        elif o.name.startswith("Hair"):
            paint_flat(hh, (30, 27, 24), 0.28)
            attr_vec(hh, "HairDir", np.tile(np.array([0, 0, -1.0]), (len(hh.data.vertices), 1)))
            set_detail(hh, "fur", scale=200, clump=40, bump=0.4)
        else:
            Pq = toR(verts_np(hh))
            col = mix(np.tile(SHIRT, (len(Pq), 1)), MUD, smooth(-0.8, -1.05, Pq[:, 1]) * 0.6)
            paint(hh, "Col", col)
            paint(hh, "Rough", np.full((len(Pq), 3), 0.38))
            attr_float(hh, "Cloth", np.ones(len(Pq)))
            set_detail(hh, "cloth")
        his.append(hh)
tick("extras")

# ---------------------------------------------------------------- low poly per part, one UV atlas
final = []
for o in los:
    n = o.name
    decimate(o, o["budget"])
    if extra[n]:
        small = []
        for e in extra[n]:
            select_only(e)
            bpy.ops.object.shade_smooth()
            small.append(e)
        o = join([o] + small, n)
    g = o.vertex_groups.new(name="P_" + n)
    g.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    final.append(o)
lo = join(final, NAME)
smart_uv(lo, margin=0.004)
scale_uv_islands(lo, lambda c: c.z > FOOT + 0.8, 1.7)  # the face and hair get more pixels
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.035, ray=0.07)
fbx_material(lo, base, NAME)
# split back into the 15 parts
names = [g.name[2:] for g in lo.vertex_groups]
pieces = {}
for nm in names:
    select_only(lo)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    lo.vertex_groups.active_index = lo.vertex_groups["P_" + nm].index
    bpy.ops.object.vertex_group_select()
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    new = [o for o in bpy.context.selected_objects if o is not lo][0]
    new.name = nm
    new.data.name = nm
    pieces[nm] = new
for o in pieces.values():
    for g in list(o.vertex_groups):
        o.vertex_groups.remove(g)


def export_static(objs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, global_scale=1.0,
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", axis_forward="Z", axis_up="Y",
                             bake_anim=False, mesh_smooth_type="OFF", use_tspace=True, use_triangles=True,
                             path_mode="COPY", embed_textures=True)


export_static(list(pieces.values()), os.path.join(OUT, NAME + ".fbx"))
boxes = {}
for nm, o in pieces.items():
    Q = toR(verts_np(o))
    lo_, hi_ = Q.min(0), Q.max(0)
    boxes[nm] = dict(center=[round(float(v), 4) for v in (lo_ + hi_) / 2], size=[round(float(v), 4) for v in hi_ - lo_],
                     tris=tris_of(o))
man = dict(name=NAME, version="realism-6", script="art/blender/scripts/real/soggy_body.py (+ rlib.py, rdetail.py)",
           space="Roblox HumanoidRootPart space, studs, -Z front", joints=J, parts=boxes,
           tris_total=sum(b["tris"] for b in boxes.values()), texture=TEX, times_s=TIMES)
with open(os.path.join(REPO, "art", "blender", "SoggyBody.json"), "w") as f:
    json.dump(man, f, indent=1)
print("MANIFEST tris", man["tris_total"])
for hh in his:
    hh.hide_render = True
for o in pieces.values():
    pbr_preview_material(o, base)
preview(os.path.join(OUT, "soggy_lo_34.png"), R(0, 0, 0), 8.5)
preview(os.path.join(OUT, "soggy_lo_head.png"), R(0, 1.35, -0.3), 2.2, direction=(-0.4, -1, 0.15))
preview(os.path.join(OUT, "soggy_lo_back.png"), R(0, 0, 0), 8.5, direction=(0.5, 1, 0.3))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "SoggyBody.blend"), compress=True)
tick("done")
