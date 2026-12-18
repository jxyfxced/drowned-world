# 2K (2560x1440) Blender 5.3 Cycles thumbnail for [SNOW BIOME] 100 Days in Sunny Bay
# Uses the actual in-game RadiationSanta.fbx + PBR maps, Fin.fbx (+ Baby Sharks), and alien_gun.fbx.
# Run:
#   "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup --python art/blender/scripts/thumbs/thumb_snow_santa.py -- <out_path>
import bpy
import math
import os
import random
import sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_PATH = argv[0] if len(argv) > 0 else r"C:\Users\glory\Documents\SunnyBayUploads\thumbs3\thumb_snow_santa_2k.png"
os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)

REPO = r"C:\Users\glory\Downloads\drowned-world\drowned-world"
SANTA_DIR = os.path.join(REPO, "art", "blender", "exports", "RadiationSanta")
FIN_FBX = r"C:\Users\glory\Documents\SunnyBayUploads\Fin.fbx"
GUN_FBX = os.path.join(REPO, "art", "blender", "scripts", "real", "alien_gun.fbx")

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def set_cycles():
    scene.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for dev_type in ("OPTIX", "CUDA", "HIP", "ONEAPI"):
        try:
            prefs.compute_device_type = dev_type
            prefs.get_devices()
            gpus = [d for d in prefs.devices if d.type != "CPU"]
            if gpus:
                for d in prefs.devices:
                    d.use = True
                scene.cycles.device = "GPU"
                print(f"[thumb] Using GPU ({dev_type}): {[d.name for d in gpus]}")
                break
        except Exception:
            pass
    else:
        scene.cycles.device = "CPU"
        print("[thumb] Using CPU Cycles")

    scene.cycles.samples = 96
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 2560
    scene.render.resolution_y = 1440
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    scene.view_settings.exposure = 0.25


def make_mat(name, col, rough=0.5, metal=0.0, emit=None, emit_str=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bs = m.node_tree.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (*col, 1.0)
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["Metallic"].default_value = metal
    if emit:
        bs.inputs["Emission Color"].default_value = (*emit, 1.0)
        bs.inputs["Emission Strength"].default_value = emit_str
    return m


def make_pbr_santa(base_dir):
    m = bpy.data.materials.new("RadiationSanta_PBR")
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]

    def load_tex(suffix, non_color=False):
        p = os.path.join(base_dir, f"RadiationSanta_{suffix}.png")
        if not os.path.exists(p):
            return None
        img = bpy.data.images.load(p)
        if non_color:
            img.colorspace_settings.name = "Non-Color"
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        return tex

    t_col = load_tex("Color")
    if t_col:
        nt.links.new(t_col.outputs["Color"], bs.inputs["Base Color"])
    t_met = load_tex("Metal", non_color=True)
    if t_met:
        nt.links.new(t_met.outputs["Color"], bs.inputs["Metallic"])
    t_rgh = load_tex("Rough", non_color=True)
    if t_rgh:
        nt.links.new(t_rgh.outputs["Color"], bs.inputs["Roughness"])
    t_nrm = load_tex("Normal", non_color=True)
    if t_nrm:
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(t_nrm.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
    return m


def import_fbx(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    objs = [o for o in bpy.data.objects if o not in before]
    return objs


def bounds_of(objs):
    pts = []
    for o in objs:
        if o.type == "MESH":
            for c in o.bound_box:
                pts.append(o.matrix_world @ Vector(c))
    if not pts:
        return Vector((0, 0, 0)), Vector((1, 1, 1))
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mn, mx


def normalize_root(objs, target_height, loc=(0, 0, 0), rot_z=0.0):
    bpy.context.view_layer.update()
    mn, mx = bounds_of(objs)
    h = max(0.001, mx.z - mn.z)
    scale = target_height / h
    cx = (mn.x + mx.x) * 0.5
    cy = (mn.y + mx.y) * 0.5
    cz = mn.z
    root = bpy.data.objects.new("Root_" + (objs[0].name if objs else "FBX"), None)
    bpy.context.scene.collection.objects.link(root)
    for o in objs:
        if o.parent is None:
            o.parent = root
    root.scale = (scale, scale, scale)
    root.rotation_euler = (0.0, 0.0, rot_z)
    bpy.context.view_layer.update()
    mn2, mx2 = bounds_of(objs)
    c2x = (mn2.x + mx2.x) * 0.5
    c2y = (mn2.y + mx2.y) * 0.5
    root.location = (loc[0] - c2x, loc[1] - c2y, loc[2] - mn2.z)
    bpy.context.view_layer.update()
    return root


def add_cube(name, loc, scale, rot=(0, 0, 0), mat=None):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    if mat:
        o.data.materials.append(mat)
    return o


def add_cyl(name, loc, radius, depth, rot=(0, 0, 0), mat=None, verts=32):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    if mat:
        o.data.materials.append(mat)
    return o


def add_present(loc, sz, yaw, box_col, rib_col):
    m_box = make_mat("PresBox", box_col, rough=0.35)
    m_rib = make_mat("PresRib", rib_col, rough=0.2, emit=rib_col, emit_str=1.6)
    add_cube("Present", (loc[0], loc[1], loc[2] + sz * 0.5), (sz * 0.5, sz * 0.5, sz * 0.45), (0, 0, yaw), m_box)
    add_cube("RibX", (loc[0], loc[1], loc[2] + sz * 0.5), (sz * 0.53, sz * 0.12, sz * 0.47), (0, 0, yaw), m_rib)
    add_cube("RibY", (loc[0], loc[1], loc[2] + sz * 0.5), (sz * 0.12, sz * 0.53, sz * 0.47), (0, 0, yaw), m_rib)


def add_pine(loc, scale=1.0):
    m_trunk = make_mat("Trunk", (0.24, 0.14, 0.08), rough=0.85)
    m_pine = make_mat("Pine", (0.06, 0.25, 0.11), rough=0.75)
    m_snow = make_mat("Snow", (0.88, 0.94, 1.0), rough=0.5)
    add_cyl("Trunk", (loc[0], loc[1], loc[2] + 1.2 * scale), 0.32 * scale, 2.4 * scale, mat=m_trunk, verts=12)
    for t in range(3):
        r = (2.2 - t * 0.5) * scale
        z = loc[2] + (2.2 + t * 1.45) * scale
        bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=r, radius2=0.15 * scale, depth=1.9 * scale, location=(loc[0], loc[1], z))
        c = bpy.context.active_object
        c.data.materials.append(m_pine)
        bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=r * 0.88, radius2=0.12 * scale, depth=0.6 * scale, location=(loc[0], loc[1], z + 0.72 * scale))
        s = bpy.context.active_object
        s.data.materials.append(m_snow)


