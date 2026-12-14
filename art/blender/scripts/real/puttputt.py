# Putt-Putt, the alligator snapping turtle wearing the mini-golf windmill (update boss, Gator Golf; story.md "The update
# bosses"). HELD behind Config.UPDATE_BOSSES. 3D textures (rdeep): three keeled rows of shell scutes with growth rings,
# algae and barnacles, tubercled skin, a hooked beak, the windmill's painted planks with wood grain and peeling paint,
# a rusty iron axle (metal map). Sails are on their own bone (they spin).
#   blender -b --factory-startup --python art/blender/scripts/real/puttputt.py -- <out_dir> <repo_root>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rlib
from rlib import *
import rdeep
from rdeep import *
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
NAME = "PuttPutt"
os.makedirs(OUT, exist_ok=True)
reset()

BONES = [("Root", None, (0, 0, 0), (0, 0, 1)), ("Body", "Root", (0, 2, 3), (0, -2, 3)),
         ("Head", "Body", (0, -5, 2.6), (0, -8, 2.4)), ("Jaw", "Head", (0, -5.6, 2.0), (0, -8.4, 1.8)),
         ("Sails", "Body", (0, -2.4, 13.0), (0, -3.4, 13.0)), ("Tail", "Body", (0, 6, 2), (0, 9, 1.4))]
for s, x in (("L", 1), ("R", -1)):
    BONES += [("LegF" + s, "Body", (4.5 * x, -3, 2), (6.5 * x, -3.6, 0.3)), ("LegB" + s, "Body", (4.5 * x, 3, 2), (6.5 * x, 3.6, 0.3))]

sh = Meta("PuttShell", res=0.05)
sh.ell((0, 0, 3.2), (6.2, 7.2, 3.2))
sh.ell((0, 0, 1.6), (6.4, 7.0, 1.2))
shell = sh.to_mesh("PuttShellMB")
bd = Meta("PuttBody", res=0.04)
bd.ell((0, -5.6, 2.4), (2.0, 2.6, 1.6))       # huge head
bd.ell((0, -4.0, 2.2), (1.6, 1.6, 1.2))       # neck
for x in (1, -1):
    bd.limb([(4.5 * x, -3, 2), (6.0 * x, -3.4, 1.0), (6.5 * x, -3.6, 0.3)], [1.0, 0.8, 0.7], step=0.1)
    bd.limb([(4.5 * x, 3, 2), (6.0 * x, 3.4, 1.0), (6.5 * x, 3.6, 0.3)], [1.1, 0.85, 0.75], step=0.1)
bd.limb([(0, 6, 2), (0, 7.5, 1.7), (0, 9, 1.3)], [0.9, 0.6, 0.25], step=0.08)
skinm = bd.to_mesh("PuttBodyMB")
jw = Meta("PuttJaw", res=0.035)
jw.ell((0, -6.4, 1.5), (1.7, 2.2, 0.7))
jaw = jw.to_mesh("PuttJawMB")
# the windmill: a tapered wooden tower on the shell, a little roof, an iron axle and four lattice sails
mill = []
bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=2.6, depth=7, location=(0, 0, 9.2))
t = bpy.context.active_object
t.data.vertices.foreach_set("co", np.array([v.co[:] for v in t.data.vertices]).ravel())
for v in t.data.vertices:
    if v.co.z > 0:
        v.co.x *= 0.7
        v.co.y *= 0.7
mill.append(t)
bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=2.4, depth=2.6, location=(0, 0, 14.0))
mill.append(bpy.context.active_object)
mill = join(mill, "PuttMill")
bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.35, depth=2.4, location=(0, -2.4, 13.0), rotation=(math.pi / 2, 0, 0))
axle = bpy.context.active_object
axle.name = "PuttAxle"
sails = []
for i in range(4):
    a = i * math.pi / 2
    bpy.ops.mesh.primitive_cube_add(size=1, location=(math.sin(a) * 3.4, -3.4, 13.0 + math.cos(a) * 3.4), rotation=(0, a, 0))
    s = bpy.context.active_object
    s.scale = (1.3, 0.12, 5.6)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    sails.append(s)
sails = join(sails, "PuttSails")
eyes = [uv_sphere("Eye%d" % i, (1.2 * x, -6.6, 3.3), 0.3, (12, 8)) for i, x in enumerate((1, -1))]
tick("parts")


