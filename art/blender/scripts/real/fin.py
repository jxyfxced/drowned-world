# Fin, the backyard pool shark (Sunny Bay boss; story.md "Fin": a young bull shark the surge pushed into the Marlowes'
# pool; Hollow water made him big and bright, never mean). Remake 2026-12-13 (a/remake-fin, the boss: "not as stiff ...
# mouths and jaws, head animations ... things on their body connected ... inside of their mouths visible, mostly black").
#   blender -b --factory-startup --python art/blender/scripts/real/fin.py -- <out_dir> <repo_root> [preview]
# A real bull shark shape: stocky body, short blunt snout, small eyes, tall swept first dorsal, big pectorals, a small
# second dorsal / pelvic / anal fins, a heterocercal tail (long upper lobe). The body and every fin are one voxel union,
# so fins grow out of the body (no floating plates). An underslung lower jaw on its own bone; rmouth.py then paints the
# inside dark and adds the throat bag and tongue. Slate blue-grey back, crisp white belly (countershading), dusky fin
# tips, five gill slits a side (the left ones pink: his weak spot), ampullae pores on the snout, fine denticle skin.
# Faces -Y, left = +X, 1 unit = 1 stud, length 13. Bones: Root (up, at the body axis), Spine > Chest > Head > Jaw
# (forward, sloping down so Blender's bone axes are stable), Tail1 > Tail2 > Tail3 (back), Fin_L / Fin_R (pectorals),
# Gill_L (no skin; the Roblox importer drops it, so Fin.client keeps the same spot in Chest space for the gill glow). Weights are procedural (along the spine, fins by side).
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
NAME = "Fin"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 1024
C0 = 2.5  # body axis height

# ------------------------------------------------------------------ body profile (s = 0 snout tip .. 0.86 peduncle)
S_ = np.array([0, 0.004, 0.015, 0.04, 0.08, 0.13, 0.2, 0.28, 0.38, 0.48, 0.58, 0.68, 0.76, 0.82, 0.86])
W_ = np.array([0, 0.16, 0.36, 0.63, 0.88, 1.08, 1.25, 1.38, 1.42, 1.32, 1.1, 0.78, 0.5, 0.33, 0.28])
HT = np.array([0, 0.1, 0.22, 0.42, 0.62, 0.8, 1.0, 1.18, 1.28, 1.22, 1.02, 0.72, 0.46, 0.33, 0.3])
HB = np.array([0, 0.09, 0.2, 0.38, 0.55, 0.72, 0.92, 1.1, 1.2, 1.12, 0.92, 0.62, 0.4, 0.3, 0.28])
CZ = np.array([-0.3, -0.29, -0.28, -0.23, -0.17, -0.1, -0.04, 0.0, 0.02, 0.02, 0.02, 0.02, 0.02, 0.02, 0.02]) + C0
L = 13.0
Y0 = -6.5
yof = lambda s: Y0 + L * s
sof = lambda y: (np.asarray(y) - Y0) / L
w_at = lambda y: np.interp(sof(y), S_, W_)
ht_at = lambda y: np.interp(sof(y), S_, HT)
hb_at = lambda y: np.interp(sof(y), S_, HB)
c_at = lambda y: np.interp(sof(y), S_, CZ)
# the mouth: underslung; the body's underside is cut up to the palate between the chin and the hinge, the jaw fills it
Y_CHIN, Y_HINGE = -5.75, -3.75


def mouth_m(y):
    return float(smooth(Y_CHIN - 0.25, Y_CHIN + 0.2, y) * smooth(Y_HINGE + 0.45, Y_HINGE - 0.1, y))


def palate(y):  # depth of the palate under the axis
    return 0.24 + 0.2 * float(smooth(Y_CHIN, Y_HINGE, y))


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
    pts = []
    for a in TH:
        ca, sa = math.cos(a), math.sin(a)
        if sa >= 0:
            z = c + ht * sa
            x = w * ca
        else:
            z = c + hb2 * (abs(sa) ** 0.85) * -1  # a flatter belly
            x = w * ca * (1 - 0.25 * m * abs(sa))
        pts.append((x, y, z))
    return pts


