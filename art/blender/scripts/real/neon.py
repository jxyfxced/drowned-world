# Neon, the giant moon jelly on the mall sign (Sunny Bay underwater boss; story.md "Neon, the jelly on the mall sign": a
# moon jelly that grew bus-sized on the light of a sign that never switched off). Remake 2026-12-13 (a/remake-neon, the
# boss: "not as stiff ... mouths and jaws, head animations ... things on their body connected ... inside of their mouths
# visible, mostly black").
#   blender -b --factory-startup --python art/blender/scripts/real/neon.py -- <out_dir> <repo_root> [preview]
# A real moon jelly (Aurelia) shape: a wide thick dome bell with 16 lappets round a scalloped rim and 8 rhopalia (amber
# sense spots in the notches), the four pink horseshoe gonads and the radial canals showing through the pale bell, a
# hollow underside (subumbrella), a short manubrium with a cross-shaped mouth on four lips (Jaw = the front lip): the
# lips open like a flower into a near-black throat pocket with small ivory nubs round its rim. Four long frilly oral
# arms hang from the lips, 8 long marginal tentacles and 24 finer fringe tentacles hang from the rim; every piece starts
# inside the piece it hangs from (no floating parts). Low poly is built directly (clean loft topology, ~18k tris), the
# high poly = a subdivided, painted copy for the bake. Faces -Y (the Jaw lip is at the front), left = +X, 1 unit = 1
# stud, built at its game size (bell 14.4 wide, 20 tall), rim plane at Z0 (= the server's body box middle).
# Bones: Root (up, at the rim-plane centre), Head (the bell) > Rim_0..7 (bell margin, pulse) > Tent<k>_1..3 (tentacles),
# Head > Neck (manubrium) > Jaw / Lip_L / Lip_B / Lip_R (mouth lips) > Oral<i>_1..3 (oral arms). Every bone has skin.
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
NAME = "Neon"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 1024
Z0 = 11.5  # rim plane height (lifted so the tentacles hang above the preview ground)
R = 7.2  # bell radius
H = 6.6  # crown over the rim plane
HI_ = H - 2.2  # inner (subumbrella) apex: thick jelly in the middle, thin at the rim
RI = R - 0.28
PO, QO = 2.1, 1.7  # dome superellipse
NA = 64  # points round a bell ring
TH = np.linspace(0, 2 * math.pi, NA, endpoint=False)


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
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def scallop(th, v):
    """16 lappets round the rim (notches at every 22.5 deg, the 8 rhopalia in every other notch), only near the rim"""
    lob = np.abs(np.cos(8 * th)) ** 0.6 - 0.62
    return 1 + 0.05 * lob * v ** 8


def z_out(v):
    return H * np.clip(1 - np.asarray(v) ** PO, 0, 1) ** (1 / QO)


def z_in(v):
    return HI_ * np.clip(1 - np.asarray(v) ** PO, 0, 1) ** (1 / QO)


# ------------------------------------------------------------------ bell: outer dome -> rounded rim -> inner dome
def bell_ring(r, z, v):
    f = scallop(TH, v)
    return [(r * f[k] * math.cos(a), r * f[k] * math.sin(a), Z0 + z) for k, a in enumerate(TH)]


vo = np.concatenate([np.linspace(0.025, 0.7, 14) , 0.7 + 0.3 * np.sin(np.linspace(0.08, 1, 12) * math.pi / 2)])
rings = [bell_ring(R * v, float(z_out(v)) - 0.35 * v ** 10, v) for v in vo]
rings += [bell_ring(R + 0.06, -0.55, 1.0), bell_ring(R - 0.14, -0.66, 1.0)]  # the rounded margin, curling a little down
vi = (0.7 + 0.3 * np.sin(np.linspace(1, 0.08, 10) * math.pi / 2)).tolist() + np.linspace(0.66, 0.04, 9).tolist()
rings += [bell_ring(RI * v, float(z_in(v)) - 0.5 * v ** 10, v) for v in vi]
bell = loft("Bell", rings)

