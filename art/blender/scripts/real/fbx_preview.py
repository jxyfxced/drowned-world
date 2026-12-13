# Preview pictures of an exported FBX with its PBR maps (realism-6: when the bake's own preview step can't get a GPU).
#   RLIB_CYCLES=1 blender -b --factory-startup --python fbx_preview.py -- <fbx> <maps_base> <out_png_prefix> <tx,ty,tz> <dist> [angry_png]
# maps_base: <base>_Color.png / _Normal.png / _Rough.png (Color may carry alpha: cut out). Shots: 3/4, head-on, angry.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rlib import *

argv = sys.argv[sys.argv.index("--") + 1:]
FBX, BASE, OUTP = argv[0], argv[1], argv[2]
T = tuple(float(v) for v in argv[3].split(","))
D = float(argv[4])
ANGRY = argv[5] if len(argv) > 5 else None
reset()
bpy.ops.import_scene.fbx(filepath=FBX)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]


def material(color_path):
    m = bpy.data.materials.new("P")
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes.get("Principled BSDF")
    t1 = nt.nodes.new("ShaderNodeTexImage")
    t1.image = bpy.data.images.load(color_path)
    t2 = nt.nodes.new("ShaderNodeTexImage")
    t2.image = bpy.data.images.load(BASE + "_Normal.png")
    t2.image.colorspace_settings.name = "Non-Color"
    t3 = nt.nodes.new("ShaderNodeTexImage")
    t3.image = bpy.data.images.load(BASE + "_Rough.png")
    t3.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t1.outputs["Color"], bs.inputs["Base Color"])
    nt.links.new(t1.outputs["Alpha"], bs.inputs["Alpha"])
    nt.links.new(t2.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
    nt.links.new(t3.outputs["Color"], bs.inputs["Roughness"])
    return m


mat = material(BASE + "_Color.png")
for o in meshes:
    o.data.materials.clear()
    o.data.materials.append(mat)
lo_z = min((o.matrix_world @ Vector(c)).z for o in meshes for c in o.bound_box)
for o in meshes:
    o.location.z -= lo_z
preview(OUTP + "_34.png", T, D)
preview(OUTP + "_front.png", T, D * 0.55, direction=(-0.35, -1, 0.15))
if ANGRY:
    am = material(ANGRY)
    for o in meshes:
        o.data.materials.clear()
        o.data.materials.append(am)
    preview(OUTP + "_angry.png", T, D * 0.55, direction=(-0.35, -1, 0.15))
