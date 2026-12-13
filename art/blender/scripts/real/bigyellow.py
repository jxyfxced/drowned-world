# Big Yellow, the school-bus hermit crab (story.md "Big Yellow"; a/big-yellow 2026-12-13). The boss: "yes but blender
# realistic a bit shiny texture not smooth": a real faded school bus with a wet clear-coat sheen (paint roughness ~0.3)
# that still shows dents, rust streaks, chipped paint, barnacles and an algae line; a real hermit crab inside it.
#   blender -b --factory-startup --python art/blender/scripts/real/bigyellow.py -- <out_dir> <repo_root> [preview]
# Built at play size (studs), ground (leg tips) at z 0, front = -Y (Roblox -Z), left = +X (Roblox -X).
# The bus: a Type C school bus, hood in front (y -15.2..-9.6), passenger box (y -9.6..13.0, x +-4.2, z 2.7..10.4),
# black rub rails, "SUNNY BAY SCHOOLS" and a big "7" on both sides, "SCHOOL BUS" headers, a fold-out STOP arm on the
# driver side, a two-leaf front door (right side), the rear emergency door with the crab's soft belly behind it.
# The crab: six jointed orange legs out from under the bus (from the wheel wells), its underbody filling the space
# under the floor, two eye stalks poking out of the empty headlight holes, a pair of antennae and two hinged mouth
# plates under the front bumper over a near-black matte mouth, and one big orange claw out of the front door.
# Bones: Root, Body > Door (front door, hinge on its front edge), BackDoor (hinge on the left edge), StopArm,
# Belly, EyeStalk_L/R, Antenna_L/R, Mouth (mandibles), Mouth_L/R (plates), Claw_R_Upper > Claw_R_Hand > Claw_R_Pincer,
# Leg_L1..L3/R1..R3_Upper > _Lower. Every bone except Root has skin; every piece is sunk into what it grows from.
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
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "BigYellow"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 1024
V = Vector
rng = np.random.default_rng(7)  # Bus 7

W = 4.2  # half width of the passenger box
YF, YB = -9.6, 13.0  # front wall, back wall
ZB, ZS, ZT = 2.7, 9.3, 10.4  # floor line, top of the side walls, roof crown
HOOD_Y = -15.2
items = []  # (low object, spec, high object); spec = ("rigid", bone) | ("chain", pts, names, centres)


def add(lo, spec, hi):
    items.append((lo, spec, hi))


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


def prism_y(name, prof, y0, y1):
    """the (x, z) polygon prof pushed along y"""
    n = len(prof)
    v = [(x, y0, z) for x, z in prof] + [(x, y1, z) for x, z in prof]
    f = [tuple(range(n))[::-1], tuple(range(n, 2 * n))]
    for k in range(n):
        f.append((k, (k + 1) % n, n + (k + 1) % n, n + k))
    return mk(name, v, f, False)


def prism_x(name, prof, x0, x1):
    n = len(prof)
    v = [(x0, y, z) for y, z in prof] + [(x1, y, z) for y, z in prof]
    f = [tuple(range(n))[::-1], tuple(range(n, 2 * n))]
    for k in range(n):
        f.append((k, (k + 1) % n, n + (k + 1) % n, n + k))
    return mk(name, v, f, False)


def cyl(name, c, axis, r, h, sides=20):
    ax = V(axis).normalized()
    q = V((0, 0, 1)).rotation_difference(ax)
    v = []
    for s in (-0.5, 0.5):
        for k in range(sides):
            a = 2 * math.pi * k / sides
            v.append(V(c) + ax * h * s + q @ V((math.cos(a) * r, math.sin(a) * r, 0)))
    f = [tuple(range(sides))[::-1], tuple(range(sides, 2 * sides))]
    for k in range(sides):
        f.append((k, (k + 1) % sides, sides + (k + 1) % sides, sides + k))
    return mk(name, v, f, False)


def boolean(o, cutter, op="DIFFERENCE"):
    select_only(o)
    m = o.modifiers.new("B", "BOOLEAN")
    m.operation = op
    m.object = cutter
    m.solver = "EXACT"
    bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cutter)


def bevel(o, w, seg=2, angle=40):
    select_only(o)
    m = o.modifiers.new("Bv", "BEVEL")
    m.width = w
    m.segments = seg
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(angle)
    bpy.ops.object.modifier_apply(modifier=m.name)


def smooth_shade(o):
    select_only(o)
    try:
        bpy.ops.object.shade_auto_smooth(angle=math.radians(35))
    except Exception:
        bpy.ops.object.shade_smooth()


def barnacle(base, axis, r):
    ax = V(axis).normalized()
    b = V(base) - ax * 0.03
    return tube("Barnacle", [b, b + ax * r * 0.7, b + ax * r * 1.05], [r, r * 0.78, r * 0.42], sides=7)


def poly_t(P, pts):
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


