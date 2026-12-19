"""
build_radiation_santa.py
Rebuilds RadiationSanta from scratch as an authentic blocky Roblox R15 mutated Frostbite boss:
- Cylindrical beveled Roblox head, glowing amber eyes, open snarling mouth, distinct sculpted beard (NOT a mask!)
- Articulated crimson velvet coat, ultra-matte fluffy white fur trim, scuffed dark leather boots w/ treads, beveled brass buckle
- Articulated right ice-gauntlet arm w/ glowing sapphire ice spikes & 3 clawed fingers (NO balloon club!)
- Twisted peppermint candy-cane mallet w/ frost-encrusted wood barrel head & riveted iron bands
- Articulated twin sapphire cryo-tank backpack w/ valves & flexible glowing cyan hoses/nerves spanning joints
- 33 loose bones, 6 Bezier-eased 30fps actions (Idle, Walk, Attack, Roar, Hit, Death)
- 1024x1024 PBR maps, .fbx, .blend, manifest.json, and 6 studio verification renders

Usage:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python art/blender/scripts/build_radiation_santa.py
"""
import os
import json
import math
import time
import random

import bpy
from mathutils import Vector, Euler

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "art", "blender", "exports", "RadiationSanta")
RENDER_DIR = os.path.join(REPO_ROOT, "art", "blender", "renders")
BLEND_PATH = os.path.join(REPO_ROOT, "art", "blender", "RadiationSanta.blend")
PBR_ROOT = r"C:\drowned-world\art\blender\pbr_library"
NAME = "RadiationSanta"

os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(RENDER_DIR, exist_ok=True)

T0 = time.time()
random.seed(77)


def log(msg):
    print(f"[{NAME} {time.time() - T0:5.1f}s] {msg}", flush=True)


# ---------------------------------------------------------------------------
# Scene reset
# ---------------------------------------------------------------------------
def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    sc.render.fps = 30


# ---------------------------------------------------------------------------
# Materials (real CC0 PBR roughness contrast + metallic brass/iron + cryo glow)
# ---------------------------------------------------------------------------
def load_image_safe(path, non_color=False):
    if not os.path.exists(path):
        return None
    img = bpy.data.images.load(path, check_existing=True)
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    return img


def make_materials():
    mats = {}
    wood_diff = load_image_safe(os.path.join(PBR_ROOT, "weathered_brown_planks", "Diffuse.png"), non_color=False)
    wood_norm = load_image_safe(os.path.join(PBR_ROOT, "weathered_brown_planks", "nor_gl.png"), non_color=True)
    iron_norm = load_image_safe(os.path.join(PBR_ROOT, "rusty_corrugated_iron", "nor_gl.png"), non_color=True)
    rock_norm = load_image_safe(os.path.join(PBR_ROOT, "rock_pitted_mossy", "nor_gl.png"), non_color=True)

    def new_mat(mname, base_rgba, metallic=0.0, roughness=0.75, coat=0.0,
                norm_img=None, diff_img=None, norm_strength=0.22, box_scale=0.5,
                emit_rgba=None, emit_strength=0.0, mottle_rgba=None, mottle_fac=0.0):
        m = bpy.data.materials.new(mname)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        out.location = (600, 0)
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.location = (250, 0)
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        if emit_rgba is not None and emit_strength > 0.0:
            bsdf.inputs["Base Color"].default_value = base_rgba
            bsdf.inputs["Metallic"].default_value = metallic
            bsdf.inputs["Roughness"].default_value = roughness
            bsdf.inputs["Emission Color"].default_value = emit_rgba
            bsdf.inputs["Emission Strength"].default_value = emit_strength
            m["bake_metallic"] = float(metallic)
            m["bake_roughness"] = float(roughness)
            m["bake_color"] = list(emit_rgba[:3])
            m["is_emissive"] = True
            return m

        m["is_emissive"] = False
        m["bake_metallic"] = float(metallic)
        m["bake_roughness"] = float(roughness)
        m["bake_color"] = list(base_rgba[:3])

        tc = nt.nodes.new("ShaderNodeTexCoord")
        tc.location = (-850, 0)
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.location = (-650, 0)
        mp.inputs["Scale"].default_value = (box_scale, box_scale, box_scale)
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])

        if diff_img is not None:
            id_n = nt.nodes.new("ShaderNodeTexImage")
            id_n.image = diff_img
            id_n.projection = "BOX"
            id_n.projection_blend = 0.25
            id_n.location = (-400, 220)
            nt.links.new(mp.outputs["Vector"], id_n.inputs["Vector"])
            mix_c = nt.nodes.new("ShaderNodeMix")
            mix_c.data_type = "RGBA"
            mix_c.location = (20, 200)
            mix_c.inputs["Factor"].default_value = 0.65
            mix_c.inputs["A"].default_value = base_rgba
            nt.links.new(id_n.outputs["Color"], mix_c.inputs["B"])
            nt.links.new(mix_c.outputs["Result"], bsdf.inputs["Base Color"])
        elif mottle_rgba is not None and mottle_fac > 0.0:
            ns = nt.nodes.new("ShaderNodeTexNoise")
            ns.location = (-400, 140)
            ns.inputs["Scale"].default_value = 4.2
            ns.inputs["Detail"].default_value = 5.0
            nt.links.new(mp.outputs["Vector"], ns.inputs["Vector"])
            mix_c = nt.nodes.new("ShaderNodeMix")
            mix_c.data_type = "RGBA"
            mix_c.location = (20, 180)
            mix_c.inputs["A"].default_value = base_rgba
            mix_c.inputs["B"].default_value = mottle_rgba
            nt.links.new(ns.outputs["Fac"], mix_c.inputs["Factor"])
            nt.links.new(mix_c.outputs["Result"], bsdf.inputs["Base Color"])
        else:
            bsdf.inputs["Base Color"].default_value = base_rgba

        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = coat

        if norm_img is not None and norm_strength > 0.0:
            in_n = nt.nodes.new("ShaderNodeTexImage")
            in_n.image = norm_img
            in_n.projection = "BOX"
            in_n.projection_blend = 0.25
            in_n.location = (-400, -320)
            nt.links.new(mp.outputs["Vector"], in_n.inputs["Vector"])
            nrm = nt.nodes.new("ShaderNodeNormalMap")
            nrm.location = (20, -280)
            nrm.inputs["Strength"].default_value = norm_strength
            nt.links.new(in_n.outputs["Color"], nrm.inputs["Color"])
            nt.links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])
        return m

    mats["CoatRed"] = new_mat(
        "Mat_CoatRed", (0.48, 0.042, 0.042, 1.0), mottle_rgba=(0.30, 0.025, 0.028, 1.0), mottle_fac=0.4,
        metallic=0.0, roughness=0.86, norm_img=rock_norm, norm_strength=0.16, box_scale=0.9
    )
    mats["FurWhite"] = new_mat(
        "Mat_FurWhite", (0.76, 0.77, 0.79, 1.0), mottle_rgba=(0.60, 0.63, 0.68, 1.0), mottle_fac=0.35,
        metallic=0.0, roughness=0.95, norm_img=rock_norm, norm_strength=0.34, box_scale=1.2
    )
    mats["FrostSkin"] = new_mat(
        "Mat_FrostSkin", (0.58, 0.62, 0.68, 1.0), mottle_rgba=(0.46, 0.52, 0.62, 1.0), mottle_fac=0.3,
        metallic=0.0, roughness=0.62, norm_strength=0.08
    )
    mats["Leather"] = new_mat(
        "Mat_Leather", (0.075, 0.062, 0.055, 1.0), mottle_rgba=(0.12, 0.095, 0.080, 1.0), mottle_fac=0.4,
        metallic=0.06, roughness=0.58, norm_img=rock_norm, norm_strength=0.22, box_scale=0.85
    )
    mats["DarkIron"] = new_mat(
        "Mat_DarkIron", (0.18, 0.20, 0.23, 1.0),
        metallic=0.90, roughness=0.36, norm_img=iron_norm, norm_strength=0.28, box_scale=0.55
    )
    mats["Brass"] = new_mat(
        "Mat_Brass", (0.68, 0.48, 0.16, 1.0),
        metallic=0.92, roughness=0.30, norm_img=iron_norm, norm_strength=0.14, box_scale=0.6
    )
    mats["WoodBarrel"] = new_mat(
        "Mat_WoodBarrel", (0.28, 0.18, 0.10, 1.0),
        metallic=0.0, roughness=0.78, diff_img=wood_diff, norm_img=wood_norm, norm_strength=0.42, box_scale=0.45
    )
    mats["MintWhite"] = new_mat(
        "Mat_MintWhite", (0.82, 0.84, 0.86, 1.0), metallic=0.02, roughness=0.34, coat=0.35
    )
    mats["MintRed"] = new_mat(
        "Mat_MintRed", (0.62, 0.05, 0.05, 1.0), metallic=0.04, roughness=0.32, coat=0.35
    )
    mats["MouthDark"] = new_mat(
        "Mat_MouthDark", (0.04, 0.03, 0.035, 1.0), metallic=0.0, roughness=0.85
    )
    mats["Tooth"] = new_mat(
        "Mat_Tooth", (0.78, 0.76, 0.68, 1.0), metallic=0.0, roughness=0.38
    )
    mats["IceCrystal"] = new_mat(
        "Mat_IceCrystal", (0.18, 0.78, 0.98, 1.0),
        metallic=0.10, roughness=0.14, coat=0.85, emit_rgba=(0.10, 0.74, 0.98, 1.0), emit_strength=1.8
    )
    mats["CryoGlow"] = new_mat(
        "Mat_CryoGlow", (0.06, 0.82, 1.0, 1.0),
        metallic=0.05, roughness=0.14, emit_rgba=(0.06, 0.86, 1.0, 1.0), emit_strength=3.2
    )
    mats["AmberEye"] = new_mat(
        "Mat_AmberEye", (1.0, 0.54, 0.05, 1.0),
        metallic=0.0, roughness=0.14, emit_rgba=(1.0, 0.56, 0.06, 1.0), emit_strength=4.0
    )
    return mats


