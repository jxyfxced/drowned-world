"""
Headless Blender 5.3.0 — Real CC0 PBR + Displace Modifier Coastal World Kit (Batch 2)
Builds 3 true-3D Displaced PBR coastal models:
  1. BrokenCoastalPier
  2. RustedMarineClutter
  3. StormCoastalPalm

Key guarantees:
  - ShaderNodeTexImage plugged DIRECTLY into Principled BSDF Base Color and Roughness
    (NO Mix or Math nodes in between!) so Blender's FBX exporter embeds 100% of
    Diffuse + Normal + Roughness maps cleanly with zero dropped textures.
  - All models flat-grounded at minZ == 0.0 with zero floating parts or potato rock undersides.
  - Clean game-ready triangle counts (3,000 - 14,000 tris each).
  - Renders Front, Side, and 3-Quarter PNGs into art/blender/renders/ and exports
    embedded-texture .fbx files into art/blender/exports/.

Run:
  "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python C:\drowned-world\art\blender\scripts\build_coastal_pbr_kit_batch2.py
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
FROND_TEX_DIR = os.path.join(PBR_ROOT, "_generated_palm_frond")

os.makedirs(EXPORT_DIR, exist_ok=True)
os.makedirs(RENDER_DIR, exist_ok=True)
os.makedirs(FROND_TEX_DIR, exist_ok=True)

random.seed(2026)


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


def ensure_palm_frond_pbr_maps():
    """Generate a real fibrous organic palm-frond PBR texture set (Diffuse, Normal, Roughness)
    saved as PNGs so ShaderNodeTexImage plugs DIRECTLY into Principled BSDF for 100% FBX embedding."""
    diff_path = os.path.join(FROND_TEX_DIR, "Diffuse.png")
    nor_path = os.path.join(FROND_TEX_DIR, "nor_gl.png")
    rough_path = os.path.join(FROND_TEX_DIR, "Rough.png")
    if os.path.isfile(diff_path) and os.path.isfile(nor_path) and os.path.isfile(rough_path):
        return

    w, h = 256, 256
    diff_px = [0.0] * (w * h * 4)
    nor_px = [0.0] * (w * h * 4)
    rough_px = [0.0] * (w * h * 4)

    for y in range(h):
        v = y / float(h - 1)  # 0 = base, 1 = tip
        for x in range(w):
            u = x / float(w - 1)  # 0..1 across blade width
            idx = (y * w + x) * 4

            # Parallel fibrous leaf veins along v + subtle storm yellowing toward tip & edges
            vein = 0.5 + 0.5 * math.sin(u * math.pi * 26.0 + math.sin(v * 9.0) * 0.6)
            fine = 0.5 + 0.5 * math.sin(u * math.pi * 64.0 + v * 12.0)
            edge_dist = abs(u - 0.5) * 2.0
            weather = max(0.0, (v - 0.55) * 1.4) + max(0.0, (edge_dist - 0.65) * 1.1)
            weather = min(1.0, weather)

            # Organic dark coastal green -> weathered yellow-green / sun-bleached tip
            r = 0.08 + 0.06 * vein + 0.24 * weather + 0.03 * fine
            g = 0.22 + 0.11 * vein + 0.12 * weather + 0.03 * fine
            b = 0.05 + 0.03 * vein + 0.02 * weather

            # Central rib lighter yellow-green
            if edge_dist < 0.09:
                rib_t = 1.0 - (edge_dist / 0.09)
                r = r * (1.0 - rib_t) + 0.28 * rib_t
                g = g * (1.0 - rib_t) + 0.34 * rib_t
                b = b * (1.0 - rib_t) + 0.10 * rib_t

            diff_px[idx + 0] = min(1.0, max(0.0, r))
            diff_px[idx + 1] = min(1.0, max(0.0, g))
            diff_px[idx + 2] = min(1.0, max(0.0, b))
            diff_px[idx + 3] = 1.0

            # Normal map from vein derivative
            dv_du = math.cos(u * math.pi * 26.0 + math.sin(v * 9.0) * 0.6) * 0.35
            nx = 0.5 + dv_du * 0.45
            ny = 0.5 + math.sin(v * 18.0) * 0.06
            nz = 0.92
            nor_px[idx + 0] = min(1.0, max(0.0, nx))
            nor_px[idx + 1] = min(1.0, max(0.0, ny))
            nor_px[idx + 2] = min(1.0, max(0.0, nz))
            nor_px[idx + 3] = 1.0

            # Slightly waxy cuticle in healthy green, rougher at weathered tips
            rough = 0.38 + 0.14 * (1.0 - vein) + 0.30 * weather
            rough = min(0.95, max(0.25, rough))
            rough_px[idx + 0] = rough
            rough_px[idx + 1] = rough
            rough_px[idx + 2] = rough
            rough_px[idx + 3] = 1.0

    def save_img(name, pixels, filepath, colorspace):
        img = bpy.data.images.new(name=name, width=w, height=h, alpha=True)
        img.colorspace_settings.name = colorspace
        img.pixels.foreach_set(pixels)
        img.filepath_raw = filepath
        img.file_format = "PNG"
        img.save()
        bpy.data.images.remove(img)

    save_img("_tmp_frond_diff", diff_px, diff_path, "sRGB")
    save_img("_tmp_frond_nor", nor_px, nor_path, "Non-Color")
    save_img("_tmp_frond_rough", rough_px, rough_path, "Non-Color")


def make_pbr_material(name: str, pack: str, uv_scale=(1.0, 1.0), metal_override=None, normal_strength=1.15):
    """Create a Principled BSDF material with ShaderNodeTexImage plugged DIRECTLY into
    Base Color and Roughness (NO Mix or Math nodes!) so FBX embeds 100% of textures."""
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

    # Direct Base Color link (NO Mix node!)
    diff_path = find_map(pack, "Diffuse")
    if diff_path:
        t_diff = nt.nodes.new("ShaderNodeTexImage")
        t_diff.location = (-260, 260)
        t_diff.image = load_image(diff_path, "sRGB")
        nt.links.new(mapping.outputs["Vector"], t_diff.inputs["Vector"])
        nt.links.new(t_diff.outputs["Color"], bsdf.inputs["Base Color"])

    # Direct Roughness link (NO Math node!)
    rough_path = find_map(pack, "Rough")
    if rough_path:
        t_rough = nt.nodes.new("ShaderNodeTexImage")
        t_rough.location = (-260, 0)
        t_rough.image = load_image(rough_path, "Non-Color")
        nt.links.new(mapping.outputs["Vector"], t_rough.inputs["Vector"])
        nt.links.new(t_rough.outputs["Color"], bsdf.inputs["Roughness"])

    # Direct Metallic link (or scalar override)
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


def smart_uv(obj, cube_size=1.8):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=cube_size)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)


def apply_displace(obj, pack: str, subdiv_levels=2, strength=0.12, midlevel=0.5, decimate_ratio=0.55, preserve_uv=False):
    """Apply real 3D Subdivision + Displace driven by Poly Haven Displacement map, then optimize."""
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if not preserve_uv:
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


def add_box(name, size, loc, rot=(0, 0, 0), mat=None, pack=None, subdiv=2, disp=0.08, decimate=0.6):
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


def add_cylinder(name, radius, depth, loc, rot=(0, 0, 0), verts=14, mat=None, pack=None, subdiv=1, disp=0.07, decimate=0.75):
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


def flatten_object_bottom(obj, z_plane=0.0, cut_fraction=None):
    """Flatten vertices below z_plane (or lower cut_fraction of height) onto a crisp flat base."""
    bpy.context.view_layer.update()
    mw = obj.matrix_world
    mwi = mw.inverted()
    zs = [(mw @ v.co).z for v in obj.data.vertices]
    if not zs:
        return
    min_z, max_z = min(zs), max(zs)
    if cut_fraction is not None:
        cut_z = min_z + (max_z - min_z) * cut_fraction
    else:
        cut_z = z_plane
    for v in obj.data.vertices:
        w = mw @ v.co
        if w.z < cut_z:
            w.z = cut_z
            v.co = mwi @ w
    obj.data.update()


def ground_object(obj, target_z=0.0):
    bpy.context.view_layer.update()
    mw = obj.matrix_world
    min_z = min((mw @ v.co).z for v in obj.data.vertices)
    obj.location.z += (target_z - min_z)
    bpy.context.view_layer.update()


def add_rock(name, scale, loc, rot=(0, 0, 0), mat=None, pack="rock_pitted_mossy", subdiv=2, disp=0.30, decimate=0.55, flatten_base=True, ground_z=None):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    if mat:
        obj.data.materials.append(mat)
    apply_displace(obj, pack, subdiv_levels=subdiv, strength=disp, decimate_ratio=decimate)
    if flatten_base:
        flatten_object_bottom(obj, cut_fraction=0.34)
    if ground_z is not None:
        ground_object(obj, ground_z)
    return obj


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
    fill_data.energy = 160.0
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

    dist = radius * 3.1
    views = [
        ("front", center + Vector((0, -dist, extent.z * 0.18))),
        ("side", center + Vector((dist, 0, extent.z * 0.18))),
        ("3quarter", center + Vector((dist * 0.76, -dist * 0.76, extent.z * 0.40))),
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
# MODEL 1: BrokenCoastalPier
#   - Algae-stained mossy pilings (planted flat at Z=0)
#   - Under-deck stringers & storm cross-bracing
#   - Broken/warped weathered plank deck section with missing/drooping planks
#   - Rusted corrugated metal patch bolted across rotted deck
#   - Weathered timber bollards & mooring cleats
# ---------------------------------------------------------------------------
def build_broken_coastal_pier():
    clear_scene()
    m_moss_piling = make_pbr_material("PierAlgaePiling", "concrete_moss", uv_scale=(1.4, 1.8))
    m_bark = make_pbr_material("PierBarkTimber", "bark_brown_02", uv_scale=(1.4, 1.8))
    m_plank = make_pbr_material("PierWeatheredPlanks", "weathered_brown_planks", uv_scale=(1.6, 1.6))
    m_peel = make_pbr_material("PierPeelingTimber", "wood_peeling_paint_weathered", uv_scale=(1.4, 1.4))
    m_rust = make_pbr_material("PierRustedPatch", "rusty_corrugated_iron", uv_scale=(1.8, 1.8), metal_override=0.68)

    objs = []

    # 6 main structural pilings in 2 rows (tapered algae-stained lower waterline base + continuous rough bark upper shaft)
    piling_coords = [
        (-4.0, -2.0, 3.6, 1.8, -1.5),
        (-4.0,  2.0, 3.7, -1.5, 1.2),
        ( 0.0, -2.0, 3.55, 2.0, 1.0),
        ( 0.0,  2.0, 3.6, -1.8, -1.4),
        ( 3.8, -2.0, 3.35, 3.5, 2.8),
        ( 3.8,  2.0, 3.45, -3.0, -2.5),
    ]
    for i, (px, py, h, tx, ty) in enumerate(piling_coords):
        # Lower algae-stained mossy cone-tapered waterline section (smooth transition, no hard boot step!)
        bpy.ops.mesh.primitive_cone_add(
            vertices=14, radius1=0.33, radius2=0.30, depth=h * 0.50,
            location=(px, py, h * 0.24), rotation=(math.radians(tx), math.radians(ty), 0)
        )
        low = bpy.context.active_object
        low.name = f"PilingMoss_{i}"
        low.data.materials.append(m_moss_piling)
        apply_displace(low, "concrete_moss", subdiv_levels=1, strength=0.065, decimate_ratio=0.65)
        flatten_object_bottom(low, z_plane=0.0)
        objs.append(low)

        # Upper bark-textured weathered piling shaft matching top radius cleanly
        up = add_cylinder(
            f"PilingBark_{i}", radius=0.30, depth=h * 0.58,
            loc=(px + math.sin(math.radians(ty)) * 0.05, py - math.sin(math.radians(tx)) * 0.05, h * 0.72),
            rot=(math.radians(tx), math.radians(ty), 0),
            verts=14, mat=m_bark, pack="bark_brown_02", subdiv=1, disp=0.065, decimate=0.65
        )
        objs.append(up)

    # Snapped/leaning broken piling stub at the collapsed right end + fallen plank leaning onto it
    stub = add_cylinder(
        "PilingBrokenStub", radius=0.30, depth=2.3,
        loc=(5.5, -1.6, 1.05), rot=(math.radians(10), math.radians(14), 0),
        verts=14, mat=m_bark, pack="bark_brown_02", subdiv=1, disp=0.08, decimate=0.65
    )
    flatten_object_bottom(stub, z_plane=0.0)
    objs.append(stub)
    objs.append(add_box(
        "CollapsedEndPlank", (2.6, 0.68, 0.20), (4.65, -1.65, 2.38),
        (math.radians(6), math.radians(28), math.radians(-8)),
        m_plank, "weathered_brown_planks", subdiv=2, disp=0.06, decimate=0.55
    ))

    # Heavy under-deck stringers & cross-beams supporting the planks
    objs.append(add_box("Stringer_Front", (9.2, 0.36, 0.42), (-0.1, -1.95, 2.95), (0, math.radians(1.6), 0), m_plank, "weathered_brown_planks", subdiv=1, disp=0.05, decimate=0.7))
    objs.append(add_box("Stringer_Back",  (9.0, 0.36, 0.42), (-0.2,  1.95, 2.98), (0, math.radians(1.2), 0), m_plank, "weathered_brown_planks", subdiv=1, disp=0.05, decimate=0.7))
    objs.append(add_box("Stringer_Mid",   (8.4, 0.32, 0.36), (-0.4,  0.0,  2.96), (0, math.radians(1.5), 0), m_plank, "weathered_brown_planks", subdiv=1, disp=0.05, decimate=0.7))

    # Diagonal storm cross-bracing between pilings
    objs.append(add_box("CrossBrace_L", (0.22, 4.4, 0.28), (-4.0, 0.0, 1.75), (math.radians(24), 0, 0), m_plank, "weathered_brown_planks", subdiv=1, disp=0.04, decimate=0.75))
    objs.append(add_box("CrossBrace_M", (0.22, 4.4, 0.28), ( 0.0, 0.0, 1.75), (math.radians(-22), 0, 0), m_plank, "weathered_brown_planks", subdiv=1, disp=0.04, decimate=0.75))
    objs.append(add_box("CrossBrace_Side", (4.4, 0.22, 0.28), (-2.0, -2.0, 1.85), (0, math.radians(22), 0), m_plank, "weathered_brown_planks", subdiv=1, disp=0.04, decimate=0.75))

    # Warped, broken weathered deck planks (staggered lengths, gaps & drooping broken end)
    plank_specs = [
        (-4.55, 0.0,  5.0, 0.72, 0.22,  0.0,   0.8,  0.4, m_plank, "weathered_brown_planks"),
        (-3.72, 0.05, 5.1, 0.74, 0.22, -0.8,  -0.5, -0.6, m_plank, "weathered_brown_planks"),
        (-2.88, -0.06,4.9, 0.72, 0.22,  1.1,   0.4,  0.9, m_peel,  "wood_peeling_paint_weathered"),
        (-2.05, 0.04, 5.1, 0.74, 0.22, -0.6,  -0.9, -0.4, m_plank, "weathered_brown_planks"),
        (-1.22, 0.0,  5.0, 0.70, 0.22,  0.9,   1.2,  0.7, m_plank, "weathered_brown_planks"),
        (-0.35, -0.1, 4.8, 0.72, 0.22, -1.4,   0.8, -1.1, m_peel,  "wood_peeling_paint_weathered"),
        ( 0.52, 0.06, 5.0, 0.72, 0.22,  1.2,  -1.1,  1.0, m_plank, "weathered_brown_planks"),
        ( 1.38, 0.0,  4.9, 0.70, 0.22, -1.0,   1.8, -0.8, m_plank, "weathered_brown_planks"),
        # Gap around x = 2.2 (missing rotted plank!)
        ( 2.92, -0.35, 3.6, 0.70, 0.22, 3.5,   4.5,  2.5, m_plank, "weathered_brown_planks"),
        # Snapped/drooping planks at broken right end
        ( 3.78,  0.65, 3.1, 0.72, 0.22, -5.0,  8.5, -4.0, m_peel,  "wood_peeling_paint_weathered"),
        ( 4.55, -0.75, 2.7, 0.68, 0.21, 9.0,  16.0,  5.5, m_plank, "weathered_brown_planks"),
    ]
    for i, (px, py, plen, pw, pt, rx, ry, rz, mat, pack) in enumerate(plank_specs):
        pz = 3.24 - max(0.0, (px - 2.5) * 0.12) + random.uniform(-0.03, 0.03)
        objs.append(add_box(
            f"DeckPlank_{i}", (pw, plen, pt), (px, py, pz),
            (math.radians(rx), math.radians(ry), math.radians(rz)),
            mat, pack, subdiv=2, disp=0.06, decimate=0.52
        ))

    # Rusted corrugated metal repair patch bolted across the rotted gap in the deck
    objs.append(add_box(
        "RustedDeckPatch", (2.65, 2.85, 0.12), (2.05, 0.25, 3.38),
        (math.radians(2.2), math.radians(3.4), math.radians(-6.5)),
        m_rust, "rusty_corrugated_iron", subdiv=2, disp=0.11, decimate=0.52
    ))
    # Second smaller rusted corrugated patch nailed onto the intact left deck
    objs.append(add_box(
        "RustedDeckPatch_L", (1.65, 1.85, 0.11), (-2.1, -0.75, 3.38),
        (math.radians(-1.5), math.radians(1.8), math.radians(8.5)),
        m_rust, "rusty_corrugated_iron", subdiv=2, disp=0.09, decimate=0.55
    ))

    # Weathered timber bollards & mooring cleats on deck corners
    bollard_locs = [(-4.0, -2.0, 3.92), (0.0, -2.0, 3.88)]
    for i, (bx, by, bz) in enumerate(bollard_locs):
        objs.append(add_cylinder(
            f"TimberBollard_{i}", radius=0.34, depth=1.35,
            loc=(bx, by, bz), rot=(0, 0, math.radians(i * 18)),
            verts=14, mat=m_bark, pack="bark_brown_02", subdiv=1, disp=0.06, decimate=0.68
        ))
        # Cross-timber mooring cleat bar bolted across the bollard head
        objs.append(add_box(
            f"MooringCleat_{i}", (1.15, 0.24, 0.24), (bx, by, bz + 0.32),
            (0, 0, math.radians(12 if i == 0 else -10)),
            m_plank, "weathered_brown_planks", subdiv=1, disp=0.04, decimate=0.75
        ))

    # Short weathered wooden handrail along the intact back edge (partially broken)
    objs.append(add_box("RailPost_L", (0.24, 0.24, 1.95), (-4.0, 2.05, 4.18), (math.radians(-2), 0, 0), m_peel, "wood_peeling_paint_weathered", subdiv=1, disp=0.04, decimate=0.75))
    objs.append(add_box("RailPost_M", (0.24, 0.24, 1.85), ( 0.0, 2.05, 4.12), (math.radians(3), math.radians(2), 0), m_peel, "wood_peeling_paint_weathered", subdiv=1, disp=0.04, decimate=0.75))
    objs.append(add_box("RailBeam_Top", (4.8, 0.20, 0.22), (-1.9, 2.05, 4.98), (0, math.radians(2.8), 0), m_plank, "weathered_brown_planks", subdiv=1, disp=0.05, decimate=0.72))

    ground_collection(objs)
    mats = verify_direct_pbr_links(objs)
    mins, maxs = bounds_info(objs)
    renders = render_3view("BrokenCoastalPier", objs)
    fbx = export_fbx("BrokenCoastalPier", objs)
    print(f"[BrokenCoastalPier] tris={total_tris(objs)} minZ={mins.z:.4f} size=({maxs.x-mins.x:.2f},{maxs.y-mins.y:.2f},{maxs.z-mins.z:.2f}) mats={mats} fbx={fbx} renders={renders}")


# ---------------------------------------------------------------------------
# MODEL 2: RustedMarineClutter
#   - 2 dented rusted marine drums/barrels (1 upright, 1 tipped on its side)
#   - 1 weathered framed wooden supply crate
#   - 1 tangled driftwood log with broken branch stub
#   - 3 flat-bottomed mossy coastal boulders + wet mud/gravel anchor apron
# ---------------------------------------------------------------------------
def build_marine_drum(name_prefix, loc, rot, mat_rust):
    """Build a realistic dented 55-gallon marine barrel with rolling ribs & rims."""
    parts = []
    # Main drum body
    body = add_cylinder(
        f"{name_prefix}_Body", radius=0.68, depth=2.05,
        loc=(0, 0, 0), rot=(0, 0, 0), verts=18,
        mat=mat_rust, pack="rusty_corrugated_iron", subdiv=1, disp=0.075, decimate=0.65
    )
    parts.append(body)

    # 2 rolling ribs + top/bottom rims
    for j, rz in enumerate((-0.98, -0.34, 0.34, 0.98)):
        r_rad = 0.72 if abs(rz) > 0.8 else 0.715
        bpy.ops.mesh.primitive_torus_add(
            major_radius=r_rad, minor_radius=0.048,
            major_segments=18, minor_segments=8,
            location=(0, 0, rz)
        )
        rib = bpy.context.active_object
        rib.name = f"{name_prefix}_Rib_{j}"
        rib.data.materials.append(mat_rust)
        smart_uv(rib, cube_size=1.2)
        bpy.ops.object.shade_smooth()
        parts.append(rib)

    # Join drum parts into one clean mesh so we can position/ground cleanly
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    drum = bpy.context.active_object
    drum.name = name_prefix
    drum.location = loc
    drum.rotation_euler = rot
    return drum


def build_driftwood_log(name, mat_bark):
    """Build an organic slightly curved driftwood log with a broken branch stub."""
    bm = bmesh.new()
    rings = 14
    segs = 12
    length = 4.6
    ring_verts = []
    for i in range(rings):
        t = i / float(rings - 1)
        x = (t - 0.5) * length
        y = math.sin(t * math.pi * 1.35) * 0.32
        z = 0.28 + math.sin(t * math.pi) * 0.10
        r = (0.30 * (1.0 - 0.35 * t)) * (1.0 + 0.08 * math.sin(t * 15.0))
        rv = []
        for s in range(segs):
            ang = (s / float(segs)) * math.tau
            vy = y + math.cos(ang) * r
            vz = z + math.sin(ang) * r
            rv.append(bm.verts.new((x, vy, vz)))
        ring_verts.append(rv)

    for i in range(rings - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((ring_verts[i][s], ring_verts[i][sn], ring_verts[i + 1][sn], ring_verts[i + 1][s]))

    # Cap ends
    bm.faces.new(list(reversed(ring_verts[0])))
    bm.faces.new(ring_verts[-1])

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_bark)
    apply_displace(obj, "bark_brown_02", subdiv_levels=1, strength=0.06, decimate_ratio=0.70)
    return obj


def build_rusted_marine_clutter():
    clear_scene()
    m_rust = make_pbr_material("MarineDrumRust", "rusty_corrugated_iron", uv_scale=(1.6, 1.6), metal_override=0.72)
    m_plank = make_pbr_material("SupplyCratePlanks", "weathered_brown_planks", uv_scale=(1.5, 1.5))
    m_peel = make_pbr_material("CrateFrameWood", "wood_peeling_paint_weathered", uv_scale=(1.4, 1.4))
    m_bark = make_pbr_material("DriftwoodBark", "bark_brown_02", uv_scale=(1.6, 1.6))
    m_rock = make_pbr_material("ClutterMossRock", "rock_pitted_mossy", uv_scale=(1.5, 1.5))
    m_mud = make_pbr_material("ClutterWetMud", "brown_mud_rocks_01", uv_scale=(1.8, 1.8))

    objs = []

    # Compact flat-bottomed wet mud/gravel mound nestled under the boulders (no wide pancake rim!)
    mud_base = add_rock(
        "CoastalMudApron", (2.1, 1.7, 0.34), (1.1, 0.95, 0.16),
        (0, 0, math.radians(14)), m_mud, "brown_mud_rocks_01",
        subdiv=2, disp=0.12, decimate=0.55, flatten_base=True, ground_z=0.0
    )
    objs.append(mud_base)

    # 1) Upright dented rusted marine drum planted cleanly on Z=0
    drum_up = build_marine_drum(
        "MarineDrum_Upright",
        loc=(-1.55, -0.25, 1.05),
        rot=(math.radians(2.0), math.radians(-1.8), math.radians(28)),
        mat_rust=m_rust
    )
    ground_object(drum_up, 0.0)
    objs.append(drum_up)

    # 2) Tipped rusted marine drum lying on its side at Z=0
    drum_side = build_marine_drum(
        "MarineDrum_Tipped",
        loc=(-0.25, -1.35, 0.72),
        rot=(math.radians(88), math.radians(6), math.radians(-34)),
        mat_rust=m_rust
    )
    ground_object(drum_side, 0.0)
    objs.append(drum_side)

    # 3) Weathered wooden supply crate (slatted body + corner framing battens + diagonal brace)
    crate_center = Vector((1.25, -0.15, 0.92))
    crate_yaw = math.radians(-18)
    crate_parts = []
    c_body = add_box("CrateBody", (1.95, 1.85, 1.75), (0, 0, 0), (0, 0, 0), m_plank, "weathered_brown_planks", subdiv=2, disp=0.06, decimate=0.55)
    crate_parts.append(c_body)
    # Corner vertical posts & top/bottom horizontal frame rails
    for sx in (-0.95, 0.95):
        for sy in (-0.90, 0.90):
            crate_parts.append(add_box(f"CratePost_{sx}_{sy}", (0.18, 0.18, 1.86), (sx, sy, 0), (0, 0, 0), m_peel, "wood_peeling_paint_weathered", subdiv=1, disp=0.025, decimate=0.75))
    for sz in (-0.84, 0.84):
        crate_parts.append(add_box(f"CrateRailF_{sz}", (2.06, 0.16, 0.18), (0, -0.92, sz), (0, 0, 0), m_peel, "wood_peeling_paint_weathered", subdiv=1, disp=0.025, decimate=0.75))
        crate_parts.append(add_box(f"CrateRailB_{sz}", (2.06, 0.16, 0.18), (0,  0.92, sz), (0, 0, 0), m_peel, "wood_peeling_paint_weathered", subdiv=1, disp=0.025, decimate=0.75))
        crate_parts.append(add_box(f"CrateRailL_{sz}", (0.16, 1.96, 0.18), (-0.97, 0, sz), (0, 0, 0), m_peel, "wood_peeling_paint_weathered", subdiv=1, disp=0.025, decimate=0.75))
        crate_parts.append(add_box(f"CrateRailR_{sz}", (0.16, 1.96, 0.18), ( 0.97, 0, sz), (0, 0, 0), m_peel, "wood_peeling_paint_weathered", subdiv=1, disp=0.025, decimate=0.75))
    # Front diagonal crate brace
    crate_parts.append(add_box("CrateDiag", (2.25, 0.14, 0.18), (0, -0.94, 0), (0, math.radians(39), 0), m_peel, "wood_peeling_paint_weathered", subdiv=1, disp=0.025, decimate=0.75))

    bpy.ops.object.select_all(action="DESELECT")
    for p in crate_parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = c_body
    bpy.ops.object.join()
    crate = bpy.context.active_object
    crate.name = "WeatheredSupplyCrate"
    crate.location = crate_center
    crate.rotation_euler = (0, 0, crate_yaw)
    ground_object(crate, 0.0)
    objs.append(crate)

    # 4) Tangled driftwood log + broken branch stub prominently visible in front-right/foreground on Z=0
    dlog = build_driftwood_log("DriftwoodLog_Main", m_bark)
    dlog.location = (0.85, -2.05, 0.35)
    dlog.rotation_euler = (math.radians(3), math.radians(-5), math.radians(22))
    ground_object(dlog, 0.0)
    objs.append(dlog)

    branch = add_cylinder(
        "DriftwoodBranchStub", radius=0.14, depth=1.55,
        loc=(1.75, -1.75, 0.56), rot=(math.radians(58), math.radians(-26), math.radians(24)),
        verts=10, mat=m_bark, pack="bark_brown_02", subdiv=1, disp=0.04, decimate=0.75
    )
    flatten_object_bottom(branch, z_plane=0.0)
    objs.append(branch)

    # 5) 3 flat-bottomed mossy coastal boulders planted firmly at Z=0
    objs.append(add_rock(
        "MossBoulder_Large", (1.65, 1.35, 1.15), (1.85, 1.35, 0.65),
        (0, 0, math.radians(22)), m_rock, "rock_pitted_mossy",
        subdiv=2, disp=0.28, decimate=0.52, flatten_base=True, ground_z=0.0
    ))
    objs.append(add_rock(
        "MossBoulder_Med", (1.20, 1.05, 0.82), (-2.35, 0.75, 0.45),
        (0, 0, math.radians(-35)), m_rock, "rock_pitted_mossy",
        subdiv=2, disp=0.25, decimate=0.52, flatten_base=True, ground_z=0.0
    ))
    objs.append(add_rock(
        "MossBoulder_Small", (0.85, 0.72, 0.54), (2.75, -0.95, 0.30),
        (0, 0, math.radians(48)), m_rock, "rock_pitted_mossy",
        subdiv=2, disp=0.22, decimate=0.55, flatten_base=True, ground_z=0.0
    ))

    ground_collection(objs)
    mats = verify_direct_pbr_links(objs)
    mins, maxs = bounds_info(objs)
    renders = render_3view("RustedMarineClutter", objs)
    fbx = export_fbx("RustedMarineClutter", objs)
    print(f"[RustedMarineClutter] tris={total_tris(objs)} minZ={mins.z:.4f} size=({maxs.x-mins.x:.2f},{maxs.y-mins.y:.2f},{maxs.z-mins.z:.2f}) mats={mats} fbx={fbx} renders={renders}")


# ---------------------------------------------------------------------------
# MODEL 3: StormCoastalPalm
#   - Curved storm-bent ringed-bark trunk (displaced real bark_brown_02 PBR)
#   - Flared root buttress + surface root spurs planted cleanly at Z=0
#   - Cluster of 5 coconuts nestled tightly under the crownshaft
#   - 10 layered arched palm fronds with realistic V-folded leaflets & natural droop
# ---------------------------------------------------------------------------
def trunk_spine_point(t):
    """Smooth storm-bent coastal palm spine from t=0 (ground) to t=1 (crown)."""
    height = 11.4
    z = t * height
    # Wind-swept coastal curve leaning toward +X and slightly -Y
    x = 2.55 * (t ** 1.55) + 0.35 * math.sin(t * math.pi)
    y = -0.65 * (t ** 1.4) + 0.18 * math.sin(t * math.pi * 1.5)
    return Vector((x, y, z))


def build_palm_trunk(mat_bark):
    """Build a curved, ringed-bark palm trunk with flared base at Z=0 and seamless cylindrical UVs."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    rings = 34
    segs = 14
    ring_verts = []

    for i in range(rings):
        t = i / float(rings - 1)
        p = trunk_spine_point(t)
        p_next = trunk_spine_point(min(1.0, t + 0.02))
        p_prev = trunk_spine_point(max(0.0, t - 0.02))
        tangent = (p_next - p_prev).normalized()

        # Orthonormal frame along spine
        ref = Vector((0, 1, 0)) if abs(tangent.y) < 0.9 else Vector((1, 0, 0))
        binorm = tangent.cross(ref).normalized()
        norm = binorm.cross(tangent).normalized()

        # Taper from wide flared root base -> slender curved upper trunk -> slight crownshaft swell
        base_flare = 0.42 * math.exp(-t * 11.5)
        taper = 0.50 * (1.0 - 0.34 * t)
        crown_swell = 0.06 * math.exp(-((t - 0.96) / 0.06) ** 2)
        # Annular palm-trunk leaf-scar rings!
        ring_ridge = 0.032 * math.sin(t * math.pi * 24.0) * (0.35 + 0.65 * t)
        r = base_flare + taper + crown_swell + ring_ridge

        rv = []
        for s in range(segs):
            ang = (s / float(segs)) * math.tau
            # Slight root buttress fluting near the bottom
            flute = 1.0 + 0.16 * math.exp(-t * 9.0) * math.cos(ang * 5.0)
            offset = (norm * math.cos(ang) + binorm * math.sin(ang)) * (r * flute)
            co = p + offset
            if i == 0:
                co.z = 0.0  # Flat-planted right on Z=0
            rv.append(bm.verts.new(co))
        ring_verts.append(rv)

    for i in range(rings - 1):
        v0 = (i / float(rings - 1)) * 5.5
        v1 = ((i + 1) / float(rings - 1)) * 5.5
        for s in range(segs):
            sn = (s + 1) % segs
            u0 = s / float(segs)
            u1 = (s + 1) / float(segs)
            f = bm.faces.new((ring_verts[i][s], ring_verts[i][sn], ring_verts[i + 1][sn], ring_verts[i + 1][s]))
            uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv

    # Cap bottom and top
    bm.faces.new(list(reversed(ring_verts[0])))
    bm.faces.new(ring_verts[-1])

    mesh = bpy.data.meshes.new("PalmTrunk")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("PalmTrunk", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_bark)
    # Apply genuine 3D Displacement from bark_brown_02 while preserving cylindrical UVs
    apply_displace(obj, "bark_brown_02", subdiv_levels=1, strength=0.055, decimate_ratio=0.72, preserve_uv=True)
    flatten_object_bottom(obj, z_plane=0.0)
    return obj


