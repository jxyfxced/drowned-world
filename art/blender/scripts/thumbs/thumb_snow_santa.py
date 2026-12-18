# 2K (2560x1440) Pure Blender 5.3 Cycles thumbnail for [SNOW BIOME] 100 Days in Sunny Bay
# Uses the actual in-game RadiationSanta.fbx + PBR maps, Fin.fbx (+ Baby Sharks), and alien_gun.fbx.
# Run:
#   "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup --python art/blender/scripts/thumbs/thumb_snow_santa.py -- <out_path> [preview|final]
import bpy
import math
import os
import random
import sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_PATH = argv[0] if len(argv) > 0 else r"C:\Users\glory\Documents\SunnyBayUploads\thumbs3\thumb_snow_santa_2k.png"
QUALITY = argv[1] if len(argv) > 1 else "final"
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

    if QUALITY == "preview":
        scene.cycles.samples = 24
        scene.render.resolution_x = 1280
        scene.render.resolution_y = 720
    else:
        scene.cycles.samples = 48
        scene.render.resolution_x = 2560
        scene.render.resolution_y = 1440

    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.use_denoising = True
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    scene.view_settings.exposure = 0.15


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


def make_ocean_mat():
    m = bpy.data.materials.new("IcyOcean")
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (0.02, 0.12, 0.22, 1.0)
    bs.inputs["Roughness"].default_value = 0.12
    bs.inputs["Metallic"].default_value = 0.15
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 18.0
    noise.inputs["Detail"].default_value = 6.0
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.35
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bs.inputs["Normal"])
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
    return [o for o in bpy.data.objects if o not in before]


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


def normalize_root(objs, target_height, loc=(0, 0, 0), rot_xyz=(0.0, 0.0, 0.0)):
    bpy.context.view_layer.update()
    mn, mx = bounds_of(objs)
    h = max(0.001, mx.z - mn.z)
    scale = target_height / h
    root = bpy.data.objects.new("Root_" + (objs[0].name if objs else "FBX"), None)
    bpy.context.scene.collection.objects.link(root)
    for o in objs:
        if o.parent is None:
            o.parent = root
    root.scale = (scale, scale, scale)
    root.rotation_euler = rot_xyz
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
    m_box = make_mat("PresBox", box_col, rough=0.3)
    m_rib = make_mat("PresRib", rib_col, rough=0.15, emit=rib_col, emit_str=1.4)
    add_cube("Present", (loc[0], loc[1], loc[2] + sz * 0.5), (sz * 0.5, sz * 0.5, sz * 0.45), (0, 0, yaw), m_box)
    add_cube("RibX", (loc[0], loc[1], loc[2] + sz * 0.5), (sz * 0.53, sz * 0.12, sz * 0.47), (0, 0, yaw), m_rib)
    add_cube("RibY", (loc[0], loc[1], loc[2] + sz * 0.5), (sz * 0.12, sz * 0.53, sz * 0.47), (0, 0, yaw), m_rib)


def add_pine(loc, scale=1.0):
    m_trunk = make_mat("Trunk", (0.22, 0.13, 0.07), rough=0.85)
    m_pine = make_mat("Pine", (0.04, 0.20, 0.09), rough=0.75)
    m_snow = make_mat("Snow", (0.86, 0.94, 1.0), rough=0.5)
    orb_cols = [(1.0, 0.12, 0.12), (1.0, 0.72, 0.08), (0.05, 0.82, 1.0), (0.2, 1.0, 0.18)]
    add_cyl("Trunk", (loc[0], loc[1], loc[2] + 1.2 * scale), 0.32 * scale, 2.4 * scale, mat=m_trunk, verts=12)
    for t in range(3):
        r = (2.2 - t * 0.5) * scale
        z = loc[2] + (2.2 + t * 1.45) * scale
        bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=r, radius2=0.15 * scale, depth=1.9 * scale, location=(loc[0], loc[1], z))
        c = bpy.context.active_object
        c.data.materials.append(m_pine)
        bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=r * 0.88, radius2=0.12 * scale, depth=0.6 * scale, location=(loc[0], loc[1], z + 0.72 * scale))
        s = bpy.context.active_object
        s.data.materials.append(m_snow)
        for k in range(3):
            ang = t * 1.1 + k * 2.1
            ox = loc[0] + math.cos(ang) * r * 0.72
            oy = loc[1] + math.sin(ang) * r * 0.72
            col = orb_cols[(t + k) % len(orb_cols)]
            m_orb = make_mat(f"Orb_{t}_{k}", col, rough=0.1, emit=col, emit_str=1.6)
            bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.18 * scale, location=(ox, oy, z - 0.35 * scale))
            bpy.context.active_object.data.materials.append(m_orb)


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
    ramp.color_ramp.elements[0].color = (0.008, 0.035, 0.075, 1.0)
    e1 = ramp.color_ramp.elements.new(0.28)
    e1.color = (0.02, 0.16, 0.24, 1.0)
    e2 = ramp.color_ramp.elements.new(0.52)
    e2.color = (0.04, 0.26, 0.22, 1.0)
    ramp.color_ramp.elements[-1].position = 0.85
    ramp.color_ramp.elements[-1].color = (0.005, 0.015, 0.045, 1.0)
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 1.15