# ---------------------------------------------------------------------------
# Geometry registry (rigid & smooth gradient multi-bone weights)
# ---------------------------------------------------------------------------
PARTS = []


def register(obj, mat, weight_spec):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)
    PARTS.append((obj, weight_spec))
    return obj


def add_box(name, loc, size, mat, bone, rot=(0, 0, 0), bevel=0.05, segs=2):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0.0:
        m = o.modifiers.new("Bevel", "BEVEL")
        m.width = bevel
        m.segments = segs
        bpy.ops.object.modifier_apply(modifier=m.name)
    return register(o, mat, bone)


def add_cyl(name, loc, radius, depth, mat, bone, rot=(0, 0, 0), verts=14, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=r2, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    return register(o, mat, bone)


def add_rod(name, p1, p2, radius, mat, bone, verts=10, r2=None):
    a, b = Vector(p1), Vector(p2)
    d = b - a
    length = d.length
    if length < 1e-4:
        return None
    mid = (a + b) * 0.5
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    rot = q.to_euler("XYZ")
    return add_cyl(name, mid, radius, length, mat, bone, rot=rot, verts=verts, r2=r2)


def add_spike(name, base, direction, length, base_r, mat, bone, verts=5):
    d = Vector(direction).normalized()
    tip = Vector(base) + d * length
    return add_rod(name, base, tip, base_r, mat, bone, verts=verts, r2=0.02)


def add_sphere(name, loc, scale, mat, bone, segs=12, rings=8):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return register(o, mat, bone)


def add_curve_tube(name, pts, radius, mat, weight_spec, res_u=4, bevel_res=1):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.resolution_u = res_u
    cu.bevel_depth = radius
    cu.bevel_resolution = bevel_res
    spl = cu.splines.new("NURBS")
    spl.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        spl.points[i].co = (p[0], p[1], p[2], 1.0)
    spl.use_endpoint_u = True
    ob = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(ob)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.convert(target="MESH")
    return register(bpy.context.active_object, mat, weight_spec)


# ---------------------------------------------------------------------------
# 33-Bone Loose Roblox R15-Compatible Armature
# ---------------------------------------------------------------------------
BONES = [
    ("Root",          None,         (0.0,  0.0,  0.0),  (0.0,  0.0,  1.0)),
    ("Pelvis",        "Root",       (0.0,  0.0,  3.55), (0.0,  0.0,  4.45)),
    ("LowerTorso",    "Pelvis",     (0.0,  0.0,  4.45), (0.0,  0.0,  5.55)),
    ("UpperTorso",    "LowerTorso", (0.0,  0.0,  5.55), (0.0,  0.0,  7.45)),
    ("Head",          "UpperTorso", (0.0,  0.0,  7.45), (0.0,  0.0,  9.05)),
    ("Jaw",           "Head",       (0.0, -0.45, 7.98), (0.0, -1.05, 7.82)),
    ("Beard_Lower",   "Jaw",        (0.0, -0.95, 7.62), (0.0, -1.05, 6.45)),
    ("Hat_Mid",       "Head",       (0.0,  0.15, 9.25), (0.35, 0.45, 10.15)),
    ("Hat_Tip",       "Hat_Mid",    (0.35, 0.45, 10.15),(1.15, 0.92, 9.65)),

    # Cryo-tank backpack + flexible hoses/core
    ("Pack",          "UpperTorso", (0.0,  1.35, 6.45), (0.0,  1.85, 7.55)),
    ("Core_Glow",     "Pack",       (0.0,  1.58, 6.55), (0.0,  1.95, 6.95)),
    ("Hose_L",        "Pack",       (0.75, 1.35, 7.25), (1.85, 0.35, 6.95)),
    ("Hose_R",        "Pack",       (-0.75,1.35, 7.25), (-1.85,0.35, 6.95)),

    # Left Arm (Mallet arm, +X)
    ("L_Shoulder",    "UpperTorso", (1.65, 0.0, 6.95),  (2.25, 0.0, 6.85)),
    ("L_UpperArm",    "L_Shoulder", (2.25, 0.0, 6.85),  (2.45, -0.15, 5.15)),
    ("L_ElbowNerve",  "L_UpperArm", (2.35, 0.25, 5.25), (2.55, -0.25, 4.85)),
    ("L_Forearm",     "L_UpperArm", (2.45, -0.15, 5.15),(2.55, -0.65, 3.65)),
    ("L_Hand",        "L_Forearm",  (2.55, -0.65, 3.65),(2.60, -0.85, 3.10)),
    ("Weapon_Mallet", "L_Hand",     (2.60, -0.85, 3.35),(2.60, -3.95, 4.85)),

    # Right Arm (Mutated Cryo-Gauntlet claw arm, -X)
    ("R_Shoulder",    "UpperTorso", (-1.65, 0.0, 6.95), (-2.25, 0.0, 6.85)),
    ("R_UpperArm",    "R_Shoulder", (-2.25, 0.0, 6.85), (-2.52, -0.12, 5.12)),
    ("R_ElbowNerve",  "R_UpperArm", (-2.42, 0.25, 5.22),(-2.62, -0.25, 4.82)),
    ("R_Forearm",     "R_UpperArm", (-2.52, -0.12, 5.12),(-2.65, -0.58, 3.58)),
    ("R_Hand",        "R_Forearm",  (-2.65, -0.58, 3.58),(-2.72, -0.78, 3.00)),
    ("R_Claw_1",      "R_Hand",     (-2.95, -0.95, 2.95),(-2.85, -1.25, 2.15)),
    ("R_Claw_2",      "R_Hand",     (-2.72, -1.02, 2.95),(-2.65, -1.32, 2.10)),
    ("R_Claw_3",      "R_Hand",     (-2.48, -0.95, 2.95),(-2.48, -1.22, 2.15)),

    # Blocky R15 Legs + Heavy Treaded Boots (grounded cleanly at Z = 0.0!)
    ("L_Thigh",       "Pelvis",     (0.95, 0.0, 3.65),  (0.98, 0.0, 2.05)),
    ("L_Shin",        "L_Thigh",    (0.98, 0.0, 2.05),  (0.98, 0.0, 0.72)),
    ("L_Foot",        "L_Shin",     (0.98, 0.0, 0.72),  (0.98, -0.65, 0.25)),

    ("R_Thigh",       "Pelvis",     (-0.95, 0.0, 3.65), (-0.98, 0.0, 2.05)),
    ("R_Shin",        "R_Thigh",    (-0.98, 0.0, 2.05), (-0.98, 0.0, 0.72)),
    ("R_Foot",        "R_Shin",     (-0.98, 0.0, 0.72), (-0.98, -0.65, 0.25)),
]


# ---------------------------------------------------------------------------
# Build Authentic Blocky Roblox R15 Mutated Frostbite Boss
# ---------------------------------------------------------------------------
def build_torso_and_belt(M):
    # Pelvis & Upper/Lower coat blocks (classic chunky R15 with crisp bevels)
    add_box("PelvisBlock", (0, 0.0, 3.92), (3.15, 1.92, 0.92), M["CoatRed"], "Pelvis", bevel=0.08)
    add_box("PelvisFurHem", (0, 0.0, 3.50), (3.32, 2.08, 0.34), M["FurWhite"], "Pelvis", bevel=0.08)
    add_box("LowerTorsoBlock", (0, 0.0, 4.95), (3.22, 1.96, 1.32), M["CoatRed"], "LowerTorso", bevel=0.09)
    add_box("UpperTorsoBlock", (0, 0.0, 6.45), (3.62, 2.18, 1.96), M["CoatRed"], "UpperTorso", bevel=0.11)

    # Thick scuffed leather belt + beveled metallic brass buckle frame (NOT a flat yellow cube!)
    add_box("BeltStrap", (0, 0.0, 4.68), (3.38, 2.14, 0.44), M["Leather"], "LowerTorso", bevel=0.05)
    add_box("BuckleTop", (0, -1.11, 4.92), (0.98, 0.18, 0.16), M["Brass"], "LowerTorso", bevel=0.03)
    add_box("BuckleBot", (0, -1.11, 4.44), (0.98, 0.18, 0.16), M["Brass"], "LowerTorso", bevel=0.03)
    add_box("BuckleL",   (0.41, -1.11, 4.68), (0.18, 0.18, 0.62), M["Brass"], "LowerTorso", bevel=0.03)
    add_box("BuckleR",   (-0.41, -1.11, 4.68), (0.18, 0.18, 0.62), M["Brass"], "LowerTorso", bevel=0.03)
    add_box("BucklePin", (0.0, -1.14, 4.68), (0.12, 0.14, 0.44), M["DarkIron"], "LowerTorso", bevel=0.02)

    # Center white fluffy coat fur placket & collar lapels
    add_box("CoatFurCenter", (0, -1.04, 5.95), (0.64, 0.28, 2.65), M["FurWhite"], "UpperTorso", bevel=0.08)
    add_box("CoatCollarFur", (0, 0.0, 7.36), (3.25, 2.28, 0.42), M["FurWhite"], "UpperTorso", bevel=0.10)
    # Crossed dark-iron shoulder harness straps supporting cryo-pack
    for sx in (-1, 1):
        add_box(f"HarnessStrap_{sx}", (sx * 1.12, -0.02, 6.48), (0.34, 2.30, 1.98), M["Leather"], "UpperTorso", bevel=0.04)
        add_box(f"HarnessBrass_{sx}", (sx * 1.12, -1.16, 6.18), (0.42, 0.14, 0.22), M["Brass"], "UpperTorso", bevel=0.03)
    # Small mutated cyan frost crystals embedded on left chest lapel
    add_spike("ChestIce1", (1.28, -1.12, 6.72), (0.28, -0.82, 0.48), 0.56, 0.16, M["IceCrystal"], "UpperTorso", verts=5)
    add_spike("ChestIce2", (1.42, -1.08, 6.42), (0.52, -0.76, 0.22), 0.42, 0.13, M["CryoGlow"], "UpperTorso", verts=5)


def build_head_beard_and_hat(M):
    # Classic cylindrical beveled Roblox head
    add_cyl("RobloxHead", (0.0, 0.0, 8.28), 0.88, 1.62, M["FrostSkin"], "Head", verts=20)
    add_sphere("HeadDomeTop", (0.0, 0.0, 9.04), (0.88, 0.88, 0.28), M["FrostSkin"], "Head", segs=18, rings=6)
    add_sphere("HeadDomeBot", (0.0, 0.0, 7.52), (0.88, 0.88, 0.24), M["FrostSkin"], "Head", segs=18, rings=6)

    # Fierce furrowed white eyebrows + glowing amber eyes
    for sx in (-1, 1):
        add_box(f"EyeSocket_{sx}", (sx * 0.34, -0.84, 8.44), (0.34, 0.14, 0.22), M["MouthDark"], "Head", bevel=0.02)
        add_box(f"EyeAmber_{sx}",  (sx * 0.34, -0.89, 8.44), (0.24, 0.08, 0.13), M["AmberEye"], "Head", rot=(0, sx * 0.14, 0), bevel=0.01)
        add_box(f"BrowFur_{sx}",   (sx * 0.36, -0.89, 8.64), (0.44, 0.16, 0.15), M["FurWhite"], "Head", rot=(0, sx * 0.28, 0), bevel=0.04)

    # Distinct red frostbitten nose
    add_sphere("Nose", (0.0, -0.94, 8.22), (0.16, 0.16, 0.13), M["CoatRed"], "Head", segs=10, rings=7)

    # OPEN SNARLING MOUTH (visible teeth — beard does NOT cover the mouth like a mask!)
    add_box("MouthCavity", (0.0, -0.84, 7.88), (0.72, 0.22, 0.30), M["MouthDark"], "Jaw", bevel=0.02)
    for ti, tx in enumerate((-0.24, -0.08, 0.08, 0.24)):
        add_box(f"UpTooth_{ti}", (tx, -0.91, 7.98), (0.11, 0.08, 0.11), M["Tooth"], "Head", bevel=0.01)
        add_box(f"LoTooth_{ti}", (tx, -0.90, 7.77), (0.11, 0.08, 0.10), M["Tooth"], "Jaw", bevel=0.01)

    # Thick sculpted white mustache sitting cleanly ABOVE the open mouth
    for sx in (-1, 1):
        add_box(f"Mustache_{sx}", (sx * 0.32, -0.95, 8.08), (0.46, 0.18, 0.16), M["FurWhite"], "Head", rot=(0, sx * -0.18, sx * -0.12), bevel=0.05)

    # Side mutton-chop whiskers flanking the cheeks + distinct layered lower beard below the chin!
    for sx in (-1, 1):
        add_box(f"SideBeard_{sx}", (sx * 0.68, -0.66, 7.92), (0.42, 0.42, 0.92), M["FurWhite"], "Jaw", rot=(0, 0, sx * -0.22), bevel=0.09)
    add_box("BeardChin", (0.0, -0.92, 7.38), (1.16, 0.44, 0.62), M["FurWhite"], "Beard_Lower", rot=(0.10, 0, 0), bevel=0.10)
    add_box("BeardMid",  (0.0, -1.00, 6.82), (0.96, 0.40, 0.68), M["FurWhite"], "Beard_Lower", rot=(0.14, 0, 0), bevel=0.10)
    add_box("BeardTip",  (0.0, -1.04, 6.32), (0.58, 0.32, 0.48), M["FurWhite"], "Beard_Lower", rot=(0.18, 0, 0), bevel=0.09)

    # Crisp articulated Santa Hat with thick fluffy white brim, bent velvet cone & bouncing pom-pom
    add_cyl("HatBrim", (0.0, 0.02, 9.18), 1.06, 0.44, M["FurWhite"], "Head", verts=18)
    add_rod("HatConeBase", (0.0, 0.08, 9.35), (0.35, 0.42, 10.15), 0.86, M["CoatRed"], "Hat_Mid", verts=14, r2=0.46)
    add_rod("HatConeTip",  (0.35, 0.42, 10.15), (1.18, 0.92, 9.55), 0.46, M["CoatRed"], "Hat_Tip", verts=12, r2=0.14)
    add_sphere("HatPomPom", (1.28, 1.00, 9.48), (0.32, 0.32, 0.32), M["FurWhite"], "Hat_Tip", segs=12, rings=8)


def build_cryo_backpack(M):
    # Protective steel back frame mounted flush onto UpperTorso
    add_box("PackPlate", (0.0, 1.24, 6.48), (2.48, 0.42, 1.98), M["DarkIron"], "Pack", bevel=0.06)
    add_box("PackTopBar", (0.0, 1.62, 7.36), (2.38, 0.88, 0.22), M["DarkIron"], "Pack", bevel=0.04)
    add_box("PackBotBar", (0.0, 1.62, 5.56), (2.38, 0.88, 0.22), M["DarkIron"], "Pack", bevel=0.04)

    # Twin pressurized glowing sapphire-cyan cryo-tanks with brass valves & iron cage rings
    for sx in (-1, 1):
        tx = sx * 0.68
        add_cyl(f"CryoGlass_{sx}", (tx, 1.68, 6.46), 0.46, 1.62, M["CryoGlow"], "Core_Glow", verts=14)
        for rz in (5.92, 6.46, 7.00):
            add_cyl(f"CryoRing_{sx}_{rz}", (tx, 1.68, rz), 0.51, 0.14, M["DarkIron"], "Pack", verts=14)
        # Top brass valve & pressure cap
        add_cyl(f"CryoCap_{sx}", (tx, 1.68, 7.46), 0.36, 0.28, M["Brass"], "Pack", verts=12)
        add_cyl(f"CryoValve_{sx}", (tx, 1.68, 7.72), 0.12, 0.28, M["DarkIron"], "Pack", verts=10)
        add_cyl(f"CryoWheel_{sx}", (tx, 1.68, 7.86), 0.26, 0.08, M["Brass"], "Pack", verts=12)

    # Flexible glowing cyan coolant hoses/nerves arcing from backpack into BOTH shoulders!
    for side, sx, hb in (("L", +1.0, "Hose_L"), ("R", -1.0, "Hose_R")):
        pa = (sx * 0.82, 1.55, 7.18)
        pb = (sx * 1.98, 0.25, 6.88)
        add_curve_tube(
            f"CryoHose_{side}",
            [pa, (sx * 1.48, 1.45, 7.58), (sx * 2.02, 0.92, 7.36), pb],
            0.105, M["CryoGlow"], ("GRADIENT", "Pack", f"{side}_UpperArm", pa, pb), res_u=5, bevel_res=2
        )
        # Side cryo vent ice spikes
        add_spike(f"PackIce_{side}", (sx * 1.24, 1.65, 6.82), (sx * 0.85, 0.35, 0.38), 0.62, 0.14, M["IceCrystal"], "Pack", verts=5)


def build_arms_and_mallet(M):
    # LEFT ARM (+X): Articulated blocky crimson sleeve + fur cuff + leather glove gripping Candy-Cane Mallet
    add_box("L_Pauldron", (2.18, 0.0, 7.05), (1.18, 1.38, 0.72), M["CoatRed"], "L_Shoulder", bevel=0.09)
    add_box("L_PauldronTrim", (2.22, 0.0, 6.66), (1.26, 1.46, 0.26), M["FurWhite"], "L_Shoulder", bevel=0.06)
    add_box("L_Bicep", (2.32, -0.05, 5.95), (1.02, 1.12, 1.42), M["CoatRed"], "L_UpperArm", bevel=0.08)
    add_cyl("L_Elbow", (2.42, -0.10, 5.15), 0.44, 0.92, M["DarkIron"], "L_Forearm", rot=(0, math.pi / 2, 0), verts=12)
    add_box("L_ForearmBlock", (2.48, -0.38, 4.38), (0.98, 1.06, 1.46), M["CoatRed"], "L_Forearm", rot=(0.30, 0, 0), bevel=0.08)
    add_box("L_CuffFur", (2.54, -0.62, 3.74), (1.16, 1.22, 0.36), M["FurWhite"], "L_Forearm", rot=(0.30, 0, 0), bevel=0.08)
    add_box("L_Glove", (2.58, -0.78, 3.28), (0.92, 0.98, 0.76), M["Leather"], "L_Hand", rot=(0.25, 0, 0), bevel=0.08)

    # Flexible cyan nerve conduit: L_UpperArm -> L_ElbowNerve -> L_Forearm
    la, lm, lb = (2.22, 0.42, 6.08), (2.42, 0.48, 5.15), (2.52, -0.02, 4.22)
    add_curve_tube("L_ArmNerve", [la, lm, lb], 0.072, M["CryoGlow"], ("GRADIENT", "L_UpperArm", "L_Forearm", la, lb))

    # UPGRADED CANDY-CANE MALLET (bound to `Weapon_Mallet`)
    p_butt = Vector((2.60, 0.25, 2.78))
    p_head = Vector((2.60, -3.95, 4.92))
    shaft_dir = (p_head - p_butt).normalized()
    n_stripes = 12
    for i in range(n_stripes):
        a = p_butt.lerp(p_head, i / n_stripes)
        b = p_butt.lerp(p_head, (i + 1) / n_stripes)
        smat = M["MintRed"] if (i % 2 == 0) else M["MintWhite"]
        add_rod(f"MalletShaft_{i}", a, b, 0.19, smat, "Weapon_Mallet", verts=10)
    # Dark iron pommel & collar
    add_cyl("MalletPommel", p_butt, 0.26, 0.24, M["DarkIron"], "Weapon_Mallet", rot=shaft_dir.to_track_quat("Z", "Y").to_euler(), verts=10)
    add_cyl("MalletCollar", p_head - shaft_dir * 0.42, 0.34, 0.46, M["DarkIron"], "Weapon_Mallet", rot=shaft_dir.to_track_quat("Z", "Y").to_euler(), verts=12)

    # Heavy octagonal WOOD barrel mallet head w/ riveted dark iron bands & glowing frost crystals!
    head_pos = p_head + shaft_dir * 0.18
    add_cyl("MalletBarrel", head_pos, 0.94, 2.45, M["WoodBarrel"], "Weapon_Mallet", rot=(0, math.pi / 2, 0), verts=10)
    for bx in (-1.02, -0.35, 0.35, 1.02):
        add_cyl(f"MalletBand_{bx}", head_pos + Vector((bx, 0, 0)), 0.98, 0.20, M["DarkIron"], "Weapon_Mallet", rot=(0, math.pi / 2, 0), verts=10)
    # Impact steel faceplates + glowing jagged frost icicles erupting from barrel!
    for sx in (-1, 1):
        add_cyl(f"MalletCap_{sx}", head_pos + Vector((sx * 1.24, 0, 0)), 0.86, 0.16, M["DarkIron"], "Weapon_Mallet", rot=(0, math.pi / 2, 0), verts=10)
        add_spike(f"MalletIceA_{sx}", head_pos + Vector((sx * 1.18, -0.25, 0.42)), (sx * 0.65, -0.45, 0.62), 0.85, 0.18, M["IceCrystal"], "Weapon_Mallet", verts=5)
        add_spike(f"MalletIceB_{sx}", head_pos + Vector((sx * 1.18, 0.22, -0.32)), (sx * 0.72, 0.35, -0.58), 0.68, 0.15, M["CryoGlow"], "Weapon_Mallet", verts=5)
    add_spike("MalletIceTop", head_pos + Vector((0.0, -0.28, 0.86)), (0.12, -0.42, 0.90), 0.92, 0.22, M["IceCrystal"], "Weapon_Mallet", verts=5)

    # RIGHT ARM (-X): ARTICULATED MUTATED CRYO-GAUNTLET (NO balloon club!)
    add_box("R_Pauldron", (-2.22, 0.0, 7.08), (1.28, 1.44, 0.78), M["DarkIron"], "R_Shoulder", bevel=0.09)
    add_box("R_PauldronTrim", (-2.22, 0.0, 6.66), (1.30, 1.48, 0.24), M["FurWhite"], "R_Shoulder", bevel=0.06)
    # Anchored glowing cyan ice crystals erupting solidly from armored pauldron!
    add_spike("R_ShIce1", (-2.68, -0.10, 7.28), (-0.72, -0.15, 0.68), 1.05, 0.24, M["IceCrystal"], "R_Shoulder", verts=5)
    add_spike("R_ShIce2", (-2.42,  0.22, 7.42), (-0.38,  0.32, 0.84), 0.86, 0.20, M["CryoGlow"], "R_Shoulder", verts=5)
    add_spike("R_ShIce3", (-2.55, -0.42, 7.12), (-0.65, -0.55, 0.52), 0.72, 0.18, M["IceCrystal"], "R_Shoulder", verts=5)

    add_box("R_Bicep", (-2.38, -0.05, 5.95), (1.06, 1.14, 1.42), M["CoatRed"], "R_UpperArm", bevel=0.08)
    add_cyl("R_Elbow", (-2.48, -0.10, 5.14), 0.48, 0.96, M["DarkIron"], "R_Forearm", rot=(0, math.pi / 2, 0), verts=12)

    # Armored Iron & Frost Forearm Gauntlet (crisp faceted armor plates + spikes)
    add_box("R_GauntletMain", (-2.58, -0.35, 4.35), (1.16, 1.24, 1.54), M["DarkIron"], "R_Forearm", rot=(0.28, 0, 0), bevel=0.08)
    add_box("R_GauntletTrim", (-2.58, -0.35, 4.35), (1.24, 0.46, 1.32), M["Brass"], "R_Forearm", rot=(0.28, 0, 0), bevel=0.04)
    add_spike("R_FaIce1", (-3.12, -0.25, 4.78), (-0.88, -0.15, 0.44), 0.92, 0.20, M["IceCrystal"], "R_Forearm", verts=5)
    add_spike("R_FaIce2", (-3.12, -0.58, 4.18), (-0.92, -0.28, 0.25), 0.84, 0.18, M["CryoGlow"], "R_Forearm", verts=5)

    # Flexible cyan nerve conduit: R_UpperArm -> R_ElbowNerve -> R_Forearm
    ra, rm, rb = (-2.28, 0.42, 6.08), (-2.48, 0.50, 5.14), (-2.62, -0.02, 4.18)
    add_curve_tube("R_ArmNerve", [ra, rm, rb], 0.082, M["CryoGlow"], ("GRADIENT", "R_UpperArm", "R_Forearm", ra, rb))

    # Armored Hand + 3 INDEPENDENTLY ARTICULATED CLAWED FINGERS
    add_box("R_HandPalm", (-2.68, -0.76, 3.22), (1.06, 1.06, 0.78), M["DarkIron"], "R_Hand", rot=(0.25, 0, 0), bevel=0.08)
    for fi, (fx, cb) in enumerate(((-2.95, "R_Claw_1"), (-2.68, "R_Claw_2"), (-2.42, "R_Claw_3"))):
        p0 = (fx, -0.92, 2.92)
        p1 = (fx, -1.16, 2.42)
        p2 = (fx + 0.12, -1.08, 1.98)
        add_rod(f"R_ClawA_{fi}", p0, p1, 0.14, M["DarkIron"], cb, verts=7)
        add_rod(f"R_ClawB_{fi}", p1, p2, 0.11, M["IceCrystal"], cb, verts=6, r2=0.025)


def build_legs_and_boots(M):
    for side, sx in (("L", +1.0), ("R", -1.0)):
        b_th, b_sh, b_ft = f"{side}_Thigh", f"{side}_Shin", f"{side}_Foot"
        # Crimson R15 pants thigh
        add_box(f"{side}_ThighBlock", (sx * 0.96, 0.0, 2.82), (1.28, 1.48, 1.56), M["CoatRed"], b_th, bevel=0.09)
        # Heavy cuffed scuffed dark leather boot shin + brass knee buckle
        add_box(f"{side}_BootCuff",   (sx * 0.96, 0.0, 1.98), (1.40, 1.60, 0.34), M["FurWhite"], b_sh, bevel=0.07)
        add_box(f"{side}_BootShin",   (sx * 0.96, 0.0, 1.24), (1.32, 1.52, 1.22), M["Leather"], b_sh, bevel=0.07)
        add_box(f"{side}_BootStrap",  (sx * 0.96, -0.76, 1.38), (0.68, 0.16, 0.18), M["Brass"], b_sh, bevel=0.02)
        # Heavy boot foot + chunky rubber tread sole grounded cleanly at Z = 0.0!
        add_box(f"{side}_BootFoot",   (sx * 0.96, -0.26, 0.44), (1.34, 2.02, 0.54), M["Leather"], b_ft, bevel=0.07)
        add_box(f"{side}_BootSole",   (sx * 0.96, -0.26, 0.12), (1.40, 2.10, 0.24), M["DarkIron"], b_ft, bevel=0.03)
        for ty in (-1.12, -0.68, -0.24, 0.20, 0.62):
            add_box(f"{side}_Tread_{ty}", (sx * 0.96, ty, 0.03), (1.38, 0.18, 0.06), M["MouthDark"], b_ft, bevel=0.01)

        # Flexible cyan coolant nerve: Pelvis -> Thigh
        pa, pb = (sx * 0.72, 0.55, 3.85), (sx * 0.96, 0.72, 2.65)
        add_curve_tube(f"{side}_HipNerve", [pa, (sx * 1.15, 0.88, 3.25), pb], 0.068, M["CryoGlow"], ("GRADIENT", "Pelvis", b_th, pa, pb))


# ---------------------------------------------------------------------------
# Armature, Smooth Gradient Skinning & UV
# ---------------------------------------------------------------------------
def build_armature():
    arm_data = bpy.data.armatures.new(NAME + "_ArmData")
    arm_obj = bpy.data.objects.new(NAME + "_Armature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones
    created = {}
    for bname, parent, head, tail in BONES:
        b = eb.new(bname)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent:
            b.parent = created[parent]
        created[bname] = b
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def smoothstep(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def apply_weight_spec(obj, weight_spec):
    def get_vg(name):
        return obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name)

    if isinstance(weight_spec, str):
        vg = get_vg(weight_spec)
        idxs = [v.index for v in obj.data.vertices]
        if idxs:
            vg.add(idxs, 1.0, "REPLACE")
        return

    if weight_spec[0] == "GRADIENT":
        _, b_a, b_b, p0, p1 = weight_spec
        a, b = Vector(p0), Vector(p1)
        ab = b - a
        denom = max(ab.length_squared, 1e-6)
        vga, vgb = get_vg(b_a), get_vg(b_b)
        mw = obj.matrix_world
        for v in obj.data.vertices:
            wp = mw @ v.co
            t = smoothstep((wp - a).dot(ab) / denom)
            if t < 0.999:
                vga.add([v.index], 1.0 - t, "REPLACE")
            if t > 0.001:
                vgb.add([v.index], t, "REPLACE")


def assign_weights_and_join(arm_obj):
    mesh_objs = []
    for obj, wspec in PARTS:
        if obj is None or obj.type != "MESH":
            continue
        apply_weight_spec(obj, wspec)
        mesh_objs.append(obj)

    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = NAME
    bpy.ops.object.shade_smooth()

    zs = [v.co.z for v in joined.data.vertices]
    min_z = min(zs)
    if abs(min_z) > 1e-4:
        for v in joined.data.vertices:
            v.co.z -= min_z
        joined.data.update()

    unweighted = sum(1 for v in joined.data.vertices if len(v.groups) == 0)

    joined.parent = arm_obj
    mod = joined.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    bpy.ops.object.select_all(action="DESELECT")
    joined.select_set(True)
    bpy.context.view_layer.objects.active = joined
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.004, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")

    return joined, unweighted


def triangle_count(obj):
    me = obj.data
    me.calc_loop_triangles()
    return len(me.loop_triangles)


# ---------------------------------------------------------------------------
# Fast crisp PBR bake (Color, Normal, Roughness, Metalness)
# ---------------------------------------------------------------------------
def bake_pbr_maps(obj, tex_size=1024):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 8
    sc.render.bake.margin = 4
    sc.render.bake.use_clear = True

    def add_bake_node_all(img):
        nodes = []
        for mat in obj.data.materials:
            if not mat or not mat.use_nodes:
                continue
            nt = mat.node_tree
            tn = nt.nodes.new("ShaderNodeTexImage")
            tn.name = "__BAKE_TARGET__"
            tn.image = img
            for n in nt.nodes:
                n.select = False
            tn.select = True
            nt.nodes.active = tn
            nodes.append((nt, tn))
        return nodes

    def remove_bake_nodes(nodes):
        for nt, tn in nodes:
            if tn.name in nt.nodes:
                nt.nodes.remove(tn)

    def make_img(suffix, non_color=False):
        img = bpy.data.images.new(f"{NAME}_{suffix}", width=tex_size, height=tex_size, alpha=False)
        if non_color:
            img.colorspace_settings.name = "Non-Color"
        return img

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    saved_links = []
    temp_nodes = []
    for mat in obj.data.materials:
        if not mat or not mat.use_nodes:
            continue
        nt = mat.node_tree
        out = next((n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"), None)
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if not out or not bsdf:
            continue
        orig_link = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].is_linked else None
        saved_links.append((nt, out, orig_link))
        em = nt.nodes.new("ShaderNodeEmission")
        temp_nodes.append((nt, em))
        if mat.get("is_emissive", False):
            bc = mat.get("bake_color", [0.2, 0.9, 1.0])
            em.inputs["Color"].default_value = (bc[0], bc[1], bc[2], 1.0)
        else:
            src = bsdf.inputs["Base Color"].links[0].from_socket if bsdf.inputs["Base Color"].is_linked else None
            if src:
                nt.links.new(src, em.inputs["Color"])
            else:
                em.inputs["Color"].default_value = bsdf.inputs["Base Color"].default_value
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])

    for suffix, nc, prop in (("Color", False, None), ("Roughness", True, "bake_roughness"), ("Metalness", True, "bake_metallic")):
        if prop is not None:
            for mat in obj.data.materials:
                if not mat or not mat.use_nodes:
                    continue
                nt = mat.node_tree
                em = next((n for n in nt.nodes if n.type == "EMISSION"), None)
                if not em:
                    continue
                for l in list(em.inputs["Color"].links):
                    nt.links.remove(l)
                val = float(mat.get(prop, 0.0))
                em.inputs["Color"].default_value = (val, val, val, 1.0)
        img = make_img(suffix, non_color=nc)
        bn = add_bake_node_all(img)
        bpy.ops.object.bake(type="EMIT")
        remove_bake_nodes(bn)
        img.filepath_raw = os.path.join(OUT_DIR, f"{NAME}_{suffix}.png")
        img.file_format = "PNG"
        img.save()

    for nt, out, orig_link in saved_links:
        if orig_link:
            nt.links.new(orig_link, out.inputs["Surface"])
    for nt, em in temp_nodes:
        nt.nodes.remove(em)

    img_nrm = make_img("Normal", non_color=True)
    bn = add_bake_node_all(img_nrm)
    bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
    remove_bake_nodes(bn)
    img_nrm.filepath_raw = os.path.join(OUT_DIR, f"{NAME}_Normal.png")
    img_nrm.file_format = "PNG"
    img_nrm.save()
    log("Baked all 4 PBR maps (Color, Roughness, Metalness, Normal)")


# ---------------------------------------------------------------------------
# 6 Pro-Animator Bezier-Eased Actions (world-aligned Euler + world-space loc)
# ---------------------------------------------------------------------------
ACTIONS_META = []


def _reset_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)


