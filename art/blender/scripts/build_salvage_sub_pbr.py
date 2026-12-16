r"""
Headless Blender 5.3.0 — Real CC0 PBR + Displace Modifier Flooded Gulf-Coast Salvage Submarine
Builds `SalvageSub` (~16 studs long along -Y front, ~6.5 wide, ~7.2 tall, 4,000-10,000 tris,
< 12 MB embedded-texture FBX, flat-grounded at minZ == 0.0).

Key guarantees:
  - Reuses ONLY existing CC0 Poly Haven packs in C:\drowned-world\art\blender\pbr_library\
    (rusty_corrugated_iron, concrete_moss, weathered_brown_planks, wood_peeling_paint_weathered).
  - CRITICAL FBX RULE: ShaderNodeTexImage plugged DIRECTLY into Principled BSDF Base Color
    and Roughness (ZERO Mix or Math nodes in between!) so Blender's FBX exporter embeds
    100% of Diffuse + Normal + Roughness maps cleanly.
  - Resizes packed PBR maps to 1024x1024 before packing so embedded FBX stays well under 12 MB.
  - Renders Front, Side, and 3-Quarter PNGs into art/blender/renders/SalvageSub_*.png
    and exports embedded-texture FBX to art/blender/exports/SalvageSub.fbx.

Run:
  "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python C:\drowned-world\art\blender\scripts\build_salvage_sub_pbr.py
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix

PBR_ROOT = r"C:\drowned-world\art\blender\pbr_library"
EXPORT_DIR = r"C:\drowned-world\art\blender\exports"
RENDER_DIR = r"C:\drowned-world\art\blender\renders"

os.makedirs(EXPORT_DIR, exist_ok=True)
os.makedirs(RENDER_DIR, exist_ok=True)

ALLOWED_PACKS = {
    "rusty_corrugated_iron",
    "concrete_moss",
    "weathered_brown_planks",
    "wood_peeling_paint_weathered",
}

MAX_TEX_RES = 1024  # Keeps embedded-texture FBX crisp and well under 12 MB
random.seed(5051)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def find_map(pack: str, prefix: str):
    assert pack in ALLOWED_PACKS, f"Disallowed PBR pack: {pack}"
    folder = os.path.join(PBR_ROOT, pack)
    if not os.path.isdir(folder):
        return None
    for fname in os.listdir(folder):
        if fname.lower().startswith(prefix.lower()):
            return os.path.join(folder, fname)
    return None


def load_image(path: str, colorspace: str = "sRGB", max_res: int = MAX_TEX_RES):
    if not path or not os.path.isfile(path):
        return None
    img = bpy.data.images.load(path, check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    # Downscale oversized 2K/4K textures in-memory before packing so FBX stays < 12 MB
    w, h = img.size[0], img.size[1]
    if max_res and (w > max_res or h > max_res):
        scale = max_res / float(max(w, h))
        new_w = max(64, int(round(w * scale)))
        new_h = max(64, int(round(h * scale)))
        img.scale(new_w, new_h)
    try:
        img.pack()
    except Exception:
        pass
    return img


def make_pbr_material(name: str, pack: str, uv_scale=(1.0, 1.0), metal_override=None, normal_strength=1.15):
    """Create a Principled BSDF material with ShaderNodeTexImage plugged DIRECTLY into
    Base Color and Roughness (ZERO Mix or Math nodes!) so FBX embeds 100% of textures."""
    assert pack in ALLOWED_PACKS, f"Disallowed PBR pack: {pack}"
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

    # Direct Base Color link (ZERO Mix/Math nodes!)
    diff_path = find_map(pack, "Diffuse")
    if diff_path:
        t_diff = nt.nodes.new("ShaderNodeTexImage")
        t_diff.location = (-260, 260)
        t_diff.image = load_image(diff_path, "sRGB")
        nt.links.new(mapping.outputs["Vector"], t_diff.inputs["Vector"])
        nt.links.new(t_diff.outputs["Color"], bsdf.inputs["Base Color"])

    # Direct Roughness link (ZERO Mix/Math nodes!)
    rough_path = find_map(pack, "Rough")
    if rough_path:
        t_rough = nt.nodes.new("ShaderNodeTexImage")
        t_rough.location = (-260, 0)
        t_rough.image = load_image(rough_path, "Non-Color")
        nt.links.new(mapping.outputs["Vector"], t_rough.inputs["Vector"])
        nt.links.new(t_rough.outputs["Color"], bsdf.inputs["Roughness"])

    # Direct Metallic link or scalar override
    metal_path = find_map(pack, "Metal")
    if metal_path:
        t_metal = nt.nodes.new("ShaderNodeTexImage")
        t_metal.location = (-260, -240)
        t_metal.image = load_image(metal_path, "Non-Color")
        nt.links.new(mapping.outputs["Vector"], t_metal.inputs["Vector"])
        nt.links.new(t_metal.outputs["Color"], bsdf.inputs["Metallic"])
    elif metal_override is not None:
        bsdf.inputs["Metallic"].default_value = metal_override

    # Normal map -> Principled BSDF Normal
    nor_path = find_map(pack, "nor_gl")
    if nor_path:
        t_nor = nt.nodes.new("ShaderNodeTexImage")
        t_nor.location = (-260, -480)
        t_nor.image = load_image(nor_path, "Non-Color")
        nt.links.new(mapping.outputs["Vector"], t_nor.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.location = (20, -480)
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(t_nor.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_solid_material(name: str, color, metallic=0.0, roughness=0.45, emission=None, emission_strength=0.0, coat=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if coat > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = 0.04
    if emission is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_disp_texture(name: str, pack: str):
    if name in bpy.data.textures:
        return bpy.data.textures[name]
    disp_path = find_map(pack, "Displacement")
    tex = bpy.data.textures.new(name=name, type="IMAGE")
    if disp_path:
        tex.image = load_image(disp_path, "Non-Color", max_res=512)
    return tex


def smart_uv(obj, cube_size=2.2):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=cube_size)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)


def set_smooth(obj, smooth=True):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    if smooth:
        bpy.ops.object.shade_smooth()
    else:
        bpy.ops.object.shade_flat()
    obj.select_set(False)


def apply_displace(obj, pack: str, subdiv_levels=1, strength=0.05, midlevel=0.5, decimate_ratio=0.72, cube_size=2.2):
    """Apply subtle 3D Subdivision + Displace driven by Poly Haven Displacement map, then optimize."""
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    smart_uv(obj, cube_size=cube_size)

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


def create_mesh_obj(name: str, bm: bmesh.types.BMesh, mat=None, smooth=True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if mat:
        obj.data.materials.append(mat)
    smart_uv(obj)
    set_smooth(obj, smooth)
    return obj


def add_box(name, size, loc, rot=(0, 0, 0), mat=None, smooth=False):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if mat:
        obj.data.materials.append(mat)
    smart_uv(obj)
    set_smooth(obj, smooth)
    return obj


def add_cylinder(name, radius, depth, loc, rot=(0, 0, 0), verts=16, mat=None, smooth=True):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    smart_uv(obj)
    set_smooth(obj, smooth)
    return obj


def add_cone(name, r1, r2, depth, loc, rot=(0, 0, 0), verts=16, mat=None, smooth=True):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    smart_uv(obj)
    set_smooth(obj, smooth)
    return obj


def add_torus(name, major_r, minor_r, loc, rot=(0, 0, 0), major_seg=28, minor_seg=10, mat=None, smooth=True):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_r,
        minor_radius=minor_r,
        major_segments=major_seg,
        minor_segments=minor_seg,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    smart_uv(obj)
    set_smooth(obj, smooth)
    return obj


def add_strut(name, p1, p2, radius, verts=10, mat=None, smooth=True):
    """Create a cylinder connecting 3D points p1 and p2."""
    v1 = Vector(p1)
    v2 = Vector(p2)
    diff = v2 - v1
    length = diff.length
    mid = (v1 + v2) * 0.5
    rot = diff.to_track_quat("Z", "Y").to_euler()
    return add_cylinder(name, radius=radius, depth=length, loc=mid, rot=rot, verts=verts, mat=mat, smooth=smooth)


def build_lathe_along_y(name, stations, z_center=2.75, segs=24, x_scale=1.0, z_scale=1.0, cap_front=True, cap_back=True, mat=None):
    """Build a smooth submarine hull or tank body along Y from (y, radius) stations."""
    bm = bmesh.new()
    rings = []
    for y, r in stations:
        ring = []
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            x = math.cos(ang) * r * x_scale
            z = z_center + math.sin(ang) * r * z_scale
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    for s in range(len(rings) - 1):
        r0 = rings[s]
        r1 = rings[s + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    if cap_front and rings:
        center_v = bm.verts.new((0.0, stations[0][0], z_center))
        r0 = rings[0]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((center_v, r0[ni], r0[i]))

    if cap_back and rings:
        center_v = bm.verts.new((0.0, stations[-1][0], z_center))
        rn = rings[-1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((center_v, rn[i], rn[ni]))

    return create_mesh_obj(name, bm, mat=mat, smooth=True)


def build_conning_tower(name, z_bot, z_top, y_center, length, width, mat=None):
    """Build a streamlined teardrop/pill-shaped submarine conning tower."""
    bm = bmesh.new()
    segs = 18
    levels = [
        (z_bot, 1.06, 1.06),
        (z_bot + 0.35, 1.02, 1.02),
        (z_top - 0.12, 0.94, 0.92),
        (z_top, 0.90, 0.88),
    ]
    rings = []
    half_l = length * 0.5
    half_w = width * 0.5
    for z, sx, sy in levels:
        ring = []
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            ca = math.cos(ang)
            sa = math.sin(ang)
            # Sleeker taper toward the rear (+Y)
            taper = 0.78 if sa > 0 else 1.0
            x = ca * half_w * sx * (1.0 - 0.22 * max(0.0, sa)) * taper
            y = y_center + sa * half_l * sy
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    for s in range(len(rings) - 1):
        r0 = rings[s]
        r1 = rings[s + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    # Cap top and bottom
    bm.faces.new(rings[-1])
    bm.faces.new(list(reversed(rings[0])))
    return create_mesh_obj(name, bm, mat=mat, smooth=True)


def build_hydroplane(name, x_root, x_tip, y_center, z_center, chord_root, chord_tip, thickness, pitch_deg=5.0, mat=None):
    """Build a tapered airfoil-like submarine dive hydroplane extending from x_root to x_tip."""
    bm = bmesh.new()
    pitch = math.radians(pitch_deg)
    cp, sp = math.cos(pitch), math.sin(pitch)

    def make_profile(x, chord, thick):
        # 6-point diamond/airfoil cross-section in Y-Z plane
        pts_yz = [
            (-chord * 0.50, 0.0),
            (-chord * 0.22, thick * 0.50),
            (chord * 0.25, thick * 0.38),
            (chord * 0.50, 0.0),
            (chord * 0.25, -thick * 0.38),
            (-chord * 0.22, -thick * 0.50),
        ]
        ring = []
        for dy, dz in pts_yz:
            ry = dy * cp - dz * sp
            rz = dy * sp + dz * cp
            ring.append(bm.verts.new((x, y_center + ry, z_center + rz)))
        return ring

    r0 = make_profile(x_root, chord_root, thickness)
    r1 = make_profile(x_tip, chord_tip, thickness * 0.65)
    n = len(r0)
    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
    bm.faces.new(r1)
    bm.faces.new(list(reversed(r0)))
    return create_mesh_obj(name, bm, mat=mat, smooth=False)


def build_rudder_fin(name, y_front_bot, y_back_bot, y_front_top, y_back_top, z_bot, z_top, thick_bot, thick_top, mat=None):
    """Build a swept vertical submarine rudder/skeg fin."""
    bm = bmesh.new()

    def make_profile(z, yf, yb, th):
        ym1 = yf + (yb - yf) * 0.28
        ym2 = yf + (yb - yf) * 0.72
        pts_xy = [
            (0.0, yf),
            (th * 0.50, ym1),
            (th * 0.36, ym2),
            (0.0, yb),
            (-th * 0.36, ym2),
            (-th * 0.50, ym1),
        ]
        return [bm.verts.new((px, py, z)) for px, py in pts_xy]

    r0 = make_profile(z_bot, y_front_bot, y_back_bot, thick_bot)
    r1 = make_profile(z_top, y_front_top, y_back_top, thick_top)
    n = len(r0)
    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
    bm.faces.new(r1)
    bm.faces.new(list(reversed(r0)))
    return create_mesh_obj(name, bm, mat=mat, smooth=False)


def build_kort_nozzle(name, y_center, z_center, r_outer, r_inner, length, segs=24, mat=None):
    """Build a thick tapered marine propeller shroud (Kort nozzle) aligned along Y."""
    bm = bmesh.new()
    half_l = length * 0.5
    # 4 rings forming a hollow duct: front-outer, back-outer, back-inner, front-inner
    profiles = [
        (y_center - half_l, r_outer * 1.03),
        (y_center + half_l, r_outer * 0.96),
        (y_center + half_l, r_inner * 0.98),
        (y_center - half_l, r_inner * 1.02),
    ]
    rings = []
    for y, r in profiles:
        ring = []
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            ring.append(bm.verts.new((math.cos(ang) * r, y, z_center + math.sin(ang) * r)))
        rings.append(ring)

    for p in range(4):
        r0 = rings[p]
        r1 = rings[(p + 1) % 4]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    return create_mesh_obj(name, bm, mat=mat, smooth=True)


def build_propeller_blade(name, y_center, z_center, angle_rad, r_root=0.22, r_tip=0.92, mat=None):
    """Build one pitched marine propeller blade radiating from the hub at (0, y_center, z_center)."""
    bm = bmesh.new()
    # Radial stations: (r, chord, pitch_deg, thickness)
    stations = [
        (r_root, 0.22, 42.0, 0.08),
        (r_root + 0.26, 0.44, 34.0, 0.06),
        (r_root + 0.52, 0.48, 26.0, 0.045),
        (r_tip, 0.24, 20.0, 0.03),
    ]
    ca, sa = math.cos(angle_rad), math.sin(angle_rad)
    rings = []
    for r, chord, pdeg, th in stations:
        pr = math.radians(pdeg)
        cp, sp = math.cos(pr), math.sin(pr)
        # Local cross section in (tangential, axial-Y)
        pts_ty = [
            (-chord * 0.5, 0.0),
            (0.0, th * 0.5),
            (chord * 0.5, 0.0),
            (0.0, -th * 0.5),
        ]
        ring = []
        for t, a in pts_ty:
            # Rotate by pitch
            rt = t * cp - a * sp
            ra = t * sp + a * cp
            # Map radial (r) and tangential (rt) into X-Z plane at angle_rad
            x = r * ca - rt * sa
            z = z_center + r * sa + rt * ca
            y = y_center + ra
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    for s in range(len(rings) - 1):
        r0 = rings[s]
        r1 = rings[s + 1]
        for i in range(4):
            ni = (i + 1) % 4
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
    bm.faces.new(rings[-1])
    bm.faces.new(list(reversed(rings[0])))
    return create_mesh_obj(name, bm, mat=mat, smooth=True)


def build_skid_runner(name, x_pos, mat=None):
    """Build a flat-bottomed steel landing skid runner with upturned bow & stern tips, minZ == 0.0."""
    bm = bmesh.new()
    # Profile along Y: (y, z_bottom, z_top, half_w)
    stations = [
        (-5.95, 0.42, 0.66, 0.16),
        (-5.40, 0.12, 0.42, 0.20),
        (-4.85, 0.00, 0.34, 0.22),
        (4.15, 0.00, 0.34, 0.22),
        (4.65, 0.10, 0.40, 0.20),
        (5.05, 0.34, 0.58, 0.16),
    ]
    rings = []
    for y, zb, zt, hw in stations:
        ring = [
            bm.verts.new((x_pos - hw, y, zb)),
            bm.verts.new((x_pos + hw, y, zb)),
            bm.verts.new((x_pos + hw * 0.88, y, zt)),
            bm.verts.new((x_pos - hw * 0.88, y, zt)),
        ]
        rings.append(ring)

    for s in range(len(rings) - 1):
        r0 = rings[s]
        r1 = rings[s + 1]
        for i in range(4):
            ni = (i + 1) % 4
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
    bm.faces.new(rings[-1])
    bm.faces.new(list(reversed(rings[0])))
    return create_mesh_obj(name, bm, mat=mat, smooth=False)


def compute_bounds(objs):
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        if o.type != "MESH":
            continue
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            mins.x = min(mins.x, w.x)
            mins.y = min(mins.y, w.y)
            mins.z = min(mins.z, w.z)
            maxs.x = max(maxs.x, w.x)
            maxs.y = max(maxs.y, w.y)
            maxs.z = max(maxs.z, w.z)
    return mins, maxs


def ground_collection(objs):
    mins, _ = compute_bounds(objs)
    if math.isfinite(mins.z) and abs(mins.z) > 1e-5:
        for o in objs:
            o.location.z -= mins.z


def total_tris(objs):
    t = 0
    for o in objs:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            t += len(o.data.loop_triangles)
    return t


def render_3view(model_name: str, objs):
    """Render Front, Side, and 3-Quarter views with crisp coastal studio lighting."""
    mins, maxs = compute_bounds(objs)
    center = (mins + maxs) * 0.5
    extent = maxs - mins
    radius = max(extent.x, extent.y, extent.z) * 0.58

    # Ground catch plane (deleted after render)
    bpy.ops.mesh.primitive_plane_add(size=radius * 8, location=(center.x, center.y, -0.01))
    ground = bpy.context.active_object
    ground.name = "_RenderGround"
    gmat = make_solid_material("_GroundMat", (0.14, 0.22, 0.28), metallic=0.0, roughness=0.68)
    ground.data.materials.append(gmat)

    sun_data = bpy.data.lights.new("_Sun", type="SUN")
    sun_data.energy = 4.4
    sun_data.color = (1.0, 0.95, 0.86)
    sun = bpy.data.objects.new("_Sun", sun_data)
    sun.rotation_euler = Euler((math.radians(46), math.radians(-20), math.radians(36)), "XYZ")
    bpy.context.collection.objects.link(sun)

    fill_data = bpy.data.lights.new("_Fill", type="AREA")
    fill_data.energy = 260.0
    fill_data.size = radius * 2.4
    fill_data.color = (0.72, 0.88, 1.0)
    fill = bpy.data.objects.new("_Fill", fill_data)
    fill.location = center + Vector((-radius * 2.2, -radius * 1.9, radius * 1.5))
    fill.rotation_euler = (center - fill.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(fill)

    rim_data = bpy.data.lights.new("_Rim", type="AREA")
    rim_data.energy = 180.0
    rim_data.size = radius * 2.0
    rim_data.color = (0.95, 0.85, 0.70)
    rim = bpy.data.objects.new("_Rim", rim_data)
    rim.location = center + Vector((radius * 2.0, radius * 2.2, radius * 1.4))
    rim.rotation_euler = (center - rim.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(rim)

    world = bpy.data.worlds.new("_World")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.34, 0.54, 0.72, 1.0)
    bg.inputs["Strength"].default_value = 0.80

    cam_data = bpy.data.cameras.new("_Cam")
    cam_data.lens = 40
    cam = bpy.data.objects.new("_Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    bpy.context.scene.camera = cam

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 800
    scene.render.resolution_y = 600
    scene.render.image_settings.file_format = "PNG"

    dist = radius * 2.85
    views = [
        ("front", center + Vector((0, -dist, extent.z * 0.20))),
        ("side", center + Vector((dist, 0, extent.z * 0.14))),
        ("3quarter", center + Vector((dist * 0.76, -dist * 0.78, extent.z * 0.42))),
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
    for helper in (ground, sun, fill, rim, cam):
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


def build_salvage_sub():
    clear_scene()

    # --- Materials ---
    # 1. Main pressure hull plating: rusty_corrugated_iron (direct TexImage -> BSDF, zero Mix/Math!)
    m_hull = make_pbr_material(
        "SubHull_RustyIron",
        "rusty_corrugated_iron",
        uv_scale=(2.2, 2.2),
        metal_override=0.72,
        normal_strength=1.20,
    )
    # 2. Weathered peeling marine paint for conning tower & ballast tank shells (direct TexImage -> BSDF)
    m_paint = make_pbr_material(
        "SubShell_PeelingMarinePaint",
        "wood_peeling_paint_weathered",
        uv_scale=(1.8, 1.8),
        metal_override=0.45,
        normal_strength=1.10,
    )
    # 3. Heavy dark gunmetal steel (ribs, bumper ring, skids, struts, shroud, mast, grab rails)
    m_steel = make_solid_material(
        "SubDarkSteel",
        color=(0.13, 0.16, 0.18),
        metallic=0.86,
        roughness=0.40,
    )
    # 4. Weathered industrial safety yellow (dive hydroplanes, hatch wheel, trim bands, rudder accent)
    m_yellow = make_solid_material(
        "SubSafetyYellow",
        color=(0.78, 0.54, 0.10),
        metallic=0.32,
        roughness=0.42,
    )
    # 5. Forward observation dome: smooth glossy dark-cyan tinted glass
    m_glass = make_solid_material(
        "SubObsGlassDome",
        color=(0.03, 0.22, 0.29),
        metallic=0.18,
        roughness=0.06,
        coat=1.0,
    )
    # 6. Underwater floodlight glowing warm-white lens
    m_glow = make_solid_material(
        "SubFloodlightGlow",
        color=(1.0, 0.94, 0.78),
        metallic=0.0,
        roughness=0.10,
        emission=(1.0, 0.90, 0.62),
        emission_strength=5.5,
    )

    objs = []
    Z_AXIS = 2.75  # Centerline height of the pressure hull

    # =========================================================================
    # 1. CYLINDRICAL TAPERED PRESSURE HULL + SUBTLE 3D DISPLACED WEATHED PLATING
    # =========================================================================
    hull_stations = [
        (-5.60, 1.28),
        (-5.05, 1.54),
        (-4.20, 1.76),
        (-3.00, 1.86),
        (-1.20, 1.88),
        (0.80, 1.84),
        (2.40, 1.70),
        (3.80, 1.44),
        (5.00, 1.08),
        (6.00, 0.70),
        (6.75, 0.42),
    ]
    hull = build_lathe_along_y(
        "PressureHull",
        hull_stations,
        z_center=Z_AXIS,
        segs=22,
        x_scale=1.0,
        z_scale=0.96,
        cap_front=True,
        cap_back=True,
        mat=m_hull,
    )
    # Apply subtle real 3D displacement so hull plating has authentic weathered relief
    apply_displace(hull, "rusty_corrugated_iron", subdiv_levels=1, strength=0.045, decimate_ratio=0.52, cube_size=2.4)
    objs.append(hull)

    # Riveted circumferential steel structural ribs wrapping the pressure hull
    rib_specs = [
        (-4.20, 1.78),
        (-2.20, 1.90),
        (0.00, 1.89),
        (2.20, 1.74),
        (4.10, 1.38),
    ]
    for idx, (ry, rr) in enumerate(rib_specs):
        rib = add_torus(
            f"HullRib_{idx}",
            major_r=rr,
            minor_r=0.11,
            loc=(0.0, ry, Z_AXIS),
            rot=(math.radians(90), 0.0, 0.0),
            major_seg=20,
            minor_seg=6,
            mat=m_steel,
            smooth=True,
        )
        # Match hull's slight vertical oval (0.96)
        rib.scale = (1.0, 1.0, 0.96)
        bpy.context.view_layer.objects.active = rib
        rib.select_set(True)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        rib.select_set(False)
        objs.append(rib)

        # Rivet bolt heads around each rib (8 per rib)
        for b in range(8):
            ang = (2.0 * math.pi * b) / 8.0 + (idx * 0.2)
            bx = math.cos(ang) * (rr + 0.09)
            bz = Z_AXIS + math.sin(ang) * (rr + 0.09) * 0.96
            objs.append(add_box(
                f"Rivet_{idx}_{b}",
                size=(0.09, 0.14, 0.09),
                loc=(bx, ry, bz),
                rot=(0.0, -ang, 0.0),
                mat=m_steel,
                smooth=False,
            ))

    # Top spine equipment deck fairing along upper hull
    objs.append(add_box(
        "TopSpineFairing",
        size=(1.45, 6.20, 0.42),
        loc=(0.0, -0.35, Z_AXIS + 1.66),
        mat=m_steel,
        smooth=False,
    ))

    # =========================================================================
    # 2. FORWARD BULBOUS GLASS OBSERVATION DOME & HEAVY STEEL BUMPER RING
    # =========================================================================
    # Bolted steel viewport flange collar
    objs.append(add_cylinder(
        "ViewportCollar",
        radius=1.38,
        depth=0.46,
        loc=(0.0, -5.58, Z_AXIS),
        rot=(math.radians(90), 0.0, 0.0),
        verts=20,
        mat=m_steel,
        smooth=True,
    ))
    objs.append(add_torus(
        "ViewportTrimRing",
        major_r=1.34,
        minor_r=0.09,
        loc=(0.0, -5.80, Z_AXIS),
        rot=(math.radians(90), 0.0, 0.0),
        major_seg=20,
        minor_seg=6,
        mat=m_yellow,
        smooth=True,
    ))

    # Smooth glossy dark-cyan bulbous observation dome (half-ellipsoid protruding to Y = -7.28)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=1.0, location=(0.0, -5.65, Z_AXIS))
    dome = bpy.context.active_object
    dome.name = "ObservationDome"
    dome.scale = (1.24, 1.62, 1.22)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    dome.data.materials.append(m_glass)
    smart_uv(dome)
    set_smooth(dome, True)
    objs.append(dome)

    # Heavy protective steel bumper ring framing the dome
    objs.append(add_torus(
        "BumperRingFront",
        major_r=1.52,
        minor_r=0.14,
        loc=(0.0, -6.92, Z_AXIS),
        rot=(math.radians(90), 0.0, 0.0),
        major_seg=22,
        minor_seg=8,
        mat=m_steel,
        smooth=True,
    ))
    # Forward nose guard hoop framing the viewport cleanly
    objs.append(add_torus(
        "BumperNoseGuard",
        major_r=1.10,
        minor_r=0.11,
        loc=(0.0, -7.54, Z_AXIS - 0.06),
        rot=(math.radians(90), 0.0, 0.0),
        major_seg=20,
        minor_seg=6,
        mat=m_yellow,
        smooth=True,
    ))
    # 4 heavy radial bumper struts connecting BumperRingFront back to ViewportCollar + nose guard
    for k, ang_deg in enumerate([40, 140, 220, 320]):
        ang = math.radians(ang_deg)
        p_collar = (math.cos(ang) * 1.32, -5.50, Z_AXIS + math.sin(ang) * 1.32)
        p_ring = (math.cos(ang) * 1.52, -6.92, Z_AXIS + math.sin(ang) * 1.52)
        p_nose = (math.cos(ang) * 1.10, -7.54, Z_AXIS - 0.06 + math.sin(ang) * 1.10)
        objs.append(add_strut(f"BumperStrutRear_{k}", p_collar, p_ring, radius=0.10, verts=8, mat=m_steel))
        objs.append(add_strut(f"BumperStrutFront_{k}", p_ring, p_nose, radius=0.085, verts=8, mat=m_steel))

    # =========================================================================
    # 3. TWIN FORWARD UNDERWATER FLOODLIGHT PODS
    # =========================================================================
    for side, sx in [("L", -1.32), ("R", 1.32)]:
        # Mounting bracket welded to upper-forward hull
        objs.append(add_strut(
            f"LightBracket_{side}",
            (sx * 0.72, -4.75, Z_AXIS + 1.05),
            (sx, -5.35, Z_AXIS + 1.18),
            radius=0.09,
            verts=10,
            mat=m_steel,
        ))
        # Cylindrical metal floodlight housing
        light_rot = (math.radians(98), 0.0, math.radians(-6 if side == "L" else 6))
        objs.append(add_cylinder(
            f"FloodlightHousing_{side}",
            radius=0.28,
            depth=0.68,
            loc=(sx, -5.58, Z_AXIS + 1.18),
            rot=light_rot,
            verts=16,
            mat=m_steel,
            smooth=True,
        ))
        # Yellow protective lens bezel
        objs.append(add_torus(
            f"FloodlightBezel_{side}",
            major_r=0.27,
            minor_r=0.045,
            loc=(sx, -5.90, Z_AXIS + 1.14),
            rot=light_rot,
            major_seg=16,
            minor_seg=6,
            mat=m_yellow,
            smooth=True,
        ))
        # Glowing warm-white lens face
        objs.append(add_cylinder(
            f"FloodlightLens_{side}",
            radius=0.23,
            depth=0.08,
            loc=(sx, -5.90, Z_AXIS + 1.14),
            rot=light_rot,
            verts=16,
            mat=m_glow,
            smooth=True,
        ))

    # =========================================================================
    # 4. LEFT & RIGHT SADDLE BALLAST TANKS
    # =========================================================================
    tank_stations = [
        (-3.55, 0.16),
        (-3.30, 0.48),
        (-2.90, 0.68),
        (-2.20, 0.72),
        (1.60, 0.72),
        (2.35, 0.66),
        (2.75, 0.44),
        (3.00, 0.16),
    ]
    for side, sx in [("L", -2.02), ("R", 2.02)]:
        tank = build_lathe_along_y(
            f"BallastTank_{side}",
            tank_stations,
            z_center=Z_AXIS - 0.42,
            segs=14,
            x_scale=0.92,
            z_scale=1.05,
            cap_front=True,
            cap_back=True,
            mat=m_paint,
        )
        tank.location.x = sx
        bpy.context.view_layer.objects.active = tank
        tank.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
        tank.select_set(False)
        objs.append(tank)

        # 3 heavy dark-steel saddle clamp bands + tie struts anchoring tank to hull
        for bi, by in enumerate([-2.10, -0.20, 1.70]):
            objs.append(add_torus(
                f"TankStrap_{side}_{bi}",
                major_r=0.71,
                minor_r=0.075,
                loc=(sx, by, Z_AXIS - 0.42),
                rot=(math.radians(90), 0.0, 0.0),
                major_seg=16,
                minor_seg=6,
                mat=m_steel,
                smooth=True,
            ))
            # Top & bottom tie brackets into main pressure hull
            objs.append(add_strut(
                f"TankTieTop_{side}_{bi}",
                (sx * 0.68, by, Z_AXIS + 0.15),
                (sx * 0.96, by, Z_AXIS - 0.05),
                radius=0.09,
                verts=8,
                mat=m_steel,
            ))
            objs.append(add_strut(
                f"TankTieBot_{side}_{bi}",
                (sx * 0.64, by, Z_AXIS - 0.92),
                (sx * 0.96, by, Z_AXIS - 0.85),
                radius=0.09,
                verts=8,
                mat=m_steel,
            ))

    # =========================================================================
    # 5. BOW & STERN DIVE HYDROPLANES (Total width = 6.50 studs!)
    # =========================================================================
    # Bow dive planes at Y = -4.15 (tip at X = +/-3.25 -> 6.50 studs wide)
    for side, sgn in [("L", -1.0), ("R", 1.0)]:
        objs.append(add_cylinder(
            f"BowPlaneShaft_{side}",
            radius=0.14,
            depth=0.95,
            loc=(sgn * 1.85, -4.15, Z_AXIS + 0.08),
            rot=(0.0, math.radians(90), 0.0),
            verts=12,
            mat=m_steel,
            smooth=True,
        ))
        objs.append(build_hydroplane(
            f"BowHydroplane_{side}",
            x_root=sgn * 1.68,
            x_tip=sgn * 3.25,
            y_center=-4.15,
            z_center=Z_AXIS + 0.08,
            chord_root=1.22,
            chord_tip=0.82,
            thickness=0.18,
            pitch_deg=7.0,
            mat=m_yellow,
        ))

    # Stern dive planes at Y = +5.35 (tip at X = +/-2.45)
    for side, sgn in [("L", -1.0), ("R", 1.0)]:
        objs.append(build_hydroplane(
            f"SternHydroplane_{side}",
            x_root=sgn * 0.72,
            x_tip=sgn * 2.45,
            y_center=5.35,
            z_center=Z_AXIS,
            chord_root=1.28,
            chord_tip=0.76,
            thickness=0.15,
            pitch_deg=-3.0,
            mat=m_yellow,
        ))

    # =========================================================================
    # 6. LOWER STEEL LANDING SKIDS (FLAT BOTTOM AT Z == 0.0!)
    # =========================================================================
    for side, sx in [("L", -1.78), ("R", 1.78)]:
        objs.append(build_skid_runner(f"LandingSkid_{side}", x_pos=sx, mat=m_steel))

        # 4 heavy diagonal steel struts connecting skid up into pressure hull belly
        strut_ys = [-4.00, -1.65, 0.75, 2.95]
        for si, sy in enumerate(strut_ys):
            hull_x = sx * 0.64
            hull_z = Z_AXIS - 1.12 if sy < 2.5 else Z_AXIS - 0.96
            objs.append(add_strut(
                f"SkidStrut_{side}_{si}",
                (sx, sy, 0.24),
                (hull_x, sy, hull_z),
                radius=0.125,
                verts=8,
                mat=m_steel,
            ))

        # Diagonal longitudinal brace between front two struts
        objs.append(add_strut(
            f"SkidDiagBrace_{side}",
            (sx, -3.95, 0.30),
            (sx * 0.78, -1.65, 1.25),
            radius=0.085,
            verts=8,
            mat=m_steel,
        ))

    # 3 transverse skid cross-beams connecting left and right skids (above Z = 0.24 so skids stay flat)
    for ci, cy in enumerate([-3.85, -0.30, 3.20]):
        objs.append(add_box(
            f"SkidCrossBeam_{ci}",
            size=(3.60, 0.24, 0.20),
            loc=(0.0, cy, 0.30),
            mat=m_steel,
            smooth=False,
        ))

    # =========================================================================
    # 7. TOP CONNING TOWER, ROUND HATCH WHEEL, GRAB RAILS & SONAR/PERISCOPE MAST
    # =========================================================================
    # Streamlined conning tower sail rising from hull top (Z=4.15 embedded -> Z=5.88)
    objs.append(build_conning_tower(
        "ConningTower",
        z_bot=4.10,
        z_top=5.88,
        y_center=-0.45,
        length=3.35,
        width=1.92,
        mat=m_paint,
    ))

    # Steel trim collar around conning tower base & top rim
    objs.append(add_box(
        "TowerBaseCollar",
        size=(1.98, 3.15, 0.26),
        loc=(0.0, -0.45, 4.46),
        mat=m_steel,
        smooth=False,
    ))
    objs.append(add_cylinder(
        "TowerViewport",
        radius=0.30,
        depth=0.22,
        loc=(0.0, -2.02, 5.22),
        rot=(math.radians(90), 0.0, 0.0),
        verts=16,
        mat=m_glass,
        smooth=True,
    ))
    objs.append(add_torus(
        "TowerViewportRim",
        major_r=0.30,
        minor_r=0.055,
        loc=(0.0, -2.06, 5.22),
        rot=(math.radians(90), 0.0, 0.0),
        major_seg=16,
        minor_seg=6,
        mat=m_steel,
        smooth=True,
    ))

    # Top circular hatch coaming + domed hatch cover + iconic round locking wheel
    hatch_y = -0.35
    objs.append(add_cylinder(
        "HatchCoaming",
        radius=0.66,
        depth=0.28,
        loc=(0.0, hatch_y, 5.96),
        verts=20,
        mat=m_steel,
        smooth=True,
    ))
    objs.append(add_cylinder(
        "HatchLid",
        radius=0.58,
        depth=0.14,
        loc=(0.0, hatch_y, 6.12),
        verts=20,
        mat=m_hull,
        smooth=True,
    ))
    # Round hatch wheel (safety yellow!) + central spindle + 4 spokes
    objs.append(add_cylinder(
        "HatchWheelSpindle",
        radius=0.075,
        depth=0.22,
        loc=(0.0, hatch_y, 6.24),
        verts=10,
        mat=m_steel,
        smooth=True,
    ))
    objs.append(add_torus(
        "HatchWheelRim",
        major_r=0.36,
        minor_r=0.045,
        loc=(0.0, hatch_y, 6.32),
        rot=(0.0, 0.0, 0.0),
        major_seg=20,
        minor_seg=6,
        mat=m_yellow,
        smooth=True,
    ))
    for sp in range(4):
        ang = sp * (math.pi * 0.5)
        objs.append(add_strut(
            f"HatchWheelSpoke_{sp}",
            (0.0, hatch_y, 6.32),
            (math.cos(ang) * 0.36, hatch_y + math.sin(ang) * 0.36, 6.32),
            radius=0.032,
            verts=8,
            mat=m_yellow,
        ))

    # Side grab rails along both flanks of the conning tower
    for side, sgn in [("L", -1.0), ("R", 1.0)]:
        rail_x = sgn * 1.02
        objs.append(add_strut(
            f"GrabRailBar_{side}",
            (rail_x, -1.45, 5.28),
            (rail_x, 0.55, 5.28),
            radius=0.045,
            verts=8,
            mat=m_yellow,
        ))
        for ri, ry in enumerate([-1.35, -0.45, 0.45]):
            objs.append(add_strut(
                f"GrabRailPost_{side}_{ri}",
                (sgn * 0.72, ry, 5.28),
                (rail_x, ry, 5.28),
                radius=0.038,
                verts=8,
                mat=m_steel,
            ))

    # Periscope / Sonar Mast (top reaches Z = 7.20!)
    mast_y = -1.25
    objs.append(add_cylinder(
        "PeriscopeBase",
        radius=0.18,
        depth=0.45,
        loc=(0.0, mast_y, 6.05),
        verts=14,
        mat=m_steel,
        smooth=True,
    ))
    objs.append(add_cylinder(
        "PeriscopeShaft",
        radius=0.11,
        depth=0.95,
        loc=(0.0, mast_y, 6.68),
        verts=14,
        mat=m_steel,
        smooth=True,
    ))
    objs.append(add_box(
        "PeriscopeHead",
        size=(0.28, 0.44, 0.24),
        loc=(0.0, mast_y - 0.08, 7.08),
        mat=m_steel,
        smooth=False,
    ))
    objs.append(add_cylinder(
        "PeriscopeLens",
        radius=0.09,
        depth=0.08,
        loc=(0.0, mast_y - 0.30, 7.08),
        rot=(math.radians(90), 0.0, 0.0),
        verts=12,
        mat=m_glass,
        smooth=True,
    ))

    # Secondary Sonar / Radio Mast behind hatch
    objs.append(add_cylinder(
        "SonarMastShaft",
        radius=0.065,
        depth=0.88,
        loc=(0.30, 0.48, 6.28),
        verts=10,
        mat=m_steel,
        smooth=True,
    ))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.18, location=(0.30, 0.48, 6.76))
    sonar_pod = bpy.context.active_object
    sonar_pod.name = "SonarDomePod"
    sonar_pod.data.materials.append(m_yellow)
    smart_uv(sonar_pod)
    set_smooth(sonar_pod, True)
    objs.append(sonar_pod)

    # =========================================================================
    # 8. REAR SHROUDED 4-BLADE PROPELLER & VERTICAL RUDDER FIN
    # =========================================================================
    prop_y = 6.95
    # Propeller shaft & tapered spinner hub
    objs.append(add_cone(
        "PropellerHub",
        r1=0.34,
        r2=0.14,
        depth=0.92,
        loc=(0.0, prop_y, Z_AXIS),
        rot=(math.radians(-90), 0.0, 0.0),
        verts=16,
        mat=m_steel,
        smooth=True,
    ))
    # 4 pitched marine propeller blades
    for bi in range(4):
        ang = bi * (math.pi * 0.5) + math.radians(22)
        objs.append(build_propeller_blade(
            f"PropBlade_{bi}",
            y_center=prop_y,
            z_center=Z_AXIS,
            angle_rad=ang,
            r_root=0.22,
            r_tip=0.90,
            mat=m_yellow,
        ))

    # Heavy propeller shroud (Kort nozzle)
    objs.append(build_kort_nozzle(
        "PropellerShroud",
        y_center=prop_y,
        z_center=Z_AXIS,
        r_outer=1.08,
        r_inner=0.94,
        length=0.96,
        segs=18,
        mat=m_steel,
    ))
    # 4 stator struts welding the shroud solidly to the stern tail cone
    for si, ang_deg in enumerate([0, 90, 180, 270]):
        ang = math.radians(ang_deg)
        p_in = (math.cos(ang) * 0.36, prop_y - 0.34, Z_AXIS + math.sin(ang) * 0.36)
        p_out = (math.cos(ang) * 1.00, prop_y - 0.22, Z_AXIS + math.sin(ang) * 1.00)
        objs.append(add_strut(f"ShroudStator_{si}", p_in, p_out, radius=0.075, verts=8, mat=m_steel))

    # Swept upper vertical rudder fin (rear tip at Y = +8.00)
    objs.append(build_rudder_fin(
        "RudderFinUpper",
        y_front_bot=5.30,
        y_back_bot=7.35,
        y_front_top=6.25,
        y_back_top=8.00,
        z_bot=Z_AXIS + 0.55,
        z_top=Z_AXIS + 2.18,
        thick_bot=0.22,
        thick_top=0.12,
        mat=m_yellow,
    ))
    # Lower ventral stabilizing skeg fin (safely above Z = 0.0 so skids remain flat ground contact)
    objs.append(build_rudder_fin(
        "RudderFinLower",
        y_front_bot=5.85,
        y_back_bot=7.40,
        y_front_top=5.15,
        y_back_top=7.10,
        z_bot=Z_AXIS - 1.55,
        z_top=Z_AXIS - 0.55,
        thick_bot=0.14,
        thick_top=0.20,
        mat=m_steel,
    ))

    # =========================================================================
    # GROUND, VERIFY, RENDER 3-VIEW, AND EXPORT EMBEDDED-TEXTURE FBX
    # =========================================================================
    ground_collection(objs)
    mins, maxs = compute_bounds(objs)
    extent = maxs - mins
    tris = total_tris(objs)

    renders = render_3view("SalvageSub", objs)
    fbx_path = export_fbx("SalvageSub", objs)
    fbx_mb = os.path.getsize(fbx_path) / (1024.0 * 1024.0)

    print("=" * 68)
    print(f"[SalvageSub] tris={tris}")
    print(f"[SalvageSub] bounds min=({mins.x:.3f}, {mins.y:.3f}, {mins.z:.3f}) max=({maxs.x:.3f}, {maxs.y:.3f}, {maxs.z:.3f})")
    print(f"[SalvageSub] size W(X)={extent.x:.2f} x L(Y)={extent.y:.2f} x H(Z)={extent.z:.2f}")
    print(f"[SalvageSub] fbx={fbx_path} ({fbx_mb:.2f} MB)")
    print(f"[SalvageSub] renders={renders}")
    print("=" * 68)


if __name__ == "__main__":
    build_salvage_sub()
    print("SALVAGE_SUB_PBR_DONE")
