# Big Mardi, the parade-float dragon (Sunny Bay boss, realism-6, A-AI, a/realism-6; story.md "The fire bosses").
#   blender -b --factory-startup --python art/blender/scripts/real/bigmardi.py -- <out_dir> <repo_root> [preview]
# A Nile monitor lizard (Varanus niloticus: long neck, long narrow head, forked tongue, beaded skin dark olive with
# yellow spot bands, a long keeled tail, sprawled legs with long claws) grown into the Krewe of Pelicans' parade float:
# the papier-mache dragon head sits over its real head (bone "Shell": it tips up to show the weak spot), the purple
# float deck with a gold fringe skirt is stuck to its belly with the wheels under it, a white propane tank strapped on
# its back (hose to the head), the black smoke machine at the base of the neck, gold glitter scale plates, Mardi Gras
# beads round the neck. Faces -Y, left = +X (like every rig here). Bones for BoneRig "BigMardi" (quad profile) plus
# Shell. About 15k triangles, 1024 PBR maps (Shared.Looks.BigMardi).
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
NAME = "BigMardi"
os.makedirs(OUT, exist_ok=True)
reset()
rng = np.random.default_rng(14)
TEX = 1024

TAIL = [(0, 3.8, 2.9), (0, 6.6, 2.4), (0, 9.3, 1.8), (0, 12.0, 1.25), (0, 14.6, 0.8), (0, 17.2, 0.5)]
TAILR = [1.25, 0.95, 0.7, 0.5, 0.32, 0.1]
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 1.0)),
    ("Hips", "Root", (0, 3.5, 3.0), (0, 0.0, 3.1)),
    ("Spine", "Hips", (0, 0.0, 3.1), (0, -3.5, 3.2)),
    ("Chest", "Spine", (0, -3.5, 3.2), (0, -5.2, 3.6)),
    ("Neck", "Chest", (0, -5.2, 3.6), (0, -7.2, 4.6)),
    ("Head", "Neck", (0, -7.2, 4.6), (0, -10.2, 4.3)),
    ("Jaw", "Head", (0, -7.5, 4.1), (0, -10.0, 3.75)),
    ("Shell", "Head", (0, -7.0, 5.3), (0, -8.6, 6.1)),
]
for s, x in (("L", 1), ("R", -1)):
    BONES += [
        ("Leg_F%s_Upper" % s, "Chest", (1.9 * x, -4.2, 2.9), (3.6 * x, -4.4, 2.2)),
        ("Leg_F%s_Lower" % s, "Leg_F%s_Upper" % s, (3.6 * x, -4.4, 2.2), (3.9 * x, -4.6, 0.6)),
        ("Leg_F%s_Foot" % s, "Leg_F%s_Lower" % s, (3.9 * x, -4.6, 0.6), (4.1 * x, -5.6, 0.12)),
        ("Leg_B%s_Upper" % s, "Hips", (1.9 * x, 3.2, 2.8), (3.7 * x, 3.0, 2.1)),
        ("Leg_B%s_Lower" % s, "Leg_B%s_Upper" % s, (3.7 * x, 3.0, 2.1), (4.0 * x, 3.4, 0.6)),
        ("Leg_B%s_Foot" % s, "Leg_B%s_Lower" % s, (4.0 * x, 3.4, 0.6), (4.2 * x, 2.4, 0.12)),
    ]