def _key_bone(arm_obj, bname, frame, rot_deg=None, loc=None, scale=None):
    pb = arm_obj.pose.bones.get(bname)
    if not pb:
        return
    pb.rotation_mode = "XYZ"
    r_rest = pb.bone.matrix_local.to_3x3()
    if rot_deg is not None:
        r_world = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix()
        pb.rotation_euler = (r_rest.transposed() @ r_world @ r_rest).to_euler("XYZ")
        pb.keyframe_insert(data_path="rotation_euler", frame=frame)
    if loc is not None:
        pb.location = r_rest.transposed() @ Vector(loc)
        pb.keyframe_insert(data_path="location", frame=frame)
    if scale is not None:
        pb.scale = Vector(scale)
        pb.keyframe_insert(data_path="scale", frame=frame)


def _begin_action(arm_obj, aname, frames, loop=False):
    act = bpy.data.actions.new(aname)
    act.use_fake_user = True
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = act
    _reset_pose(arm_obj)
    ACTIONS_META.append({"name": aname, "frames": frames, "fps": 30, "duration_s": round(frames / 30.0, 2), "loop": loop})
    return act


def _finalize_action(arm_obj, act, frames):
    if hasattr(act, "fcurves"):
        for fc in act.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "BEZIER"
                kp.handle_left_type = "AUTO_CLAMPED"
                kp.handle_right_type = "AUTO_CLAMPED"
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = act.name
    strip = track.strips.new(act.name, 1, act)
    strip.frame_end = frames
    track.mute = True


