# Big Lid, the pay-chest mimic on the Lucky Gull wreck (story.md "Big Lid, the fight"). Remake 2026-12-13
# (a/remake-bigLid, the boss: "not as stiff ... mouths and jaws, head animations ... things on their body connected ...
# inside of their mouths visible, mostly black").
#   blender -b --factory-startup --python art/blender/scripts/real/biglid.py -- <out_dir> <repo_root> [preview]
# Deepwell's pay chest: a big plank sea chest with a barrel lid, black iron straps with rivets, brass corner caps and a
# brass lock plate on the front (the server's glowing keyhole sits on it), barnacles and an algae line low down.
# The mimic: the LID IS THE JAW. Inside, a near-black matte mouth (dark gums along the rims, a ridged black floor) with
# blunt ivory teeth on both rims, a long dark plum tongue lying on the floor, two gold eyes on short dark stalks that
# hang from the lid's underside (they rise over the front wall when the lid opens), dark flesh cheeks that join the lid
# to the body on both sides (they stretch when the mouth opens, so it is never see-through), and four short crab legs
# growing out from under the chest. Every piece is sunk into the piece it grows from (no floating parts).
# Built in its home space (BigLidShape, play studs): the bottom middle of the chest box on the deck at the origin,
# front = -Y (Roblox -Z), left = +X, box x +-5.38, y -3.14..6.47, z 0..6.26 (the chest sits on its legs from z 0.9).
# The lid is built OPEN by REST_OPEN degrees (the cheeks have a shape at rest); Big Lid.client sets the Lid bone from
# the server's moves (shut = -REST_OPEN).
# Bones: Root (ground), Body (the chest) > Lid (hinge on the back top edge, pointing forward) > Eye_L / Eye_R,
# Body > Tongue1..3, Body > Leg_FL/FR/BL/BR_Upper > _Lower. Every bone except Root has skin.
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
NAME = "BigLid"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 1024
W = 5.38  # half width
YF, YB = -3.14, 6.47  # front, back
ZB, ZT = 0.9, 6.26  # chest bottom (on its legs), rim top
T = 0.42  # wall
ZF = 3.4  # mouth floor
YC, D = (YF + YB) / 2, (YB - YF) / 2  # lid barrel centre / half depth
LH = 2.5  # lid height
REST_OPEN = 20.0
HINGE = Vector((0, YB, ZT))
OPEN_M = Matrix.Translation(HINGE) @ Matrix.Rotation(math.radians(-REST_OPEN), 4, "X") @ Matrix.Translation(-HINGE)
rng = np.random.default_rng(7)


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
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return mk(name, v, f, False)


def prism(name, prof, x0, x1, smooth_on=False):
    """a closed solid: the (y, z) polygon prof pushed along x from x0 to x1"""
    n = len(prof)
    v = [(x0, y, z) for y, z in prof] + [(x1, y, z) for y, z in prof]
    f = [tuple(range(n))[::-1], tuple(range(n, 2 * n))]
    for k in range(n):
        f.append((k, (k + 1) % n, n + (k + 1) % n, n + k))
    return mk(name, v, f, smooth_on)


def boolean(o, cutter):
    select_only(o)
    m = o.modifiers.new("B", "BOOLEAN")
    m.operation = "DIFFERENCE"
    m.object = cutter
    m.solver = "EXACT"
    bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cutter)


def bevel(o, w, seg=2):
    select_only(o)
    m = o.modifiers.new("Bv", "BEVEL")
    m.width = w
    m.segments = seg
    m.limit_method = "ANGLE"
    bpy.ops.object.modifier_apply(modifier=m.name)


def arc(dy, dz, n, a0=0.0, a1=math.pi):
    return [(YC + dy * math.cos(a), ZT + dz * math.sin(a)) for a in np.linspace(a0, a1, n)]


