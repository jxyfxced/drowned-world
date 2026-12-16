"""
Headless Blender 5.3.0 — Real CC0 PBR + Displace Modifier Coastal World Kit
Builds 3 lived-in, flood-weathered 3D models using real photo-scanned Poly Haven CC0 PBR packs
(Color/Diffuse, Normal, Roughness, Displacement/Height, Metallic) with genuine 3D Subdivision +
Displace geometry (no flat painted boxes!), renders Front / Side / 3-Quarter preview sheets for
mandatory side-by-side visual review, and exports game-ready .fbx files.

Run:
  blender --background --python art/blender/scripts/build_coastal_pbr_kit.py
"""

import math
import os
import random
import bpy
from mathutils import Vector, Euler

PBR_ROOT = r"C:\drowned-world\art\blender\pbr_library"
EXPORT_DIR = r"C:\drowned-world\art\blender\exports"
RENDER_DIR = r"C:\drowned-world\art\blender\renders"
os.makedirs(EXPORT_DIR, exist_ok=True)
os.makedirs(RENDER_DIR, exist_ok=True)

# 1 stud ~ 0.28 m; export at ~1 unit = 1 stud scale (matching existing Sunny Bay FBX pipeline)
random.seed(1216)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def find_map(pack: str, prefix: str):
    folder = os.path.join(PBR_ROOT, pack)
    if not os.path.isdir(folder):
        return None
    for fname in os.listdir(folder):
        if fname.lower().startswith(prefix.lower()):
            return os.path.join(folder, fname)
    return None


