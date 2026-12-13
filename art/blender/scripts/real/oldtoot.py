# Old Toot, the tugboat mimic boss of the big raider nests (story.md "Old Toot": Tootsie, Sunny Bay Harbor's old red
# tug No. 2). Remake 2026-12-13 (a/remake-toot; the boss: "not as stiff ... mouths and jaws, head animations ... things
# on their body connected ... inside of their mouths visible, mostly black").
#   blender -b --factory-startup --python art/blender/scripts/real/oldtoot.py -- <out_dir> <repo_root> [preview]
# A real old harbor tug: a round-bowed steel hull in faded, chipped red paint with rust streaks, a black boot-top at
# the water line and dark anti-fouling with algae and barnacles below it; a white deckhouse with brass portholes and
# a door, a raked wheelhouse on top (its roof, horn and searchlight), a black smokestack with a red band and soot (his
# weak spot), an H-bitt, winch and rope coil on the aft deck, a life ring, and tyre bumpers hanging on ropes all round.
# The mimic: the BOW IS THE JAW. The whole foredeck (bulwark, deck and the hull above the lip line) is an upper jaw on
# a hinge at its back top edge; it opens to a near-black matte mouth with dark gums, blunt ivory teeth on both rims and
# a dark tongue lying on the floor; rows of tyres are his lips; dark cheek skin joins the jaw to the hull at the corners
# of the mouth (it stretches when he opens, never see-through). His eyes are the two big round wheelhouse windows:
# eyeballs in brass porthole rings with white steel eyelids that blink; the wheelhouse is his head (it leans and turns,
# its walls bend at the base so it never leaves the deckhouse). Every piece is sunk into the piece it grows from.
# Built at play size in studs: keel bottom at z 0, sea line at z 2.3 (his server box is 8 x 7 x 17 and floats 1.2 above
# the sea), front = -Y (Roblox -Z), left = +X, stack top (the weak spot) the highest point at z 7.0.
# Bones: Root (unweighted), Body > Jaw (hinge) ; Body > Tongue1..3 ; Body > Head (wheelhouse) > Eye_L/R, Lid_L/R ;
# Body > Stack ; Body > Tyre_L1..4 / Tyre_R1..4 (the side bumpers swing on their ropes). Every bone except Root has skin.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
from rdetail import set_detail, attr_float
import numpy as np
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "OldToot"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 1024
rng = np.random.default_rng(11)

# ------------------------------------------------------------------ hull shape (all numpy-friendly)
L = 8.4  # half length
B0 = 3.2  # half beam
ZW = 2.3  # sea line
YH = -3.6  # the jaw's hinge line (back of the foredeck)
ZL = 2.75  # the lip line (jaw bottom / lower bow top)
ZF = 1.95  # mouth floor
REST_OPEN = 6.0  # degrees the jaw is built open


def beam(y):
    y = np.asarray(y, dtype=np.float64)
    t = np.abs(y) / L
    e = np.where(y < 0, 2.1, 3.2)
    return B0 * np.clip(1 - t ** e, 0, None) ** (1 / 2.3)


def sheer(y):
    y = np.asarray(y, dtype=np.float64)
    return 3.95 + 0.7 * smooth(-2.5, -8.4, y) + 0.15 * smooth(5.5, 8.4, y)


def deck(y):
    return sheer(y) - 0.55


def keel(y):
    y = np.asarray(y, dtype=np.float64)
    t = np.abs(y) / L
    return np.where(y < 0, 1.5, 1.2) * t ** 3


def hx(y, z):
    zs, z0 = sheer(y), keel(y)
    s = np.clip((zs - np.asarray(z)) / np.maximum(zs - z0, 1e-3), 0, 1)
    return beam(y) * np.clip(1 - s ** 2.4, 0, None) ** (1 / 2.4)


def f(v):
    return float(v)


HZ = f(sheer(YH))
HINGE = Vector((0, YH, HZ))
OPEN_M = Matrix.Translation(HINGE) @ Matrix.Rotation(math.radians(-REST_OPEN), 4, "X") @ Matrix.Translation(-HINGE)


def rot_open(p):
    return OPEN_M @ Vector(p)


def mk(name, verts, faces, smooth_on=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = smooth_on
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def box(name, lo, hi):
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    fc = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return mk(name, v, fc, False)


def loft(name, rings, smooth_on=True, caps=True):
    bm = bmesh.new()
    vr = [[bm.verts.new(Vector(p)) for p in r] for r in rings]
    n = len(rings[0])
    for i in range(len(vr) - 1):
        for k in range(n):
            bm.faces.new((vr[i][k], vr[i][(k + 1) % n], vr[i + 1][(k + 1) % n], vr[i + 1][k]))
    if caps:
        for ring in (vr[0], vr[-1]):
            c = bm.verts.new(sum((x.co for x in ring), Vector()) / n)
            for k in range(n):
                bm.faces.new((ring[k], ring[(k + 1) % n], c))
    else:  # the end rings are collapsed onto a line: weld them shut (a stem / stern post), no fan
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = smooth_on
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def boolean(o, cutter, op="DIFFERENCE", keep=False):
    select_only(o)
    m = o.modifiers.new("B", "BOOLEAN")
    m.operation = op
    m.object = cutter
    m.solver = "EXACT"
    bpy.ops.object.modifier_apply(modifier=m.name)
    if not keep:
        bpy.data.objects.remove(cutter)


def bevel(o, w, seg=2):
    select_only(o)
    m = o.modifiers.new("Bv", "BEVEL")
    m.width = w
    m.segments = seg
    m.limit_method = "ANGLE"
    bpy.ops.object.modifier_apply(modifier=m.name)


def cylinder(name, p0, p1, r, sides=12, r1=None):
    a, b = Vector(p0), Vector(p1)
    d = (b - a).normalized()
    q = Vector((0, 0, 1)).rotation_difference(d)
    rings = []
    for c, rr in ((a, r), (b, r if r1 is None else r1)):
        rings.append([c + q @ Vector((math.cos(2 * math.pi * k / sides) * rr, math.sin(2 * math.pi * k / sides) * rr, 0))
                      for k in range(sides)])
    return loft(name, rings)


def torus(name, center, axis, R, r, seg=(12, 6)):
    c = Vector(center)
    q = Vector((0, 0, 1)).rotation_difference(Vector(axis).normalized())
    v, fc = [], []
    for i in range(seg[0]):
        a = 2 * math.pi * i / seg[0]
        for j in range(seg[1]):
            b = 2 * math.pi * j / seg[1]
            p = Vector(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b)))
            v.append(c + q @ p)
    for i in range(seg[0]):
        for j in range(seg[1]):
            i1, j1 = (i + 1) % seg[0], (j + 1) % seg[1]
            fc.append((i * seg[1] + j, i1 * seg[1] + j, i1 * seg[1] + j1, i * seg[1] + j1))
    return mk(name, v, fc)