# ------------------------------------------------------------------ manubrium, lips and the throat pocket
LIPS = [("Jaw", -math.pi / 2), ("Lip_L", 0.0), ("Lip_B", math.pi / 2), ("Lip_R", math.pi)]
NM = 32
THM = np.linspace(0, 2 * math.pi, NM, endpoint=False)


def cross(th):
    """the mouth is a cross: its four slits run between the lips (at 45 deg off each lip)"""
    return np.abs(np.sin(2 * (th + math.pi / 2)))


def man_ring(r, z, slit=0.0):
    rr = r * (1 + slit * (cross(THM) - 0.5))
    return [(rr[k] * math.cos(a), rr[k] * math.sin(a), Z0 + z) for k, a in enumerate(THM)]


MANU = [(1.9, HI_ + 0.25, 0), (1.75, HI_ - 0.6, 0), (1.55, 3.5, 0), (1.42, 2.7, 0.04), (1.36, 1.9, 0.08), (1.32, 1.0, 0.14),
        (1.3, 0.3, 0.2), (1.22, -0.2, 0.26), (1.02, -0.45, 0.38), (0.8, -0.38, 0.55),  # the lip rim curls in
        (0.66, -0.15, 0.6), (0.62, 0.4, 0.5), (0.58, 1.0, 0.35), (0.5, 1.7, 0.2), (0.34, 2.3, 0.1)]  # up the throat
man = loft("Manubrium", [man_ring(r, z, s) for r, z, s in MANU])
THROAT_Z = -0.12  # verts of the manubrium inside the lip rim curl (radius < this curve) are the throat

# small ivory nubs round the inner lip rim (3 per lip), pointing in and a little up
teeth = []
for bn, phi in LIPS:
    for j in (-1, 0, 1):
        a = phi + j * 0.36
        d = Vector((math.cos(a), math.sin(a), 0))
        root = d * 0.86 + Vector((0, 0, Z0 - 0.3))
        teeth.append((tube("Tooth", [root, root - d * 0.17 + Vector((0, 0, 0.06)), root - d * 0.33 + Vector((0, 0, 0.14))],
                           [0.1, 0.06, 0.008], sides=5), bn))


# ------------------------------------------------------------------ oral arms (frilly ribbons) from the lips
def oral_path(phi, t):
    d = np.array([math.cos(phi), math.sin(phi), 0.0])
    tg = np.array([-math.sin(phi), math.cos(phi), 0.0])
    r = 0.75 + 1.9 * t ** 0.75
    return d * r + tg * 0.45 * math.sin(math.pi * t) + np.array([0, 0, Z0 + 0.15 - 8.9 * t])


def oral_arm(name, phi):
    n, ns = 34, 14
    d = np.array([math.cos(phi), math.sin(phi), 0.0])
    tg = np.array([-math.sin(phi), math.cos(phi), 0.0])
    rings, ts = [], []
    for i in range(n + 1):
        t = i / n
        c = oral_path(phi, t)
        w = 0.5 + 1.15 * math.sin(math.pi * (0.15 + 0.7 * t)) * (1 - 0.3 * t)
        w *= 1 - 0.75 * smooth(0.85, 1.0, t)
        th = 0.3 * (1 - 0.5 * t)
        r = []
        for a in np.linspace(0, 2 * math.pi, ns, endpoint=False):
            ca, sa = math.cos(a), math.sin(a)
            edge = abs(ca) ** 3
            fr = 0.45 * edge * math.sin(2 * math.pi * 9 * t + 1.7 * ca + phi) * smooth(0.05, 0.25, t)  # ruffles along the edges
            p = c + tg * ca * w + d * (sa * th + fr)
            r.append(tuple(p))
        rings.append(r)
        ts.append(t)
    o = loft(name, rings)
    tv = np.repeat(np.array(ts), ns).tolist() + [0.0, 1.0]  # loft verts: rings in order, then the two cap centres
    return o, np.array(tv)


orals = [oral_arm("Oral%d" % (i + 1), phi) for i, (_, phi) in enumerate(LIPS)]