def load_image(path: str, colorspace: str = "sRGB"):
    if not path or not os.path.isfile(path):
        return None
    img = bpy.data.images.load(path, check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    try:
        img.pack()
    except Exception:
        pass
    return img


def make_pbr_material(name: str, pack: str, uv_scale=(1.0, 1.0), tint=None, rough_mult=1.0, metal_override=None):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (260, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    texcoord = nt.nodes.new("ShaderNodeTexCoord")
    texcoord.location = (-780, 0)
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.location = (-560, 0)
    mapping.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
    nt.links.new(texcoord.outputs["UV"], mapping.inputs["Vector"])

    diff_path = find_map(pack, "Diffuse")
    if diff_path:
        t_diff = nt.nodes.new("ShaderNodeTexImage")
        t_diff.location = (-300, 260)
        t_diff.image = load_image(diff_path, "sRGB")
        nt.links.new(mapping.outputs["Vector"], t_diff.inputs["Vector"])
        if tint is not None:
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 0.55
            mix.inputs["B"].default_value = (tint[0], tint[1], tint[2], 1.0)
            mix.location = (0, 260)
            nt.links.new(t_diff.outputs["Color"], mix.inputs["A"])
            nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        else:
            nt.links.new(t_diff.outputs["Color"], bsdf.inputs["Base Color"])

    rough_path = find_map(pack, "Rough")
    if rough_path:
        t_rough = nt.nodes.new("ShaderNodeTexImage")
        t_rough.location = (-300, 0)
        t_rough.image = load_image(rough_path, "Non-Color")
        nt.links.new(mapping.outputs["Vector"], t_rough.inputs["Vector"])
        if abs(rough_mult - 1.0) > 0.01:
            math_n = nt.nodes.new("ShaderNodeMath")
            math_n.operation = "MULTIPLY"
            math_n.use_clamp = True
            math_n.inputs[1].default_value = rough_mult
            math_n.location = (0, 0)
            nt.links.new(t_rough.outputs["Color"], math_n.inputs[0])
            nt.links.new(math_n.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(t_rough.outputs["Color"], bsdf.inputs["Roughness"])

    metal_path = find_map(pack, "Metal")
    if metal_path:
        t_metal = nt.nodes.new("ShaderNodeTexImage")
        t_metal.location = (-300, -240)
        t_metal.image = load_image(metal_path, "Non-Color")
        nt.links.new(mapping.outputs["Vector"], t_metal.inputs["Vector"])
        nt.links.new(t_metal.outputs["Color"], bsdf.inputs["Metallic"])
    elif metal_override is not None:
        bsdf.inputs["Metallic"].default_value = metal_override

    nor_path = find_map(pack, "nor_gl")
    if nor_path:
        t_nor = nt.nodes.new("ShaderNodeTexImage")
        t_nor.location = (-300, -480)
        t_nor.image = load_image(nor_path, "Non-Color")
        nt.links.new(mapping.outputs["Vector"], t_nor.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.location = (0, -480)
        nmap.inputs["Strength"].default_value = 1.15
        nt.links.new(t_nor.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_disp_texture(name: str, pack: str):
    if name in bpy.data.textures:
        return bpy.data.textures[name]
    disp_path = find_map(pack, "Displacement")
    tex = bpy.data.textures.new(name=name, type="IMAGE")
    if disp_path:
        tex.image = load_image(disp_path, "Non-Color")
    return tex


def smart_uv(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=1.8)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)


def apply_displace(obj, pack: str, subdiv_levels=2, strength=0.14, midlevel=0.5, decimate_ratio=0.55):
    """Apply real 3D Subdivision + Displace driven by Poly Haven Displacement map, then optimize."""
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    smart_uv(obj)

    if subdiv_levels > 0:
        sub = obj.modifiers.new(name="Subsurf", type="SUBSURF")
        sub.subdivision_type = "SIMPLE"
        sub.levels = subdiv_levels
        sub.render_levels = subdiv_levels
        bpy.ops.object.modifier_apply(modifier=sub.name)

    disp_path = find_map(pack, "Displacement")
    if disp_path and strength > 0:
        tex = make_disp_texture(f"Disp_{pack}", pack)
        disp = obj.modifiers.new(name="Displace", type="DISPLACE")
        disp.texture = tex
        disp.texture_coords = "UV"
        disp.strength = strength
        disp.mid_level = midlevel
        bpy.ops.object.modifier_apply(modifier=disp.name)

    if decimate_ratio < 0.99:
        dec = obj.modifiers.new(name="Decimate", type="DECIMATE")
        dec.ratio = decimate_ratio
        bpy.ops.object.modifier_apply(modifier=dec.name)

    bpy.ops.object.shade_smooth()
    obj.select_set(False)


def add_box(name, size, loc, rot=(0, 0, 0), mat=None, pack=None, subdiv=2, disp=0.10, decimate=0.6):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size[0], size[1], size[2])
    if mat:
        obj.data.materials.append(mat)
    if pack:
        apply_displace(obj, pack, subdiv_levels=subdiv, strength=disp, decimate_ratio=decimate)
    else:
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        smart_uv(obj)
    return obj


def add_cylinder(name, radius, depth, loc, rot=(0, 0, 0), verts=14, mat=None, pack=None, subdiv=1, disp=0.08, decimate=0.75):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    if pack:
        apply_displace(obj, pack, subdiv_levels=subdiv, strength=disp, decimate_ratio=decimate)
    else:
        smart_uv(obj)
    return obj


def add_rock(name, scale, loc, rot=(0, 0, 0), mat=None, pack="rock_pitted_mossy", subdiv=3, disp=0.34, decimate=0.45, flatten_base=True):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    if mat:
        obj.data.materials.append(mat)
    apply_displace(obj, pack, subdiv_levels=subdiv, strength=disp, decimate_ratio=decimate)
    if flatten_base:
        # Flatten the lower third of the rock so it sits solidly planted on the ground (zero floating potato look!)
        mw = obj.matrix_world
        min_z = min((mw @ v.co).z for v in obj.data.vertices)
        max_z = max((mw @ v.co).z for v in obj.data.vertices)
        cut_z = min_z + (max_z - min_z) * 0.34
        mwi = mw.inverted()
        for v in obj.data.vertices:
            w = mw @ v.co
            if w.z < cut_z:
                w.z = cut_z
                v.co = mwi @ w
        obj.data.update()
    return obj


def ground_collection(objs):
    min_z = float("inf")
    for o in objs:
        for corner in o.bound_box:
            w = o.matrix_world @ Vector(corner)
            if w.z < min_z:
                min_z = w.z
    if math.isfinite(min_z) and abs(min_z) > 1e-5:
        for o in objs:
            o.location.z -= min_z


def total_tris(objs):
    t = 0
    for o in objs:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            t += len(o.data.loop_triangles)
    return t


def render_3view(model_name: str, objs):
    """Render Front, Side, and 3-Quarter views and stitch into one crisp contact sheet."""
    # Compute bounds
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            mins.x, mins.y, mins.z = min(mins.x, w.x), min(mins.y, w.y), min(mins.z, w.z)
            maxs.x, maxs.y, maxs.z = max(maxs.x, w.x), max(maxs.y, w.y), max(maxs.z, w.z)
    center = (mins + maxs) * 0.5
    extent = maxs - mins
    radius = max(extent.x, extent.y, extent.z) * 0.65

    # Lighting + ground catch plane (invisible in export, deleted after render)
    bpy.ops.mesh.primitive_plane_add(size=radius * 8, location=(center.x, center.y, -0.02))
    ground = bpy.context.active_object
    ground.name = "_RenderGround"
    gmat = bpy.data.materials.new("_GroundMat")
    gmat.use_nodes = True
    gmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.14, 0.22, 0.28, 1.0)
    gmat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.65
    ground.data.materials.append(gmat)

    sun_data = bpy.data.lights.new("_Sun", type="SUN")
    sun_data.energy = 4.2
    sun_data.color = (1.0, 0.94, 0.84)
    sun = bpy.data.objects.new("_Sun", sun_data)
    sun.rotation_euler = Euler((math.radians(48), math.radians(-18), math.radians(38)), "XYZ")
    bpy.context.collection.objects.link(sun)

    fill_data = bpy.data.lights.new("_Fill", type="AREA")
    fill_data.energy = 140.0
    fill_data.size = radius * 2.5
    fill_data.color = (0.72, 0.86, 1.0)
    fill = bpy.data.objects.new("_Fill", fill_data)
    fill.location = center + Vector((-radius * 2.4, -radius * 1.8, radius * 1.6))
    direction = center - fill.location
    fill.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(fill)

    world = bpy.data.worlds.new("_World")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.36, 0.56, 0.74, 1.0)
    bg.inputs["Strength"].default_value = 0.75

    cam_data = bpy.data.cameras.new("_Cam")
    cam_data.lens = 42
    cam = bpy.data.objects.new("_Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    bpy.context.scene.camera = cam

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 640
    scene.render.resolution_y = 480
    scene.render.image_settings.file_format = "PNG"

    dist = radius * 3.1
    views = [
        ("front", center + Vector((0, -dist, extent.z * 0.22))),
        ("side", center + Vector((dist, 0, extent.z * 0.22))),
        ("3quarter", center + Vector((dist * 0.78, -dist * 0.78, extent.z * 0.42))),
    ]
    out_paths = []
    for label, pos in views:
        cam.location = pos
        cam.rotation_euler = (center - pos).to_track_quat("-Z", "Y").to_euler()
        p = os.path.join(RENDER_DIR, f"{model_name}_{label}.png")
        scene.render.filepath = p
        bpy.ops.render.render(write_still=True)
        out_paths.append(p)

    # Clean up render helpers before FBX export
    for helper in (ground, sun, fill, cam):
        bpy.data.objects.remove(helper, do_unlink=True)
    return out_paths


def export_fbx(model_name: str, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    path = os.path.join(EXPORT_DIR, f"{model_name}.fbx")
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=True,
        apply_scale_options="FBX_SCALE_ALL",
        path_mode="COPY",
        embed_textures=True,
        mesh_smooth_type="FACE",
    )
    return path


# ---------------------------------------------------------------------------
# MODEL 1: CoastalSurvivorHut — lived-in stilt shack with crooked weathered planks,
#          peeling paint, sagging rusted corrugated tin roof & porch clutter
# ---------------------------------------------------------------------------
def build_coastal_survivor_hut():
    clear_scene()
    m_plank = make_pbr_material("WeatheredPlanks", "weathered_brown_planks", uv_scale=(1.6, 1.6))
    m_peel = make_pbr_material("PeelingCoastalWood", "wood_peeling_paint_weathered", uv_scale=(1.4, 1.4))
    m_rust = make_pbr_material("RustedCorrugated", "rusty_corrugated_iron", uv_scale=(1.8, 1.8), metal_override=0.65)
    m_algae = make_pbr_material("AlgaeStiltWood", "concrete_moss", uv_scale=(1.4, 1.4), tint=(0.68, 0.76, 0.56), rough_mult=0.72)

    objs = []
    # 6 slightly crooked driftwood stilts with algae-stained lower bases
    stilt_spots = [(-3.6, -2.8), (0.0, -2.8), (3.6, -2.8), (-3.6, 2.8), (0.0, 2.8), (3.6, 2.8)]
    for i, (sx, sy) in enumerate(stilt_spots):
        tilt_x = math.radians(random.uniform(-2.6, 2.6))
        tilt_y = math.radians(random.uniform(-2.6, 2.6))
        objs.append(add_cylinder(
            f"Stilt_{i}", radius=0.28, depth=4.4, loc=(sx, sy, 2.2),
            rot=(tilt_x, tilt_y, 0), mat=m_algae, pack="concrete_moss", subdiv=1, disp=0.07, decimate=0.75
        ))

    # Diagonal cross-bracing timbers
    objs.append(add_box("Brace_F", (7.4, 0.24, 0.34), (0, -2.75, 2.1), (0, math.radians(17), 0), m_plank, "weathered_brown_planks", subdiv=1, disp=0.05, decimate=0.7))
    objs.append(add_box("Brace_B", (7.4, 0.24, 0.34), (0, 2.75, 2.1), (0, math.radians(-16), 0), m_plank, "weathered_brown_planks", subdiv=1, disp=0.05, decimate=0.7))

    # Uneven individually placed deck planks (imperfectly staggered & slightly tilted!)
    for i in range(9):
        py = -3.4 + i * 0.85
        jitter_z = random.uniform(-0.04, 0.04)
        jitter_len = random.uniform(-0.25, 0.25)
        tilt = math.radians(random.uniform(-1.4, 1.4))
        objs.append(add_box(
            f"DeckPlank_{i}", (8.6 + jitter_len, 0.78, 0.28), (random.uniform(-0.12, 0.12), py, 4.35 + jitter_z),
            (tilt, 0, math.radians(random.uniform(-0.8, 0.8))), m_plank, "weathered_brown_planks", subdiv=2, disp=0.07, decimate=0.55
        ))

    # Back wall, left wall, right wall (peeling weathered coastal timber + Displace!)
    objs.append(add_box("Wall_Back", (7.6, 0.42, 4.8), (0, 2.85, 6.8), (math.radians(-1.2), 0, 0), m_peel, "wood_peeling_paint_weathered", subdiv=2, disp=0.12, decimate=0.5))
    objs.append(add_box("Wall_Left", (0.42, 5.4, 4.8), (-3.65, 0.3, 6.8), (0, math.radians(1.5), 0), m_peel, "wood_peeling_paint_weathered", subdiv=2, disp=0.12, decimate=0.5))
    objs.append(add_box("Wall_Right", (0.42, 5.4, 4.8), (3.65, 0.3, 6.8), (0, math.radians(-1.2), 0), m_peel, "wood_peeling_paint_weathered", subdiv=2, disp=0.12, decimate=0.5))

    # Front wall panels flanking an open crooked doorway
    objs.append(add_box("Wall_FrontL", (2.5, 0.40, 4.8), (-2.4, -2.2, 6.8), (0, 0, math.radians(1.0)), m_peel, "wood_peeling_paint_weathered", subdiv=2, disp=0.11, decimate=0.55))
    objs.append(add_box("Wall_FrontR", (2.5, 0.40, 4.8), (2.4, -2.2, 6.8), (0, 0, math.radians(-1.0)), m_peel, "wood_peeling_paint_weathered", subdiv=2, disp=0.11, decimate=0.55))
    objs.append(add_box("DoorHeader", (2.8, 0.44, 0.9), (0, -2.2, 8.75), (0, math.radians(1.5), 0), m_plank, "weathered_brown_planks", subdiv=1, disp=0.07, decimate=0.7))

    # Patched rusted corrugated metal sheets nailed onto the side & roof
    objs.append(add_box("Patch_TinL", (0.18, 2.8, 2.2), (-3.92, 0.9, 6.2), (0, math.radians(3), math.radians(4)), m_rust, "rusty_corrugated_iron", subdiv=2, disp=0.10, decimate=0.55))
    objs.append(add_box("Patch_TinR", (0.18, 2.4, 1.9), (3.92, -0.4, 7.1), (0, math.radians(-2), math.radians(-3)), m_rust, "rusty_corrugated_iron", subdiv=2, disp=0.10, decimate=0.55))

    # Sagging pitched corrugated-iron roof (2 overlapping weathered panels + ridge beam + gable plank infill)
    objs.append(add_box("Gable_Front", (4.6, 0.36, 1.45), (0, -2.2, 9.65), (0, 0, 0), m_peel, "wood_peeling_paint_weathered", subdiv=1, disp=0.06, decimate=0.7))
    objs.append(add_box("Gable_Back", (4.6, 0.36, 1.45), (0, 2.85, 9.65), (0, 0, 0), m_peel, "wood_peeling_paint_weathered", subdiv=1, disp=0.06, decimate=0.7))
    objs.append(add_box("Roof_Left", (5.2, 7.4, 0.24), (-2.25, 0.15, 9.85), (math.radians(-2.5), math.radians(-24), 0), m_rust, "rusty_corrugated_iron", subdiv=3, disp=0.16, decimate=0.45))
    objs.append(add_box("Roof_Right", (5.2, 7.4, 0.24), (2.25, 0.15, 9.85), (math.radians(1.8), math.radians(24), 0), m_rust, "rusty_corrugated_iron", subdiv=3, disp=0.16, decimate=0.45))
    objs.append(add_box("Roof_Ridge", (0.55, 7.6, 0.45), (0, 0.15, 10.95), (0, 0, 0), m_plank, "weathered_brown_planks", subdiv=1, disp=0.07, decimate=0.7))

    # Porch overhang posts + weathered crate on deck
    objs.append(add_cylinder("PorchPostL", 0.18, 4.6, (-3.6, -3.55, 6.7), (math.radians(2), 0, 0), mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.05, decimate=0.75))
    objs.append(add_cylinder("PorchPostR", 0.18, 4.6, (3.6, -3.55, 6.7), (math.radians(-1.5), 0, 0), mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.05, decimate=0.75))
    objs.append(add_box("PorchCrate", (1.45, 1.35, 1.25), (-2.4, -3.1, 5.15), (0, 0, math.radians(16)), m_plank, "weathered_brown_planks", subdiv=2, disp=0.08, decimate=0.6))

    ground_collection(objs)
    renders = render_3view("CoastalSurvivorHut", objs)
    fbx = export_fbx("CoastalSurvivorHut", objs)
    print(f"[CoastalSurvivorHut] tris={total_tris(objs)} fbx={fbx} renders={renders}")


# ---------------------------------------------------------------------------
# MODEL 2: AnimalDriftwoodDen — mossy/algae rock & mud burrow framed by
#          tangled driftwood logs & rusted debris (looks inhabited!)
# ---------------------------------------------------------------------------
def build_animal_driftwood_den():
    clear_scene()
    m_rock = make_pbr_material("MossyCoastalRock", "rock_pitted_mossy", uv_scale=(1.5, 1.5), tint=(0.42, 0.48, 0.36), rough_mult=0.78)
    m_mud = make_pbr_material("WetBurrowMud", "brown_mud_rocks_01", uv_scale=(1.8, 1.8), tint=(0.55, 0.50, 0.42), rough_mult=0.68)
    m_wood = make_pbr_material("DriftwoodLogs", "weathered_brown_planks", uv_scale=(1.5, 1.5))
    m_rust = make_pbr_material("DenScrapMetal", "rusty_corrugated_iron", uv_scale=(1.6, 1.6), metal_override=0.65)
    m_dark = bpy.data.materials.new("DenShadowInterior")
    m_dark.use_nodes = True
    m_dark.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.015, 0.02, 0.015, 1.0)
    m_dark.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.96

    objs = []
    # Wide, flat-bottomed wet coastal mud apron planted firmly on Z = 0
    objs.append(add_rock("DenMudBase", (5.4, 4.4, 1.3), (0, 0.6, 0.65), (0, 0, math.radians(8)), m_mud, "brown_mud_rocks_01", subdiv=3, disp=0.30, decimate=0.45, flatten_base=True))
    # Horseshoe cave walls: left shoulder, right shoulder, rear wall, overhanging rock lintel (clear open mouth facing -Y!)
    objs.append(add_rock("ArchRockL", (2.1, 2.8, 2.5), (-2.6, 0.0, 1.8), (math.radians(8), math.radians(-12), 0), m_rock, "rock_pitted_mossy", subdiv=3, disp=0.35, decimate=0.45, flatten_base=True))
    objs.append(add_rock("ArchRockR", (2.2, 2.7, 2.4), (2.6, 0.1, 1.75), (math.radians(-6), math.radians(14), 0), m_rock, "rock_pitted_mossy", subdiv=3, disp=0.35, decimate=0.45, flatten_base=True))
    objs.append(add_rock("BackBoulder", (3.6, 2.4, 2.8), (0.0, 2.4, 2.0), (0, 0, math.radians(-10)), m_rock, "rock_pitted_mossy", subdiv=3, disp=0.36, decimate=0.45, flatten_base=True))
    objs.append(add_rock("ArchCap", (3.5, 2.5, 1.4), (0.0, 0.4, 3.65), (math.radians(6), math.radians(-4), 0), m_rock, "rock_pitted_mossy", subdiv=3, disp=0.32, decimate=0.45, flatten_base=False))

    # Clearly visible dark recessed burrow interior set inside the horseshoe cave mouth
    objs.append(add_box("BurrowOpening", (2.6, 1.6, 2.3), (0, 0.35, 1.55), (0, 0, 0), m_dark, None))

    # Weathered driftwood logs leaning naturally across the cave lintel & resting on the muddy ground beside the mouth
    log_specs = [
        ((-1.9, -1.6, 1.35), (math.radians(16), math.radians(34), math.radians(-14)), 0.24, 3.6),
        ((2.1, -1.5, 1.30), (math.radians(14), math.radians(-38), math.radians(16)), 0.22, 3.5),
        ((0.1, -0.7, 3.45), (math.radians(90), math.radians(6), math.radians(82)), 0.24, 5.4),
        ((-3.5, -1.9, 0.55), (math.radians(86), math.radians(4), math.radians(28)), 0.26, 3.8),
        ((3.4, -1.7, 0.52), (math.radians(88), math.radians(-5), math.radians(-22)), 0.22, 3.4),
    ]
    for i, (loc, rot, r, d) in enumerate(log_specs):
        objs.append(add_cylinder(f"DriftLog_{i}", radius=r, depth=d, loc=loc, rot=rot, mat=m_wood, pack="weathered_brown_planks", subdiv=1, disp=0.07, decimate=0.7))

    # Rusted corrugated sheet dragged over the mossy roof as animal shelter
    objs.append(add_box("ScrapShelter", (3.6, 2.6, 0.16), (-0.8, 0.7, 4.45), (math.radians(16), math.radians(-18), math.radians(12)), m_rust, "rusty_corrugated_iron", subdiv=2, disp=0.12, decimate=0.55))

    ground_collection(objs)
    renders = render_3view("AnimalDriftwoodDen", objs)
    fbx = export_fbx("AnimalDriftwoodDen", objs)
    print(f"[AnimalDriftwoodDen] tris={total_tris(objs)} fbx={fbx} renders={renders}")


# ---------------------------------------------------------------------------
# MODEL 3: AlgaeRustedSeawall — chipped algae-stained concrete seawall,
#          rusted bent corrugated sheet, mossy coastal rocks & weathered pilings
# ---------------------------------------------------------------------------
def build_algae_rusted_seawall():
    clear_scene()
    m_wall = make_pbr_material("AlgaeConcreteSeawall", "concrete_moss", uv_scale=(1.6, 1.6), tint=(0.68, 0.72, 0.62), rough_mult=0.76)
    m_rust = make_pbr_material("RustedSheetMetal", "rusty_corrugated_iron", uv_scale=(1.6, 1.6), metal_override=0.70)
    m_rock = make_pbr_material("SeawallMossRock", "rock_pitted_mossy", uv_scale=(1.5, 1.5), tint=(0.44, 0.49, 0.38), rough_mult=0.78)
    m_piling = make_pbr_material("RottenPiling", "weathered_brown_planks", uv_scale=(1.4, 1.4), tint=(0.68, 0.76, 0.56))

    objs = []
    # Two cracked, tilted algae-covered concrete seawall blocks (genuinely displaced 3D surface!)
    objs.append(add_box("Seawall_Main", (6.2, 2.2, 3.8), (-1.6, 0.2, 1.9), (math.radians(-4), math.radians(3), math.radians(6)), m_wall, "concrete_moss", subdiv=3, disp=0.26, decimate=0.42))
    objs.append(add_box("Seawall_Broken", (4.2, 2.0, 2.9), (3.4, -0.3, 1.4), (math.radians(7), math.radians(-9), math.radians(-11)), m_wall, "concrete_moss", subdiv=3, disp=0.26, decimate=0.42))

    # Bent rusted corrugated iron sheet wedged against the seawall
    objs.append(add_box("RustedSheet", (3.6, 0.16, 2.8), (1.1, -1.5, 1.55), (math.radians(24), math.radians(-8), math.radians(16)), m_rust, "rusty_corrugated_iron", subdiv=2, disp=0.14, decimate=0.55))

    # Flat-bottomed dark mossy pitted coastal boulders anchored at the waterline base
    objs.append(add_rock("BaseRock_1", (2.2, 1.8, 1.4), (-3.8, -1.5, 0.8), (0, 0, math.radians(25)), m_rock, "rock_pitted_mossy", subdiv=3, disp=0.34, decimate=0.45, flatten_base=True))
    objs.append(add_rock("BaseRock_2", (1.8, 1.6, 1.2), (4.5, -1.3, 0.7), (0, 0, math.radians(-30)), m_rock, "rock_pitted_mossy", subdiv=3, disp=0.32, decimate=0.45, flatten_base=True))
    objs.append(add_rock("BaseRock_3", (2.5, 1.9, 1.5), (0.2, 1.8, 0.9), (0, 0, math.radians(10)), m_rock, "rock_pitted_mossy", subdiv=3, disp=0.34, decimate=0.45, flatten_base=True))

    # Leaning weathered dock pilings protruding out of the seawall edge
    objs.append(add_cylinder("Piling_1", 0.36, 5.2, (-4.8, 0.6, 2.6), (math.radians(6), math.radians(-9), 0), mat=m_piling, pack="weathered_brown_planks", subdiv=1, disp=0.09, decimate=0.7))
    objs.append(add_cylinder("Piling_2", 0.32, 4.1, (-3.9, 1.4, 2.0), (math.radians(-5), math.radians(7), 0), mat=m_piling, pack="weathered_brown_planks", subdiv=1, disp=0.09, decimate=0.7))

    ground_collection(objs)
    renders = render_3view("AlgaeRustedSeawall", objs)
    fbx = export_fbx("AlgaeRustedSeawall", objs)
    print(f"[AlgaeRustedSeawall] tris={total_tris(objs)} fbx={fbx} renders={renders}")


if __name__ == "__main__":
    build_coastal_survivor_hut()
    build_animal_driftwood_den()
    build_algae_rusted_seawall()
    print("ALL_COASTAL_PBR_KIT_DONE")
