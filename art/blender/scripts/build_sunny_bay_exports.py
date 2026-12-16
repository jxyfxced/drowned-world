"""Headless Blender 5.3.0 generator for Sunny Bay rigged PBR FBX assets.
Exports into art/blender/exports/ with procedural PBR Albedo, Normal & Roughness maps:
  1. keeper_rigged.fbx       (The Keeper boss - full humanoid armature + lantern bone)
  2. glowjaw_rigged.fbx      (Glowjaw leviathan - hinged jaw, lure stalk, fins & spine/tail armature)
  3. coastal_palm_solid.fbx  (Thick, solid, closed-cap ringed-bark coastal palm + dense layered fronds)
  4. coastal_supply_crate.fbx(Weathered timber supply crate with iron straps & brass latch)
  5. rusted_marine_drum.fbx  (Ribbed 55-gallon rusted steel marine drum with rolling hoops & bungs)
"""
import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

EXPORT_DIR = r"C:\drowned-world\art\blender\exports"
TEX_DIR = os.path.join(EXPORT_DIR, "textures")
os.makedirs(TEX_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_textures(name, base_rgb, accent_rgb, pattern="bark", rough_base=0.65, metal_val=0.0, size=256):
    """Generates seamless Albedo, Normal, and Roughness PNG images and wires a Principled BSDF material."""
    albedo_path = os.path.join(TEX_DIR, f"{name}_albedo.png")
    rough_path = os.path.join(TEX_DIR, f"{name}_roughness.png")
    normal_path = os.path.join(TEX_DIR, f"{name}_normal.png")

    img_a = bpy.data.images.new(f"{name}_albedo", width=size, height=size, alpha=False)
    img_r = bpy.data.images.new(f"{name}_rough", width=size, height=size, alpha=False)
    img_n = bpy.data.images.new(f"{name}_normal", width=size, height=size, alpha=False)

    px_a = [0.0] * (size * size * 4)
    px_r = [0.0] * (size * size * 4)
    px_n = [0.0] * (size * size * 4)
    heights = [0.0] * (size * size)

    rng = random.Random(hash(name) & 0xFFFFFFFF)
    noise_grid = [rng.random() for _ in range(size * size)]

    for y in range(size):
        v = y / size
        for x in range(size):
            u = x / size
            idx = y * size + x
            n = noise_grid[idx]
            if pattern == "bark":
                # Ringed/ridged coastal palm bark + vertical grain
                ring = 0.5 + 0.5 * math.sin(v * math.pi * 24.0 + math.sin(u * math.pi * 4.0) * 0.6)
                grain = 0.5 + 0.5 * math.sin(u * math.pi * 38.0 + n * 1.4)
                h = 0.55 * ring + 0.30 * grain + 0.15 * n
            elif pattern == "plank":
                # Weathered wood planks with recessed seams and wood grain
                seam = 1.0 if ((y % (size // 6)) < 3) else 0.0
                grain = 0.5 + 0.5 * math.sin(u * math.pi * 22.0 + math.sin(v * math.pi * 6.0) * 1.5)
                h = max(0.0, (0.65 * grain + 0.25 * n + 0.1) * (1.0 - 0.75 * seam))
            elif pattern == "rust":
                # Weathered corroded marine steel + rust blotches
                blotch = 0.5 + 0.5 * math.sin(u * math.pi * 6.0) * math.cos(v * math.pi * 6.0)
                h = 0.45 * blotch + 0.35 * n + 0.2 * math.sin(v * math.pi * 16.0)
            elif pattern == "scales":
                # Deep-sea leviathan hide + ridged scales
                sc = 0.5 + 0.5 * math.sin(u * math.pi * 18.0) * math.sin(v * math.pi * 18.0)
                h = 0.55 * sc + 0.3 * n + 0.15 * (0.5 + 0.5 * math.sin(v * math.pi * 6.0))
            elif pattern == "frond":
                # Palm leaf veins radiating from central rib
                rib = max(0.0, 1.0 - abs(u - 0.5) * 12.0)
                vein = 0.5 + 0.5 * math.sin((v * 28.0 + abs(u - 0.5) * 18.0) * math.pi)
                h = 0.5 * rib + 0.35 * vein + 0.15 * n
            else:
                # Weathered slicker fabric / cloth creases
                fold = 0.5 + 0.5 * math.sin(u * math.pi * 10.0 + math.sin(v * math.pi * 4.0))
                h = 0.6 * fold + 0.4 * n
            heights[idx] = max(0.0, min(1.0, h))

            t = heights[idx]
            r = base_rgb[0] * (1.0 - t) + accent_rgb[0] * t
            g = base_rgb[1] * (1.0 - t) + accent_rgb[1] * t
            b = base_rgb[2] * (1.0 - t) + accent_rgb[2] * t
            o = idx * 4
            px_a[o], px_a[o + 1], px_a[o + 2], px_a[o + 3] = r, g, b, 1.0
            rv = max(0.15, min(0.98, rough_base + (0.5 - t) * 0.25))
            px_r[o], px_r[o + 1], px_r[o + 2], px_r[o + 3] = rv, rv, rv, 1.0

    # Tangent-space normal map from height gradient
    strength = 2.6
    for y in range(size):
        ym = (y - 1) % size
        yp = (y + 1) % size
        for x in range(size):
            xm = (x - 1) % size
            xp = (x + 1) % size
            dx = (heights[y * size + xp] - heights[y * size + xm]) * strength
            dy = (heights[yp * size + x] - heights[ym * size + x]) * strength
            nv = Vector((-dx, -dy, 1.0)).normalized()
            o = (y * size + x) * 4
            px_n[o] = nv.x * 0.5 + 0.5
            px_n[o + 1] = nv.y * 0.5 + 0.5
            px_n[o + 2] = nv.z * 0.5 + 0.5
            px_n[o + 3] = 1.0

    img_a.pixels = px_a
    img_r.pixels = px_r
    img_n.pixels = px_n
    img_a.filepath_raw = albedo_path
    img_a.file_format = 'PNG'
    img_a.save()
    img_r.filepath_raw = rough_path
    img_r.file_format = 'PNG'
    img_r.save()
    img_n.filepath_raw = normal_path
    img_n.file_format = 'PNG'
    img_n.save()

    mat = bpy.data.materials.new(name=f"Mat_{name}")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metal_val

    tex_a = nt.nodes.new("ShaderNodeTexImage")
    tex_a.image = img_a
    nt.links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])

    tex_r = nt.nodes.new("ShaderNodeTexImage")
    tex_r.image = img_r
    tex_r.image.colorspace_settings.name = 'Non-Color'
    nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    tex_n = nt.nodes.new("ShaderNodeTexImage")
    tex_n.image = img_n
    tex_n.image.colorspace_settings.name = 'Non-Color'
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.85
    nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def auto_uv(obj):
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.uv.smart_project(angle_limit=66.0, island_margin=0.02)
    bpy.ops.object.mode_set(mode='OBJECT')


def add_part(name, bm_fn, mat, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bm_fn(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    obj.scale = scale
    obj.data.materials.append(mat)
    auto_uv(obj)
    return obj


def join_and_rig(parts_with_bones, arm_name, bone_defs):
    """Creates a full Blender Armature, assigns vertex groups per part, joins into one skinned mesh, and parents."""
    arm_data = bpy.data.armatures.new(arm_name)
    arm_obj = bpy.data.objects.new(arm_name, arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')

    ebones = {}
    for bname, parent_name, head, tail in bone_defs:
        eb = arm_data.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        if parent_name and parent_name in ebones:
            eb.parent = ebones[parent_name]
        ebones[bname] = eb
    bpy.ops.object.mode_set(mode='OBJECT')

    mesh_objs = []
    for obj, bname in parts_with_bones:
        vg = obj.vertex_groups.new(name=bname)
        vg.add([v.index for v in obj.data.vertices], 1.0, 'REPLACE')
        mesh_objs.append(obj)

    bpy.ops.object.select_all(action='DESELECT')
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = arm_name.replace("Armature", "Mesh")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    mod = joined.modifiers.new(name="Armature", type='ARMATURE')
    mod.object = arm_obj
    joined.parent = arm_obj
    return arm_obj, joined


def export_fbx(filename):
    path = os.path.join(EXPORT_DIR, filename)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=True,
        bake_anim=False,
        add_leaf_bones=False,
        path_mode='COPY',
        embed_textures=True,
        mesh_smooth_type='FACE',
    )
    print(f"EXPORTED: {path}")


# ==============================================================================
# 1. THE KEEPER (Rigged Lighthouse Keeper Boss + Brass Fog-Lantern)
# ==============================================================================
def build_keeper():
    reset_scene()
    m_coat = make_pbr_textures("keeper_coat", (0.14, 0.24, 0.20), (0.34, 0.44, 0.30), "cloth", 0.72, 0.0)
    m_hat = make_pbr_textures("keeper_hat", (0.72, 0.52, 0.14), (0.86, 0.68, 0.24), "cloth", 0.55, 0.0)
    m_boot = make_pbr_textures("keeper_boot", (0.10, 0.11, 0.12), (0.22, 0.24, 0.20), "rust", 0.45, 0.1)
    m_brass = make_pbr_textures("keeper_brass", (0.68, 0.52, 0.20), (0.88, 0.72, 0.32), "rust", 0.32, 0.85)
    m_glow = make_pbr_textures("keeper_glow", (0.98, 0.86, 0.46), (1.0, 0.96, 0.76), "cloth", 0.15, 0.0)
    m_skin = make_pbr_textures("keeper_face", (0.42, 0.48, 0.40), (0.62, 0.68, 0.56), "scales", 0.65, 0.0)

    parts = []
    # Legs & boots
    for side, sx in [("L", -0.55), ("R", 0.55)]:
        parts.append((add_part(f"UpperLeg_{side}", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=12, radius1=0.36, radius2=0.42, depth=1.6), m_coat, loc=(sx, 0, 2.1)), f"UpperLeg_{side}"))
        parts.append((add_part(f"LowerLeg_{side}", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=12, radius1=0.38, radius2=0.32, depth=1.4), m_boot, loc=(sx, 0, 0.75)), f"LowerLeg_{side}"))
        parts.append((add_part(f"Foot_{side}", lambda bm: bmesh.ops.create_cube(bm, size=1.0), m_boot, loc=(sx, -0.22, 0.22), scale=(0.68, 1.15, 0.44)), f"Foot_{side}"))

    # Flared raincoat torso + shoulders + collar
    parts.append((add_part("CoatSkirt", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=16, radius1=1.35, radius2=0.95, depth=2.1), m_coat, loc=(0, 0, 3.2)), "Spine"))
    parts.append((add_part("Chest", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=16, radius1=1.02, radius2=1.18, depth=2.2), m_coat, loc=(0, 0, 5.1)), "Chest"))
    parts.append((add_part("Belt", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=16, radius1=1.04, radius2=1.04, depth=0.32), m_boot, loc=(0, 0, 4.15)), "Spine"))
    parts.append((add_part("BeltBuckle", lambda bm: bmesh.ops.create_cube(bm, size=1.0), m_brass, loc=(0, -1.04, 4.15), scale=(0.45, 0.16, 0.42)), "Spine"))

    # Head + weathered beard + Sou'wester rain hat
    parts.append((add_part("Head", lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=12, radius=0.72), m_skin, loc=(0, 0, 6.95)), "Head"))
    parts.append((add_part("HatCrown", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=16, radius1=0.82, radius2=0.58, depth=0.72), m_hat, loc=(0, 0.05, 7.65)), "Head"))
    parts.append((add_part("HatBrim", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=18, radius1=1.42, radius2=0.82, depth=0.32), m_hat, loc=(0, 0.18, 7.35), rot=(math.radians(12), 0, 0)), "Head"))

    # Arms + hands
    for side, sx in [("L", -1.42), ("R", 1.42)]:
        parts.append((add_part(f"Shoulder_{side}", lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.52), m_coat, loc=(sx, 0, 5.85)), f"Shoulder_{side}"))
        parts.append((add_part(f"UpperArm_{side}", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=12, radius1=0.34, radius2=0.42, depth=1.55), m_coat, loc=(sx * 1.08, 0, 4.95)), f"UpperArm_{side}"))
        parts.append((add_part(f"LowerArm_{side}", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=12, radius1=0.32, radius2=0.36, depth=1.45), m_coat, loc=(sx * 1.12, -0.25, 3.65), rot=(math.radians(-18), 0, 0)), f"LowerArm_{side}"))
        parts.append((add_part(f"Hand_{side}", lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=0.34), m_boot, loc=(sx * 1.12, -0.52, 2.85)), f"Hand_{side}"))

    # Brass Lighthouse Fog-Lantern in right hand
    parts.append((add_part("LanternCap", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=12, radius1=0.58, radius2=0.18, depth=0.45), m_brass, loc=(1.58, -0.85, 2.55)), "Lantern_Bone"))
    parts.append((add_part("LanternGlass", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=12, radius1=0.42, radius2=0.42, depth=0.95), m_glow, loc=(1.58, -0.85, 1.92)), "Lantern_Bone"))
    parts.append((add_part("LanternBase", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=12, radius1=0.56, radius2=0.52, depth=0.28), m_brass, loc=(1.58, -0.85, 1.35)), "Lantern_Bone"))

    bones = [
        ("Root", None, (0, 0, 0), (0, 0, 2.6)),
        ("Spine", "Root", (0, 0, 2.6), (0, 0, 4.3)),
        ("Chest", "Spine", (0, 0, 4.3), (0, 0, 6.2)),
        ("Neck", "Chest", (0, 0, 6.2), (0, 0, 6.55)),
        ("Head", "Neck", (0, 0, 6.55), (0, 0, 8.1)),
        ("Shoulder_L", "Chest", (-0.5, 0, 5.85), (-1.42, 0, 5.85)),
        ("UpperArm_L", "Shoulder_L", (-1.42, 0, 5.85), (-1.52, 0, 4.25)),
        ("LowerArm_L", "UpperArm_L", (-1.52, 0, 4.25), (-1.56, -0.52, 2.85)),
        ("Hand_L", "LowerArm_L", (-1.56, -0.52, 2.85), (-1.56, -0.75, 2.35)),
        ("Shoulder_R", "Chest", (0.5, 0, 5.85), (1.42, 0, 5.85)),
        ("UpperArm_R", "Shoulder_R", (1.42, 0, 5.85), (1.52, 0, 4.25)),
        ("LowerArm_R", "UpperArm_R", (1.52, 0, 4.25), (1.56, -0.52, 2.85)),
        ("Hand_R", "LowerArm_R", (1.56, -0.52, 2.85), (1.56, -0.75, 2.35)),
        ("Lantern_Bone", "Hand_R", (1.58, -0.85, 2.75), (1.58, -0.85, 1.25)),
        ("UpperLeg_L", "Root", (-0.55, 0, 2.8), (-0.55, 0, 1.4)),
        ("LowerLeg_L", "UpperLeg_L", (-0.55, 0, 1.4), (-0.55, 0, 0.25)),
        ("Foot_L", "LowerLeg_L", (-0.55, 0, 0.25), (-0.55, -0.65, 0.15)),
        ("UpperLeg_R", "Root", (0.55, 0, 2.8), (0.55, 0, 1.4)),
        ("LowerLeg_R", "UpperLeg_R", (0.55, 0, 1.4), (0.55, 0, 0.25)),
        ("Foot_R", "LowerLeg_R", (0.55, 0, 0.25), (0.55, -0.65, 0.15)),
    ]
    join_and_rig(parts, "KeeperArmature", bones)
    export_fbx("keeper_rigged.fbx")