def setup_world():
    w = bpy.data.worlds.new("FrostbiteWorld")
    scene.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.02, 0.09, 0.16, 1.0)
    e1 = ramp.color_ramp.elements.new(0.22)
    e1.color = (0.08, 0.28, 0.42, 1.0)
    ramp.color_ramp.elements[-1].position = 0.75
    ramp.color_ramp.elements[-1].color = (0.01, 0.03, 0.09, 1.0)
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 1.4


def setup_lights():
    # Cold moon/aurora key light
    bpy.ops.object.light_add(type="AREA", location=(-9, -11, 13))
    key = bpy.context.active_object
    key.data.energy = 1800
    key.data.size = 6.0
    key.data.color = (0.85, 0.94, 1.0)
    key.rotation_euler = (math.radians(52), 0, math.radians(-38))

    # Warm festive rim light from right
    bpy.ops.object.light_add(type="AREA", location=(10, 4, 8))
    rim = bpy.context.active_object
    rim.data.energy = 1400
    rim.data.size = 5.0
    rim.data.color = (1.0, 0.55, 0.3)
    rim.rotation_euler = (math.radians(65), 0, math.radians(125))

    # Toxic green underglow on Radiation Santa
    bpy.ops.object.light_add(type="POINT", location=(1.8, -1.8, 1.2))
    rad = bpy.context.active_object
    rad.data.energy = 420
    rad.data.shadow_soft_size = 1.4
    rad.data.color = (0.35, 1.0, 0.22)

    # Cyan blaster muzzle light
    bpy.ops.object.light_add(type="POINT", location=(-4.2, -5.8, 2.2))
    blaster_l = bpy.context.active_object
    blaster_l.data.energy = 380
    blaster_l.data.shadow_soft_size = 0.6
    blaster_l.data.color = (0.2, 0.95, 1.0)


def setup_compositor():
    scene.use_nodes = True
    try:
        nt = scene.node_tree
    except AttributeError:
        return
    if nt is None:
        return
    rl = nt.nodes.get("Render Layers")
    comp = nt.nodes.get("Composite")
    if not (rl and comp):
        return
    glare = nt.nodes.new("CompositorNodeGlare")
    glare.glare_type = "FOG_GLOW"
    glare.quality = "HIGH"
    try:
        glare.threshold = 0.9
        glare.size = 7
    except Exception:
        pass
    nt.links.new(rl.outputs["Image"], glare.inputs["Image"])
    nt.links.new(glare.outputs["Image"], comp.inputs["Image"])


