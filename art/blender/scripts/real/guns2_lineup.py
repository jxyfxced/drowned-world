# Line-up picture of the uploaded guns2 set (Pistol, Shotgun, Rifle, Blorp Blaster body + Idle head + eyeballs) with
# their real PBR maps, for the boss's phone. Reads the same FBX/PNG files that were uploaded.
#   blender -b --factory-startup --python guns2_lineup.py -- <guns2 dir, e.g. SunnyBayUploads/guns2/v7> <out.png>
import sys, os, json, math
import bpy

argv = sys.argv[sys.argv.index("--") + 1:]
DIR, OUT = argv[0], argv[1]
INFO = json.load(open(os.path.join(DIR, "guns2.json")))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def material(base):
    m = bpy.data.materials.new(os.path.basename(base))
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes.get("Principled BSDF")
    c = nt.nodes.new("ShaderNodeTexImage"); c.image = bpy.data.images.load(base + "_Color.png")
    n = nt.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(base + "_Normal.png")
    n.image.colorspace_settings.name = "Non-Color"
    r = nt.nodes.new("ShaderNodeTexImage"); r.image = bpy.data.images.load(base + "_Rough.png")
    r.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(c.outputs["Color"], bs.inputs["Base Color"])
    nt.links.new(r.outputs["Color"], bs.inputs["Roughness"])
    nt.links.new(n.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
    return m


def load(name, parent, at=(0, 0, 0), scale=1.0):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(DIR, name + ".fbx"), axis_forward="Z", axis_up="Y")
    mat = material(os.path.join(DIR, name))
    for o in set(bpy.data.objects) - before:
        if o.type == "MESH":
            o.data.materials.clear()
            o.data.materials.append(mat)
            o.location = at
            o.scale = (scale,) * 3
            o.parent = parent


def gun(name, x, z, rot_deg, extra=None):
    e = bpy.data.objects.new(name + "_rig", None)
    sc.collection.objects.link(e)
    load(name, e)
    if extra:
        extra(e)
    e.rotation_euler = (0, 0, math.radians(rot_deg))
    e.location = (x, 0, z)


def blaster_head(e):
    load("AlienBlaster_Head_Idle", e)
    for (rx, ry, rz), rad in INFO["AlienBlaster_Head_Idle"]["eye_at"]:
        load("AlienBlaster_Eye", e, at=(-rx, rz, ry), scale=rad / 0.1)  # Roblox (x, y, z) -> Blender (-x, z, y)


# barrels point right (+X), the blaster turns its face to the camera
gun("ScopedRifle", -0.3, 2.9, 90)
gun("PumpShotgun", -0.3, 1.5, 90)
gun("Pistol", -2.0, -0.8, 90)
gun("AlienBlaster", 1.6, -1.6, 205, blaster_head)

cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
sc.collection.objects.link(cam)
cam.data.type = "ORTHO"
cam.data.ortho_scale = 8.6
cam.location = (0, -20, 0.75)
cam.rotation_euler = (math.radians(90), 0, 0)
sc.camera = cam
for rot, power in (((math.radians(50), 0, math.radians(-30)), 4.0), ((math.radians(70), 0, math.radians(140)), 1.5)):
    s = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    s.data.energy = power
    s.rotation_euler = rot
    sc.collection.objects.link(s)
w = bpy.data.worlds.new("W")
sc.world = w
w.use_nodes = True
bg = w.node_tree.nodes.get("Background")
bg.inputs["Color"].default_value = (0.55, 0.75, 0.95, 1)
bg.inputs["Strength"].default_value = 0.9
sc.render.engine = "BLENDER_EEVEE"
sc.view_settings.view_transform = "Standard"
sc.render.resolution_x, sc.render.resolution_y = 1600, 1200
sc.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("LINEUP", OUT)
