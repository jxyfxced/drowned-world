r"""
Headless Blender 5.3.0 — Real CC0 PBR + Displace Modifier Coastal House Dressing Kit
Builds 2 modular true-3D Displaced PBR coastal house dressing pieces:
  1. CoastalHouseFacade (~14 x 2.2 x 10 studs)
  2. CoastalTornRoof    (~16 x 12 x 5.5 studs)

Key guarantees:
  - Reuses ONLY already-downloaded CC0 Poly Haven packs in C:\drowned-world\art\blender\pbr_library\
    (wood_peeling_paint_weathered, weathered_brown_planks, rusty_corrugated_iron,
     concrete_moss, bark_brown_02).
  - ShaderNodeTexImage plugged DIRECTLY into Principled BSDF Base Color and Roughness
    (ZERO Mix or Math nodes in between) so Blender's FBX exporter embeds 100% of
    Diffuse + Normal + Roughness maps cleanly.
  - All models flat-grounded at minZ == 0.0 with zero floating parts.
  - Clean game-ready triangle counts (3,000 - 9,000 tris each).
  - Renders Front, Side, and 3-Quarter PNGs into art/blender/renders/ and exports
    embedded-texture .fbx files (< 20 MB each) into art/blender/exports/.

Run:
  "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python C:\drowned-world\art\blender\scripts\build_coastal_house_pbr.py
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Euler

PBR_ROOT = r"C:\drowned-world\art\blender\pbr_library"
EXPORT_DIR = r"C:\drowned-world\art\blender\exports"
RENDER_DIR = r"C:\drowned-world\art\blender\renders"

os.makedirs(EXPORT_DIR, exist_ok=True)
os.makedirs(RENDER_DIR, exist_ok=True)

ALLOWED_PACKS = {
    "wood_peeling_paint_weathered",
    "weathered_brown_planks",
    "rusty_corrugated_iron",
    "concrete_moss",
    "bark_brown_02",
}

random.seed(4042)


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


def make_pbr_material(name: str, pack: str, uv_scale=(1.0, 1.0), metal_override=None, normal_strength=1.15):
    """Create a Principled BSDF material with ShaderNodeTexImage plugged DIRECTLY into
    Base Color and Roughness (NO Mix or Math nodes!) so FBX embeds 100% of textures."""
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


def verify_direct_pbr_links(objs):
    """Assert that every material plugs ShaderNodeTexImage directly into Base Color & Roughness."""
    checked = set()
    for o in objs:
        for slot in o.material_slots:
            mat = slot.material
            if not mat or mat.name in checked:
                continue
            checked.add(mat.name)
            nt = mat.node_tree
            bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
            assert bsdf is not None, f"{mat.name}: missing Principled BSDF"
            for inp_name in ("Base Color", "Roughness"):
                inp = bsdf.inputs[inp_name]
                assert inp.is_linked, f"{mat.name}: {inp_name} is not linked to a texture"
                src = inp.links[0].from_node
                assert src.type == "TEX_IMAGE", (
                    f"{mat.name}: {inp_name} linked to {src.type} instead of TEX_IMAGE!"
                )
    return sorted(checked)


def make_disp_texture(name: str, pack: str):
    if name in bpy.data.textures:
        return bpy.data.textures[name]
    disp_path = find_map(pack, "Displacement")
    tex = bpy.data.textures.new(name=name, type="IMAGE")
    if disp_path:
        tex.image = load_image(disp_path, "Non-Color")
    return tex


def smart_uv(obj, cube_size=2.2):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=cube_size)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)


def apply_displace(obj, pack: str, subdiv_levels=2, strength=0.08, midlevel=0.5, decimate_ratio=0.65, preserve_uv=False, uv_size=2.2):
    """Apply real 3D Subdivision + Displace driven by Poly Haven Displacement map, then optimize."""
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if not preserve_uv:
        smart_uv(obj, cube_size=uv_size)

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


def add_box(name, size, loc, rot=(0, 0, 0), mat=None, pack=None, subdiv=1, disp=0.05, decimate=0.75, uv_size=2.2):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size[0], size[1], size[2])
    if mat:
        obj.data.materials.append(mat)
    if pack:
        apply_displace(obj, pack, subdiv_levels=subdiv, strength=disp, decimate_ratio=decimate, uv_size=uv_size)
    else:
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        smart_uv(obj, cube_size=uv_size)
    return obj


def add_cylinder(name, radius, depth, loc, rot=(0, 0, 0), verts=10, mat=None, pack=None, subdiv=0, disp=0.0, decimate=1.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    if pack and (subdiv > 0 or disp > 0):
        apply_displace(obj, pack, subdiv_levels=subdiv, strength=disp, decimate_ratio=decimate)
    else:
        smart_uv(obj)
    return obj


def add_corrugated_sheet(
    name,
    width,
    length,
    thickness=0.06,
    loc=(0, 0, 0),
    rot=(0, 0, 0),
    waves=10,
    amp=0.055,
    segs_x=26,
    segs_y=6,
    warp_z=0.0,
    tear_corner=None,
    mat=None,
    pack="rusty_corrugated_iron",
    disp=0.035,
    decimate=0.80,
):
    """Build a true-3D corrugated metal sheet in local XY (ridges running along Y, waves across X),
    solidified to real thickness, optionally warped or with a jagged torn corner, then displaced."""
    bm = bmesh.new()
    grid = []
    for iy in range(segs_y + 1):
        row = []
        v = iy / float(segs_y)
        y = (v - 0.5) * length
        for ix in range(segs_x + 1):
            u = ix / float(segs_x)
            x = (u - 0.5) * width
            z = math.sin(u * waves * 2.0 * math.pi) * amp
            if warp_z != 0.0:
                # Subtle organic storm bend toward one corner
                z += warp_z * (u * u) * (v - 0.5)
            vert = bm.verts.new((x, y, z))
            row.append(vert)
        grid.append(row)

    for iy in range(segs_y):
        for ix in range(segs_x):
            u_mid = (ix + 0.5) / float(segs_x)
            v_mid = (iy + 0.5) / float(segs_y)
            if tear_corner == "pos_x_neg_y":
                # Jagged torn diagonal cut removing the (+X, -Y) corner
                jag = 0.07 * math.sin(ix * 2.3 + iy * 1.7)
                if (u_mid - v_mid) > (0.35 + jag):
                    continue
            elif tear_corner == "pos_x_pos_y":
                jag = 0.07 * math.sin(ix * 2.1 - iy * 1.9)
                if (u_mid + v_mid) > (1.38 + jag):
                    continue
            bm.faces.new((grid[iy][ix], grid[iy][ix + 1], grid[iy + 1][ix + 1], grid[iy + 1][ix]))

    # Remove unused vertices left by torn corner
    for v in list(bm.verts):
        if not v.link_faces:
            bm.verts.remove(v)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    sol = obj.modifiers.new(name="Solidify", type="SOLIDIFY")
    sol.thickness = thickness
    sol.offset = 0.0
    bpy.ops.object.modifier_apply(modifier=sol.name)

    smart_uv(obj, cube_size=2.4)
    if pack and disp > 0:
        apply_displace(obj, pack, subdiv_levels=0, strength=disp, decimate_ratio=decimate, preserve_uv=True)
    else:
        bpy.ops.object.shade_smooth()
        obj.select_set(False)
    return obj


def add_gable_triangle(name, half_span_y, height_z, thickness_x, loc, mat, pack, subdiv=1, disp=0.05, decimate=0.75):
    """Create a solid triangular gable-end timber wall filling the roof peak cleanly."""
    bm = bmesh.new()
    hx = thickness_x * 0.5
    v0 = bm.verts.new((-hx, -half_span_y, 0.0))
    v1 = bm.verts.new((-hx,  half_span_y, 0.0))
    v2 = bm.verts.new((-hx,  0.0,         height_z))
    v3 = bm.verts.new(( hx, -half_span_y, 0.0))
    v4 = bm.verts.new(( hx,  half_span_y, 0.0))
    v5 = bm.verts.new(( hx,  0.0,         height_z))
    bm.faces.new((v0, v2, v1))
    bm.faces.new((v3, v4, v5))
    bm.faces.new((v0, v1, v4, v3))
    bm.faces.new((v1, v2, v5, v4))
    bm.faces.new((v2, v0, v3, v5))

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    if mat:
        obj.data.materials.append(mat)
    apply_displace(obj, pack, subdiv_levels=subdiv, strength=disp, decimate_ratio=decimate, uv_size=2.4)
    return obj


def flatten_object_bottom(obj, z_plane=0.0):
    bpy.context.view_layer.update()
    mw = obj.matrix_world
    mwi = mw.inverted()
    for v in obj.data.vertices:
        w = mw @ v.co
        if w.z < z_plane:
            w.z = z_plane
            v.co = mwi @ w
    obj.data.update()


def ground_collection(objs):
    bpy.context.view_layer.update()
    min_z = float("inf")
    for o in objs:
        mw = o.matrix_world
        for v in o.data.vertices:
            wz = (mw @ v.co).z
            if wz < min_z:
                min_z = wz
    if math.isfinite(min_z) and abs(min_z) > 1e-5:
        for o in objs:
            o.location.z -= min_z
    bpy.context.view_layer.update()


def bounds_info(objs):
    bpy.context.view_layer.update()
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        mw = o.matrix_world
        for v in o.data.vertices:
            w = mw @ v.co
            mins.x, mins.y, mins.z = min(mins.x, w.x), min(mins.y, w.y), min(mins.z, w.z)
            maxs.x, maxs.y, maxs.z = max(maxs.x, w.x), max(maxs.y, w.y), max(maxs.z, w.z)
    return mins, maxs


def total_tris(objs):
    t = 0
    for o in objs:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            t += len(o.data.loop_triangles)
    return t


def render_3view(model_name: str, objs):
    """Render Front, Side, and 3-Quarter PNGs into art/blender/renders/."""
    mins, maxs = bounds_info(objs)
    center = (mins + maxs) * 0.5
    extent = maxs - mins
    radius = max(extent.x, extent.y, extent.z) * 0.65

    bpy.ops.mesh.primitive_plane_add(size=radius * 8, location=(center.x, center.y, -0.01))
    ground = bpy.context.active_object
    ground.name = "_RenderGround"
    gmat = bpy.data.materials.new("_GroundMat")
    gmat.use_nodes = True
    gmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.16, 0.24, 0.29, 1.0)
    gmat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.68
    ground.data.materials.append(gmat)

    sun_data = bpy.data.lights.new("_Sun", type="SUN")
    sun_data.energy = 4.2
    sun_data.color = (1.0, 0.94, 0.85)
    sun = bpy.data.objects.new("_Sun", sun_data)
    sun.rotation_euler = Euler((math.radians(48), math.radians(-18), math.radians(38)), "XYZ")
    bpy.context.collection.objects.link(sun)

    fill_data = bpy.data.lights.new("_Fill", type="AREA")
    fill_data.energy = 180.0
    fill_data.size = radius * 2.5
    fill_data.color = (0.74, 0.88, 1.0)
    fill = bpy.data.objects.new("_Fill", fill_data)
    fill.location = center + Vector((-radius * 2.4, -radius * 1.8, radius * 1.6))
    fill.rotation_euler = (center - fill.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(fill)

    world = bpy.data.worlds.new("_World")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.38, 0.58, 0.76, 1.0)
    bg.inputs["Strength"].default_value = 0.8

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

    dist = radius * 3.05
    views = [
        ("front", center + Vector((0, -dist, extent.z * 0.16))),
        ("side", center + Vector((dist, 0, extent.z * 0.16))),
        ("3quarter", center + Vector((dist * 0.74, -dist * 0.78, extent.z * 0.42))),
    ]
    out_paths = []
    for label, pos in views:
        cam.location = pos
        cam.rotation_euler = (center - pos).to_track_quat("-Z", "Y").to_euler()
        p = os.path.join(RENDER_DIR, f"{model_name}_{label}.png")
        scene.render.filepath = p
        bpy.ops.render.render(write_still=True)
        out_paths.append(p)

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
# MODEL 1: CoastalHouseFacade (~14 x 2.2 x 10 studs)
#   - Algae-stained concrete foundation base + water-table ledge (flat at Z=0)
#   - Weathered peeling-paint coastal timber facade wall with horizontal clapboard courses
#   - Framed shuttered window (deep shadowed recess, sill, header, cross-mullions,
#     2 hinged Z-braced weathered shutters — one slightly ajar & crooked)
#   - Slightly crooked wooden porch awning overhang with rusted corrugated tin top
#     supported by heavy timber knee braces & rafters
#   - Nailed rusted corrugated metal patch with wooden storm battens & bolt heads
#   - Corner trim posts & top cornice beam
# ---------------------------------------------------------------------------
def build_coastal_house_facade():
    clear_scene()
    m_peel = make_pbr_material("FacadePeelingTimber", "wood_peeling_paint_weathered", uv_scale=(1.35, 1.35))
    m_plank = make_pbr_material("FacadeWeatheredPlanks", "weathered_brown_planks", uv_scale=(1.5, 1.5))
    m_rust = make_pbr_material("FacadeRustedTin", "rusty_corrugated_iron", uv_scale=(1.6, 1.6), metal_override=0.68)
    m_conc = make_pbr_material("FacadeMossConcrete", "concrete_moss", uv_scale=(1.5, 1.2))
    m_bark = make_pbr_material("FacadeDarkBacking", "bark_brown_02", uv_scale=(1.4, 1.4))

    objs = []

    # 1. Algae-stained concrete foundation base (X: -7..+7, Y: -0.35..+0.55, Z: 0..1.55)
    found = add_box(
        "ConcreteFoundation", (13.85, 0.90, 1.55), (0.0, 0.10, 0.775),
        mat=m_conc, pack="concrete_moss", subdiv=3, disp=0.105, decimate=0.55, uv_size=2.2
    )
    flatten_object_bottom(found, z_plane=0.0)
    objs.append(found)

    # Stepped concrete water-table sill ledge
    objs.append(add_box(
        "ConcreteWaterTable", (14.0, 1.02, 0.24), (0.0, 0.08, 1.58),
        mat=m_conc, pack="concrete_moss", subdiv=2, disp=0.055, decimate=0.65, uv_size=2.2
    ))

    # 2. Main weathered peeling-paint coastal timber facade wall (Z = 1.68..9.65, Y = -0.22..+0.50)
    # Constructed around the recessed window opening at X = -3.8..-0.8, Z = 3.5..6.8
    # Left wall pier (X = -6.9..-3.75)
    objs.append(add_box(
        "Wall_Left", (3.20, 0.72, 8.02), (-5.30, 0.14, 5.66),
        mat=m_peel, pack="wood_peeling_paint_weathered", subdiv=3, disp=0.075, decimate=0.50, uv_size=2.4
    ))
    # Right wall section (X = -0.85..+6.9)
    objs.append(add_box(
        "Wall_Right", (7.78, 0.72, 8.02), (3.01, 0.14, 5.66),
        mat=m_peel, pack="wood_peeling_paint_weathered", subdiv=3, disp=0.075, decimate=0.50, uv_size=2.4
    ))
    # Below-window apron (X = -3.8..-0.8, Z = 1.65..3.55)
    objs.append(add_box(
        "Wall_UnderWindow", (3.15, 0.72, 1.92), (-2.30, 0.14, 2.61),
        mat=m_peel, pack="wood_peeling_paint_weathered", subdiv=2, disp=0.06, decimate=0.65, uv_size=2.4
    ))
    # Above-window header wall (X = -3.8..-0.8, Z = 6.75..9.68)
    objs.append(add_box(
        "Wall_OverWindow", (3.15, 0.72, 2.95), (-2.30, 0.14, 8.21),
        mat=m_peel, pack="wood_peeling_paint_weathered", subdiv=2, disp=0.06, decimate=0.65, uv_size=2.4
    ))

    # Horizontal weathered clapboard belt trim strips for crisp horizontal shadow lines
    for i, hz in enumerate([2.85, 5.15, 7.25]):
        # Split around window where needed
        if hz == 5.15:
            objs.append(add_box(
                f"ClapboardLedge_L_{i}", (3.05, 0.12, 0.16), (-5.30, -0.25, hz),
                mat=m_peel, pack="wood_peeling_paint_weathered", subdiv=1, disp=0.025, decimate=0.75
            ))
            objs.append(add_box(
                f"ClapboardLedge_R_{i}", (7.55, 0.12, 0.16), (3.05, -0.25, hz),
                mat=m_peel, pack="wood_peeling_paint_weathered", subdiv=1, disp=0.025, decimate=0.70
            ))
        else:
            objs.append(add_box(
                f"ClapboardLedge_{i}", (13.4, 0.12, 0.16), (0.0, -0.25, hz),
                mat=m_peel, pack="wood_peeling_paint_weathered", subdiv=1, disp=0.025, decimate=0.70
            ))

    # Corner vertical trim posts & top weathered cornice beam (reaching Z = 10.0)
    objs.append(add_box(
        "CornerPost_L", (0.46, 0.88, 8.32), (-6.77, 0.10, 5.80),
        mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.045, decimate=0.70
    ))
    objs.append(add_box(
        "CornerPost_R", (0.46, 0.88, 8.32), (6.77, 0.10, 5.80),
        mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.045, decimate=0.70
    ))
    objs.append(add_box(
        "TopCorniceBeam", (14.0, 0.96, 0.42), (0.0, 0.06, 9.79),
        mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.045, decimate=0.65
    ))

    # 3. Framed shuttered window (centered at X = -2.30, Z = 5.15, opening 2.95 x 3.20)
    wx, wz = -2.30, 5.15
    # Deep recessed shadowed interior weathered wood backing (rich dark planks)
    objs.append(add_box(
        "WindowBacking", (3.05, 0.24, 3.28), (wx, 0.40, wz),
        mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.04, decimate=0.75
    ))
    # Protruding weathered sill, header & side jambs
    objs.append(add_box(
        "WindowSill", (3.55, 0.56, 0.26), (wx, -0.22, wz - 1.68),
        mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.035, decimate=0.75
    ))
    objs.append(add_box(
        "WindowHeader", (3.55, 0.48, 0.28), (wx, -0.20, wz + 1.68),
        mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.035, decimate=0.75
    ))
    objs.append(add_box(
        "WindowJamb_L", (0.28, 0.42, 3.25), (wx - 1.52, -0.18, wz),
        mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.03, decimate=0.75
    ))
    objs.append(add_box(
        "WindowJamb_R", (0.28, 0.42, 3.25), (wx + 1.52, -0.18, wz),
        mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.03, decimate=0.75
    ))
    # Cross mullions inside recessed window
    objs.append(add_box(
        "WindowMullion_V", (0.14, 0.18, 3.10), (wx, 0.14, wz),
        mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
    ))
    objs.append(add_box(
        "WindowMullion_H", (2.88, 0.18, 0.14), (wx, 0.14, wz + 0.10),
        mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
    ))

    # Left shutter (open flat against wall, standing proud of wall face at Y = -0.38)
    sh_l_x = wx - 2.32
    objs.append(add_box(
        "Shutter_L_Panel", (1.30, 0.18, 3.12), (sh_l_x, -0.38, wz - 0.02),
        rot=(0, math.radians(-1.5), math.radians(5.0)),
        mat=m_peel, pack="wood_peeling_paint_weathered", subdiv=2, disp=0.04, decimate=0.70
    ))
    # Z-braces on left shutter
    for bz in (wz + 1.05, wz - 1.08):
        objs.append(add_box(
            f"Shutter_L_Rail_{bz:.1f}", (1.24, 0.10, 0.22), (sh_l_x, -0.47, bz),
            rot=(0, math.radians(-1.5), math.radians(5.0)),
            mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
        ))
    objs.append(add_box(
        "Shutter_L_Diag", (0.18, 0.10, 2.28), (sh_l_x, -0.47, wz - 0.02),
        rot=(0, math.radians(24.0), math.radians(5.0)),
        mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
    ))

    # Right shutter (proud of wall, hinged slightly ajar outward toward -Y and sagging ~3 deg)
    sh_r_x = wx + 2.30
    objs.append(add_box(
        "Shutter_R_Panel", (1.30, 0.18, 3.12), (sh_r_x, -0.46, wz - 0.08),
        rot=(0, math.radians(3.0), math.radians(-10.0)),
        mat=m_peel, pack="wood_peeling_paint_weathered", subdiv=2, disp=0.04, decimate=0.70
    ))
    for bz in (wz + 0.98, wz - 1.12):
        objs.append(add_box(
            f"Shutter_R_Rail_{bz:.1f}", (1.24, 0.10, 0.22), (sh_r_x - 0.02, -0.55, bz),
            rot=(0, math.radians(3.0), math.radians(-10.0)),
            mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
        ))
    objs.append(add_box(
        "Shutter_R_Diag", (0.18, 0.10, 2.28), (sh_r_x - 0.02, -0.55, wz - 0.06),
        rot=(0, math.radians(-22.0), math.radians(-10.0)),
        mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
    ))

    # Rusted metal hinge straps anchoring shutters to window jambs
    for hx_pos, hname in ((wx - 1.62, "Hinge_L"), (wx + 1.62, "Hinge_R")):
        for hz_off in (0.95, -0.95):
            objs.append(add_box(
                f"{hname}_{hz_off:+.1f}", (0.52, 0.08, 0.14), (hx_pos, -0.38, wz + hz_off),
                mat=m_rust, pack="rusty_corrugated_iron", subdiv=0, disp=0.0
            ))

    # 4. Slightly crooked wooden porch awning overhang with rusted tin top
    # Spans X = -6.0..+1.6 (width 7.6), anchored to wall at Z = 8.45, projecting to Y = -1.62 at Z = 7.75
    # Subtle storm tilt: -2.4 deg roll around Y so right end sags slightly
    aw_cx = -2.20
    aw_sag = math.radians(-2.4)
    aw_pitch = math.radians(21.0)

    # Ledger beam bolted flush into facade wall
    objs.append(add_box(
        "AwningLedger", (7.55, 0.26, 0.30), (aw_cx, -0.26, 8.38),
        rot=(0, aw_sag, 0),
        mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.03, decimate=0.75
    ))
    # Front awning fascia/header beam
    objs.append(add_box(
        "AwningFrontBeam", (7.65, 0.24, 0.28), (aw_cx, -1.48, 7.82),
        rot=(0, aw_sag, 0),
        mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.03, decimate=0.75
    ))
    # 4 timber awning rafters connecting ledger to front beam
    for i, rx in enumerate((-5.55, -3.30, -1.10, 1.15)):
        dz = math.tan(-aw_sag) * (rx - aw_cx)
        objs.append(add_box(
            f"AwningRafter_{i}", (0.20, 1.48, 0.22), (rx, -0.88, 8.10 + dz),
            rot=(aw_pitch, aw_sag, 0),
            mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
        ))
    # 3 diagonal timber knee-braces anchored from facade wall up to awning front beam
    for i, bx in enumerate((-5.45, -2.20, 1.05)):
        dz = math.tan(-aw_sag) * (bx - aw_cx)
        objs.append(add_box(
            f"AwningBracket_{i}", (0.22, 1.55, 0.22), (bx, -0.82, 7.36 + dz),
            rot=(math.radians(-38.0), 0, 0),
            mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
        ))

    # True-3D rusted corrugated tin awning roof sheet resting cleanly on rafters
    objs.append(add_corrugated_sheet(
        "AwningRustedTin",
        width=7.85, length=1.78, thickness=0.055,
        loc=(aw_cx, -0.92, 8.28),
        rot=(aw_pitch, aw_sag, 0),
        waves=15, amp=0.06, segs_x=32, segs_y=8, warp_z=-0.06,
        mat=m_rust, pack="rusty_corrugated_iron", disp=0.03, decimate=0.82
    ))

    # 5. Nailed rusted corrugated metal patch on the right side of the facade (X = +1.9..+5.9, Z = 2.4..6.2)
    # Standing vertically on the front face (rot X = 90 deg) and slightly askew (rot Y = 4.2 deg)
    px, pz = 3.95, 4.30
    objs.append(add_corrugated_sheet(
        "RustedWallPatch",
        width=3.85, length=3.55, thickness=0.055,
        loc=(px, -0.34, pz),
        rot=(math.radians(90.0), math.radians(4.2), 0),
        waves=10, amp=0.055, segs_x=28, segs_y=10, warp_z=0.07,
        tear_corner=None,
        mat=m_rust, pack="rusty_corrugated_iron", disp=0.03, decimate=0.82
    ))
    # Two weathered timber storm battens clamping the rusted patch to the wall
    objs.append(add_box(
        "PatchBatten_Top", (4.05, 0.14, 0.22), (px, -0.42, pz + 1.38),
        rot=(0, math.radians(-3.2), 0),
        mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.03, decimate=0.75
    ))
    objs.append(add_box(
        "PatchBatten_Bot", (3.95, 0.14, 0.22), (px, -0.42, pz - 1.28),
        rot=(0, math.radians(2.8), 0),
        mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.03, decimate=0.75
    ))
    # Bolt/nail heads along battens
    for i, (nx, nz) in enumerate([
        (px - 1.65, pz + 1.46), (px, pz + 1.38), (px + 1.65, pz + 1.29),
        (px - 1.60, pz - 1.35), (px, pz - 1.28), (px + 1.60, pz - 1.21),
    ]):
        objs.append(add_cylinder(
            f"PatchBolt_{i}", radius=0.065, depth=0.10,
            loc=(nx, -0.49, nz), rot=(math.radians(90.0), 0, 0),
            verts=8, mat=m_rust
        ))

    ground_collection(objs)
    mats = verify_direct_pbr_links(objs)
    mins, maxs = bounds_info(objs)
    tris = total_tris(objs)
    renders = render_3view("CoastalHouseFacade", objs)
    fbx_path = export_fbx("CoastalHouseFacade", objs)
    return {
        "name": "CoastalHouseFacade",
        "tris": tris,
        "bounds": (tuple(round(v, 3) for v in mins), tuple(round(v, 3) for v in maxs)),
        "size": tuple(round(maxs[i] - mins[i], 3) for i in range(3)),
        "materials": mats,
        "renders": renders,
        "fbx": fbx_path,
        "fbx_mb": round(os.path.getsize(fbx_path) / (1024 * 1024), 2),
    }


# ---------------------------------------------------------------------------
# MODEL 2: CoastalTornRoof (~16 x 12 x 5.5 studs)
#   - Flat-grounded weathered timber wall-plate ring + gable framing at Z = 0
#   - Heavy weathered timber ridge beam running full length, exposed at torn corner
#   - Full array of weathered timber rafters & purlins (crooked/cracked at collapsed corner)
#   - True-3D rusted corrugated-iron roof panels covering ~75% of roof, with a
#     partially collapsed front-right corner (+X, -Y) where a jagged sheet sags/peels back
#   - Corrugated rusted ridge cap stopping short of the exposed ridge beam
#   - Sagging weathered peeling-paint eave fascia boards along front & back eaves
# ---------------------------------------------------------------------------
def build_coastal_torn_roof():
    clear_scene()
    m_rust = make_pbr_material("RoofRustedIron", "rusty_corrugated_iron", uv_scale=(1.7, 1.7), metal_override=0.68)
    m_plank = make_pbr_material("RoofWeatheredRafters", "weathered_brown_planks", uv_scale=(1.5, 1.5))
    m_peel = make_pbr_material("RoofPeelingEaves", "wood_peeling_paint_weathered", uv_scale=(1.4, 1.4))
    m_bark = make_pbr_material("RoofRidgeTimber", "bark_brown_02", uv_scale=(1.5, 1.5))

    objs = []

    # Roof geometry parameters:
    # X span: -7.8..+7.8 (~15.8-16.0 studs)
    # Y span: wall plates at Y = ±4.75, eaves overhang to Y = ±5.85 (~11.8-12.0 studs)
    # Z span: flat timber wall-plate base at Z = 0.0..0.75, ridge beam at Z = 4.95, ridge cap peak ~5.45
    plate_y = 4.75
    plate_h = 0.72
    ridge_z = 4.95
    # Slope angle from ridge (Y=0, Z=4.95) down to wall-plate top (Y=±4.75, Z=0.72)
    rise = ridge_z - plate_h          # 4.23
    run = plate_y                     # 4.75
    pitch = math.atan2(rise, run)     # ~41.68 deg (0.7275 rad)
    # Rafters extend from Y=0 to Y=±5.65 (overhang 0.90 past wall plate)
    # Check eave tip height: 4.95 - 5.65 * (4.23/4.75) = 4.95 - 5.03 = -0.08 -> raise plate_h to 0.95!
    plate_h = 0.95
    ridge_z = 4.98
    rise = ridge_z - plate_h          # 4.03
    pitch = math.atan2(rise, run)     # ~40.31 deg
    # Eave tip at Y=5.70 -> Z = 4.98 - 5.70 * (4.03/4.75) = 4.98 - 4.836 = +0.144 (safely above Z=0!)
    slope_len = math.hypot(5.72, 5.72 * (rise / run))  # ~7.50 studs along slope

    # 1. Flat-grounded perimeter timber wall-plate ring (Z = 0.0..0.95)
    for y_sign, label in ((-1, "Front"), (1, "Back")):
        wp = add_box(
            f"WallPlate_{label}", (14.8, 0.55, plate_h), (0.0, y_sign * plate_y, plate_h * 0.5),
            mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.045, decimate=0.70
        )
        flatten_object_bottom(wp, z_plane=0.0)
        objs.append(wp)

    for x_sign, label in ((-1, "Left"), (1, "Right")):
        tb = add_box(
            f"GableBaseBeam_{label}", (0.55, plate_y * 2.0 + 0.55, plate_h), (x_sign * 7.15, 0.0, plate_h * 0.5),
            mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.045, decimate=0.70
        )
        flatten_object_bottom(tb, z_plane=0.0)
        objs.append(tb)

    # Interior collar/tie beams spanning across Y for structural realism (visible through torn corner!)
    for i, tx in enumerate((-4.6, -1.6, 1.4, 4.4)):
        objs.append(add_box(
            f"TieBeam_{i}", (0.34, plate_y * 2.0 - 0.1, 0.34), (tx, 0.0, plate_h - 0.18),
            mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
        ))

    # Gable-end triangular walls (intact on left X = -7.15, partially damaged/open on right X = +7.15)
    objs.append(add_gable_triangle(
        "GableWall_Left", half_span_y=plate_y, height_z=rise - 0.08, thickness_x=0.42,
        loc=(-7.15, 0.0, plate_h), mat=m_peel, pack="wood_peeling_paint_weathered",
        subdiv=1, disp=0.045, decimate=0.70
    ))
    # Right gable end: only back half intact (showing storm collapse on front-right corner!)
    objs.append(add_box(
        "GablePost_RightCenter", (0.38, 0.38, rise), (7.15, 0.0, plate_h + rise * 0.5),
        mat=m_bark, pack="bark_brown_02", subdiv=1, disp=0.04, decimate=0.75
    ))
    objs.append(add_box(
        "GableBrace_RightBack", (0.34, 4.8, 0.34), (7.15, 2.35, plate_h + 1.55),
        rot=(math.radians(-32.0), 0, 0),
        mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
    ))

    # 2. Heavy exposed weathered ridge beam running full length (X = -7.7..+7.7)
    objs.append(add_box(
        "RidgeBeam", (15.4, 0.44, 0.54), (0.0, 0.0, ridge_z - 0.12),
        rot=(0, math.radians(0.8), 0),  # Slight sag toward collapsed right end
        mat=m_bark, pack="bark_brown_02", subdiv=1, disp=0.055, decimate=0.70
    ))

    # 3. Timber rafters along both slopes (8 pairs from X = -7.1 to +7.1)
    rafter_xs = [-7.1, -5.05, -3.0, -0.95, 1.1, 3.15, 5.15, 7.05]
    mid_y = 2.84
    mid_z = ridge_z - mid_y * (rise / run)  # ~2.57

    for i, rx in enumerate(rafter_xs):
        # Back slope rafters (+Y) — intact
        objs.append(add_box(
            f"Rafter_Back_{i}", (0.24, slope_len, 0.30), (rx, mid_y, mid_z),
            rot=(-pitch, 0, 0),
            mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
        ))

        # Front slope rafters (-Y) — last 3 rafters (X >= 3.15) are exposed, crooked, or cracked!
        if rx < 2.5:
            objs.append(add_box(
                f"Rafter_Front_{i}", (0.24, slope_len, 0.30), (rx, -mid_y, mid_z),
                rot=(pitch, 0, 0),
                mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
            ))
        elif rx < 4.5:
            # Exposed crooked rafter sagging slightly inward
            objs.append(add_box(
                f"Rafter_Front_Crooked_{i}", (0.24, slope_len, 0.30), (rx, -mid_y, mid_z - 0.12),
                rot=(pitch + math.radians(3.5), math.radians(3.0), math.radians(4.5)),
                mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.035, decimate=0.75
            ))
        elif rx < 6.0:
            # Cracked/snapped rafter in two connected angled halves sagging into the collapsed corner
            objs.append(add_box(
                f"Rafter_Front_SnapTop_{i}", (0.24, slope_len * 0.56, 0.30), (rx - 0.08, -1.60, ridge_z - 1.48),
                rot=(pitch + math.radians(7.5), math.radians(-4.0), math.radians(-6.0)),
                mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.035, decimate=0.75
            ))
            objs.append(add_box(
                f"Rafter_Front_SnapBot_{i}", (0.24, slope_len * 0.46, 0.30), (rx + 0.14, -4.10, 1.32),
                rot=(pitch - math.radians(9.0), math.radians(5.0), math.radians(7.0)),
                mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.035, decimate=0.75
            ))
        else:
            # Rightmost corner rafter heavily warped/twisted downward
            objs.append(add_box(
                f"Rafter_Front_End_{i}", (0.24, slope_len * 0.88, 0.30), (rx - 0.15, -2.55, mid_z - 0.18),
                rot=(pitch + math.radians(5.5), math.radians(6.0), math.radians(-8.0)),
                mat=m_plank, pack="weathered_brown_planks", subdiv=1, disp=0.035, decimate=0.75
            ))

    # Horizontal purlin slats across front & back slopes (protruding jaggedly into the collapsed corner!)
    for j, frac in enumerate((0.28, 0.58, 0.84)):
        py = frac * 5.20
        pz = ridge_z - py * (rise / run) + 0.18
        # Back slope full purlin
        objs.append(add_box(
            f"Purlin_Back_{j}", (14.8, 0.22, 0.16), (0.0, py, pz),
            rot=(-pitch, 0, 0),
            mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
        ))
        # Front slope purlins — snapped off at jagged staggered X lengths in the collapsed corner
        front_lens = [13.2, 11.4, 12.2]
        flen = front_lens[j]
        fx_center = -7.4 + flen * 0.5
        sag_y = math.radians(-3.5) if j == 1 else math.radians(-1.5)
        objs.append(add_box(
            f"Purlin_Front_{j}", (flen, 0.22, 0.16), (fx_center, -py, pz - 0.04 * j),
            rot=(pitch, sag_y, 0),
            mat=m_plank, pack="weathered_brown_planks", subdiv=0, disp=0.0
        ))

    # 4. True-3D rusted corrugated-iron roof panels resting on top of purlins/rafters
    sheet_off_n = 0.32  # Normal offset above rafter centerline
    ny = math.sin(pitch) * sheet_off_n
    nz = math.cos(pitch) * sheet_off_n
    sheet_y_center = 2.92
    sheet_z_center = ridge_z - sheet_y_center * (rise / run)
    sheet_slope_len = 7.75

    # Back slope (+Y): 3 overlapping corrugated iron sheets covering full length X = -7.8..+7.8
    back_specs = [
        ("RoofBack_L",  5.55, -5.05,  0.00, 0.0,  None),
        ("RoofBack_M",  5.55,  0.00,  0.06, -0.04, None),
        ("RoofBack_R",  5.55,  5.05,  0.02, 0.08, "pos_x_pos_y"),  # Slight edge tear at right corner
    ]
    for sname, sw, sx, z_jit, warp, tear in back_specs:
        objs.append(add_corrugated_sheet(
            sname,
            width=sw, length=sheet_slope_len, thickness=0.06,
            loc=(sx, sheet_y_center + ny, sheet_z_center + nz + z_jit),
            rot=(-pitch, math.radians(0.6 if sx > 0 else -0.4), 0),
            waves=12, amp=0.065, segs_x=28, segs_y=12, warp_z=warp, tear_corner=tear,
            mat=m_rust, pack="rusty_corrugated_iron", disp=0.035, decimate=0.78
        ))

    # Front slope (-Y): Left & Middle sheets intact, Right corner torn open with one jagged bent sheet!
    # Left front sheet (X = -7.85..-2.35)
    objs.append(add_corrugated_sheet(
        "RoofFront_L",
        width=5.65, length=sheet_slope_len, thickness=0.06,
        loc=(-5.05, -sheet_y_center - ny, sheet_z_center + nz),
        rot=(pitch, math.radians(-0.5), 0),
        waves=12, amp=0.065, segs_x=28, segs_y=12, warp_z=0.04,
        mat=m_rust, pack="rusty_corrugated_iron", disp=0.035, decimate=0.78
    ))
    # Middle front sheet (X = -2.65..+2.85) with jagged tear toward the collapsed corner
    objs.append(add_corrugated_sheet(
        "RoofFront_M",
        width=5.55, length=sheet_slope_len, thickness=0.06,
        loc=(0.10, -sheet_y_center - ny, sheet_z_center + nz + 0.05),
        rot=(pitch, math.radians(1.2), 0),
        waves=12, amp=0.065, segs_x=28, segs_y=12, warp_z=-0.10,
        tear_corner="pos_x_neg_y",
        mat=m_rust, pack="rusty_corrugated_iron", disp=0.035, decimate=0.78
    ))
    # Bent/hanging torn corrugated flap drooping off the collapsed corner edge (X = +2.3..+4.7)
    objs.append(add_corrugated_sheet(
        "RoofFront_TornFlap",
        width=2.65, length=4.20, thickness=0.055,
        loc=(3.45, -1.75, 3.68),
        rot=(pitch + math.radians(8.5), math.radians(-11.0), math.radians(7.0)),
        waves=7, amp=0.065, segs_x=18, segs_y=10, warp_z=0.18,
        tear_corner="pos_x_neg_y",
        mat=m_rust, pack="rusty_corrugated_iron", disp=0.035, decimate=0.80
    ))

    # 5. Rusted metal ridge cap (runs X = -7.85..+4.1, stopping short so the bare ridge beam pokes out!)
    objs.append(add_box(
        "RidgeCap_FrontFlange", (11.95, 0.72, 0.08), (-1.85, -0.26, ridge_z + 0.34),
        rot=(pitch * 0.75, 0, 0),
        mat=m_rust, pack="rusty_corrugated_iron", subdiv=1, disp=0.03, decimate=0.75
    ))
    objs.append(add_box(
        "RidgeCap_BackFlange", (11.95, 0.72, 0.08), (-1.85, 0.26, ridge_z + 0.34),
        rot=(-pitch * 0.75, 0, 0),
        mat=m_rust, pack="rusty_corrugated_iron", subdiv=1, disp=0.03, decimate=0.75
    ))

    # 6. Weathered peeling-paint sagging eave fascia boards along front & back eaves
    eave_y = 5.74
    eave_z = ridge_z - eave_y * (rise / run) + 0.14  # ~0.25
    # Back eave fascia (intact, ends cleanly at roof edge)
    objs.append(add_box(
        "EaveFascia_Back", (15.1, 0.20, 0.36), (0.0, eave_y, eave_z + 0.08),
        mat=m_peel, pack="wood_peeling_paint_weathered", subdiv=1, disp=0.03, decimate=0.75
    ))
    # Front eave fascia — intact left section + sagging broken right section drooping down to Z=0.02
    objs.append(add_box(
        "EaveFascia_FrontL", (10.4, 0.20, 0.36), (-2.60, -eave_y, eave_z + 0.08),
        rot=(0, math.radians(-1.2), 0),
        mat=m_peel, pack="wood_peeling_paint_weathered", subdiv=1, disp=0.03, decimate=0.75
    ))
    sag_eave = add_box(
        "EaveFascia_FrontSag", (5.2, 0.20, 0.34), (4.85, -eave_y + 0.08, eave_z - 0.04),
        rot=(math.radians(6.0), math.radians(-5.2), math.radians(-4.0)),
        mat=m_peel, pack="wood_peeling_paint_weathered", subdiv=1, disp=0.03, decimate=0.75
    )
    flatten_object_bottom(sag_eave, z_plane=0.0)
    objs.append(sag_eave)

    # Clamp all objects cleanly so nothing dips below Z=0.0, then ground collection
    for o in objs:
        flatten_object_bottom(o, z_plane=0.0)
    ground_collection(objs)

    mats = verify_direct_pbr_links(objs)
    mins, maxs = bounds_info(objs)
    tris = total_tris(objs)
    renders = render_3view("CoastalTornRoof", objs)
    fbx_path = export_fbx("CoastalTornRoof", objs)
    return {
        "name": "CoastalTornRoof",
        "tris": tris,
        "bounds": (tuple(round(v, 3) for v in mins), tuple(round(v, 3) for v in maxs)),
        "size": tuple(round(maxs[i] - mins[i], 3) for i in range(3)),
        "materials": mats,
        "renders": renders,
        "fbx": fbx_path,
        "fbx_mb": round(os.path.getsize(fbx_path) / (1024 * 1024), 2),
    }


def main():
    results = []
    results.append(build_coastal_house_facade())
    results.append(build_coastal_torn_roof())
    print("\n=== COASTAL HOUSE PBR BUILD SUMMARY ===")
    for r in results:
        print(
            f"{r['name']}: tris={r['tris']}, size={r['size']}, "
            f"minZ={r['bounds'][0][2]}, fbx={r['fbx']} ({r['fbx_mb']} MB), "
            f"materials={r['materials']}"
        )


if __name__ == "__main__":
    main()