def cone(name, base, axis, r0, r1, h, sides=8, hole=0.0):
    """a barnacle: a truncated cone sunk a little into the surface, with a dark pit in its top"""
    ax = Vector(axis).normalized()
    q = Vector((0, 0, 1)).rotation_difference(ax)
    c0 = Vector(base) - ax * 0.08
    c1 = Vector(base) + ax * h
    v, fc = [], []
    for c, r in ((c0, r0), (c1, r1)):
        for k in range(sides):
            a = 2 * math.pi * k / sides + rng.uniform(-0.15, 0.15)
            v.append(c + q @ Vector((math.cos(a) * r, math.sin(a) * r, 0)))
    if hole > 0:
        for k in range(sides):
            a = 2 * math.pi * k / sides
            v.append(c1 - ax * h * 0.4 + q @ Vector((math.cos(a) * r1 * hole, math.sin(a) * r1 * hole, 0)))
    for k in range(sides):
        k1 = (k + 1) % sides
        fc.append((k, k1, sides + k1, sides + k))
    fc.append(tuple(range(sides))[::-1])
    if hole > 0:
        for k in range(sides):
            k1 = (k + 1) % sides
            fc.append((sides + k, sides + k1, 2 * sides + k1, 2 * sides + k))
        fc.append(tuple(range(2 * sides, 3 * sides)))
    else:
        fc.append(tuple(range(sides, 2 * sides)))
    return mk(name, v, fc)


def tooth(base, tip, r, sides=8, sink=0.3):
    b, t = Vector(base), Vector(tip)
    d = t - b
    return tube("Tooth", [b - d * sink, b + d * 0.35, b + d * 0.75, t], [r, r * 0.97, r * 0.85, r * 0.6], sides=sides)


# ================================================================== shapes
M = 11  # side samples per hull ring


def hull_ring(y):
    zs, z0, zd = f(sheer(y)), f(keel(y)), f(deck(y))
    B = f(beam(y))
    side = []
    for k in range(M):
        s = (k / M) ** 1.15
        z = zs - s * (zs - z0)
        side.append((f(hx(y, z)), z))
    pts = [(x, y, z) for x, z in side] + [(0.0, y, z0)] + [(-x, y, z) for x, z in reversed(side)]
    xi = max(B - min(0.22, B * 0.3), 0.05)
    pts += [(-xi, y, zs), (-xi, y, zd), (-xi * 0.5, y, zd + 0.04), (0.0, y, zd + 0.06), (xi * 0.5, y, zd + 0.04),
            (xi, y, zd), (xi, y, zs)]
    return pts


N_RING = 48
YS = [-L * 0.985 * math.cos(math.pi * k / (N_RING - 1)) for k in range(N_RING)]
YTIP, YSTERN = YS[0], YS[-1]


def cav_ring(y, zb, zt, inset, corner=0.45):
    """a mouth cavity cross-section: the hull's own sides moved in by inset, a rounded floor at zb, open above zt"""
    side = []
    for z in np.linspace(zt, zb + 0.3, 4):
        side.append((max(f(hx(y, z)) - inset, 0.1), float(z)))
    xb = max(f(hx(y, zb + 0.3)) - inset, 0.1)
    side += [(max(xb - 0.15, 0.08), zb + 0.06), (max(xb - corner, 0.05), zb)]
    return [(x, y, z) for x, z in side] + [(-x, y, z) for x, z in reversed(side)]


def make_hull():
    rings = [hull_ring(y) for y in YS]
    # close both ends as a narrow stem / stern post (a fan cap would dip into the deck: a notch in the bow)
    stem = [(0.0, YTIP - 0.1, z) for x, _, z in rings[0]]
    post = [(0.0, YSTERN + 0.08, z) for x, _, z in rings[-1]]
    hull = loft("Hull", [stem] + rings + [post], caps=False)
    bm = bmesh.new()
    bm.from_mesh(hull.data)
    print("HULL manifold", all(e.is_manifold for e in bm.edges), len(bm.verts))
    bm.free()
    jaw = duplicate(hull, "Jaw")
    cut = box("JawBox", (-6, -10, ZL), (6, YH, 8))
    boolean(jaw, cut, "INTERSECT", keep=True)
    boolean(hull, cut, "DIFFERENCE")
    print("JAW verts", len(jaw.data.vertices), "z min", round(min(v.co.z for v in jaw.data.vertices), 2),
          "HULL z max ahead of hinge", round(max([v.co.z for v in hull.data.vertices if v.co.y < YH - 0.1] or [0]), 2))
    # the lower mouth (floor ZF, open above the lip) in the bow, the roof cavity inside the jaw
    cy = np.linspace(-7.75, -3.85, 14)
    boolean(hull, loft("CavLo", [cav_ring(f(y), ZF, ZL + 0.6, 0.35) for y in cy]))
    cy2 = np.linspace(-7.85, -3.85, 14)
    roof = []  # the jaw's mouth roof: the sides moved in, a rounded ceiling under the foredeck
    for y in cy2:
        top = f(deck(y)) - 0.3
        side = []
        for z in np.linspace(ZL - 0.6, top - 0.3, 4):
            side.append((max(f(hx(y, z)) - 0.3, 0.1), float(z)))
        xt = max(f(hx(y, top - 0.3)) - 0.3, 0.1)
        side += [(max(xt - 0.12, 0.08), top - 0.05), (max(xt - 0.3, 0.05), top)]
        roof.append([(x, f(y), z) for x, z in side] + [(-x, f(y), z) for x, z in reversed(side)])
    boolean(jaw, loft("CavHi", roof))
    return hull, jaw


def lip_path(z, pad):
    """the hull's outline at height z ahead of the hinge: starboard back to the tip and round to port"""
    ys = [y for y in YS if y < YH - 0.05]
    pts = [(f(hx(y, z)) + pad, y, z) for y in reversed(ys)]
    pts.append((0.0, YTIP - pad * 0.8, z))
    pts += [(-f(hx(y, z)) - pad, y, z) for y in ys]
    return pts


def yfront(x, z):
    """the y where the bow's surface at height z reaches |x| (bisection on the planform)"""
    a, b = YTIP, YH
    if f(hx(b, z)) <= abs(x):
        return b
    for _ in range(40):
        m = (a + b) / 2
        if f(hx(m, z)) < abs(x):
            a = m
        else:
            b = m
    return (a + b) / 2


def bow_normal(x, y, z):
    e = 0.02
    d = (f(hx(y + e, z)) - f(hx(y - e, z))) / (2 * e)
    if abs(x) < 0.05:
        return Vector((0, -1, 0))
    return Vector((math.copysign(1, x), -d, 0)).normalized()


