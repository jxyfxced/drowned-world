# Big Red, the fire-station octopus (update boss, Station 1; story.md "The update bosses"). HELD behind
# Config.UPDATE_BOSSES. A giant Pacific red octopus: a baggy mantle, big eyes with bar pupils, eight arms that taper and
# curl. 3D textures (rdeep): skin papillae and wrinkles, rows of real cupped suckers under every arm (ring rim +
# hollow), slimy wet roughness, red-to-cream countershading, a dented brass hose nozzle caught on one arm (metal).
#   blender -b --factory-startup --python art/blender/scripts/real/bigred.py -- <out_dir> <repo_root>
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
NAME = "BigRed"
os.makedirs(OUT, exist_ok=True)
reset()

BONES = [("Root", None, (0, 0, 0), (0, 0, 1)), ("Head", "Root", (0, 1.0, 5.0), (0, 2.0, 10.0))]
ARMS = []
for i in range(8):
    a = (i + 0.5) / 8 * 2 * math.pi
    d = Vector((math.sin(a), -math.cos(a), 0))
    pts = [Vector((0, 0, 3.0)) + d * 1.6]
    for k in range(1, 6):
        r = 1.6 + k * 2.2
        curl = k * 0.18 * (1 if i % 2 else -1)
        dd = Vector((math.sin(a + curl), -math.cos(a + curl), 0))
        pts.append(Vector((0, 0, max(0.5, 3.0 - k * 0.7))) + dd * r + Vector((0, 0, (0.8 if k == 5 else 0))))
    ARMS.append(pts)
    prev = "Head"
    for k in range(3):
        n = "Arm%d_%d" % (i + 1, k + 1)
        BONES.append((n, prev, tuple(pts[k * 2]), tuple(pts[k * 2 + 2] if k * 2 + 2 < len(pts) else pts[-1])))
        prev = n

m = Meta("RedBody", res=0.045)
m.ell((0, 1.4, 7.0), (2.8, 3.2, 3.8), rot=(-0.4, 0, 0))   # mantle, baggy, tipped back
m.ell((0, -0.3, 4.2), (2.6, 2.4, 1.9))                     # head
for x in (1, -1):
    m.ball((1.9 * x, -1.0, 5.0), 0.9)                       # eye bulges
for pts in ARMS:
    m.limb([tuple(p) for p in pts], [1.15, 0.95, 0.75, 0.55, 0.35, 0.14], step=0.1)
body = m.to_mesh("RedBodyMB")
eyes = [uv_sphere("Eye%d" % i, (2.3 * x, -1.5, 5.15), 0.62, (14, 10)) for i, x in enumerate((1, -1))]
p0 = ARMS[2][3]
bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.45, radius2=0.25, depth=1.6, location=tuple(p0 + Vector((0, 0, 0.9))))
nozzle = bpy.context.active_object
nozzle.name = "RedNozzle"
tick("parts")


def skin(P, N):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    under = smooth(-0.1, -0.6, N[:, 2]) * smooth(4.5, 2.5, z)   # the underside of the arms
    pap, cr = pebbles(P, 3.5, 0.06, seed=1.0)                     # papillae bumps
    wr = 0.012 * np.sin(z * 14.0 + 3 * noise3(P, 0.8)) * smooth(5.0, 8.0, z)  # mantle wrinkles
    # suckers: two staggered rows under the arms, a raised rim with a hollow cup
    f1, _, sid = worley(P, 2.4, rand=0.35, seed=8.0)
    rim = smooth(0.3, 0.22, np.abs(f1 - 0.3)) * smooth(0.0, 0.4, 1 - f1)
    cup = smooth(0.2, 0.05, f1)
    suck = under * (0.09 * rim - 0.08 * cup)
    h = (1 - under) * (pap + wr) + suck
    n1 = noise3(P, 0.8, octaves=3)
    col = mix(np.tile(srgb((190, 52, 40)), (len(P), 1)), srgb((140, 30, 30)), np.clip(0.5 + n1, 0, 1))
    col = col * (1 - 0.35 * cr)[:, None]
    col = mix(col, srgb((236, 196, 170)), under * 0.85)
    col = mix(col, srgb((250, 226, 206)), under * rim * 0.6)
    col = mix(col, srgb((150, 70, 230)), smooth(0.35, 0.6, noise3(P + 5, 1.3)) * 0.25)  # faint Hollow mottling
    rough = 0.18 + 0.12 * cr + 0.15 * under * cup
    return h, col, rough, None


def eye(P, N):
    c = P - np.array([0, -1.5, 5.15])
    side = np.abs(c[:, 2])
    col = np.tile(srgb((210, 170, 60)), (len(P), 1))
    col = mix(col, srgb((12, 8, 14)), smooth(0.2, 0.12, side) * smooth(-0.2, -0.45, c[:, 1]))  # bar pupil
    return np.zeros(len(P)), col, np.full(len(P), 0.04), None


def brass(P, N):
    r, pit = rust(P, 8.0)
    col = mix(np.tile(srgb((200, 160, 80)), (len(P), 1)), srgb((60, 110, 90)), r * 0.8)  # brass with green patina
    h = -0.015 * pit + 0.01 * np.sin(P[:, 2] * 40)
    return h, col, 0.3 + 0.45 * r, 1.0 - 0.7 * r


parts = [dict(obj=body, fn=skin, tris=12500), dict(obj=eyes[0], fn=eye, tris=200, bone="Head"),
         dict(obj=eyes[1], fn=eye, tris=200, bone="Head"), dict(obj=nozzle, fn=brass, tris=80, bone="Arm3_2")]
finish(NAME, OUT, REPO, parts, BONES, deep_vox=0.025, close=((1.5, -3.0, 3.5), 8.0, (-0.6, -0.8, 0.3)))