def text_mesh(name, body, size, center, xdir, ydir, extrude=0.012):
    """flat lettering (a bake-only high piece): text in the plane of xdir / ydir, facing xdir x ydir"""
    cu = bpy.data.curves.new(name, "FONT")
    cu.body = body
    cu.size = size
    cu.extrude = extrude
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    ob = bpy.data.objects.new(name + "_c", cu)
    bpy.context.scene.collection.objects.link(ob)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob)
    X, Y = V(xdir).normalized(), V(ydir).normalized()
    Z = X.cross(Y)
    M = Matrix(((X.x, Y.x, Z.x, center[0]), (X.y, Y.y, Z.y, center[1]), (X.z, Y.z, Z.z, center[2]), (0, 0, 0, 1)))
    me.transform(M)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


# ================================================================== the bus
SIDE_WIN = []  # (y0, y1) of the side windows (z 6.3..8.9)
y = -6.9
while y + 1.55 <= 12.2:
    SIDE_WIN.append((y, y + 1.55))
    y += 1.85
WZ0, WZ1 = 6.3, 8.9
DOOR = dict(y0=-9.35, y1=-7.25, z0=3.0, z1=8.95)
BACK = dict(x0=-1.5, x1=1.5, z0=3.0, z1=9.0, depth=2.2)
ARCHES = [(-12.3, 2.9, 1.75), (6.5, 2.7, 1.75)]  # (y, z, r) wheel wells, now leg holes
RAILS = (3.55, 4.75, 6.05)  # black rub rails on the sides


def roof_prof():
    prof = [(-W, ZB), (W, ZB)]
    for a in np.linspace(0, math.pi, 22):
        prof.append((W * math.cos(a), ZS + (ZT - ZS) * math.sin(a)))
    return prof


def make_body():
    o = prism_y("Body", roof_prof(), YF, YB)
    bevel(o, 0.14, 2, 50)
    cut = []
    for y0, y1 in SIDE_WIN:
        cut.append(box("cw", (W - 0.18, y0, WZ0), (W + 0.6, y1, WZ1)))
        cut.append(box("cw", (-W - 0.6, y0, WZ0), (-W + 0.18, y1, WZ1)))
    cut.append(box("cw", (W - 0.18, -9.3, WZ0), (W + 0.6, -7.6, WZ1)))  # driver window
    for x0, x1 in ((-3.8, -0.12), (0.12, 3.8)):  # windshield
        cut.append(box("cw", (x0, YF - 0.6, 6.6), (x1, YF + 0.18, 9.3)))
    for x0, x1 in ((-3.8, -1.8), (1.8, 3.8)):  # rear windows
        cut.append(box("cw", (x0, YB - 0.18, 6.4), (x1, YB + 0.6, 8.8)))
    cut.append(box("cd", (-W - 0.6, DOOR["y0"], DOOR["z0"]), (-W + 1.8, DOOR["y1"], DOOR["z1"])))  # door pocket
    cut.append(box("cb", (BACK["x0"], YB - BACK["depth"], BACK["z0"]), (BACK["x1"], YB + 0.6, BACK["z1"])))  # back pocket
    for yy, zz, r in ARCHES[1:]:
        cut.append(cyl("ca", (0, yy, zz), (1, 0, 0), r, 2 * W + 2, 24))
    c = join(cut, "Cutter")
    boolean(o, c)
    smooth_shade(o)
    return o


def make_hood():
    prof = [(HOOD_Y, 2.95), (YF + 0.2, 2.95), (YF + 0.2, 6.45), (HOOD_Y + 0.9, 6.0), (HOOD_Y, 5.45)]
    o = prism_x("Hood", prof, -3.55, 3.55)
    bevel(o, 0.35, 3, 30)
    cut = [box("cg", (-1.5, HOOD_Y - 0.4, 3.35), (1.5, HOOD_Y + 0.22, 5.15))]  # grille
    for sx in (-1, 1):
        cut.append(cyl("ch", (sx * 2.6, HOOD_Y, 4.5), (0, 1, 0), 0.6, 1.2, 20))  # empty headlight holes
    yy, zz, r = ARCHES[0]
    cut.append(cyl("ca", (0, yy, zz), (1, 0, 0), r, 9, 24))
    boolean(o, join(cut, "HoodCut"))
    smooth_shade(o)
    return o


body = make_body()
hood = make_hood()
bumper = box("Bumper", (-4.0, HOOD_Y - 0.55, 2.35), (4.0, HOOD_Y + 0.25, 3.15))
bevel(bumper, 0.08, 2)
rbumper = box("RearBumper", (-4.25, YB - 0.2, 2.3), (4.25, YB + 0.45, 3.0))
bevel(rbumper, 0.08, 2)
lamps = []
for sy, yy in ((-1, YF - 0.12), (1, YB + 0.12)):
    for sx in (-1, 1):
        for k, xx in enumerate((3.25, 2.55)):
            lamps.append(box("Lamp%s" % ("R" if k == 0 else "A"), (sx * xx - 0.28, yy - 0.12, 9.42), (sx * xx + 0.28, yy + 0.12, 9.86)))
for o in lamps:
    bevel(o, 0.04, 1)