ys = np.concatenate([Y0 + 0.004 + (np.linspace(0, 1, 30) ** 2) * 1.3, np.linspace(Y0 + 1.36, yof(0.86), 110)])
body = loft("FinBody", [body_ring(y) for y in ys])

# lower jaw: a solid under the palate, its top a little under the palate line, its bottom the old belly line
JY = np.linspace(Y_CHIN - 0.22, Y_HINGE + 0.42, 40)
jrings = []
for y in JY:
    m = mouth_m(y)
    c = float(c_at(y))
    top = c - palate(y) - 0.015
    bot = c - float(hb_at(y))
    th = max((top - bot) * m, 0.02)
    wj = float(w_at(y)) * (0.97 - 0.06 * (1 - m))
    r = []
    for a in TH:
        ca, sa = math.cos(a), math.sin(a)
        z = top + 0.04 * sa if sa >= 0 else top - th * (abs(sa) ** 0.85)
        r.append((wj * ca * (1 - 0.25 * abs(min(sa, 0))), y, z))
    jrings.append(r)
jaw = loft("FinJaw", jrings)


def fin_loft(name, root, tip, chord0, chord1, th0, th1, cdir, sweep=0.35, n=18, nr=20, curve=0.0):
    """A fin: elliptic sections from root to tip; chord along cdir (orthogonalised), thickness across; the sections
    slide back (sweep) so the leading edge is convex and the trailing edge concave, like a real shark fin."""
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
            # airfoil: round leading edge (front = -Cd), sharper trailing edge
            lead = -1 if ca < 0 else 1
            cc = ca * (0.42 if ca < 0 else 0.58) * ch * 2
            tt = sa * th / 2 * (1 - 0.6 * max(ca, 0))
            r.append(tuple(ctr + Cd * cc + Td * tt))
        rings.append(r)
    return loft(name, rings)


def top_z(y):
    return float(c_at(y) + ht_at(y))


def bot_z(y):
    return float(c_at(y) - hb_at(y))


FWD = (0, 1, 0)  # chord direction: along the body, leading edge forward (-Y)
fins = []
fins.append(fin_loft("Dorsal1", (0, -1.75, top_z(-1.75) - 0.45), (0, -0.35, top_z(-1.0) + 2.3), 2.5, 0.07, 0.36, 0.09, FWD, sweep=0.45))
fins.append(fin_loft("Dorsal2", (0, 2.75, top_z(2.75) - 0.2), (0, 3.25, top_z(2.9) + 0.55), 0.8, 0.12, 0.16, 0.08, FWD, sweep=0.35, n=8))
fins.append(fin_loft("Anal", (0, 2.95, bot_z(2.95) + 0.2), (0, 3.5, bot_z(3.0) - 0.5), 0.7, 0.12, 0.15, 0.08, FWD, sweep=0.35, n=8))
for x in (1, -1):
    fins.append(fin_loft("Pect" + ("L" if x > 0 else "R"), (0.55 * x, -2.35, C0 - 0.62), (3.35 * x, -0.55, C0 - 1.4),
                         1.75, 0.1, 0.34, 0.09, FWD, sweep=0.5, n=16, curve=0.08))
    fins.append(fin_loft("Pelvic", (0.35 * x, 1.35, bot_z(1.35) + 0.25), (0.95 * x, 2.25, bot_z(1.6) - 0.3), 0.7, 0.14, 0.16, 0.08,
                         FWD, sweep=0.35, n=8))
