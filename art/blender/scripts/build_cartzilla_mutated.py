"""
build_cartzilla_mutated.py
Builds, rigs, textures, bakes, renders, and exports Cartzilla_Mutated for Drowned World.
Reference: art/blender/refs/post_mutation/08_Cartzilla_Mutated.jpg

Usage:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python art/blender/scripts/build_cartzilla_mutated.py
"""
import os
import sys
import json
import math
import time
import random

import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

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
        use_tex=False, emit_rgba=(0.02, 0.85, 0.76, 1.0), emit_strength=2.6
    )
    mats["FurnaceOrange"] = new_mat(
        "Mat_FurnaceOrange", (0.98, 0.30, 0.02, 1.0), metallic=0.05, roughness=0.20,
        use_tex=False, emit_rgba=(1.0, 0.28, 0.02, 1.0), emit_strength=3.8
    )
    mats["FurnaceCore"] = new_mat(
        "Mat_FurnaceCore", (0.03, 0.90, 0.80, 1.0), metallic=0.05, roughness=0.12,
        use_tex=False, emit_rgba=(0.03, 0.95, 0.84, 1.0), emit_strength=3.4
    )
    return mats


# ---------------------------------------------------------------------------
# Geometry builder helpers (every part tagged with bone name & material key)
# ---------------------------------------------------------------------------
PARTS = []  # list of (obj, bone_name)


def register(obj, mat, bone):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)
    PARTS.append((obj, bone))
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


def add_curve_tube(name, pts, radius, mat, bone, res_u=6, bevel_res=2):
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
    return register(bpy.context.active_object, mat, bone)


def add_barbed_wire(name, pts, mat, bone, wire_r=0.032, barb_interval=0.55):
    add_curve_tube(name, pts, wire_r, mat, bone, res_u=4, bevel_res=1)
    # Place crisp small 4-spike barbs along polyline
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
                add_spike(f"{name}_b", pos, bd, 0.26, 0.025, mat, bone, verts=4)
            d += barb_interval
        dist_acc = (dist_acc + seg_len) % barb_interval


# ---------------------------------------------------------------------------
# Bone hierarchy (matches requested Roblox-compatible Armature exactly)
# ---------------------------------------------------------------------------
BONES = [
    ("Root",       None,         (0.0,   0.0,  0.0),  (0.0,   0.0,  1.2)),
    ("Pelvis",     "Root",       (0.0,   0.0,  4.45), (0.0,   0.0,  5.50)),
    ("Spine",      "Pelvis",     (0.0,   0.0,  5.50), (0.0,  -0.1,  6.70)),
    ("Chest",      "Spine",      (0.0,  -0.1,  6.70), (0.0,   0.5,  10.8)),
    ("Jaw",        "Chest",      (0.0,  -1.85, 6.20), (0.0,  -3.35, 5.85)),

    # Arms (L = +X, R = -X)
    ("L_Shoulder", "Chest",      (1.95, -0.35, 7.65), (2.75, -0.45, 7.45)),
    ("L_UpperArm", "L_Shoulder", (2.75, -0.45, 7.45), (3.25, -0.60, 5.55)),
    ("L_Forearm",  "L_UpperArm", (3.25, -0.60, 5.55), (3.55, -1.45, 3.55)),
    ("L_Hand",     "L_Forearm",  (3.55, -1.45, 3.55), (3.65, -1.90, 2.05)),

    ("R_Shoulder", "Chest",      (-1.95, -0.35, 7.65), (-2.75, -0.45, 7.45)),
    ("R_UpperArm", "R_Shoulder", (-2.75, -0.45, 7.45), (-3.25, -0.60, 5.55)),
    ("R_Forearm",  "R_UpperArm", (-3.25, -0.60, 5.55), (-3.55, -1.45, 3.55)),
    ("R_Hand",     "R_Forearm",  (-3.55, -1.45, 3.55), (-3.65, -1.90, 2.05)),

    # Legs (reverse-joint mechanical + rear caster wheels + front clawed feet)
    ("L_Thigh",    "Pelvis",     (1.45,  0.05, 4.65), (1.78,  1.05, 3.55)),
    ("L_Shin",     "L_Thigh",    (1.78,  1.05, 3.55), (1.82, -0.30, 2.40)),
    ("L_Foot",     "L_Shin",     (1.82, -0.30, 2.40), (1.86,  1.00, 0.90)),
    ("Wheel_L",    "L_Foot",     (1.86,  1.38, 0.78), (2.35,  1.38, 0.78)),

    ("R_Thigh",    "Pelvis",     (-1.45,  0.05, 4.65), (-1.78,  1.05, 3.55)),
    ("R_Shin",     "R_Thigh",    (-1.78,  1.05, 3.55), (-1.82, -0.30, 2.40)),
    ("R_Foot",     "R_Shin",     (-1.82, -0.30, 2.40), (-1.86,  1.00, 0.90)),
    ("Wheel_R",    "R_Foot",     (-1.86,  1.38, 0.78), (-2.35,  1.38, 0.78)),
]