def cone(name, base, axis, r0, r1, h, sides=8, hole=0.0):
    """a barnacle: a truncated cone sunk a little into the surface, with a dark pit in its top"""
    ax = Vector(axis).normalized()
    q = Vector((0, 0, 1)).rotation_difference(ax)
    c0 = Vector(base) - ax * 0.08
    c1 = Vector(base) + ax * h
    v, f = [], []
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
        f.append((k, k1, sides + k1, sides + k))
    f.append(tuple(range(sides))[::-1])
    if hole > 0:
        for k in range(sides):
            k1 = (k + 1) % sides
            f.append((sides + k, sides + k1, 2 * sides + k1, 2 * sides + k))
        f.append(tuple(range(2 * sides, 3 * sides)))
    else:
        f.append(tuple(range(sides, 2 * sides)))
    return mk(name, v, f)


def loft(name, rings):
    bm = bmesh.new()
    vr = [[bm.verts.new(Vector(p)) for p in r] for r in rings]
    n = len(rings[0])
    for i in range(len(vr) - 1):
        for k in range(n):
            bm.faces.new((vr[i][k], vr[i][(k + 1) % n], vr[i + 1][(k + 1) % n], vr[i + 1][k]))
    for ring in (vr[0], vr[-1]):
        c = bm.verts.new(sum((x.co for x in ring), Vector()) / n)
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


# ================================================================== shapes (lid parts made SHUT, opened below)
def make_body():
    o = box("Body", (-W, YF, ZB), (W, YB, ZT))
    boolean(o, box("cut", (-W + T, YF + T, ZF), (W - T, YB - T, ZT + 1)))
    bevel(o, 0.1, 2)
    return o


def make_lid():
    shell = prism("LidShell", arc(D, LH, 40) + arc(D - T, LH - T, 40)[::-1], -W + T / 2, W - T / 2)
    ends = [prism("LidEnd", arc(D, LH, 40), x0, x1) for x0, x1 in ((W - T, W), (-W, -W + T))]
    for e in ends:
        bevel(e, 0.06, 1)
    return [shell] + ends


STRAP_X = (-3.0, 3.0)


def straps():
    bb, lb = [], []
    for x in STRAP_X:
        x0, x1 = x - 0.36, x + 0.36
        bb.append(box("StrapF", (x0, YF - 0.09, ZB - 0.04), (x1, YF + 0.02, ZT - 0.02)))
        bb.append(box("StrapB", (x0, YB - 0.02, ZB - 0.04), (x1, YB + 0.09, ZT - 0.02)))
        bb.append(box("StrapU", (x0, YF - 0.09, ZB - 0.1), (x1, YB + 0.09, ZB + 0.02)))
        lb.append(prism("StrapL", arc(D + 0.09, LH + 0.09, 40) + arc(D - 0.03, LH - 0.03, 40)[::-1], x0, x1))
    for sx in (-1, 1):  # brass corner caps
        for sy, yy in ((-1, YF), (1, YB)):
            for zz in (ZB, ZT):
                c = Vector((sx * W, yy, zz))
                lo = c - Vector((0.62, 0.62, 0.62))
                hi = c + Vector((0.62, 0.62, 0.62))
                lo.x, hi.x = (sx * W - 0.62, sx * W + 0.07) if sx > 0 else (sx * W - 0.07, sx * W + 0.62)
                lo.y, hi.y = (yy - 0.07, yy + 0.62) if sy < 0 else (yy - 0.62, yy + 0.07)
                lo.z, hi.z = (zz - 0.06, zz + 0.62) if zz == ZB else (zz - 0.62, zz - 0.01)
                bb.append(box("Corner", tuple(lo), tuple(hi)))
    bb.append(box("Lock", (-1.0, YF - 0.15, 2.95), (1.0, YF + 0.02, 5.6)))
    lb.append(box("Hasp", (-0.42, YF - 0.24, ZT - 0.75), (0.42, YF - 0.1, ZT + 0.55)))
    for o in bb + lb:
        bevel(o, 0.03, 1)
    return bb, lb