# front door: two glass leaves in one frame (one Door bone, hinge on the front edge)
door = box("Door", (-W - 0.08, DOOR["y0"] + 0.04, DOOR["z0"] + 0.05), (-W + 0.06, DOOR["y1"] - 0.04, DOOR["z1"] - 0.05))
bevel(door, 0.03, 1)
backdoor = box("BackDoor", (BACK["x0"] + 0.04, YB - 0.02, BACK["z0"] + 0.04), (BACK["x1"] - 0.04, YB + 0.13, BACK["z1"] - 0.04))
bevel(backdoor, 0.03, 1)
# STOP arm: a red octagon folded flat on the driver side, hinge on its front edge
STOP_C = V((W + 0.11, -6.0, 7.25))
STOP_HINGE = V((W + 0.11, -7.05, 7.25))
octp = [(STOP_C.y + 0.85 * math.cos(math.pi / 8 + k * math.pi / 4), STOP_C.z + 0.85 * math.sin(math.pi / 8 + k * math.pi / 4)) for k in range(8)]
stop = prism_x("Stop", octp, W + 0.07, W + 0.15)
bracket = box("StopBracket", (W + 0.02, -7.1, 7.15), (W + 0.12, STOP_C.y - 0.6, 7.35))
tick("bus")

# ================================================================== the crab
ORANGE = srgb((224, 108, 46))
RED = srgb((178, 56, 32))
CREAM = srgb((240, 212, 172))
TIP = srgb((42, 24, 20))
under = uv_sphere("Under", (0, -1.2, 1.95), 1.0, (28, 14), scale=(3.0, 13.4, 1.05))
belly = uv_sphere("Belly", (0, YB - 1.05, 5.9), 1.0, (20, 14), scale=(1.38, 0.95, 2.75))
BELLY_C = V((0, YB - 1.05, 5.9))
cface = uv_sphere("Face", (0, HOOD_Y + 0.1, 1.8), 1.0, (20, 12), scale=(1.7, 1.0, 0.9))  # the crab's head under the bumper
maw = uv_sphere("Maw", (0, HOOD_Y - 0.62, 1.78), 1.0, (16, 10), scale=(0.95, 0.42, 0.6))
MOUTHC = V((0, HOOD_Y - 0.62, 1.78))
plates = {}
for side, sx in (("L", 1), ("R", -1)):
    plates["Mouth_" + side] = box("MouthPlate", (min(0.02 * sx, 0.98 * sx), HOOD_Y - 1.02, 1.3), (max(0.02 * sx, 0.98 * sx), HOOD_Y - 0.86, 2.32))
for o in plates.values():
    bevel(o, 0.05, 2)
mand = [tube("Mandible", [(sx * 0.35, HOOD_Y - 0.3, 2.0), (sx * 0.2, HOOD_Y - 0.65, 1.78), (sx * 0.05, HOOD_Y - 0.78, 1.6)],
             [0.18, 0.14, 0.05], 8) for sx in (-1, 1)]
stalks, eyes, EYEC, STALK = [], {}, {}, {}
for side, sx in (("L", 1), ("R", -1)):
    pts = [V((sx * 2.6, HOOD_Y + 0.35, 4.5)), V((sx * 2.65, HOOD_Y - 0.6, 4.75)), V((sx * 2.78, HOOD_Y - 1.35, 5.3)),
           V((sx * 2.9, HOOD_Y - 1.75, 6.0))]
    stalks.append((side, tube("Stalk", pts, [0.4, 0.34, 0.3, 0.3], 12)))
    c = V((sx * 2.92, HOOD_Y - 1.82, 6.3))
    eyes[side] = uv_sphere("Eye_" + side, tuple(c), 1.0, (20, 14), scale=(0.4, 0.4, 0.52))
    EYEC[side] = c
    STALK[side] = pts
ants = {}
for side, sx in (("L", 1), ("R", -1)):
    pts = [V((sx * 0.5, HOOD_Y - 0.5, 2.1)), V((sx * 0.8, HOOD_Y - 1.3, 2.7)), V((sx * 1.2, HOOD_Y - 2.0, 3.6)),
           V((sx * 1.8, HOOD_Y - 2.7, 4.6)), V((sx * 2.4, HOOD_Y - 3.2, 5.4))]
    ants[side] = (tube("Antenna", pts, [0.12, 0.1, 0.08, 0.06, 0.02], 6), pts)
legs = {}
for side, sx in (("L", 1), ("R", -1)):
    for i, (yy, dy) in enumerate(((-12.3, -0.9), (-1.5, 0.0), (6.5, 0.9)), start=1):
        pts = [V((sx * 2.6, yy, 2.2)), V((sx * 4.0, yy, 2.75)), V((sx * 5.4, yy + dy * 0.6, 3.75)),
               V((sx * 6.3, yy + dy, 2.5)), V((sx * 6.75, yy + dy * 1.25, 1.0)), V((sx * 6.85, yy + dy * 1.35, 0.02))]
        rad = [0.78, 0.76, 0.66, 0.54, 0.34, 0.07]
        P, R = [], []
        for k in range(len(pts) - 1):
            for s in range(3):
                P.append(pts[k].lerp(pts[k + 1], s / 3))
                R.append(rad[k] + (rad[k + 1] - rad[k]) * s / 3)
        P.append(pts[-1])
        R.append(rad[-1])
        legs["%s%d" % (side, i)] = (tube("Leg", P, R, 10), pts)
