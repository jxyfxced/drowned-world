# Raft defenses salvaged from Sunny Bay (a/city-defense, A-AI 2026-12-14; boss: "a water cannon... like what is that?
# This is a city theme base... find something that will be good with our game theme"). Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/deck_defense.py -- <out_dir>
# DeckPump.fbx     - a portable fire-department pump (Sunny Bay Fire Dept): red engine box on a black skid plate, roll
#                    bar, chrome gauge, pull-start, a coiled canvas hose on a reel at the side, a swivel post on top.
#                    The brass nozzle is NOT in the mesh: the game keeps it as a part and turns it to aim (DeckDefense).
# FlareLauncher.fbx - a marine flare mortar (boats carry these): a steel base plate bolted down, a leaning orange tube
#                    on a hinge with a brace, a red end cap, a small grey ammo box. No writing on either.
# One 256 px colour palette (flat swatches, no Cycles bake): <Kind>_Color.png. Units = studs, Z up, front = -Y,
# base at z = 0. Outputs also deck_defense.json (sizes, tris).
import sys, os, json, math
import bpy, bmesh
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
os.makedirs(OUT, exist_ok=True)

PAL = {
    "red": (200, 30, 30), "darkred": (130, 18, 18), "black": (28, 28, 30), "chrome": (205, 210, 215),
    "brass": (215, 165, 60), "hose": (225, 205, 160), "steel": (120, 126, 132), "orange": (240, 110, 30),
    "white": (240, 240, 235), "gauge": (250, 250, 245), "rubber": (45, 45, 48), "yellow": (250, 200, 40),
}
NAMES = list(PAL)
CELL = 32
SIZE = 256


def palette_png(path):
    img = np.zeros((SIZE, SIZE, 4), dtype=np.float32)
    for i, n in enumerate(NAMES):
        cx, cy = (i % 8) * CELL, (i // 8) * CELL
        c = np.array(PAL[n] + (255,), dtype=np.float32) / 255.0
        img[cy:cy + CELL, cx:cx + CELL] = c
    im = bpy.data.images.new("pal", SIZE, SIZE, alpha=True)
    im.pixels = img[::-1].ravel()  # Blender rows go bottom-up
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()


def uv_of(name):
    i = NAMES.index(name)
    u = ((i % 8) * CELL + CELL / 2) / SIZE
    v = 1.0 - ((i // 8) * CELL + CELL / 2) / SIZE
    return u, v


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def finish(obj, color, bevel=0.06):
    if bevel > 0:
        m = obj.modifiers.new("b", "BEVEL")
        m.width = bevel
        m.segments = 2
        m.limit_method = "ANGLE"
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier="b")
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new()
    u, v = uv_of(color)
    for loop in me.uv_layers.active.data:
        loop.uv = (u, v)
    return obj


def box(size, at, color, rot=(0, 0, 0), bevel=0.06):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, color, bevel)


def cyl(r, depth, at, color, rot=(0, 0, 0), verts=16, bevel=0.03):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, location=at, rotation=rot, vertices=verts)
    return finish(bpy.context.active_object, color, bevel)


def torus(R, r, at, color, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=at, rotation=rot,
                                     major_segments=24, minor_segments=8)
    return finish(bpy.context.active_object, color, 0)


def export(name):
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    for p in o.data.polygons:
        p.use_smooth = False
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    mat = bpy.data.materials.new(name + "_Mat")
    o.data.materials.append(mat)
    dims = list(o.dimensions)
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, name + ".fbx"), use_selection=True, object_types={"MESH"},
                             global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
                             axis_forward="Z", axis_up="Y", bake_anim=False, mesh_smooth_type="FACE",
                             use_tspace=False, use_triangles=True)
    palette_png(os.path.join(OUT, name + "_Color.png"))
    return {"size": [round(d, 2) for d in (dims[0], dims[2], dims[1])], "tris": tris}  # Roblox X, Y(up), Z


info = {}
H = math.pi / 2

# ---------------------------------------------------------------- Deck Pump Hose (about 3.2 x 2.6 x 2.4 studs)
reset()
box((3.2, 2.4, 0.18), (0, 0, 0.09), "black", bevel=0.04)                    # skid plate
for x in (-1.45, 1.45):
    for y in (-1.05, 1.05):
        cyl(0.09, 0.08, (x, y, 0.2), "chrome", verts=8, bevel=0)             # bolts into the floor