def setup_lights():
    # Cold icy key light from upper-left
    bpy.ops.object.light_add(type="AREA", location=(-8, -10, 12))
    key = bpy.context.active_object
    key.data.energy = 1500
    key.data.size = 5.0
    key.data.color = (0.78, 0.92, 1.0)
    key.rotation_euler = (math.radians(52), 0, math.radians(-38))

    # Dramatic warm-red/orange rim light from back-right
    bpy.ops.object.light_add(type="AREA", location=(9, 6, 8))
    rim = bpy.context.active_object
    rim.data.energy = 2200
    rim.data.size = 4.5
    rim.data.color = (1.0, 0.45, 0.22)
    rim.rotation_euler = (math.radians(65), 0, math.radians(135))

    # Aurora/cyan rim light from back-left
    bpy.ops.object.light_add(type="AREA", location=(-9, 7, 9))
    rim2 = bpy.context.active_object
    rim2.data.energy = 1600
    rim2.data.size = 5.0
    rim2.data.color = (0.2, 1.0, 0.72)
    rim2.rotation_euler = (math.radians(65), 0, math.radians(-135))

    # Toxic green underglow on Radiation Santa
    bpy.ops.object.light_add(type="POINT", location=(2.2, 0.2, 1.0))
    rad = bpy.context.active_object
    rad.data.energy = 520
    rad.data.shadow_soft_size = 1.2
    rad.data.color = (0.3, 1.0, 0.18)

    # Cyan blaster muzzle & chest impact light
    bpy.ops.object.light_add(type="POINT", location=(-2.0, -6.4, 2.0))
    blaster_l = bpy.context.active_object
    blaster_l.data.energy = 450
    blaster_l.data.shadow_soft_size = 0.5
    blaster_l.data.color = (0.2, 0.95, 1.0)

    bpy.ops.object.light_add(type="POINT", location=(0.2, 1.0, 3.3))
    hit_l = bpy.context.active_object
    hit_l.data.energy = 600
    hit_l.data.shadow_soft_size = 0.8
    hit_l.data.color = (0.25, 0.95, 1.0)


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
        glare.threshold = 0.8
        glare.size = 7
    except Exception:
        pass
    nt.links.new(rl.outputs["Image"], glare.inputs["Image"])
    nt.links.new(glare.outputs["Image"], comp.inputs["Image"])