# the big claw out of the front door (right side)
CU = [V((-3.0, -8.3, 6.2)), V((-4.4, -8.9, 6.0)), V((-5.6, -9.7, 5.75))]  # merus through the doorway
claw_arm = tube("ClawArm", [CU[0], CU[1], CU[2], V((-5.75, -10.2, 5.7))], [0.62, 0.66, 0.7, 0.62], 12)
palm = uv_sphere("Palm", (-5.75, -11.45, 5.6), 1.0, (20, 14), scale=(0.95, 1.75, 1.2))
HAND_H, HAND_T = V((-5.65, -9.9, 5.7)), V((-5.8, -14.4, 5.4))
fixed = tube("Finger", [V((-5.72, -12.4, 4.95)), V((-5.74, -13.4, 4.9)), V((-5.78, -14.3, 5.12)), V((-5.8, -14.9, 5.45))],
             [0.55, 0.42, 0.26, 0.07], 10)
PIN_H = V((-5.74, -12.3, 6.25))
pincer = tube("Pincer", [PIN_H + V((0, 0.25, 0)), V((-5.76, -13.3, 6.25)), V((-5.78, -14.25, 5.95)), V((-5.8, -14.85, 5.55))],
              [0.5, 0.4, 0.24, 0.07], 10)
teeth = []
for k, yy in enumerate(np.linspace(-12.9, -14.4, 5)):
    z0 = 4.92 + 0.25 * ((yy + 12.9) / -1.5) ** 2
    teeth.append(uv_sphere("Tooth", (-5.74, yy, z0 + 0.38), 0.13, (8, 6)))
    teeth.append(uv_sphere("Tooth", (-5.76, yy + 0.1, 6.12 - 0.25 * k / 4 - 0.33), 0.11, (8, 6)))
# barnacles low on the bus and on the legs / claw
barn = []
for _ in range(46):
    r = rng.uniform(0.14, 0.32)
    face = rng.choice(["L", "R", "B", "H"], p=[0.38, 0.38, 0.12, 0.12])
    z = ZB + 0.15 + rng.random() ** 1.7 * 1.9
    if face in ("L", "R"):
        sx = 1 if face == "L" else -1
        yy = rng.uniform(YF + 0.4, YB - 0.4)
        if any(abs(yy - a[0]) < a[2] + 0.4 for a in ARCHES[1:]) or (sx < 0 and DOOR["y0"] - 0.3 < yy < DOOR["y1"] + 0.3):
            continue
        barn.append(barnacle((sx * W, yy, z), (sx, 0, 0.1), r))
    elif face == "B":
        xx = rng.uniform(-W + 0.4, W - 0.4)
        if abs(xx) < 1.8:
            continue
        barn.append(barnacle((xx, YB, z), (0, 1, 0.1), r))
    else:
        sx = rng.choice([-1, 1])
        yy = rng.uniform(HOOD_Y + 0.6, YF - 0.4)
        if abs(yy - ARCHES[0][0]) < 2.1:
            continue
        barn.append(barnacle((sx * 3.55, yy, rng.uniform(3.1, 4.3)), (sx, 0, 0.15), r * 0.85))
tick("crab")

if MODE == "preview":
    allp = [body, hood, bumper, rbumper, door, backdoor, stop, bracket, under, cface, belly, maw, claw_arm, palm, fixed, pincer] + \
        lamps + list(plates.values()) + mand + [s for _, s in stalks] + list(eyes.values()) + [a for a, _ in ants.values()] + \
        [l for l, _ in legs.values()] + barn + teeth
    pv = join([duplicate(o, o.name + "_pv") for o in allp], "PreviewBody")
    print("TRIS", tris_of(pv))
    preview(os.path.join(OUT, "bigyellow_shape_34.png"), (0, -1, 5), 52, direction=(-0.62, -0.7, 0.33))
    preview(os.path.join(OUT, "bigyellow_shape_front.png"), (0, -15, 3.5), 18, direction=(-0.35, -1, 0.2))
    preview(os.path.join(OUT, "bigyellow_shape_back.png"), (0, 10, 5), 40, direction=(0.5, 1, 0.3))
    sys.exit(0)

# ================================================================== paint (high polys)
YEL = srgb((246, 176, 18))
YEL_SUN = srgb((240, 206, 120))
RUST = srgb((150, 72, 30))
RUST_D = srgb((78, 40, 22))
BLACK = srgb((24, 24, 26))
GLASS = srgb((26, 38, 44))
INSIDE = srgb((12, 10, 10))
CHROME = srgb((178, 180, 176))
MUD = srgb((96, 80, 54))
ALGAE = srgb((72, 104, 46))
MOUTH = srgb((13, 8, 8))
BARN = srgb((216, 206, 182))


def in_win(P):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    side = (np.abs(x) < W - 0.06) & (np.abs(x) > W - 0.3) & (z > WZ0 - 0.02) & (z < WZ1 + 0.02)
    sw = np.zeros(len(P), bool)
    for y0, y1 in SIDE_WIN:
        sw |= (y > y0 - 0.02) & (y < y1 + 0.02)
    sw |= (x > 0) & (y > -9.32) & (y < -7.58)
    front = (y > YF + 0.05) & (y < YF + 0.3) & (z > 6.58) & (z < 9.32) & (np.abs(x) < 3.82)
    rear = (y < YB - 0.05) & (y > YB - 0.3) & (z > 6.38) & (z < 8.82) & (np.abs(x) > 1.78) & (np.abs(x) < 3.82)
    return (side & sw) | front | rear


