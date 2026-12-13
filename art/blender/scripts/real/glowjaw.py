# Glowjaw, the night hunter (Sunny Bay; story.md §4d: "a big Hollow creature, older than the mimics: a long dark
# eel-fish with a glowing lure on its head"; its lure copies a lantern). Remake 2026-12-13 (a/remake-glowjaw, the
# boss: "not as stiff ... mouths and jaws, head animations ... things on their body connected ... inside of their
# mouths visible, mostly black").
#   blender -b --factory-startup --python art/blender/scripts/real/glowjaw.py -- <out_dir> <repo_root> [preview]
# A real deep-sea eel shape: a broad anglerfish-like head on a long moray body that flattens toward a pointed tail,
# one ribbon fin along the back and one along the belly that meet round the tail tip, small rounded pectorals. Body
# and fins are one voxel union (no floating plates). A wide terminal mouth: the lower jaw (its own bone) juts a
# little past the snout, needle teeth on both rims; rmouth.py paints the inside near-black and adds the throat bag
# and tongue. The lure (illicium) grows out of the forehead on two bones (Lure1 > Lure2) with the bulb (esca) at the
# tip; the game draws the glowing light over the bulb. Eyes on their own bones (they turn). Deep navy back with a
# fine mottle, slate flanks, pale belly, two rows of pale cyan photophores, dark gill slits.
# Faces -Y, left = +X, 1 unit = 1 stud, length ~20.3. Bones: Root (up, at the neck), Neck > Head > Jaw / Eye_L /
# Eye_R / Lure1 > Lure2, Fin_L / Fin_R (on Neck), Tail1 > ... > Tail6 (back). Weights are procedural.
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
NAME = "Glowjaw"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 1024
C0 = 2.0  # body axis height