# ==============================================================================
# 2. GLOWJAW (Rigged Deep-Sea Angler Leviathan with Hinged Jaw & Lure Stalk)
# ==============================================================================
def build_glowjaw():
    reset_scene()
    m_hide = make_pbr_textures("glowjaw_hide", (0.05, 0.10, 0.14), (0.12, 0.26, 0.30), "scales", 0.38, 0.05)
    m_fin = make_pbr_textures("glowjaw_fin", (0.08, 0.22, 0.26), (0.18, 0.48, 0.52), "frond", 0.30, 0.0)
    m_tooth = make_pbr_textures("glowjaw_tooth", (0.86, 0.84, 0.74), (0.98, 0.96, 0.88), "cloth", 0.25, 0.0)
    m_lure = make_pbr_textures("glowjaw_lure", (1.0, 0.24, 0.18), (1.0, 0.78, 0.32), "cloth", 0.12, 0.0)

    parts = []
    # Massive upper skull + lower hinged jaw + interlocking fangs
    parts.append((add_part("HeadUpper", lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=14, radius=2.6), m_hide, loc=(0, -2.0, 0.6), scale=(1.05, 1.35, 0.85)), "Head"))
    parts.append((add_part("JawLower", lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=2.3), m_hide, loc=(0, -2.5, -1.05), scale=(0.95, 1.25, 0.45)), "Jaw_Lower"))
    for i in range(-3, 4):
        tx = i * 0.58
        ty = -4.8 + abs(i) * 0.36
        parts.append((add_part(f"ToothUp_{i}", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6, radius1=0.14, radius2=0.02, depth=0.95), m_tooth, loc=(tx, ty, -0.35), rot=(math.radians(175), 0, 0)), "Head"))
        parts.append((add_part(f"ToothLow_{i}", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6, radius1=0.14, radius2=0.02, depth=0.95), m_tooth, loc=(tx, ty - 0.15, -0.78), rot=(math.radians(12), 0, 0)), "Jaw_Lower"))

    # Bioluminescent angler lure stalk + glowing bulb
    parts.append((add_part("LureStalk", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8, radius1=0.18, radius2=0.09, depth=4.6), m_hide, loc=(0, -4.1, 3.1), rot=(math.radians(-42), 0, 0)), "Lure_Stalk"))
    parts.append((add_part("LureBulb", lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=10, radius=0.82), m_lure, loc=(0, -6.2, 3.85)), "Lure_Bulb"))

    # Multi-segment tapering leviathan spine + pectoral/dorsal/caudal fins
    parts.append((add_part("Torso1", lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=12, radius=2.3), m_hide, loc=(0, 1.6, 0.1), scale=(0.95, 1.35, 0.88)), "Spine_1"))
    parts.append((add_part("Torso2", lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=10, radius=1.75), m_hide, loc=(0, 5.2, 0.0), scale=(0.82, 1.45, 0.78)), "Spine_2"))
    parts.append((add_part("Torso3", lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=10, radius=1.18), m_hide, loc=(0, 8.6, 0.0), scale=(0.68, 1.55, 0.65)), "Spine_3"))
    parts.append((add_part("TailFin", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6, radius1=2.6, radius2=0.35, depth=3.8), m_fin, loc=(0, 11.6, 0.0), rot=(math.radians(-90), 0, 0), scale=(0.14, 1.0, 1.0)), "Tail_Fin"))
    parts.append((add_part("DorsalFin", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6, radius1=1.8, radius2=0.15, depth=2.8), m_fin, loc=(0, 2.2, 2.4), rot=(math.radians(-22), 0, 0), scale=(0.16, 1.0, 1.0)), "Spine_1"))
    for side, sx in [("L", -2.8), ("R", 2.8)]:
        parts.append((add_part(f"Fin_{side}", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6, radius1=1.4, radius2=0.2, depth=3.2), m_fin, loc=(sx, 0.8, -0.6), rot=(0, math.radians(78 if sx < 0 else -78), math.radians(-18 if sx < 0 else 18)), scale=(0.18, 1.0, 1.0)), f"Fin_{side}"))

    bones = [
        ("Root", None, (0, 0, 0), (0, -2.0, 0)),
        ("Head", "Root", (0, -0.5, 0.2), (0, -4.8, 0.2)),
        ("Jaw_Lower", "Head", (0, -0.8, -0.8), (0, -4.6, -1.2)),
        ("Lure_Stalk", "Head", (0, -2.2, 2.0), (0, -5.8, 3.8)),
        ("Lure_Bulb", "Lure_Stalk", (0, -5.8, 3.8), (0, -6.8, 3.85)),
        ("Spine_1", "Root", (0, 0, 0), (0, 3.6, 0)),
        ("Spine_2", "Spine_1", (0, 3.6, 0), (0, 7.0, 0)),
        ("Spine_3", "Spine_2", (0, 7.0, 0), (0, 10.2, 0)),
        ("Tail_Fin", "Spine_3", (0, 10.2, 0), (0, 13.4, 0)),
        ("Fin_L", "Spine_1", (-1.8, 0.5, -0.5), (-4.2, 1.4, -0.9)),
        ("Fin_R", "Spine_1", (1.8, 0.5, -0.5), (4.2, 1.4, -0.9)),
    ]
    join_and_rig(parts, "GlowjawArmature", bones)
    export_fbx("glowjaw_rigged.fbx")