# ------------------------------------------------------------------ tentacles from the rim
def tent_path(th, t, length, wob):
    d = np.array([math.cos(th), math.sin(th), 0.0])
    tg = np.array([-math.sin(th), math.cos(th), 0.0])
    rr = (R - 0.16) + 0.9 * math.sin(math.pi * min(t * 1.4, 1)) + 0.3 * t
    return d * rr + tg * wob * math.sin(t * 5.0 + th * 3) + np.array([0, 0, Z0 + 0.15 - length * t])


def tentacle(name, th, length, r0, sides, n, wob):
    pts = [tent_path(th, i / n, length, wob) for i in range(n + 1)]
    radii = [r0 * (1 - 0.88 * (i / n) ** 0.8) for i in range(n + 1)]
    o = tube(name, pts, radii, sides=sides)
    tv = np.repeat(np.arange(n + 1) / n, sides).tolist() + [1.0]
    return o, np.array(tv)


TENT_TH = [k * math.pi / 4 for k in range(8)]  # main tentacles and the 8 rim bones (k = 6 is the front, -Y)
TENT_LEN = 11.0
tents = []  # (obj, t per vert, chain k)
for k, th in enumerate(TENT_TH):
    o, tv = tentacle("Tent%d" % k, th, TENT_LEN, 0.3, 7, 22, 0.35)
    tents.append((o, tv, k))
    for j in (1, 2, 3):
        thf = th + j * math.pi / 16
        o, tv = tentacle("Fringe", thf, 7.2 + 1.3 * math.sin(k * 2.1 + j), 0.13, 5, 14, 0.25)
        tents.append((o, tv, k if j < 2 else (k + 1) % 8 if j == 3 else k))
tick("parts")

if MODE == "preview":
    pv = join([bell, man] + [o for o, _ in orals] + [o for o, _, _ in tents] + [t for t, _ in teeth], "PreviewBody")
    preview(os.path.join(OUT, "neon_shape_34.png"), (0, 0, Z0 - 2), 34, direction=(-0.62, -0.78, 0.12))
    preview(os.path.join(OUT, "neon_shape_under.png"), (0, 0, Z0), 13, direction=(-0.3, -0.8, -0.5))
    print("TRIS", tris_of(pv))
    sys.exit(0)

# ================================================================== colour (painted on the high copies)
BELL_C = srgb((196, 238, 250))  # pale aqua-white, the crown
BELL_E = srgb((120, 222, 246))  # cyan toward the rim
RIMC = srgb((168, 250, 255))
CANAL = srgb((236, 252, 255))
GONAD = srgb((246, 118, 196))  # the four pink horseshoes
RHOP = srgb((255, 186, 72))  # amber sense spots
SUB = srgb((150, 186, 236))
LILAC = srgb((196, 156, 236))
LIPC = srgb((246, 140, 204))
FRILL = srgb((255, 172, 222))
TENTC = srgb((196, 240, 255))
MOUTH = srgb((14, 9, 10))  # near-black, a touch warm
his = []


def polar(P):
    x, y, z = P[:, 0], P[:, 1], P[:, 2] - Z0
    return np.hypot(x, y), np.arctan2(y, x), z