# ------------------------------------------------------------------ body profile along y (snout -10.3 .. tail +10)
YS = np.array([-10.3, -10.25, -10.1, -9.7, -9.0, -8.0, -7.0, -6.0, -5.0, -4.0, -2.0, 0.5, 3.0, 5.5, 7.5, 9.0, 10.0])
WS = np.array([0, 0.36, 0.72, 1.15, 1.55, 1.85, 2.0, 1.9, 1.6, 1.42, 1.3, 1.18, 0.98, 0.72, 0.46, 0.25, 0.04])
HT = np.array([0, 0.3, 0.6, 0.95, 1.3, 1.6, 1.72, 1.66, 1.5, 1.4, 1.35, 1.3, 1.16, 0.96, 0.72, 0.46, 0.08])
HB = np.array([0, 0.28, 0.55, 0.9, 1.2, 1.45, 1.55, 1.5, 1.4, 1.3, 1.25, 1.2, 1.06, 0.86, 0.64, 0.4, 0.07])
CZ = np.array([-0.15, -0.15, -0.14, -0.1, -0.05, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) + C0
Y0, YT = -10.3, 10.0
w_at = lambda y: np.interp(y, YS, WS)
ht_at = lambda y: np.interp(y, YS, HT)
hb_at = lambda y: np.interp(y, YS, HB)
c_at = lambda y: np.interp(y, YS, CZ)
# the mouth: terminal and wide; the body's underside is cut up to the palate from the snout back to the hinge, the jaw
# fills it and juts 0.25 past the snout
Y_CHIN, Y_HINGE = -10.55, -6.6


def mouth_m(y):
    return float(smooth(Y_HINGE + 0.45, Y_HINGE - 0.1, y))


def palate(y):  # depth of the palate under the axis
    return 0.1 + 0.36 * float(smooth(Y0, Y_HINGE, y))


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
    tailk = float(smooth(2.0, 9.5, y))  # toward the tail the body flattens side to side (an eel)
    pts = []
    for a in TH:
        ca, sa = math.cos(a), math.sin(a)
        if sa >= 0:
            z = c + ht * sa
            x = w * ca * (1 - 0.35 * tailk * sa)
        else:
            z = c - hb2 * (abs(sa) ** 0.9)
            x = w * ca * (1 - 0.2 * m * abs(sa)) * (1 - 0.35 * tailk * abs(sa))
        pts.append((x, y, z))
    return pts


ys = np.concatenate([Y0 + 0.004 + (np.linspace(0, 1, 30) ** 2) * 1.5, np.linspace(Y0 + 1.56, YT - 0.05, 150)])
body = loft("GJBody", [body_ring(y) for y in ys])

# lower jaw: its own profile (juts past the snout), top just under the palate, bottom the old belly line
JYS = np.array([-10.55, -10.4, -10.0, -9.3, -8.4, -7.4, -6.6, -6.15])
JWS = np.array([0.2, 0.62, 1.05, 1.45, 1.75, 1.88, 1.84, 1.6])
JBS = np.array([0.32, 0.68, 0.98, 1.24, 1.42, 1.52, 1.5, 1.46])
JY = np.linspace(JYS[0], JYS[-1], 44)
jrings = []
for y in JY:
    c = float(c_at(y))
    top = c - palate(y) - 0.015
    bot = c - float(np.interp(y, JYS, JBS))
    m = float(smooth(Y_HINGE + 0.45, Y_HINGE - 0.05, y))
    th = max((top - bot) * (0.25 + 0.75 * m), 0.04)
    wj = float(np.interp(y, JYS, JWS)) * 0.97
    r = []
    for a in TH:
        ca, sa = math.cos(a), math.sin(a)
        z = top + 0.05 * sa if sa >= 0 else top - th * (abs(sa) ** 0.85)
        r.append((wj * ca * (1 - 0.2 * abs(min(sa, 0))), y, z))
    jrings.append(r)
jaw = loft("GJJaw", jrings)


def ribbon(name, y0, y1, side, h_of, th=0.14):
    """a long ribbon fin along the back (side=+1) or belly (side=-1): rings across, rooted inside the body."""
    rings = []
    for y in np.linspace(y0, y1, 60):
        base = float(c_at(y)) + side * (float(ht_at(y)) if side > 0 else float(hb_at(y))) - side * 0.35
        h = h_of(y) + 0.35
        t = th * (0.4 + 0.6 * float(smooth(y1, y0, y)))
        r = []
        for a in np.linspace(0, 2 * math.pi, 14, endpoint=False):
            ca, sa = math.cos(a), math.sin(a)
            u = 0.5 + 0.5 * ca  # 0 root .. 1 edge
            r.append((t * sa * (1 - 0.7 * u), y, base + side * h * u))
        rings.append(r)
    return loft(name, rings)


fins = []
fins.append(ribbon("Dorsal", -4.2, 10.15, 1, lambda y: 0.75 * float(smooth(-4.2, -2.0, y)) * (1 - 0.75 * float(smooth(6.0, 10.15, y))) - 0.25 * float(smooth(8.5, 10.15, y))))
fins.append(ribbon("Anal", 0.5, 10.15, -1, lambda y: 0.6 * float(smooth(0.5, 2.5, y)) * (1 - 0.7 * float(smooth(6.5, 10.15, y))) - 0.25 * float(smooth(8.5, 10.15, y))))


def fin_loft(name, root, tip, chord0, chord1, th0, th1, cdir, sweep=0.35, n=14, nr=18):
    root, tip = Vector(root), Vector(tip)
    D = (tip - root).normalized()
    Cd = Vector(cdir)
    Cd = (Cd - D * Cd.dot(D)).normalized()
    Td = D.cross(Cd).normalized()
    rings = []
    span = (tip - root).length
    for k in range(n + 1):
        t = k / n
        ch = chord0 + (chord1 - chord0) * (t ** 1.4)  # rounded fin: chord holds, then closes
        thk = th0 + (th1 - th0) * t
        ctr = root + D * span * t + Cd * (sweep * chord0 * (t ** 1.6))
        r = []
        for a in np.linspace(0, 2 * math.pi, nr, endpoint=False):
            ca, sa = math.cos(a), math.sin(a)
            cc = ca * (0.45 if ca < 0 else 0.55) * ch * 2
            tt = sa * thk / 2 * (1 - 0.6 * max(ca, 0))
            r.append(tuple(ctr + Cd * cc + Td * tt))
        rings.append(r)
    return loft(name, rings)


for x in (1, -1):
    fins.append(fin_loft("Pect" + ("L" if x > 0 else "R"), (1.05 * x, -5.2, C0 - 0.55), (2.45 * x, -4.4, C0 - 0.95),
                         1.15, 0.25, 0.22, 0.08, (0, 1, 0), sweep=0.4))

# eyes (on their bones), teeth, lure
EY = -8.35
EYES = []
for x in (1, -1):
    ex = float(w_at(EY)) * 0.78
    EYES.append(((ex * x, EY, float(c_at(EY)) + 0.95), x))
eyes = [uv_sphere("Eye%d" % i, c, 0.3, (14, 10)) for i, (c, x) in enumerate(EYES)]
# a fleshy socket ring round each eye, sunk into the head (so the eye sits in the skin, not on it)
sockets = []
for c, x in EYES:
    s = uv_sphere("Socket", (c[0] - 0.08 * x, c[1], c[2] - 0.03), 0.36, (14, 10), scale=(0.75, 1.0, 1.0))
    sockets.append(s)
teeth = []
NT = 11
for sx in (1, -1):
    for k in range(NT):
        t = k / (NT - 1)
        y = -10.15 + (Y_HINGE + 0.55 + 10.15) * t
        c = float(c_at(y))
        wx = float(w_at(y)) * (0.86 - 0.03 * t)
        ln = (0.42 - 0.24 * t) * (0.8 if k % 2 else 1.0)
        root = Vector((wx * sx, y, c - palate(y) + 0.06))
        inn = Vector((-sx * 0.05, 0.03, 0))
        teeth.append((tube("Tooth", [root, root + Vector((0, 0, -ln * 0.55)) + inn, root + Vector((0, 0.04, -ln)) + inn * 2],
                           [0.07, 0.045, 0.006], sides=5), "Head"))
        yl = -10.35 + (Y_HINGE + 0.6 + 10.35) * t
        wl = float(np.interp(yl, JYS, JWS)) * 0.97 * (0.84 - 0.03 * t)
        ll = (0.46 - 0.26 * t) * (1.0 if k % 2 else 0.8)
        rl = Vector((wl * sx, yl, float(c_at(yl)) - palate(yl) - 0.08))
        teeth.append((tube("ToothL", [rl, rl + Vector((0, 0, ll * 0.55)) + inn, rl + Vector((0, 0.04, ll)) + inn * 2],
                           [0.075, 0.045, 0.006], sides=5), "Jaw"))
# the illicium: out of the forehead (sunk 0.35 into the skull), up and arching forward over the mouth
LURE_PTS = [Vector((0, -7.75, C0 + 1.35)), Vector((0, -7.95, C0 + 2.1)), Vector((0, -8.35, C0 + 2.85)),
            Vector((0, -9.0, C0 + 3.3)), Vector((0, -9.75, C0 + 3.4)), Vector((0, -10.35, C0 + 3.15)),
            Vector((0, -10.6, C0 + 2.8))]
lure = tube("Lure", LURE_PTS, [0.2, 0.15, 0.12, 0.1, 0.09, 0.085, 0.08], sides=8)
BULB_C = (0, -10.65, C0 + 2.45)
bulb = uv_sphere("Bulb", BULB_C, 0.42, (16, 12), scale=(1, 1, 1.1))
tick("parts")

if MODE == "preview":
    pv = join([body] + fins, "PreviewBody")
    for o in [pv, jaw, lure, bulb] + eyes + [t for t, _ in teeth]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "glowjaw_shape_34.png"), (0, -1, C0), 30)
    preview(os.path.join(OUT, "glowjaw_shape_side.png"), (0, -1, C0), 30, direction=(-1, 0.001, 0.05))
    preview(os.path.join(OUT, "glowjaw_shape_head.png"), (0, -8.5, C0 + 0.5), 10, direction=(-0.6, -1, 0.1))
    sys.exit(0)