box((2.2, 1.5, 1.2), (0, 0.1, 0.85), "red")                                 # engine / pump body
box((2.0, 1.3, 0.25), (0, 0.1, 1.55), "darkred")                            # top cover
box((0.7, 1.2, 0.7), (-1.25, 0.1, 0.6), "darkred")                          # pump volute end
cyl(0.32, 0.25, (-1.65, 0.1, 0.6), "chrome", rot=(0, H, 0))                  # intake cap
cyl(0.28, 0.06, (0.6, -0.66, 1.0), "chrome", rot=(H, 0, 0))                  # gauge rim
cyl(0.22, 0.03, (0.6, -0.7, 1.0), "gauge", rot=(H, 0, 0), bevel=0)           # gauge face
box((0.03, 0.02, 0.16), (0.6, -0.72, 1.04), "red", rot=(0, 0.6, 0), bevel=0)  # gauge needle
box((0.35, 0.12, 0.12), (-0.4, -0.7, 1.1), "black", bevel=0.02)             # pull-start handle
for x in (-1.15, 1.15):                                                      # roll bar
    cyl(0.07, 1.9, (x, -0.75, 1.0), "chrome", verts=10, bevel=0)
    cyl(0.07, 1.9, (x, 0.95, 1.0), "chrome", verts=10, bevel=0)
    cyl(0.07, 1.7, (x, 0.1, 1.95), "chrome", rot=(H, 0, 0), verts=10, bevel=0)
cyl(0.07, 2.3, (0, -0.75, 1.95), "chrome", rot=(0, H, 0), verts=10, bevel=0)
cyl(0.07, 2.3, (0, 0.95, 1.95), "chrome", rot=(0, H, 0), verts=10, bevel=0)
cyl(0.55, 0.12, (1.45, 0.1, 1.0), "red", rot=(0, H, 0))                     # hose reel sides
cyl(0.55, 0.12, (1.95, 0.1, 1.0), "red", rot=(0, H, 0))
for i in range(4):                                                           # coiled canvas hose
    torus(0.42 - i * 0.02, 0.07, (1.53 + i * 0.12, 0.1, 1.0), "hose", rot=(0, H, 0))
cyl(0.16, 0.5, (0, 0.1, 1.9), "steel")                                      # swivel post (nozzle sits on top)
cyl(0.26, 0.1, (0, 0.1, 2.18), "brass")                                     # swivel ring
info["DeckPump"] = export("DeckPump")

# ---------------------------------------------------------------- Flare Launcher (about 2 x 3 x 2 studs)
reset()
box((2.0, 2.0, 0.16), (0, 0, 0.08), "steel", bevel=0.04)                    # base plate
for x in (-0.85, 0.85):
    for y in (-0.85, 0.85):
        cyl(0.08, 0.08, (x, y, 0.2), "chrome", verts=8, bevel=0)             # bolts
box((0.5, 0.6, 0.5), (0, 0.2, 0.4), "black")                                # hinge block
cyl(0.09, 0.9, (0, 0.2, 0.55), "chrome", rot=(0, H, 0), verts=10, bevel=0)  # hinge pin
TILT = 0.35  # tube leans forward (toward -Y)
cyl(0.32, 2.6, (0, 0.2 - math.sin(TILT) * 1.3, 0.55 + math.cos(TILT) * 1.3), "orange", rot=(-TILT, 0, 0))
cyl(0.36, 0.2, (0, 0.2 - math.sin(TILT) * 2.55, 0.55 + math.cos(TILT) * 2.55), "black", rot=(-TILT, 0, 0))  # muzzle ring
cyl(0.36, 0.2, (0, 0.2 - math.sin(TILT) * 0.35, 0.55 + math.cos(TILT) * 0.35), "red", rot=(-TILT, 0, 0))   # breech cap
cyl(0.05, 1.5, (0, 0.75, 0.9), "chrome", rot=(-0.75, 0, 0), verts=8, bevel=0)  # brace
box((0.6, 0.45, 0.4), (0.62, 0.55, 0.36), "steel")                          # ammo box
box((0.62, 0.47, 0.06), (0.62, 0.55, 0.58), "red", bevel=0.01)              # its red lid
info["FlareLauncher"] = export("FlareLauncher")

with open(os.path.join(OUT, "deck_defense.json"), "w") as f:
    json.dump(info, f, indent=1)
print("[deck_defense]", info, flush=True)