for i in range(5):
    BONES.append(("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, TAIL[i], TAIL[i + 1]))

# ------------------------------------------------------------------ the lizard (metaballs)
b = Meta("MardiBody", res=0.06)
b.ell((0, -0.3, 3.0), (2.0, 4.4, 1.25))           # long barrel
b.ell((0, -3.9, 3.25), (1.6, 1.5, 1.15))          # chest / shoulders
b.ell((0, 3.0, 2.9), (1.65, 1.4, 1.1))            # hips
b.limb([(0, -4.6, 3.5), (0, -5.8, 3.95), (0, -6.8, 4.4), (0, -7.4, 4.6)], [1.05, 0.85, 0.72, 0.66], step=0.12)  # long neck
b.ell((0, -8.2, 4.55), (0.78, 1.25, 0.55))         # skull: long, narrow
b.ell((0, -9.4, 4.35), (0.55, 0.95, 0.38))         # snout
b.ball((0, -10.15, 4.45), 0.22)                    # nostril mound
for x in (1, -1):
    b.ball((0.5 * x, -8.25, 4.95), 0.2)            # brow over each eye
for x in (1, -1):
    b.limb([(1.6 * x, -4.2, 2.95), (3.6 * x, -4.4, 2.2), (3.9 * x, -4.6, 0.65), (4.0 * x, -4.9, 0.28)],
           [0.62, 0.48, 0.36, 0.3], step=0.1)
    b.ell((4.05 * x, -5.2, 0.17), (0.45, 0.55, 0.15))
    b.limb([(1.6 * x, 3.2, 2.85), (3.7 * x, 3.0, 2.1), (4.0 * x, 3.4, 0.65), (4.1 * x, 3.0, 0.28)],
           [0.72, 0.55, 0.4, 0.32], step=0.1)
    b.ell((4.15 * x, 2.6, 0.17), (0.48, 0.65, 0.15))
b.limb(TAIL, TAILR, step=0.1)
body = b.to_mesh("MardiBodyMB")

j = Meta("MardiJaw", res=0.05)
j.ell((0, -8.1, 4.05), (0.72, 1.2, 0.36))
j.ell((0, -9.3, 4.0), (0.5, 0.95, 0.26))
j.ell((0, -7.3, 3.75), (0.6, 0.7, 0.5))            # throat
jaw = j.to_mesh("MardiJawMB")


def toes_for(foot, n, spread, L, fwd, r=0.12):
    out = []
    for k in range(n):
        a = math.radians(-spread / 2 + spread * k / (n - 1))
        d = Vector((math.sin(a), -math.cos(a) * fwd, 0)).normalized()
        r0 = Vector(foot) + d * 0.3
        out.append(tube("Toe", [r0, r0 + d * L * 0.5 + Vector((0, 0, 0.04)), r0 + d * L], [r, r * 0.8, r * 0.4], sides=6))
        c = r0 + d * L
        out.append(tube("ToeClaw", [c, c + d * 0.22, c + d * 0.36 + Vector((0, 0, -0.12))], [r * 0.45, r * 0.3, 0.01], sides=5))
    return out


toes = []
for x in (1, -1):
    toes += toes_for((4.05 * x, -5.3, 0.13), 5, 100 * x, 0.75, 1)
    toes += toes_for((4.15 * x, 2.4, 0.13), 5, 80 * x, 0.85, 1)

# forked tongue (flicks out of the mouth)
tongue = tube("Tongue", [(0, -9.0, 4.1), (0, -10.0, 4.05), (0, -10.8, 4.0)], [0.12, 0.09, 0.06], sides=6)
forks = [tube("TongueFork", [(0, -10.75, 4.0), (0.09 * s, -11.25, 3.98), (0.16 * s, -11.6, 3.96)], [0.05, 0.035, 0.008], sides=5)
         for s in (1, -1)]
EYES = [((0.55 * x, -8.15, 4.72), x) for x in (1, -1)]
eyes = [uv_sphere("Eye%d" % i, c, 0.16, (12, 8)) for i, (c, x) in enumerate(EYES)]
teeth = []
for sx in (1, -1):
    for k in range(10):
        yy = -7.9 - 2.0 * k / 9
        w = 0.5 - 0.2 * k / 9
        root = Vector((w * sx, yy, 4.15))
        teeth.append(tube("Tooth", [root, root + Vector((0, 0, -0.1)), root + Vector((0, 0.02, -0.2))], [0.05, 0.03, 0.005], sides=4))

# ------------------------------------------------------------------ the float
# papier-mache dragon head over its real head (bone Shell): a hollow-looking shell with a snout, horns, ear frills,
# painted eyes, a gold crown ridge and paper fangs; the real lizard snout pokes out underneath
p = Meta("MardiShell", res=0.04)
p.ell((0, -8.0, 5.25), (1.45, 1.9, 0.95))          # the shell top
p.ell((0, -9.7, 5.0), (1.05, 1.0, 0.62))           # dragon snout
p.ball((0, -10.55, 5.1), 0.42)                     # nose ball
for x in (1, -1):
    p.ball((0.75 * x, -9.0, 5.75), 0.5)            # big painted eye domes
    p.ball((0.55 * x, -10.5, 5.35), 0.2)           # nostril knobs
p.ell((0, -8.0, 4.6), (1.2, 1.7, 0.4), neg=True)   # hollow under it (the real head goes there)
shell = p.to_mesh("MardiShellMB")
horns, frills, fangs = [], [], []
for x in (1, -1):
    horns.append(tube("Horn", [(0.75 * x, -7.4, 5.9), (1.05 * x, -6.8, 6.7), (1.25 * x, -6.2, 7.3), (1.3 * x, -5.7, 7.6)],
                      [0.32, 0.24, 0.14, 0.03], sides=8))
    for k in range(3):  # paper ear frills: flat fans of card
        a = -0.4 + 0.4 * k
        fr = tube("Frill", [(1.35 * x, -7.6 + 0.5 * k, 5.2), (2.1 * x, -7.3 + 0.55 * k, 5.6 + a), (2.7 * x, -7.0 + 0.6 * k, 5.9 + a * 1.6)],
                  [0.36, 0.3, 0.05], sides=6)
        P = verts_np(fr)
        c = np.array([1.35 * x, -7.6 + 0.5 * k, 5.2])
        rel = P - c
        rel[:, 1] *= 0.22  # flat card
        set_verts(fr, c + rel)
        frills.append(fr)
    for k in range(5):  # paper fangs along the dragon lip
        yy = -9.0 - 0.38 * k
        root = Vector((0.85 * x - 0.08 * k * x, yy, 4.55))
        fangs.append(tube("PaperFang", [root, root + Vector((0, -0.02, -0.25)), root + Vector((0, -0.05, -0.5))], [0.12, 0.08, 0.01], sides=5))
crown = []
for k in range(7):  # gold crown spikes along the top of the shell
    yy = -9.2 + 0.45 * k
    root = Vector((0, yy, 6.05 - 0.08 * abs(k - 3)))
    crown.append(tube("Crown", [root, root + Vector((0, 0.05, 0.35)), root + Vector((0, 0.12, 0.62))], [0.2, 0.13, 0.02], sides=6))


def box(name, size, loc, bevel=0.08):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    m = o.modifiers.new("Bev", "BEVEL")
    m.width, m.segments = bevel, 2
    bpy.ops.object.modifier_apply(modifier=m.name)
    return o


deck = box("Deck", (5.2, 10.5, 0.45), (0, -0.4, 1.85), 0.12)          # the float deck, stuck under the belly
trim = box("DeckTrim", (5.45, 10.75, 0.16), (0, -0.4, 2.12), 0.05)     # gold trim
wheels = []
for x in (1, -1):
    for y in (-3.6, 3.0):
        w = uv_sphere("Wheel", (2.0 * x, y, 0.95), 1.0, (16, 6), scale=(0.25, 0.8, 0.8))
        wheels.append(w)
fringe = []
for side in range(4):  # gold fringe skirt hanging from the deck edge all round
    n = 34 if side < 2 else 16
    for k in range(n):
        t = (k + 0.5) / n
        if side < 2:
            x0, y0 = (2.6 if side == 0 else -2.6), -5.55 + 10.3 * t
        else:
            x0, y0 = -2.5 + 5.0 * t, (-5.6 if side == 2 else 4.8)
        L = 1.2 + 0.25 * math.sin(k * 2.1)
        o = tube("Fringe", [(x0, y0, 1.65), (x0 * 1.02, y0, 1.65 - L * 0.5), (x0 * 1.03, y0, 1.65 - L)], [0.16, 0.16, 0.15], sides=4)  # flat tinsel ribbons
        P = verts_np(o)
        c = np.array([x0, y0, 1.65])
        rel = P - c
        if side < 2:
            rel[:, 0] *= 0.15
        else:
            rel[:, 1] *= 0.15
        set_verts(o, c + rel)
        fringe.append(o)
tank = uv_sphere("Tank", (0, -1.8, 4.75), 1.0, (16, 10), scale=(0.75, 1.9, 0.75))   # propane tank on its back
straps = [tube("Strap", [(-0.95, yy, 4.3), (0, yy, 5.62), (0.95, yy, 4.3)], [0.09, 0.09, 0.09], sides=4) for yy in (-2.8, -0.8)]
valve = tube("Valve", [(0, -3.7, 4.75), (0, -4.0, 4.85), (0, -4.15, 5.05)], [0.16, 0.12, 0.1], sides=8)
hose = tube("Hose", [(0, -4.1, 5.0), (0.3, -5.0, 5.5), (0.5, -6.3, 5.75), (0.55, -7.2, 5.6)], [0.09, 0.09, 0.09, 0.08], sides=6)
smoke = box("SmokeMachine", (1.1, 0.9, 0.7), (-0.7, -5.4, 4.6), 0.06)
nozzle = tube("Nozzle", [(-0.7, -5.85, 4.75), (-0.6, -6.8, 5.1), (-0.45, -7.4, 5.0)], [0.14, 0.12, 0.1], sides=6)
plates = []
for k in range(9):  # gold glitter scale plates glued on its back
    yy = -4.5 + 1.15 * k
    for x in ((-0.75, 0.75) if k % 2 == 0 else (0.0,)):
        if -3.0 < yy < -0.5 and x == 0.0:
            continue  # the tank sits there
        c = Vector((x, yy, 4.1 - 0.06 * abs(yy)))
        o = tube("Plate", [c - Vector((0, 0.2, 0.05)), c + Vector((0, 0.15, 0.15)), c + Vector((0, 0.45, 0.2))], [0.42, 0.36, 0.05], sides=6)
        P = verts_np(o)
        rel = P - np.array(c)
        rel[:, 2] *= 0.35
        set_verts(o, np.array(c) + rel)
        plates.append(o)
beads = []
for k, (col, r0, sag) in enumerate((("P", 1.0, 0.9), ("G", 1.1, 1.2), ("Y", 0.95, 1.5))):
    pts, rad = [], []
    for i in range(19):
        a = math.pi * i / 18
        pts.append((math.cos(a) * (r0 + 0.1), -5.6 - 0.25 * k, 4.2 - math.sin(a) * sag - 0.1))
        rad.append(0.11 if i % 2 == 0 else 0.07)
    beads.append((tube("Beads" + col, pts, rad, sides=6), col))
tick("parts")

if MODE == "preview":
    for o in [body, jaw, shell]:
        select_only(o)
        bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "mardi_shape_34.png"), (0, -1, 2.5), 34)
    preview(os.path.join(OUT, "mardi_shape_head.png"), (0, -8.5, 4.8), 10, direction=(-0.6, -1, 0.35))
    sys.exit(0)

