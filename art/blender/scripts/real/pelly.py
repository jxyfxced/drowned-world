# Pelly, the giant brown pelican (update boss, Batiste Shrimp Docks; story.md "The update bosses"). HELD behind
# Config.UPDATE_BOSSES. 3D textures (rdeep): overlapping feather rows with shafts, keratin ridges on the beak, a
# wrinkled skin pouch, scaly feet; grey-brown body with silver edges, white head, yellow crown, chestnut nape.
#   blender -b --factory-startup --python art/blender/scripts/real/pelly.py -- <out_dir> <repo_root>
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
NAME = "Pelly"
os.makedirs(OUT, exist_ok=True)
reset()

BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 1)),
    ("Body", "Root", (0, 1.5, 4.2), (0, -1.5, 4.6)),
    ("Neck", "Body", (0, -2.2, 5.0), (0, -2.8, 7.6)),
    ("Head", "Neck", (0, -2.8, 7.6), (0, -3.8, 8.2)),
    ("Jaw", "Head", (0, -3.6, 7.9), (0, -8.6, 7.2)),
    ("WingL", "Body", (1.6, -0.8, 5.0), (4.5, 0.6, 5.0)),
    ("WingR", "Body", (-1.6, -0.8, 5.0), (-4.5, 0.6, 5.0)),
    ("LegL", "Body", (0.9, 0.4, 3.0), (1.0, 0.2, 0.2)),
    ("LegR", "Body", (-0.9, 0.4, 3.0), (-1.0, 0.2, 0.2)),
]

b = Meta("PellyBody", res=0.04)
b.ell((0, 0.3, 4.4), (2.3, 3.6, 2.0))          # body
b.ell((0, -1.8, 4.6), (1.9, 1.5, 1.8))         # chest
b.ell((0, 3.6, 4.6), (1.0, 1.4, 0.5))          # tail
b.limb([(0, -2.2, 5.2), (0, -2.9, 6.3), (0, -2.6, 7.2), (0, -3.0, 7.8)], [0.9, 0.7, 0.62, 0.7], step=0.08)  # S neck
b.ell((0, -3.4, 8.0), (0.85, 1.1, 0.8))        # head
for x in (1, -1):
    b.ell((1.9 * x, 0.6, 4.9), (0.7, 3.4, 1.2), rot=(0, 0.25 * x, 0))  # folded wings along the sides
body = b.to_mesh("PellyBodyMB")

k = Meta("PellyBeak", res=0.03)
k.limb([(0, -4.0, 8.0), (0, -6.2, 7.8), (0, -8.6, 7.4)], [0.42, 0.34, 0.2], step=0.06)  # upper bill
k.ell((0, -8.7, 7.32), (0.2, 0.25, 0.16))       # hooked tip
beak = k.to_mesh("PellyBeakMB")
j = Meta("PellyPouch", res=0.03)
j.limb([(0, -4.0, 7.6), (0, -6.0, 7.4), (0, -8.3, 7.1)], [0.36, 0.3, 0.16], step=0.06)
j.ell((0, -5.8, 6.7), (0.55, 1.9, 0.75))        # the pouch, full of shrimp
pouch = j.to_mesh("PellyPouchMB")
legs = []
for x in (1, -1):
    legs.append(tube("Leg", [Vector((0.9 * x, 0.4, 3.0)), Vector((1.0 * x, 0.3, 1.4)), Vector((1.0 * x, 0.2, 0.25))], [0.32, 0.22, 0.2], sides=8))
    for a in (-30, 0, 30):
        d = Vector((math.sin(math.radians(a)), -math.cos(math.radians(a)), 0))
        r0 = Vector((1.0 * x, 0.2, 0.12))
        legs.append(tube("Toe", [r0, r0 + d * 0.6, r0 + d * 1.1], [0.14, 0.11, 0.05], sides=6))
legs = [join(legs, "PellyLegs")]
eyes = [uv_sphere("Eye%d" % i, (0.62 * x, -3.6, 8.25), 0.16, (12, 8)) for i, x in enumerate((1, -1))]
tick("parts")

BROWN = srgb((96, 88, 80))
SILVER = srgb((176, 172, 162))
WHITE = srgb((236, 232, 218))
YELLOW = srgb((236, 206, 120))
CHEST = srgb((120, 70, 46))