# ---------------------------------------------------------------------------
# Model construction matching 08_Cartzilla_Mutated.jpg closely
# ---------------------------------------------------------------------------
def build_pelvis_and_spine(M):
    # Compact armored pelvis housing
    add_box("PelvisCore", (0, 0.0, 4.85), (2.25, 1.85, 1.10), M["Steel"], "Pelvis", bevel=0.14, segs=2)
    add_box("PelvisFrontPlate", (0, -0.95, 4.78), (1.55, 0.45, 0.85), M["DarkSteel"], "Pelvis", bevel=0.06)
    add_box("PelvisRearPlate", (0, 0.95, 4.82), (1.65, 0.42, 0.92), M["Steel"], "Pelvis", bevel=0.08)

    # Central spinal column piston stack
    add_cyl("SpineColumn", (0, 0.15, 5.85), 0.56, 1.45, M["DarkSteel"], "Spine", verts=12)
    for rz in (5.45, 5.85, 6.25):
        add_cyl(f"SpineRing_{rz}", (0, 0.15, rz), 0.72, 0.18, M["Steel"], "Spine", verts=12)
    # Flanking waist piston struts
    for sx in (-1, 1):
        add_rod(f"WaistPiston_{sx}", (sx * 0.82, -0.35, 5.05), (sx * 0.98, -0.25, 6.25), 0.16, M["DarkSteel"], "Spine", verts=8)
        # Glowing teal coolant tubes looping from waist into hips & lower torso
        pts_waist = [
            (sx * 0.88, 0.35, 6.15),
            (sx * 1.45, 0.55, 5.65),
            (sx * 1.62, 0.25, 4.85),
            (sx * 1.35, -0.25, 4.45),
        ]
        add_curve_tube(f"WaistTube_{sx}", pts_waist, 0.105, M["TealGlow"], "Pelvis")