def in_pocket(P):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    d = (x > -W + 0.04) & (x < -W + 1.85) & (y > DOOR["y0"] - 0.03) & (y < DOOR["y1"] + 0.03) & (z > DOOR["z0"] - 0.03) & (z < DOOR["z1"] + 0.03)
    b = (y < YB - 0.04) & (y > YB - BACK["depth"] - 0.05) & (np.abs(x) < 1.53) & (z > BACK["z0"] - 0.03) & (z < BACK["z1"] + 0.03)
    arch = np.zeros(len(P), bool)
    for yy, zz, r in ARCHES[1:]:
        arch |= (np.hypot(y - yy, z - zz) < r + 0.03) & (np.abs(x) < W - 0.05)
    return d | b | arch


his = []


def bus_paint(h, kind="body"):
    P = verts_np(h)
    N = normals_np(h)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n1 = noise3(P * 0.35, 1.0, octaves=3)
    n2 = noise3(P + 7.7, 1.6, octaves=2)
    glass = in_win(P) if kind == "body" else np.zeros(len(P), bool)
    pocket = in_pocket(P) if kind == "body" else np.zeros(len(P), bool)
    if kind == "door":  # glass leaves in a black frame
        f = ((y > DOOR["y0"] + 0.22) & (y < DOOR["y1"] - 0.22) & (z > DOOR["z0"] + 0.4) & (z < DOOR["z1"] - 0.3)
             & ~((y > -8.38) & (y < -8.22)) & ~((z > 5.7) & (z < 5.95)))
        glass = f & (x < -W)
    if kind == "back":
        glass = (np.abs(x) < 1.2) & (z > 6.3) & (z < 8.7) & (y > YB + 0.05)
    side = np.abs(N[:, 0]) > 0.7
    rails = np.zeros(len(P))
    if kind in ("body", "hood"):
        for zr in RAILS:
            rails = np.maximum(rails, smooth(0.11, 0.07, np.abs(z - zr)) * side)
    # dents and buckles (not on glass / in pockets)
    dents = np.clip(noise3(P * 0.5 + 3.3, 1.0, octaves=2) - 0.3, 0, 1)
    if kind != "body":
        dents *= 0.5
    displace(h, (-0.07 * dents + 0.02 * rails) * (~glass) * (~pocket))
    up = smooth(0.2, 0.95, N[:, 2])
    c = mix(np.tile(YEL, (len(P), 1)), YEL_SUN, np.clip(0.75 * up + 0.25 * smooth(8.5, 10.4, z) + 0.15 * n2, 0, 1))
    c = c * (1 + 0.07 * n1[:, None])
    # rust: streaks running down from window corners, seams and dents, chips round the edges
    streak = np.clip(noise3(np.stack([x * 2.2, y * 2.2, z * 0.18], 1), 1.0, octaves=3), 0, 1)
    under_win = smooth(WZ0 + 0.2, WZ0 - 2.6, z) * smooth(ZB, ZB + 1.0, z)
    rk = np.clip(smooth(0.45, 0.8, streak) * (0.35 + 0.65 * under_win) + 0.6 * dents * smooth(0.2, 0.6, n2), 0, 1)
    c = mix(c, mix(np.tile(RUST, (len(P), 1)), RUST_D, np.clip(n2 + 0.3, 0, 1)), rk * 0.85)
    c = mix(c, BLACK * (1 + 0.2 * n1[:, None]), rails * 0.92)
    # water line: darker, muddy and green low down
    wl = ZB + 1.5 + 0.25 * noise3(P * 0.8, 1.0)
    wet = smooth(wl, wl - 0.9, z)
    c = mix(c, MUD, wet * 0.6)
    c = mix(c, ALGAE, smooth(ZB + 0.7, ZB + 0.05, z + 0.3 * n2) * 0.8)
    rough = 0.3 + 0.08 * n2 + 0.45 * rk + 0.15 * wet  # the wet clear-coat sheen, dull where it rusts
    if kind == "hood":  # chrome bezels round the empty headlight holes, the grille, the "7"
        front = N[:, 1] < -0.6
        for sx in (-1, 1):
            d = np.hypot(x - sx * 2.6, z - 4.5)
            bez = smooth(0.95, 0.8, d) * smooth(0.55, 0.62, d) * front
            c = mix(c, CHROME * (1 + 0.15 * n1[:, None]), bez)
            rough = np.where(bez > 0.5, 0.18, rough)
            hole = (d < 0.6) & (y > HOOD_Y + 0.02)
            c = np.where(hole[:, None], INSIDE, c)
        gr = (np.abs(x) < 1.52) & (z > 3.33) & (z < 5.17) & (y > HOOD_Y - 0.02)
        bars = smooth(0.35, 0.15, np.abs(((z - 3.35) / 0.3) % 1.0 - 0.5) * 2)
        c = np.where(gr[:, None], mix(np.tile(INSIDE, (len(P), 1)), CHROME * 0.7, bars * (y < HOOD_Y + 0.05)), c)
        rough = np.where(gr, 0.35, rough)
    g = glass * 1.0
    gc = mix(np.tile(GLASS, (len(P), 1)), srgb((70, 86, 84)), np.clip(0.4 * smooth(0.3, 0.8, n2) + 0.5 * smooth(WZ0 + 0.6, WZ0, z), 0, 1))
    c = mix(c, gc, g)
    rough = np.where(glass, 0.06 + 0.25 * smooth(0.4, 0.9, n2), rough)
    c = np.where(pocket[:, None], INSIDE * (1 + 0.5 * np.clip(n2, 0, 1))[:, None], c)
    rough = np.where(pocket, 0.92, rough)
    paint(h, "Col", np.clip(c, 0, 1))
    paint(h, "Rough", np.repeat(np.clip(rough, 0, 1)[:, None], 3, 1))
    attr_float(h, "Inside", (pocket | glass) * 1.0)
    set_detail(h, "iron", pits=14.0)
    his.append(h)
    return h