def bell_paint(h):
    P = verts_np(h)
    N = normals_np(h)
    r, th, z = polar(P)
    v = r / R
    outer = ~((N[:, 2] < -0.15) & (v < 0.97))  # the underside faces down into the hollow
    n1 = noise3(P, 0.35, octaves=3)
    n2 = noise3(P, 3.0, octaves=2)
    col = mix(np.tile(BELL_C, (len(P), 1)), BELL_E, smooth(0.25, 0.95, v) * 0.85)
    col = mix(col, RIMC, smooth(0.9, 0.99, v) * 0.7)
    # radial canals (16, branching toward the rim) and the ring canal
    can = smooth(0.035, 0.0, np.abs(np.sin(8 * th)) * r * 0.2) * smooth(0.12, 0.3, v)
    can = np.maximum(can, smooth(0.03, 0.0, np.abs(np.sin(16 * th)) * r * 0.12) * smooth(0.6, 0.8, v))
    can = np.maximum(can, smooth(0.025, 0.0, np.abs(v - 0.93)))
    col = mix(col, CANAL, can * 0.75)
    # four horseshoe gonads round the middle (seen through the bell)
    gon = np.zeros(len(P))
    for q in range(4):
        a = q * math.pi / 2 + math.pi / 4
        c = np.array([0.27 * R * math.cos(a), 0.27 * R * math.sin(a)])
        dd = np.hypot(P[:, 0] - c[0], P[:, 1] - c[1])
        ring = smooth(0.42, 0.18, np.abs(dd - 1.1)) * (np.cos(np.arctan2(P[:, 1] - c[1], P[:, 0] - c[0]) - a) < 0.55)
        gon = np.maximum(gon, ring)
    col = mix(col, GONAD, gon * smooth(0.8, 0.4, v) * 0.85)
    # rhopalia in every other notch (8 amber spots on the margin)
    rho = np.zeros(len(P))
    for k in range(8):
        a = TENT_TH[k] + math.pi / 8
        p = np.array([R * math.cos(a), R * math.sin(a), Z0 - 0.4])
        rho = np.maximum(rho, smooth(0.32, 0.12, np.linalg.norm(P - p, axis=1)))
    col = mix(col, RHOP, rho)
    # the underside: bluer, with fine concentric muscle rings
    und = (~outer).astype(float)
    musc = 0.5 + 0.5 * np.sin(r * 9.0)
    col = mix(col, SUB * (0.9 + 0.12 * musc[:, None]), und * 0.75)
    col = mix(col, GONAD * 0.8, und * gon * smooth(0.75, 0.35, v) * 0.6)
    col = col * (1 + 0.05 * n1[:, None] + 0.03 * n2[:, None])
    # tiny white warts (stinging cells) on the top
    warts = smooth(0.66, 0.74, noise3(P, 6.0, octaves=1)) * (1 - und)
    col = mix(col, np.array([1.0, 1.0, 1.0]), warts * 0.35)
    rough = 0.16 + 0.05 * n1 + 0.08 * und
    return np.clip(col, 0, 1), np.clip(rough, 0.08, 0.6)


def man_paint(h):
    P = verts_np(h)
    N = normals_np(h)
    r, th, z = polar(P)
    zr = np.interp(z, [-0.45, 0.4, 1.7], [1.0, 0.62, 0.5])  # rough throat radius at that height
    throat = (r < zr * 0.93 + 0.12) & (z < 2.4) & (z > -0.4) | ((r < 0.8) & (z > -0.1))
    col = mix(np.tile(LILAC, (len(P), 1)), LIPC, smooth(1.0, -0.4, z) * 0.85)
    col = col * (1 + 0.06 * noise3(P, 2.0, octaves=2)[:, None])
    # a soft dark band just inside the rim then black: the mouth reads as a hole
    col = mix(col, MOUTH, throat.astype(float))
    rough = np.where(throat, 0.88, 0.24)
    return np.clip(col, 0, 1), rough


def oral_paint(h, phi):
    P = verts_np(h)
    d = np.array([math.cos(phi), math.sin(phi), 0.0])
    tg = np.array([-math.sin(phi), math.cos(phi), 0.0])
    t = np.clip((Z0 + 0.15 - P[:, 2]) / 8.9, 0, 1)
    c = np.array([oral_path(phi, tt) for tt in t])
    edge = np.abs((P - c) @ tg) / np.maximum(0.3, 0.5 + 1.15 * np.sin(math.pi * (0.15 + 0.7 * t)) * (1 - 0.3 * t))
    col = mix(np.tile(LILAC, (len(P), 1)), FRILL, smooth(0.45, 0.95, edge) * 0.9)
    col = mix(col, LIPC, smooth(0.6, 1.0, t) * 0.5)
    dots = smooth(0.6, 0.7, noise3(P, 5.0, octaves=1))
    col = mix(col, np.array([1.0, 0.92, 0.97]), dots * 0.3)
    # the groove down the middle of the arm (the food channel to the mouth): darker
    groove = smooth(0.18, 0.0, edge) * smooth(0.0, 0.2, ((P - c) @ d))
    col = mix(col, LILAC * 0.55, groove * 0.6)
    return np.clip(col, 0, 1), np.full(len(P), 0.3)