def build_torso_furnace_and_head(M):
    # Main armored iron torso shell (back & sides enclosing the glowing furnace core)
    add_box("TorsoBack", (0, 0.45, 7.35), (3.55, 2.25, 2.75), M["Steel"], "Chest", bevel=0.35, segs=2)
    add_sphere("TorsoDome", (0, 0.15, 8.25), (1.72, 1.45, 1.05), M["Steel"], "Chest", segs=14, rings=8)

    # Crown armor ridge with 3 glowing cyan vent slits
    for vx in (-0.38, 0.0, 0.38):
        add_box(f"CrownVent_{vx}", (vx, -0.45, 9.10), (0.16, 0.55, 0.16), M["TealGlow"], "Chest", rot=(0.25, 0, 0), bevel=0.02)
    # Back carapace spikes
    for sx in (-1, 1):
        add_spike(f"CrownSpike1_{sx}", (sx * 0.95, -0.15, 8.95), (sx * 0.32, -0.18, 0.92), 0.72, 0.14, M["RustSpike"], "Chest")
        add_spike(f"CrownSpike2_{sx}", (sx * 1.25, 0.65, 8.75), (sx * 0.45, 0.25, 0.85), 0.68, 0.13, M["RustSpike"], "Chest")
        add_spike(f"BrowSpike_{sx}", (sx * 1.38, -1.65, 8.92), (sx * 0.22, -0.18, 0.95), 0.62, 0.12, M["RustSpike"], "Chest")

    # Dark recessed interior chest cavity
    add_box("FurnaceRecess", (0, -0.82, 6.78), (2.45, 1.35, 1.85), M["DarkSteel"], "Chest", bevel=0.08)

    # GLOWING CYAN/TEAL + FIERY ORANGE FURNACE CORE inside chest cage (set deeper so teeth silhouette sharply!)
    add_sphere("FurnaceHeartTeal", (0, -0.95, 6.65), (0.76, 0.58, 0.68), M["FurnaceCore"], "Chest", segs=12, rings=8)
    for sx in (-1, 1):
        add_sphere(f"FurnaceSideGlow_{sx}", (sx * 1.12, -0.78, 6.85), (0.50, 0.65, 0.52), M["FurnaceOrange"], "Chest", segs=10, rings=6)
        add_sphere(f"FurnaceRearGlow_{sx}", (sx * 1.02, 0.30, 7.12), (0.44, 0.48, 0.48), M["TealGlow"], "Chest", segs=10, rings=6)
        # Orange glowing furnace flame tongues peeking through the OPEN side jaw gap!
        add_box(f"JawSideOrange_{sx}", (sx * 1.32, -1.65, 6.45), (0.28, 0.85, 0.58), M["FurnaceOrange"], "Chest", bevel=0.04)
    # Subtle inner core grate bars gleaming cyan behind the fangs
    for ix in (-0.42, 0.0, 0.42):
        add_rod(f"CoreGlowRod_{ix}", (ix, -1.42, 6.08), (ix * 0.75, -1.30, 6.95), 0.10, M["FurnaceCore"], "Chest", verts=6)

    # ------------------------------------------------------------------
    # RED SLOTTED FRONT VISOR / UPPER JAW MASK (open-sided, rounded, menacing!)
    # ------------------------------------------------------------------
    add_box("RedBrowTop", (0, -2.52, 8.68), (3.05, 0.68, 0.36), M["RedPaint"], "Chest", bevel=0.10, segs=2)
    add_box("RedBrowMid", (0, -2.72, 7.36), (3.12, 0.54, 0.28), M["RedPaint"], "Chest", bevel=0.08, segs=2)
    # Open-framed cheek armor wings (slim rails at rear + top/bottom ONLY, leaving side mouth WIDE OPEN!)
    for sx in (-1, 1):
        add_box(f"RedCheekUpper_{sx}", (sx * 1.54, -1.96, 8.02), (0.32, 1.38, 1.46), M["RedPaint"], "Chest", rot=(0, 0, sx * -0.18), bevel=0.08, segs=2)
        # Slim rear strut framing the open fiery side maw
        add_rod(f"RedCheekRearStrut_{sx}", (sx * 1.52, -1.38, 7.42), (sx * 1.46, -1.52, 6.18), 0.14, M["RedPaint"], "Chest", verts=8)
        # Side visor grill bar
        add_rod(f"RedCheekRail_{sx}", (sx * 1.62, -1.28, 7.98), (sx * 1.58, -2.62, 7.98), 0.10, M["RedPaint"], "Chest")
    # Vertical red grille slats across the front face brow (leaving gaps for glowing eyes!)
    for idx, gx in enumerate((-1.16, -0.77, -0.38, 0.0, 0.38, 0.77, 1.16)):
        bulge_y = -2.84 - (1.0 - abs(gx) / 1.45) * 0.24
        add_box(f"RedVisorSlat_{idx}", (gx, bulge_y, 8.02), (0.17, 0.24, 1.28), M["RedPaint"], "Chest", bevel=0.03)
    # Glowing cyan-teal eye slits peering fiercely through the vertical red slats
    for sx in (-1, 1):
        add_box(f"EyeGlow_{sx}", (sx * 0.60, -2.42, 8.02), (0.56, 0.24, 0.38), M["TealGlow"], "Chest", rot=(0, sx * -0.18, 0), bevel=0.04)

    # Upper row of jagged rusted metallic teeth (attached to Chest)
    upper_teeth = [
        (-1.26, -2.45, 0.72, 0.18),
        (-0.86, -2.76, 0.88, 0.20),
        (-0.44, -2.92, 0.68, 0.17),
        (-0.04, -2.98, 0.82, 0.19),
        ( 0.38, -2.92, 0.74, 0.18),
        ( 0.80, -2.76, 0.90, 0.20),
        ( 1.24, -2.48, 0.70, 0.18),
    ]
    for i, (tx, ty, tlen, tr) in enumerate(upper_teeth):
        add_spike(f"UpperTooth_{i}", (tx, ty, 7.26), (tx * 0.06, -0.12, -1.0), tlen, tr, M["Tooth"], "Chest", verts=5)
    # Extra side fangs visible clearly through the OPEN cheek gap!
    for sx in (-1, 1):
        add_spike(f"UpperSideFangA_{sx}", (sx * 1.38, -2.02, 7.26), (sx * 0.18, -0.18, -1.0), 0.72, 0.17, M["Tooth"], "Chest", verts=5)
        add_spike(f"LowerSideFangA_{sx}", (sx * 1.26, -1.98, 5.95), (sx * 0.15, -0.18,  1.0), 0.64, 0.16, M["Tooth"], "Jaw", verts=5)

    # ------------------------------------------------------------------
    # ARTICULATED LOWER JAW (bound to `Jaw` bone for chomp animations!)
    # ------------------------------------------------------------------
    add_box("RedJawChin", (0, -2.75, 5.75), (2.70, 0.52, 0.36), M["RedPaint"], "Jaw", bevel=0.08, segs=2)
    for sx in (-1, 1):
        add_box(f"RedJawArm_{sx}", (sx * 1.38, -2.05, 5.82), (0.30, 1.55, 0.30), M["RedPaint"], "Jaw", rot=(0.08, 0, sx * -0.16), bevel=0.06)
        add_box(f"JawBolt_{sx}", (sx * 1.56, -1.45, 6.08), (0.24, 0.24, 0.24), M["DarkSteel"], "Jaw", bevel=0.04)
    lower_teeth = [
        (-1.12, -2.52, 0.66, 0.17),
        (-0.72, -2.72, 0.82, 0.19),
        (-0.30, -2.84, 0.64, 0.16),
        ( 0.12, -2.86, 0.78, 0.19),
        ( 0.56, -2.76, 0.70, 0.18),
        ( 1.00, -2.58, 0.84, 0.19),
    ]
    for i, (tx, ty, tlen, tr) in enumerate(lower_teeth):
        add_spike(f"LowerTooth_{i}", (tx, ty, 5.94), (tx * 0.04, -0.12, 1.0), tlen, tr, M["Tooth"], "Jaw", verts=5)