def rivets():
    bb, lb = [], []
    for x in STRAP_X:
        for z in np.linspace(ZB + 0.45, ZT - 0.45, 5):
            for y in (YF - 0.1, YB + 0.1):
                bb.append(uv_sphere("Rivet", (x, y, z), 0.13, (10, 6)))
        for a in np.linspace(0.15, math.pi - 0.15, 7):
            p = (YC + (D + 0.1) * math.cos(a), ZT + (LH + 0.1) * math.sin(a))
            lb.append(uv_sphere("Rivet", (x, p[0], p[1]), 0.13, (10, 6)))
    for x in (-0.65, 0.65):
        for z in (3.25, 5.3):
            bb.append(uv_sphere("Rivet", (x, YF - 0.16, z), 0.11, (10, 6)))
    return bb, lb


def tooth(base, tip, r, sides=9, sink=0.25):
    b, t = Vector(base), Vector(tip)
    d = t - b
    return tube("Tooth", [b - d * sink, b + d * 0.35, b + d * 0.75, t], [r, r * 0.95, r * 0.75, r * 0.32], sides=sides)


def teeth():
    bt, lt = [], []
    yb = YF + T + 0.1
    for k, x in enumerate((-4.15, -2.95, -1.75, 1.75, 2.95, 4.15)):
        h = 0.95 + 0.15 * ((k * 5) % 3)
        bt.append(tooth((x, yb, ZT - 0.3), (x * 0.98, yb + 0.12, ZT + h - 0.3), 0.34))
    for sx in (-1, 1):
        for y in (-1.6, 0.0, 1.6):
            xx = sx * (W - T - 0.1)
            bt.append(tooth((xx, y, ZT - 0.3), (xx - sx * 0.08, y, ZT + 0.45), 0.24, 7))
    # lid: inner arc at the front is at z ~ ZT + 0.75; the teeth hang from inside the shell
    yl = YF + T + 0.42
    for k, x in enumerate((-4.5, -3.55, -2.4, -0.55, 0.55, 2.4, 3.55, 4.5)):
        big = abs(x) > 4
        h = 1.25 if big else 0.95 + 0.12 * (k % 2)
        lt.append(tooth((x, yl, ZT + 0.95), (x, yl - 0.08, ZT + 0.95 - h - 0.3), 0.36 if big else 0.3, sink=0.05))
    for sx in (-1, 1):
        for y in (-1.0, 0.8):
            xx = sx * (W - T - 0.12)
            lt.append(tooth((xx, y, ZT + 0.5), (xx - sx * 0.08, y, ZT - 0.25), 0.24, 7, sink=0.1))
    return bt, lt


def tongue():
    path = [(0, 4.6, ZF - 0.35), (0, 3.2, ZF + 0.12), (0, 1.4, ZF + 0.28), (0, -0.4, ZF + 0.36), (0, -1.8, ZF + 0.4),
            (0, -2.55, ZF + 0.42)]
    pts = []
    for i in range(len(path) - 1):  # finer samples
        a, b = Vector(path[i]), Vector(path[i + 1])
        for s in range(3):
            pts.append(a.lerp(b, s / 3))
    pts.append(Vector(path[-1]))
    n = len(pts)
    rings, ts = [], []
    ns = 14
    for i, p in enumerate(pts):
        t = i / (n - 1)
        w = 0.95 - 0.25 * t ** 1.5
        w *= 1 - 0.55 * smooth(0.88, 1.0, t)
        th = 0.36 * (1 - 0.35 * t) * (1 - 0.5 * smooth(0.9, 1.0, t))
        r = []
        for a in np.linspace(0, 2 * math.pi, ns, endpoint=False):
            ca, sa = math.cos(a), math.sin(a)
            z = sa * th
            if sa > 0:
                z -= 0.09 * math.exp(-(ca * 4) ** 2)  # the groove down the middle
            r.append((ca * w, p.y, p.z + z))
        rings.append(r)
        ts.append(t)
    o = loft("Tongue", rings)
    tv = np.array(np.repeat(np.array(ts), ns).tolist() + [0.0, 1.0])
    return o, tv, pts