def tent_paint(h, tv_lo, n):
    P = verts_np(h)
    col = np.tile(TENTC, (len(P), 1))
    # faint banding (cnidocyte rings) and pinker tips; z gives the run along the tentacle
    band = 0.5 + 0.5 * np.sin(P[:, 2] * 7.0)
    col = col * (0.93 + 0.08 * band[:, None])
    col = mix(col, FRILL, smooth(Z0 - 5.0, Z0 - 10.5, P[:, 2]) * 0.6)
    return np.clip(col, 0, 1), np.full(len(P), 0.22)


def hi_paint(o, fn, *a, detail=None, level=1):
    hh = hi_copy(o, level)
    c, r = fn(hh, *a)
    paint(hh, "Col", c)
    paint(hh, "Rough", np.repeat(np.asarray(r)[:, None], 3, 1))
    if detail:
        set_detail(hh, detail[0], **detail[1])
    his.append(hh)
    return hh


hb = hi_paint(bell, bell_paint, level=2)
displace(hb, 0.012 * noise3(verts_np(hb), 1.6, octaves=2))  # a soft, uneven jelly surface
hi_paint(man, man_paint, level=2)
for i, (o, _) in enumerate(orals):
    hi_paint(o, oral_paint, LIPS[i][1], detail=("flesh", dict(scale=60.0)))
for o, tv, k in tents:
    hi_paint(o, tent_paint, tv, 0)
for t, _ in teeth:
    hh = hi_copy(t, 1)
    paint_flat(hh, (236, 228, 204), 0.35)
    his.append(hh)
tick("paint")

# ------------------------------------------------------------------ rig
def tp(th, t):
    return tuple(tent_path(th, t, TENT_LEN, 0.35))


BONES = [("Root", None, (0, 0, Z0), (0, 0, Z0 + 1.0)), ("Head", "Root", (0, 0, Z0 + 1.5), (0, 0, Z0 + H))]
for k, th in enumerate(TENT_TH):
    c, s = math.cos(th), math.sin(th)
    BONES.append(("Rim_%d" % k, "Head", (0.55 * R * c, 0.55 * R * s, Z0 + float(z_out(0.55))), (R * c, R * s, Z0 - 0.35)))
    BONES.append(("Tent%d_1" % k, "Rim_%d" % k, tp(th, 0.0), tp(th, 1 / 3)))
    BONES.append(("Tent%d_2" % k, "Tent%d_1" % k, tp(th, 1 / 3), tp(th, 2 / 3)))
    BONES.append(("Tent%d_3" % k, "Tent%d_2" % k, tp(th, 2 / 3), tp(th, 1.0)))
BONES.append(("Neck", "Head", (0, 0, Z0 + HI_), (0, 0, Z0 + 0.4)))
for i, (bn, phi) in enumerate(LIPS):
    c, s = math.cos(phi), math.sin(phi)
    BONES.append((bn, "Neck", (0.45 * c, 0.45 * s, Z0 + 0.35), (1.2 * c, 1.2 * s, Z0 - 0.5)))
    BONES.append(("Oral%d_1" % (i + 1), bn, tuple(oral_path(phi, 0.06)), tuple(oral_path(phi, 0.37))))
    BONES.append(("Oral%d_2" % (i + 1), "Oral%d_1" % (i + 1), tuple(oral_path(phi, 0.37)), tuple(oral_path(phi, 0.68))))
    BONES.append(("Oral%d_3" % (i + 1), "Oral%d_2" % (i + 1), tuple(oral_path(phi, 0.68)), tuple(oral_path(phi, 1.0))))
arm = armature(NAME, BONES)