def lip_tyres(z, xs, r_major=0.42, r_minor=0.17):
    out = []
    for x in xs:
        y = yfront(x, z)
        n = bow_normal(x, y, z)
        c = Vector((x, y, z)) + n * (r_minor + 0.02) - Vector((0, 0.0, 0))
        out.append(torus("LipTyre", tuple(c), tuple(n), r_major, r_minor, (12, 6)))
    return out


def make_cheek(sx):
    """dark flesh joining the lower lip's inner edge to the jaw's rim at the corner of the mouth"""
    cols = np.linspace(YH - 0.08, YH - 2.6, 10)
    rows = 6
    v, fc = [], []
    for y in cols:
        xs = sx * (f(hx(y, ZL)) - 0.18)
        b = Vector((xs, y, ZL - 0.12))
        tp = rot_open((xs, y, ZL + 0.12))
        for k in range(rows):
            fr = k / (rows - 1)
            p = b.lerp(tp, fr)
            p.x -= sx * 0.25 * math.sin(math.pi * fr)
            v.append(p)
    for i in range(len(cols) - 1):
        for k in range(rows - 1):
            a = i * rows + k
            fc.append((a, a + 1, a + rows + 1, a + rows))
    o = mk("Cheek", v, fc)
    select_only(o)
    m = o.modifiers.new("S", "SOLIDIFY")
    m.thickness = 0.06
    m.offset = 0
    bpy.ops.object.modifier_apply(modifier=m.name)
    return o


def make_tongue():
    path = [(0, -3.95, ZF + 0.1), (0, -4.8, ZF + 0.24), (0, -5.7, ZF + 0.3), (0, -6.5, ZF + 0.3), (0, -7.05, ZF + 0.26)]
    pts = []
    for i in range(len(path) - 1):
        a, b = Vector(path[i]), Vector(path[i + 1])
        for s in range(3):
            pts.append(a.lerp(b, s / 3))
    pts.append(Vector(path[-1]))
    n = len(pts)
    rings, ts = [], []
    ns = 12
    for i, p in enumerate(pts):
        t = i / (n - 1)
        w = 0.8 - 0.2 * t ** 1.5
        w *= 1 - 0.5 * smooth(0.86, 1.0, t)
        th = 0.24 * (1 - 0.3 * t) * (1 - 0.5 * smooth(0.9, 1.0, t))
        r = []
        for a in np.linspace(0, 2 * math.pi, ns, endpoint=False):
            ca, sa = math.cos(a), math.sin(a)
            z = sa * th
            if sa > 0:
                z -= 0.06 * math.exp(-(ca * 4) ** 2)
            r.append((ca * w, p.y, p.z + z))
        rings.append(r)
        ts.append(t)
    o = loft("Tongue", rings)
    tv = np.array(np.repeat(np.array(ts), ns).tolist() + [0.0, 1.0])
    return o, tv, pts


# deckhouse / wheelhouse / stack
DH = dict(x=2.35, y0=-3.25, y1=2.6, z0=3.15, z1=5.15)
WH = dict(x=1.85, y1=-0.35, z0=5.05, z1=6.42)


def wh_front(z):
    return -2.85 - 0.14 * (z - WH["z0"]) / (WH["z1"] - WH["z0"])


def make_deckhouse():
    o = box("Deckhouse", (-DH["x"], DH["y0"], DH["z0"]), (DH["x"], DH["y1"], DH["z1"]))
    bevel(o, 0.09, 2)
    return o


def make_wheelhouse():
    rings = []
    zs = np.linspace(WH["z0"], WH["z1"], 6)
    c = 0.16
    for z in zs:
        yf, yb, x = wh_front(z), WH["y1"], WH["x"]
        z = float(z)
        rings.append([(x - c, yf, z), (x, yf + c, z), (x, yb - c, z), (x - c, yb, z), (-x + c, yb, z), (-x, yb - c, z),
                      (-x, yf + c, z), (-x + c, yf, z)])
    o = loft("Wheelhouse", rings, smooth_on=False)
    roof = box("Roof", (-WH["x"] - 0.28, wh_front(WH["z1"]) - 0.32, WH["z1"] - 0.04), (WH["x"] + 0.28, WH["y1"] + 0.25, WH["z1"] + 0.16))
    bevel(roof, 0.05, 2)
    return o, roof


def make_stack():
    rings = []
    def ell(z, k, inner=1.0):
        u = (z - 5.05) / (7.0 - 5.05)
        cy = 1.35 + 0.25 * u
        rx, ry = (0.72 - 0.06 * u) * inner, (0.92 - 0.06 * u) * inner
        return [(rx * math.cos(2 * math.pi * i / 16), cy + ry * math.sin(2 * math.pi * i / 16), z) for i in range(16)]
    for z in (5.0, 5.6, 6.2, 6.7, 7.0):
        rings.append(ell(z, 1))
    rings.append(ell(7.0, 1, 0.8))
    rings.append(ell(6.72, 1, 0.8))
    return loft("Stack", rings)


STACK_TOP = Vector((0, 1.6, 7.0))
EYE_R = 0.5
EYE_Z = 5.8
EYES = {}
for nm, sx in (("Eye_L", 1), ("Eye_R", -1)):
    EYES[nm] = Vector((sx * 0.8, wh_front(EYE_Z) + 0.2, EYE_Z))
LID_BACK = math.radians(-35)


def make_lid(c):
    o = lid_cap("Lid", tuple(c), EYE_R + 0.05, keep_above=-0.02, seg=(18, 12))
    R = Matrix.Translation(c) @ Matrix.Rotation(LID_BACK, 4, "X") @ Matrix.Translation(-c)
    o.data.transform(R)
    o.data.update()
    select_only(o)
    m = o.modifiers.new("S", "SOLIDIFY")
    m.thickness = 0.04
    bpy.ops.object.modifier_apply(modifier=m.name)
    return o