def leg(side, front):
    sx = 1 if side == "L" else -1
    y = -1.75 if front else 5.05
    dy = -0.35 if front else 0.35
    pts = [(sx * 3.9, y, 1.55), (sx * 4.7, y, 1.15), (sx * 5.55, y + dy * 0.6, 1.55), (sx * 5.95, y + dy, 1.75),
           (sx * 6.2, y + dy, 1.05), (sx * 6.3, y + dy * 1.1, 0.4), (sx * 6.25, y + dy * 1.15, 0.03)]
    radii = [0.62, 0.55, 0.5, 0.46, 0.36, 0.24, 0.06]
    # densify for bending
    P, R = [], []
    for i in range(len(pts) - 1):
        a, b = Vector(pts[i]), Vector(pts[i + 1])
        for s in range(2):
            P.append(a.lerp(b, s / 2))
            R.append(radii[i] + (radii[i + 1] - radii[i]) * s / 2)
    P.append(Vector(pts[-1]))
    R.append(radii[-1])
    sides = 10
    o = tube("Leg", P, R, sides=sides)
    L = [0.0]
    for i in range(1, len(P)):
        L.append(L[-1] + (P[i] - P[i - 1]).length)
    t = np.array(L) / L[-1]
    tv = np.array(np.repeat(t, sides).tolist() + [1.0])
    knee = L[6] / L[-1]  # pts[3] = the knee
    return o, tv, (Vector(pts[1]), Vector(pts[3]), Vector(pts[-1])), knee


body = make_body()
lid_parts = make_lid()
sbb, slb = straps()
rbb, rlb = rivets()
tbb, tlb = teeth()
tng, tng_t, tng_pts = tongue()
legs = {}
for nm, s, f in (("FL", "L", True), ("FR", "R", True), ("BL", "L", False), ("BR", "R", False)):
    legs[nm] = leg(s, f)
barn = []
for _ in range(34):
    face = rng.choice(["L", "R", "F", "B"], p=[0.3, 0.3, 0.2, 0.2])
    z = ZB + 0.25 + rng.random() ** 1.8 * 2.2
    if face in ("L", "R"):
        sx = 1 if face == "L" else -1
        y = rng.uniform(YF + 0.8, YB - 0.8)
        base, ax = (sx * W, y, z), (sx, 0, 0.15)
    else:
        sy = -1 if face == "F" else 1
        x = rng.uniform(-W + 0.8, W - 0.8)
        if min(abs(x - s) for s in STRAP_X) < 0.6 or (face == "F" and abs(x) < 1.2):
            continue
        base, ax = (x, YF if sy < 0 else YB, z), (0, sy, 0.15)
    r = rng.uniform(0.16, 0.34)
    barn.append(cone("Barnacle", base, ax, r, r * 0.6, r * rng.uniform(0.7, 1.2), 8, hole=0.55))
# the eye stalks hang from the lid's underside (built shut, opened with the lid)
EYE_R = 0.62
EYES_SHUT = {"Eye_L": Vector((1.4, YF + T + 0.9, ZT - 0.3)), "Eye_R": Vector((-1.4, YF + T + 0.9, ZT - 0.3))}
stalks = []
for nm, c in EYES_SHUT.items():
    top = Vector((c.x * 1.1, c.y + 0.5, ZT + 1.45))  # sunk into the lid shell (inner surface ~ZT + 1.3 here)
    stalks.append(tube("Stalk", [top, top.lerp(c, 0.4) + Vector((0, 0.15, 0)), top.lerp(c, 0.8), c + Vector((0, 0.1, 0.15))],
                       [0.4, 0.3, 0.28, 0.4], 10))
tick("parts")

lid_lo = lid_parts + slb + rlb + tlb + stalks


def open_lid(objs):
    for o in objs:
        o.data.transform(OPEN_M)
        o.data.update()


open_lid(lid_lo)
EYES = {nm: rot_open(c) for nm, c in EYES_SHUT.items()}
eyes = {nm: uv_sphere(nm, tuple(c), EYE_R, (20, 14)) for nm, c in EYES.items()}


