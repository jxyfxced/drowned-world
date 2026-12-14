# The Keeper, old Walt changed by the cistern's Hollow water (update boss, Lighthouse; story.md "The update bosses").
# HELD behind Config.UPDATE_BOSSES. Kid-safe: a tall, thin, grey-green lighthouse keeper in a soaked navy pea coat and
# cap, white beard, lamp-like eyes, barnacles on the coat, an old brass storm lantern in one hand. 3D textures (rdeep):
# coat weave and deep cloth folds, brass buttons, barnacle clusters, wrinkled skin, beard strands, lantern brass with
# rust and patina (metal map), glass.
#   blender -b --factory-startup --python art/blender/scripts/real/keeper.py -- <out_dir> <repo_root>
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
NAME = "Keeper"
os.makedirs(OUT, exist_ok=True)
reset()

BONES = [("Root", None, (0, 0, 0), (0, 0, 1)), ("Hips", "Root", (0, 0, 5.2), (0, 0, 6.4)),
         ("Spine", "Hips", (0, 0, 6.4), (0, 0.2, 9.4)), ("Head", "Spine", (0, 0.1, 10.0), (0, 0, 11.8))]
for s, x in (("L", 1), ("R", -1)):
    BONES += [("ArmU" + s, "Spine", (1.5 * x, 0.1, 9.2), (2.1 * x, 0.1, 6.8)), ("ArmL" + s, "ArmU" + s, (2.1 * x, 0.1, 6.8), (2.4 * x, -0.3, 4.4)),
              ("LegU" + s, "Hips", (0.6 * x, 0, 5.2), (0.7 * x, 0, 2.7)), ("LegL" + s, "LegU" + s, (0.7 * x, 0, 2.7), (0.7 * x, 0, 0.2))]

c = Meta("KeeperCoat", res=0.035)
c.ell((0, 0, 7.9), (1.25, 0.8, 1.7))           # chest + coat
c.ell((0, 0, 9.3), (0.38, 0.38, 0.5))          # neck / collar
c.ell((0, 0, 5.9), (1.3, 0.9, 1.05))           # coat skirt
c.ell((0, -0.1, 4.9), (1.15, 0.8, 0.45))       # the coat hem flares
for x in (1, -1):
    c.limb([(1.25 * x, 0.1, 9.1), (1.9 * x, 0.1, 6.8), (2.3 * x, -0.3, 4.6)], [0.4, 0.33, 0.28], step=0.06)
    c.limb([(0.55 * x, 0, 5.2), (0.62 * x, 0, 2.7), (0.65 * x, 0, 0.6)], [0.42, 0.33, 0.28], step=0.06)
    c.ell((0.7 * x, -0.25, 0.3), (0.38, 0.7, 0.3))  # boots
    c.ell((2.35 * x, -0.4, 4.35), (0.24, 0.28, 0.3))  # hands
coat = c.to_mesh("KeeperCoatMB")
h = Meta("KeeperHead", res=0.025)
h.ell((0, 0, 10.6), (0.62, 0.68, 0.85))
h.ell((0, -0.25, 10.0), (0.55, 0.5, 0.5))      # beard
h.ell((0, -0.62, 10.7), (0.13, 0.22, 0.26))    # a big kind nose
h.ell((0, -0.5, 11.0), (0.5, 0.18, 0.1))       # brow
for x in (1, -1):
    h.ell((0.62 * x, 0, 10.65), (0.1, 0.18, 0.24))  # ears
    h.ell((0.32 * x, -0.42, 10.45), (0.2, 0.16, 0.16))  # cheeks
head = h.to_mesh("KeeperHeadMB")
bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.72, depth=0.5, location=(0, 0.05, 11.5))
cap = bpy.context.active_object
cap.name = "KeeperCap"
lantern = []
bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.42, depth=0.9, location=(2.5, -0.5, 3.4))
lantern.append(bpy.context.active_object)
bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.5, depth=0.4, location=(2.5, -0.5, 4.05))
lantern.append(bpy.context.active_object)
bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.5, depth=0.12, location=(2.5, -0.5, 2.9))
lantern.append(bpy.context.active_object)
lantern = join(lantern, "KeeperLantern")
eyes = [uv_sphere("Eye%d" % i, (0.24 * x, -0.6, 10.75), 0.11, (10, 8)) for i, x in enumerate((1, -1))]
tick("parts")