def build():
    set_cycles()
    setup_world()

    # Glacier island surrounded by dark choppy icy ocean
    m_snow = make_mat("SnowFloor", (0.82, 0.91, 1.0), rough=0.58)
    m_ice = make_mat("Ice", (0.32, 0.78, 0.98), rough=0.10, emit=(0.1, 0.45, 0.65), emit_str=0.35)
    m_ocean = make_ocean_mat()
    add_cyl("Glacier", (0.6, 2.8, -0.45), 6.2, 1.0, mat=m_snow, verts=40)
    add_cyl("IceRim", (0.6, 2.8, -0.72), 7.2, 0.65, mat=m_ice, verts=40)
    bpy.ops.mesh.primitive_plane_add(size=180, location=(0, 0, -0.95))
    ocean = bpy.context.active_object
    ocean.data.materials.append(m_ocean)

    # Iceberg spikes in background
    for sx, sy, h, rz in [(-8.5, 11, 8.5, 0.3), (-4.2, 13, 10.5, -0.2), (6.8, 11.5, 9.2, 0.4), (10.5, 9.5, 7.0, -0.35)]:
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=2.1, radius2=0.12, depth=h, location=(sx, sy, h * 0.42))
        sp = bpy.context.active_object
        sp.rotation_euler = (math.radians(8), math.radians(-6), rz)
        sp.data.materials.append(m_ice)

    # Frosted pine trees with glowing ornaments
    add_pine((-5.8, 6.2, 0.0), 1.2)
    add_pine((6.2, 5.8, 0.0), 1.25)

    # Radiation Santa (actual in-game FBX + PBR)
    santa_objs = import_fbx(os.path.join(SANTA_DIR, "RadiationSanta.fbx"))
    santa_mat = make_pbr_santa(SANTA_DIR)
    for o in santa_objs:
        if o.type == "MESH":
            o.data.materials.clear()
            o.data.materials.append(santa_mat)
    normalize_root(
        santa_objs,
        target_height=6.6,
        loc=(0.6, 2.2, 0.0),
        rot_xyz=(math.radians(5), 0.0, math.radians(-14)),
    )

    # Toxic green pool & glowing Christmas presents on the glacier
    m_rad = make_mat("RadPool", (0.18, 0.95, 0.12), rough=0.12, emit=(0.2, 1.0, 0.12), emit_str=2.0)
    add_cyl("ToxicPool", (3.2, 1.0, 0.04), 2.1, 0.05, mat=m_rad, verts=32)
    add_present((-2.2, 0.2, 0.0), 1.25, 0.35, (0.85, 0.14, 0.16), (0.98, 0.82, 0.22))
    add_present((3.6, -0.4, 0.0), 1.2, -0.4, (0.14, 0.65, 0.28), (0.3, 1.0, 0.2))
    add_present((-3.8, 2.4, 0.0), 1.45, 0.7, (0.18, 0.55, 0.92), (0.95, 0.95, 0.98))

    # Fin + 2 Baby Sharks leaping out of the icy water in foreground left & right!
    if os.path.exists(FIN_FBX):
        fin_objs = import_fbx(FIN_FBX)
        normalize_root(
            fin_objs,
            target_height=2.8,
            loc=(5.4, -3.8, -0.65),
            rot_xyz=(math.radians(-14), math.radians(-8), math.radians(-125)),
        )
        for bx, by, brot in [(-5.4, -1.8, -35), (-4.0, -4.4, -55)]:
            baby_objs = import_fbx(FIN_FBX)
            normalize_root(
                baby_objs,
                target_height=1.45,
                loc=(bx, by, -0.7),
                rot_xyz=(math.radians(-14), 0.0, math.radians(brot)),
            )

    # Blorp Blaster (actual alien_gun.fbx) in lower-left foreground + starburst muzzle flash + cyan beam!
    muzzle = Vector((-1.95, -6.2, 1.95))
    if os.path.exists(GUN_FBX):
        gun_objs = import_fbx(GUN_FBX)
        normalize_root(
            gun_objs,
            target_height=1.15,
            loc=(-2.9, -7.8, 1.2),
            rot_xyz=(math.radians(-10), math.radians(8), math.radians(142)),
        )

    m_beam = make_mat("BlorpBeam", (0.0, 0.85, 1.0), rough=0.05, emit=(0.0, 0.88, 1.0), emit_str=4.5)
    target_pt = Vector((0.4, 1.4, 3.2))
    mid = (muzzle + target_pt) * 0.5
    vec = target_pt - muzzle
    rot_q = vec.to_track_quat("Z", "Y").to_euler()
    add_cyl("CyanBeam", mid, 0.075, vec.length, rot=rot_q, mat=m_beam, verts=16)

    # Starburst muzzle flash & chest impact core
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=10, radius=0.16, location=muzzle)
    bpy.context.active_object.data.materials.append(m_beam)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=10, radius=0.22, location=target_pt)
    bpy.context.active_object.data.materials.append(m_beam)
    for r_ang in range(6):
        ray_rot = (math.radians(r_ang * 30), math.radians(45), math.radians(r_ang * 60))
        add_cyl(f"MuzzleRay_{r_ang}", muzzle, 0.02, 0.75, rot=ray_rot, mat=m_beam, verts=8)
        add_cyl(f"ImpactRay_{r_ang}", target_pt, 0.025, 1.0, rot=ray_rot, mat=m_beam, verts=8)

    # Falling snow particles
    rng = random.Random(42)
    m_flake = make_mat("Flake", (0.95, 0.98, 1.0), rough=0.3, emit=(0.85, 0.95, 1.0), emit_str=1.5)
    for _ in range(75):
        fx = rng.uniform(-8.5, 8.5)
        fy = rng.uniform(-6.5, 6.0)
        fz = rng.uniform(0.5, 7.8)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rng.uniform(0.03, 0.075), location=(fx, fy, fz))
        bpy.context.active_object.data.materials.append(m_flake)

    setup_lights()
    setup_compositor()

    # Hero 2K Camera
    bpy.ops.object.camera_add(location=(-0.5, -12.8, 3.3))
    cam = bpy.context.active_object
    cam.data.lens = 26
    cam.data.dof.use_dof = True
    cam.data.dof.focus_distance = 14.5
    cam.data.dof.aperture_fstop = 6.3
    direction = Vector((0.3, 1.5, 2.7)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    scene.render.filepath = OUT_PATH
    bpy.ops.render.render(write_still=True)
    print(f"[thumb] Rendered pure Blender thumbnail ({QUALITY}) to {OUT_PATH}")


if __name__ == "__main__":
    build()