def make_props():
    """aft deck: H-bitt, winch, rope coil, tow line; life ring on the deckhouse back; roof horn and searchlight"""
    body, head = [], []
    zd = f(deck(5.3))
    for x in (-0.62, 0.62):
        p = box("Bitt", (x - 0.17, 5.13, zd - 0.15), (x + 0.17, 5.47, zd + 0.95))
        bevel(p, 0.04, 1)
        body.append(p)
    bar = box("BittBar", (-0.95, 5.22, zd + 0.62), (0.95, 5.38, zd + 0.76))
    bevel(bar, 0.03, 1)
    body.append(bar)
    zw = f(deck(3.5))
    body.append(cylinder("Winch", (-0.85, 3.45, zw + 0.45), (0.85, 3.45, zw + 0.45), 0.33, 12))
    for x in (-0.95, 0.95):
        body.append(cylinder("WinchEnd", (x - 0.06, 3.45, zw + 0.45), (x + 0.06, 3.45, zw + 0.45), 0.5, 12))
        body.append(box("WinchFoot", (x - 0.1, 3.15, zw - 0.15), (x + 0.1, 3.75, zw + 0.45)))
    zc = f(deck(6.6))
    body.append(torus("Coil", (0, 6.55, zc + 0.15), (0, 0, 1), 0.55, 0.14, (14, 6)))
    body.append(torus("Coil", (0.05, 6.5, zc + 0.38), (0.05, 0, 1), 0.5, 0.13, (14, 6)))
    body.append(tube("TowLine", [(0.0, 3.45, zw + 0.78), (0.0, 4.4, zd + 0.85), (0.3, 5.3, zd + 0.7), (0.62, 5.3, zd + 0.7)],
                     [0.07, 0.07, 0.07, 0.07], 6))
    body.append(torus("LifeRing", (0, DH["y1"] + 0.08, 4.3), (0, 1, 0), 0.42, 0.11, (14, 6)))
    # roof: brass horn pointing forward, searchlight
    rz = WH["z1"] + 0.16
    head.append(tube("Horn", [(0.95, -0.9, rz + 0.1), (0.95, -1.5, rz + 0.18), (0.95, -2.1, rz + 0.22), (0.95, -2.55, rz + 0.24)],
                     [0.09, 0.1, 0.16, 0.27], 10))
    head.append(cylinder("HornPost", (0.95, -1.0, rz - 0.05), (0.95, -1.0, rz + 0.12), 0.07, 8))
    head.append(cylinder("Light", (-0.95, -1.75, rz + 0.22), (-0.95, -2.15, rz + 0.22), 0.2, 12))
    head.append(cylinder("LightPost", (-0.95, -1.9, rz - 0.05), (-0.95, -1.9, rz + 0.12), 0.08, 8))
    return body, head


def make_portholes():
    rings, glass = [], []
    for sx in (-1, 1):
        for y in (-2.2, -0.9, 0.4):
            c = (sx * (DH["x"] + 0.01), y, 4.35)
            rings.append(torus("Porthole", c, (sx, 0, 0), 0.26, 0.06, (12, 5)))
            glass.append(cylinder("PortGlass", (sx * (DH["x"] - 0.05), y, 4.35), (sx * (DH["x"] + 0.03), y, 4.35), 0.24, 12))
    return rings, glass


def make_panes():
    panes = []
    for sx in (-1, 1):
        for y0, y1 in ((-2.45, -1.65), (-1.35, -0.6)):
            panes.append(box("Pane", (sx * WH["x"] - 0.03, y0, 5.62), (sx * WH["x"] + 0.03, y1, 6.18)))
    for x0, x1 in ((-1.45, -0.2), (0.2, 1.45)):
        panes.append(box("Pane", (x0, WH["y1"] - 0.03, 5.62), (x1, WH["y1"] + 0.03, 6.18)))
    for o in panes:
        o.data.transform(Matrix.Identity(4))
    return panes


TYRE_Y = (-2.4, -0.2, 2.0, 4.2)
TYRE_Z = 3.05
TYRE_R, TYRE_r = 0.48, 0.2


def make_side_tyres():
    out = {}
    for sx, s in ((1, "L"), (-1, "R")):
        for i, y in enumerate(TYRE_Y):
            xt = f(hx(y, TYRE_Z + TYRE_R)) + TYRE_r + 0.03
            c = Vector((sx * xt, y, TYRE_Z))
            ty = torus("Tyre", tuple(c), (sx, 0, 0), TYRE_R, TYRE_r, (12, 6))
            zs = f(sheer(y))
            B = f(beam(y))
            top = c + Vector((0, 0, TYRE_R + TYRE_r - 0.08))
            rope = tube("Rope", [top, top + Vector((-sx * 0.05, 0, 0.35)), (sx * (B + 0.02), y, zs + 0.06), (sx * (B - 0.18), y, zs - 0.12)],
                        [0.05, 0.05, 0.05, 0.05], 6)
            pivot = Vector((sx * (B - 0.02), y, zs))
            out["Tyre_%s%d" % (s, i + 1)] = (ty, rope, pivot, c)
    return out


def make_stern_tyres():
    out = []
    for x in (-1.0, 1.0):
        y = YSTERN
        z = 3.0
        # find where the stern outline reaches |x| at this height
        a, b = 4.0, YSTERN
        for _ in range(40):
            m = (a + b) / 2
            if f(hx(m, z)) > abs(x):
                a = m
            else:
                b = m
        y = (a + b) / 2
        e = 0.02
        d = (f(hx(y + e, z)) - f(hx(y - e, z))) / (2 * e)
        n = Vector((math.copysign(1, x), -d, 0)).normalized()
        c = Vector((x, y, z)) + n * 0.2
        out.append(torus("SternTyre", tuple(c), tuple(n), 0.45, 0.18, (12, 6)))
    return out


def make_barnacles():
    body, jaw = [], []
    for _ in range(60):
        sx = rng.choice([-1, 1])
        y = rng.uniform(-7.4, 7.6)
        z = 1.1 + rng.random() ** 0.7 * 1.75
        if y < YH + 0.2 and z > ZL - 0.25:
            continue
        if any(abs(y - ty) < 0.75 for ty in TYRE_Y) and z > 2.4:
            continue
        x = f(hx(y, z))
        if x < 0.4:
            continue
        nz = (f(hx(y, z - 0.05)) - f(hx(y, z + 0.05))) / 0.1  # outward slope of the side
        ax = Vector((sx, 0, nz * 0.8)).normalized()
        r = rng.uniform(0.12, 0.3)
        body.append(cone("Barnacle", (sx * x, y, z), ax, r, r * 0.6, r * rng.uniform(0.7, 1.2), 8, hole=0.55))
    for _ in range(9):  # a few on the jaw's lower front (shut space)
        sx = rng.choice([-1, 1])
        y = rng.uniform(-7.6, -4.6)
        z = rng.uniform(ZL + 0.1, ZL + 0.55)
        x = f(hx(y, z))
        if x < 0.4:
            continue
        r = rng.uniform(0.1, 0.2)
        jaw.append(cone("Barnacle", (sx * x, y, z), (sx, -0.2, 0.1), r, r * 0.6, r * 0.9, 8, hole=0.55))
    return body, jaw


def make_teeth():
    lo_t, up_t = [], []
    for sx in (-1, 1):  # lower rim: blunt teeth standing on the rim, a little inside
        for y in (-4.45, -5.35, -6.25, -7.05):
            x = sx * (f(hx(y, ZL)) - 0.2)
            lo_t.append(tooth((x, y, ZL - 0.05), (x * 0.97, y, ZL + 0.5), 0.17))
    for x in (-0.38, 0.38):
        y = yfront(x, ZL) + 0.32
        lo_t.append(tooth((x, y, ZL - 0.05), (x, y + 0.03, ZL + 0.45), 0.16))
    for sx in (-1, 1):  # upper rim (shut space): hang inside the lower teeth line
        for y in (-4.9, -5.8, -6.65):
            x = sx * (f(hx(y, ZL)) - 0.5)
            up_t.append(tooth((x, y, ZL + 0.3), (x * 0.97, y, ZL - 0.28), 0.17, sink=0.1))
    y = yfront(0, ZL) + 0.45
    up_t.append(tooth((0, y, ZL + 0.3), (0, y + 0.03, ZL - 0.25), 0.18, sink=0.1))
    return lo_t, up_t