def cheek(sx):
    """dark flesh joining the body's inner side wall to the lid's end board: stretches when the mouth opens"""
    xs = sx * (W - T - 0.05)
    cols = np.linspace(YB - 0.5, YF + T + 0.15, 12)
    rows = 6
    v, f = [], []
    for y in cols:
        b = Vector((xs, y, ZT - 0.25))
        tp = rot_open((xs, y, ZT + 0.25))
        for k in range(rows):
            fr = k / (rows - 1)
            p = b.lerp(tp, fr)
            p.x -= sx * 0.35 * math.sin(math.pi * fr) * min(1.0, (YB - y) / 2.0)
            v.append(p)
    for i in range(len(cols) - 1):
        for k in range(rows - 1):
            a = i * rows + k
            f.append((a, a + 1, a + rows + 1, a + rows))
    o = mk("Cheek", v, f)
    select_only(o)
    m = o.modifiers.new("S", "SOLIDIFY")
    m.thickness = 0.08
    m.offset = 0
    bpy.ops.object.modifier_apply(modifier=m.name)
    return o


cheeks = [cheek(1), cheek(-1)]
tick("open")

if MODE == "preview":
    allp = [body] + lid_lo + sbb + rbb + tbb + [tng] + [l[0] for l in legs.values()] + barn + list(eyes.values()) + cheeks
    pv = join([duplicate(o, o.name + "_pv") for o in allp], "PreviewBody")
    print("TRIS", tris_of(pv))
    preview(os.path.join(OUT, "biglid_shape_34.png"), (0, 1.5, 4.5), 26, direction=(-0.6, -0.8, 0.35))
    preview(os.path.join(OUT, "biglid_shape_mouth.png"), (0, 0, 6.5), 13, direction=(-0.15, -0.8, 0.55))
    sys.exit(0)

# ================================================================== high poly + paint
WOOD = srgb((150, 98, 60))
WOOD_SUN = srgb((196, 160, 118))
WOOD_WET = srgb((78, 54, 38))
ALGAE = srgb((92, 128, 56))
IRON = srgb((52, 48, 50))
RUST = srgb((176, 88, 38))
BRASS = srgb((214, 168, 70))
BRASS_D = srgb((120, 96, 44))
MOUTH = srgb((15, 10, 13))  # near-black, a touch warm-purple
GUM = srgb((58, 18, 26))
TOOTH = srgb((232, 220, 186))
TONGUE = srgb((74, 28, 44))
FLESH = srgb((34, 13, 19))
CHITIN = srgb((86, 56, 72))
JOINT = srgb((214, 132, 86))
BARN = srgb((222, 212, 190))
his = []


def inside_body(P):
    return (np.abs(P[:, 0]) < W - T + 0.04) & (P[:, 1] > YF + T - 0.04) & (P[:, 1] < YB - T + 0.04) & (P[:, 2] > ZF - 0.04)


def inside_lid_shut(P):
    e = np.hypot((P[:, 1] - YC) / (D - T), (P[:, 2] - ZT) / (LH - T))
    return (e < 1.02) & (np.abs(P[:, 0]) < W - T + 0.04) & (P[:, 2] > ZT - 0.05)