def build_shopping_cart_cage(M):
    """
    Tall tilted-back spiked wire shopping-cart backpack matching 08_Cartzilla_Mutated.jpg:
    - Lower rear basket hugging the torso back, with classic red push handle bar at Y~+4.15, Z~10.45
    - Tall slightly backward-tilted wire cage soaring up to Z=14.85 with red top bumper bar
    - Spikes along vertical side rails & top rail
    - Coiled barbed wire across upper basket
    - Glowing cyan-teal cables snaking down inside the cage into the furnace core
    """
    wire_r = 0.058
    frame_r = 0.115

    # Helper to interpolate cage front/back corners at height fraction t in [0, 1]
    def cage_rect(t):
        # Bottom of tall cage starts right above torso back/mid-back (Z=8.0) up to top (Z=14.75)
        z = 8.0 + t * 6.75
        half_w = 2.08 - t * 0.36  # slight taper toward top
        y_front = -0.35 + t * 1.38  # tilts backward ~11.5 deg
        y_back = 2.45 + t * 0.88
        return half_w, y_front, y_back, z

    # 1. Heavy perimeter vertical corner tubes (tall cage)
    hw0, yf0, yb0, z0 = cage_rect(0.0)
    hw1, yf1, yb1, z1 = cage_rect(1.0)
    for sx in (-1, 1):
        add_rod(f"CageCornerF_{sx}", (sx * hw0, yf0, z0), (sx * hw1, yf1, z1), frame_r, M["Steel"], "Chest", verts=10)
        add_rod(f"CageCornerB_{sx}", (sx * hw0, yb0, z0), (sx * hw1, yb1, z1), frame_r, M["Steel"], "Chest", verts=10)
        # Side diagonal lower chassis rails going back & up to the classic REAR RED PUSH HANDLE
        add_rod(f"RearHandleStrutTop_{sx}", (sx * hw0, yf0 + 0.1, 8.65), (sx * 2.15, 3.85, 10.45), frame_r * 0.92, M["Steel"], "Chest", verts=8)
        add_rod(f"RearHandleStrutLow_{sx}", (sx * 1.92, 0.75, 6.20), (sx * 2.15, 3.85, 10.45), frame_r * 0.95, M["Steel"], "Chest", verts=8)
        # Bottom cradle bars connecting torso waist up to rear cart frame
        add_rod(f"CageCradle_{sx}", (sx * 1.55, 0.25, 6.05), (sx * 1.95, 2.55, 6.45), frame_r, M["DarkSteel"], "Chest", verts=8)

    # Classic Red Shopping-Cart Push Handle Bar on the rear (Z = 10.45, Y = +3.95)
    add_rod("RearRedPushBar", (-2.18, 3.92, 10.48), (2.18, 3.92, 10.48), 0.21, M["RedPaint"], "Chest", verts=12)
    for sx in (-1, 1):
        add_cyl(f"RearRedCap_{sx}", (sx * 2.22, 3.92, 10.48), 0.24, 0.26, M["RedPaint"], "Chest", rot=(0, math.pi / 2, 0), verts=12)

    # Top Red Bumper/Handle Bar at the crown of the tall cage (Z = 14.78)
    add_rod("TopRedHandleF", (-hw1 + 0.05, yf1, z1), (hw1 - 0.05, yf1, z1), 0.17, M["RedPaint"], "Chest", verts=12)
    for sx in (-1, 1):
        add_rod(f"TopRedCorner_{sx}", (sx * hw1, yf1, z1), (sx * hw1, yf1 + 0.12, z1 - 0.95), 0.15, M["RedPaint"], "Chest", verts=10)
    add_rod("TopBackFrame", (-hw1, yb1, z1), (hw1, yb1, z1), frame_r, M["Steel"], "Chest", verts=10)
    for sx in (-1, 1):
        add_rod(f"TopSideFrame_{sx}", (sx * hw1, yf1, z1), (sx * hw1, yb1, z1), frame_r, M["Steel"], "Chest", verts=10)

    # 2. Dense Horizontal wire lattice rings around tall upper cage
    n_rings = 10
    for i in range(n_rings):
        t = i / (n_rings - 1)
        hw, yf, yb, z = cage_rect(t)
        # Front, back, left, right horizontal wires
        add_rod(f"WireH_F_{i}", (-hw, yf, z), (hw, yf, z), wire_r, M["WireSteel"], "Chest", verts=6)
        add_rod(f"WireH_B_{i}", (-hw, yb, z), (hw, yb, z), wire_r, M["WireSteel"], "Chest", verts=6)
        add_rod(f"WireH_L_{i}", (hw, yf, z), (hw, yb, z), wire_r, M["WireSteel"], "Chest", verts=6)
        add_rod(f"WireH_R_{i}", (-hw, yf, z), (-hw, yb, z), wire_r, M["WireSteel"], "Chest", verts=6)

    # 3. Vertical wire ribs across front, back, left, right faces of the tall cage
    for k in range(-4, 5):
        frac = k / 4.0
        add_rod(f"WireV_F_{k}", (frac * hw0, yf0, z0), (frac * hw1, yf1, z1), wire_r, M["WireSteel"], "Chest", verts=6)
        add_rod(f"WireV_B_{k}", (frac * hw0, yb0, z0), (frac * hw1, yb1, z1), wire_r, M["WireSteel"], "Chest", verts=6)
    for k in range(1, 5):
        frac = k / 5.0
        y0_s = yf0 + frac * (yb0 - yf0)
        y1_s = yf1 + frac * (yb1 - yf1)
        for sx in (-1, 1):
            add_rod(f"WireV_S_{sx}_{k}", (sx * hw0, y0_s, z0), (sx * hw1, y1_s, z1), wire_r, M["WireSteel"], "Chest", verts=6)

    # 4. Lower rear shopping-cart basket cradling the back of the torso (Z = 6.2..8.9, Y = 0.8..3.45)
    for lz in (6.45, 7.15, 7.85, 8.55, 9.25, 9.95):
        frac = (lz - 6.45) / 3.50
        hw_l = 1.92 + frac * 0.25
        y_back_l = 2.65 + frac * 1.15
        add_rod(f"LowBasketB_{lz}", (-hw_l, y_back_l, lz), (hw_l, y_back_l, lz), wire_r, M["WireSteel"], "Chest", verts=6)
        for sx in (-1, 1):
            add_rod(f"LowBasketS_{sx}_{lz}", (sx * hw_l, 0.85, lz), (sx * hw_l, y_back_l, lz), wire_r, M["WireSteel"], "Chest", verts=6)
    for k in range(-4, 5):
        frac = k / 4.0
        add_rod(f"LowBasketV_{k}", (frac * 1.92, 2.65, 6.45), (frac * 2.15, 3.80, 10.10), wire_r, M["WireSteel"], "Chest", verts=6)
    # Bottom floor grate of rear basket
    for k in range(-3, 4):
        fx = k * 0.56
        add_rod(f"LowBasketFloor_{k}", (fx, 0.75, 6.40), (fx, 2.65, 6.45), wire_r, M["WireSteel"], "Chest", verts=6)

    # 5. Menacing Rusted Iron Spikes along sides and top of the tall cage
    spike_levels = [0.22, 0.42, 0.62, 0.80, 0.96]
    for si, t in enumerate(spike_levels):
        hw, yf, yb, z = cage_rect(t)
        ym = (yf + yb) * 0.5
        slen = 0.82 + (0.28 if si in (1, 3, 4) else 0.0)
        for sx in (-1, 1):
            add_spike(f"CageSideSpikeF_{sx}_{si}", (sx * hw, yf + 0.35, z), (sx * 0.92, -0.18, 0.32), slen, 0.125, M["RustSpike"], "Chest")
            add_spike(f"CageSideSpikeB_{sx}_{si}", (sx * hw, yb - 0.35, z), (sx * 0.88, 0.32, 0.36), slen * 0.88, 0.115, M["RustSpike"], "Chest")
    # Top crown spikes pointing upward/outward
    top_spikes = [
        (-1.45, yf1 + 0.18, (-0.38, -0.15, 0.92), 1.25),
        (-0.85, yf1 + 0.45, (-0.18,  0.10, 0.98), 1.05),
        ( 0.05, yf1 + 0.25, ( 0.04, -0.12, 0.99), 0.92),
        ( 0.88, yf1 + 0.42, ( 0.22,  0.10, 0.97), 1.08),
        ( 1.48, yf1 + 0.18, ( 0.40, -0.15, 0.90), 1.28),
    ]
    for i, (tx, ty, td, tl) in enumerate(top_spikes):
        add_spike(f"CageTopSpike_{i}", (tx, ty, z1), td, tl, 0.135, M["RustSpike"], "Chest")

    # 6. Barbed Wire wrapped snugly against the upper cage rails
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
    add_barbed_wire("BarbedWire_Front", bw1, M["DarkSteel"], "Chest", wire_r=0.036, barb_interval=0.58)
    add_barbed_wire("BarbedWire_Back", bw2, M["DarkSteel"], "Chest", wire_r=0.036, barb_interval=0.58)

    # 7. Glowing Cyan-Teal Power Cables snaking organically inside the wire cage down into the torso
    for sx in (-1, 1):
        cable = [
            (sx * 1.38, 1.35, 14.15),
            (sx * 1.65, 1.65, 13.05),
            (sx * 1.28, 2.08, 11.85),
            (sx * 1.58, 1.42, 10.65),
            (sx * 1.35, 1.85,  9.35),
            (sx * 1.42, 0.55,  8.15),
            (sx * 1.15, -0.35, 7.15),
        ]
        add_curve_tube(f"CageTealCable_{sx}", cable, 0.085, M["TealGlow"], "Chest")
    # Winding cross cable curving inside upper cage
    add_curve_tube(
        "CageCrossCable",
        [(-1.22, 1.65, 13.45), (-0.42, 2.15, 12.95), (0.35, 1.35, 12.15), (1.15, 1.95, 11.25), (1.32, 1.45, 10.25)],
        0.075, M["TealGlow"], "Chest"
    )