# ==============================================================================
# 3. SOLID THICK COASTAL PALM TREE (Closed Solid Ringed Trunk + Layered Fronds)
# ==============================================================================
def build_coastal_palm():
    reset_scene()
    m_bark = make_pbr_textures("palm_bark", (0.34, 0.24, 0.16), (0.56, 0.44, 0.30), "bark", 0.85, 0.0)
    m_frond = make_pbr_textures("palm_frond", (0.14, 0.40, 0.14), (0.32, 0.64, 0.22), "frond", 0.58, 0.0)
    m_coco = make_pbr_textures("palm_coco", (0.28, 0.17, 0.09), (0.44, 0.28, 0.15), "bark", 0.78, 0.0)

    # Build one continuous closed manifold curved trunk with distinct palm bark rings (zero hollow gaps!)
    mesh = bpy.data.meshes.new("PalmTrunk")
    bm = bmesh.new()
    rings = 18
    segs = 14
    height = 24.0
    prev_ring = None
    top_center = Vector((0, 0, 0))
    for i in range(rings + 1):
        t = i / rings
        z = t * height
        curve_x = math.sin(t * math.pi * 0.85) * 2.4
        curve_y = math.sin(t * math.pi * 0.5) * 0.9
        # Thick sturdy flared root base (radius 1.65 -> 0.85) + raised bark ring ridges
        base_r = 1.65 * ((1.0 - t) ** 1.6) * 0.55 + (1.28 - 0.46 * t)
        ridge = 1.0 + (0.09 if (i % 2 == 1 and 0 < i < rings) else 0.0)
        r = base_r * ridge
        ring_verts = []
        for s in range(segs):
            a = (s / segs) * math.pi * 2.0
            v = bm.verts.new((curve_x + math.cos(a) * r, curve_y + math.sin(a) * r, z))
            ring_verts.append(v)
        if i == 0:
            bm.faces.new(list(reversed(ring_verts)))  # solid closed bottom cap
        if prev_ring is not None:
            for s in range(segs):
                sn = (s + 1) % segs
                bm.faces.new((prev_ring[s], prev_ring[sn], ring_verts[sn], ring_verts[s]))
        if i == rings:
            bm.faces.new(ring_verts)  # solid closed top cap
            top_center = Vector((curve_x, curve_y, z))
        prev_ring = ring_verts

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    trunk_obj = bpy.data.objects.new("PalmTrunk", mesh)
    bpy.context.collection.objects.link(trunk_obj)
    trunk_obj.data.materials.append(m_bark)
    auto_uv(trunk_obj)

    # Coconuts clustered tightly under the crownshaft
    objs = [trunk_obj]
    for k in range(5):
        a = k / 5.0 * math.pi * 2.0
        objs.append(add_part(f"Coconut_{k}", lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=0.55), m_coco,
                             loc=(top_center.x + math.cos(a) * 0.85, top_center.y + math.sin(a) * 0.85, top_center.z - 0.6)))

    # 10 dense, arched layered palm fronds (2 tiers: 6 lower sweeping, 4 upper arching)
    for tier, (count, pitch_base, length, width, z_off) in enumerate([(6, 28, 9.2, 2.3, 0.2), (4, -12, 7.6, 1.9, 0.9)]):
        for k in range(count):
            yaw = (k / count) * math.pi * 2.0 + tier * 0.52
            fmesh = bpy.data.meshes.new(f"Frond_{tier}_{k}")
            fbm = bmesh.new()
            steps = 7
            prev = None
            for s in range(steps + 1):
                u = s / steps
                dist = u * length
                droop = -(u * u) * 3.4 + math.sin(u * math.pi) * (1.2 if tier == 1 else 0.4)
                w = math.sin(u * math.pi) * width * 0.5 + 0.12
                vL = fbm.verts.new((-w, dist, droop - 0.18))
                vM = fbm.verts.new((0.0, dist, droop + 0.12))
                vR = fbm.verts.new((w, dist, droop - 0.18))
                if prev is not None:
                    fbm.faces.new((prev[0], prev[1], vM, vL))
                    fbm.faces.new((prev[1], prev[2], vR, vM))
                prev = (vL, vM, vR)
            bmesh.ops.recalc_face_normals(fbm, faces=fbm.faces)
            fbm.to_mesh(fmesh)
            fbm.free()
            fobj = bpy.data.objects.new(f"Frond_{tier}_{k}", fmesh)
            bpy.context.collection.objects.link(fobj)
            fobj.location = (top_center.x, top_center.y, top_center.z + z_off)
            fobj.rotation_euler = (math.radians(pitch_base * 0.25), 0, yaw)
            fobj.data.materials.append(m_frond)
            auto_uv(fobj)
            objs.append(fobj)

    bpy.ops.object.select_all(action='SELECT')
    bpy.context.view_layer.objects.active = trunk_obj
    bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    export_fbx("coastal_palm_solid.fbx")


