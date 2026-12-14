# Preview renders of heldpbr.py output (a/pbr-held): each <Name>.fbx with its 4 maps (colour, normal, roughness,
# metal) on a Principled BSDF, a soft sun + sky, 3/4 view framed on the mesh. One PNG per item for the before/after.
#   blender -b --factory-startup --python art/blender/scripts/real/heldpreview.py -- <dir_with_fbx> <out_dir> [Item,...]
import sys, os, math
import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = argv[0], argv[1]
ONLY = set(argv[2].split(",")) if len(argv) > 2 and argv[2] else None
os.makedirs(OUT, exist_ok=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = True
    sc.render.resolution_x = sc.render.resolution_y = 640
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.62, 0.7, 0.8, 1)  # flat light sky: soft fill, clean backdrop
    bg.inputs["Strength"].default_value = 0.7
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.5
    sun.data.angle = math.radians(8)
    sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
    sc.collection.objects.link(sun)
    return sc


def tex(nt, path, colour):
    n = nt.nodes.new("ShaderNodeTexImage")
    n.image = bpy.data.images.load(path)
    if not colour:
        n.image.colorspace_settings.name = "Non-Color"
    return n


def shoot(name):
    sc = reset()
    base = os.path.join(SRC, name)
    bpy.ops.import_scene.fbx(filepath=base + ".fbx")
    obs = [o for o in sc.objects if o.type == "MESH"]
    m = bpy.data.materials.new("P")
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    L = nt.links.new
    L(tex(nt, base + "_Color.png", True).outputs["Color"], bs.inputs["Base Color"])
    L(tex(nt, base + "_Rough.png", False).outputs["Color"], bs.inputs["Roughness"])
    L(tex(nt, base + "_Metal.png", False).outputs["Color"], bs.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    L(tex(nt, base + "_Normal.png", False).outputs["Color"], nm.inputs["Color"])
    L(nm.outputs["Normal"], bs.inputs["Normal"])
    for o in obs:
        o.data.materials.clear()
        o.data.materials.append(m)
    pts = [o.matrix_world @ Vector(c) for o in obs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    mid, size = (lo + hi) / 2, (hi - lo).length
    # ground disc just under the item, for a contact shadow
    bpy.ops.mesh.primitive_circle_add(vertices=48, radius=size * 3, fill_type="NGON", location=(0, 0, lo.z - 0.002))
    g = bpy.context.active_object
    gm = bpy.data.materials.new("G")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.42, 0.4, 0.37, 1)
    gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
    g.data.materials.append(gm)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.lens = 70
    sc.collection.objects.link(cam)
    sc.camera = cam
    d = Vector((-0.55, -1.0, 0.42)).normalized()
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    dg = bpy.context.evaluated_depsgraph_get()
    verts = [o.matrix_world @ v.co for o in obs for v in o.data.vertices]
    # full view, then a close-up of the top third (weapons stand business end up; worn things: their upper part)
    top = [v for v in verts if v.z > hi.z - (hi.z - lo.z) * 0.34]
    for suffix, pts_ in (("", verts), ("_close", top)):
        flat = [c for v in pts_ for c in v]
        loc, _ = cam.camera_fit_coords(dg, flat)
        cam.location = loc + d * size * 0.06
        sc.render.filepath = os.path.join(OUT, name + suffix + ".png")
        bpy.ops.render.render(write_still=True)
    print("SHOT", name, flush=True)


names = sorted(f[:-4] for f in os.listdir(SRC) if f.endswith(".fbx"))
for n in names:
    if ONLY is None or n in ONLY:
        shoot(n)
print("PREVIEW DONE")