def build_arm(side, sx, M):
    b_sh = f"{side}_Shoulder"
    b_ua = f"{side}_UpperArm"
    b_fa = f"{side}_Forearm"
    b_ha = f"{side}_Hand"

    # Bolted shoulder drum + curved armored pauldron with 3 spikes
    add_cyl(f"{side}_ShoulderDrum", (sx * 2.15, -0.35, 7.55), 0.78, 0.92, M["DarkSteel"], b_sh, rot=(0, math.pi / 2, 0), verts=14)
    add_sphere(f"{side}_Pauldron", (sx * 2.48, -0.35, 7.82), (0.86, 0.98, 0.76), M["Steel"], b_sh, segs=12, rings=8)
    add_spike(f"{side}_ShSpike1", (sx * 3.05, -0.45, 8.15), (sx * 0.85, -0.15, 0.50), 0.72, 0.145, M["RustSpike"], b_sh)
    add_spike(f"{side}_ShSpike2", (sx * 2.75, -0.05, 8.42), (sx * 0.55, 0.18, 0.82), 0.56, 0.125, M["RustSpike"], b_sh)
    add_spike(f"{side}_ShSpike3", (sx * 2.85, -0.82, 7.85), (sx * 0.78, -0.52, 0.25), 0.48, 0.11, M["RustSpike"], b_sh)

    # Upper arm twin piston struts + teal hydraulic hose
    add_rod(f"{side}_UpperStrutA", (sx * 2.55, -0.40, 7.35), (sx * 3.22, -0.45, 5.45), 0.34, M["Steel"], b_ua, verts=10)
    add_rod(f"{side}_UpperStrutB", (sx * 2.45, -0.05, 7.25), (sx * 3.06, -0.15, 5.58), 0.18, M["DarkSteel"], b_ua, verts=8)
    add_curve_tube(
        f"{side}_ArmTealTube",
        [(sx * 2.15, 0.10, 6.75), (sx * 2.82, -0.12, 6.15), (sx * 3.22, -0.55, 5.15)],
        0.095, M["TealGlow"], b_ua
    )

    # Bolted elbow joint drum
    p_elbow = (sx * 3.22, -0.45, 5.45)
    p_wrist = (sx * 3.60, -1.62, 3.05)
    add_cyl(f"{side}_ElbowHub", p_elbow, 0.50, 0.90, M["DarkSteel"], b_fa, rot=(0, math.pi / 2, 0), verts=12)

    # Chunky armored forearm gauntlet ORIENTED EXACTLY along elbow -> wrist vector!
    add_oriented_box(f"{side}_ForearmArmor", p_elbow, p_wrist, 0.86, 0.98, M["Steel"], b_fa, bevel=0.10, segs=2)
    add_oriented_box(f"{side}_ForearmInner", (sx * 3.05, -0.45, 5.38), (sx * 3.42, -1.55, 3.12), 0.48, 0.58, M["DarkSteel"], b_fa, bevel=0.05)
    # 3 forearm outer ridge spikes aligned along the oriented forearm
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

    # 3 articulated curved clawed fingers curling menacingly inward
    finger_offsets = [(-0.28, 0.18), (0.0, 0.30), (0.28, 0.18)]
    for fi, (fy, fext) in enumerate(finger_offsets):
        px = sx * 3.74
        py = -1.98 + fy
        p0 = (px, py, 2.18)
        p1 = (px - sx * 0.04, py - 0.28, 1.62)
        p2 = (px - sx * 0.42, py - 0.42, 1.18 - fext * 0.12)
        add_rod(f"{side}_FingA_{fi}", p0, p1, 0.145, M["Steel"], b_ha, verts=8)
        add_rod(f"{side}_FingB_{fi}", p1, p2, 0.115, M["DarkSteel"], b_ha, verts=8, r2=0.025)
    # Opposable inner thumb claw
    t0 = (sx * 3.32, -2.08, 2.38)
    t1 = (sx * 2.98, -2.28, 1.88)
    t2 = (sx * 2.88, -2.12, 1.48)
    add_rod(f"{side}_ThumbA", t0, t1, 0.14, M["Steel"], b_ha, verts=8)
    add_rod(f"{side}_ThumbB", t1, t2, 0.11, M["DarkSteel"], b_ha, verts=8, r2=0.025)