hull, jaw_o = make_hull()
tick("hull")
deckhouse = make_deckhouse()
wheel, roof = make_wheelhouse()
stack = make_stack()
props_b, props_h = make_props()
prings, pglass = make_portholes()
panes = make_panes()
side_tyres = make_side_tyres()
stern_tyres = make_stern_tyres()
barn_b, barn_j = make_barnacles()
teeth_lo, teeth_up = make_teeth()
tng, tng_t, tng_pts = make_tongue()
lip_lo = tube("LipLo", lip_path(ZL - 0.13, 0.04), [0.17] * (len(lip_path(ZL - 0.13, 0.04))), 8)
lip_up = tube("LipUp", lip_path(ZL + 0.13, 0.04), [0.17] * (len(lip_path(ZL + 0.13, 0.04))), 8)
tyres_up = lip_tyres(ZL + 0.42, (-1.55, -0.8, 0.0, 0.8, 1.55))
tyres_lo = lip_tyres(ZL - 0.45, (-1.15, -0.4, 0.4, 1.15), 0.4, 0.16)
eyes = {nm: uv_sphere(nm, tuple(c), EYE_R, (20, 14)) for nm, c in EYES.items()}
lids = {nm.replace("Eye", "Lid"): make_lid(c) for nm, c in EYES.items()}
erings = [torus("EyeRing", (c.x, wh_front(EYE_Z) - 0.02, c.z), (0, -1, -0.1), 0.56, 0.085, (18, 6)) for c in EYES.values()]
tick("parts")

jaw_lo = [jaw_o, lip_up] + tyres_up + teeth_up + barn_j


def open_jaw(objs):
    for o in objs:
        o.data.transform(OPEN_M)
        o.data.update()


open_jaw(jaw_lo)
cheeks = [make_cheek(1), make_cheek(-1)]
tick("open")

tyre_objs = [p for v in side_tyres.values() for p in v[:2]]
ALL = ([hull, deckhouse, wheel, roof, stack, tng, lip_lo] + jaw_lo + props_b + props_h + prings + pglass + panes +
       tyre_objs + stern_tyres + barn_b + teeth_lo + tyres_lo + list(eyes.values()) + list(lids.values()) + erings + cheeks)

if MODE == "preview":
    pv = join([duplicate(o, o.name + "_pv") for o in ALL], "PreviewBody")
    for o in ALL:
        o.hide_render = True
    print("TRIS", tris_of(pv), "DIMS", tuple(round(v, 2) for v in pv.dimensions))
    preview(os.path.join(OUT, "oldtoot_shape_34.png"), (0, 0, 3.5), 30, direction=(-0.6, -0.75, 0.35))
    preview(os.path.join(OUT, "oldtoot_shape_front.png"), (0, -5, 3.6), 16, direction=(-0.25, -0.9, 0.3))
    preview(os.path.join(OUT, "oldtoot_shape_side.png"), (0, 0, 3.5), 30, direction=(-1, -0.05, 0.12))
    bpy.data.objects.remove(pv)
    X = Matrix.Translation(HINGE) @ Matrix.Rotation(math.radians(-32), 4, "X") @ Matrix.Translation(-HINGE)
    cps = []
    for o in ALL:
        c = duplicate(o, o.name + "_pv2")
        c.hide_render = False
        if o in jaw_lo:
            c.data.transform(X)
        cps.append(c)
    pv2 = join(cps, "PreviewOpen")
    preview(os.path.join(OUT, "oldtoot_shape_mouth.png"), (0, -5.8, 3.2), 11, direction=(-0.3, -0.9, 0.45))
    if len(argv) > 3:  # debug: the lower mouth from above with the jaw hidden
        bpy.data.objects.remove(pv2)
        pv3 = join([duplicate(o, o.name + "_pv3") for o in ALL if o not in jaw_lo], "PreviewNoJaw")
        pv3.hide_render = False
        preview(os.path.join(OUT, "oldtoot_dbg_lower.png"), (0, -5.5, 2.6), 10, direction=(-0.2, -0.5, 0.85))
    sys.exit(0)

# ================================================================== high poly + paint
RED = srgb((166, 40, 32))
RED_FADE = srgb((192, 92, 76))
RUST = srgb((138, 66, 30))
RUST_D = srgb((92, 50, 30))
WHITE = srgb((228, 224, 210))
WHITE_D = srgb((178, 170, 150))
BOOT = srgb((34, 32, 32))
ANTI = srgb((94, 40, 34))
ALGAE = srgb((72, 98, 44))
DECK = srgb((98, 102, 92))
MOUTH = srgb((14, 9, 10))
GUM = srgb((58, 18, 26))
TOOTH = srgb((232, 220, 186))
TONGUE = srgb((66, 27, 31))
RUBBER = srgb((30, 30, 32))
ROPE = srgb((168, 138, 92))
BRASS = srgb((200, 156, 64))
BRASS_D = srgb((112, 86, 40))
GLASS = srgb((22, 34, 42))
SOOT = srgb((24, 22, 22))
STK = srgb((34, 32, 32))
ROOF = srgb((116, 42, 36))
BARN = srgb((222, 212, 190))
his = []


def inside_lower(P):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    cav = (y < YH + 0.03) & (y > -7.8) & (z > ZF - 0.06) & (z < ZL + 0.03) & (np.abs(x) < hx(y, z) - 0.27)
    throat = (np.abs(y - YH) < 0.05) & (z > ZL - 0.03) & (z < sheer(y) - 0.04) & (np.abs(x) < hx(y, z) - 0.05)
    rim = (y < YH + 0.03) & (np.abs(z - ZL) < 0.05) & (np.abs(x) < hx(y, z) + 0.01)
    return cav | throat, rim


def inside_jaw(P):  # shut space
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    roof = (y < YH + 0.03) & (y > -7.9) & (np.abs(x) < hx(y, z) - 0.22) & (z < deck(y) - 0.22) & (z > ZL - 0.03)
    back = np.abs(y - YH) < 0.05
    rim = (np.abs(z - ZL) < 0.05) & (np.abs(x) < hx(y, z) + 0.01)
    return roof | back, rim & ~roof


