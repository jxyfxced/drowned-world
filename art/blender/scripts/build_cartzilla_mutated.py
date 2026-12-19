"""
build_cartzilla_mutated.py (v2 — Full Articulation, Smooth Nerve Conduits & 6 Pro Animations)
Builds, rigs (34 loose bones), PBR-bakes, animates (6 Bezier-eased actions), renders
6 verification views/poses, and exports Cartzilla_Mutated for Drowned World.
Reference: art/blender/refs/post_mutation/08_Cartzilla_Mutated.jpg

Usage:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python art/blender/scripts/build_cartzilla_mutated.py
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
OUT_DIR = os.path.join(REPO_ROOT, "art", "blender", "exports", "Cartzilla_Mutated")
RENDER_DIR = os.path.join(REPO_ROOT, "art", "blender", "renders")
BLEND_PATH = os.path.join(REPO_ROOT, "art", "blender", "Cartzilla_Mutated.blend")
REF_PBR_DIR = r"C:\drowned-world\art\blender\pbr_library\rusty_corrugated_iron"
NAME = "Cartzilla_Mutated"

os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(RENDER_DIR, exist_ok=True)

T0 = time.time()
random.seed(42)


def log(msg):
    print(f"[{NAME} v2 {time.time() - T0:5.1f}s] {msg}", flush=True)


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
# Materials (real CC0 PBR rust blended cleanly + studio Principled BSDF)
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
    rust_diff = load_image_safe(os.path.join(REF_PBR_DIR, "Diffuse.png"), non_color=False)
    rust_rough = load_image_safe(os.path.join(REF_PBR_DIR, "Rough.png"), non_color=True)
    rust_norm = load_image_safe(os.path.join(REF_PBR_DIR, "nor_gl.png"), non_color=True)

    def new_mat(mname, base_rgba, metallic=0.85, roughness=0.45,
                rust_mix=0.0, use_tex=True, emit_rgba=None, emit_strength=0.0,
                box_scale=0.35, norm_strength=0.45):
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

        if use_tex and rust_diff is not None and rust_mix > 0.0:
            img_d = nt.nodes.new("ShaderNodeTexImage")
            img_d.image = rust_diff
            img_d.projection = "BOX"
            img_d.projection_blend = 0.25
            img_d.location = (-400, 220)
            nt.links.new(mapping.outputs["Vector"], img_d.inputs["Vector"])

            noise = nt.nodes.new("ShaderNodeTexNoise")
            noise.location = (-400, -40)
            noise.inputs["Scale"].default_value = 1.8
            noise.inputs["Detail"].default_value = 6.0
            noise.inputs["Roughness"].default_value = 0.65
            nt.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])

            ramp = nt.nodes.new("ShaderNodeValToRGB")
            ramp.location = (-180, -40)
            ramp.color_ramp.elements[0].position = 0.38
            ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
            ramp.color_ramp.elements[1].position = 0.68
            ramp.color_ramp.elements[1].color = (rust_mix, rust_mix, rust_mix, 1.0)
            nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])

            mix_col = nt.nodes.new("ShaderNodeMix")
            mix_col.data_type = "RGBA"
            mix_col.location = (30, 200)
            mix_col.inputs["A"].default_value = base_rgba
            nt.links.new(ramp.outputs["Color"], mix_col.inputs["Factor"])
            nt.links.new(img_d.outputs["Color"], mix_col.inputs["B"])
            nt.links.new(mix_col.outputs["Result"], bsdf.inputs["Base Color"])

            if rust_rough is not None:
                img_r = nt.nodes.new("ShaderNodeTexImage")
                img_r.image = rust_rough
                img_r.projection = "BOX"
                img_r.projection_blend = 0.25
                img_r.location = (-400, -280)
                nt.links.new(mapping.outputs["Vector"], img_r.inputs["Vector"])
                mix_r = nt.nodes.new("ShaderNodeMix")
                mix_r.data_type = "FLOAT"
                mix_r.location = (30, -180)
                mix_r.inputs["A"].default_value = roughness
                mix_r.inputs["Factor"].default_value = 0.55 * rust_mix + 0.15
                nt.links.new(img_r.outputs["Color"], mix_r.inputs["B"])
                nt.links.new(mix_r.outputs["Result"], bsdf.inputs["Roughness"])
            else:
                bsdf.inputs["Roughness"].default_value = roughness

            if rust_norm is not None:
                img_n = nt.nodes.new("ShaderNodeTexImage")
                img_n.image = rust_norm
                img_n.projection = "BOX"
                img_n.projection_blend = 0.25
                img_n.location = (-400, -540)
                nt.links.new(mapping.outputs["Vector"], img_n.inputs["Vector"])
                nrm = nt.nodes.new("ShaderNodeNormalMap")
                nrm.location = (30, -450)
                nrm.inputs["Strength"].default_value = norm_strength
                nt.links.new(img_n.outputs["Color"], nrm.inputs["Color"])
                nt.links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])
        else:
            bsdf.inputs["Base Color"].default_value = base_rgba
            bsdf.inputs["Roughness"].default_value = roughness

        bsdf.inputs["Metallic"].default_value = metallic
        return m

    mats["Steel"] = new_mat(
        "Mat_Steel", (0.21, 0.22, 0.23, 1.0), metallic=0.90, roughness=0.36,
        rust_mix=0.68, box_scale=0.36, norm_strength=0.58
    )
    mats["DarkSteel"] = new_mat(
        "Mat_DarkSteel", (0.11, 0.12, 0.13, 1.0), metallic=0.92, roughness=0.34,
        rust_mix=0.56, box_scale=0.40, norm_strength=0.52
    )
    mats["WireSteel"] = new_mat(
        "Mat_WireSteel", (0.28, 0.29, 0.28, 1.0), metallic=0.88, roughness=0.33,
        rust_mix=0.70, box_scale=0.52, norm_strength=0.44
    )
    mats["RustSpike"] = new_mat(
        "Mat_RustSpike", (0.31, 0.16, 0.09, 1.0), metallic=0.68, roughness=0.62,
        rust_mix=0.86, box_scale=0.65, norm_strength=0.62
    )
    mats["RedPaint"] = new_mat(
        "Mat_RedPaint", (0.60, 0.055, 0.042, 1.0), metallic=0.25, roughness=0.40,
        rust_mix=0.42, box_scale=0.34, norm_strength=0.38
    )
    mats["Rubber"] = new_mat(
        "Mat_Rubber", (0.055, 0.06, 0.065, 1.0), metallic=0.04, roughness=0.82,
        rust_mix=0.0, use_tex=False
    )
    mats["Tooth"] = new_mat(
        "Mat_Tooth", (0.44, 0.36, 0.26, 1.0), metallic=0.62, roughness=0.44,
        rust_mix=0.52, box_scale=0.75, norm_strength=0.42
    )
    mats["TealGlow"] = new_mat(
        "Mat_TealGlow", (0.02, 0.78, 0.72, 1.0), metallic=0.05, roughness=0.18,
        use_tex=False, emit_rgba=(0.02, 0.88, 0.78, 1.0), emit_strength=3.0
    )
    mats["FurnaceOrange"] = new_mat(
        "Mat_FurnaceOrange", (0.98, 0.30, 0.02, 1.0), metallic=0.05, roughness=0.20,
        use_tex=False, emit_rgba=(1.0, 0.30, 0.02, 1.0), emit_strength=4.2
    )
    mats["FurnaceCore"] = new_mat(
        "Mat_FurnaceCore", (0.03, 0.90, 0.80, 1.0), metallic=0.05, roughness=0.12,
        use_tex=False, emit_rgba=(0.03, 0.96, 0.86, 1.0), emit_strength=3.8
    )
    return mats


# ---------------------------------------------------------------------------
# Geometry registry (supports rigid bone assignment AND smooth multi-bone weights!)
# ---------------------------------------------------------------------------
PARTS = []  # list of (obj, weight_spec)
# weight_spec is either:
#   str  -> 100% to single bone
#   tuple("GRADIENT", bone_a, bone_b, p_start, p_end)  -> linear/smoothstep gradient along segment
#   tuple("MULTI", list_of_(bone_name, center_vec))    -> smooth distance falloff across bones
#   tuple("CAGE_Z", z_split_low, z_split_high)         -> smooth Chest -> Cage_Lower -> Cage_Upper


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


def add_oriented_box(name, p1, p2, width, depth, mat, bone, bevel=0.06, segs=1):
    a, b = Vector(p1), Vector(p2)
    d = b - a
    length = d.length
    if length < 1e-4:
        return None
    mid = (a + b) * 0.5
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    rot = q.to_euler("XYZ")
    return add_box(name, mid, (width, depth, length), mat, bone, rot=rot, bevel=bevel, segs=segs)


def add_cyl(name, loc, radius, depth, mat, bone, rot=(0, 0, 0), verts=14, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=r2, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    return register(o, mat, bone)


def add_rod(name, p1, p2, radius, mat, bone, verts=8, r2=None):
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
    return add_rod(name, base, tip, base_r, mat, bone, verts=verts, r2=0.015)


def add_sphere(name, loc, scale, mat, bone, segs=12, rings=8):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return register(o, mat, bone)


def add_curve_tube(name, pts, radius, mat, weight_spec, res_u=8, bevel_res=2):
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


def add_barbed_wire(name, pts, mat, weight_spec, wire_r=0.032, barb_interval=0.55):
    add_curve_tube(name, pts, wire_r, mat, weight_spec, res_u=4, bevel_res=1)
    dist_acc = 0.0
    for i in range(len(pts) - 1):
        a, b = Vector(pts[i]), Vector(pts[i + 1])
        seg = b - a
        seg_len = seg.length
        if seg_len < 1e-4:
            continue
        t_dir = seg.normalized()
        up = Vector((0, 0, 1)) if abs(t_dir.z) < 0.85 else Vector((1, 0, 0))
        u = t_dir.cross(up).normalized()
        v = t_dir.cross(u).normalized()
        d = barb_interval - dist_acc
        while d < seg_len:
            pos = a + t_dir * d
            for ang in (0.4, 2.0, 3.6, 5.1):
                bd = (u * math.cos(ang) + v * math.sin(ang) + t_dir * 0.25).normalized()
                add_spike(f"{name}_b", pos, bd, 0.26, 0.025, mat, weight_spec, verts=4)
            d += barb_interval
        dist_acc = (dist_acc + seg_len) % barb_interval


# ---------------------------------------------------------------------------
# Full 34-Bone Loose Roblox-Compatible Armature
# ---------------------------------------------------------------------------
BONES = [
    ("Root",        None,         (0.0,   0.0,  0.0),  (0.0,   0.0,  1.2)),
    ("Pelvis",      "Root",       (0.0,   0.0,  4.45), (0.0,   0.0,  5.50)),
    ("Spine",       "Pelvis",     (0.0,   0.0,  5.50), (0.0,  -0.1,  6.70)),
    ("Chest",       "Spine",      (0.0,  -0.1,  6.70), (0.0,   0.3,  8.80)),
    ("Jaw",         "Chest",      (0.0,  -1.48, 6.08), (0.0,  -3.15, 5.82)),
    ("Core_Glow",   "Chest",      (0.0,  -0.95, 6.65), (0.0,  -1.35, 7.20)),

    # Secondary flexible shopping-cart cage & interior coiled cable chain
    ("Cage_Lower",  "Chest",      (0.0,   1.05, 8.20), (0.0,   1.45, 11.40)),
    ("Cage_Upper",  "Cage_Lower", (0.0,   1.45, 11.40), (0.0,  2.15, 14.80)),
    ("Cable_Mid",   "Cage_Lower", (0.0,   1.65, 10.60), (0.0,  1.85, 12.20)),
    ("Cable_Top",   "Cable_Mid",  (0.0,   1.85, 12.20), (0.0,  2.05, 14.00)),

    # Arms (L = +X, R = -X) + Elbow Nerve secondary + 3 articulated Claw bones each
    ("L_Shoulder",   "Chest",      (1.95, -0.35, 7.65), (2.75, -0.45, 7.45)),
    ("L_UpperArm",   "L_Shoulder", (2.75, -0.45, 7.45), (3.22, -0.45, 5.45)),
    ("L_ElbowNerve", "L_UpperArm", (3.08, -0.05, 5.65), (3.32, -0.75, 4.95)),
    ("L_Forearm",    "L_UpperArm", (3.22, -0.45, 5.45), (3.60, -1.62, 3.05)),
    ("L_Hand",       "L_Forearm",  (3.60, -1.62, 3.05), (3.68, -1.92, 2.35)),
    ("L_Claw_1",     "L_Hand",     (3.74, -2.26, 2.18), (3.32, -2.68, 1.18)),
    ("L_Claw_2",     "L_Hand",     (3.74, -1.98, 2.18), (3.32, -2.40, 1.14)),
    ("L_Claw_3",     "L_Hand",     (3.74, -1.70, 2.18), (3.32, -2.12, 1.18)),

    ("R_Shoulder",   "Chest",      (-1.95, -0.35, 7.65), (-2.75, -0.45, 7.45)),
    ("R_UpperArm",   "R_Shoulder", (-2.75, -0.45, 7.45), (-3.22, -0.45, 5.45)),
    ("R_ElbowNerve", "R_UpperArm", (-3.08, -0.05, 5.65), (-3.32, -0.75, 4.95)),
    ("R_Forearm",    "R_UpperArm", (-3.22, -0.45, 5.45), (-3.60, -1.62, 3.05)),
    ("R_Hand",       "R_Forearm",  (-3.60, -1.62, 3.05), (-3.68, -1.92, 2.35)),
    ("R_Claw_1",     "R_Hand",     (-3.74, -2.26, 2.18), (-3.32, -2.68, 1.18)),
    ("R_Claw_2",     "R_Hand",     (-3.74, -1.98, 2.18), (-3.32, -2.40, 1.14)),
    ("R_Claw_3",     "R_Hand",     (-3.74, -1.70, 2.18), (-3.32, -2.12, 1.18)),

    # Legs (reverse-joint mechanical + rear caster wheels + front clawed feet)
    ("L_Thigh", "Pelvis", (1.45,  0.05, 4.65), (1.78,  1.05, 3.55)),
    ("L_Shin",  "L_Thigh", (1.78,  1.05, 3.55), (1.82, -0.30, 2.40)),
    ("L_Foot",  "L_Shin",  (1.82, -0.30, 2.40), (1.86,  1.00, 0.90)),
    ("Wheel_L", "L_Foot",  (1.86,  1.42, 0.78), (2.35,  1.42, 0.78)),

    ("R_Thigh", "Pelvis", (-1.45,  0.05, 4.65), (-1.78,  1.05, 3.55)),
    ("R_Shin",  "R_Thigh", (-1.78,  1.05, 3.55), (-1.82, -0.30, 2.40)),
    ("R_Foot",  "R_Shin",  (-1.82, -0.30, 2.40), (-1.86,  1.00, 0.90)),
    ("Wheel_R", "R_Foot",  (-1.86,  1.42, 0.78), (-2.35,  1.42, 0.78)),
]


# ---------------------------------------------------------------------------
# Model construction matching 08_Cartzilla_Mutated.jpg closely
# ---------------------------------------------------------------------------
def build_pelvis_and_spine(M):
    add_box("PelvisCore", (0, 0.0, 4.85), (2.25, 1.85, 1.10), M["Steel"], "Pelvis", bevel=0.14, segs=2)
    add_box("PelvisFrontPlate", (0, -0.95, 4.78), (1.55, 0.45, 0.85), M["DarkSteel"], "Pelvis", bevel=0.06)
    add_box("PelvisRearPlate", (0, 0.95, 4.82), (1.65, 0.42, 0.92), M["Steel"], "Pelvis", bevel=0.08)

    add_cyl("SpineColumn", (0, 0.15, 5.85), 0.56, 1.45, M["DarkSteel"], "Spine", verts=12)
    for rz in (5.45, 5.85, 6.25):
        add_cyl(f"SpineRing_{rz}", (0, 0.15, rz), 0.72, 0.18, M["Steel"], "Spine", verts=12)
    for sx, side in ((-1, "R"), (1, "L")):
        add_rod(f"WaistPiston_{side}", (sx * 0.82, -0.35, 5.05), (sx * 0.98, -0.25, 6.25), 0.16, M["DarkSteel"], ("GRADIENT", "Pelvis", "Spine", (sx * 0.82, -0.35, 5.05), (sx * 0.98, -0.25, 6.25)), verts=8)
        # Flexible glowing teal nerve: Pelvis -> Thigh (hip nerve!)
        p_hip_a = (sx * 0.92, 0.45, 5.45)
        p_hip_b = (sx * 1.58, 0.42, 4.28)
        pts_hip = [
            p_hip_a,
            (sx * 1.48, 0.72, 5.20),
            (sx * 1.66, 0.58, 4.65),
            p_hip_b,
        ]
        add_curve_tube(f"HipNerve_{side}", pts_hip, 0.105, M["TealGlow"], ("GRADIENT", "Pelvis", f"{side}_Thigh", p_hip_a, p_hip_b))

        # Inner secondary glowing braided nerve filament: Pelvis -> Thigh
        p_hip2_a = (sx * 0.86, -0.35, 4.88)
        p_hip2_b = (sx * 1.52, -0.10, 4.18)
        add_curve_tube(
            f"HipNerveFront_{side}",
            [p_hip2_a, (sx * 1.24, -0.42, 4.58), p_hip2_b],
            0.072, M["TealGlow"], ("GRADIENT", "Pelvis", f"{side}_Thigh", p_hip2_a, p_hip2_b)
        )


def build_torso_furnace_and_head(M):
    add_box("TorsoBack", (0, 0.45, 7.35), (3.55, 2.25, 2.75), M["Steel"], "Chest", bevel=0.35, segs=2)
    add_sphere("TorsoDome", (0, 0.15, 8.25), (1.72, 1.45, 1.05), M["Steel"], "Chest", segs=14, rings=8)

    for vx in (-0.38, 0.0, 0.38):
        add_box(f"CrownVent_{vx}", (vx, -0.45, 9.10), (0.16, 0.55, 0.16), M["TealGlow"], "Chest", rot=(0.25, 0, 0), bevel=0.02)
    for sx in (-1, 1):
        add_spike(f"CrownSpike1_{sx}", (sx * 0.95, -0.15, 8.95), (sx * 0.32, -0.18, 0.92), 0.72, 0.14, M["RustSpike"], "Chest")
        add_spike(f"CrownSpike2_{sx}", (sx * 1.25, 0.65, 8.75), (sx * 0.45, 0.25, 0.85), 0.68, 0.13, M["RustSpike"], "Chest")
        add_spike(f"BrowSpike_{sx}", (sx * 1.38, -1.65, 8.92), (sx * 0.22, -0.18, 0.95), 0.62, 0.12, M["RustSpike"], "Chest")

    # Dark recessed interior chest cavity
    add_box("FurnaceRecess", (0, -0.82, 6.78), (2.45, 1.35, 1.85), M["DarkSteel"], "Chest", bevel=0.08)

    # PULSING CYAN/TEAL + FIERY ORANGE FURNACE CORE (tucked tightly inside recess!)
    add_sphere("FurnaceHeartTeal", (0, -0.95, 6.65), (0.72, 0.54, 0.64), M["FurnaceCore"], "Core_Glow", segs=10, rings=7)
    for sx in (-1, 1):
        add_sphere(f"FurnaceSideGlow_{sx}", (sx * 1.05, -0.78, 6.82), (0.42, 0.52, 0.44), M["FurnaceOrange"], "Chest", segs=8, rings=6)
        add_sphere(f"FurnaceRearGlow_{sx}", (sx * 0.96, 0.26, 7.08), (0.40, 0.42, 0.42), M["TealGlow"], "Chest", segs=8, rings=6)
        add_box(f"JawSideOrange_{sx}", (sx * 1.24, -1.62, 6.48), (0.24, 0.68, 0.46), M["FurnaceOrange"], "Chest", bevel=0.04)
    for ix in (-0.42, 0.0, 0.42):
        add_rod(f"CoreGlowRod_{ix}", (ix, -1.36, 6.12), (ix * 0.75, -1.26, 6.92), 0.095, M["FurnaceCore"], "Core_Glow", verts=6)

    # ------------------------------------------------------------------
    # CURVED RED SLOTTED VISOR / UPPER JAW BUMPER (wraps cleanly around face!)
    # ------------------------------------------------------------------
    def visor_arc(x, base_y=-2.82, curve=0.52):
        u = max(-1.0, min(1.0, x / 1.56))
        return base_y + (u * u) * curve

    # Curved arched top brow & mid brow tubes wrapping smoothly back into cheeks
    brow_xs = [-1.58, -1.16, -0.72, -0.32, 0.0, 0.32, 0.72, 1.16, 1.58]
    top_brow_pts = [(x, visor_arc(x, -2.92, 0.68), 8.66 + (1.0 - (x / 1.58) ** 2) * 0.14) for x in brow_xs]
    mid_brow_pts = [(x, visor_arc(x, -3.02, 0.74), 7.36) for x in brow_xs]
    add_curve_tube("RedBrowTopArc", top_brow_pts, 0.22, M["RedPaint"], "Chest", res_u=6, bevel_res=3)
    add_curve_tube("RedBrowMidArc", mid_brow_pts, 0.18, M["RedPaint"], "Chest", res_u=6, bevel_res=3)

    # Open-framed curved cheek armor wings wrapping back to torso
    for sx in (-1, 1):
        add_box(f"RedCheekUpper_{sx}", (sx * 1.58, -1.92, 8.02), (0.30, 1.32, 1.42), M["RedPaint"], "Chest", rot=(0, 0, sx * -0.24), bevel=0.08, segs=2)
        add_rod(f"RedCheekRearStrut_{sx}", (sx * 1.52, -1.38, 7.42), (sx * 1.46, -1.52, 6.18), 0.14, M["RedPaint"], "Chest", verts=8)
        add_rod(f"RedCheekRail_{sx}", (sx * 1.62, -1.28, 7.98), (sx * 1.58, -2.35, 7.98), 0.10, M["RedPaint"], "Chest")

    # Curved vertical red grille slats following the wrap-around face arc!
    for idx, gx in enumerate((-1.22, -0.82, -0.40, 0.0, 0.40, 0.82, 1.22)):
        gy = visor_arc(gx, -2.98, 0.72)
        ang_z = -(gx / 1.56) * 0.38
        add_box(f"RedVisorSlat_{idx}", (gx, gy, 8.02), (0.17, 0.22, 1.30), M["RedPaint"], "Chest", rot=(0, 0, ang_z), bevel=0.03)

    # Glowing cyan-teal eye slits peering fiercely behind the curved red slats
    for sx in (-1, 1):
        add_box(f"EyeGlow_{sx}", (sx * 0.60, -2.42, 8.02), (0.56, 0.24, 0.38), M["TealGlow"], "Chest", rot=(0, sx * -0.18, sx * -0.20), bevel=0.04)

    # Upper row of jagged metallic teeth following the curved jaw arc
    upper_teeth = [
        (-1.26, 0.72, 0.18),
        (-0.86, 0.88, 0.20),
        (-0.44, 0.68, 0.17),
        (-0.04, 0.82, 0.19),
        ( 0.38, 0.74, 0.18),
        ( 0.80, 0.90, 0.20),
        ( 1.24, 0.70, 0.18),
    ]
    for i, (tx, tlen, tr) in enumerate(upper_teeth):
        ty = visor_arc(tx, -3.02, 0.72) + 0.04
        add_spike(f"UpperTooth_{i}", (tx, ty, 7.26), (tx * 0.06, -0.12, -1.0), tlen, tr, M["Tooth"], "Chest", verts=5)
    for sx in (-1, 1):
        add_spike(f"UpperSideFangA_{sx}", (sx * 1.40, -1.98, 7.26), (sx * 0.18, -0.18, -1.0), 0.72, 0.17, M["Tooth"], "Chest", verts=5)

    # ------------------------------------------------------------------
    # CURVED ARTICULATED LOWER JAW (bound to `Jaw` bone)
    # ------------------------------------------------------------------
    jaw_pts = [(x, visor_arc(x, -2.98, 0.86), 5.78) for x in [-1.42, -1.02, -0.56, 0.0, 0.56, 1.02, 1.42]]
    add_curve_tube("RedJawChinArc", jaw_pts, 0.20, M["RedPaint"], "Jaw", res_u=6, bevel_res=3)
    for sx in (-1, 1):
        add_box(f"RedJawArm_{sx}", (sx * 1.38, -1.90, 5.84), (0.28, 1.42, 0.28), M["RedPaint"], "Jaw", rot=(0.08, 0, sx * -0.18), bevel=0.06)
        add_box(f"JawBolt_{sx}", (sx * 1.54, -1.42, 6.04), (0.24, 0.24, 0.24), M["DarkSteel"], "Jaw", bevel=0.04)
        add_spike(f"LowerSideFangA_{sx}", (sx * 1.28, -1.96, 5.95), (sx * 0.15, -0.18, 1.0), 0.64, 0.16, M["Tooth"], "Jaw", verts=5)

    lower_teeth = [
        (-1.12, 0.66, 0.17),
        (-0.72, 0.82, 0.19),
        (-0.30, 0.64, 0.16),
        ( 0.12, 0.78, 0.19),
        ( 0.56, 0.70, 0.18),
        ( 1.00, 0.84, 0.19),
    ]
    for i, (tx, tlen, tr) in enumerate(lower_teeth):
        ty = visor_arc(tx, -2.94, 0.82) + 0.05
        add_spike(f"LowerTooth_{i}", (tx, ty, 5.94), (tx * 0.04, -0.12, 1.0), tlen, tr, M["Tooth"], "Jaw", verts=5)


def build_shopping_cart_cage(M):
    """
    Tall tilted-back spiked wire shopping-cart backpack with smooth Chest -> Cage_Lower -> Cage_Upper
    flexibility and organic COILED glowing teal conduits bound to Cable_Mid / Cable_Top.
    """
    wire_r = 0.058
    frame_r = 0.115
    cage_w = ("CAGE_Z", 8.2, 14.8)

    def cage_rect(t):
        z = 8.0 + t * 6.75
        half_w = 2.08 - t * 0.36
        y_front = -0.35 + t * 1.38
        y_back = 2.45 + t * 0.88
        return half_w, y_front, y_back, z

    hw0, yf0, yb0, z0 = cage_rect(0.0)
    hw1, yf1, yb1, z1 = cage_rect(1.0)
    for sx in (-1, 1):
        add_rod(f"CageCornerF_{sx}", (sx * hw0, yf0, z0), (sx * hw1, yf1, z1), frame_r, M["Steel"], cage_w, verts=10)
        add_rod(f"CageCornerB_{sx}", (sx * hw0, yb0, z0), (sx * hw1, yb1, z1), frame_r, M["Steel"], cage_w, verts=10)
        add_rod(f"RearHandleStrutTop_{sx}", (sx * hw0, yf0 + 0.1, 8.65), (sx * 2.15, 3.85, 10.45), frame_r * 0.92, M["Steel"], "Cage_Lower", verts=8)
        add_rod(f"RearHandleStrutLow_{sx}", (sx * 1.92, 0.75, 6.20), (sx * 2.15, 3.85, 10.45), frame_r * 0.95, M["Steel"], "Cage_Lower", verts=8)
        add_rod(f"CageCradle_{sx}", (sx * 1.55, 0.25, 6.05), (sx * 1.95, 2.55, 6.45), frame_r, M["DarkSteel"], "Chest", verts=8)

    # Rear Red Push Handle
    add_rod("RearRedPushBar", (-2.18, 3.92, 10.48), (2.18, 3.92, 10.48), 0.21, M["RedPaint"], "Cage_Lower", verts=12)
    for sx in (-1, 1):
        add_cyl(f"RearRedCap_{sx}", (sx * 2.22, 3.92, 10.48), 0.24, 0.26, M["RedPaint"], "Cage_Lower", rot=(0, math.pi / 2, 0), verts=12)

    # Top Red Bumper/Handle Bar
    add_rod("TopRedHandleF", (-hw1 + 0.05, yf1, z1), (hw1 - 0.05, yf1, z1), 0.17, M["RedPaint"], "Cage_Upper", verts=12)
    for sx in (-1, 1):
        add_rod(f"TopRedCorner_{sx}", (sx * hw1, yf1, z1), (sx * hw1, yf1 + 0.12, z1 - 0.95), 0.15, M["RedPaint"], "Cage_Upper", verts=10)
    add_rod("TopBackFrame", (-hw1, yb1, z1), (hw1, yb1, z1), frame_r, M["Steel"], "Cage_Upper", verts=10)
    for sx in (-1, 1):
        add_rod(f"TopSideFrame_{sx}", (sx * hw1, yf1, z1), (sx * hw1, yb1, z1), frame_r, M["Steel"], "Cage_Upper", verts=10)

    # Horizontal wire lattice rings
    n_rings = 10
    for i in range(n_rings):
        t = i / (n_rings - 1)
        hw, yf, yb, z = cage_rect(t)
        add_rod(f"WireH_F_{i}", (-hw, yf, z), (hw, yf, z), wire_r, M["WireSteel"], cage_w, verts=6)
        add_rod(f"WireH_B_{i}", (-hw, yb, z), (hw, yb, z), wire_r, M["WireSteel"], cage_w, verts=6)
        add_rod(f"WireH_L_{i}", (hw, yf, z), (hw, yb, z), wire_r, M["WireSteel"], cage_w, verts=6)
        add_rod(f"WireH_R_{i}", (-hw, yf, z), (-hw, yb, z), wire_r, M["WireSteel"], cage_w, verts=6)

    # Vertical wire ribs
    for k in range(-4, 5):
        frac = k / 4.0
        add_rod(f"WireV_F_{k}", (frac * hw0, yf0, z0), (frac * hw1, yf1, z1), wire_r, M["WireSteel"], cage_w, verts=6)
        add_rod(f"WireV_B_{k}", (frac * hw0, yb0, z0), (frac * hw1, yb1, z1), wire_r, M["WireSteel"], cage_w, verts=6)
    for k in range(1, 5):
        frac = k / 5.0
        y0_s = yf0 + frac * (yb0 - yf0)
        y1_s = yf1 + frac * (yb1 - yf1)
        for sx in (-1, 1):
            add_rod(f"WireV_S_{sx}_{k}", (sx * hw0, y0_s, z0), (sx * hw1, y1_s, z1), wire_r, M["WireSteel"], cage_w, verts=6)

    # Lower rear shopping-cart basket
    for lz in (6.45, 7.15, 7.85, 8.55, 9.25, 9.95):
        frac = (lz - 6.45) / 3.50
        hw_l = 1.92 + frac * 0.25
        y_back_l = 2.65 + frac * 1.15
        bw = "Cage_Lower" if lz >= 7.8 else "Chest"
        add_rod(f"LowBasketB_{lz}", (-hw_l, y_back_l, lz), (hw_l, y_back_l, lz), wire_r, M["WireSteel"], bw, verts=6)
        for sx in (-1, 1):
            add_rod(f"LowBasketS_{sx}_{lz}", (sx * hw_l, 0.85, lz), (sx * hw_l, y_back_l, lz), wire_r, M["WireSteel"], bw, verts=6)
    for k in range(-4, 5):
        frac = k / 4.0
        add_rod(f"LowBasketV_{k}", (frac * 1.92, 2.65, 6.45), (frac * 2.15, 3.80, 10.10), wire_r, M["WireSteel"], ("GRADIENT", "Chest", "Cage_Lower", (0, 2.65, 6.45), (0, 3.80, 10.10)), verts=6)
    for k in range(-3, 4):
        fx = k * 0.56
        add_rod(f"LowBasketFloor_{k}", (fx, 0.75, 6.40), (fx, 2.65, 6.45), wire_r, M["WireSteel"], "Chest", verts=6)

    # Spikes along tall cage
    spike_levels = [0.22, 0.42, 0.62, 0.80, 0.96]
    for si, t in enumerate(spike_levels):
        hw, yf, yb, z = cage_rect(t)
        slen = 0.82 + (0.28 if si in (1, 3, 4) else 0.0)
        sb = "Cage_Upper" if t >= 0.55 else "Cage_Lower"
        for sx in (-1, 1):
            add_spike(f"CageSideSpikeF_{sx}_{si}", (sx * hw, yf + 0.35, z), (sx * 0.92, -0.18, 0.32), slen, 0.125, M["RustSpike"], sb)
            add_spike(f"CageSideSpikeB_{sx}_{si}", (sx * hw, yb - 0.35, z), (sx * 0.88, 0.32, 0.36), slen * 0.88, 0.115, M["RustSpike"], sb)
    top_spikes = [
        (-1.45, yf1 + 0.18, (-0.38, -0.15, 0.92), 1.25),
        (-0.85, yf1 + 0.45, (-0.18,  0.10, 0.98), 1.05),
        ( 0.05, yf1 + 0.25, ( 0.04, -0.12, 0.99), 0.92),
        ( 0.88, yf1 + 0.42, ( 0.22,  0.10, 0.97), 1.08),
        ( 1.48, yf1 + 0.18, ( 0.40, -0.15, 0.90), 1.28),
    ]
    for i, (tx, ty, td, tl) in enumerate(top_spikes):
        add_spike(f"CageTopSpike_{i}", (tx, ty, z1), td, tl, 0.135, M["RustSpike"], "Cage_Upper")

    # Barbed Wire wrapped snugly across upper cage
    hw_b1, yf_b1, yb_b1, z_b1 = cage_rect(0.62)
    hw_b2, yf_b2, yb_b2, z_b2 = cage_rect(0.75)
    bw1 = [
        (-hw_b1 - 0.04, yf_b1 + 0.05, z_b1 - 0.05),
        (-hw_b1 * 0.55, yf_b1 - 0.06, z_b1 + 0.18),
        ( 0.0,          yf_b1 - 0.08, z_b1 - 0.10),
        ( hw_b1 * 0.55, yf_b1 - 0.05, z_b1 + 0.16),
        ( hw_b1 + 0.04, yf_b1 + 0.08, z_b1 - 0.04),
    ]
    bw2 = [
        (-hw_b2 - 0.04, yb_b2 - 0.05, z_b2),
        (-hw_b2 * 0.50, yb_b2 + 0.08, z_b2 - 0.18),
        ( 0.0,          yb_b2 + 0.10, z_b2 + 0.14),
        ( hw_b2 * 0.50, yb_b2 + 0.06, z_b2 - 0.14),
        ( hw_b2 + 0.04, yb_b2 - 0.04, z_b2 + 0.06),
    ]
    add_barbed_wire("BarbedWire_Front", bw1, M["DarkSteel"], "Cage_Upper", wire_r=0.036, barb_interval=0.58)
    add_barbed_wire("BarbedWire_Back", bw2, M["DarkSteel"], "Cage_Upper", wire_r=0.036, barb_interval=0.58)

    # ORGANIC COILED GLOWING TEAL CONDUIT inside the tall wire cage (replaces straight line!)
    cable_w = ("CABLE_Z", 8.2, 11.4, 14.2)
    coil_pts_main = []
    n_seg = 18
    for i in range(n_seg):
        u = i / (n_seg - 1)
        z = 7.45 + u * 6.85
        t_cage = max(0.0, min(1.0, (z - 8.0) / 6.75))
        hw, yf, yb, _ = cage_rect(t_cage)
        yc = (yf + yb) * 0.5
        ang = u * math.pi * 4.4  # ~2.2 rich organic helical loops!
        rad_x = 1.18 * (0.72 + 0.28 * math.sin(u * math.pi))
        rad_y = 0.68 * (0.65 + 0.35 * math.cos(u * math.pi * 2.0))
        x = math.sin(ang) * rad_x
        y = yc + math.cos(ang) * rad_y
        coil_pts_main.append((x, y, z))
    add_curve_tube("CageCoiledTealMain", coil_pts_main, 0.095, M["TealGlow"], cable_w, res_u=3, bevel_res=1)

    # Secondary thinner wrapping helix snaking side-to-side near the outer rails
    for sx in (-1, 1):
        side_pts = []
        for i in range(11):
            u = i / 10.0
            z = 7.55 + u * 6.55
            t_cage = max(0.0, min(1.0, (z - 8.0) / 6.75))
            hw, yf, yb, _ = cage_rect(t_cage)
            yc = (yf + yb) * 0.5
            x = sx * (hw * 0.72 + 0.22 * math.sin(u * math.pi * 3.8))
            y = yc + 0.48 * math.cos(u * math.pi * 3.2 + sx)
            side_pts.append((x, y, z))
        add_curve_tube(f"CageSideCoil_{sx}", side_pts, 0.068, M["TealGlow"], cable_w, res_u=3, bevel_res=1)


def build_arm(side, sx, M):
    b_sh = f"{side}_Shoulder"
    b_ua = f"{side}_UpperArm"
    b_en = f"{side}_ElbowNerve"
    b_fa = f"{side}_Forearm"
    b_ha = f"{side}_Hand"

    # Bolted shoulder drum + armored pauldron with 3 spikes
    add_cyl(f"{side}_ShoulderDrum", (sx * 2.15, -0.35, 7.55), 0.78, 0.92, M["DarkSteel"], b_sh, rot=(0, math.pi / 2, 0), verts=14)
    add_sphere(f"{side}_Pauldron", (sx * 2.48, -0.35, 7.82), (0.86, 0.98, 0.76), M["Steel"], b_sh, segs=12, rings=8)
    add_spike(f"{side}_ShSpike1", (sx * 3.05, -0.45, 8.15), (sx * 0.85, -0.15, 0.50), 0.72, 0.145, M["RustSpike"], b_sh)
    add_spike(f"{side}_ShSpike2", (sx * 2.75, -0.05, 8.42), (sx * 0.55, 0.18, 0.82), 0.56, 0.125, M["RustSpike"], b_sh)
    add_spike(f"{side}_ShSpike3", (sx * 2.85, -0.82, 7.85), (sx * 0.78, -0.52, 0.25), 0.48, 0.11, M["RustSpike"], b_sh)

    # Upper arm twin piston struts
    add_rod(f"{side}_UpperStrutA", (sx * 2.55, -0.40, 7.35), (sx * 3.22, -0.45, 5.45), 0.34, M["Steel"], b_ua, verts=10)
    add_rod(f"{side}_UpperStrutB", (sx * 2.45, -0.05, 7.25), (sx * 3.06, -0.15, 5.58), 0.18, M["DarkSteel"], b_ua, verts=8)

    # NERVE 1: Spine -> UpperArm (smoothly blended shoulder nerve conduit!)
    p_sn_a = (sx * 1.45, 0.28, 6.28)
    p_sn_b = (sx * 2.78, -0.32, 6.82)
    add_curve_tube(
        f"{side}_ShoulderNerve",
        [p_sn_a, (sx * 2.15, 0.22, 6.08), (sx * 2.65, -0.08, 6.28), p_sn_b],
        0.102, M["TealGlow"], ("GRADIENT", "Spine", b_ua, p_sn_a, p_sn_b), res_u=4, bevel_res=1
    )
    # Companion thin front shoulder nerve
    p_sn2_a = (sx * 1.52, -0.45, 6.38)
    p_sn2_b = (sx * 2.68, -0.58, 6.95)
    add_curve_tube(
        f"{side}_ShoulderNerveFront",
        [p_sn2_a, (sx * 2.18, -0.68, 6.22), p_sn2_b],
        0.068, M["TealGlow"], ("GRADIENT", "Spine", b_ua, p_sn2_a, p_sn2_b), res_u=4, bevel_res=1
    )

    # NERVE 2: UpperArm -> ElbowNerve -> Forearm (bends smoothly when elbow flexes!)
    p_elbow = (sx * 3.22, -0.45, 5.45)
    p_wrist = (sx * 3.60, -1.62, 3.05)
    p_en_a = (sx * 2.86, -0.12, 6.45)
    p_en_m = (sx * 3.06, 0.12, 5.45)
    p_en_b = (sx * 3.36, -0.78, 4.48)
    add_curve_tube(
        f"{side}_ElbowNerveTube",
        [p_en_a, (sx * 2.98, 0.08, 5.95), p_en_m, (sx * 3.22, -0.25, 4.92), p_en_b],
        0.095, M["TealGlow"], ("MULTI", [(b_ua, Vector(p_en_a)), (b_en, Vector(p_en_m)), (b_fa, Vector(p_en_b))]),
        res_u=4, bevel_res=1
    )

    # Bolted elbow joint drum
    add_cyl(f"{side}_ElbowHub", p_elbow, 0.50, 0.90, M["DarkSteel"], b_fa, rot=(0, math.pi / 2, 0), verts=12)

    # Chunky armored forearm gauntlet oriented along elbow -> wrist
    add_oriented_box(f"{side}_ForearmArmor", p_elbow, p_wrist, 0.86, 0.98, M["Steel"], b_fa, bevel=0.10, segs=2)
    add_oriented_box(f"{side}_ForearmInner", (sx * 3.05, -0.45, 5.38), (sx * 3.42, -1.55, 3.12), 0.48, 0.58, M["DarkSteel"], b_fa, bevel=0.05)
    for sp_i, t in enumerate((0.22, 0.52, 0.80)):
        px = p_elbow[0] + (p_wrist[0] - p_elbow[0]) * t + sx * 0.42
        py = p_elbow[1] + (p_wrist[1] - p_elbow[1]) * t
        pz = p_elbow[2] + (p_wrist[2] - p_elbow[2]) * t
        slen = 0.60 if sp_i != 1 else 0.78
        add_spike(f"{side}_FaSpike_{sp_i}", (px, py, pz), (sx * 0.92, -0.18, 0.25), slen, 0.13, M["RustSpike"], b_fa)

    # Wrist drum & heavy spiked hand/gauntlet
    add_cyl(f"{side}_WristHub", p_wrist, 0.44, 0.78, M["DarkSteel"], b_ha, rot=(0.42, math.pi / 2, 0), verts=10)
    add_box(f"{side}_HandPalm", (sx * 3.68, -1.92, 2.52), (0.84, 0.96, 0.88), M["Steel"], b_ha, rot=(0.28, 0, 0), bevel=0.10)
    add_spike(f"{side}_HandSpikeA", (sx * 4.05, -1.90, 2.68), (sx * 0.94, -0.22, 0.25), 0.45, 0.11, M["RustSpike"], b_ha)
    add_spike(f"{side}_HandSpikeB", (sx * 3.98, -2.24, 2.40), (sx * 0.85, -0.45, 0.15), 0.38, 0.095, M["RustSpike"], b_ha)

    # 3 INDEPENDENTLY ARTICULATED CLAWED FINGERS (Claw_1, Claw_2, Claw_3)
    finger_offsets = [(-0.28, 0.18, f"{side}_Claw_1"), (0.0, 0.30, f"{side}_Claw_2"), (0.28, 0.18, f"{side}_Claw_3")]
    for fi, (fy, fext, cb) in enumerate(finger_offsets):
        px = sx * 3.74
        py = -1.98 + fy
        p0 = (px, py, 2.18)
        p1 = (px - sx * 0.04, py - 0.28, 1.62)
        p2 = (px - sx * 0.42, py - 0.42, 1.18 - fext * 0.12)
        add_rod(f"{side}_FingA_{fi}", p0, p1, 0.145, M["Steel"], cb, verts=8)
        add_rod(f"{side}_FingB_{fi}", p1, p2, 0.115, M["DarkSteel"], cb, verts=8, r2=0.025)
    # Opposable inner thumb claw (bound to Claw_1 for gripping sync)
    t0 = (sx * 3.32, -2.08, 2.38)
    t1 = (sx * 2.98, -2.28, 1.88)
    t2 = (sx * 2.88, -2.12, 1.48)
    add_rod(f"{side}_ThumbA", t0, t1, 0.14, M["Steel"], f"{side}_Claw_1", verts=8)
    add_rod(f"{side}_ThumbB", t1, t2, 0.11, M["DarkSteel"], f"{side}_Claw_1", verts=8, r2=0.025)


def build_leg(side, sx, M):
    b_th = f"{side}_Thigh"
    b_sh = f"{side}_Shin"
    b_ft = f"{side}_Foot"
    b_wh = f"Wheel_{side}"

    add_cyl(f"{side}_HipHub", (sx * 1.48, 0.05, 4.65), 0.56, 0.85, M["DarkSteel"], b_th, rot=(0, math.pi / 2, 0), verts=12)
    p_hip = (sx * 1.62, 0.05, 4.55)
    p_knee = (sx * 1.78, 1.05, 3.55)
    add_rod(f"{side}_ThighBeam", p_hip, p_knee, 0.34, M["Steel"], b_th, verts=10)
    add_box(f"{side}_ThighArmor", (sx * 1.74, 0.52, 4.10), (0.68, 1.45, 0.56), M["Steel"], b_th, rot=(-0.78, 0, 0), bevel=0.07)

    add_cyl(f"{side}_KneeHub", p_knee, 0.54, 0.86, M["DarkSteel"], b_sh, rot=(0, math.pi / 2, 0), verts=12)
    add_cyl(f"{side}_KneeBolt", (sx * 2.15, 1.05, 3.55), 0.24, 0.24, M["Steel"], b_sh, rot=(0, math.pi / 2, 0), verts=10)

    p_front_knee = (sx * 1.82, -0.32, 2.38)
    add_rod(f"{side}_ShinBeam", p_knee, p_front_knee, 0.32, M["Steel"], b_sh, verts=10)
    add_box(f"{side}_ShinArmor", (sx * 1.82, 0.36, 2.96), (0.66, 1.72, 0.52), M["Steel"], b_sh, rot=(0.72, 0, 0), bevel=0.07)

    # NERVE 3: Thigh -> Shin (smoothly blended flexible knee nerve conduit!)
    p_kn_a = (sx * 1.54, 0.42, 4.22)
    p_kn_b = (sx * 1.66, 0.46, 2.65)
    add_curve_tube(
        f"{side}_KneeNerve",
        [p_kn_a, (sx * 1.62, 1.38, 3.52), (sx * 1.68, 1.18, 2.95), p_kn_b],
        0.092, M["TealGlow"], ("GRADIENT", b_th, b_sh, p_kn_a, p_kn_b), res_u=4, bevel_res=1
    )

    add_cyl(f"{side}_FrontShinHub", p_front_knee, 0.44, 0.78, M["DarkSteel"], b_ft, rot=(0, math.pi / 2, 0), verts=12)
    for sp_a, sz in ((0.0, 2.55), (-0.35, 2.28), (0.35, 2.28)):
        add_spike(f"{side}_ShinSpike_{sz}_{sp_a}", (sx * 1.82 + sp_a * 0.25, -0.62, sz), (sx * 0.15 + sp_a * 0.4, -0.92, 0.22), 0.48, 0.11, M["RustSpike"], b_ft)

    p_ankle = (sx * 1.86, 0.95, 0.92)
    add_rod(f"{side}_AnkleStrut", p_front_knee, p_ankle, 0.28, M["Steel"], b_ft, verts=10)

    add_box(f"{side}_FootBlock", (sx * 1.86, 0.38, 0.48), (0.86, 1.52, 0.58), M["Steel"], b_ft, bevel=0.08)
    add_box(f"{side}_CasterFork", (sx * 1.86, 1.22, 0.92), (0.82, 0.72, 0.68), M["DarkSteel"], b_ft, bevel=0.06)

    claws = [
        (0.0,         -1.52, 0.22),
        (sx * -0.52,  -1.15, 0.18),
        (sx *  0.54,  -1.15, 0.18),
    ]
    for ci, (cx_off, cy_tip, cr1) in enumerate(claws):
        c_base = (sx * 1.86 + cx_off * 0.45, -0.25, 0.34)
        c_mid = (sx * 1.86 + cx_off * 0.85, (cy_tip - 0.25) * 0.52, 0.24)
        c_tip = (sx * 1.86 + cx_off, cy_tip, 0.06)
        add_rod(f"{side}_ClawA_{ci}", c_base, c_mid, cr1, M["Steel"], b_ft, verts=7)
        add_rod(f"{side}_ClawB_{ci}", c_mid, c_tip, cr1 * 0.80, M["DarkSteel"], b_ft, verts=6, r2=0.03)

    # Rear Caster Wheel (centered at Z = 0.78, radius 0.78 -> bottom tangent Z = 0.0!)
    wh_loc = (sx * 1.86, 1.42, 0.78)
    add_cyl(f"{side}_CasterTire", wh_loc, 0.78, 0.48, M["Rubber"], b_wh, rot=(0, math.pi / 2, 0), verts=22)
    add_cyl(f"{side}_CasterRim", wh_loc, 0.46, 0.54, M["Steel"], b_wh, rot=(0, math.pi / 2, 0), verts=14)
    add_cyl(f"{side}_CasterAxle", wh_loc, 0.18, 0.90, M["DarkSteel"], b_wh, rot=(0, math.pi / 2, 0), verts=10)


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
    elif kind == "MULTI":
        _, targets = weight_spec
        vgs = [(get_vg(bn), pos) for bn, pos in targets]
        for v in obj.data.vertices:
            wp = mw @ v.co
            raw = [1.0 / ((wp - pos).length_squared + 0.16) for _, pos in targets]
            s = sum(raw)
            for (vg, _), rw in zip(vgs, raw):
                w = rw / s
                if w > 0.02:
                    vg.add([v.index], w, "REPLACE")
    elif kind == "CAGE_Z":
        _, z_low, z_high = weight_spec
        vg_ch, vg_lo, vg_hi = get_vg("Chest"), get_vg("Cage_Lower"), get_vg("Cage_Upper")
        for v in obj.data.vertices:
            z = (mw @ v.co).z
            if z <= z_low + 0.6:
                t = smoothstep((z - (z_low - 0.5)) / 1.1)
                if 1.0 - t > 0.01:
                    vg_ch.add([v.index], 1.0 - t, "REPLACE")
                if t > 0.01:
                    vg_lo.add([v.index], t, "REPLACE")
            else:
                z_mid = 11.4
                t = smoothstep((z - (z_mid - 1.1)) / 2.2)
                if 1.0 - t > 0.01:
                    vg_lo.add([v.index], 1.0 - t, "REPLACE")
                if t > 0.01:
                    vg_hi.add([v.index], t, "REPLACE")
    elif kind == "CABLE_Z":
        _, z0, z1, z2 = weight_spec
        vg_lo, vg_mid, vg_top = get_vg("Cage_Lower"), get_vg("Cable_Mid"), get_vg("Cable_Top")
        for v in obj.data.vertices:
            z = (mw @ v.co).z
            if z <= z1:
                t = smoothstep((z - z0) / max(z1 - z0, 0.1))
                if 1.0 - t > 0.01:
                    vg_lo.add([v.index], 1.0 - t, "REPLACE")
                if t > 0.01:
                    vg_mid.add([v.index], t, "REPLACE")
            else:
                t = smoothstep((z - z1) / max(z2 - z1, 0.1))
                if 1.0 - t > 0.01:
                    vg_mid.add([v.index], 1.0 - t, "REPLACE")
                if t > 0.01:
                    vg_top.add([v.index], t, "REPLACE")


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
# Pro-Animator Keyframed Actions (Bezier easing, anticipation, overshoot, secondary lag)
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
        # Convert intuitive world-aligned (pitch_x, roll_y, yaw_z) deltas cleanly to bone-local Euler
        # Wait: use bone rest matrix so positive X always pitches UP/FORWARD consistently!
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
    # Blender 5.x layered action API fallback safety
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
    # Push onto NLA track so FBX export picks up every action cleanly
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = act.name
    strip = track.strips.new(act.name, 1, act)
    strip.frame_end = frames
    track.mute = True


def build_animations(arm_obj):
    # 1. IDLE (60f loop): heavy menacing breathing, hip weight shift, jaw chomp, cage sway, claw flex
    act = _begin_action(arm_obj, "Idle", 60, loop=True)
    for f in range(0, 61, 5):
        t = (f / 60.0) * math.tau
        s = math.sin(t)
        c = math.cos(t)
        s_lag = math.sin(t - 0.55)
        s_lag2 = math.sin(t - 1.05)
        _key_bone(arm_obj, "Pelvis", f, rot_deg=(0, s * 2.5, c * 3.0), loc=(s * 0.14, 0, c * 0.14))
        _key_bone(arm_obj, "Spine", f, rot_deg=(c * 3.5, 0, s * 2.5))
        _key_bone(arm_obj, "Chest", f, rot_deg=(-c * 4.0, -s * 2.0, s * 5.0))
        _key_bone(arm_obj, "Jaw", f, rot_deg=(8.0 + 7.0 * abs(math.sin(t * 2.0)), 0, 0))
        _key_bone(arm_obj, "Core_Glow", f, scale=(1.0 + 0.12 * s, 1.0 + 0.12 * s, 1.0 + 0.12 * s))
        _key_bone(arm_obj, "Cage_Lower", f, rot_deg=(s_lag * 3.5, 0, -s_lag * 2.5))
        _key_bone(arm_obj, "Cage_Upper", f, rot_deg=(s_lag2 * 5.5, c * 2.0, -s_lag2 * 3.5))
        _key_bone(arm_obj, "Cable_Mid", f, rot_deg=(s_lag * 6.0, 0, s_lag2 * 5.0))
        _key_bone(arm_obj, "Cable_Top", f, rot_deg=(s_lag2 * 9.0, c * 4.0, -s_lag * 6.0))
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=(-5 + s * 6, 0, 6 + c * 3))
        _key_bone(arm_obj, "L_Forearm", f, rot_deg=(12 + s_lag * 7, 0, 0))
        _key_bone(arm_obj, "L_ElbowNerve", f, rot_deg=(s_lag * 8, 0, 0))
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=(-5 - s * 6, 0, -6 - c * 3))
        _key_bone(arm_obj, "R_Forearm", f, rot_deg=(12 - s_lag * 7, 0, 0))
        _key_bone(arm_obj, "R_ElbowNerve", f, rot_deg=(-s_lag * 8, 0, 0))
        for side, sgn in (("L", 1), ("R", -1)):
            cf = 8.0 + 10.0 * (0.5 + 0.5 * math.sin(t + sgn * 0.6))
            _key_bone(arm_obj, f"{side}_Claw_1", f, rot_deg=(cf, 0, 0))
            _key_bone(arm_obj, f"{side}_Claw_2", f, rot_deg=(cf * 1.15, 0, 0))
            _key_bone(arm_obj, f"{side}_Claw_3", f, rot_deg=(cf * 0.9, 0, 0))
        _key_bone(arm_obj, "Wheel_L", f, rot_deg=(s * 8.0, 0, 0))
        _key_bone(arm_obj, "Wheel_R", f, rot_deg=(-s * 8.0, 0, 0))
    _finalize_action(arm_obj, act, 60)

    # 2. WALK (36f loop): heavy reverse-joint mechanical stomp, opposite arm swing, spinning caster wheels, cage whip
    act = _begin_action(arm_obj, "Walk", 36, loop=True)
    for f in range(0, 37, 3):
        t = (f / 36.0) * math.tau
        sl = math.sin(t)
        sr = math.sin(t + math.pi)
        bob = abs(math.sin(t)) * 0.34
        _key_bone(arm_obj, "Pelvis", f, rot_deg=(4.0, sl * 5.0, sl * 6.0), loc=(sl * 0.22, 0, bob - 0.12))
        _key_bone(arm_obj, "Spine", f, rot_deg=(5.0 + math.cos(t * 2) * 3.0, -sl * 4.0, -sl * 8.0))
        _key_bone(arm_obj, "Chest", f, rot_deg=(3.0 + math.sin(t * 2) * 3.5, 0, -sl * 6.0))
        _key_bone(arm_obj, "Jaw", f, rot_deg=(12.0 + 6.0 * abs(math.cos(t * 2)), 0, 0))
        _key_bone(arm_obj, "Cage_Lower", f, rot_deg=(math.sin(t * 2 - 0.7) * 5.5, 0, -sl * 4.0))
        _key_bone(arm_obj, "Cage_Upper", f, rot_deg=(math.sin(t * 2 - 1.2) * 8.5, sl * 3.0, -sl * 5.0))
        _key_bone(arm_obj, "Cable_Mid", f, rot_deg=(math.sin(t * 2 - 0.9) * 8.0, 0, sl * 6.0))
        _key_bone(arm_obj, "Cable_Top", f, rot_deg=(math.sin(t * 2 - 1.4) * 12.0, -sl * 6.0, 0))

        # Legs (reverse-joint stride)
        _key_bone(arm_obj, "L_Thigh", f, rot_deg=(sl * 28.0, 0, 0))
        _key_bone(arm_obj, "L_Shin", f, rot_deg=(-max(0.0, sl) * 32.0 + 6.0, 0, 0))
        _key_bone(arm_obj, "L_Foot", f, rot_deg=(-sl * 12.0, 0, 0))
        _key_bone(arm_obj, "Wheel_L", f, rot_deg=((f / 36.0) * 360.0, 0, 0))

        _key_bone(arm_obj, "R_Thigh", f, rot_deg=(sr * 28.0, 0, 0))
        _key_bone(arm_obj, "R_Shin", f, rot_deg=(-max(0.0, sr) * 32.0 + 6.0, 0, 0))
        _key_bone(arm_obj, "R_Foot", f, rot_deg=(-sr * 12.0, 0, 0))
        _key_bone(arm_obj, "Wheel_R", f, rot_deg=((f / 36.0) * 360.0, 0, 0))

        # Opposite arms with elbow lag
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=(sr * 26.0, 0, 8.0))
        _key_bone(arm_obj, "L_Forearm", f, rot_deg=(18.0 + max(0.0, sr) * 18.0, 0, 0))
        _key_bone(arm_obj, "L_ElbowNerve", f, rot_deg=(sr * 12.0, 0, 0))
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=(sl * 26.0, 0, -8.0))
        _key_bone(arm_obj, "R_Forearm", f, rot_deg=(18.0 + max(0.0, sl) * 18.0, 0, 0))
        _key_bone(arm_obj, "R_ElbowNerve", f, rot_deg=(sl * 12.0, 0, 0))
    _finalize_action(arm_obj, act, 36)

    # 3. ATTACK (42f): crouch anticipation -> explosive right claw lunge swipe -> overshoot -> settle
    # NOTE: Using world-aligned Euler degrees! Character faces -Y (Z up):
    #   +X pitch = tilt head/torso UP/BACK; -X pitch = lean FORWARD toward player (-Y)
    #   +Z yaw   = rotate counter-clockwise (looking RIGHT/+X); -Z = LEFT/-X
    act = _begin_action(arm_obj, "Attack", 42, loop=False)
    attack_keys = [
        # (frame, pelvis_loc, pelvis_rot, spine_rot, chest_rot, jaw_x, r_ua, r_fa, l_ua, l_fa, cage_u, claw)
        (0,  (0, 0, 0),         (0, 0, 0),   (0, 0, 0),   (0, 0, 0),    4,   (0, 0, 0),       (0, 0, 0),   (0, 0, 0),      (0, 0, 0),   (0, 0, 0),    4),
        (10, (0, 0.35, -0.05),  (6, 0, -14), (8, 0, -18), (6, 0, -16),  -18, (38, 12, 22),    (-22, 0, 0), (-14, 0, -14),  (-18, 0, 0), (10, 0, -10), -12),
        (18, (0, -0.52, 0.36),  (-6, 0, 18), (-8, 0, 22), (-6, 0, 18),  -26, (-58, -16, -24), (-32, 0, 0), (24, 0, 18),    (-18, 0, 0), (-12, 0, 12), 22),
        (22, (0, -0.60, 0.42),  (-8, 0, 22), (-10, 0, 24),(-8, 0, 20),  -24, (-68, -20, -12), (-38, 0, 0), (30, 0, 22),    (-22, 0, 0), (-16, 0, 14), 26),
        (32, (0, -0.18, 0.14),  (-3, 0, 8),  (-4, 0, 10), (-3, 0, 8),   -10, (-20, -6, -4),   (-16, 0, 0), (8, 0, 8),      (-10, 0, 0), (8, 0, -6),   10),
        (42, (0, 0, 0),         (0, 0, 0),   (0, 0, 0),   (0, 0, 0),    4,   (0, 0, 0),       (0, 0, 0),   (0, 0, 0),      (0, 0, 0),   (0, 0, 0),    4),
    ]
    for f, ploc, prot, srot, crot, jx, rua, rfa, lua, lfa, cagu, cl in attack_keys:
        _key_bone(arm_obj, "Pelvis", f, rot_deg=prot, loc=ploc)
        _key_bone(arm_obj, "Spine", f, rot_deg=srot)
        _key_bone(arm_obj, "Chest", f, rot_deg=crot)
        _key_bone(arm_obj, "Jaw", f, rot_deg=(jx, 0, 0))
        _key_bone(arm_obj, "Core_Glow", f, scale=(1.0 + abs(jx) * 0.005, 1.0 + abs(jx) * 0.005, 1.0 + abs(jx) * 0.005))
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=rua)
        _key_bone(arm_obj, "R_Forearm", f, rot_deg=rfa)
        _key_bone(arm_obj, "R_ElbowNerve", f, rot_deg=(rfa[0] * 0.45, 0, 0))
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=lua)
        _key_bone(arm_obj, "L_Forearm", f, rot_deg=lfa)
        _key_bone(arm_obj, "L_ElbowNerve", f, rot_deg=(lfa[0] * 0.45, 0, 0))
        _key_bone(arm_obj, "Cage_Lower", f, rot_deg=(cagu[0] * 0.65, 0, cagu[2] * 0.6))
        _key_bone(arm_obj, "Cage_Upper", f, rot_deg=cagu)
        _key_bone(arm_obj, "Cable_Mid", f, rot_deg=(cagu[0] * 0.9, 0, -cagu[2] * 0.5))
        _key_bone(arm_obj, "Cable_Top", f, rot_deg=(cagu[0] * 1.2, 0, cagu[2] * 0.8))
        for side in ("L", "R"):
            for ci in (1, 2, 3):
                _key_bone(arm_obj, f"{side}_Claw_{ci}", f, rot_deg=(cl, 0, 0))
    _finalize_action(arm_obj, act, 42)

    # 4. ROAR (48f): chest rears UP & BACK proudly, jaw wide open, arms thrown WIDE outward with claw tremor
    act = _begin_action(arm_obj, "Roar", 48, loop=False)
    roar_keys = [
        (0,  (0, 0, 0),        (0, 0, 0),    (0, 0, 0),    -4,  (0, 0, 0),       (0, 0, 0),      (0, 0, 0),      (0, 0, 0)),
        (10, (0, 0.22, -0.25), (-8, 0, 0),   (-8, 0, 0),   -10, (-12, 0, -10),   (-18, 0, 0),    (-12, 0, 10),   (6, 0, 0)),
        (18, (0, -0.18, 0.20), (10, 0, 0),   (12, 0, 0),   -30, (12, -16, 44),   (-22, 0, 0),    (12, 16, -44),  (12, 3, 0)),
        (24, (0, -0.14, 0.16), (12, 0, 3),   (14, 0, -4),  -34, (14, -20, 48),   (-26, 0, 0),    (14, 20, -48),  (14, -5, 5)),
        (30, (0, -0.16, 0.18), (10, 0, -3),  (12, 0, 4),   -32, (12, -18, 45),   (-24, 0, 0),    (12, 18, -45),  (11, 5, -5)),
        (38, (0, 0.04, -0.06), (4, 0, 0),    (4, 0, 0),    -14, (4, -6, 16),     (-10, 0, 0),    (4, 6, -16),    (-4, 0, 0)),
        (48, (0, 0, 0),        (0, 0, 0),    (0, 0, 0),    -4,  (0, 0, 0),       (0, 0, 0),      (0, 0, 0),      (0, 0, 0)),
    ]
    for f, ploc, srot, crot, jx, lua, lfa, rua, cagu in roar_keys:
        _key_bone(arm_obj, "Pelvis", f, loc=ploc)
        _key_bone(arm_obj, "Spine", f, rot_deg=srot)
        _key_bone(arm_obj, "Chest", f, rot_deg=crot)
        _key_bone(arm_obj, "Jaw", f, rot_deg=(jx, 0, 0))
        _key_bone(arm_obj, "Core_Glow", f, scale=(1.0 + abs(jx) * 0.005, 1.0 + abs(jx) * 0.005, 1.0 + abs(jx) * 0.005))
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=lua)
        _key_bone(arm_obj, "L_Forearm", f, rot_deg=lfa)
        _key_bone(arm_obj, "L_ElbowNerve", f, rot_deg=(lfa[0] * 0.4, 0, 0))
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=rua)
        _key_bone(arm_obj, "R_Forearm", f, rot_deg=lfa)
        _key_bone(arm_obj, "R_ElbowNerve", f, rot_deg=(lfa[0] * 0.4, 0, 0))
        _key_bone(arm_obj, "Cage_Lower", f, rot_deg=(cagu[0] * 0.65, cagu[1] * 0.5, cagu[2] * 0.5))
        _key_bone(arm_obj, "Cage_Upper", f, rot_deg=cagu)
        _key_bone(arm_obj, "Cable_Top", f, rot_deg=(cagu[0] * 1.15, -cagu[1] * 1.2, cagu[2] * 1.1))
        cl = -14.0 if f in (18, 24, 30) else 4.0
        for side in ("L", "R"):
            for ci in (1, 2, 3):
                _key_bone(arm_obj, f"{side}_Claw_{ci}", f, rot_deg=(cl + ci * 2, 0, 0))
    _finalize_action(arm_obj, act, 48)

    # 5. HIT (24f): snappy knockback recoil, delayed cage/cable whiplash, staggered recovery
    act = _begin_action(arm_obj, "Hit", 24, loop=False)
    hit_keys = [
        (0,  (0, 0, 0),       (0, 0, 0),    (0, 0, 0),    (0, 0, 0),    (0, 0, 0)),
        (4,  (0, 0.55, -0.18), (-18, 6, -12), (-20, 8, -14), (24, 0, 0), (14, 0, 12)),
        (10, (0, 0.40, -0.26), (-12, -4, 6), (-14, -4, 8),  (18, 0, 0), (-22, -8, -16)),
        (17, (0, 0.12, -0.06), (4, 0, 2),    (5, 0, 2),     (10, 0, 0), (10, 4, 8)),
        (24, (0, 0, 0),       (0, 0, 0),    (0, 0, 0),    (6, 0, 0),    (0, 0, 0)),
    ]
    for f, ploc, srot, crot, jaw, cagu in hit_keys:
        _key_bone(arm_obj, "Pelvis", f, loc=ploc)
        _key_bone(arm_obj, "Spine", f, rot_deg=srot)
        _key_bone(arm_obj, "Chest", f, rot_deg=crot)
        _key_bone(arm_obj, "Jaw", f, rot_deg=jaw)
        _key_bone(arm_obj, "Cage_Lower", f, rot_deg=(cagu[0] * 0.7, 0, cagu[2] * 0.6))
        _key_bone(arm_obj, "Cage_Upper", f, rot_deg=cagu)
        _key_bone(arm_obj, "Cable_Mid", f, rot_deg=(cagu[0] * 0.9, 0, -cagu[2] * 0.7))
        _key_bone(arm_obj, "Cable_Top", f, rot_deg=(cagu[0] * 1.3, 0, cagu[2] * 1.1))
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=(crot[0] * 0.8, 0, 14 if f == 4 else 0))
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=(crot[0] * 0.8, 0, -14 if f == 4 else 0))
    _finalize_action(arm_obj, act, 24)

    # 6. DEATH (60f): core drops, knees buckle forward, torso slams down, jaw slack, final twitch
    act = _begin_action(arm_obj, "Death", 60, loop=False)
    death_keys = [
        (0,  (0, 0, 0),         (0, 0, 0),   (0, 0, 0),   (0, 0, 0),   6,  1.0),
        (12, (0, 0.35, -0.45),  (-14, 0, 6), (-18, 0, 8), (22, 0, 0),  28, 0.55),
        (28, (0, -0.55, -1.65), (28, 0, -4), (24, 0, -6), (52, 0, 0),  36, 0.85),
        (44, (0, -1.15, -3.10), (68, 0, -6), (38, 0, -4), (72, 0, 0),  40, 0.25),
        (52, (0, -1.20, -3.00), (62, 0, -5), (34, 0, -4), (66, 0, 0),  34, 0.10),
        (60, (0, -1.22, -3.12), (70, 0, -6), (40, 0, -4), (74, 0, 0),  38, 0.05),
    ]
    for f, ploc, prot, srot, th_x, jx, cscale in death_keys:
        _key_bone(arm_obj, "Pelvis", f, loc=ploc, rot_deg=prot)
        _key_bone(arm_obj, "Spine", f, rot_deg=srot)
        _key_bone(arm_obj, "Chest", f, rot_deg=(srot[0] * 0.6, 0, 0))
        _key_bone(arm_obj, "L_Thigh", f, rot_deg=th_x)
        _key_bone(arm_obj, "R_Thigh", f, rot_deg=th_x)
        _key_bone(arm_obj, "L_Shin", f, rot_deg=(-th_x[0] * 0.85, 0, 0))
        _key_bone(arm_obj, "R_Shin", f, rot_deg=(-th_x[0] * 0.85, 0, 0))
        _key_bone(arm_obj, "Jaw", f, rot_deg=(jx, 0, 0))
        _key_bone(arm_obj, "Core_Glow", f, scale=(cscale, cscale, cscale))
        _key_bone(arm_obj, "L_UpperArm", f, rot_deg=(-prot[0] * 0.4, 0, 26 if f >= 28 else 8))
        _key_bone(arm_obj, "R_UpperArm", f, rot_deg=(-prot[0] * 0.4, 0, -26 if f >= 28 else -8))
        _key_bone(arm_obj, "Cage_Upper", f, rot_deg=(18 if f == 44 else (8 if f == 52 else 14), 0, 0))
    _finalize_action(arm_obj, act, 60)

    # Reset back to clean Rest Pose for initial export inspection
    arm_obj.animation_data.action = None
    _reset_pose(arm_obj)
    log(f"Authored {len(ACTIONS_META)} pro-animator actions: {[a['name'] for a in ACTIONS_META]}")


# ---------------------------------------------------------------------------
# Studio verification renders (rest views + key animation poses!)
# ---------------------------------------------------------------------------
def setup_studio_lighting(center):
    sc = bpy.context.scene
    world = bpy.data.worlds.new("StudioWorld")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.48, 0.50, 0.52, 1.0)
        bg.inputs["Strength"].default_value = 1.05

    bpy.ops.mesh.primitive_plane_add(size=260.0, location=(0, 0, -0.002))
    floor = bpy.context.active_object
    floor.name = "__STUDIO_FLOOR__"
    fm = bpy.data.materials.new("__FloorMat__")
    fm.use_nodes = True
    fbsdf = fm.node_tree.nodes.get("Principled BSDF")
    fbsdf.inputs["Base Color"].default_value = (0.46, 0.48, 0.50, 1.0)
    fbsdf.inputs["Roughness"].default_value = 0.88
    floor.data.materials.append(fm)

    def add_area(name, loc, target, energy, size, color=(1, 1, 1)):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        sc.collection.objects.link(lo)
        lo.location = Vector(loc)
        lo.rotation_euler = (Vector(target) - lo.location).to_track_quat("-Z", "Y").to_euler()
        return lo

    l1 = add_area("__KEY__", (-14, -18, 22), center, energy=2600, size=10, color=(1.0, 0.96, 0.90))
    l2 = add_area("__FILL__", (16, -12, 14), center, energy=1150, size=12, color=(0.86, 0.93, 1.0))
    l3 = add_area("__RIM__", (4, 18, 20), center, energy=1850, size=10, color=(0.92, 0.98, 1.0))
    return [floor, l1, l2, l3]


def render_views(obj, arm_obj):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 36
    sc.cycles.use_denoising = False
    sc.render.resolution_x = 960
    sc.render.resolution_y = 960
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
        ("v2_front",       None,     1,  Vector((0.0,  -1.0,  0.04)).normalized(), 32.0),
        ("v2_side",        None,     1,  Vector((-1.0,  0.0,  0.04)).normalized(), 32.0),
        ("v2_3quarter",    None,     1,  Vector((-0.62, -0.78, 0.22)).normalized(), 33.5),
        ("v2_pose_roar",   "Roar",   24, Vector((-0.55, -0.82, 0.16)).normalized(), 34.0),
        ("v2_pose_attack", "Attack", 22, Vector((-0.68, -0.72, 0.18)).normalized(), 34.5),
        ("v2_pose_walk",   "Walk",   9,  Vector((-0.86, -0.48, 0.12)).normalized(), 33.0),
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

    # Restore clean rest pose before export
    arm_obj.animation_data.action = None
    _reset_pose(arm_obj)
    sc.frame_set(1)

    for o in studio_objs + [cam]:
        bpy.data.objects.remove(o, do_unlink=True)
    return rendered


# ---------------------------------------------------------------------------
# Export FBX (with baked actions), .blend, and manifest.json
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
    log(f"Exported animated FBX: {fbx_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    log(f"Saved BLEND: {BLEND_PATH}")

    bb = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    xs = [p.x for p in bb]
    ys = [p.y for p in bb]
    zs = [p.z for p in bb]

    manifest = {
        "name": NAME,
        "version": "v2",
        "source_ref": "art/blender/refs/post_mutation/08_Cartzilla_Mutated.jpg",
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
    mpath = os.path.join(OUT_DIR, "manifest.json")
    with open(mpath, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    log(f"SUMMARY v2: tris={manifest['tris']} verts={manifest['vertices']} unweighted={unweighted} bones={len(BONES)} actions={len(ACTIONS_META)} size={manifest['bounding_box_blender_studs']['size']} minZ={manifest['ground_z']}")


def main():
    reset_scene()
    M = make_materials()
    log("Materials initialized")

    build_pelvis_and_spine(M)
    build_torso_furnace_and_head(M)
    build_shopping_cart_cage(M)
    build_arm("L", +1.0, M)
    build_arm("R", -1.0, M)
    build_leg("L", +1.0, M)
    build_leg("R", -1.0, M)
    log(f"Built {len(PARTS)} sub-parts")

    arm = build_armature()
    obj, unweighted = assign_weights_and_join(arm)
    tris = triangle_count(obj)
    log(f"Joined & smooth-skinned: tris={tris}, unweighted={unweighted}, bones={len(BONES)}")

    bake_pbr_maps(obj, tex_size=1024)
    build_animations(arm)
    renders = render_views(obj, arm)
    export_all(obj, arm, unweighted, renders)


if __name__ == "__main__":
    main()