def build_leg(side, sx, M):
    b_th = f"{side}_Thigh"
    b_sh = f"{side}_Shin"
    b_ft = f"{side}_Foot"
    b_wh = f"Wheel_{side}"

    # Hip hub drum
    add_cyl(f"{side}_HipHub", (sx * 1.48, 0.05, 4.65), 0.56, 0.85, M["DarkSteel"], b_th, rot=(0, math.pi / 2, 0), verts=12)
    # Thigh angling BACK & DOWN to upper knee drum
    p_hip = (sx * 1.62, 0.05, 4.55)
    p_knee = (sx * 1.78, 1.05, 3.55)
    add_rod(f"{side}_ThighBeam", p_hip, p_knee, 0.34, M["Steel"], b_th, verts=10)
    add_box(f"{side}_ThighArmor", (sx * 1.74, 0.52, 4.10), (0.68, 1.45, 0.56), M["Steel"], b_th, rot=(-0.78, 0, 0), bevel=0.07)

    # Bolted rear knee joint drum
    add_cyl(f"{side}_KneeHub", p_knee, 0.54, 0.86, M["DarkSteel"], b_sh, rot=(0, math.pi / 2, 0), verts=12)
    add_cyl(f"{side}_KneeBolt", (sx * 2.15, 1.05, 3.55), 0.24, 0.24, M["Steel"], b_sh, rot=(0, math.pi / 2, 0), verts=10)

    # Shin angling FORWARD & DOWN to spiked front shin joint
    p_front_knee = (sx * 1.82, -0.32, 2.38)
    add_rod(f"{side}_ShinBeam", p_knee, p_front_knee, 0.32, M["Steel"], b_sh, verts=10)
    add_box(f"{side}_ShinArmor", (sx * 1.82, 0.36, 2.96), (0.66, 1.72, 0.52), M["Steel"], b_sh, rot=(0.72, 0, 0), bevel=0.07)
    # Glowing teal hydraulic tube running along back of shin
    add_curve_tube(
        f"{side}_LegTealTube",
        [(sx * 1.52, 0.55, 4.15), (sx * 1.65, 1.28, 3.42), (sx * 1.68, 0.62, 2.65)],
        0.085, M["TealGlow"], b_sh
    )

    # Front spiked shin joint
    add_cyl(f"{side}_FrontShinHub", p_front_knee, 0.44, 0.78, M["DarkSteel"], b_ft, rot=(0, math.pi / 2, 0), verts=12)
    for sp_a, sz in ((0.0, 2.55), (-0.35, 2.28), (0.35, 2.28)):
        add_spike(f"{side}_ShinSpike_{sz}_{sp_a}", (sx * 1.82 + sp_a * 0.25, -0.62, sz), (sx * 0.15 + sp_a * 0.4, -0.92, 0.22), 0.48, 0.11, M["RustSpike"], b_ft)

    # Lower ankle strut angling BACK & DOWN to foot/caster fork
    p_ankle = (sx * 1.86, 0.95, 0.92)
    add_rod(f"{side}_AnkleStrut", p_front_knee, p_ankle, 0.28, M["Steel"], b_ft, verts=10)

    # Foot base plate + heavy caster fork housing
    add_box(f"{side}_FootBlock", (sx * 1.86, 0.38, 0.48), (0.86, 1.52, 0.58), M["Steel"], b_ft, bevel=0.08)
    add_box(f"{side}_CasterFork", (sx * 1.86, 1.22, 0.92), (0.82, 0.72, 0.68), M["DarkSteel"], b_ft, bevel=0.06)

    # 3 Splayed Forward Claws grounded cleanly at Z = 0.0
    claws = [
        (0.0,         -1.52, 0.22, 0.22),  # center longest
        (sx * -0.52,  -1.15, 0.18, 0.19),  # inner claw
        (sx *  0.54,  -1.15, 0.18, 0.19),  # outer claw
    ]
    for ci, (cx_off, cy_tip, cr1, ch) in enumerate(claws):
        c_base = (sx * 1.86 + cx_off * 0.45, -0.25, 0.34)
        c_mid = (sx * 1.86 + cx_off * 0.85, (cy_tip - 0.25) * 0.52, 0.24)
        c_tip = (sx * 1.86 + cx_off, cy_tip, 0.06)
        add_rod(f"{side}_ClawA_{ci}", c_base, c_mid, cr1, M["Steel"], b_ft, verts=7)
        add_rod(f"{side}_ClawB_{ci}", c_mid, c_tip, cr1 * 0.80, M["DarkSteel"], b_ft, verts=6, r2=0.03)

    # Rear Caster Wheel (radius 0.78 centered at Z = 0.78 -> bottom tangent EXACTLY at Z = 0.0!)
    wh_loc = (sx * 1.86, 1.42, 0.78)
    add_cyl(f"{side}_CasterTire", wh_loc, 0.78, 0.48, M["Rubber"], b_wh, rot=(0, math.pi / 2, 0), verts=22)
    add_cyl(f"{side}_CasterRim", wh_loc, 0.46, 0.54, M["Steel"], b_wh, rot=(0, math.pi / 2, 0), verts=14)
    add_cyl(f"{side}_CasterAxle", wh_loc, 0.18, 0.90, M["DarkSteel"], b_wh, rot=(0, math.pi / 2, 0), verts=10)


