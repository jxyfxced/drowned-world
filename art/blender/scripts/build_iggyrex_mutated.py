"""
build_iggyrex_mutated.py
Builds, rigs (31 loose bones), PBR-bakes, animates (6 Bezier-eased actions), renders
6 verification views/poses, and exports IggyRex_Mutated for Drowned World.
Reference: art/blender/refs/post_mutation/02_IggyRex_Mutated.jpg

Usage:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python art/blender/scripts/build_iggyrex_mutated.py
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
OUT_DIR = os.path.join(REPO_ROOT, "art", "blender", "exports", "IggyRex_Mutated")
RENDER_DIR = os.path.join(REPO_ROOT, "art", "blender", "renders")
BLEND_PATH = os.path.join(REPO_ROOT, "art", "blender", "IggyRex_Mutated.blend")
PBR_ROOT = r"C:\drowned-world\art\blender\pbr_library"
NAME = "IggyRex_Mutated"

os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(RENDER_DIR, exist_ok=True)

T0 = time.time()
random.seed(202)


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
# Materials (real CC0 PBR micro-detail + hi-vis vest + mutated crab shell + cyan glow)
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
    rock_norm = load_image_safe(os.path.join(PBR_ROOT, "rock_pitted_mossy", "nor_gl.png"), non_color=True)

    def new_mat(mname, base_rgba, mottle_rgba=None, mottle_fac=0.0, metallic=0.0,
                roughness=0.55, coat=0.0, norm_img=None, norm_strength=0.22,
                box_scale=0.5, emit_rgba=None, emit_strength=0.0):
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

        if mottle_rgba is not None and mottle_fac > 0.0:
            ns = nt.nodes.new("ShaderNodeTexNoise")
            ns.location = (-400, 140)
            ns.inputs["Scale"].default_value = 3.8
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

    mats["LizardGreen"] = new_mat(
        "Mat_LizardGreen", (0.19, 0.39, 0.12, 1.0), mottle_rgba=(0.11, 0.25, 0.075, 1.0), mottle_fac=0.55,
        metallic=0.0, roughness=0.54, coat=0.14, norm_img=rock_norm, norm_strength=0.22, box_scale=0.65
    )
    mats["BellyLime"] = new_mat(
        "Mat_BellyLime", (0.44, 0.56, 0.22, 1.0), mottle_rgba=(0.32, 0.44, 0.16, 1.0), mottle_fac=0.40,
        metallic=0.0, roughness=0.58, norm_img=rock_norm, norm_strength=0.16, box_scale=0.75
    )
    mats["HardHat"] = new_mat(
        "Mat_HardHat", (0.95, 0.32, 0.02, 1.0),
        metallic=0.04, roughness=0.28, coat=0.50, norm_strength=0.0
    )
    mats["VestOrange"] = new_mat(
        "Mat_VestOrange", (0.86, 0.26, 0.03, 1.0), mottle_rgba=(0.68, 0.18, 0.02, 1.0), mottle_fac=0.32,
        metallic=0.0, roughness=0.84, norm_img=rock_norm, norm_strength=0.14, box_scale=0.95
    )
    mats["ReflectSilver"] = new_mat(
        "Mat_ReflectSilver", (0.72, 0.75, 0.74, 1.0),
        metallic=0.45, roughness=0.24, coat=0.40
    )
    mats["ReflectYellow"] = new_mat(
        "Mat_ReflectYellow", (0.88, 0.82, 0.12, 1.0),
        metallic=0.05, roughness=0.42
    )
    mats["Mustache"] = new_mat(
        "Mat_Mustache", (0.11, 0.068, 0.042, 1.0),
        metallic=0.0, roughness=0.82, norm_img=rock_norm, norm_strength=0.20, box_scale=1.2
    )
    mats["CrabRed"] = new_mat(
        "Mat_CrabRed", (0.58, 0.10, 0.042, 1.0), mottle_rgba=(0.38, 0.055, 0.022, 1.0), mottle_fac=0.68,
        metallic=0.06, roughness=0.36, coat=0.32, norm_img=rock_norm, norm_strength=0.30, box_scale=0.55
    )
    mats["CrabBrown"] = new_mat(
        "Mat_CrabBrown", (0.34, 0.13, 0.065, 1.0),
        metallic=0.04, roughness=0.50, norm_img=rock_norm, norm_strength=0.24, box_scale=0.65
    )
    mats["BoneSpike"] = new_mat(
        "Mat_BoneSpike", (0.74, 0.65, 0.44, 1.0),
        metallic=0.02, roughness=0.46, coat=0.12
    )
    mats["DarkTip"] = new_mat(
        "Mat_DarkTip", (0.065, 0.048, 0.040, 1.0),
        metallic=0.08, roughness=0.28, coat=0.45
    )
    mats["EyeYellow"] = new_mat(
        "Mat_EyeYellow", (0.88, 0.86, 0.28, 1.0),
        metallic=0.0, roughness=0.16, coat=0.75
    )
    mats["MouthDark"] = new_mat(
        "Mat_MouthDark", (0.05, 0.04, 0.04, 1.0), metallic=0.0, roughness=0.85
    )
    mats["Tooth"] = new_mat(
        "Mat_Tooth", (0.82, 0.80, 0.72, 1.0), metallic=0.0, roughness=0.36
    )
    mats["TealGlow"] = new_mat(
        "Mat_TealGlow", (0.08, 0.94, 0.82, 1.0),
        metallic=0.05, roughness=0.14, emit_rgba=(0.08, 0.98, 0.86, 1.0), emit_strength=3.4
    )
    return mats


# ---------------------------------------------------------------------------
# Geometry builders with smooth multi-bone gradient weights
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
# 31-Bone Loose Roblox R15-Compatible Armature
# ---------------------------------------------------------------------------
BONES = [
    ("Root",         None,         (0.0,  0.0,  0.0),  (0.0,  0.0,  1.0)),
    ("Pelvis",       "Root",       (0.0,  0.0,  3.25), (0.0,  0.0,  4.10)),
    ("LowerTorso",   "Pelvis",     (0.0,  0.0,  4.10), (0.0,  0.0,  5.25)),
    ("UpperTorso",   "LowerTorso", (0.0,  0.0,  5.25), (0.0,  0.0,  6.95)),
    ("Head",         "UpperTorso", (0.0,  0.0,  6.95), (0.0, -0.15, 8.75)),
    ("Jaw",          "Head",       (0.0, -0.65, 7.62), (0.0, -2.15, 7.45)),
    ("HardHat",      "Head",       (0.0,  0.05, 8.85), (0.0,  0.05, 9.85)),
    ("Mustache_L",   "Head",       (0.18,-2.05, 7.72), (0.85,-1.78, 7.80)),
    ("Mustache_R",   "Head",       (-0.18,-2.05,7.72), (-0.85,-1.78,7.80)),

    # Glowing Dorsal Spines
    ("SpineGlow_1",  "UpperTorso", (0.0,  0.98, 6.55), (0.0,  1.72, 6.95)),
    ("SpineGlow_2",  "UpperTorso", (0.0,  1.02, 5.82), (0.0,  1.88, 6.12)),
    ("SpineGlow_3",  "LowerTorso", (0.0,  1.02, 5.05), (0.0,  1.82, 5.22)),

    # Articulated Lizard Tail
    ("Tail_1",       "Pelvis",     (0.0,  0.92, 3.35), (0.0,  2.15, 2.75)),
    ("Tail_2",       "Tail_1",     (0.0,  2.15, 2.75), (0.0,  3.35, 2.02)),
    ("Tail_3",       "Tail_2",     (0.0,  3.35, 2.02), (0.0,  4.45, 1.85)),

    # Left Arm (+X, authentic Roblox green R15 arm w/ C-shaped hand!)
    ("L_Shoulder",   "UpperTorso", (1.48, 0.0, 6.45),  (2.05, 0.0, 6.38)),
    ("L_UpperArm",   "L_Shoulder", (2.05, 0.0, 6.38),  (2.12, 0.0, 4.78)),
    ("L_Forearm",    "L_UpperArm", (2.12, 0.0, 4.78),  (2.18,-0.08, 3.32)),
    ("L_Hand",       "L_Forearm",  (2.18,-0.08, 3.32), (2.18,-0.12, 2.38)),

    # Right Arm (-X, massive mutated spiked red crab-claw!)
    ("R_Shoulder",   "UpperTorso", (-1.48, 0.0, 6.45), (-2.12, 0.0, 6.32)),
    ("R_UpperArm",   "R_Shoulder", (-2.12, 0.0, 6.32), (-2.38,-0.08, 4.65)),
    ("R_ElbowNerve", "R_UpperArm", (-2.22, 0.35, 4.82),(-2.45,-0.25, 4.42)),
    ("R_Forearm",    "R_UpperArm", (-2.38,-0.08, 4.65),(-2.55,-0.28, 3.15)),
    ("R_ClawPalm",   "R_Forearm",  (-2.55,-0.28, 3.15),(-2.48,-0.52, 2.05)),
    ("R_ClawJaw",    "R_ClawPalm", (-2.12,-0.52, 2.52),(-1.95,-0.62, 1.48)),

    # Boxy R15 Lizard Legs + 3-toed clawed feet grounded at Z = 0.0
    ("L_Thigh",      "Pelvis",     (0.84, 0.0, 3.35),  (0.84, 0.0, 1.85)),
    ("L_Shin",       "L_Thigh",    (0.84, 0.0, 1.85),  (0.84, 0.0, 0.62)),
    ("L_Foot",       "L_Shin",     (0.84, 0.0, 0.62),  (0.84,-0.85, 0.18)),

    ("R_Thigh",      "Pelvis",     (-0.84, 0.0, 3.35), (-0.84, 0.0, 1.85)),
    ("R_Shin",       "R_Thigh",    (-0.84, 0.0, 1.85), (-0.84, 0.0, 0.62)),
    ("R_Foot",       "R_Shin",     (-0.84, 0.0, 0.62), (-0.84,-0.85, 0.18)),
]


# ---------------------------------------------------------------------------
# Build Iggy Rex (Mutated Boss) matching 02_IggyRex_Mutated.jpg closely
# ---------------------------------------------------------------------------
def build_torso_vest_and_spines(M):
    # Chunky blocky R15 green lizard torso
    add_box("PelvisBlock", (0, 0.0, 3.65), (2.78, 1.66, 0.86), M["LizardGreen"], "Pelvis", bevel=0.07)
    add_box("BellyCrotch", (0, -0.84, 3.62), (0.68, 0.14, 0.78), M["BellyLime"], "Pelvis", bevel=0.03)
    add_box("LowerTorsoBlock", (0, 0.0, 4.65), (2.82, 1.70, 1.24), M["LizardGreen"], "LowerTorso", bevel=0.08)
    add_box("UpperTorsoBlock", (0, 0.0, 5.95), (3.08, 1.78, 1.76), M["LizardGreen"], "UpperTorso", bevel=0.09)

    # Torn Orange Hi-Vis Safety Vest wrapping torso cleanly
    add_box("VestBack", (0, 0.10, 5.38), (3.16, 1.72, 2.74), M["VestOrange"], "UpperTorso", bevel=0.08)
    # Front left/right vest panels leaving V-neck chest opening showing lime belly scales!
    for sx in (-1, 1):
        add_box(f"VestFront_{sx}", (sx * 0.94, -0.84, 5.34), (1.18, 0.24, 2.66), M["VestOrange"], "UpperTorso", bevel=0.05)
        # Vertical silver/yellow reflective stripes (front & back)
        add_box(f"ReflVF_{sx}", (sx * 0.92, -0.96, 5.42), (0.28, 0.06, 2.48), M["ReflectSilver"], "UpperTorso", bevel=0.01)
        add_box(f"ReflVFY_{sx}",(sx * 0.92, -0.975,5.42), (0.09, 0.04, 2.48), M["ReflectYellow"], "UpperTorso", bevel=0.0)
        add_box(f"ReflVB_{sx}", (sx * 0.92,  0.96, 5.42), (0.28, 0.06, 2.48), M["ReflectSilver"], "UpperTorso", bevel=0.01)
        # Front cargo pockets (bound to UpperTorso so entire vest moves as ONE crisp jacket!)
        add_box(f"VestPocket_{sx}", (sx * 0.96, -0.96, 4.48), (0.78, 0.12, 0.56), M["VestOrange"], "UpperTorso", bevel=0.03)
    # Horizontal reflective waist band around entire vest
    add_box("ReflWaist", (0, 0.0, 4.86), (3.22, 1.94, 0.28), M["ReflectSilver"], "UpperTorso", bevel=0.02)
    add_box("ReflWaistY", (0, 0.0, 4.86), (3.24, 1.96, 0.09), M["ReflectYellow"], "UpperTorso", bevel=0.0)
    # Lime ribbed lizard chest/belly visible inside V-neck
    add_box("ChestV", (0, -0.82, 5.98), (0.98, 0.20, 1.62), M["BellyLime"], "UpperTorso", bevel=0.04)
    # Diagonal dark claw-tear gashes across orange vest front
    add_box("Tear1", (-0.88, -0.98, 5.92), (0.72, 0.05, 0.10), M["LizardGreen"], "UpperTorso", rot=(0, 0.45, 0), bevel=0.01)
    add_box("Tear2", (0.85,  -0.98, 5.18), (0.64, 0.05, 0.09), M["LizardGreen"], "UpperTorso", rot=(0, -0.38, 0), bevel=0.01)

    # 3 Glowing Cyan Dorsal Spines erupting from the back of the vest!
    for idx, (bz, dr, slen, bname) in enumerate((
        (6.48, (0.0, 0.86, 0.50), 0.92, "SpineGlow_1"),
        (5.78, (0.0, 0.94, 0.34), 1.05, "SpineGlow_2"),
        (5.05, (0.0, 0.96, 0.20), 0.88, "SpineGlow_3"),
    )):
        add_spike(f"DorsalGlow_{idx}", (0.0, 0.92, bz), dr, slen, 0.20, M["TealGlow"], bname, verts=5)


def build_head_hardhat_and_tail(M):
    # Thick seamless green lizard neck cylinder eliminating any gap between torso & head
    add_cyl("NeckBridge", (0.0, 0.02, 6.98), 0.66, 0.58, M["LizardGreen"], "UpperTorso", verts=16)
    # Blocky rounded-cylinder green reptile head
    add_box("HeadMain", (0.0, 0.0, 7.82), (1.72, 1.68, 1.66), M["LizardGreen"], "Head", bevel=0.22, segs=2)
    # Protruding blocky alligator/iguana upper snout
    add_box("SnoutTop", (0.0, -1.32, 7.98), (1.42, 1.56, 0.72), M["LizardGreen"], "Head", bevel=0.16, segs=2)
    add_sphere("NostrilL", (0.34, -2.02, 8.20), (0.12, 0.14, 0.08), M["MouthDark"], "Head", segs=8, rings=6)
    add_sphere("NostrilR", (-0.34,-2.02, 8.20), (0.12, 0.14, 0.08), M["MouthDark"], "Head", segs=8, rings=6)

    # Big round yellow-green reptile eyes w/ dark pupils & brow ridges
    for sx in (-1, 1):
        add_sphere(f"EyeBulb_{sx}", (sx * 0.72, -0.78, 8.38), (0.34, 0.32, 0.36), M["EyeYellow"], "Head", segs=12, rings=8)
        add_sphere(f"Pupil_{sx}",   (sx * 0.78, -1.04, 8.38), (0.14, 0.10, 0.18), M["MouthDark"], "Head", segs=10, rings=7)
        add_box(f"Brow_{sx}",       (sx * 0.68, -0.76, 8.70), (0.50, 0.56, 0.20), M["LizardGreen"], "Head", rot=(0, sx * 0.16, 0), bevel=0.05)

    # Dark recessed mouth + articulated lower reptile jaw + white jagged teeth
    add_box("MouthDark", (0.0, -1.25, 7.56), (1.22, 1.38, 0.34), M["MouthDark"], "Head", bevel=0.04)
    add_box("LowerJaw",  (0.0, -1.28, 7.26), (1.36, 1.52, 0.38), M["BellyLime"], "Jaw", bevel=0.10, segs=2)
    for ti, (tx, ty) in enumerate(((-0.48, -1.78), (-0.18, -1.96), (0.18, -1.96), (0.48, -1.78))):
        add_spike(f"UpTooth_{ti}", (tx, ty, 7.64), (0, 0, -1), 0.24, 0.085, M["Tooth"], "Head", verts=4)
        add_spike(f"LoTooth_{ti}", (tx * 0.9, ty + 0.06, 7.42), (0, 0, 1), 0.22, 0.08, M["Tooth"], "Jaw", verts=4)

    # Iconic dark-brown curled handlebar mustache — wider, thicker, sweeping cleanly over snout grin!
    for side, sx in (("L", +1.0), ("R", -1.0)):
        m_pts = [
            (sx * 0.03, -2.14, 7.80),
            (sx * 0.44, -2.12, 7.76),
            (sx * 0.86, -1.94, 7.56),
            (sx * 1.12, -1.76, 7.74),
        ]
        add_curve_tube(f"Mustache_{side}", m_pts, 0.14, M["Mustache"], f"Mustache_{side}", res_u=5, bevel_res=2)

    # Bright Orange Construction Hard Hat (dome + center rib + curved brim)
    add_sphere("HardHatDome", (0.0, 0.02, 8.95), (1.06, 1.12, 0.84), M["HardHat"], "HardHat", segs=18, rings=10)
    add_box("HardHatRib", (0.0, 0.02, 9.65), (0.28, 1.48, 0.28), M["HardHat"], "HardHat", bevel=0.06)
    add_cyl("HardHatBrim", (0.0, -0.18, 8.84), 1.24, 0.14, M["HardHat"], "HardHat", verts=18)

    # Articulated Lizard Tail (`Tail_1` -> `Tail_2` -> `Tail_3`) w/ overlapping seamless joint balls & dorsal spikes
    t_pts = [
        (0.0, 0.85, 3.38, 0.58, "Tail_1"),
        (0.0, 2.08, 2.75, 0.46, "Tail_1"),
        (0.0, 3.25, 2.06, 0.32, "Tail_2"),
        (0.0, 4.48, 1.85, 0.10, "Tail_3"),
    ]
    for i in range(len(t_pts) - 1):
        a = t_pts[i]
        b = t_pts[i + 1]
        add_rod(f"TailSeg_{i}", a[:3], b[:3], a[3], M["LizardGreen"], a[4], verts=10, r2=b[3])
        if i > 0:
            add_sphere(f"TailJoint_{i}", a[:3], (a[3] * 1.04, a[3] * 1.04, a[3] * 1.04), M["LizardGreen"], a[4], segs=10, rings=7)
        mid = ((a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5, (a[2] + b[2]) * 0.5 + a[3] * 0.72)
        add_spike(f"TailSp_{i}", mid, (0.0, 0.35, 0.94), 0.46 - i * 0.08, 0.12 - i * 0.02, M["LizardGreen"], a[4], verts=4)
    # Flexible nerve conduit at Pelvis -> Tail_1
    pa, pb = (0.0, 0.82, 3.52), (0.0, 1.52, 3.05)
    add_curve_tube("TailBaseNerve", [pa, (0.0, 1.25, 3.18), pb], 0.068, M["TealGlow"], ("GRADIENT", "Pelvis", "Tail_1", pa, pb))


def build_arms(M):
    # LEFT ARM (+X): Authentic blocky green Roblox R15 arm w/ C-SHAPED HAND (NO human fingers!)
    add_box("L_UpperArm", (2.06, 0.0, 5.58), (0.98, 1.06, 1.62), M["LizardGreen"], "L_UpperArm", bevel=0.09)
    add_box("L_Forearm",  (2.14, -0.04, 4.02), (0.96, 1.02, 1.52), M["LizardGreen"], "L_Forearm", bevel=0.09)
    # Classic chunky flat-sided Roblox C-shaped grip hand (clearly reads from front, side & 3/4!)
    add_box("L_HandTop", (2.14, -0.02, 3.12), (0.62, 0.96, 0.30), M["LizardGreen"], "L_Hand", bevel=0.06)
    add_box("L_HandMid", (2.14,  0.34, 2.74), (0.62, 0.30, 0.76), M["LizardGreen"], "L_Hand", bevel=0.06)
    add_box("L_HandBot", (2.14, -0.02, 2.38), (0.62, 0.96, 0.30), M["LizardGreen"], "L_Hand", bevel=0.06)
    add_box("L_HandTipT",(2.14, -0.40, 2.94), (0.60, 0.28, 0.24), M["LizardGreen"], "L_Hand", bevel=0.05)
    add_box("L_HandTipB",(2.14, -0.40, 2.54), (0.60, 0.28, 0.24), M["LizardGreen"], "L_Hand", bevel=0.05)
    # Subtle flexing left shoulder nerve
    la, lb = (1.52, 0.42, 6.22), (2.06, 0.45, 5.88)
    add_curve_tube("L_ShoulderNerve", [la, (1.82, 0.62, 6.08), lb], 0.060, M["TealGlow"], ("GRADIENT", "UpperTorso", "L_UpperArm", la, lb))

    # RIGHT ARM (-X): MASSIVE ARMORED MUTATED SPIKED RED CRAB-CLAW w/ GLOWING CYAN CRACKS!
    add_sphere("R_CrabPauldron", (-2.18, 0.0, 6.18), (0.94, 0.98, 0.88), M["CrabRed"], "R_Shoulder", segs=14, rings=10)
    # Overlapping crab-shell shoulder rim armor plates (breaks up spherical look!)
    add_box("R_ShPlateA", (-2.38, -0.02, 6.26), (1.02, 1.38, 0.34), M["CrabRed"], "R_Shoulder", rot=(0.0, 0.34, 0.0), bevel=0.08)
    add_box("R_ShPlateB", (-2.28, -0.02, 5.76), (0.98, 1.24, 0.30), M["CrabBrown"], "R_Shoulder", rot=(0.0, 0.22, 0.0), bevel=0.07)
    # Sharp bone spikes erupting from crab shoulder
    add_spike("R_ShSpike1", (-2.68, -0.10, 6.65), (-0.52, -0.15, 0.84), 0.82, 0.21, M["BoneSpike"], "R_Shoulder", verts=5)
    add_spike("R_ShSpike2", (-2.88,  0.18, 6.28), (-0.88,  0.22, 0.42), 0.62, 0.17, M["BoneSpike"], "R_Shoulder", verts=5)
    # Glowing cyan mutation crack clearly proud of outer crab shoulder armor!
    add_curve_tube("R_ShCrack", [(-2.52, -0.88, 6.52), (-3.06, -0.58, 6.18), (-2.94, 0.22, 5.95)], 0.075, M["TealGlow"], "R_Shoulder")

    # Segmented brownish-red upper arm elbow joint
    add_rod("R_UpperCrab", (-2.18, 0.0, 5.75), (-2.42, -0.08, 4.55), 0.58, M["CrabBrown"], "R_UpperArm", verts=12, r2=0.52)

    # Flexing glowing teal nerves: UpperTorso -> R_UpperArm & R_UpperArm -> R_ElbowNerve -> R_Forearm
    ra1, rb1 = (-1.52, 0.42, 6.22), (-2.18, 0.42, 5.82)
    add_curve_tube("R_ShoulderNerve", [ra1, (-1.85, 0.65, 6.02), rb1], 0.072, M["TealGlow"], ("GRADIENT", "UpperTorso", "R_UpperArm", ra1, rb1))
    ea, em, eb = (-2.25, 0.38, 5.38), (-2.38, 0.52, 4.62), (-2.55, 0.25, 3.85)
    add_curve_tube("R_ElbowNerveTube", [ea, em, eb], 0.075, M["TealGlow"], ("GRADIENT", "R_UpperArm", "R_Forearm", ea, eb))

    # Massive chunky spiked RED CRAB-CLAW forearm / crusher palm (tapered crustacean profile!)
    add_sphere("R_ClawForearm", (-2.58, -0.22, 3.68), (0.88, 1.02, 1.24), M["CrabRed"], "R_Forearm", segs=16, rings=10)
    add_spike("R_ClawSp1", (-3.32, -0.18, 4.08), (-0.92, -0.10, 0.36), 0.62, 0.17, M["BoneSpike"], "R_Forearm", verts=5)
    add_spike("R_ClawSp2", (-3.30, -0.32, 3.38), (-0.94, -0.22, -0.15), 0.54, 0.16, M["BoneSpike"], "R_Forearm", verts=5)
    # Glowing cyan fissure crack clearly proud of outer crab forearm!
    add_curve_tube("R_ClawCrack", [(-3.18, -0.78, 4.42), (-3.50, -0.58, 3.68), (-3.26, -0.42, 2.95)], 0.076, M["TealGlow"], "R_Forearm")

    # Giant curved outer upper pincer tapering to sleek dark glossy charcoal blade
    p0, p1, p2 = (-2.84, -0.30, 2.86), (-3.04, -0.62, 1.78), (-2.52, -0.84, 1.04)
    add_rod("R_PincerTopA", p0, p1, 0.48, M["CrabRed"], "R_ClawPalm", verts=10, r2=0.33)
    add_rod("R_PincerTopTip", p1, p2, 0.31, M["DarkTip"], "R_ClawPalm", verts=9, r2=0.045)

    # Articulated inner lower pincer jaw (`R_ClawJaw`) — sleek curved crusher blade
    j0, j1, j2 = (-2.12, -0.40, 2.66), (-1.86, -0.64, 1.78), (-2.20, -0.82, 1.18)
    add_rod("R_PincerJawA", j0, j1, 0.34, M["CrabRed"], "R_ClawJaw", verts=10, r2=0.24)
    add_rod("R_PincerJawTip", j1, j2, 0.23, M["DarkTip"], "R_ClawJaw", verts=9, r2=0.04)


def build_legs_and_feet(M):
    for side, sx in (("L", +1.0), ("R", -1.0)):
        b_th, b_sh, b_ft = f"{side}_Thigh", f"{side}_Shin", f"{side}_Foot"
        add_box(f"{side}_ThighBlock", (sx * 0.84, 0.0, 2.62), (1.14, 1.38, 1.48), M["LizardGreen"], b_th, bevel=0.08)
        add_box(f"{side}_ShinBlock",  (sx * 0.84, 0.0, 1.24), (1.16, 1.36, 1.28), M["LizardGreen"], b_sh, bevel=0.08)
        # Small outer calf reptile spikes
        add_spike(f"{side}_LegSp1", (sx * 1.38, 0.05, 1.48), (sx * 0.92, 0.15, 0.35), 0.38, 0.11, M["LizardGreen"], b_sh, verts=4)
        add_spike(f"{side}_LegSp2", (sx * 1.38, 0.12, 1.02), (sx * 0.94, 0.18, 0.24), 0.34, 0.10, M["LizardGreen"], b_sh, verts=4)

        # Boxy lizard foot + 3 clawed toes grounded cleanly at Z = 0.0!
        add_box(f"{side}_FootBlock", (sx * 0.84, -0.18, 0.32), (1.20, 1.66, 0.64), M["LizardGreen"], b_ft, bevel=0.08)
        for ti, tx_off in enumerate((-0.36, 0.0, 0.36)):
            add_rod(f"{side}_Toe_{ti}", (sx * 0.84 + tx_off, -0.96, 0.22), (sx * 0.84 + tx_off * 1.1, -1.28, 0.08), 0.16, M["LizardGreen"], b_ft, verts=7, r2=0.11)
            add_rod(f"{side}_Claw_{ti}", (sx * 0.84 + tx_off * 1.1, -1.24, 0.10), (sx * 0.84 + tx_off * 1.15, -1.48, 0.04), 0.10, M["DarkTip"], b_ft, verts=6, r2=0.02)

        # Flexing glowing teal hip nerve: Pelvis -> Thigh
        pa, pb = (sx * 0.65, 0.45, 3.55), (sx * 0.84, 0.62, 2.38)
        add_curve_tube(f"{side}_HipNerve", [pa, (sx * 0.98, 0.78, 2.95), pb], 0.062, M["TealGlow"], ("GRADIENT", "Pelvis", b_th, pa, pb))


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
            bc = mat.get("bake_color", [0.1, 0.95, 0.85])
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
    # 1. IDLE (60f loop): reptile breath, snapping crab claw, swaying tail, twitching mustache
    act = _begin_action(arm_obj, "Idle", 60, loop=True)
    for f in range(0, 61, 5):
        t = (f / 60.0) * math.tau
        s, c, s_lag = math.sin(t), math.cos(t), math.sin(t - 0.6)
        _key_bone(arm_obj, "Pelvis", f, loc=(s * 0.08, 0, c * 0.10))
        _key_bone(arm_obj, "UpperTorso", f, rot_deg=(-c * 3.0, s * 2.0, s * 4.0))
        _key_bone(arm_obj, "Head", f, rot_deg=(c * 4.0, 0, -s * 6.0))
        _key_bone(arm_obj, "Jaw", f, rot_deg=(-5.0 * abs(s), 0, 0))
        _key_bone(arm_obj, "Tail_1", f, rot_deg=(0, 0, s * 10.0))
        _key_bone(arm_obj, "Tail_2", f, rot_deg=(0, 0, s_lag * 14.0))
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=(-4 - s * 6, 0, -6))
        _key_bone(arm_obj, "R_ClawJaw", f, rot_deg=(8.0 + 12.0 * abs(math.sin(t)), 0, 0))
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=(-2 + s * 5, 0, 5))
    _finalize_action(arm_obj, act, 60)

    # 2. WALK (36f loop): heavy lizard-gator march, opposite arm swing, lashing tail
    act = _begin_action(arm_obj, "Walk", 36, loop=True)
    for f in range(0, 37, 3):
        t = (f / 36.0) * math.tau
        sl, sr = math.sin(t), math.sin(t + math.pi)
        bob = abs(sl) * 0.22
        _key_bone(arm_obj, "Pelvis", f, loc=(sl * 0.14, 0, bob - 0.04), rot_deg=(-3, sl * 4, sl * 6))
        _key_bone(arm_obj, "UpperTorso", f, rot_deg=(-4, -sl * 4, -sl * 8))
        _key_bone(arm_obj, "Tail_1", f, rot_deg=(0, 0, -sl * 14.0))
        _key_bone(arm_obj, "Tail_2", f, rot_deg=(0, 0, -math.sin(t - 0.7) * 18.0))
        _key_bone(arm_obj, "L_Thigh", f, rot_deg=(-sl * 24.0, 0, 0))
        _key_bone(arm_obj, "L_Shin", f, rot_deg=(max(0.0, sl) * 26.0, 0, 0))
        _key_bone(arm_obj, "R_Thigh", f, rot_deg=(-sr * 24.0, 0, 0))
        _key_bone(arm_obj, "R_Shin", f, rot_deg=(max(0.0, sr) * 26.0, 0, 0))
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=(-sr * 22.0, 0, 6))
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=(-sl * 24.0, 0, -8))
    _finalize_action(arm_obj, act, 36)

    # 3. ATTACK (42f): wind-up twisting right crab claw back -> explosive lunge clamp!
    act = _begin_action(arm_obj, "Attack", 42, loop=False)
    for f, ploc, urot, rua, rfa, cjaw, jx, tailz in [
        (0,  (0, 0, 0),        (0, 0, 0),    (0, 0, 0),     (0, 0, 0),   0,   0,   0),
        (11, (0, 0.25, 0.08),  (14, 0, -22), (38, 0, -26),  (-14, 0, 0), -26, -16, -20),
        (20, (0, -0.46, 0.16), (-18, 0, 24), (-78, 0, 14),  (-22, 0, 0), 22,  -26, 24),
        (26, (0, -0.36, 0.12), (-14, 0, 18), (-64, 0, 10),  (-18, 0, 0), 28,  -18, 18),
        (35, (0, -0.08, 0.02), (-4, 0, 6),   (-18, 0, 0),   (-6, 0, 0),  8,   -6,  6),
        (42, (0, 0, 0),        (0, 0, 0),    (0, 0, 0),     (0, 0, 0),   0,   0,   0),
    ]:
        _key_bone(arm_obj, "Pelvis", f, loc=ploc)
        _key_bone(arm_obj, "UpperTorso", f, rot_deg=urot)
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=rua)
        _key_bone(arm_obj, "R_Forearm", f, rot_deg=rfa)
        _key_bone(arm_obj, "R_ClawJaw", f, rot_deg=(cjaw, 0, 0))
        _key_bone(arm_obj, "Jaw", f, rot_deg=(jx, 0, 0))
        _key_bone(arm_obj, "Tail_1", f, rot_deg=(0, 0, tailz))
        _key_bone(arm_obj, "Tail_2", f, rot_deg=(0, 0, tailz * 1.1))
    _finalize_action(arm_obj, act, 42)

    # 4. ROAR (48f): head thrown back snarling, giant crab claw skyward snapping, tail whip
    act = _begin_action(arm_obj, "Roar", 48, loop=False)
    for f, urot, rua, lua, jx, cjaw, tz in [
        (0,  (0, 0, 0),    (0, 0, 0),     (0, 0, 0),    0,   0,   0),
        (10, (-8, 0, 0),   (14, 0, -12),  (12, 0, 10),  -8,  8,   -10),
        (18, (16, 0, 0),   (-92, 0, -32), (-42, 0, 34), -30, -28, 22),
        (24, (20, 0, 4),   (-98, 0, -36), (-48, 0, 38), -34, -32, -24),
        (30, (16, 0, -4),  (-92, 0, -32), (-42, 0, 34), -26, -24, 20),
        (40, (6, 0, 0),    (-26, 0, -10), (-14, 0, 12), -8,  0,   0),
        (48, (0, 0, 0),    (0, 0, 0),     (0, 0, 0),    0,   0,   0),
    ]:
        _key_bone(arm_obj, "UpperTorso", f, rot_deg=urot)
        _key_bone(arm_obj, "Head", f, rot_deg=(urot[0] * 0.55, 0, 0))
        _key_bone(arm_obj, "Jaw", f, rot_deg=(jx, 0, 0))
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=rua)
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=lua)
        _key_bone(arm_obj, "R_ClawJaw", f, rot_deg=(cjaw, 0, 0))
        _key_bone(arm_obj, "Tail_1", f, rot_deg=(0, 0, tz))
        _key_bone(arm_obj, "Tail_2", f, rot_deg=(0, 0, -tz * 0.8))
    _finalize_action(arm_obj, act, 48)

    # 5. HIT (24f)
    act = _begin_action(arm_obj, "Hit", 24, loop=False)
    for f, ploc, urot in [
        (0,  (0, 0, 0),       (0, 0, 0)),
        (5,  (0, 0.38, 0.04), (18, 8, -10)),
        (11, (0, 0.20, 0.0),  (10, -4, 4)),
        (18, (0, 0.06, 0.0),  (2, 0, 0)),
        (24, (0, 0, 0),       (0, 0, 0)),
    ]:
        _key_bone(arm_obj, "Pelvis", f, loc=ploc)
        _key_bone(arm_obj, "UpperTorso", f, rot_deg=urot)
    _finalize_action(arm_obj, act, 24)

    # 6. DEATH (60f)
    act = _begin_action(arm_obj, "Death", 60, loop=False)
    for f, ploc, prot, urot in [
        (0,  (0, 0, 0),         (0, 0, 0),   (0, 0, 0)),
        (14, (0, 0.25, -0.35),  (10, 0, 0),  (14, 0, 6)),
        (32, (0, -0.45, -1.55), (-38, 0, -4),(-26, 0, -4)),
        (48, (0, -0.92, -2.42), (-72, 0, -4),(-34, 0, -6)),
        (60, (0, -0.95, -2.46), (-74, 0, -4),(-36, 0, -6)),
    ]:
        _key_bone(arm_obj, "Pelvis", f, loc=ploc, rot_deg=prot)
        _key_bone(arm_obj, "UpperTorso", f, rot_deg=urot)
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
        ("front",       None,     1,  Vector((0.0,  -1.0,  0.06)).normalized(), 23.0),
        ("side",        None,     1,  Vector((-1.0,  0.0,  0.06)).normalized(), 23.0),
        ("3quarter",    None,     1,  Vector((-0.62, -0.78, 0.18)).normalized(), 24.0),
        ("pose_walk",   "Walk",   9,  Vector((-0.72, -0.68, 0.14)).normalized(), 24.0),
        ("pose_attack", "Attack", 20, Vector((-0.60, -0.78, 0.16)).normalized(), 24.5),
        ("pose_roar",   "Roar",   24, Vector((-0.55, -0.82, 0.14)).normalized(), 24.5),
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
        "version": "v1_r15",
        "source_ref": "art/blender/refs/post_mutation/02_IggyRex_Mutated.jpg",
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

    build_torso_vest_and_spines(M)
    build_head_hardhat_and_tail(M)
    build_arms(M)
    build_legs_and_feet(M)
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