def build_palm_frond(name, crown_pos, yaw_deg, pitch_up_deg, length, droop_amt, mat_frond):
    """Build a single 3D arched palm frond with central midrib and paired angled leaflet blades."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    yaw = math.radians(yaw_deg)
    pitch = math.radians(pitch_up_deg)
    dir_xy = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    side_xy = Vector((-math.sin(yaw), math.cos(yaw), 0.0))

    steps = 11
    spine_pts = []
    for i in range(steps):
        t = i / float(steps - 1)
        # Parabolic arch: rises initially by pitch, then droops gracefully under gravity
        horiz = t * length
        vert = math.sin(pitch) * horiz - droop_amt * (t ** 2.15)
        # Slight wind curl sideways near tip
        sway = 0.22 * (t ** 2.0) * math.sin(yaw)
        pt = crown_pos + dir_xy * horiz + side_xy * sway + Vector((0, 0, vert))
        spine_pts.append(pt)

    # Central rachis / midrib ribbon
    rib_half = 0.07
    prev_l = prev_r = None
    for i, pt in enumerate(spine_pts):
        t = i / float(steps - 1)
        w = rib_half * (1.0 - 0.65 * t)
        vl = bm.verts.new(pt - side_xy * w + Vector((0, 0, 0.03)))
        vr = bm.verts.new(pt + side_xy * w + Vector((0, 0, 0.03)))
        if prev_l is not None:
            f = bm.faces.new((prev_l, prev_r, vr, vl))
            for loop, uv in zip(f.loops, [(0.45, (i-1)/steps), (0.55, (i-1)/steps), (0.55, i/steps), (0.45, i/steps)]):
                loop[uv_layer].uv = uv
        prev_l, prev_r = vl, vr

    # Paired V-folded leaflet segments along the arched spine (from t=0.12 to t=1.0)
    # Build two continuous gracefully serrated/drooping blade skirts (left & right) with realistic gaps/V-fold
    for side_sign in (-1.0, 1.0):
        for i in range(1, steps - 1):
            t0 = i / float(steps - 1)
            t1 = (i + 0.82) / float(steps - 1)
            p0 = spine_pts[i]
            p1 = spine_pts[i].lerp(spine_pts[i + 1], 0.82)
            pm = p0.lerp(p1, 0.5)

            # Width profile: narrow at base, widest around middle, tapers sharply to tip
            profile = math.sin(t0 * math.pi) ** 0.72
            blade_len = (0.45 + 1.05 * profile) * (length / 4.6)
            blade_droop = 0.26 + 0.36 * profile + 0.25 * t0

            # Leaflet sweeps slightly forward toward the frond tip and angles downward in a natural V-canopy
            fwd = (spine_pts[i + 1] - spine_pts[i]).normalized()
            out_dir = (side_xy * side_sign * 0.88 + fwd * 0.48).normalized()

            mid_pt = pm + out_dir * (blade_len * 0.55) + Vector((0, 0, -blade_droop * 0.32))
            tip_pt = pm + out_dir * blade_len + Vector((0, 0, -blade_droop))

            v_a = bm.verts.new(p0)
            v_b = bm.verts.new(p1)
            v_m1 = bm.verts.new(mid_pt - fwd * 0.14)
            v_m2 = bm.verts.new(mid_pt + fwd * 0.14)
            v_tip = bm.verts.new(tip_pt)

            f1 = bm.faces.new((v_a, v_b, v_m2, v_m1))
            for loop, uv in zip(f1.loops, [(0.15, 0.0), (0.85, 0.0), (0.80, 0.55), (0.20, 0.55)]):
                loop[uv_layer].uv = uv
            f2 = bm.faces.new((v_m1, v_m2, v_tip))
            for loop, uv in zip(f2.loops, [(0.20, 0.55), (0.80, 0.55), (0.50, 1.0)]):
                loop[uv_layer].uv = uv

    # Tip leaflet
    p_last = spine_pts[-2]
    p_end = spine_pts[-1]
    fwd_end = (p_end - p_last).normalized()
    v0 = bm.verts.new(p_last - side_xy * 0.12)
    v1 = bm.verts.new(p_last + side_xy * 0.12)
    v2 = bm.verts.new(p_end + fwd_end * 0.55 + Vector((0, 0, -0.22)))
    ft = bm.faces.new((v0, v1, v2))
    for loop, uv in zip(ft.loops, [(0.2, 0.2), (0.8, 0.2), (0.5, 1.0)]):
        loop[uv_layer].uv = uv

    # Slight solidify thickness so fronds render cleanly from both top and underside in Roblox/Eevee
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_frond)

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    sol = obj.modifiers.new(name="Solidify", type="SOLIDIFY")
    sol.thickness = 0.04
    sol.offset = 0.0
    bpy.ops.object.modifier_apply(modifier=sol.name)
    bpy.ops.object.shade_smooth()
    obj.select_set(False)
    return obj


def build_storm_coastal_palm():
    clear_scene()
    ensure_palm_frond_pbr_maps()

    m_bark = make_pbr_material("PalmRingedBark", "bark_brown_02", uv_scale=(1.5, 2.0))
    m_mud = make_pbr_material("PalmRootSoil", "brown_mud_rocks_01", uv_scale=(1.6, 1.6))
    m_frond = make_pbr_material("PalmWeatheredFrond", "_generated_palm_frond", uv_scale=(1.0, 1.0), normal_strength=0.9)
    m_coconut = make_pbr_material("PalmCoconutHusk", "weathered_brown_planks", uv_scale=(1.8, 1.8))

    objs = []

    # 1) Curved storm-bent ringed-bark trunk planted flat at Z=0
    trunk = build_palm_trunk(m_bark)
    objs.append(trunk)

    # 2) Small flat-bottomed root-mound soil collar at Z=0
    root_mound = add_rock(
        "PalmBaseMound", (1.45, 1.38, 0.42), (0.08, -0.04, 0.20),
        (0, 0, math.radians(15)), m_mud, "brown_mud_rocks_01",
        subdiv=2, disp=0.12, decimate=0.55, flatten_base=True, ground_z=0.0
    )
    objs.append(root_mound)

    # 5 radiating tapered surface root spurs anchored seamlessly into the trunk base and flattened at Z=0
    for r_i in range(5):
        ang = math.radians(r_i * 72 + random.uniform(-10, 10))
        rx = math.cos(ang) * 0.65
        ry = math.sin(ang) * 0.65
        bpy.ops.mesh.primitive_cone_add(
            vertices=10, radius1=0.22, radius2=0.07, depth=1.15,
            location=(rx, ry, 0.24),
            rotation=(math.radians(66) * math.sin(ang), -math.radians(66) * math.cos(ang), ang)
        )
        spur = bpy.context.active_object
        spur.name = f"RootSpur_{r_i}"
        spur.data.materials.append(m_bark)
        apply_displace(spur, "bark_brown_02", subdiv_levels=1, strength=0.035, decimate_ratio=0.72)
        flatten_object_bottom(spur, z_plane=0.0)
        objs.append(spur)

    # Crown center at top of trunk spine
    crown = trunk_spine_point(1.0)

    # 3) Cluster of 5 coconuts nestled tightly under the crownshaft
    for c_i in range(5):
        ang = math.radians(c_i * 72 + 20)
        c_loc = crown + Vector((math.cos(ang) * 0.42, math.sin(ang) * 0.42, -0.45 + (c_i % 2) * 0.14))
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.26, location=c_loc)
        coco = bpy.context.active_object
        coco.name = f"Coconut_{c_i}"
        coco.scale = (0.92, 0.92, 1.18)
        coco.rotation_euler = (math.radians(random.uniform(-18, 18)), math.radians(random.uniform(-18, 18)), ang)
        coco.data.materials.append(m_coconut)
        apply_displace(coco, "weathered_brown_planks", subdiv_levels=0, strength=0.02, decimate_ratio=0.9)
        objs.append(coco)

    # 4) 10 layered arched palm fronds (5 upper rising/arching + 5 lower wider/drooping)
    # Slight storm-wind sweep bias toward +X / -Y
    frond_specs = [
        # Upper whorl (5 fronds)
        (  12, 42, 4.4, 2.35),
        (  84, 46, 4.2, 2.20),
        ( 158, 44, 4.1, 2.15),
        ( 228, 40, 4.3, 2.30),
        ( 302, 38, 4.6, 2.45),
        # Lower whorl (5 fronds, wider & heavier droop)
        (  46, 22, 5.1, 3.05),
        ( 118, 25, 4.8, 2.85),
        ( 192, 24, 4.7, 2.80),
        ( 266, 20, 5.0, 2.95),
        ( 336, 18, 5.3, 3.20),
    ]
    for f_i, (yaw_deg, pitch_deg, flen, droop) in enumerate(frond_specs):
        z_off = 0.12 if f_i < 5 else -0.14
        frond = build_palm_frond(
            f"PalmFrond_{f_i}",
            crown + Vector((0, 0, z_off)),
            yaw_deg, pitch_deg, flen, droop, m_frond
        )
        objs.append(frond)

    ground_collection(objs)
    mats = verify_direct_pbr_links(objs)
    mins, maxs = bounds_info(objs)
    renders = render_3view("StormCoastalPalm", objs)
    fbx = export_fbx("StormCoastalPalm", objs)
    print(f"[StormCoastalPalm] tris={total_tris(objs)} minZ={mins.z:.4f} size=({maxs.x-mins.x:.2f},{maxs.y-mins.y:.2f},{maxs.z-mins.z:.2f}) mats={mats} fbx={fbx} renders={renders}")


if __name__ == "__main__":
    build_broken_coastal_pier()
    build_rusted_marine_clutter()
    build_storm_coastal_palm()
    print("ALL_COASTAL_PBR_KIT_BATCH2_DONE")