def wood_hi(o, lid=False):
    h = duplicate(o, o.name + "_Hi")
    remesh(h, 0.05)
    P = verts_np(h)
    N = normals_np(h)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    if lid:
        ang = np.arctan2((z - ZT) / LH, (y - YC) / D)
        gap = np.abs(((ang / 0.3) % 1.0) - 0.5) * 2
        ins = inside_lid_shut(P)
    else:
        gap = np.abs(((z / 1.08) % 1.0) - 0.5) * 2
        ins = inside_body(P)
    groove = smooth(0.9, 0.97, gap) * (~ins)
    grain = noise3(np.stack([x * 0.15, y * 1.4, z * 1.4], 1) if not lid else np.stack([x * 0.15, y * 1.2, z * 1.2], 1), 1.6, octaves=3)
    dents = np.clip(noise3(P + 3.3, 1.4, octaves=2) - 0.25, 0, 1)
    rug = np.sin(y * 7.0 + 1.5 * noise3(P, 0.8)) * ins * (z < ZF + 0.1) if not lid else np.zeros(len(P))  # ridged floor
    displace(h, -0.05 * groove + 0.015 * grain * (~ins) - 0.04 * dents * (~ins) + 0.03 * rug)
    n2 = noise3(P + 5.1, 0.6, octaves=2)
    c = mix(np.tile(WOOD, (len(P), 1)), WOOD_SUN, np.clip(smooth(0.2, 1.0, N[:, 2]) * 0.7 + 0.3 * n2, 0, 1))
    c = c * (1 + 0.16 * grain[:, None])
    c = mix(c, c * 0.45, groove)
    wl = ZB + 1.6 + 0.3 * noise3(P, 1.0)
    wet = smooth(wl, wl - 0.8, z) if not lid else np.zeros(len(P))
    c = mix(c, WOOD_WET, wet * 0.85)
    c = mix(c, ALGAE, smooth(ZB + 0.6, ZB + 0.1, z + 0.2 * n2) * (0 if lid else 1))
    deep = smooth(0.0, 1.2, ZT - z) if not lid else np.zeros(len(P))
    mouth = mix(np.tile(GUM, (len(P), 1)), MOUTH, np.clip(deep * 1.6, 0, 1) if not lid else
                smooth(ZT + 0.05, ZT + 0.5, z))
    c = mix(c, mouth, ins * 1.0)
    rough = 0.82 + 0.05 * n2 - 0.35 * wet
    rough = np.where(ins, 0.9, rough)  # the mouth: matte
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.repeat(np.clip(rough, 0, 1)[:, None], 3, 1))
    attr_float(h, "Wet", np.clip(wet + 0.3 * smooth(ZB + 2.5, ZB, z) * (0 if lid else 1), 0, 1))
    attr_float(h, "Inside", ins * 1.0)
    set_detail(h, "wood", alt="flesh", alt_mask="Inside", along=0, alt_p=dict(scale=30.0))
    his.append(h)
    return h


def metal_hi(o, brass=False):
    h = hi_copy(o, 2)
    P = verts_np(h)
    n = noise3(P, 1.6, octaves=3)
    if brass:
        c = mix(np.tile(BRASS, (len(P), 1)), BRASS_D, np.clip(0.2 + 0.6 * n, 0, 1))
        r = 0.35 + 0.2 * np.clip(n, 0, 1)
    else:
        streak = np.clip(noise3(np.stack([P[:, 0] * 3, P[:, 1] * 3, P[:, 2] * 0.4], 1), 1.0, octaves=2), 0, 1)
        k = np.clip(0.3 + 0.7 * n + 0.6 * streak, 0, 1)
        c = mix(np.tile(IRON, (len(P), 1)), RUST, k)
        r = 0.5 + 0.35 * k
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.repeat(r[:, None], 3, 1))
    set_detail(h, "iron")
    his.append(h)
    return h


def flat_hi(o, rgb, rough, var=0.1, scale=6.0, level=2, detail=None):
    h = hi_copy(o, level)
    paint_flat(h, rgb, rough, var, scale)
    if detail:
        set_detail(h, detail[0], **detail[1])
    his.append(h)
    return h


# The lid is open in the low poly: paint its high copies shut (the shapes and masks are in shut space), then open them.
UNDO = OPEN_M.inverted()
for o in lid_lo:
    o.data.transform(UNDO)
wood_hi(body)
for o in lid_parts:
    wood_hi(o, lid=True)
for o in sbb:
    metal_hi(o, brass=o.name.startswith(("Corner", "Lock")))
for o in slb:
    metal_hi(o, brass=o.name.startswith("Hasp"))
for o in rbb + rlb:
    metal_hi(o, brass=True)