def body_hi(o, kind, voxel=0.07):
    h = duplicate(o, o.name + "_Hi")
    remesh(h, voxel)
    return bus_paint(h, kind)


def crab_paint(h, base=ORANGE, bands=None, tipz=None, gran=16.0, rough=0.34):
    P = verts_np(h)
    N = normals_np(h)
    n = noise3(P * 0.6, 1.0, octaves=3)
    c = mix(np.tile(base, (len(P), 1)), RED, np.clip(0.5 + 0.6 * n, 0, 1) * 0.6)
    c = mix(c, CREAM, smooth(0.1, -0.7, N[:, 2]) * 0.45)  # paler underneath
    if bands is not None:
        c = mix(c, CREAM, bands * 0.75)
    if tipz is not None:
        c = mix(c, TIP, tipz)
    c = mix(c, BARN, smooth(0.62, 0.75, noise3(P + 2.0, 1.4)) * 0.5)
    paint(h, "Col", np.clip(c * (1 + 0.06 * noise3(P, 3.0)[:, None]), 0, 1))
    paint(h, "Rough", np.repeat(np.clip(rough + 0.06 * n, 0, 1)[:, None], 3, 1))
    set_detail(h, "shell", gran=gran, pits=5.0, blot=1.5, wet=0.15)
    his.append(h)
    return h


def flat_hi(o, rgb, rough, var=0.1, scale=6.0, level=2, detail=None):
    h = hi_copy(o, level)
    paint_flat(h, rgb, rough, var, scale)
    if detail:
        set_detail(h, detail[0], **detail[1])
    his.append(h)
    return h


add(body, ("rigid", "Body"), body_hi(body, "body"))
add(hood, ("rigid", "Body"), body_hi(hood, "hood", 0.06))
add(door, ("rigid", "Door"), body_hi(door, "door", 0.04))
add(backdoor, ("rigid", "BackDoor"), body_hi(backdoor, "back", 0.04))
add(bumper, ("rigid", "Body"), flat_hi(bumper, (28, 28, 30), 0.45, detail=("iron", dict(pits=14.0))))
add(rbumper, ("rigid", "Body"), flat_hi(rbumper, (28, 28, 30), 0.45, detail=("iron", dict(pits=14.0))))
for o in lamps:
    add(o, ("rigid", "Body"), flat_hi(o, (220, 40, 28) if o.name.startswith("LampR") else (250, 160, 30), 0.15, level=1))
h = hi_copy(stop, 1)
P = verts_np(h)
rim = smooth(0.66, 0.74, np.hypot(P[:, 1] - STOP_C.y, P[:, 2] - STOP_C.z))
paint(h, "Col", np.clip(mix(np.tile(srgb((200, 26, 26)), (len(P), 1)), np.array([0.92, 0.92, 0.9]), rim) * (1 + 0.08 * noise3(P, 6.0)[:, None]), 0, 1))
paint(h, "Rough", np.full((len(P), 3), 0.35))
his.append(h)
add(stop, ("rigid", "StopArm"), h)
add(bracket, ("rigid", "StopArm"), flat_hi(bracket, (30, 30, 30), 0.5, level=1))
# lettering (bake-only)
txt = []
for sx in (1, -1):
    xd = V((0, sx, 0))  # reads front to back on the left side, back to front on the right... both read left-to-right
    if sx < 0:
        xd = V((0, -1, 0))
    txt.append(("SUNNY BAY SCHOOLS", 0.62, (sx * (W + 0.025), 2.6, 5.4), xd, (0, 0, 1), BLACK))
    txt.append(("7", 1.8, (sx * (W + 0.025), -4.6 if sx > 0 else 10.6, 5.42), xd, (0, 0, 1), BLACK))
    txt.append(("7", 1.8, (sx * (W + 0.025), 10.6 if sx > 0 else -4.6, 5.42), xd, (0, 0, 1), BLACK))