def chain_w(t, names, centres):
    """tent weights along a chain: {bone: (N,)} from the run parameter t"""
    cs = np.array(centres)
    out = {n: np.zeros(len(t)) for n in names}
    tc = np.clip(t, cs[0], cs[-1])
    i = np.clip(np.searchsorted(cs, tc) - 1, 0, len(cs) - 2)
    f = (tc - cs[i]) / (cs[i + 1] - cs[i])
    f = f * f * (3 - 2 * f)
    for k in range(len(cs) - 1):
        sel = i == k
        out[names[k]][sel] += 1 - f[sel]
        out[names[k + 1]][sel] += f[sel]
    return out


def ring_split(th, n, offset, sharp=False):
    """angle -> (bone index a, bone index b, share of b) for n bones spaced round the circle starting at offset"""
    a = ((th - offset) % (2 * math.pi)) / (2 * math.pi / n)
    k0 = np.floor(a).astype(int) % n
    f = a - np.floor(a)
    f = smooth(0.3, 0.7, f) if sharp else f * f * (3 - 2 * f)
    return k0, (k0 + 1) % n, f


def apply_w(o, W):
    o.vertex_groups.clear()
    for nme, w in W.items():
        g = o.vertex_groups.new(name=nme)
        for i in np.nonzero(w > 1e-3)[0]:
            g.add([int(i)], float(w[i]), "REPLACE")
    o.parent = arm
    m = o.modifiers.new("Armature", "ARMATURE")
    m.object = arm


def weigh_bell(o):
    P = verts_np(o)
    r, th, z = polar(P)
    m = smooth(0.35, 0.92, r / R)
    k0, k1, f = ring_split(th, 8, 0.0)
    W = {"Head": 1 - m}
    for k in range(8):
        W["Rim_%d" % k] = m * ((k0 == k) * (1 - f) + (k1 == k) * f)
    apply_w(o, W)


def weigh_man(o):
    P = verts_np(o)
    r, th, z = polar(P)
    lip = smooth(1.5, 0.0, z)
    k0, k1, f = ring_split(th, 4, -math.pi / 2, sharp=True)
    W = {"Neck": 1 - lip}
    for i, (bn, _) in enumerate(LIPS):
        W[bn] = lip * ((k0 == i) * (1 - f) + (k1 == i) * f)
    apply_w(o, W)


def weigh_chain(o, tv, first, chain):
    W = chain_w(tv, [first] + chain, [0.0, 0.2, 0.52, 0.85])
    apply_w(o, W)


weigh_bell(bell)
weigh_man(man)
for i, (o, tv) in enumerate(orals):
    weigh_chain(o, tv, LIPS[i][0], ["Oral%d_%d" % (i + 1, j) for j in (1, 2, 3)])
for o, tv, k in tents:
    weigh_chain(o, tv, "Rim_%d" % k, ["Tent%d_%d" % (k, j) for j in (1, 2, 3)])
for t, bn in teeth:
    skin_rigid(t, arm, bn)
parts = [bell, man] + [o for o, _ in orals] + [o for o, _, _ in tents] + [t for t, _ in teeth]
lo = join(parts, NAME)
bad = limit_weights(lo, 4)
print("TRIS", tris_of(lo), "unweighted", bad)
tick("rig")
smart_uv(lo, margin=0.003)
scale_uv_islands(lo, lambda c: abs(c.z - Z0) < 1.6 and math.hypot(c.x, c.y) < 1.5, 1.6)  # the mouth gets more texels
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.05, ray=0.1)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "NeonReal.json"), NAME, [lo], BONES,
               dict(version="remake-neon", script="art/blender/scripts/real/neon.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 2) for v in lo.dimensions],
                    rim_plane_z=Z0))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "neon_lo_34.png"), (0, 0, Z0 - 2), 34, direction=(-0.62, -0.78, 0.12))
preview(os.path.join(OUT, "neon_lo_under.png"), (0, 0, Z0 - 0.5), 9, direction=(-0.15, -0.95, -0.3))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "NeonReal.blend"), compress=True)
tick("done")