def build_animations(arm_obj):
    # 1. IDLE (60f loop): heavy frost breath, hat bounce, jaw snarl, pulsing cryo tank
    act = _begin_action(arm_obj, "Idle", 60, loop=True)
    for f in range(0, 61, 5):
        t = (f / 60.0) * math.tau
        s, c, s_lag = math.sin(t), math.cos(t), math.sin(t - 0.65)
        _key_bone(arm_obj, "Pelvis", f, loc=(s * 0.10, 0, c * 0.10))
        _key_bone(arm_obj, "UpperTorso", f, rot_deg=(-c * 3.0, s * 2.0, s * 4.0))
        _key_bone(arm_obj, "Head", f, rot_deg=(c * 4.0, -s * 2.5, -s * 6.0))
        _key_bone(arm_obj, "Jaw", f, rot_deg=(-6.0 * abs(s), 0, 0))
        _key_bone(arm_obj, "Beard_Lower", f, rot_deg=(s_lag * 5.0, 0, 0))
        _key_bone(arm_obj, "Hat_Mid", f, rot_deg=(s_lag * 6.0, 0, c * 4.0))
        _key_bone(arm_obj, "Hat_Tip", f, rot_deg=(s_lag * 10.0, c * 6.0, 0))
        _key_bone(arm_obj, "Core_Glow", f, scale=(1.0 + 0.08 * s, 1.0 + 0.08 * s, 1.0 + 0.08 * s))
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=(-4 + s * 6, 0, 6))
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=(-6 - s * 6, 0, -8))
        _key_bone(arm_obj, "R_Forearm", f, rot_deg=(-12 + s_lag * 6, 0, 0))
        for ci in (1, 2, 3):
            _key_bone(arm_obj, f"R_Claw_{ci}", f, rot_deg=(-8.0 + 10.0 * (0.5 + 0.5 * s), 0, 0))
    _finalize_action(arm_obj, act, 60)

    # 2. WALK (36f loop): heavy boot stomp march, opposite arm swing, hat lag
    act = _begin_action(arm_obj, "Walk", 36, loop=True)
    for f in range(0, 37, 3):
        t = (f / 36.0) * math.tau
        sl, sr = math.sin(t), math.sin(t + math.pi)
        bob = abs(sl) * 0.24
        _key_bone(arm_obj, "Pelvis", f, loc=(sl * 0.14, 0, bob - 0.04), rot_deg=(-3, sl * 4, sl * 5))
        _key_bone(arm_obj, "UpperTorso", f, rot_deg=(-4, -sl * 4, -sl * 7))
        _key_bone(arm_obj, "Hat_Tip", f, rot_deg=(math.sin(t * 2 - 0.8) * 10.0, sl * 6.0, 0))
        _key_bone(arm_obj, "L_Thigh", f, rot_deg=(-sl * 24.0, 0, 0))
        _key_bone(arm_obj, "L_Shin", f, rot_deg=(max(0.0, sl) * 26.0, 0, 0))
        _key_bone(arm_obj, "R_Thigh", f, rot_deg=(-sr * 24.0, 0, 0))
        _key_bone(arm_obj, "R_Shin", f, rot_deg=(max(0.0, sr) * 26.0, 0, 0))
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=(-sr * 22.0, 0, 8))
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=(-sl * 22.0, 0, -8))
        _key_bone(arm_obj, "R_Forearm", f, rot_deg=(-14.0 - max(0.0, sl) * 14.0, 0, 0))
    _finalize_action(arm_obj, act, 36)

    # 3. ATTACK (42f): wind-up raising candy-cane mallet high -> explosive slam -> overshoot -> settle
    act = _begin_action(arm_obj, "Attack", 42, loop=False)
    for f, ploc, urot, lua, lfa, rua, jx, htip in [
        (0,  (0, 0, 0),        (0, 0, 0),    (0, 0, 0),       (0, 0, 0),     (0, 0, 0),    0,   (0, 0, 0)),
        (12, (0, 0.25, 0.08),  (16, 0, -22), (-118, 0, 14),   (-18, 0, 0),   (32, 0, -18), -18, (-16, 0, -12)),
        (21, (0, -0.45, 0.14), (-24, 0, 26), (42, 0, -12),    (-16, 0, 0),   (-48, 0, -24),-24, (24, 0, 14)),
        (26, (0, -0.36, 0.10), (-18, 0, 20), (30, 0, -8),     (-10, 0, 0),   (-36, 0, -18),-14, (14, 0, 8)),
        (35, (0, -0.08, 0.02), (-4, 0, 6),   (8, 0, 0),       (-4, 0, 0),    (-10, 0, -6), -4,  (-6, 0, -4)),
        (42, (0, 0, 0),        (0, 0, 0),    (0, 0, 0),       (0, 0, 0),     (0, 0, 0),    0,   (0, 0, 0)),
    ]:
        _key_bone(arm_obj, "Pelvis", f, loc=ploc)
        _key_bone(arm_obj, "UpperTorso", f, rot_deg=urot)
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=lua)
        _key_bone(arm_obj, "L_Forearm", f, rot_deg=lfa)
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=rua)
        _key_bone(arm_obj, "Jaw", f, rot_deg=(jx, 0, 0))
        _key_bone(arm_obj, "Hat_Tip", f, rot_deg=htip)
    _finalize_action(arm_obj, act, 42)

    # 4. ROAR (48f): chest back, jaw wide snarling, mutated ice-claw skyward, mallet thrust wide
    act = _begin_action(arm_obj, "Roar", 48, loop=False)
    for f, urot, lua, rua, jx, cl in [
        (0,  (0, 0, 0),    (0, 0, 0),      (0, 0, 0),       0,   0),
        (10, (-8, 0, 0),   (14, 0, 12),    (14, 0, -12),    -8,  8),
        (18, (18, 0, 0),   (-58, 0, 42),   (-88, 0, -34),   -30, -16),
        (24, (22, 0, 4),   (-64, 0, 48),   (-96, 0, -38),   -34, -20),
        (30, (18, 0, -4),  (-58, 0, 42),   (-88, 0, -34),   -28, -14),
        (40, (6, 0, 0),    (-18, 0, 16),   (-26, 0, -12),   -10, 0),
        (48, (0, 0, 0),    (0, 0, 0),      (0, 0, 0),       0,   0),
    ]:
        _key_bone(arm_obj, "UpperTorso", f, rot_deg=urot)
        _key_bone(arm_obj, "Head", f, rot_deg=(urot[0] * 0.45, 0, 0))
        _key_bone(arm_obj, "Jaw", f, rot_deg=(jx, 0, 0))
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=lua)
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=rua)
        _key_bone(arm_obj, "Hat_Tip", f, rot_deg=(-urot[0] * 0.9, 0, 0))
        for ci in (1, 2, 3):
            _key_bone(arm_obj, f"R_Claw_{ci}", f, rot_deg=(cl, 0, 0))
    _finalize_action(arm_obj, act, 48)

    # 5. HIT (24f): snappy knockback recoil & hat whip
    act = _begin_action(arm_obj, "Hit", 24, loop=False)
    for f, ploc, urot, htip in [
        (0,  (0, 0, 0),        (0, 0, 0),   (0, 0, 0)),
        (5,  (0, 0.42, 0.04),  (20, 8, -10),(-24, -10, 0)),
        (11, (0, 0.22, 0.0),   (10, -4, 4), (16, 8, 0)),
        (18, (0, 0.06, 0.0),   (2, 0, 0),   (-6, 0, 0)),
        (24, (0, 0, 0),        (0, 0, 0),   (0, 0, 0)),
    ]:
        _key_bone(arm_obj, "Pelvis", f, loc=ploc)
        _key_bone(arm_obj, "UpperTorso", f, rot_deg=urot)
        _key_bone(arm_obj, "Hat_Tip", f, rot_deg=htip)
    _finalize_action(arm_obj, act, 24)

    # 6. DEATH (60f): knees buckle, slams down cleanly, glow dims
    act = _begin_action(arm_obj, "Death", 60, loop=False)
    for f, ploc, prot, urot, cs in [
        (0,  (0, 0, 0),         (0, 0, 0),   (0, 0, 0),   1.0),
        (14, (0, 0.25, -0.35),  (12, 0, 0),  (16, 0, 6),  0.65),
        (32, (0, -0.45, -1.65), (-38, 0, -4),(-26, 0, -4),0.35),
        (48, (0, -0.95, -2.55), (-72, 0, -4),(-34, 0, -6),0.12),
        (60, (0, -0.98, -2.58), (-74, 0, -4),(-36, 0, -6),0.05),
    ]:
        _key_bone(arm_obj, "Pelvis", f, loc=ploc, rot_deg=prot)
        _key_bone(arm_obj, "UpperTorso", f, rot_deg=urot)
        _key_bone(arm_obj, "Core_Glow", f, scale=(cs, cs, cs))
    _finalize_action(arm_obj, act, 60)

    arm_obj.animation_data.action = None
    _reset_pose(arm_obj)
    log(f"Authored {len(ACTIONS_META)} pro-animator actions: {[a['name'] for a in ACTIONS_META]}")


