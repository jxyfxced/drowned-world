# Cartzilla, the SuperMart cart mimic (update boss, SuperMart roof deck; story.md "The update bosses"). HELD behind
# Config.UPDATE_BOSSES. A Hollow mimic that copied the shopping carts: a heap of carts stuck together by purple goo, a
# red CART RETURN sign for a mouth, a glowing core. 3D textures (rdeep): real wire-mesh relief on every basket, chrome
# with rust pits and scratches (metal map), red plastic handles, slimy purple goo with bubbles.
#   blender -b --factory-startup --python art/blender/scripts/real/cartzilla.py -- <out_dir> <repo_root>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rlib
from rlib import *
import rdeep
from rdeep import *
import numpy as np
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
NAME = "Cartzilla"
os.makedirs(OUT, exist_ok=True)
reset()

BONES = [("Root", None, (0, 0, 0), (0, 0, 1)), ("Body", "Root", (0, 0, 3), (0, 0, 8)),
         ("Mouth", "Body", (0, -5.0, 5.0), (0, -6.5, 5.0))]

carts = []
carts_extra = []
rng = np.random.default_rng(7)
for i in range(12):
    a = i * 2.4
    r = (i % 4) * 2.0
    loc = Vector((math.cos(a) * r, math.sin(a) * r, 1.4 + (i // 3) * 2.3))
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=(0.3 * (i % 3), 0.2 * (i % 2), a))
    c = bpy.context.active_object
    c.scale = (3.2, 5.0, 2.4)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    for v in c.data.vertices:  # a cart basket: wider at the top, narrower at the front
        if v.co.z > 0:
            v.co.x *= 1.12
            v.co.y *= 1.08
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(c.data)
    bm.faces.ensure_lookup_table()
    top = max(bm.faces, key=lambda f: f.calc_center_median().z)
    bmesh.ops.delete(bm, geom=[top], context="FACES")  # an open basket you can see into
    bm.to_mesh(c.data)
    bm.free()
    sol = c.modifiers.new("Wall", "SOLIDIFY")
    sol.thickness = 0.18
    select_only(c)
    bpy.ops.object.modifier_apply(modifier=sol.name)
    for wx in (-1.3, 1.3):  # four little wheels under it
        for wy in (-2.0, 2.0):
            bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.32, depth=0.22, location=(wx, wy, -1.65), rotation=(0, math.pi / 2, 0))
            w = bpy.context.active_object
            w.parent = c
            carts_extra.append(w)
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.12, depth=3.4, location=(0, 2.9, 1.6), rotation=(0, math.pi / 2, 0))
    hb = bpy.context.active_object  # the push bar
    hb.parent = c
    carts_extra.append(hb)
    carts.append(c)
for w in carts_extra:
    mw = w.matrix_world.copy()
    w.parent = None
    w.matrix_world = mw
    select_only(w)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
carts = join(carts + carts_extra, "CartHeap")
g = Meta("CartGoo", res=0.05)
g.ell((0, 0, 4.6), (3.2, 3.2, 3.6))
for i in range(6):
    a = i * 1.1
    g.ball((math.cos(a) * 3.0, math.sin(a) * 3.0, 2.0 + i * 0.9), 1.0)
goo = g.to_mesh("CartGooMB")
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -5.4, 5.0))
sign = bpy.context.active_object
sign.scale = (6.5, 0.35, 2.6)
bpy.ops.object.transform_apply(scale=True)
sign.name = "CartSign"
handles = []
for i in range(5):
    a = i * 1.3
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.18, depth=3.4, location=(math.cos(a) * 4.2, math.sin(a) * 4.2, 3.0 + i * 1.4), rotation=(0, math.pi / 2, a))
    handles.append(bpy.context.active_object)
handles = join(handles, "CartHandles")
tick("parts")


def chrome(P, N):
    # wire mesh: a grid of round wires in the basket walls (real relief), frame tubes on the edges
    u = (P[:, 0] * 3.0 + P[:, 1] * 3.0) % 1.0
    v = (P[:, 2] * 3.0) % 1.0
    wire = np.maximum(smooth(0.18, 0.0, np.abs(u - 0.5)), smooth(0.18, 0.0, np.abs(v - 0.5)))
    r, pit = rust(P, 3.0)
    scratch = smooth(0.6, 0.9, np.abs(np.sin(P[:, 0] * 60 + 3 * noise3(P, 2.0))))
    h = 0.05 * wire - 0.035 * (1 - wire) - 0.01 * pit
    col = mix(np.tile(srgb((196, 198, 204)), (len(P), 1)), srgb((110, 58, 28)), r)
    col = col * (1 - 0.45 * (1 - wire))[:, None]  # the gaps read dark (you see into the heap)
    rough = 0.18 + 0.55 * r + 0.15 * scratch * (1 - r)
    return h, col, rough, (1.0 - 0.85 * r) * (0.6 + 0.4 * wire)


def goo_fn(P, N):
    f1, _, _ = worley(P, 3.0, seed=13.0)
    bub = smooth(0.25, 0.0, f1)
    h = 0.05 * bub + 0.02 * noise3(P, 2.0)
    col = mix(np.tile(srgb((110, 40, 170)), (len(P), 1)), srgb((200, 140, 255)), bub * 0.7)
    return h, col, 0.06 + 0.05 * bub, None


def sign_fn(P, N):
    r, pit = rust(P, 5.0)
    edge = smooth(0.85, 0.95, np.maximum(np.abs(P[:, 0]) / 3.25, np.abs(P[:, 2] - 5.0) / 1.3))
    letters = smooth(0.55, 0.65, np.abs(np.sin(P[:, 0] * 5.0)) * smooth(0.5, 0.3, np.abs(P[:, 2] - 5.0)))
    col = mix(np.tile(srgb((210, 36, 36)), (len(P), 1)), srgb((250, 248, 240)), letters * 0.9)
    col = mix(col, srgb((24, 18, 22)), smooth(0.0, -0.3, -N[:, 1] * -1) * 0.0 + edge * 0.3)
    col = mix(col, srgb((110, 58, 28)), r * 0.6)
    return 0.01 * letters - 0.012 * pit, col, 0.4 + 0.4 * r, 0.2 * (1 - r)


def plastic(P, N):
    return 0.004 * noise3(P, 30.0), np.tile(srgb((200, 40, 40)), (len(P), 1)), np.full(len(P), 0.35), None


parts = [dict(obj=carts, fn=chrome, tris=6000), dict(obj=goo, fn=goo_fn, tris=4500), dict(obj=sign, fn=sign_fn, tris=60, bone="Mouth"),
         dict(obj=handles, fn=plastic, tris=300)]
finish(NAME, OUT, REPO, parts, BONES, deep_vox=0.02, close=((0, -4.0, 5.0), 9.0, (-0.6, -0.8, 0.25)))