# ==============================================================================
# 4. WEATHERED COASTAL SUPPLY CRATE (Timber Framing + Iron Straps + Brass Latch)
# ==============================================================================
def build_supply_crate():
    reset_scene()
    m_plank = make_pbr_textures("crate_plank", (0.42, 0.29, 0.17), (0.62, 0.46, 0.28), "plank", 0.78, 0.0)
    m_timber = make_pbr_textures("crate_timber", (0.26, 0.17, 0.10), (0.38, 0.26, 0.16), "plank", 0.82, 0.0)
    m_iron = make_pbr_textures("crate_iron", (0.16, 0.18, 0.20), (0.32, 0.24, 0.18), "rust", 0.48, 0.78)
    m_brass = make_pbr_textures("crate_brass", (0.72, 0.56, 0.20), (0.90, 0.74, 0.30), "rust", 0.30, 0.88)

    objs = [
        add_part("Body", lambda bm: bmesh.ops.create_cube(bm, size=1.0), m_plank, loc=(0, 0, 1.2), scale=(4.2, 2.8, 2.4)),
        add_part("Lid", lambda bm: bmesh.ops.create_cube(bm, size=1.0), m_timber, loc=(0, 0, 2.55), scale=(4.5, 3.05, 0.42)),
        add_part("Latch", lambda bm: bmesh.ops.create_cube(bm, size=1.0), m_brass, loc=(0, -1.52, 2.2), scale=(0.65, 0.24, 0.55)),
    ]
    for sx in (-1.75, 1.75):
        objs.append(add_part(f"Strap_{sx}", lambda bm: bmesh.ops.create_cube(bm, size=1.0), m_iron, loc=(sx, 0, 1.32), scale=(0.32, 3.12, 2.75)))
    for sx in (-2.05, 2.05):
        for sy in (-1.35, 1.35):
            objs.append(add_part(f"Post_{sx}_{sy}", lambda bm: bmesh.ops.create_cube(bm, size=1.0), m_timber, loc=(sx, sy, 1.22), scale=(0.28, 0.28, 2.48)))

    bpy.ops.object.select_all(action='SELECT')
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    export_fbx("coastal_supply_crate.fbx")