# ---------------------------------------------------------------------------
# Studio verification renders (3 rest views + 3 key action poses)
# ---------------------------------------------------------------------------
def setup_studio_lighting(center):
    sc = bpy.context.scene
    world = bpy.data.worlds.new("StudioWorld")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.48, 0.50, 0.52, 1.0)
        bg.inputs["Strength"].default_value = 1.08

    bpy.ops.mesh.primitive_plane_add(size=260.0, location=(0, 0, -0.002))
    floor = bpy.context.active_object
    floor.name = "__STUDIO_FLOOR__"
    fm = bpy.data.materials.new("__FloorMat__")
    fm.use_nodes = True
    fbsdf = fm.node_tree.nodes.get("Principled BSDF")
    fbsdf.inputs["Base Color"].default_value = (0.46, 0.48, 0.50, 1.0)
    fbsdf.inputs["Roughness"].default_value = 0.88
    floor.data.materials.append(fm)

    def add_area(name, loc, energy, size, color=(1, 1, 1)):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy, ld.size, ld.color = energy, size, color
        lo = bpy.data.objects.new(name, ld)
        sc.collection.objects.link(lo)
        lo.location = Vector(loc)
        lo.rotation_euler = (center - lo.location).to_track_quat("-Z", "Y").to_euler()
        return lo

    l1 = add_area("__KEY__", (-12, -16, 20), 2500, 10, (1.0, 0.96, 0.92))
    l2 = add_area("__FILL__", (14, -10, 14), 1150, 12, (0.86, 0.93, 1.0))
    l3 = add_area("__RIM__", (4, 16, 18), 1800, 10, (0.90, 0.97, 1.0))
    return [floor, l1, l2, l3]