body_lo = duplicate(body, NAME)
remesh(body, 0.045)
remesh(body_lo, 0.14, smooth_iters=2, smooth_factor=0.4)
jaw_lo = duplicate(jaw, "MardiJawLo")
remesh(jaw, 0.035)
remesh(jaw_lo, 0.1, smooth_iters=1, smooth_factor=0.4)
shell_lo = duplicate(shell, "MardiShellLo")
remesh(shell, 0.035)
remesh(shell_lo, 0.09, smooth_iters=1, smooth_factor=0.4)
tick("remesh")

# skin bumps: beaded scales are in the detail recipe; here folds on the neck and a keel down the tail
P = verts_np(body)
N = normals_np(body)
x, y, z = P[:, 0], P[:, 1], P[:, 2]
folds = smooth(-4.4, -4.8, y) * smooth(-7.2, -6.8, y) * np.sin(y * 9.0 + 0.6 * noise3(P, 0.8)) ** 2
keel = smooth(0.12, 0.0, np.abs(x)) * smooth(3.5, 5.0, y) * smooth(0.3, 0.7, N[:, 2])
displace(body, -0.035 * folds + 0.08 * keel + 0.01 * noise3(P, 4.0))
tick("detail")

# ================================================================== colour
OLIVE = srgb((58, 60, 40))
DARK = srgb((30, 32, 24))
SPOT = srgb((196, 172, 90))
BELLY = srgb((200, 188, 132))