def coat_fn(P, N):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    weave = 0.004 * (np.sin(x * 90) * np.sin(z * 90))
    folds = 0.04 * np.sin(z * 5.0 + 2.5 * noise3(P, 0.6)) * smooth(0.0, 0.6, np.abs(N[:, 0])) \
        + 0.03 * np.sin(x * 9.0 + 2 * noise3(P, 0.9)) * smooth(6.6, 4.8, z)
    hb, crust = barnacles(P, N, smooth(0.35, 0.6, noise3(P + 2, 0.9, octaves=2)) * smooth(3.0, 5.0, z), scale=9.0, h=0.06)
    btn = smooth(0.12, 0.06, np.hypot(x, (z - 8.2) % 0.9 - 0.45)) * smooth(-0.4, -0.9, N[:, 1]) * smooth(5.2, 6.0, z) * smooth(9.4, 9.0, z)
    boots = smooth(1.0, 0.7, z)
    h = folds + weave + hb + 0.03 * btn
    col = mix(np.tile(srgb((40, 54, 76)), (len(P), 1)), srgb((28, 36, 50)), np.clip(0.5 + noise3(P, 1.2), 0, 1))
    col = mix(col, srgb((50, 46, 40)), boots)
    col = mix(col, srgb((70, 100, 70)), smooth(0.3, 0.6, noise3(P + 9, 1.5)) * 0.35)  # green damp / algae stains
    col = mix(col, srgb((200, 160, 80)), btn)
    col = mix(col, srgb((200, 194, 176)), crust * 0.95)
    rough = 0.75 - 0.35 * btn + 0.15 * crust - 0.2 * smooth(4.0, 2.0, z)  # soaked hem shinier
    return h, col, rough, btn


def head_fn(P, N):
    z = P[:, 2]
    beard = smooth(10.2, 9.8, z) * smooth(-0.1, -0.4, P[:, 1])
    strands = 0.012 * np.sin(P[:, 0] * 70 + 3 * noise3(P, 3.0)) * beard
    wr = (0.005 * noise3(P, 22.0, octaves=2) + 0.004 * np.sin(z * 40 + 3 * noise3(P, 2.0)) * smooth(10.9, 11.2, z)) * (1 - beard)  # pores + forehead lines
    col = mix(np.tile(srgb((128, 150, 132)), (len(P), 1)), srgb((228, 228, 220)), beard)  # grey-green skin, white beard
    return strands + wr, col, 0.55 - 0.1 * beard, None


def cap_fn(P, N):
    return 0.004 * np.sin(P[:, 0] * 80), np.tile(srgb((26, 30, 44)), (len(P), 1)), np.full(len(P), 0.7), None


def lantern_fn(P, N):
    r, pit = rust(P, 6.0)
    glass = smooth(0.2, 0.1, np.abs(P[:, 2] - 3.4))
    col = mix(np.tile(srgb((196, 150, 70)), (len(P), 1)), srgb((60, 104, 88)), r * 0.7)
    col = mix(col, srgb((190, 130, 255)), glass * 0.9)
    return -0.012 * pit, col, 0.3 + 0.45 * r - 0.2 * glass, (1.0 - 0.7 * r) * (1 - glass)


def eye_fn(P, N):
    return np.zeros(len(P)), np.tile(srgb((220, 170, 255)), (len(P), 1)), np.full(len(P), 0.05), None


parts = [dict(obj=coat, fn=coat_fn, tris=7000), dict(obj=head, fn=head_fn, tris=2600, bone="Head"), dict(obj=cap, fn=cap_fn, tris=120, bone="Head"),
         dict(obj=lantern, fn=lantern_fn, tris=200, bone="ArmLL"), dict(obj=eyes[0], fn=eye_fn, tris=80, bone="Head"),
         dict(obj=eyes[1], fn=eye_fn, tris=80, bone="Head")]
finish(NAME, OUT, REPO, parts, BONES, deep_vox=0.014, close=((0.5, -0.5, 9.5), 4.5, (-0.6, -0.8, 0.2)))