def render_views(obj, arm_obj):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = False
    sc.render.resolution_x = 800
    sc.render.resolution_y = 800
    sc.render.image_settings.file_format = "PNG"
    sc.view_settings.view_transform = "AgX"

    bb = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    center = sum(bb, Vector()) / 8.0
    studio_objs = setup_studio_lighting(center)

    cam_data = bpy.data.cameras.new("__CAM__")
    cam_data.lens = 45
    cam = bpy.data.objects.new("__CAM__", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam

    shots = [
        ("front",       None,     1,  Vector((0.0,  -1.0,  0.06)).normalized(), 25.0),
        ("side",        None,     1,  Vector((-1.0,  0.0,  0.06)).normalized(), 25.0),
        ("3quarter",    None,     1,  Vector((-0.62, -0.78, 0.18)).normalized(), 26.0),
        ("pose_walk",   "Walk",   9,  Vector((-0.72, -0.68, 0.14)).normalized(), 26.0),
        ("pose_attack", "Attack", 21, Vector((-0.60, -0.78, 0.16)).normalized(), 26.5),
        ("pose_roar",   "Roar",   24, Vector((-0.55, -0.82, 0.14)).normalized(), 26.5),
    ]
    rendered = []
    for tag, act_name, frame, dvec, dist in shots:
        if act_name:
            arm_obj.animation_data.action = bpy.data.actions[act_name]
            sc.frame_set(frame)
        else:
            arm_obj.animation_data.action = None
            _reset_pose(arm_obj)
            sc.frame_set(1)
        cam.location = center + dvec * dist
        cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
        path = os.path.join(RENDER_DIR, f"{NAME}_{tag}.png")
        sc.render.filepath = path
        bpy.ops.render.render(write_still=True)
        rendered.append(path)
        log(f"Rendered {path}")

    arm_obj.animation_data.action = None
    _reset_pose(arm_obj)
    sc.frame_set(1)

    for o in studio_objs + [cam]:
        bpy.data.objects.remove(o, do_unlink=True)
    return rendered


# ---------------------------------------------------------------------------
# Export FBX + .blend + manifest.json
# ---------------------------------------------------------------------------
def export_all(obj, arm_obj, unweighted, renders):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    fbx_path = os.path.join(OUT_DIR, f"{NAME}.fbx")
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=True,
        object_types={"ARMATURE", "MESH"},
        add_leaf_bones=False,
        bake_anim=True,
        bake_anim_use_all_actions=True,
        bake_anim_use_nla_strips=False,
        bake_anim_force_startend_keying=True,
        bake_anim_simplify_factor=0.0,
        use_mesh_modifiers=True,
        mesh_smooth_type="FACE",
        axis_forward="-Z",
        axis_up="Y",
        path_mode="COPY",
        embed_textures=False,
    )
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)

    bb = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    xs = [p.x for p in bb]
    ys = [p.y for p in bb]
    zs = [p.z for p in bb]

    manifest = {
        "name": NAME,
        "version": "v2_rebuilt_r15",
        "tris": triangle_count(obj),
        "vertices": len(obj.data.vertices),
        "unweighted_vertices": unweighted,
        "bones": [b[0] for b in BONES],
        "bone_count": len(BONES),
        "actions": ACTIONS_META,
        "action_count": len(ACTIONS_META),
        "bounding_box_blender_studs": {
            "min": [round(min(xs), 3), round(min(ys), 3), round(min(zs), 3)],
            "max": [round(max(xs), 3), round(max(ys), 3), round(max(zs), 3)],
            "size": [round(max(xs) - min(xs), 3), round(max(ys) - min(ys), 3), round(max(zs) - min(zs), 3)],
        },
        "exports": {
            "fbx": f"art/blender/exports/{NAME}/{NAME}.fbx",
            "color": f"art/blender/exports/{NAME}/{NAME}_Color.png",
            "normal": f"art/blender/exports/{NAME}/{NAME}_Normal.png",
            "roughness": f"art/blender/exports/{NAME}/{NAME}_Roughness.png",
            "metalness": f"art/blender/exports/{NAME}/{NAME}_Metalness.png",
        },
        "renders": [os.path.relpath(p, REPO_ROOT).replace("\\", "/") for p in renders],
        "ground_z": round(min(zs), 4),
    }
    with open(os.path.join(OUT_DIR, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    log(f"SUMMARY: tris={manifest['tris']} verts={manifest['vertices']} unweighted={unweighted} bones={len(BONES)} actions={len(ACTIONS_META)} size={manifest['bounding_box_blender_studs']['size']} minZ={manifest['ground_z']}")


def main():
    reset_scene()
    M = make_materials()
    log("Materials initialized")

    build_torso_and_belt(M)
    build_head_beard_and_hat(M)
    build_cryo_backpack(M)
    build_arms_and_mallet(M)
    build_legs_and_boots(M)
    log(f"Built {len(PARTS)} sub-parts")

    arm = build_armature()
    obj, unweighted = assign_weights_and_join(arm)
    log(f"Joined & smooth-skinned: tris={triangle_count(obj)}, unweighted={unweighted}, bones={len(BONES)}")

    bake_pbr_maps(obj, tex_size=1024)
    build_animations(arm)
    renders = render_views(obj, arm)
    export_all(obj, arm, unweighted, renders)


if __name__ == "__main__":
    main()