def shell_fn(P, N):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    top = smooth(0.0, 0.5, N[:, 2])
    # scutes: Voronoi plates, each with growth rings around its middle and a keel on the three middle rows
    f1, f2, sid = worley(P * np.array([1, 1, 1.5]), 0.42, rand=0.5, seed=4.0)
    e = f2 - f1
    groove = smooth(0.1, 0.0, e)
    rings = 0.5 + 0.5 * np.sin(f1 * 40.0)
    keel = (smooth(0.9, 0.0, ax) + smooth(0.6, 0.0, np.abs(ax - 3.2))) * top * smooth(0.6, 0.0, f1)
    hb, crust = barnacles(P, N, smooth(0.35, 0.6, noise3(P + 3, 0.5, octaves=2)) * top, scale=6.0, h=0.12)
    h = top * (0.05 * smooth(0.0, 0.35, e) - 0.06 * groove + 0.008 * rings) + 0.18 * keel + hb
    n1 = noise3(P, 0.6, octaves=3)
    col = mix(np.tile(srgb((86, 78, 58)), (len(P), 1)), srgb((60, 56, 40)), np.clip(0.5 + n1, 0, 1))
    col = col * (1 - 0.5 * groove)[:, None] * (0.9 + 0.1 * rings)[:, None]
    col = mix(col, srgb((70, 96, 44)), np.clip(groove + smooth(0.1, 0.5, noise3(P + 7, 1.4)), 0, 1) * top * 0.6)  # algae
    col = mix(col, srgb((198, 190, 170)), crust * 0.95)
    col = mix(col, srgb((120, 112, 90)), (1 - top) * 0.6)  # plastron
    rough = 0.6 + 0.25 * crust - 0.2 * (1 - top) * 0.0 + 0.1 * n1
    return h, col, rough, None


def skin_fn(P, N):
    h, cr = pebbles(P, 6.0, 0.05, seed=2.0)
    h2, cr2 = pebbles(P, 18.0, 0.015, seed=9.0)
    col = np.tile(srgb((92, 94, 72)), (len(P), 1)) * (1 - 0.45 * cr - 0.2 * cr2)[:, None]
    col = mix(col, srgb((140, 130, 100)), smooth(-0.2, -0.7, N[:, 2]) * 0.6)
    return h + h2, col, 0.45 + 0.2 * cr, None


def beak_fn(P, N):
    h = 0.01 * noise3(P, 20.0)
    col = np.tile(srgb((60, 56, 46)), (len(P), 1))
    mouth = smooth(0.2, 0.7, N[:, 2])
    col = mix(col, srgb((24, 18, 18)), mouth * 0.8)  # mouth inside mostly black
    return h, col, 0.35 + 0.0 * h, None


def wood_fn(P, N):
    z = P[:, 2]
    plank = (z * 2.5) % 1.0
    grain = 0.5 + 0.5 * np.sin(P[:, 0] * 30 + P[:, 1] * 30 + 6 * noise3(P * np.array([0.5, 0.5, 6]), 1.0))
    peel = smooth(0.15, 0.35, noise3(P + 11, 1.2, octaves=3))
    h = -0.03 * smooth(0.05, 0.0, plank) - 0.03 * smooth(0.95, 1.0, plank) + 0.006 * grain - 0.012 * peel
    paint_c = np.where((np.floor(z * 2.5) % 2 == 0)[:, None], srgb((210, 60, 50)), srgb((240, 232, 214)))
    col = mix(paint_c, srgb((120, 92, 64)) * (0.8 + 0.2 * grain)[:, None], peel)
    col = mix(col, srgb((80, 70, 40)), smooth(9.5, 7.0, z) * 0.5)  # waterline dirt
    return h, col, 0.55 + 0.3 * peel, None


def iron_fn(P, N):
    r, pit = rust(P, 4.0)
    col = mix(np.tile(srgb((120, 120, 118)), (len(P), 1)), srgb((120, 60, 28)), r)
    return -0.01 * pit, col, 0.35 + 0.5 * r, 1.0 - 0.8 * r


def sail_fn(P, N):
    lat = np.maximum(smooth(0.06, 0.0, np.abs((P[:, 0] * 2.2) % 1.0 - 0.5) - 0.44), smooth(0.06, 0.0, np.abs((P[:, 2] * 1.2) % 1.0 - 0.5) - 0.44))
    h = 0.03 * lat
    col = mix(np.tile(srgb((236, 228, 210)), (len(P), 1)), srgb((150, 110, 70)), lat)
    return h, col, 0.6 + 0.0 * h, None


def eye_fn(P, N):
    return np.zeros(len(P)), np.tile(srgb((150, 70, 230)), (len(P), 1)), np.full(len(P), 0.05), None


parts = [dict(obj=shell, fn=shell_fn, tris=5200), dict(obj=skinm, fn=skin_fn, tris=4200), dict(obj=jaw, fn=beak_fn, tris=700, bone="Jaw"),
         dict(obj=mill, fn=wood_fn, tris=500, bone="Body"), dict(obj=axle, fn=iron_fn, tris=60, bone="Sails"),
         dict(obj=sails, fn=sail_fn, tris=200, bone="Sails"), dict(obj=eyes[0], fn=eye_fn, tris=120, bone="Head"),
         dict(obj=eyes[1], fn=eye_fn, tris=120, bone="Head")]
finish(NAME, OUT, REPO, parts, BONES, deep_vox=0.025, close=((0, -4.0, 4.0), 9.0, (-0.8, -0.7, 0.45)))