for o in tbb + tlb:
    h = hi_copy(o, 2)
    P = verts_np(h)
    zr = (P[:, 2] - P[:, 2].min()) / max(1e-3, P[:, 2].max() - P[:, 2].min())
    root = zr < 0.25 if o in tbb else zr > 0.75
    c = mix(np.tile(TOOTH, (len(P), 1)), srgb((190, 168, 120)), np.clip(0.3 + noise3(P, 4.0), 0, 1) * 0.4)
    c = mix(c, GUM, root * 1.0)
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.32))
    his.append(h)
for o in stalks:
    flat_hi(o, (36, 14, 20), 0.6, detail=("flesh", dict(scale=40.0)))
tick("paint wood/metal")
lid_names = {o.name + "_Hi" for o in lid_lo}  # the high copies of the lid pieces: open them with the lid
for o in lid_lo:
    o.data.transform(OPEN_M)
lid_his = [h for h in his if h.name in lid_names]
print("LID HI", len(lid_his), "of", len(lid_lo))
for h in lid_his:
    h.data.transform(OPEN_M)
# tongue
h = hi_copy(tng, 2)
P = verts_np(h)
n = noise3(P, 6.0)
ct = mix(np.tile(TONGUE, (len(P), 1)), srgb((48, 16, 28)), smooth(0.18, 0.0, np.abs(P[:, 0])) * 0.6)
ct = mix(ct, srgb((104, 44, 62)), smooth(-1.6, -2.6, P[:, 1]) * 0.45)  # a bit lighter at the tip
paint(h, "Col", np.clip(ct * (1 + 0.08 * n[:, None]), 0, 1))
paint(h, "Rough", np.repeat((0.3 + 0.08 * n)[:, None], 3, 1))
set_detail(h, "flesh", scale=36.0)
his.append(h)
# eyes: gold iris, black pupil, looking forward and a little down
for nm, o in eyes.items():
    h = hi_copy(o, 1)
    eye_paint(h, tuple(EYES[nm]), (0.12 if nm == "Eye_L" else -0.12, -1, -0.12), iris=(250, 190, 40), ring=(150, 92, 20),
              sclera=(236, 226, 198), iris_cos=0.55, pupil_cos=0.83)
    his.append(h)
for o in cheeks:
    flat_hi(o, (30, 11, 17), 0.7, var=0.15, detail=("flesh", dict(scale=30.0)))
for o in barn:
    h = hi_copy(o, 1)
    P = verts_np(h)
    c = np.tile(BARN, (len(P), 1)) * (1 + 0.08 * noise3(P, 8.0)[:, None])
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.8))
    set_detail(h, "shell")
    his.append(h)
for nm, (o, tv, _, knee) in legs.items():
    h = hi_copy(o, 2)
    P = verts_np(h)
    N = normals_np(h)
    sx = 1 if "L" in nm else -1
    c = mix(np.tile(CHITIN, (len(P), 1)), JOINT, smooth(0.1, -0.6, N[:, 2]) * 0.55)  # paler underside
    kn = legs[nm][2][1]
    c = mix(c, JOINT, smooth(0.45, 0.15, np.linalg.norm(P - np.array(kn), axis=1)) * 0.7)  # the knee joint
    c = mix(c, srgb((40, 28, 34)), smooth(0.6, 0.15, P[:, 2]) * 0.8)  # dark claw tip
    c = mix(c, BARN, smooth(0.55, 0.7, noise3(P, 3.0)) * 0.6)
    paint(h, "Col", np.clip(c * (1 + 0.06 * noise3(P, 5.0)[:, None]), 0, 1))
    paint(h, "Rough", np.full((len(P), 3), 0.45))
    set_detail(h, "shell")
    his.append(h)
tick("paint")

# ================================================================== rig
EB = {nm: c for nm, c in EYES.items()}
BONES = [("Root", None, (0, 0, 0), (0, 0, 1.0)),
         ("Body", "Root", (0, YC, ZB), (0, YC, ZT - 1.0)),
         ("Lid", "Body", tuple(HINGE), (0, YF, ZT))]
