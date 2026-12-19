"""
build_shellback_mutated.py
Builds, rigs (39 loose bones), PBR-bakes, animates (6 Bezier-eased actions), renders
6 verification views/poses, and exports Shellback_Mutated for Drowned World.
Reference: art/blender/refs/post_mutation/01_Shellback_Mutated.jpg

Usage:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python art/blender/scripts/build_shellback_mutated.py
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
OUT_DIR = os.path.join(REPO_ROOT, "art", "blender", "exports", "Shellback_Mutated")
RENDER_DIR = os.path.join(REPO_ROOT, "art", "blender", "renders")
BLEND_PATH = os.path.join(REPO_ROOT, "art", "blender", "Shellback_Mutated.blend")
ROCK_PBR_DIR = r"C:\drowned-world\art\blender\pbr_library\rock_pitted_mossy"
NAME = "Shellback_Mutated"

os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(RENDER_DIR, exist_ok=True)

T0 = time.time()
random.seed(101)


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
# Materials (real CC0 PBR pitted rock/chitin micro-detail + emissive mutation glow)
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
    p_rough = load_image_safe(os.path.join(ROCK_PBR_DIR, "Rough.png"), non_color=True)
    p_norm = load_image_safe(os.path.join(ROCK_PBR_DIR, "nor_gl.png"), non_color=True)

    def new_mat(mname, base_rgba, second_rgba=None, metallic=0.05, roughness=0.45,
                mottle_mix=0.0, coat=0.18, box_scale=0.35, norm_strength=0.28,
                emit_rgba=None, emit_strength=0.0):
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

        tex_coord = nt.nodes.new("ShaderNodeTexCoord")
        tex_coord.location = (-850, 0)
        mapping = nt.nodes.new("ShaderNodeMapping")
        mapping.location = (-650, 0)
        mapping.inputs["Scale"].default_value = (box_scale, box_scale, box_scale)
        nt.links.new(tex_coord.outputs["Object"], mapping.inputs["Vector"])

        if second_rgba is not None and mottle_mix > 0.0:
            noise = nt.nodes.new("ShaderNodeTexNoise")
            noise.location = (-400, 120)
            noise.inputs["Scale"].default_value = 3.2
            noise.inputs["Detail"].default_value = 6.0
            noise.inputs["Roughness"].default_value = 0.62
            nt.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])

            ramp = nt.nodes.new("ShaderNodeValToRGB")
            ramp.location = (-180, 120)
            ramp.color_ramp.elements[0].position = 0.34
            ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
            ramp.color_ramp.elements[1].position = 0.68
            ramp.color_ramp.elements[1].color = (mottle_mix, mottle_mix, mottle_mix, 1.0)
            nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])

            mix_col = nt.nodes.new("ShaderNodeMix")
            mix_col.data_type = "RGBA"
            mix_col.location = (30, 180)
            mix_col.inputs["A"].default_value = base_rgba
            mix_col.inputs["B"].default_value = second_rgba
            nt.links.new(ramp.outputs["Color"], mix_col.inputs["Factor"])
            nt.links.new(mix_col.outputs["Result"], bsdf.inputs["Base Color"])
        else:
            bsdf.inputs["Base Color"].default_value = base_rgba

        if p_rough is not None and norm_strength > 0.0:
            img_r = nt.nodes.new("ShaderNodeTexImage")
            img_r.image = p_rough
            img_r.projection = "BOX"
            img_r.projection_blend = 0.25
            img_r.location = (-400, -180)
            nt.links.new(mapping.outputs["Vector"], img_r.inputs["Vector"])
            mix_r = nt.nodes.new("ShaderNodeMix")
            mix_r.data_type = "FLOAT"
            mix_r.location = (30, -160)
            mix_r.inputs["A"].default_value = roughness
            mix_r.inputs["Factor"].default_value = 0.42
            nt.links.new(img_r.outputs["Color"], mix_r.inputs["B"])
            nt.links.new(mix_r.outputs["Result"], bsdf.inputs["Roughness"])
        else:
            bsdf.inputs["Roughness"].default_value = roughness

        if p_norm is not None and norm_strength > 0.0:
            img_n = nt.nodes.new("ShaderNodeTexImage")
            img_n.image = p_norm
            img_n.projection = "BOX"
            img_n.projection_blend = 0.25
            img_n.location = (-400, -450)
            nt.links.new(mapping.outputs["Vector"], img_n.inputs["Vector"])
            nrm = nt.nodes.new("ShaderNodeNormalMap")
            nrm.location = (30, -380)
            nrm.inputs["Strength"].default_value = norm_strength
            nt.links.new(img_n.outputs["Color"], nrm.inputs["Color"])
            nt.links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])

        bsdf.inputs["Metallic"].default_value = metallic
        if "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = coat
        return m

    # Richer terracotta-red mottled crab carapace matching 01_Shellback_Mutated.jpg
    mats["ShellOrange"] = new_mat(
        "Mat_ShellOrange", (0.48, 0.088, 0.032, 1.0), second_rgba=(0.30, 0.045, 0.018, 1.0),
        metallic=0.06, roughness=0.38, mottle_mix=0.72, coat=0.30, box_scale=0.35, norm_strength=0.32
    )
    mats["ShellLightOrange"] = new_mat(
        "Mat_ShellLightOrange", (0.58, 0.125, 0.048, 1.0), second_rgba=(0.40, 0.068, 0.025, 1.0),
        metallic=0.05, roughness=0.36, mottle_mix=0.58, coat=0.26, box_scale=0.42, norm_strength=0.24
    )
    mats["ScreenDark"] = new_mat(
        "Mat_ScreenDark", (0.015, 0.022, 0.025, 1.0),
        metallic=0.10, roughness=0.14, coat=0.70, norm_strength=0.0
    )
    mats["CreamShell"] = new_mat(
        "Mat_CreamShell", (0.66, 0.56, 0.42, 1.0), second_rgba=(0.48, 0.39, 0.29, 1.0),
        metallic=0.02, roughness=0.50, mottle_mix=0.48, coat=0.10, box_scale=0.48, norm_strength=0.22
    )
    mats["SpineBone"] = new_mat(
        "Mat_SpineBone", (0.74, 0.66, 0.52, 1.0), second_rgba=(0.54, 0.44, 0.34, 1.0),
        metallic=0.04, roughness=0.46, mottle_mix=0.38, coat=0.14, box_scale=0.65, norm_strength=0.18
    )
    mats["Obsidian"] = new_mat(
        "Mat_Obsidian", (0.025, 0.028, 0.032, 1.0),
        metallic=0.12, roughness=0.10, coat=0.85, norm_strength=0.0
    )
    mats["DarkTip"] = new_mat(
        "Mat_DarkTip", (0.055, 0.045, 0.040, 1.0), second_rgba=(0.14, 0.09, 0.07, 1.0),
        metallic=0.08, roughness=0.28, mottle_mix=0.35, coat=0.42, norm_strength=0.15
    )
    mats["MonitorMetal"] = new_mat(
        "Mat_MonitorMetal", (0.14, 0.15, 0.16, 1.0),
        metallic=0.82, roughness=0.36, coat=0.10, norm_strength=0.18
    )
    mats["Barnacle"] = new_mat(
        "Mat_Barnacle", (0.62, 0.58, 0.50, 1.0), second_rgba=(0.35, 0.32, 0.28, 1.0),
        metallic=0.0, roughness=0.72, mottle_mix=0.58, coat=0.0, box_scale=0.9, norm_strength=0.45
    )
    mats["TealGlow"] = new_mat(
        "Mat_TealGlow", (0.05, 0.92, 0.78, 1.0),
        metallic=0.05, roughness=0.16, emit_rgba=(0.06, 0.98, 0.82, 1.0), emit_strength=3.6
    )
    mats["NerveGreenTeal"] = new_mat(
        "Mat_NerveGreenTeal", (0.06, 0.78, 0.42, 1.0),
        metallic=0.05, roughness=0.22, emit_rgba=(0.08, 0.86, 0.46, 1.0), emit_strength=2.2
    )
    mats["AmberGlow"] = new_mat(
        "Mat_AmberGlow", (0.98, 0.62, 0.08, 1.0),
        metallic=0.05, roughness=0.16, emit_rgba=(1.0, 0.66, 0.10, 1.0), emit_strength=3.8
    )
    return mats


# ---------------------------------------------------------------------------
# Geometry builders with smooth multi-bone weighting specs
# ---------------------------------------------------------------------------
PARTS = []


def register(obj, mat, weight_spec):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)
    PARTS.append((obj, weight_spec))
    return obj


def add_box(name, loc, size, mat, bone, rot=(0, 0, 0), bevel=0.04, segs=1):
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


def add_spike(name, base, direction, length, base_r, mat, bone, verts=6):
    d = Vector(direction).normalized()
    tip = Vector(base) + d * length
    return add_rod(name, base, tip, base_r, mat, bone, verts=verts, r2=0.02)


def add_sphere(name, loc, scale, mat, bone, segs=16, rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return register(o, mat, bone)


def add_barnacle(name, loc, normal, radius, height, M, bone):
    d = Vector(normal).normalized()
    q = Vector((0, 0, 1)).rotation_difference(d)
    rot = q.to_euler("XYZ")
    add_cyl(name, loc, radius, height, M["Barnacle"], bone, rot=rot, verts=8, r2=radius * 0.52)
    hole_loc = Vector(loc) + d * (height * 0.48)
    add_cyl(f"{name}_hole", hole_loc, radius * 0.34, height * 0.14, M["DarkTip"], bone, rot=rot, verts=7)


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
# 39-Bone Loose Roblox-Compatible Armature
# ---------------------------------------------------------------------------
LEG_SPECS = [
    # (idx, y_root, hip_xyz, knee_xyz, mid_xyz, tip_xyz)  -- defined for LEFT (+X), mirrored for RIGHT (-X)
    (1, -1.05, (2.75, -1.05, 2.75), (4.55, -1.95, 3.65), (5.35, -2.55, 2.15), (5.85, -2.95, 0.0)),
    (2, -0.30, (2.95, -0.30, 2.72), (5.05, -0.65, 3.72), (5.85, -0.82, 2.15), (6.35, -0.95, 0.0)),
    (3,  0.48, (2.82,  0.48, 2.70), (4.85,  0.92, 3.64), (5.65,  1.22, 2.10), (6.10,  1.45, 0.0)),
    (4,  1.22, (2.38,  1.22, 2.68), (4.15,  2.15, 3.48), (4.85,  2.78, 1.98), (5.25,  3.18, 0.0)),
]

BONES = [
    ("Root",          None,    (0.0,  0.0,  0.0),  (0.0,  0.0,  1.0)),
    ("Body",          "Root",  (0.0,  0.0,  2.95), (0.0,  0.0,  4.45)),
    ("Carapace_Glow", "Body",  (0.0, -2.05, 3.35), (0.0, -2.75, 3.65)),
    ("L_Mandible",    "Body",  (0.32,-2.28, 2.95), (0.05,-2.82, 2.62)),
    ("R_Mandible",    "Body",  (-0.32,-2.28, 2.95),(-0.05,-2.82, 2.62)),

    # Eyestalks + Mounted Monitors (L = +X -> Amber, R = -X -> Teal, matching viewer perspective in ref!)
    ("L_Eyestalk",    "Body",  (1.12, -1.78, 4.35), (1.38, -2.05, 6.85)),
    ("L_Monitor",     "L_Eyestalk", (1.22, -2.02, 5.15), (1.22, -2.42, 5.15)),
    ("R_Eyestalk",    "Body",  (-1.12,-1.78, 4.35), (-1.38,-2.05, 6.85)),
    ("R_Monitor",     "R_Eyestalk", (-1.22,-2.02, 5.15), (-1.22,-2.42, 5.15)),

    # Giant Twin Crusher Claws
    ("L_ClawArm",     "Body",  (1.95, -1.55, 2.85), (3.45, -2.45, 2.55)),
    ("L_ClawPalm",    "L_ClawArm", (3.45, -2.45, 2.55), (2.45, -3.55, 1.85)),
    ("L_ClawJaw",     "L_ClawPalm",(2.25, -3.15, 1.55), (1.15, -3.65, 1.25)),

    ("R_ClawArm",     "Body",  (-1.95,-1.55, 2.85), (-3.45,-2.45, 2.55)),
    ("R_ClawPalm",    "R_ClawArm", (-3.45,-2.45, 2.55), (-2.45,-3.55, 1.85)),
    ("R_ClawJaw",     "R_ClawPalm",(-2.25,-3.15, 1.55), (-1.15,-3.65, 1.25)),
]

for side, sx in (("L", +1.0), ("R", -1.0)):
    for idx, _, hip, knee, mid, tip in LEG_SPECS:
        h = (sx * hip[0], hip[1], hip[2])
        k = (sx * knee[0], knee[1], knee[2])
        m = (sx * mid[0], mid[1], mid[2])
        t = (sx * tip[0], tip[1], tip[2])
        BONES.append((f"{side}_Leg{idx}_Hip", "Body", h, k))
        BONES.append((f"{side}_Leg{idx}_Mid", f"{side}_Leg{idx}_Hip", k, m))
        BONES.append((f"{side}_Leg{idx}_Tip", f"{side}_Leg{idx}_Mid", m, t))


# ---------------------------------------------------------------------------
# Model Construction matching 01_Shellback_Mutated.jpg closely
# ---------------------------------------------------------------------------
def build_carapace_and_mouth(M):
    # Main wide flattened crab dome carapace (rich terracotta-red top)
    add_sphere("CarapaceTop", (0.0, 0.05, 3.65), (3.48, 2.38, 1.24), M["ShellOrange"], "Body", segs=22, rings=12)
    # Crisp serrated lateral rim ridge wrapping around both sides of carapace
    for sx in (-1, 1):
        add_sphere(f"ShellRidge_{sx}", (sx * 1.68, 0.22, 4.12), (1.30, 1.18, 0.64), M["ShellLightOrange"], "Body", segs=14, rings=8)
        for ri, (ang_deg, rlen) in enumerate(((-38, 0.56), (-18, 0.68), (2, 0.78), (22, 0.64), (42, 0.52))):
            ar = math.radians(ang_deg)
            rx = sx * math.cos(ar) * 3.18
            ry = math.sin(ar) * 2.18
            add_spike(f"RimTooth_{sx}_{ri}", (rx, ry, 3.55), (sx * math.cos(ar), math.sin(ar) * 0.85, 0.22), rlen, 0.20, M["ShellOrange"], "Body", verts=5)

    # Cream/bone ventral belly plate underneath the carapace
    add_sphere("BellyCream", (0.0, -0.05, 2.82), (2.92, 2.02, 0.74), M["CreamShell"], "Body", segs=18, rings=10)
    # Front brow overhang shell rim
    add_sphere("FrontBrow", (0.0, -1.92, 3.74), (1.88, 0.82, 0.48), M["ShellOrange"], "Body", segs=14, rings=8)

    # Glowing bioluminescent cyan-teal mutation seams on brow & cheeks (bound to Carapace_Glow!)
    for sx in (-1, 1):
        add_curve_tube(
            f"BrowGlowSeam_{sx}",
            [(sx * 0.65, -2.30, 3.48), (sx * 1.35, -2.18, 3.22), (sx * 2.18, -1.68, 3.38)],
            0.068, M["TealGlow"], "Carapace_Glow"
        )
        add_curve_tube(
            f"CheekGlowBranch_{sx}",
            [(sx * 1.35, -2.18, 3.22), (sx * 1.85, -2.02, 3.04), (sx * 2.48, -1.42, 3.12)],
            0.052, M["TealGlow"], "Carapace_Glow"
        )
    # Tiny glowing dorsal flecks on the back shell
    for fx, fy, fz in ((-0.85, 0.75, 4.72), (0.92, 0.52, 4.74), (0.15, 1.15, 4.66), (-1.45, 0.15, 4.50), (1.42, -0.25, 4.48)):
        add_sphere(f"BackGlowFleck_{fx}", (fx, fy, fz), (0.095, 0.095, 0.065), M["TealGlow"], "Carapace_Glow", segs=8, rings=6)

    # Sharp cream/bone conical carapace spikes (dorsal & lateral rim) — taller & crisper
    dorsal_spikes = [
        (-1.45, -0.82, 4.46, (-0.34, -0.25, 0.90), 0.92, 0.21),
        (-0.52,  0.42, 4.78, (-0.14,  0.16, 0.96), 1.05, 0.22),
        ( 0.48,  0.52, 4.78, ( 0.14,  0.20, 0.95), 1.12, 0.23),
        ( 1.55, -0.72, 4.46, ( 0.35, -0.22, 0.90), 0.90, 0.20),
        (-2.22, -0.22, 4.14, (-0.62, -0.10, 0.78), 0.86, 0.19),
        ( 2.22, -0.22, 4.14, ( 0.62, -0.10, 0.78), 0.88, 0.19),
        (-2.92, -0.15, 3.72, (-0.88, -0.12, 0.45), 0.94, 0.18),
        ( 2.92, -0.15, 3.72, ( 0.88, -0.12, 0.45), 0.94, 0.18),
        (-1.05,  1.22, 4.54, (-0.28,  0.45, 0.85), 0.84, 0.19),
        ( 1.05,  1.22, 4.54, ( 0.28,  0.45, 0.85), 0.84, 0.19),
        (-0.15, -1.62, 4.04, (-0.08, -0.42, 0.90), 0.64, 0.14),
        ( 0.45, -1.52, 4.08, ( 0.14, -0.38, 0.91), 0.60, 0.14),
    ]
    for i, (px, py, pz, dr, slen, sr) in enumerate(dorsal_spikes):
        add_spike(f"CarapaceSpike_{i}", (px, py, pz), dr, slen, sr, M["SpineBone"], "Body", verts=6)

    # Larger volcano-shaped barnacles clearly proud of the upper dome shell
    barnacles = [
        (-1.12,  0.18, 4.74, (-0.28,  0.08, 0.95), 0.36, 0.44),
        ( 1.08,  0.14, 4.72, ( 0.26,  0.06, 0.95), 0.32, 0.40),
        (-1.82,  0.62, 4.38, (-0.44,  0.22, 0.87), 0.34, 0.42),
        ( 1.78,  0.68, 4.36, ( 0.42,  0.25, 0.87), 0.32, 0.38),
        ( 0.02,  0.98, 4.70, ( 0.02,  0.32, 0.94), 0.30, 0.38),
        (-0.55,  1.38, 4.46, (-0.16,  0.48, 0.86), 0.28, 0.34),
        ( 0.62,  1.42, 4.44, ( 0.18,  0.50, 0.85), 0.29, 0.35),
    ]
    for i, (bx, by, bz, bn, br, bh) in enumerate(barnacles):
        add_barnacle(f"Barnacle_{i}", (bx, by, bz), bn, br, bh, M, "Body")

    # Recessed dark mouth cavity + sleek layered crab maxillipeds (no buck-tooth lobes!)
    add_box("MouthRecess", (0.0, -2.14, 2.90), (1.06, 0.50, 0.64), M["DarkTip"], "Body", bevel=0.05)
    for sx, side in ((-1, "R"), (1, "L")):
        # Angled slim V-shaped outer jaw flaps tucked neatly against recess
        add_box(f"Mandible_{side}", (sx * 0.22, -2.38, 2.92), (0.28, 0.16, 0.46), M["CreamShell"], f"{side}_Mandible", rot=(0.24, sx * -0.34, sx * -0.28), bevel=0.03)
        add_box(f"MandibleInner_{side}", (sx * 0.14, -2.32, 2.74), (0.18, 0.14, 0.26), M["SpineBone"], f"{side}_Mandible", rot=(0.18, sx * -0.42, sx * -0.18), bevel=0.02)
        add_sphere(f"CheekPlate_{side}", (sx * 0.68, -2.18, 2.96), (0.36, 0.28, 0.32), M["CreamShell"], "Body", segs=10, rings=7)


def build_eyestalks_and_monitors(M):
    # Viewer's left (R, -X) = cyan-teal monitor; Viewer's right (L, +X) = amber-orange monitor!
    for side, sx, screen_mat in (("L", +1.0, M["AmberGlow"]), ("R", -1.0, M["TealGlow"])):
        b_es = f"{side}_Eyestalk"
        b_mon = f"{side}_Monitor"
        p_base = (sx * 1.12, -1.78, 4.25)
        p_top = (sx * 1.38, -2.05, 6.72)

        # Base socket collar
        add_cyl(f"{side}_EyeSocket", (sx * 1.10, -1.74, 4.22), 0.34, 0.38, M["ShellOrange"], "Body", verts=12)
        # Tall thick orange eyestalk tapering gently toward glossy black eye
        add_rod(f"{side}_EyeStalkRod", p_base, p_top, 0.24, M["ShellLightOrange"], b_es, verts=12, r2=0.18)
        # Glossy obsidian spherical eyeball at tip
        add_sphere(f"{side}_EyeBall", (sx * 1.40, -2.08, 6.88), (0.38, 0.40, 0.42), M["Obsidian"], b_es, segs=14, rings=10)

        # Clamp strap collar holding monitor onto middle of eyestalk
        mon_pos = Vector((sx * 1.24, -2.14, 5.18))
        add_cyl(f"{side}_MonStrap", (sx * 1.22, -1.88, 5.18), 0.28, 0.28, M["MonitorMetal"], b_mon, rot=(0.1, sx * 0.1, 0), verts=12)
        # Rectangular dark metal monitor casing facing forward (-Y)
        add_box(f"{side}_MonBody", mon_pos, (1.02, 0.30, 0.74), M["MonitorMetal"], b_mon, bevel=0.05)
        # Dark glossy LCD screen backing so glowing cyan/amber HUD border & UI bars POP!
        add_box(f"{side}_MonScreenBg", mon_pos + Vector((0, -0.152, 0)), (0.86, 0.04, 0.58), M["ScreenDark"], b_mon, bevel=0.01)
        # Crisp glowing rectangular HUD border strips
        fy = mon_pos.y - 0.175
        add_box(f"{side}_MonBordT", (mon_pos.x, fy, mon_pos.z + 0.24), (0.78, 0.02, 0.045), screen_mat, b_mon, bevel=0.0)
        add_box(f"{side}_MonBordB", (mon_pos.x, fy, mon_pos.z - 0.24), (0.78, 0.02, 0.045), screen_mat, b_mon, bevel=0.0)
        add_box(f"{side}_MonBordL", (mon_pos.x - 0.37, fy, mon_pos.z), (0.045, 0.02, 0.52), screen_mat, b_mon, bevel=0.0)
        add_box(f"{side}_MonBordR", (mon_pos.x + 0.37, fy, mon_pos.z), (0.045, 0.02, 0.52), screen_mat, b_mon, bevel=0.0)
        # Inner crisp glowing UI waveform / telemetry bars
        add_box(f"{side}_MonBar1", (mon_pos.x - 0.06, fy, mon_pos.z + 0.07), (0.50, 0.02, 0.042), screen_mat, b_mon, bevel=0.0)
        add_box(f"{side}_MonBar2", (mon_pos.x - 0.12, fy, mon_pos.z - 0.07), (0.34, 0.02, 0.042), screen_mat, b_mon, bevel=0.0)
        add_box(f"{side}_MonDot",  (mon_pos.x + 0.20, fy, mon_pos.z - 0.07), (0.09, 0.02, 0.09),  screen_mat, b_mon, bevel=0.0)


def build_crusher_claws(M):
    for side, sx in (("L", +1.0), ("R", -1.0)):
        b_arm = f"{side}_ClawArm"
        b_palm = f"{side}_ClawPalm"
        b_jaw = f"{side}_ClawJaw"

        # Shoulder hub socket
        p_sh = (sx * 2.02, -1.52, 2.86)
        p_elbow = (sx * 3.45, -2.42, 2.58)
        p_palm = (sx * 2.65, -3.48, 1.98)

        add_sphere(f"{side}_ClawShoulder", p_sh, (0.62, 0.62, 0.52), M["CreamShell"], b_arm, segs=12, rings=8)
        # Chunky upper arm segment
        add_rod(f"{side}_ClawUpperArm", p_sh, p_elbow, 0.58, M["ShellOrange"], b_arm, verts=12, r2=0.68)
        add_sphere(f"{side}_ClawElbow", p_elbow, (0.76, 0.72, 0.68), M["ShellOrange"], b_arm, segs=12, rings=8)

        # NERVE: Body -> ClawArm (flexible glowing cyan-teal nerve tendon!)
        pn_a = (sx * 1.48, -1.92, 2.62)
        pn_b = (sx * 2.82, -2.18, 2.48)
        add_curve_tube(
            f"{side}_ClawShoulderNerve",
            [pn_a, (sx * 2.05, -2.02, 2.15), (sx * 2.52, -2.28, 2.25), pn_b],
            0.072, M["NerveGreenTeal"], ("GRADIENT", "Body", b_arm, pn_a, pn_b)
        )

        # Massive crusher claw palm (orange dorsal, cream underside)
        add_sphere(f"{side}_PalmTop", p_palm, (0.98, 1.18, 0.84), M["ShellOrange"], b_palm, segs=14, rings=10)
        add_sphere(f"{side}_PalmUnder", (sx * 2.65, -3.45, 1.62), (0.86, 1.05, 0.52), M["CreamShell"], b_palm, segs=12, rings=8)

        # Dorsal spines along claw elbow & palm crest
        for sp_loc, sp_dir, sl in (
            ((sx * 3.65, -2.42, 3.15), (sx * 0.45, -0.15, 0.88), 0.52),
            ((sx * 3.18, -3.12, 2.75), (sx * 0.42, -0.25, 0.86), 0.46),
            ((sx * 2.68, -3.72, 2.68), (sx * 0.25, -0.35, 0.90), 0.40),
        ):
            add_spike(f"{side}_ClawSp_{sl}", sp_loc, sp_dir, sl, 0.14, M["SpineBone"], b_palm)

        # NERVE: ClawArm -> ClawPalm (smooth bending joint conduit!)
        pe_a = (sx * 3.22, -2.18, 2.45)
        pe_b = (sx * 2.88, -3.02, 2.12)
        add_curve_tube(
            f"{side}_ClawElbowNerve",
            [pe_a, (sx * 3.45, -2.65, 2.15), pe_b],
            0.068, M["TealGlow"], ("GRADIENT", b_arm, b_palm, pe_a, pe_b)
        )

        # Upper fixed crusher finger — sleeker, longer, curved blade tapering to dark glossy tip
        uf0 = (sx * 2.15, -3.92, 2.22)
        uf1 = (sx * 1.42, -4.34, 2.02)
        uf2 = (sx * 0.76, -4.16, 1.56)
        add_rod(f"{side}_UpperFingerA", uf0, uf1, 0.36, M["ShellOrange"], b_palm, verts=10, r2=0.26)
        add_rod(f"{side}_UpperFingerTip", uf1, uf2, 0.25, M["DarkTip"], b_palm, verts=9, r2=0.04)

        # Cream crusher teeth along upper finger edge + glowing cyan mutation nodes inside gap!
        for ti, tloc in enumerate(((sx * 1.88, -4.08, 1.84), (sx * 1.50, -4.22, 1.74))):
            add_spike(f"{side}_UpTooth_{ti}", tloc, (0, 0, -1), 0.22, 0.085, M["SpineBone"], b_palm, verts=5)
        add_sphere(f"{side}_ClawGlowNode", (sx * 1.85, -3.88, 1.65), (0.12, 0.12, 0.12), M["TealGlow"], b_palm, segs=8, rings=6)

        # Articulated Lower Pincer Jaw — sleeker, longer curved blade
        lf0 = (sx * 2.26, -3.38, 1.46)
        lf1 = (sx * 1.44, -4.06, 1.24)
        lf2 = (sx * 0.80, -4.12, 1.38)
        add_rod(f"{side}_LowerJawA", lf0, lf1, 0.29, M["CreamShell"], b_jaw, verts=10, r2=0.21)
        add_rod(f"{side}_LowerJawTip", lf1, lf2, 0.20, M["DarkTip"], b_jaw, verts=9, r2=0.038)
        add_spike(f"{side}_LoTooth", (sx * 1.62, -3.90, 1.42), (0, 0, 1), 0.20, 0.08, M["SpineBone"], b_jaw, verts=5)


def build_walking_legs(M):
    for side, sx in (("L", +1.0), ("R", -1.0)):
        for idx, _, hip, knee, mid, tip in LEG_SPECS:
            b_h = f"{side}_Leg{idx}_Hip"
            b_m = f"{side}_Leg{idx}_Mid"
            b_t = f"{side}_Leg{idx}_Tip"

            p_hip = Vector((sx * hip[0], hip[1], hip[2]))
            p_knee = Vector((sx * knee[0], knee[1], knee[2]))
            p_mid = Vector((sx * mid[0], mid[1], mid[2]))
            p_tip = Vector((sx * tip[0], tip[1], tip[2]))

            # Hip ball joint (cream)
            add_sphere(f"{side}_L{idx}_HipJoint", p_hip, (0.34, 0.34, 0.32), M["CreamShell"], b_h, segs=10, rings=7)
            # Segment 1 (Hip -> Knee): orange armored rod
            add_rod(f"{side}_L{idx}_Seg1", p_hip, p_knee, 0.28, M["ShellOrange"], b_h, verts=10, r2=0.31)
            # Knee joint cap
            add_sphere(f"{side}_L{idx}_KneeJoint", p_knee, (0.33, 0.33, 0.32), M["ShellLightOrange"], b_m, segs=10, rings=7)
            # Segment 2 (Knee -> Mid): orange rod with dorsal spines
            add_rod(f"{side}_L{idx}_Seg2", p_knee, p_mid, 0.29, M["ShellOrange"], b_m, verts=10, r2=0.22)
            for frac in (0.35, 0.72):
                sp = p_knee.lerp(p_mid, frac)
                add_spike(f"{side}_L{idx}_Sp_{frac}", sp + Vector((0, 0, 0.20)), (sx * 0.55, 0.0, 0.84), 0.34, 0.085, M["SpineBone"], b_m, verts=5)

            # Mid ankle joint
            add_sphere(f"{side}_L{idx}_MidJoint", p_mid, (0.23, 0.23, 0.23), M["CreamShell"], b_t, segs=9, rings=6)
            # Segment 3 (Mid -> Grounded dark glossy claw tip at Z = 0.0!)
            p_mid_to_dark = p_mid.lerp(p_tip, 0.62)
            add_rod(f"{side}_L{idx}_Seg3A", p_mid, p_mid_to_dark, 0.20, M["ShellOrange"], b_t, verts=9, r2=0.12)
            add_rod(f"{side}_L{idx}_Seg3Tip", p_mid_to_dark, p_tip, 0.12, M["DarkTip"], b_t, verts=8, r2=0.025)

            # NERVE A: Body -> Leg Hip (flexible ventral hanging green-teal tendril!)
            pn1_a = p_hip + Vector((-sx * 0.68, 0.0, 0.08))
            pn1_b = p_hip.lerp(p_knee, 0.28) + Vector((0, 0, -0.18))
            add_curve_tube(
                f"{side}_L{idx}_HipNerve",
                [pn1_a, pn1_a.lerp(pn1_b, 0.5) + Vector((0, 0, -0.58)), pn1_b],
                0.056, M["NerveGreenTeal"], ("GRADIENT", "Body", b_h, pn1_a, pn1_b)
            )
            # NERVE B: Hip -> Mid (flexing outer knee nerve conduit!)
            pn2_a = p_hip.lerp(p_knee, 0.65) + Vector((0, 0, -0.16))
            pn2_b = p_knee.lerp(p_mid, 0.35) + Vector((-sx * 0.14, 0, -0.06))
            add_curve_tube(
                f"{side}_L{idx}_KneeNerve",
                [pn2_a, p_knee + Vector((0, 0, -0.26)), pn2_b],
                0.050, M["TealGlow"], ("GRADIENT", b_h, b_m, pn2_a, pn2_b)
            )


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

    kind = weight_spec[0]
    mw = obj.matrix_world
    if kind == "GRADIENT":
        _, b_a, b_b, p0, p1 = weight_spec
        a, b = Vector(p0), Vector(p1)
        ab = b - a
        denom = max(ab.length_squared, 1e-6)
        vga, vgb = get_vg(b_a), get_vg(b_b)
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
# Fast crisp PBR bake onto single UV layout (Color, Normal, Roughness, Metalness)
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
        em.location = (450, 260)
        temp_nodes.append((nt, em))
        if mat.get("is_emissive", False):
            bc = mat.get("bake_color", [0.2, 0.9, 0.8])
            em.inputs["Color"].default_value = (bc[0], bc[1], bc[2], 1.0)
        else:
            src = bsdf.inputs["Base Color"].links[0].from_socket if bsdf.inputs["Base Color"].is_linked else None
            if src:
                nt.links.new(src, em.inputs["Color"])
            else:
                em.inputs["Color"].default_value = bsdf.inputs["Base Color"].default_value
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])

    img_col = make_img("Color", non_color=False)
    bn = add_bake_node_all(img_col)
    bpy.ops.object.bake(type="EMIT")
    remove_bake_nodes(bn)
    col_path = os.path.join(OUT_DIR, f"{NAME}_Color.png")
    img_col.filepath_raw = col_path
    img_col.file_format = "PNG"
    img_col.save()

    for mat in obj.data.materials:
        if not mat or not mat.use_nodes:
            continue
        nt = mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        em = next((n for n in nt.nodes if n.type == "EMISSION"), None)
        if not bsdf or not em:
            continue
        for l in list(em.inputs["Color"].links):
            nt.links.remove(l)
        src = bsdf.inputs["Roughness"].links[0].from_socket if bsdf.inputs["Roughness"].is_linked else None
        if src:
            nt.links.new(src, em.inputs["Color"])
        else:
            r = bsdf.inputs["Roughness"].default_value
            em.inputs["Color"].default_value = (r, r, r, 1.0)

    img_rgh = make_img("Roughness", non_color=True)
    bn = add_bake_node_all(img_rgh)
    bpy.ops.object.bake(type="EMIT")
    remove_bake_nodes(bn)
    rgh_path = os.path.join(OUT_DIR, f"{NAME}_Roughness.png")
    img_rgh.filepath_raw = rgh_path
    img_rgh.file_format = "PNG"
    img_rgh.save()

    for mat in obj.data.materials:
        if not mat or not mat.use_nodes:
            continue
        nt = mat.node_tree
        em = next((n for n in nt.nodes if n.type == "EMISSION"), None)
        if not em:
            continue
        for l in list(em.inputs["Color"].links):
            nt.links.remove(l)
        mt = float(mat.get("bake_metallic", 0.0))
        em.inputs["Color"].default_value = (mt, mt, mt, 1.0)

    img_met = make_img("Metalness", non_color=True)
    bn = add_bake_node_all(img_met)
    bpy.ops.object.bake(type="EMIT")
    remove_bake_nodes(bn)
    met_path = os.path.join(OUT_DIR, f"{NAME}_Metalness.png")
    img_met.filepath_raw = met_path
    img_met.file_format = "PNG"
    img_met.save()

    for nt, out, orig_link in saved_links:
        if orig_link:
            nt.links.new(orig_link, out.inputs["Surface"])
    for nt, em in temp_nodes:
        nt.nodes.remove(em)

    img_nrm = make_img("Normal", non_color=True)
    bn = add_bake_node_all(img_nrm)
    bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
    remove_bake_nodes(bn)
    nrm_path = os.path.join(OUT_DIR, f"{NAME}_Normal.png")
    img_nrm.filepath_raw = nrm_path
    img_nrm.file_format = "PNG"
    img_nrm.save()
    log("Baked all 4 PBR maps (Color, Roughness, Metalness, Normal)")


# ---------------------------------------------------------------------------
# Pro-Animator Keyframed Actions (world-aligned Euler conversions + Bezier easing)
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
    if rot_deg is not None:
        r_world = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix()
        r_rest = pb.bone.matrix_local.to_3x3()
        r_local = r_rest.transposed() @ r_world @ r_rest
        pb.rotation_euler = r_local.to_euler("XYZ")
        pb.keyframe_insert(data_path="rotation_euler", frame=frame)
    if loc is not None:
        r_rest = pb.bone.matrix_local.to_3x3()
        pb.location = r_rest.transposed() @ Vector(loc)
        pb.keyframe_insert(data_path="location", frame=frame)
    if scale is not None:
        pb.scale = Vector(scale)
        pb.keyframe_insert(data_path="scale", frame=frame)


def _set_bezier(action):
    if hasattr(action, "fcurves"):
        for fc in action.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "BEZIER"
                kp.handle_left_type = "AUTO_CLAMPED"
                kp.handle_right_type = "AUTO_CLAMPED"


def _begin_action(arm_obj, aname, frames, loop=False):
    act = bpy.data.actions.new(aname)
    act.use_fake_user = True
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = act
    _reset_pose(arm_obj)
    ACTIONS_META.append({"name": aname, "frames": frames, "fps": 30, "duration_s": round(frames / 30.0, 2), "loop": loop})
    return act


def _finalize_action(arm_obj, act, frames):
    _set_bezier(act)
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = act.name
    strip = track.strips.new(act.name, 1, act)
    strip.frame_end = frames
    track.mute = True


def build_animations(arm_obj):
    # 1. IDLE (60f loop): crab breathing bob, eyestalk scan, snapping mandibles, subtle claw snap
    act = _begin_action(arm_obj, "Idle", 60, loop=True)
    for f in range(0, 61, 5):
        t = (f / 60.0) * math.tau
        s = math.sin(t)
        c = math.cos(t)
        s_lag = math.sin(t - 0.55)
        _key_bone(arm_obj, "Body", f, loc=(s * 0.10, 0, c * 0.16), rot_deg=(s * 2.2, c * 1.8, s * 1.5))
        _key_bone(arm_obj, "L_Eyestalk", f, rot_deg=(s_lag * 7.0, 0, c * 6.0))
        _key_bone(arm_obj, "R_Eyestalk", f, rot_deg=(-s_lag * 6.0, 0, c * 5.0))
        _key_bone(arm_obj, "L_Monitor", f, rot_deg=(c * 4.0, 0, 0))
        _key_bone(arm_obj, "R_Monitor", f, rot_deg=(-c * 4.0, 0, 0))
        _key_bone(arm_obj, "L_Mandible", f, rot_deg=(0, 0, 6.0 * abs(math.sin(t * 2))))
        _key_bone(arm_obj, "R_Mandible", f, rot_deg=(0, 0, -6.0 * abs(math.sin(t * 2))))
        _key_bone(arm_obj, "L_ClawArm", f, rot_deg=(s * 5.0, 0, c * 4.0))
        _key_bone(arm_obj, "R_ClawArm", f, rot_deg=(-s * 5.0, 0, -c * 4.0))
        _key_bone(arm_obj, "L_ClawJaw", f, rot_deg=(8.0 + 10.0 * abs(math.sin(t)), 0, 0))
        _key_bone(arm_obj, "R_ClawJaw", f, rot_deg=(8.0 + 10.0 * abs(math.sin(t + 0.6)), 0, 0))
    _finalize_action(arm_obj, act, 60)

    # 2. WALK (36f loop): authentic alternating tetrapod crab scuttle!
    act = _begin_action(arm_obj, "Walk", 36, loop=True)
    for f in range(0, 37, 3):
        t = (f / 36.0) * math.tau
        s = math.sin(t)
        c = math.cos(t)
        _key_bone(arm_obj, "Body", f, loc=(s * 0.14, 0, 0.24 + abs(s) * 0.22), rot_deg=(c * 3.0, s * 4.5, c * 3.0))
        _key_bone(arm_obj, "L_Eyestalk", f, rot_deg=(-c * 6.0, -s * 5.0, 0))
        _key_bone(arm_obj, "R_Eyestalk", f, rot_deg=(c * 6.0, -s * 5.0, 0))
        _key_bone(arm_obj, "L_ClawArm", f, rot_deg=(s * 8.0, 0, c * 6.0))
        _key_bone(arm_obj, "R_ClawArm", f, rot_deg=(-s * 8.0, 0, -c * 6.0))
        for side, sgn in (("L", 1.0), ("R", -1.0)):
            for idx in (1, 2, 3, 4):
                phase = 0.0 if ((idx % 2 == 1 and sgn > 0) or (idx % 2 == 0 and sgn < 0)) else math.pi
                sw = math.sin(t + phase)
                lift = max(0.0, math.cos(t + phase))
                _key_bone(arm_obj, f"{side}_Leg{idx}_Hip", f, rot_deg=(0, sgn * lift * 16.0, sw * 14.0))
                _key_bone(arm_obj, f"{side}_Leg{idx}_Mid", f, rot_deg=(0, -sgn * lift * 18.0, 0))
    _finalize_action(arm_obj, act, 36)

    # 3. ATTACK (42f): coil back -> claws raised wide -> explosive forward double-claw smash
    act = _begin_action(arm_obj, "Attack", 42, loop=False)
    atk_keys = [
        (0,  (0, 0, 0),          (0, 0, 0),   (0, 0, 0),     (0, 0, 0),    0),
        (11, (0, 0.35, 0.38),    (16, 0, 0),  (28, -14, 24), (28, 14, -24), -26),
        (20, (0, -0.58, 0.28),   (-14, 0, 0), (-36, 12, -22),(-36, -12, 22), 18),
        (26, (0, -0.42, 0.20),   (-10, 0, 0), (-26, 8, -14), (-26, -8, 14),  22),
        (35, (0, -0.10, 0.08),   (-2, 0, 0),  (-8, 0, -4),   (-8, 0, 4),     6),
        (42, (0, 0, 0),          (0, 0, 0),   (0, 0, 0),     (0, 0, 0),      0),
    ]
    for f, bloc, brot, lclaw, rclaw, jaw in atk_keys:
        _key_bone(arm_obj, "Body", f, loc=bloc, rot_deg=brot)
        _key_bone(arm_obj, "L_ClawArm", f, rot_deg=lclaw)
        _key_bone(arm_obj, "R_ClawArm", f, rot_deg=rclaw)
        _key_bone(arm_obj, "L_ClawPalm", f, rot_deg=(lclaw[0] * 0.4, 0, lclaw[2] * 0.5))
        _key_bone(arm_obj, "R_ClawPalm", f, rot_deg=(rclaw[0] * 0.4, 0, rclaw[2] * 0.5))
        _key_bone(arm_obj, "L_ClawJaw", f, rot_deg=(jaw, 0, 0))
        _key_bone(arm_obj, "R_ClawJaw", f, rot_deg=(jaw, 0, 0))
        _key_bone(arm_obj, "L_Eyestalk", f, rot_deg=(-brot[0] * 0.65, 0, 0))
        _key_bone(arm_obj, "R_Eyestalk", f, rot_deg=(-brot[0] * 0.65, 0, 0))
    _finalize_action(arm_obj, act, 42)

    # 4. ROAR (48f): body lifts high, giant claws thrown SKYWARD snapping wide, eyestalks trembling back
    # (negative world-X pitch lifts forward-pointing claws UP toward +Z!)
    act = _begin_action(arm_obj, "Roar", 48, loop=False)
    roar_keys = [
        (0,  (0, 0, 0),        (0, 0, 0),   (0, 0, 0),      (0, 0, 0),     0),
        (10, (0, 0.20, 0.12),  (-8, 0, 0),  (12, 0, 8),     (12, 0, -8),   -8),
        (18, (0, -0.10, 0.65), (14, 0, 0),  (-42, -16, 26), (-42, 16, -26), 28),
        (24, (0, -0.10, 0.72), (16, 0, 3),  (-48, -20, 30), (-48, 20, -30), 34),
        (30, (0, -0.10, 0.65), (14, 0, -3), (-42, -16, 26), (-42, 16, -26), 20),
        (40, (0, 0.0, 0.20),   (5, 0, 0),   (-14, -6, 10),  (-14, 6, -10),  8),
        (48, (0, 0, 0),        (0, 0, 0),   (0, 0, 0),      (0, 0, 0),      0),
    ]
    for f, bloc, brot, lclaw, rclaw, jaw in roar_keys:
        _key_bone(arm_obj, "Body", f, loc=bloc, rot_deg=brot)
        _key_bone(arm_obj, "L_ClawArm", f, rot_deg=lclaw)
        _key_bone(arm_obj, "R_ClawArm", f, rot_deg=rclaw)
        _key_bone(arm_obj, "L_ClawJaw", f, rot_deg=(jaw, 0, 0))
        _key_bone(arm_obj, "R_ClawJaw", f, rot_deg=(jaw, 0, 0))
        _key_bone(arm_obj, "L_Eyestalk", f, rot_deg=(18 if f in (18, 24, 30) else 0, 0, 6 if f == 24 else 0))
        _key_bone(arm_obj, "R_Eyestalk", f, rot_deg=(18 if f in (18, 24, 30) else 0, 0, -6 if f == 24 else 0))
    _finalize_action(arm_obj, act, 48)

    # 5. HIT (24f): snappy knockback recoil & eyestalk whip
    act = _begin_action(arm_obj, "Hit", 24, loop=False)
    for f, bloc, brot, eye_x in [
        (0,  (0, 0, 0),        (0, 0, 0),   0),
        (5,  (0, 0.45, 0.18),  (16, 8, -8), -22),
        (11, (0, 0.25, 0.08),  (8, -5, 4),  16),
        (18, (0, 0.08, 0.04),  (2, 0, 0),   -6),
        (24, (0, 0, 0),        (0, 0, 0),   0),
    ]:
        _key_bone(arm_obj, "Body", f, loc=bloc, rot_deg=brot)
        _key_bone(arm_obj, "L_Eyestalk", f, rot_deg=(eye_x, 0, 0))
        _key_bone(arm_obj, "R_Eyestalk", f, rot_deg=(eye_x * 1.15, 0, 0))
    _finalize_action(arm_obj, act, 24)

    # 6. DEATH (60f): carapace drops & tilts sideways, legs splay flat, claws slack
    act = _begin_action(arm_obj, "Death", 60, loop=False)
    for f, bloc, brot, leg_y in [
        (0,  (0, 0, 0),         (0, 0, 0),   0),
        (14, (0, 0.22, -0.35),  (10, 6, 0),  12),
        (32, (0, 0.15, -1.25),  (14, 18, 6), 34),
        (48, (0, 0.05, -1.85),  (8, 22, 8),  44),
        (60, (0, 0.05, -1.88),  (8, 22, 8),  45),
    ]:
        _key_bone(arm_obj, "Body", f, loc=bloc, rot_deg=brot)
        for side, sgn in (("L", 1.0), ("R", -1.0)):
            _key_bone(arm_obj, f"{side}_ClawArm", f, rot_deg=(-leg_y * 0.45, 0, sgn * 18))
            _key_bone(arm_obj, f"{side}_ClawJaw", f, rot_deg=(leg_y * 0.5, 0, 0))
            for idx in (1, 2, 3, 4):
                _key_bone(arm_obj, f"{side}_Leg{idx}_Hip", f, rot_deg=(0, sgn * leg_y, 0))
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

    l1 = add_area("__KEY__", (-12, -16, 18), 2400, 10, (1.0, 0.96, 0.90))
    l2 = add_area("__FILL__", (14, -10, 12), 1100, 12, (0.86, 0.93, 1.0))
    l3 = add_area("__RIM__", (4, 15, 16), 1700, 10, (0.92, 0.98, 1.0))
    return [floor, l1, l2, l3]


def render_views(obj, arm_obj):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = False
    sc.render.resolution_x = 800
    sc.render.resolution_y = 600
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
        ("front",       None,     1,  Vector((0.0,  -1.0,  0.10)).normalized(), 21.5),
        ("side",        None,     1,  Vector((-1.0,  0.0,  0.10)).normalized(), 20.5),
        ("3quarter",    None,     1,  Vector((-0.62, -0.78, 0.28)).normalized(), 22.0),
        ("pose_walk",   "Walk",   9,  Vector((-0.66, -0.74, 0.26)).normalized(), 22.5),
        ("pose_attack", "Attack", 20, Vector((-0.58, -0.80, 0.22)).normalized(), 22.5),
        ("pose_roar",   "Roar",   24, Vector((-0.52, -0.84, 0.20)).normalized(), 23.0),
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
        "version": "v1",
        "source_ref": "art/blender/refs/post_mutation/01_Shellback_Mutated.jpg",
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

    build_carapace_and_mouth(M)
    build_eyestalks_and_monitors(M)
    build_crusher_claws(M)
    build_walking_legs(M)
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