# ------------------------------------------------------------------ hi / lo
whole = join([body] + fins + sockets, NAME + "Hi")
body_lo = duplicate(whole, NAME + "Lo")
remesh(whole, 0.03, smooth_iters=2, smooth_factor=0.35)
remesh(body_lo, 0.055, smooth_iters=1, smooth_factor=0.3)
jaw_lo = duplicate(jaw, "JawLo")
remesh(jaw, 0.025)
remesh(jaw_lo, 0.05, smooth_iters=1, smooth_factor=0.3)
lure_lo = duplicate(lure, "LureLo")
tick("remesh")

# ================================================================== colour
BACK = srgb((30, 38, 58))      # deep navy
BACK_D = srgb((20, 25, 40))
FLANK = srgb((58, 72, 96))     # slate blue
BELLY = srgb((150, 160, 172))  # pale grey belly
FIN_EDGE = srgb((70, 96, 130))
GILL = srgb((14, 14, 20))
DOT = srgb((150, 235, 240))    # photophores: pale cyan
LIP = srgb((84, 92, 110))
MOUTH_IN = srgb((22, 12, 15))


def photophores(P):
    """two rows of small round dots along each flank, spaced along the body, plus a few round the head"""
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    c = c_at(y)
    m = np.zeros(len(P))
    for row, zk in ((0, 0.45), (1, -0.25)):
        for yy in np.arange(-5.4 + 0.3 * row, 8.6, 0.62):
            zc = c_at(yy) + zk * ht_at(yy)
            for sx in (1, -1):
                xc = sx * w_at(yy) * math.sqrt(max(0.0, 1 - zk * zk)) * (1 - 0.3 * float(smooth(2.0, 9.5, yy)) * abs(zk))
                r = 0.09 * (1 - 0.5 * float(smooth(4.0, 9.0, yy)))
                d = np.sqrt((x - xc) ** 2 + (y - yy) ** 2 + (z - zc) ** 2)
                m = np.maximum(m, smooth(r, r * 0.4, d))
    for (yy, zk, xk) in ((-9.2, 0.2, 0.9), (-8.8, -0.25, 0.93), (-7.6, 0.55, 0.75), (-7.1, -0.1, 0.98)):
        for sx in (1, -1):
            d = np.sqrt((x - sx * xk * w_at(yy)) ** 2 + (y - yy) ** 2 + (z - (c_at(yy) + zk * ht_at(yy))) ** 2)
            m = np.maximum(m, smooth(0.1, 0.04, d))
    return m