# the tail: a long upper lobe and a shorter lower lobe out of the peduncle (heterocercal), plus the keel
fins.append(fin_loft("TailUp", (0, 4.15, C0 + 0.05), (0, 6.55, C0 + 2.4), 1.05, 0.07, 0.34, 0.09, FWD, sweep=0.55, n=18))
fins.append(fin_loft("TailLo", (0, 4.55, C0 - 0.05), (0, 5.6, C0 - 1.35), 0.95, 0.07, 0.3, 0.09, FWD, sweep=0.5, n=10))

# eyes, teeth
EY = -5.0
EYES = []
for x in (1, -1):
    yz = EY
    ex = float(w_at(yz)) * 0.9
    EYES.append(((ex * x, yz, float(c_at(yz)) + 0.27), x))
eyes = [uv_sphere("Eye%d" % i, c, 0.15, (12, 8)) for i, (c, x) in enumerate(EYES)]
teeth = []
for sx in (1, -1):
    for k in range(9):
        y = Y_CHIN + 0.15 + (Y_HINGE - 0.35 - Y_CHIN - 0.15) * k / 8
        c = float(c_at(y))
        wx = float(w_at(y)) * (0.8 - 0.04 * k / 8)
        ln = 0.2 - 0.06 * k / 8
        root = Vector((wx * sx, y, c - palate(y) + 0.02))
        teeth.append((tube("Tooth", [root, root + Vector((0, 0, -ln * 0.5)), root + Vector((0, 0.02, -ln))], [0.065, 0.04, 0.005], sides=4), "Head"))
        root2 = Vector((wx * 0.93 * sx, y + 0.06, c - palate(y) - 0.05))
        teeth.append((tube("ToothL", [root2, root2 + Vector((0, 0, ln * 0.45)), root2 + Vector((0, 0.02, ln * 0.9))], [0.06, 0.035, 0.005], sides=4), "Jaw"))
tick("parts")

if MODE == "preview":
    pv = join([body] + fins, "PreviewBody")
    for o in [pv, jaw]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "fin_shape_34.png"), (0, 0, C0), 22)
    preview(os.path.join(OUT, "fin_shape_top.png"), (0, 0, C0), 20, direction=(0.001, 0.001, 1))
    preview(os.path.join(OUT, "fin_shape_head.png"), (0, -4.8, C0 - 0.2), 6.5, direction=(-0.6, -1, -0.05))
    sys.exit(0)

# ------------------------------------------------------------------ hi / lo
whole = join([body] + fins, NAME + "Hi")  # "Fin" stays free for the low poly (the Roblox MeshPart name)
body_lo = duplicate(whole, NAME + "Lo")
remesh(whole, 0.028, smooth_iters=2, smooth_factor=0.35)
remesh(body_lo, 0.05, smooth_iters=1, smooth_factor=0.3)
jaw_lo = duplicate(jaw, "JawLo")
remesh(jaw, 0.022)
remesh(jaw_lo, 0.045, smooth_iters=1, smooth_factor=0.3)
tick("remesh")

# ================================================================== colour
BACK = srgb((88, 116, 138))      # slate blue-grey
BACK_D = srgb((66, 88, 108))
FLANK = srgb((132, 152, 164))
BELLY = srgb((238, 238, 230))
TIP = srgb((44, 54, 66))
GILL = srgb((40, 44, 54))
PINK = srgb((236, 120, 168))
MOUTH_IN = srgb((26, 13, 15))


def gill_mask(P):
    """five slits a side behind the head (curved, top a little forward): 0..1"""
    y, z, x = P[:, 1], P[:, 2], P[:, 0]
    c = c_at(y)
    zr = (z - c) / 0.55
    side = smooth(0.5, 0.9, np.abs(x) / np.maximum(w_at(y), 0.2))
    m = np.zeros(len(P))
    for k in range(5):
        y0 = -3.62 + 0.24 * k - 0.08 * zr
        m = np.maximum(m, smooth(0.05, 0.0, np.abs(y - y0)) * smooth(1.05, 0.85, np.abs(zr)) * (1 - 0.15 * k / 4))
    return m * side