txt.append(("SCHOOL BUS", 0.5, (0, YF - 0.025, 9.62), (1, 0, 0), (0, 0, 1), BLACK))
txt.append(("SCHOOL BUS", 0.5, (0, YB + 0.025, 9.62), (-1, 0, 0), (0, 0, 1), BLACK))
txt.append(("7", 1.2, (2.8, YB + 0.025, 4.6), (-1, 0, 0), (0, 0, 1), BLACK))
txt.append(("EMERGENCY DOOR", 0.26, (0, YB + 0.155, 9.0 - 0.3), (-1, 0, 0), (0, 0, 1), BLACK))
for t_, s_, c_, xd_, yd_, col in txt:
    o = text_mesh("Txt", t_, s_, c_, xd_, yd_)
    paint(o, "Col", np.tile(col, (len(o.data.vertices), 1)))
    paint(o, "Rough", np.full((len(o.data.vertices), 3), 0.4))
    his.append(o)
for sgn, xx in ((1, W + 0.165), (-1, W + 0.055)):
    o = text_mesh("TxtStop", "STOP", 0.48, (xx, STOP_C.y, STOP_C.z), (0, sgn, 0), (0, 0, 1), extrude=0.006)
    paint(o, "Col", np.full((len(o.data.vertices), 3), 0.92))
    paint(o, "Rough", np.full((len(o.data.vertices), 3), 0.35))
    his.append(o)
tick("paint bus")
# crab pieces
add(under, ("rigid", "Body"), crab_paint(hi_copy(under, 1), base=srgb((214, 120, 70))))
add(cface, ("rigid", "Body"), crab_paint(hi_copy(cface, 2), base=srgb((222, 110, 52)), gran=20.0))
h = hi_copy(belly, 2)
P = verts_np(h)
ang = np.arctan2(P[:, 0] - BELLY_C.x, P[:, 2] - BELLY_C.z)
spiral = smooth(0.55, 0.85, np.abs(np.sin((P[:, 2] - BELLY_C.z) * 2.6 + ang * 0.8)))
displace(h, -0.06 * spiral)
cb = mix(np.tile(srgb((246, 156, 120)), (len(P), 1)), srgb((212, 104, 84)), spiral * 0.7)
paint(h, "Col", np.clip(cb * (1 + 0.06 * noise3(P, 4.0)[:, None]), 0, 1))
paint(h, "Rough", np.full((len(P), 3), 0.28))
set_detail(h, "flesh", scale=10.0)
his.append(h)
add(belly, ("rigid", "Belly"), h)
h = hi_copy(maw, 1)
P = verts_np(h)
paint(h, "Col", np.clip(np.tile(MOUTH, (len(P), 1)) * (1 + 0.6 * np.clip(noise3(P, 6.0), 0, 1))[:, None], 0, 1))
paint(h, "Rough", np.full((len(P), 3), 0.92))
his.append(h)
add(maw, ("rigid", "Body"), h)
for nm, o in plates.items():
    hp = hi_copy(o, 2)
    crab_paint(hp, base=srgb((206, 96, 50)), gran=22.0)
    add(o, ("rigid", nm), hp)
for o in mand:
    add(o, ("rigid", "Mouth"), flat_hi(o, (44, 26, 22), 0.6, level=1))
for side, o in stalks:
    hs = hi_copy(o, 2)
    P = verts_np(hs)
    tz = smooth(5.6, 6.1, P[:, 2])
    crab_paint(hs, bands=smooth(0.15, 0.0, np.abs(P[:, 2] - 5.0)) * 0.6, tipz=tz * 0.0)
    add(o, ("rigid", "EyeStalk_" + side), hs)
for side, o in eyes.items():
    he = hi_copy(o, 1)
    sx = 1 if side == "L" else -1
    eye_paint(he, tuple(EYEC[side]), (0.25 * sx, -1, 0.1), iris=(40, 30, 26), ring=(150, 110, 60), pupil=(8, 8, 8),
              sclera=(54, 40, 32), iris_cos=0.2, pupil_cos=0.62)
    his.append(he)
    add(o, ("rigid", "EyeStalk_" + side), he)
for side, (o, pts) in ants.items():
    ha = hi_copy(o, 1)
    P = verts_np(ha)
    t = poly_t(P, pts)
    crab_paint(ha, base=RED, bands=smooth(0.6, 0.85, np.abs(np.sin(t * 40))) * 0.5, gran=30.0)
    add(o, ("chain", pts, ["Body", "Antenna_" + side, "Antenna_" + side], [0.0, 0.12, 1.0]), ha)
for nm, (o, pts) in legs.items():
    hl = hi_copy(o, 2)
    P = verts_np(hl)
    t = poly_t(P, pts)
    joints = [t_of(pts, pts[k]) for k in (1, 2, 3, 4)]
    bands = np.zeros(len(P))
    for j in joints:
        bands = np.maximum(bands, smooth(0.035, 0.0, np.abs(t - j)))
    crab_paint(hl, bands=bands, tipz=smooth(0.88, 0.97, t))
    knee = t_of(pts, pts[2])
    u, l = "Leg_%s_Upper" % nm, "Leg_%s_Lower" % nm
    add(o, ("chain", pts, ["Body", u, u, l, l], [0.0, 0.12, knee - 0.04, knee + 0.04, 1.0]), hl)