def steel_hi(o, inside_fn):
    h = duplicate(o, o.name + "_Hi")
    remesh(h, 0.05)
    P = verts_np(h)
    N = normals_np(h)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ins, rim = inside_fn(P)
    zs, zd, hxx = sheer(y), deck(y), hx(y, z)
    n1 = noise3(P, 0.7, octaves=3)
    n2 = noise3(P + 7.7, 2.6, octaves=2)
    n3 = noise3(P + 2.1, 6.0)
    outer = (np.abs(x) > hxx - 0.12) & ~ins
    zw = ZW + 0.05 * noise3(P * np.array([1, 1, 0]), 1.2)
    below = z < zw - 0.06
    boot = (z >= zw - 0.06) & (z < zw + 0.24)
    top = outer & (z > zs - 0.26)
    deck_m = (N[:, 2] > 0.6) & (z > zd - 0.08) & (z < zs - 0.1) & (np.abs(x) < hxx - 0.12)
    # paint: faded chipped red, rust streaks running down from the rail and the hawse, a white sheer band
    c = mix(np.tile(RED, (len(P), 1)), RED_FADE, np.clip(0.3 + 0.35 * n1 + 0.35 * smooth(0.2, 1.0, N[:, 2]), 0, 1))
    st = noise3(np.stack([x * 2.6, y * 2.6, z * 0.22], 1), 1.0, octaves=2)
    streak = smooth(0.2, 0.55, st) * smooth(zw, zs - 0.3, z) * outer
    c = mix(c, RUST_D, streak * 0.6)
    chips = smooth(0.42, 0.58, n2) * (~below)
    c = mix(c, RUST, chips * 0.75)
    c = np.where(top[:, None], mix(np.tile(WHITE, (len(P), 1)), WHITE_D, np.clip(0.4 + 0.5 * n1 + streak, 0, 1)), c)
    rub = outer & (np.abs(z - (zs - 0.62)) < 0.07)  # a dark rubbing strake line
    c = np.where(rub[:, None], c * 0.4, c)
    c = np.where(boot[:, None], BOOT * (1 + 0.15 * n3[:, None]), c)
    anti = mix(np.tile(ANTI, (len(P), 1)), ALGAE, np.clip(smooth(0.0, 0.5, n1) + smooth(zw - 0.6, zw - 0.1, z) * 0.5, 0, 1))
    anti = mix(anti, BARN, smooth(0.5, 0.75, n2) * 0.4)
    c = np.where(below[:, None], anti, c)
    dk = mix(np.tile(DECK, (len(P), 1)), RUST, smooth(0.35, 0.6, n2) * 0.6)
    c = np.where(deck_m[:, None], dk, c)
    mouth = np.tile(MOUTH, (len(P), 1)) * (1 + 0.15 * n3[:, None])
    c = np.where(ins[:, None], mouth, c)
    c = np.where(rim[:, None] & ~ins[:, None], GUM * (1 + 0.1 * n3[:, None]), c)
    rough = 0.55 + 0.1 * n1 + 0.3 * chips + 0.2 * streak
    rough = np.where(below, 0.5, rough)
    rough = np.where(deck_m, 0.8, rough)
    rough = np.where(ins, 0.93, rough)
    rough = np.where(rim & ~ins, 0.75, rough)
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.repeat(np.clip(rough, 0, 1)[:, None], 3, 1))
    attr_float(h, "Inside", (ins | rim) * 1.0)
    set_detail(h, "iron", alt="flesh", alt_mask="Inside", alt_p=dict(scale=30.0), pits=60.0)
    his.append(h)
    return h


def white_hi(o, voxel=0.05, rust=1.0, roof=False):
    h = duplicate(o, o.name + "_Hi")
    remesh(h, voxel)
    P = verts_np(h)
    N = normals_np(h)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n1 = noise3(P, 0.9, octaves=3)
    n2 = noise3(P + 4.4, 3.0, octaves=2)
    c = mix(np.tile(WHITE, (len(P), 1)), WHITE_D, np.clip(0.25 + 0.35 * n1, 0, 1))
    st = noise3(np.stack([x * 3.0, y * 3.0, z * 0.25], 1), 1.0, octaves=2)
    streak = smooth(0.25, 0.6, st) * (np.abs(N[:, 2]) < 0.5) * rust
    # rust tears under the portholes and windows
    for py in (-2.2, -0.9, 0.4):
        streak = np.maximum(streak, smooth(0.25, 0.05, np.abs(y - py)) * smooth(4.15, 3.4, z) * (z < 4.15) *
                            (np.abs(np.abs(x) - DH["x"]) < 0.08) * rust)
    c = mix(c, RUST_D, streak * 0.55)
    c = mix(c, c * 0.62, smooth(DH["z0"] + 0.9, DH["z0"], z) * (1 - roof))  # grime low down
    c = mix(c, RUST, smooth(0.5, 0.62, n2) * 0.6 * rust)
    door = (np.abs(np.abs(x) - DH["x"]) < 0.08) & (y > 1.25) & (y < 2.1) & (z < 4.85) & ~roof
    c = np.where(door[:, None], srgb((52, 84, 76)) * (1 + 0.1 * n1[:, None]), c)
    frame = door & ((y < 1.33) | (y > 2.02) | (z > 4.77))
    c = np.where(frame[:, None], c * 0.45, c)
    if roof:
        c = np.where((N[:, 2] > 0.5)[:, None], mix(np.tile(ROOF, (len(P), 1)), RUST, smooth(0.4, 0.6, n2) * 0.5), c)
    rough = 0.6 + 0.1 * n1 + 0.2 * streak
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.repeat(np.clip(rough, 0, 1)[:, None], 3, 1))
    set_detail(h, "iron", pits=70.0)
    his.append(h)
    return h


def stack_hi(o):
    h = duplicate(o, o.name + "_Hi")
    remesh(h, 0.035)
    P = verts_np(h)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n1 = noise3(P, 1.2, octaves=3)
    c = np.tile(STK, (len(P), 1)) * (1 + 0.12 * n1[:, None])
    band = (z > 5.75) & (z < 6.35)
    c = np.where(band[:, None], mix(np.tile(RED, (len(P), 1)), RED_FADE, np.clip(0.4 + 0.4 * n1, 0, 1)), c)
    line = (np.abs(z - 5.79) < 0.035) | (np.abs(z - 6.31) < 0.035)
    c = np.where(line[:, None], WHITE * (1 + 0.1 * n1[:, None]), c)
    st = noise3(np.stack([x * 3.5, y * 3.5, z * 0.3], 1), 1.0, octaves=2)
    c = mix(c, RUST_D, smooth(0.25, 0.6, st) * smooth(6.9, 5.4, z) * 0.6)
    u = (z - 5.05) / 1.95
    r_in = np.hypot(x / (0.72 - 0.06 * u), (y - 1.35 - 0.25 * u) / (0.92 - 0.06 * u))
    inner = (r_in < 0.86) & (z > 6.6)
    c = mix(c, SOOT, smooth(6.6, 6.98, z) * 0.85)
    c = np.where(inner[:, None], SOOT * 0.5, c)
    rough = np.where(z > 6.6, 0.9, 0.55 + 0.1 * n1)
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.repeat(np.clip(rough, 0, 1)[:, None], 3, 1))
    set_detail(h, "iron", pits=80.0)
    his.append(h)
    return h