def body_paint(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    c = c_at(y)
    n1 = noise3(P, 0.55, octaves=3)
    n2 = noise3(P, 2.4, octaves=2)
    # countershading: the line runs along the lower flank, a little wavy, soft over ~0.15 studs
    line = c - 0.25 * hb_at(y) + 0.08 * n1
    under = smooth(line + 0.1, line - 0.1, z) * smooth(0.25, -0.35, N[:, 2])
    under = np.maximum(under, smooth(-0.55, -0.85, N[:, 2]))
    up = smooth(0.1, 0.8, N[:, 2])
    col = mix(np.tile(FLANK, (len(P), 1)), BACK, 0.55 + 0.45 * up)
    col = mix(col, BACK_D, smooth(0.2, 0.7, n1) * 0.45)
    col = mix(col, srgb((150, 172, 182)), smooth(0.05, 0.0, np.abs(z - (c + 0.15 * ht_at(y)))) * smooth(-4.5, -3.0, y) * smooth(4.5, 2.0, y) * 0.35)  # faint lateral line
    col = mix(col, BELLY, under)
    # fins: dusky tips; pectorals paler underneath
    far = np.abs(x) - w_at(y)
    pect = smooth(0.2, 0.8, far) * smooth(0.2, -0.3, y + 0.0) * (y > -3.0)
    tipm = np.maximum(smooth(2.4, 3.3, np.abs(x)) * pect, smooth(top_z_np(y) + 1.6, top_z_np(y) + 2.3, z))
    tipm = np.maximum(tipm, smooth(5.7, 6.4, y) * smooth(C0 + 1.0, C0 + 2.2, z))
    tipm = np.maximum(tipm, smooth(5.0, 5.5, y) * smooth(C0 - 0.8, C0 - 1.25, z))
    col = mix(col, TIP, tipm * 0.55)
    col = mix(col, BELLY, pect * smooth(-0.2, -0.7, N[:, 2]) * 0.8)
    # gill slits (left = +X: pink, the weak spot)
    g = gill_mask(P)
    col = mix(col, GILL, g * 0.85)
    col = mix(col, PINK, g * (x > 0) * 0.75)
    col = mix(col, mix(col, PINK, 0.25), smooth(0.4, 0.9, x / np.maximum(w_at(y), 0.2)) * smooth(-4.0, -3.7, y) * smooth(-2.4, -2.7, y) * 0.5)
    # ampullae pores on the snout (tiny dark dots) and the nostrils
    snout = smooth(-4.6, -5.6, y)
    pores = smooth(0.62, 0.7, noise3(P, 9.0, octaves=1)) * snout
    col = mix(col, col * 0.55, pores * 0.8)
    nos = np.zeros(len(P))
    for sx in (1, -1):
        nos = np.maximum(nos, smooth(0.13, 0.05, np.linalg.norm((P - np.array([0.42 * sx, -5.95, c_at(-5.95) - 0.22])) * np.array([1, 0.6, 1.4]), axis=1)))
    col = mix(col, srgb((30, 32, 40)), nos)
    # battle scars along the flanks & dorsal (matching turnaround sheet)
    scar1 = smooth(0.08, 0.0, np.abs((y + 1.8) * 0.65 - (z - C0 - 0.15))) * smooth(0.4, 0.9, np.abs(x) / np.maximum(w_at(y), 0.2)) * smooth(-3.2, -2.5, y) * smooth(-0.6, -1.2, y)
    scar2 = smooth(0.07, 0.0, np.abs((y - 0.8) * 0.7 + (z - C0 + 0.1))) * smooth(0.4, 0.9, np.abs(x) / np.maximum(w_at(y), 0.2)) * smooth(-0.2, 0.4, y) * smooth(2.0, 1.4, y)
    col = mix(col, srgb((172, 118, 122)), np.maximum(scar1, scar2) * 0.75)
    col = col * (1 + 0.06 * n2[:, None])
    # the roof of the mouth and its inner walls: near-black (rmouth.py's rays miss the steep inner walls)
    mm = np.array([mouth_m(v) for v in y])
    pal = c - np.array([palate(v) for v in y])
    roof = smooth(0.15, 0.45, mm) * smooth(pal + 0.2, pal + 0.08, z) * smooth(1.02, 0.9, np.abs(x) / np.maximum(w_at(y), 0.2)) * smooth(-0.2, -0.45, N[:, 2])
    col = mix(col, MOUTH_IN, roof)
    rough = 0.42 + 0.08 * n1 + 0.06 * under - 0.1 * g - 0.1 * roof
    return np.clip(col, 0, 1), np.clip(rough, 0.25, 0.85), g


def top_z_np(y):
    return c_at(y) + ht_at(y)


col, rough, gm = body_paint(whole)
paint(whole, "Col", col)
paint(whole, "Rough", np.repeat(rough[:, None], 3, 1))
P = verts_np(whole)
displace(whole, -0.035 * gm)  # the slits are grooves
set_detail(whole, "leather", scale=170.0)  # fine dermal denticles
his = [whole]
P = verts_np(jaw)
N = normals_np(jaw)
jc = mix(np.tile(BELLY, (len(P), 1)), FLANK, smooth(-0.1, 0.5, N[:, 2]) * smooth(0.5, 0.95, np.abs(P[:, 0]) / np.maximum(w_at(P[:, 1]), 0.2)) * 0.6)
jt = np.array([c_at(v) - palate(v) - 0.015 for v in P[:, 1]])
jin = smooth(jt - 0.2, jt - 0.08, P[:, 2]) * smooth(1.05, 0.95, np.abs(P[:, 0]) / np.maximum(w_at(P[:, 1]), 0.2)) * smooth(0.15, 0.4, N[:, 2])
jc = mix(jc, MOUTH_IN, jin)
paint(jaw, "Col", jc)
paint(jaw, "Rough", np.full((len(P), 3), 0.45))
set_detail(jaw, "leather", scale=170.0)
his.append(jaw)


def flat(objs, rgb, r):
    for o in objs:
        hh = hi_copy(o, 1)
        paint_flat(hh, rgb, r)
        his.append(hh)


flat([t for t, _ in teeth], (236, 228, 204), 0.3)
for i, (c, sx) in enumerate(EYES):  # glowing pale-cyan shark eyes (matching turnaround sheet)
    hh = hi_copy(eyes[i], 2)
    eye_paint(hh, c, (0.95 * sx, -0.3, 0.05), iris=(160, 240, 255), ring=(92, 188, 224), pupil=(215, 250, 255), sclera=(118, 204, 234),
              iris_cos=0.38, pupil_cos=0.68)
    his.append(hh)

# Barnacle clusters on snout & back + weathered harpoon behind left gill (matching turnaround sheet)
barnacles = []
barn_spots = [
    (0.48, -4.65, 0.05, 0.16, "Head"), (0.62, -4.45, 0.04, 0.13, "Head"), (0.35, -4.40, 0.05, 0.12, "Head"),
    (-0.52, -4.55, 0.05, 0.15, "Head"), (-0.38, -4.32, 0.04, 0.11, "Head"),
    (0.95, -3.55, -0.18, 0.15, "Chest"), (0.88, -3.32, -0.25, 0.12, "Chest"),
]
for bx, by, bz_off, br, b_bone in barn_spots:
    bz = float(c_at(by) + ht_at(by) * 0.72) + bz_off
    bo = tube("Barnacle", [Vector((bx, by, bz - 0.06)), Vector((bx * 1.05, by, bz + 0.11))], [br, br * 0.55], sides=7)
    barnacles.append((bo, b_bone))
flat([b for b, _ in barnacles], (182, 174, 154), 0.65)

harpoon_shaft = tube("HarpoonShaft", [Vector((1.05, -2.65, C0 + 0.12)), Vector((2.35, -2.15, C0 + 1.05))], [0.065, 0.055], sides=8)
harpoon_barb = tube("HarpoonTip", [Vector((0.88, -2.72, C0 + 0.02)), Vector((1.12, -2.62, C0 + 0.18))], [0.015, 0.11], sides=6)
flat([harpoon_shaft], (116, 84, 56), 0.72)
flat([harpoon_barb], (138, 76, 54), 0.52)
barnacles.append((harpoon_shaft, "Chest"))
barnacles.append((harpoon_barb, "Chest"))
tick("paint")

# ------------------------------------------------------------------ rig
BONES = [
    ("Root", None, (0, 0, C0), (0, 0, C0 + 1.0)),
    ("Spine", "Root", (0, 0.8, C0 + 0.35), (0, -1.6, C0 + 0.05)),
    ("Chest", "Spine", (0, -1.6, C0 + 0.05), (0, -3.4, C0 - 0.2)),
    ("Head", "Chest", (0, -3.4, C0 - 0.2), (0, -6.3, C0 - 0.6)),
    ("Jaw", "Head", (0, Y_HINGE, C0 - 0.45), (0, Y_CHIN, C0 - 0.82)),
    ("Gill_L", "Chest", (float(w_at(-3.15)), -3.15, C0 + 0.02), (float(w_at(-3.15)) + 0.5, -3.15, C0 + 0.02)),
    ("Tail1", "Root", (0, 0.8, C0 + 0.35), (0, 2.6, C0 + 0.1)),
    ("Tail2", "Tail1", (0, 2.6, C0 + 0.1), (0, 4.3, C0 + 0.05)),
    ("Tail3", "Tail2", (0, 4.3, C0 + 0.05), (0, 6.2, C0 + 0.4)),
    ("Fin_L", "Chest", (0.95, -2.3, C0 - 0.72), (3.2, -0.75, C0 - 1.3)),
    ("Fin_R", "Chest", (-0.95, -2.3, C0 - 0.72), (-3.2, -0.75, C0 - 1.3)),
]
decimate(body_lo, 12500)
decimate(jaw_lo, 1400)
arm = armature(NAME, BONES)

SPINE_C = [("Head", -4.3), ("Chest", -2.5), ("Spine", -0.4), ("Tail1", 1.7), ("Tail2", 3.4), ("Tail3", 4.9)]


def spine_w(y):
    """tent weights along the body: {bone: (N,)}"""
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
    # pectorals: out past the flank, under the axis, in the fin's run
    far = np.abs(x) - w_at(y) * 0.8
    f = smooth(0.0, 0.7, far) * smooth(C0 + 0.1, C0 - 0.4, z) * smooth(-3.2, -2.6, y) * smooth(0.4, -0.2, y)
    for k in W:
        W[k] = W[k] * (1 - f)
    W["Fin_L"] = f * (x > 0)
    W["Fin_R"] = f * (x < 0)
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
rigid = [(t, bn) for t, bn in teeth] + [(b, bn) for b, bn in barnacles] + [(jaw_lo, "Jaw"), (eyes[0], "Head"), (eyes[1], "Head")]
for o, bn in rigid:
    skin_rigid(o, arm, bn)
    select_only(o)
    bpy.ops.object.shade_smooth()
    parts.append(o)
lo = join(parts, NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.003)
scale_uv_islands(lo, lambda c: c.y < -3.4, 1.5)  # the head
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.06, ray=0.12)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "FinReal.json"), NAME, [lo], BONES,
               dict(version="remake-fin", script="art/blender/scripts/real/fin.py (+ rlib.py, rdetail.py, rmouth.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 2) for v in lo.dimensions]))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "fin_lo_34.png"), (0, 0, C0), 22)
preview(os.path.join(OUT, "fin_lo_head.png"), (0, -4.8, C0 - 0.2), 6.5, direction=(-0.6, -1, -0.05))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "FinReal.blend"), compress=True)
tick("done")