# ---------------------------------------------------------------------------
# Assemble, Rig, Ground Check, Single UV Layout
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


def assign_weights_and_join(arm_obj):
    # Ensure every single part has its vertex group set to 1.0 BEFORE joining
    mesh_objs = []
    for obj, bname in PARTS:
        if obj is None or obj.type != "MESH":
            continue
        vg = obj.vertex_groups.get(bname) or obj.vertex_groups.new(name=bname)
        all_idx = [v.index for v in obj.data.vertices]
        if all_idx:
            vg.add(all_idx, 1.0, "REPLACE")
        mesh_objs.append(obj)

    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = NAME

    # Smooth normals cleanly (auto smooth / sharp edges via weighted shade_smooth)
    bpy.ops.object.shade_smooth()

    # Exact grounding so minZ == 0.0
    zs = [v.co.z for v in joined.data.vertices]
    min_z = min(zs)
    if abs(min_z) > 1e-4:
        for v in joined.data.vertices:
            v.co.z -= min_z
        # Also nudge armature root? Keep Root at Z=0, minor shift is tiny (<0.02)
        joined.data.update()

    # Verify unweighted vertices == 0
    unweighted = sum(1 for v in joined.data.vertices if len(v.groups) == 0)

    # Parent to Armature
    joined.parent = arm_obj
    mod = joined.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    # Create single clean non-overlapping UV layout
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

    # 1. Color.png (bake via EMIT so both rust PBR + bright glowing teal/orange bake crisply!)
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
    log(f"Baked {col_path}")

    # 2. Roughness.png (via EMIT from BSDF Roughness)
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
    log(f"Baked {rgh_path}")

    # 3. Metalness.png (via EMIT from material metallic property)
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
    log(f"Baked {met_path}")

    # Restore original Principled BSDF surface links before Normal bake & studio renders
    for nt, out, orig_link in saved_links:
        if orig_link:
            nt.links.new(orig_link, out.inputs["Surface"])
    for nt, em in temp_nodes:
        nt.nodes.remove(em)

    # 4. Normal.png (tangent-space OpenGL normal map)
    img_nrm = make_img("Normal", non_color=True)
    bn = add_bake_node_all(img_nrm)
    bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
    remove_bake_nodes(bn)
    nrm_path = os.path.join(OUT_DIR, f"{NAME}_Normal.png")
    img_nrm.filepath_raw = nrm_path
    img_nrm.file_format = "PNG"
    img_nrm.save()
    log(f"Baked {nrm_path}")

    return col_path, nrm_path, rgh_path, met_path