def lizard(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    nz = N[:, 2]
    n1 = noise3(P, 0.5, octaves=3)
    c = mix(OLIVE, DARK, np.clip(0.5 + n1, 0, 1) * 0.7)
    # Nile monitor: bands of yellow-cream spots across the back and the tail, fine yellow lines on the head
    band = smooth(0.4, 0.8, np.sin(y * 1.25 + 0.6 * n1))
    spots = smooth(0.32, 0.5, noise3(P + 2.0, 3.2)) * band * smooth(-0.3, 0.2, nz)
    c = mix(c, SPOT, spots * 0.85)
    head = smooth(-6.8, -7.4, y)
    lines = smooth(0.82, 0.95, np.sin(x * 9 + y * 3 + 2 * noise3(P, 1.5))) * head
    c = mix(c, SPOT * 0.9, lines * 0.6)
    c = mix(c, BELLY, smooth(-0.3, -0.7, nz + 0.15 * n1))
    c = mix(c, srgb((70, 60, 46)), smooth(0.9, 0.3, z) * 0.5)  # muddy feet
    c = c * (1 + 0.06 * noise3(P, 6.0)[:, None])
    rough = 0.55 + 0.1 * n1 - 0.12 * head
    return np.clip(c, 0, 1), np.clip(rough, 0.3, 1)


col, rough = lizard(body)
paint(body, "Col", col)
paint(body, "Rough", np.repeat(rough[:, None], 3, 1))
jc, jr = lizard(jaw)
Pj, Nj = verts_np(jaw), normals_np(jaw)
mouth = smooth(0.3, 0.6, Nj[:, 2]) * smooth(4.05, 4.15, Pj[:, 2])
jc = mix(jc, srgb((150, 96, 100)), mouth)
paint(jaw, "Col", jc)
paint(jaw, "Rough", np.repeat(np.where(mouth > 0.5, 0.3, jr)[:, None], 3, 1))
for o in (body, jaw):
    attr_float(o, "ScaleMix", np.clip(0.4 + 0.6 * smooth(-0.2, -0.6, normals_np(o)[:, 2]), 0, 1))
    set_detail(o, "scales", big=11.0, fine=26.0, crease_dark=0.5, sheen=0.06, grime=(0.02, 0.02, 0.012), bump=0.9, dist=0.02)
his = [body, jaw]
# the paper dragon head: green paint, gold trim, a red mouth line, wet and cracked, the paint peeling to grey paper
Ps, Ns = verts_np(shell), normals_np(shell)
n1 = noise3(Ps, 1.5, octaves=3)
sc = mix(np.tile(srgb((44, 132, 70)), (len(Ps), 1)), srgb((24, 96, 58)), np.clip(0.5 + n1, 0, 1))
gold = smooth(5.7, 5.95, Ps[:, 2] + 0.1 * n1) * smooth(-9.6, -9.2, Ps[:, 1])
sc = mix(sc, srgb((214, 168, 52)), gold)
for xx in (1, -1):  # painted eyes: white, yellow iris, black slit
    d = np.linalg.norm(Ps - np.array([0.75 * xx, -9.0, 5.75]), axis=1)
    fwd = (Ps - np.array([0.75 * xx, -9.0, 5.75]))
    face = (fwd @ np.array([0.45 * xx, -1, 0.2])) / np.maximum(d, 1e-3)
    sc = mix(sc, srgb((236, 230, 210)), smooth(0.3, 0.45, face) * smooth(0.58, 0.48, d))
    sc = mix(sc, srgb((230, 190, 40)), smooth(0.7, 0.78, face) * smooth(0.58, 0.48, d))
    sc = mix(sc, srgb((20, 18, 16)), smooth(0.9, 0.93, face) * smooth(0.58, 0.48, d))
lip = smooth(4.55, 4.7, Ps[:, 2]) * smooth(4.9, 4.75, Ps[:, 2]) * smooth(-8.6, -9.0, Ps[:, 1])
sc = mix(sc, srgb((170, 36, 40)), lip)
peel = smooth(0.35, 0.5, noise3(Ps + 3.0, 2.2, octaves=2))
sc = mix(sc, srgb((150, 146, 132)), peel * 0.85)
sc = mix(sc, srgb((50, 66, 40)), smooth(0.2, 0.6, noise3(Ps + 7.0, 4.0)) * 0.3)  # algae streaks
paint(shell, "Col", np.clip(sc, 0, 1))
paint(shell, "Rough", np.repeat(np.clip(0.5 - 0.2 * gold + 0.25 * peel, 0, 1)[:, None], 3, 1))
attr_float(shell, "Wet", np.full(len(Ps), 0.6))
set_detail(shell, "shell", gran=60.0, pits=20.0, blot=5.0, wet=0.15, bump=0.6, dist=0.01)
his.append(shell)


def flat(objs, rgb, r, kind=None, var=0.12, scale=8.0, **kp):
    out = []
    for o in objs:
        hh = hi_copy(o, 1)
        paint_flat(hh, rgb, r, var=var, scale=scale)
        if kind:
            if kind == "wood":
                attr_float(hh, "Wet", np.full(len(hh.data.vertices), 0.7))
            set_detail(hh, kind, **kp)
        his.append(hh)
        out.append(hh)
    return out


flat(toes, (40, 40, 30), 0.5)
flat(teeth, (210, 200, 178), 0.45)
flat([tongue] + forks, (70, 60, 76), 0.3)
for i, (c, sx) in enumerate(EYES):
    hh = hi_copy(eyes[i], 2)
    eye_paint(hh, c, (0.8 * sx, -0.6, 0.2), iris=(150, 110, 40), ring=(90, 60, 24), sclera=(50, 40, 26), iris_cos=0.3, pupil_cos=0.8)
    his.append(hh)
flat(horns, (220, 176, 60), 0.35, "shell", gran=80.0, pits=30.0, blot=6.0)
flat(frills, (40, 120, 66), 0.5, "shell", gran=90.0, pits=30.0, blot=6.0)
flat(fangs, (236, 232, 214), 0.5)
flat(crown, (226, 182, 60), 0.3)
flat([deck], (96, 46, 120), 0.55, "wood", along=1, bump=0.6)   # purple painted plywood
flat([trim], (214, 170, 60), 0.3)
flat(wheels, (40, 38, 36), 0.7)
flat(fringe, (226, 186, 70), 0.25, var=0.3, scale=20.0)       # gold tinsel fringe
flat([tank], (226, 226, 218), 0.45, "iron", rust=0.35)         # a white propane tank, rusty at the seams
flat(straps + [hose], (30, 30, 30), 0.6)
flat([valve], (180, 150, 70), 0.3)
flat([smoke, nozzle], (34, 34, 36), 0.5, "iron", rust=0.2)
flat(plates, (232, 190, 70), 0.22, var=0.35, scale=30.0)       # glitter gold plates
for o, colk in beads:
    flat([o], {"P": (120, 40, 150), "G": (40, 150, 60), "Y": (230, 190, 40)}[colk], 0.15)
tick("paint")

decimate(body_lo, 6200)
decimate(jaw_lo, 700)
decimate(shell_lo, 1500)
arm = armature(NAME, BONES)
toe_lo = join(toes, "MardiToes")
body_all = join([body_lo, toe_lo], NAME)
skin_auto(body_all, arm, exclude=("Root", "Jaw", "Shell"))
float_lo = join([deck, trim] + wheels + fringe, "MardiFloat")
skin_auto(float_lo, arm, exclude=("Root", "Jaw", "Shell", "Neck", "Head", "Tail2", "Tail3", "Tail4", "Tail5",
                                   "Leg_FL_Lower", "Leg_FR_Lower", "Leg_BL_Lower", "Leg_BR_Lower",
                                   "Leg_FL_Foot", "Leg_FR_Foot", "Leg_BL_Foot", "Leg_BR_Foot"))
back_lo = join([tank, valve, smoke, nozzle] + straps + plates, "MardiBack")
skin_auto(back_lo, arm, exclude=("Root", "Jaw", "Shell", "Head", "Tail2", "Tail3", "Tail4", "Tail5",
                                  "Leg_FL_Upper", "Leg_FR_Upper", "Leg_BL_Upper", "Leg_BR_Upper",
                                  "Leg_FL_Lower", "Leg_FR_Lower", "Leg_BL_Lower", "Leg_BR_Lower",
                                  "Leg_FL_Foot", "Leg_FR_Foot", "Leg_BL_Foot", "Leg_BR_Foot"))
rigid = [(jaw_lo, "Jaw"), (join([tongue] + forks, "MardiTongue"), "Jaw"), (join(teeth, "MardiTeeth"), "Head"),
         (eyes[0], "Head"), (eyes[1], "Head"), (join([shell_lo] + horns + frills + fangs + crown, "MardiShellAll"), "Shell"),
         (join([hose] + [o for o, _ in beads], "MardiHose"), "Neck")]
for o, bn in rigid:
    skin_rigid(o, arm, bn)
    select_only(o)
    bpy.ops.object.shade_smooth()
lo = join([body_all, float_lo, back_lo] + [o for o, _ in rigid], NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.003)
scale_uv_islands(lo, lambda c: c.y < -6.5 and c.z > 3.5, 1.6)  # head + paper head get more pixels
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 2048, ext=0.1, ray=0.2)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "BigMardi.json"), NAME, [lo], BONES,
               dict(version="realism-6", script="art/blender/scripts/real/bigmardi.py (+ rlib.py, rdetail.py)",
                    unweighted_verts=bad, texture=TEX, size_studs=[round(v, 2) for v in lo.dimensions]))
for hh in his:
    hh.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "mardi_lo_34.png"), (0, -1, 2.5), 34)
preview(os.path.join(OUT, "mardi_lo_head.png"), (0, -8.5, 4.8), 10, direction=(-0.6, -1, 0.35))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "BigMardiReal.blend"), compress=True)
tick("done")