def build():
    set_cycles()
    setup_world()

    # Glacier shelf + icy ocean
    m_snow = make_mat("SnowFloor", (0.86, 0.93, 1.0), rough=0.55)
    m_ice = make_mat("Ice", (0.45, 0.80, 0.98), rough=0.12)
    m_water = make_mat("Ocean", (0.04, 0.20, 0.34), rough=0.08)
    add_cyl("Glacier", (0.5, 1.5, -0.5), 11.0, 1.0, mat=m_snow, verts=48)
    add_cyl("IceRim", (0.5, 1.5, -0.7), 13.0, 0.7, mat=m_ice, verts=48)
    bpy.ops.mesh.primitive_plane_add(size=160, location=(0, 0, -1.0))
    ocean = bpy.context.active_object
    ocean.data.materials.append(m_water)

    # Glacier spikes in background
    for sx, sy, h, rz in [(-9, 10, 7.5, 0.3), (-5, 12, 9.0, -0.2), (7, 11, 8.2, 0.4), (11, 9, 6.5, -0.35)]:
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=2.2, radius2=0.15, depth=h, location=(sx, sy, h * 0.45))
        sp = bpy.context.active_object
        sp.rotation_euler = (math.radians(8), math.radians(-6), rz)
        sp.data.materials.append(m_ice)

    # Snow-capped pine trees flanking the boss
    add_pine((-7.2, 4.5, 0.0), 1.25)
    add_pine((7.5, 4.0, 0.0), 1.35)
    add_pine((-10.5, -1.0, 0.0), 1.05)

    # Radiation Santa (actual in-game FBX + PBR)
    santa_objs = import_fbx(os.path.join(SANTA_DIR, "RadiationSanta.fbx"))
    santa_mat = make_pbr_santa(SANTA_DIR)
    for o in santa_objs:
        if o.type == "MESH":
            o.data.materials.clear()
            o.data.materials.append(santa_mat)
    normalize_root(santa_objs, target_height=6.8, loc=(1.0, 1.5, 0.0), rot_z=math.radians(-18))

    # Toxic green pool & festive presents
    m_rad = make_mat("RadPool", (0.28, 1.0, 0.2), rough=0.15, emit=(0.3, 1.0, 0.2), emit_str=3.5)
    add_cyl("ToxicPool", (3.8, -0.2, 0.02), 2.4, 0.06, mat=m_rad, verts=32)
    add_present((-2.8, -1.8, 0.0), 1.4, 0.35, (0.85, 0.14, 0.16), (0.98, 0.82, 0.22))
    add_present((4.6, -2.0, 0.0), 1.3, -0.4, (0.14, 0.65, 0.28), (0.3, 1.0, 0.2))
    add_present((-5.0, 1.2, 0.0), 1.6, 0.7, (0.18, 0.55, 0.92), (0.95, 0.95, 0.98))

    # Fin + Baby Sharks in icy water foreground
    if os.path.exists(FIN_FBX):
        fin_objs = import_fbx(FIN_FBX)
        normalize_root(fin_objs, target_height=2.8, loc=(-5.8, -5.2, -0.95), rot_z=math.radians(38))
        for b_idx, (bx, by, brot) in enumerate([(6.4, -5.0, -32), (4.8, -6.5, -52)]):
            baby_objs = import_fbx(FIN_FBX)
            normalize_root(baby_objs, target_height=1.35, loc=(bx, by, -0.85), rot_z=math.radians(brot))

    # Blorp Blaster + cyan-turquoise beam shooting at Radiation Santa
    if os.path.exists(GUN_FBX):
        gun_objs = import_fbx(GUN_FBX)
        g_root = normalize_root(gun_objs, target_height=1.15, loc=(-4.8, -6.4, 1.65), rot_z=math.radians(-42))
        g_root.rotation_euler.x = math.radians(8)
    m_beam = make_mat("BlorpBeam", (0.2, 0.95, 1.0), rough=0.05, emit=(0.25, 0.98, 1.0), emit_str=9.0)
    p0 = Vector((-4.1, -5.7, 2.05))
    p1 = Vector((0.6, 1.0, 3.6))
    mid = (p0 + p1) * 0.5
    vec = p1 - p0
    rot_q = vec.to_track_quat("Z", "Y").to_euler()
    add_cyl("CyanBeam", mid, 0.14, vec.length, rot=rot_q, mat=m_beam, verts=16)

    # Falling snow particles
    rng = random.Random(42)
    m_flake = make_mat("Flake", (0.95, 0.98, 1.0), rough=0.3, emit=(0.85, 0.95, 1.0), emit_str=1.2)
    for i in range(65):
        fx = rng.uniform(-9.0, 9.0)
        fy = rng.uniform(-7.0, 6.0)
        fz = rng.uniform(0.6, 8.2)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rng.uniform(0.04, 0.09), location=(fx, fy, fz))
        fl = bpy.context.active_object
        fl.data.materials.append(m_flake)

    setup_lights()
    setup_compositor()

    # Hero 2K Camera
    bpy.ops.object.camera_add(location=(-1.4, -12.2, 3.7))
    cam = bpy.context.active_object
    cam.data.lens = 34
    cam.data.dof.use_dof = True
    cam.data.dof.focus_distance = 13.5
    cam.data.dof.aperture_fstop = 5.6
    direction = Vector((0.6, 1.2, 3.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    scene.render.filepath = OUT_PATH
    bpy.ops.render.render(write_still=True)
    print(f"[thumb] Rendered 2K thumbnail to {OUT_PATH}")


if __name__ == "__main__":
    build()