def flat_hi(o, rgb, rough, var=0.1, scale=6.0, level=1, detail=None):
    h = hi_copy(o, level)
    paint_flat(h, rgb, rough, var, scale)
    if detail:
        set_detail(h, detail[0], **detail[1])
    his.append(h)
    return h


def rubber_hi(o):
    h = hi_copy(o, 1)
    P = verts_np(h)
    n = noise3(P, 9.0)
    c = np.tile(RUBBER, (len(P), 1)) * (1 + 0.25 * n[:, None])
    c = mix(c, srgb((96, 92, 86)), smooth(0.3, 0.7, noise3(P + 1.3, 2.0)) * 0.35)  # salt-dusty patches
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.85))
    set_detail(h, "leather")
    his.append(h)
    return h


def metal_hi(o, brass=True):
    h = hi_copy(o, 1)
    P = verts_np(h)
    n = noise3(P, 2.0, octaves=2)
    if brass:
        c = mix(np.tile(BRASS, (len(P), 1)), BRASS_D, np.clip(0.2 + 0.6 * n, 0, 1))
        r = 0.35 + 0.2 * np.clip(n, 0, 1)
    else:
        c = mix(np.tile(srgb((48, 46, 46)), (len(P), 1)), RUST, np.clip(0.3 + 0.8 * n, 0, 1))
        r = 0.55 + 0.3 * np.clip(n, 0, 1)
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.repeat(r[:, None], 3, 1))
    set_detail(h, "iron")
    his.append(h)
    return h


# The jaw is open in the low poly: paint its high copies shut (shapes and masks are in shut space), then open them.
UNDO = OPEN_M.inverted()
for o in jaw_lo:
    o.data.transform(UNDO)
steel_hi(hull, inside_lower)
steel_hi(jaw_o, inside_jaw)
white_hi(deckhouse)
white_hi(wheel, voxel=0.04, rust=0.6)
white_hi(roof, voxel=0.04, rust=0.4, roof=True)
stack_hi(stack)
for o in [lip_lo, lip_up] + tyres_up + tyres_lo + stern_tyres:
    rubber_hi(o)
for nm, (ty, rope, pv, c) in side_tyres.items():
    rubber_hi(ty)
    flat_hi(rope, (168, 138, 92), 0.8, 0.15, 30.0, 1, ("cloth", dict(weave=300.0)))
for o in props_b:
    if o.name.startswith(("Coil", "TowLine")):
        flat_hi(o, (168, 138, 92), 0.8, 0.15, 30.0, 1, ("cloth", dict(weave=300.0)))
    elif o.name.startswith("LifeRing"):
        h = hi_copy(o, 1)
        P = verts_np(h)
        ang = np.arctan2(P[:, 2] - 4.3, P[:, 0])
        wb = (np.abs(((ang / (math.pi / 2)) % 1.0) - 0.5) < 0.14)
        c = np.where(wb[:, None], WHITE, srgb((232, 98, 40)))
        paint(h, "Col", np.clip(c * (1 + 0.08 * noise3(P, 6.0)[:, None]), 0, 1))
        paint(h, "Rough", np.full((len(P), 3), 0.6))
        his.append(h)
    elif o.name.startswith("Winch"):
        flat_hi(o, (70, 92, 84), 0.6, 0.2, 4.0, 1, ("iron", dict()))
    else:
        metal_hi(o, brass=False)
for o in props_h:
    metal_hi(o, brass=o.name.startswith("Horn") and not o.name.startswith("HornPost"))
for o in prings + erings:
    metal_hi(o, brass=True)
for o in pglass + panes:
    h = hi_copy(o, 1) if o in pglass else duplicate(o, o.name + "_Hi")  # (a subdivided pane turns into an oval blob)
    P = verts_np(h)
    g = mix(np.tile(GLASS, (len(P), 1)), srgb((70, 96, 110)), smooth(5.7, 6.2, P[:, 2]) * 0.6 if o in panes else 0.2)
    paint(h, "Col", np.clip(g, 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.08))
    his.append(h)
for o in barn_b + barn_j:
    h = hi_copy(o, 2)
    P = verts_np(h)
    c = mix(np.tile(BARN, (len(P), 1)), srgb((150, 142, 124)), np.clip(0.4 + noise3(P, 8.0), 0, 1) * 0.6)
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.8))
    set_detail(h, "shell")
    his.append(h)
for o in teeth_lo + teeth_up:
    h = hi_copy(o, 2)
    P = verts_np(h)
    zz = P[:, 2]
    root = (zz < ZL + 0.02) if o in teeth_lo else (zz > ZL + 0.12)
    c = mix(np.tile(TOOTH, (len(P), 1)), srgb((190, 168, 120)), np.clip(0.3 + noise3(P, 4.0), 0, 1) * 0.4)
    c = mix(c, GUM, root * 1.0)
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.32))
    his.append(h)
for o in cheeks:
    flat_hi(o, (30, 11, 17), 0.75, var=0.15, detail=("flesh", dict(scale=30.0)))
h = hi_copy(tng, 2)
P = verts_np(h)
n = noise3(P, 6.0)
ct = mix(np.tile(TONGUE, (len(P), 1)), srgb((46, 16, 22)), smooth(0.15, 0.0, np.abs(P[:, 0])) * 0.6)
paint(h, "Col", np.clip(ct * (1 + 0.08 * n[:, None]), 0, 1))
paint(h, "Rough", np.repeat((0.62 + 0.08 * n)[:, None], 3, 1))
set_detail(h, "flesh", scale=36.0)
his.append(h)
for nm, o in eyes.items():
    h = hi_copy(o, 1)
    eye_paint(h, tuple(EYES[nm]), (0.1 if nm == "Eye_L" else -0.1, -1, -0.08), iris=(196, 140, 52), ring=(110, 70, 24),
              sclera=(238, 232, 214), iris_cos=0.6, pupil_cos=0.83)
    his.append(h)
for nm, o in lids.items():
    h = hi_copy(o, 1)
    P = verts_np(h)
    c = EYES["Eye" + nm[3:]]
    d = (P - np.array(c))
    d /= np.linalg.norm(d, axis=1)[:, None]
    # the lid's rim (where it meets the eye) gets a dark lash line; the rest is the cabin's white steel
    R = np.array(Matrix.Rotation(-LID_BACK, 3, "X"))
    dl = d @ R.T
    rimw = smooth(0.25, 0.05, dl[:, 2])
    col = mix(np.tile(WHITE, (len(P), 1)), WHITE_D, 0.3 + 0.3 * noise3(P, 5.0))
    col = mix(col, srgb((40, 30, 30)), rimw)
    paint(h, "Col", np.clip(col, 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.55))
    his.append(h)