def feathers(P, N):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    head = smooth(-2.6, -3.0, y) * smooth(6.8, 7.4, z)
    neck = smooth(-1.6, -2.2, y) * smooth(5.2, 6.0, z) * (1 - head)
    # shingled feather rows: each row overlaps the one behind it (height rises toward the back edge), staggered
    sc = np.where(head + neck > 0.3, 9.0, 4.0)
    v = y * sc
    row = np.floor(v)
    u = (x * sc * 0.8 + (row % 2) * 0.5) + z * sc * 0.5
    fu = u % 1.0 - 0.5
    fv = v % 1.0
    feather = smooth(0.5, 0.3, np.abs(fu)) * fv
    edge = smooth(0.9, 1.0, fv) + smooth(0.48, 0.5, np.abs(fu))
    shaft = smooth(0.05, 0.0, np.abs(fu)) * fv
    barbs = 0.004 * noise3(P * np.array([30, 6, 30]), 1.0)
    h = 0.035 * feather - 0.012 * edge + 0.008 * shaft + barbs
    h *= np.where(head > 0.5, 0.5, 1.0)
    n1 = noise3(P, 0.7, octaves=3)
    col = mix(np.tile(BROWN, (len(P), 1)), SILVER, np.clip(feather * 0.6 + 0.2 * n1, 0, 1) * (1 - head - neck).clip(0, 1))
    col = mix(col, WHITE, np.clip(head + smooth(5.4, 6.6, z) * smooth(-1.5, -2.2, y) * 0.8, 0, 1))
    col = mix(col, YELLOW, head * smooth(8.3, 8.7, z))
    col = mix(col, CHEST, neck * smooth(0.0, -0.4, N[:, 1] * -1 + 0.0) * 0.0 + neck * smooth(0.2, -0.6, N[:, 1]) * 0.8)
    col = col * (1 - 0.4 * np.clip(edge, 0, 1)[:, None])
    rough = 0.72 - 0.1 * shaft + 0.08 * n1
    return h, col, rough, None


def keratin(P, N):
    y = P[:, 1]
    ridge = 0.012 * np.sin(y * 18.0 + 2 * noise3(P, 2.0)) + 0.006 * noise3(P, 25.0)
    col = mix(np.tile(srgb((150, 146, 136)), (len(P), 1)), srgb((230, 150, 70)), smooth(-7.8, -8.6, y))
    return ridge, col, 0.42 + 0.1 * noise3(P, 8.0), None


def pouch_skin(P, N):
    y = P[:, 1]
    w = np.sin(y * 22.0 + 4.0 * noise3(P, 1.5)) * 0.5 + 0.5
    h = 0.02 * w ** 3 + 0.004 * noise3(P, 40.0)
    col = mix(np.tile(srgb((96, 70, 56)), (len(P), 1)), srgb((150, 80, 60)), smooth(6.9, 6.3, P[:, 2]))
    col = col * (1 - 0.3 * (1 - w))[:, None]
    return h, col, 0.28 + 0.2 * (1 - w), None


def feet(P, N):
    h, cr = pebbles(P, 22.0, 0.012)
    return h, np.tile(srgb((48, 48, 44)), (len(P), 1)) * (1 - 0.4 * cr)[:, None], 0.5 + 0.0 * h, None


def eye(P, N):
    c = np.tile(srgb((220, 210, 190)), (len(P), 1))
    front = smooth(0.05, 0.12, np.abs(P[:, 0]) - 0.62 + 0.0)
    c = mix(c, srgb((150, 70, 230)), smooth(0.6, 0.75, np.abs(P[:, 0])) * 0.0 + 0.6)  # Hollow-purple iris
    return np.zeros(len(P)), c, np.full(len(P), 0.05), None


parts = [dict(obj=body, fn=feathers, tris=7500), dict(obj=beak, fn=keratin, tris=900, bone="Head"),
         dict(obj=pouch, fn=pouch_skin, tris=1100, bone="Jaw"), dict(obj=legs[0], fn=feet, tris=900),
         dict(obj=eyes[0], fn=eye, tris=120, bone="Head"), dict(obj=eyes[1], fn=eye, tris=120, bone="Head")]
finish(NAME, OUT, REPO, parts, BONES, deep_vox=0.02, close=((0, -5.0, 7.6), 6.5, (-0.8, -0.6, 0.3)))