# ==============================================================================
# 5. RIBBED RUSTED MARINE STEEL DRUM (3 Rolling Hoops + Chimes + Bung Caps)
# ==============================================================================
def build_marine_drum():
    reset_scene()
    m_drum = make_pbr_textures("drum_steel", (0.18, 0.30, 0.42), (0.48, 0.26, 0.16), "rust", 0.52, 0.65)
    m_hoop = make_pbr_textures("drum_hoop", (0.16, 0.17, 0.19), (0.38, 0.22, 0.14), "rust", 0.44, 0.80)

    objs = [
        add_part("BarrelBody", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=24, radius1=1.35, radius2=1.35, depth=3.8), m_drum, loc=(0, 0, 1.9)),
    ]
    for z in (0.12, 1.05, 1.9, 2.75, 3.68):
        objs.append(add_part(f"Hoop_{z}", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=24, radius1=1.44, radius2=1.44, depth=0.18), m_hoop, loc=(0, 0, z)))
    objs.append(add_part("BungLarge", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=12, radius1=0.22, radius2=0.22, depth=0.18), m_hoop, loc=(0.55, 0.25, 3.86)))
    objs.append(add_part("BungSmall", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=12, radius1=0.12, radius2=0.12, depth=0.16), m_hoop, loc=(-0.55, -0.25, 3.85)))

    bpy.ops.object.select_all(action='SELECT')
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    export_fbx("rusted_marine_drum.fbx")


if __name__ == "__main__":
    build_keeper()
    build_glowjaw()
    build_coastal_palm()
    build_supply_crate()
    build_marine_drum()
    print("ALL_EXPORTS_DONE")