tick("paint")
jaw_names = {o.name + "_Hi" for o in jaw_lo}
for o in jaw_lo:
    o.data.transform(OPEN_M)
jaw_his = [h for h in his if h.name in jaw_names]
print("JAW HI", len(jaw_his), "of", len(jaw_lo))
for h in jaw_his:
    h.data.transform(OPEN_M)

# ================================================================== rig
HEAD_P = (0, -1.6, WH["z0"] + 0.15)
BONES = [("Root", None, (0, 0, 0), (0, 0, 1.0)),
         ("Body", "Root", (0, 0.5, 1.2), (0, 0.5, 3.0)),
         ("Jaw", "Body", tuple(HINGE), (0, -7.8, HZ)),
         ("Head", "Body", HEAD_P, (0, -1.6, WH["z1"])),
         ("Stack", "Body", (0, 1.38, 5.2), tuple(STACK_TOP - Vector((0, 0, 0.05))))]
for nm, c in EYES.items():
    BONES.append((nm, "Head", tuple(c), tuple(c + Vector((0, -0.8, 0)))))
    BONES.append((nm.replace("Eye", "Lid"), "Head", tuple(c + Vector((0, 0.02, 0))), tuple(c + Vector((0, -0.75, 0.05)))))
tp = tng_pts
n_tp = len(tp) - 1
TCENT = [0.15, 0.5, 0.85]
BONES += [("Tongue1", "Body", tuple(tp[int(n_tp * 0.12)]), tuple(tp[int(n_tp * 0.45)])),
          ("Tongue2", "Tongue1", tuple(tp[int(n_tp * 0.45)]), tuple(tp[int(n_tp * 0.75)])),
          ("Tongue3", "Tongue2", tuple(tp[int(n_tp * 0.75)]), tuple(tp[n_tp]))]
for nm, (ty, rope, pivot, c) in side_tyres.items():
    BONES.append((nm, "Body", tuple(pivot), tuple(c)))
arm = armature(NAME, BONES)


def apply_w(o, W_):
    o.vertex_groups.clear()
    for nme, w in W_.items():
        g = o.vertex_groups.get(nme) or o.vertex_groups.new(name=nme)
        for i in np.nonzero(w > 1e-3)[0]:
            g.add([int(i)], float(w[i]), "REPLACE")
    o.parent = arm
    m = o.modifiers.new("Armature", "ARMATURE")
    m.object = arm


def chain_w(t, names, centres):
    cs = np.array(centres)
    out = {}
    for nme in names:
        out.setdefault(nme, np.zeros(len(t)))
    tc = np.clip(t, cs[0], cs[-1])
    i = np.clip(np.searchsorted(cs, tc) - 1, 0, len(cs) - 2)
    fr = (tc - cs[i]) / (cs[i + 1] - cs[i])
    fr = fr * fr * (3 - 2 * fr)
    for k in range(len(cs) - 1):
        sel = i == k
        out[names[k]][sel] += 1 - fr[sel]
        out[names[k + 1]][sel] += fr[sel]
    return out


def zblend(o, bone, z0, z1):
    P = verts_np(o)
    w = smooth(z0, z1, P[:, 2])
    apply_w(o, {"Body": 1 - w, bone: w})


for o in [hull, deckhouse, lip_lo] + props_b + prings + pglass + stern_tyres + barn_b + teeth_lo + tyres_lo:
    skin_rigid(o, arm, "Body")
for o in jaw_lo:
    skin_rigid(o, arm, "Jaw")
zblend(wheel, "Head", WH["z0"] + 0.15, WH["z0"] + 0.7)
for o in [p for p in panes if abs(verts_np(p)[:, 2].mean() - 5.9) < 0.5]:
    zblend(o, "Head", WH["z0"] + 0.15, WH["z0"] + 0.7)
for o in [roof] + props_h + erings:
    skin_rigid(o, arm, "Head")
zblend(stack, "Stack", 5.3, 6.2)
for nm, o in eyes.items():
    skin_rigid(o, arm, nm)
for nm, o in lids.items():
    skin_rigid(o, arm, nm)
apply_w(tng, chain_w(tng_t, ["Body", "Tongue1", "Tongue2", "Tongue3"], [0.0] + TCENT))
for nm, (ty, rope, pv, c) in side_tyres.items():
    skin_rigid(ty, arm, nm)
    skin_rigid(rope, arm, nm)
for o in cheeks:  # bottom on the hull, top on the jaw
    P = verts_np(o)
    zb = ZL - 0.12
    tops = np.array([rot_open((p[0], p[1], ZL + 0.12)).z for p in P])
    fr = np.clip((P[:, 2] - zb) / np.maximum(tops - zb, 0.05), 0, 1)
    fr = fr * fr * (3 - 2 * fr)
    apply_w(o, {"Body": 1 - fr, "Jaw": fr})
lo = join(ALL, NAME)
bad = limit_weights(lo, 4)
print("TRIS", tris_of(lo), "unweighted", bad, "DIMS", tuple(round(v, 2) for v in lo.dimensions))
tick("rig")
smart_uv(lo, margin=0.003)
EC = [Vector(c) for c in EYES.values()]
scale_uv_islands(lo, lambda c: any((c - e).length < EYE_R + 0.12 for e in EC), 2.2)
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.06, ray=0.12)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
bb = [lo.matrix_world @ Vector(c) for c in lo.bound_box]
bmin = Vector((min(p.x for p in bb), min(p.y for p in bb), min(p.z for p in bb)))
bmax = Vector((max(p.x for p in bb), max(p.y for p in bb), max(p.z for p in bb)))
mid = (bmin + bmax) / 2
st_rel = STACK_TOP - mid
write_manifest(os.path.join(REPO, "art", "blender", "OldTootReal.json"), NAME, [lo], BONES,
               dict(version="remake-toot", script="art/blender/scripts/real/oldtoot.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 2) for v in lo.dimensions],
                    jaw_rest_open_deg=REST_OPEN, hinge_fbx=fbxspace(tuple(HINGE)),
                    box_mid_blender=[round(v, 3) for v in mid],
                    sea_line_from_box_mid=round(ZW - mid.z, 3),
                    stack_top_from_box_mid_roblox=[round(-st_rel.x, 3) + 0.0, round(st_rel.z, 3), round(st_rel.y, 3)],
                    home="keel bottom z 0, sea line z 2.3, front -Z; stack top = the weak spot"))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "oldtoot_lo_34.png"), (0, 0, 3.5), 30, direction=(-0.6, -0.75, 0.35))
preview(os.path.join(OUT, "oldtoot_lo_front.png"), (0, -5, 3.6), 16, direction=(-0.25, -0.9, 0.3))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "OldTootReal.blend"), compress=True)
tick("done")