hc = hi_copy(claw_arm, 2)
crab_paint(hc, gran=14.0)
add(claw_arm, ("chain", [CU[0], CU[2], V((-5.75, -10.2, 5.7))], ["Claw_R_Upper", "Claw_R_Upper", "Claw_R_Hand"], [0.0, 0.8, 1.0]), hc)
for o, bn in ((palm, "Claw_R_Hand"), (fixed, "Claw_R_Hand"), (pincer, "Claw_R_Pincer")):
    hp = hi_copy(o, 2)
    P = verts_np(hp)
    tip = smooth(-13.9, -14.8, P[:, 1]) if o is not palm else None
    crab_paint(hp, base=srgb((232, 112, 44)), tipz=tip, gran=12.0, rough=0.3)
    add(o, ("rigid", bn), hp)
for k, o in enumerate(teeth):
    add(o, ("rigid", "Claw_R_Hand" if k % 2 == 0 else "Claw_R_Pincer"), flat_hi(o, (236, 222, 190), 0.4, level=1))
for o in barn:
    hb = hi_copy(o, 1)
    P = verts_np(hb)
    zt = (P - P.mean(0)) @ np.array([0, 0, 1.0])
    cbn = mix(np.tile(BARN, (len(P), 1)), srgb((60, 54, 48)), smooth(0.85, 1.0, np.linalg.norm(P - P.mean(0), axis=1) / 0.3) * 0.0)
    paint(hb, "Col", np.clip(cbn * (1 + 0.1 * noise3(P, 10.0)[:, None]), 0, 1))
    paint(hb, "Rough", np.full((len(P), 3), 0.82))
    set_detail(hb, "crust", scale=20.0)
    his.append(hb)
    add(o, ("rigid", "Body"), hb)
tick("paint crab")

# ================================================================== rig
BONES = [("Root", None, (0, 0, 0), (0, 0, 1.0)), ("Body", "Root", (0, 0, 3.0), (0, 0, 7.0)),
         ("Door", "Body", (-W, DOOR["y0"], DOOR["z0"]), (-W, DOOR["y0"], DOOR["z1"])),
         ("BackDoor", "Body", (BACK["x1"], YB + 0.06, BACK["z0"]), (BACK["x1"], YB + 0.06, BACK["z1"])),
         ("StopArm", "Body", tuple(STOP_HINGE), tuple(STOP_HINGE + V((0, 0, 1.0)))),
         ("Belly", "Body", tuple(BELLY_C - V((0, 1.0, 0))), tuple(BELLY_C + V((0, 0.8, 0)))),
         ("Mouth", "Body", tuple(MOUTHC + V((0, 0.4, 0.2))), tuple(MOUTHC + V((0, -0.4, 0.2)))),
         ("Mouth_L", "Body", (0.98, HOOD_Y - 0.94, 1.3), (0.98, HOOD_Y - 0.94, 2.32)),
         ("Mouth_R", "Body", (-0.98, HOOD_Y - 0.94, 1.3), (-0.98, HOOD_Y - 0.94, 2.32)),
         ("Claw_R_Upper", "Body", tuple(CU[0]), tuple(CU[2])),
         ("Claw_R_Hand", "Claw_R_Upper", tuple(CU[2]), tuple(HAND_T)),
         ("Claw_R_Pincer", "Claw_R_Hand", tuple(PIN_H), tuple(V((-5.8, -14.85, 5.55))))]
for side in ("L", "R"):
    BONES.append(("EyeStalk_" + side, "Body", tuple(STALK[side][0]), tuple(EYEC[side])))
    p = ants[side][1]
    BONES.append(("Antenna_" + side, "Body", tuple(p[0]), tuple(p[-1])))
for nm, (o, pts) in legs.items():
    BONES.append(("Leg_%s_Upper" % nm, "Body", tuple(pts[0]), tuple(pts[2])))
    BONES.append(("Leg_%s_Lower" % nm, "Leg_%s_Upper" % nm, tuple(pts[2]), tuple(pts[-1])))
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
    lo.data.materials.clear()
    los.append(lo)
lo = join(los, NAME)
bad = limit_weights(lo, 4)
print("TRIS", tris_of(lo), "unweighted", bad)
tick("rig")
smart_uv(lo, margin=0.003)
EC = list(EYEC.values())
scale_uv_islands(lo, lambda c: any((c - e).length < 0.7 for e in EC) or (c - MOUTHC).length < 1.3 or
                 (c - STOP_C).length < 1.0, 1.6)
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.08, ray=0.16)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "BigYellowReal.json"), NAME, [lo], BONES,
               dict(version="big-yellow", script="art/blender/scripts/real/bigyellow.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 2) for v in lo.dimensions],
                    belly_fbx=fbxspace(tuple(BELLY_C)), mouth_fbx=fbxspace(tuple(MOUTHC)),
                    eyes_fbx={k: fbxspace(tuple(v)) for k, v in EYEC.items()},
                    home="origin = ground under the middle of the bus (leg tips at z 0), front -Z"))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "bigyellow_lo_34.png"), (0, -1, 5), 52, direction=(-0.62, -0.7, 0.33))
preview(os.path.join(OUT, "bigyellow_lo_front.png"), (0, -15, 3.5), 18, direction=(-0.35, -1, 0.2))
preview(os.path.join(OUT, "bigyellow_lo_back.png"), (0, 10, 5), 40, direction=(0.5, 1, 0.3))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "BigYellowReal.blend"), compress=True)
tick("done")