def gill_mask(P):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    c = c_at(y)
    zr = (z - c) / 0.9
    side = smooth(0.55, 0.9, np.abs(x) / np.maximum(w_at(y), 0.2))
    y0 = -5.75 - 0.18 * zr
    return smooth(0.07, 0.0, np.abs(y - y0)) * smooth(0.95, 0.7, np.abs(zr)) * side


def body_paint(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    c = c_at(y)
    n1 = noise3(P, 0.7, octaves=3)
    n2 = noise3(P, 3.1, octaves=2)
    line = c - 0.35 * hb_at(y) + 0.1 * n1
    under = smooth(line + 0.12, line - 0.12, z) * smooth(0.25, -0.35, N[:, 2])
    under = np.maximum(under, smooth(-0.6, -0.88, N[:, 2]) * (z < c))
    up = smooth(0.0, 0.8, N[:, 2])
    col = mix(np.tile(FLANK, (len(P), 1)), BACK, 0.45 + 0.55 * up)
    col = mix(col, BACK_D, smooth(0.15, 0.65, n1) * 0.6)  # a fine dark mottle (moray-like)
    col = mix(col, FLANK * 1.15, smooth(0.35, 0.75, -n2) * 0.25 * (1 - up))
    col = mix(col, BELLY, under * 0.9)
    # ribbon fins: darker body, a slate-blue edge; the pectorals pale
    topz = c + ht_at(y)
    botz = c - hb_at(y)
    dors = smooth(topz + 0.05, topz + 0.3, z)
    anal = smooth(botz - 0.05, botz - 0.3, z)
    col = mix(col, BACK_D, dors * 0.5)
    col = mix(col, FIN_EDGE, np.maximum(smooth(topz + 0.55, topz + 0.95, z), smooth(botz - 0.45, botz - 0.8, z)) * 0.7)
    col = mix(col, srgb((40, 50, 72)), anal * 0.4)
    pect = smooth(0.15, 0.6, np.abs(x) - w_at(y)) * smooth(-5.9, -5.4, y) * smooth(-3.7, -4.2, y)
    col = mix(col, FLANK * 1.2, pect * 0.6)
    # lips: a paler rim round the mouth line
    mm = np.array([mouth_m(v) for v in y])
    pal = c - np.array([palate(v) for v in y])
    lip = mm * smooth(0.12, 0.0, np.abs(z - pal)) * smooth(0.75, 0.95, np.abs(x) / np.maximum(w_at(y), 0.2))
    col = mix(col, LIP, lip * 0.7)
    g = gill_mask(P)
    col = mix(col, GILL, g * 0.9)
    dots = photophores(P)
    col = mix(col, DOT, dots * 0.9)
    col = col * (1 + 0.07 * n2[:, None])
    roof = smooth(0.15, 0.45, mm) * smooth(pal + 0.22, pal + 0.08, z) * smooth(1.02, 0.88, np.abs(x) / np.maximum(w_at(y), 0.2)) * smooth(-0.2, -0.45, N[:, 2])
    col = mix(col, MOUTH_IN, roof)
    rough = 0.3 + 0.08 * n1 + 0.1 * under - 0.08 * g + 0.2 * roof - 0.1 * dots  # wet skin
    return np.clip(col, 0, 1), np.clip(rough, 0.2, 0.85), g


col, rough, gm = body_paint(whole)
paint(whole, "Col", col)
paint(whole, "Rough", np.repeat(rough[:, None], 3, 1))
displace(whole, -0.03 * gm)
set_detail(whole, "leather", scale=150.0)  # slick, finely pored eel skin
his = [whole]
P = verts_np(jaw)
N = normals_np(jaw)
jw_ = np.interp(P[:, 1], JYS, JWS)
jc = mix(np.tile(BELLY, (len(P), 1)), FLANK, smooth(-0.2, 0.4, N[:, 2]) * smooth(0.5, 0.95, np.abs(P[:, 0]) / np.maximum(jw_, 0.2)) * 0.7)
jc = mix(jc, BACK, smooth(0.2, 0.8, np.abs(N[:, 0])) * smooth(0.0, -0.4, N[:, 2]) * 0.35)
jt = np.array([c_at(v) - palate(v) - 0.015 for v in P[:, 1]])
jin = smooth(jt - 0.22, jt - 0.08, P[:, 2]) * smooth(1.05, 0.9, np.abs(P[:, 0]) / np.maximum(jw_, 0.2)) * smooth(0.1, 0.4, N[:, 2])
jlip = smooth(jt - 0.25, jt - 0.08, P[:, 2]) * smooth(0.8, 0.98, np.abs(P[:, 0]) / np.maximum(jw_, 0.2)) * (1 - jin)
jc = mix(jc, LIP, jlip * 0.6)
jc = mix(jc, MOUTH_IN, jin)
dj = photophores(P) * smooth(-9.5, -8.5, P[:, 1])
jc = mix(jc, DOT, dj * 0.8)
paint(jaw, "Col", jc)
paint(jaw, "Rough", np.repeat(np.clip(0.35 + 0.25 * jin, 0, 1)[:, None], 3, 1))
set_detail(jaw, "leather", scale=150.0)
his.append(jaw)
# the lure stalk: navy at the root fading to a pale translucent-looking tip; the bulb pale gold (the game lights it)
lh = hi_copy(lure, 1)
LP = verts_np(lh)
lt = np.clip((LP[:, 2] - (C0 + 1.3)) / 2.0, 0, 1) * 0.5 + np.clip((-8.0 - LP[:, 1]) / 2.6, 0, 1) * 0.5
lcol = mix(np.tile(BACK, (len(LP), 1)), srgb((120, 132, 150)), lt)
paint(lh, "Col", lcol)
paint(lh, "Rough", np.full((len(LP), 3), 0.3))
his.append(lh)
bh = hi_copy(bulb, 1)
BP = verts_np(bh) - np.array(BULB_C)
bcol = mix(np.tile(srgb((255, 236, 150)), (len(BP), 1)), srgb((255, 250, 220)), smooth(0.0, 0.42, -BP[:, 1]))
bcol = mix(bcol, srgb((90, 100, 120)), smooth(0.3, 0.42, BP[:, 2]) * 0.6)  # where the stalk joins
paint(bh, "Col", bcol)
paint(bh, "Rough", np.full((len(BP), 3), 0.15))
his.append(bh)


def flat(objs, rgb, r):
    for o in objs:
        hh = hi_copy(o, 1)
        paint_flat(hh, rgb, r)
        his.append(hh)


flat([t for t, _ in teeth], (232, 226, 206), 0.3)
for i, (c, sx) in enumerate(EYES):  # a pale deep-sea eye: milky green-gold iris, big black pupil, a catchlight
    hh = hi_copy(eyes[i], 2)
    eye_paint(hh, c, (0.85 * sx, -0.45, 0.25), iris=(176, 190, 120), ring=(80, 86, 50), pupil=(6, 6, 8), sclera=(40, 44, 50),
              iris_cos=0.35, pupil_cos=0.66)
    his.append(hh)
tick("paint")

# ------------------------------------------------------------------ rig
BONES = [
    ("Root", None, (0, -4.0, C0), (0, -4.0, C0 + 1.0)),
    ("Neck", "Root", (0, -4.0, C0 + 0.05), (0, -6.0, C0)),
    ("Head", "Neck", (0, -6.0, C0), (0, -10.0, C0 - 0.2)),
    ("Jaw", "Head", (0, Y_HINGE, C0 - 0.5), (0, Y_CHIN, C0 - 0.9)),
    ("Eye_L", "Head", EYES[0][0], (EYES[0][0][0] + 0.35, EYES[0][0][1] - 0.05, EYES[0][0][2])),
    ("Eye_R", "Head", EYES[1][0], (EYES[1][0][0] - 0.35, EYES[1][0][1] - 0.05, EYES[1][0][2])),
    ("Lure1", "Head", tuple(LURE_PTS[1]), tuple(LURE_PTS[3])),
    ("Lure2", "Lure1", tuple(LURE_PTS[3]), tuple(LURE_PTS[6])),
    ("Fin_L", "Neck", (1.1, -5.2, C0 - 0.58), (2.4, -4.45, C0 - 0.95)),
    ("Fin_R", "Neck", (-1.1, -5.2, C0 - 0.58), (-2.4, -4.45, C0 - 0.95)),
    ("Tail1", "Root", (0, -4.0, C0 + 0.05), (0, -1.0, C0)),
    ("Tail2", "Tail1", (0, -1.0, C0), (0, 2.0, C0)),
    ("Tail3", "Tail2", (0, 2.0, C0), (0, 4.6, C0)),
    ("Tail4", "Tail3", (0, 4.6, C0), (0, 6.9, C0)),
    ("Tail5", "Tail4", (0, 6.9, C0), (0, 8.7, C0)),
    ("Tail6", "Tail5", (0, 8.7, C0), (0, 10.1, C0)),
]
decimate(body_lo, 13000)
decimate(jaw_lo, 1500)
arm = armature(NAME, BONES)

SPINE_C = [("Head", -8.0), ("Neck", -5.0), ("Tail1", -2.5), ("Tail2", 0.5), ("Tail3", 3.3), ("Tail4", 5.75), ("Tail5", 7.8), ("Tail6", 9.4)]


def spine_w(y):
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


def write_groups(o, W):
    o.vertex_groups.clear()
    for n, w in W.items():
        g = o.vertex_groups.new(name=n)
        for i in np.nonzero(w > 1e-3)[0]:
            g.add([int(i)], float(w[i]), "REPLACE")
    o.parent = arm
    m = o.modifiers.new("Armature", "ARMATURE")
    m.object = arm


def weigh(o):
    P = verts_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    W = spine_w(y)
    far = np.abs(x) - w_at(y) * 0.8
    f = smooth(0.0, 0.6, far) * smooth(C0 + 0.1, C0 - 0.35, z) * smooth(-5.9, -5.4, y) * smooth(-3.7, -4.3, y)
    for k in W:
        W[k] = W[k] * (1 - f)
    W["Fin_L"] = f * (x > 0)
    W["Fin_R"] = f * (x < 0)
    write_groups(o, W)


def weigh_lure(o):
    """the stalk bends: Head at the sunk root, Lure1 up the rise, Lure2 over the arch"""
    P = verts_np(o)
    PTS = np.array([tuple(p) for p in LURE_PTS])
    seg = np.cumsum([0] + [np.linalg.norm(PTS[i + 1] - PTS[i]) for i in range(len(PTS) - 1)])
    d = np.linalg.norm(P[:, None, :] - PTS[None, :, :], axis=2)
    s = seg[np.argmin(d, axis=1)] / seg[-1]
    s1 = seg[1] / seg[-1]
    s3 = seg[3] / seg[-1]
    wh = smooth(s1, 0.0, s)
    w2 = smooth(s3 - 0.1, s3 + 0.15, s)
    w1 = np.clip(1 - wh - w2, 0, 1)
    write_groups(o, {"Head": wh, "Lure1": w1, "Lure2": w2})


weigh(body_lo)
parts = [body_lo]
weigh_lure(lure_lo)
parts.append(lure_lo)
rigid = [(t, bn) for t, bn in teeth] + [(jaw_lo, "Jaw"), (eyes[0], "Eye_L"), (eyes[1], "Eye_R"), (bulb, "Lure2")]
for o, bn in rigid:
    skin_rigid(o, arm, bn)
    select_only(o)
    bpy.ops.object.shade_smooth()
    parts.append(o)
lo = join(parts, NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.003)
scale_uv_islands(lo, lambda c: c.y < -6.0, 1.5)  # the head
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.06, ray=0.12)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "GlowjawReal.json"), NAME, [lo], BONES,
               dict(version="remake-glowjaw", script="art/blender/scripts/real/glowjaw.py (+ rlib.py, rdetail.py, rmouth.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 2) for v in lo.dimensions],
                    bulb_center=list(fbxspace(BULB_C)), head_center=list(fbxspace((0, -8.0, C0)))))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "glowjaw_lo_34.png"), (0, -1, C0), 30)
preview(os.path.join(OUT, "glowjaw_lo_head.png"), (0, -8.5, C0 + 0.5), 10, direction=(-0.6, -1, 0.1))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "GlowjawReal.blend"), compress=True)
tick("done")