for nm, c in EB.items():
    BONES.append((nm, "Lid", tuple(c), tuple(c + Vector((0, -0.9, 0)))))
tp = tng_pts
n_tp = len(tp) - 1
TCENT = [0.15, 0.5, 0.85]
BONES += [("Tongue1", "Body", tuple(tp[int(n_tp * 0.12)]), tuple(tp[int(n_tp * 0.45)])),
          ("Tongue2", "Tongue1", tuple(tp[int(n_tp * 0.45)]), tuple(tp[int(n_tp * 0.75)])),
          ("Tongue3", "Tongue2", tuple(tp[int(n_tp * 0.75)]), tuple(tp[n_tp]))]
for nm, (o, tv, (hip, kn, ft), knee) in legs.items():
    BONES.append(("Leg_%s_Upper" % nm, "Body", tuple(hip), tuple(kn)))
    BONES.append(("Leg_%s_Lower" % nm, "Leg_%s_Upper" % nm, tuple(kn), tuple(ft)))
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
    f = (tc - cs[i]) / (cs[i + 1] - cs[i])
    f = f * f * (3 - 2 * f)
    for k in range(len(cs) - 1):
        sel = i == k
        out[names[k]][sel] += 1 - f[sel]
        out[names[k + 1]][sel] += f[sel]
    return out


for o in [body] + sbb + rbb + tbb + barn:
    skin_rigid(o, arm, "Body")
for o in lid_lo:
    skin_rigid(o, arm, "Lid")
for nm, o in eyes.items():
    skin_rigid(o, arm, nm)
apply_w(tng, chain_w(tng_t, ["Body", "Tongue1", "Tongue2", "Tongue3"], [0.0] + TCENT))
for nm, (o, tv, _, knee) in legs.items():
    u, l = "Leg_%s_Upper" % nm, "Leg_%s_Lower" % nm
    apply_w(o, chain_w(tv, ["Body", u, u, l, l], [0.0, 0.1, knee - 0.06, knee + 0.06, 1.0]))
for o in cheeks:  # bottom on the body, top on the lid
    P = verts_np(o)
    zb = ZT - 0.25
    tops = np.array([rot_open((p[0], p[1], ZT + 0.25)).z for p in P])
    fr = np.clip((P[:, 2] - zb) / np.maximum(tops - zb, 0.05), 0, 1)
    fr = fr * fr * (3 - 2 * fr)
    apply_w(o, {"Body": 1 - fr, "Lid": fr})
parts = [body] + lid_lo + sbb + rbb + tbb + barn + list(eyes.values()) + [tng] + [l[0] for l in legs.values()] + cheeks
lo = join(parts, NAME)
bad = limit_weights(lo, 4)
print("TRIS", tris_of(lo), "unweighted", bad)
tick("rig")
smart_uv(lo, margin=0.003)
EC = [Vector(c) for c in EYES.values()]
scale_uv_islands(lo, lambda c: any((c - e).length < EYE_R + 0.05 for e in EC) or
                 (abs(c.x) < 1.0 and ZF - 0.5 < c.z < ZF + 0.9 and -2.7 < c.y < 4.8) or
                 (c.y < YF - 0.08 and abs(c.x) < 1.05 and 2.9 < c.z < 5.65), 1.7)
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.06, ray=0.12)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "BigLidReal.json"), NAME, [lo], BONES,
               dict(version="remake-bigLid", script="art/blender/scripts/real/biglid.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 2) for v in lo.dimensions],
                    lid_rest_open_deg=REST_OPEN, hinge_fbx=fbxspace(tuple(HINGE)),
                    home="origin = bottom middle of the chest box (BigLidShape home), front -Z"))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "biglid_lo_34.png"), (0, 1.5, 4.5), 26, direction=(-0.6, -0.8, 0.35))
preview(os.path.join(OUT, "biglid_lo_mouth.png"), (0, 0, 6.5), 13, direction=(-0.15, -0.8, 0.55))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "BigLidReal.blend"), compress=True)
tick("done")