# ---------------------------------------------------------------------------
# Studio verification renders (front, side, 3quarter on neutral grey bg)
# ---------------------------------------------------------------------------
def setup_studio_lighting(center):
    sc = bpy.context.scene
    # Neutral studio grey world background (bright & crisp like reference turnaround)
    world = bpy.data.worlds.new("StudioWorld")
    sc.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.48, 0.50, 0.52, 1.0)
        bg.inputs["Strength"].default_value = 1.05

    # Ground shadow-catcher plane at Z = 0 (seamless studio horizon)
    bpy.ops.mesh.primitive_plane_add(size=260.0, location=(0, 0, -0.002))
    floor = bpy.context.active_object
    floor.name = "__STUDIO_FLOOR__"
    fm = bpy.data.materials.new("__FloorMat__")
    fm.use_nodes = True
    fbsdf = fm.node_tree.nodes.get("Principled BSDF")
    fbsdf.inputs["Base Color"].default_value = (0.46, 0.48, 0.50, 1.0)
    fbsdf.inputs["Roughness"].default_value = 0.88
    floor.data.materials.append(fm)

    # 3-point key / fill / rim studio lights
    def add_area(name, loc, target, energy, size, color=(1, 1, 1)):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        sc.collection.objects.link(lo)
        lo.location = Vector(loc)
        direction = Vector(target) - lo.location
        lo.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return lo

    l1 = add_area("__KEY__", (-14, -18, 22), center, energy=2600, size=10, color=(1.0, 0.96, 0.90))
    l2 = add_area("__FILL__", (16, -12, 14), center, energy=1100, size=12, color=(0.86, 0.93, 1.0))
    l3 = add_area("__RIM__", (4, 18, 20), center, energy=1800, size=10, color=(0.92, 0.98, 1.0))
    return [floor, l1, l2, l3]


def render_views(obj):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 40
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

    views = [
        ("front",    Vector((0.0,  -1.0,  0.04)).normalized(), 32.0),
        ("side",     Vector((-1.0,  0.0,  0.04)).normalized(), 32.0),
        ("3quarter", Vector((-0.62, -0.78, 0.22)).normalized(), 33.5),
    ]
    rendered = []
    for tag, dvec, dist in views:
        cam.location = center + dvec * dist
        cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
        path = os.path.join(RENDER_DIR, f"{NAME}_{tag}.png")
        sc.render.filepath = path
        bpy.ops.render.render(write_still=True)
        rendered.append(path)
        log(f"Rendered {path}")

    # Clean up studio helper objects so saved .blend & .fbx are spotless
    for o in studio_objs + [cam]:
        bpy.data.objects.remove(o, do_unlink=True)
    return rendered


# ---------------------------------------------------------------------------
# Export FBX (Roblox compatible) + manifest.json + .blend
# ---------------------------------------------------------------------------
def export_all(obj, arm_obj, unweighted, renders):
    # Export FBX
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
        bake_anim=False,
        use_mesh_modifiers=True,
        mesh_smooth_type="FACE",
        axis_forward="-Z",
        axis_up="Y",
        path_mode="COPY",
        embed_textures=False,
    )
    log(f"Exported FBX: {fbx_path}")

    # Save clean .blend
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    log(f"Saved BLEND: {BLEND_PATH}")

    # Compute bounding box
    bb = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    xs = [p.x for p in bb]
    ys = [p.y for p in bb]
    zs = [p.z for p in bb]

    manifest = {
        "name": NAME,
        "source_ref": "art/blender/refs/post_mutation/08_Cartzilla_Mutated.jpg",
        "tris": triangle_count(obj),
        "vertices": len(obj.data.vertices),
        "unweighted_vertices": unweighted,
        "bones": [b[0] for b in BONES],
        "bone_count": len(BONES),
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
    log(f"Wrote manifest: {mpath}")
    log(f"SUMMARY: tris={manifest['tris']} verts={manifest['vertices']} unweighted={unweighted} bones={len(BONES)} size={manifest['bounding_box_blender_studs']['size']} minZ={manifest['ground_z']}")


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
    log(f"Joined & rigged: tris={tris}, unweighted={unweighted}")

    bake_pbr_maps(obj, tex_size=1024)
    renders = render_views(obj)
    export_all(obj, arm, unweighted, renders)


if __name__ == "__main__":
    main()
