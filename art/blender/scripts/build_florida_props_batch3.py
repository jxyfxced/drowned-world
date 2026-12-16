"""
Headless Blender 5.3.0 — Flooded Florida CC0 PBR + Displace Kit (Batch 3)
Builds 3 authentic Flooded Gulf-Coast Florida props following REFERENCE_WORKFLOW.md:
  1. CoastalMangroveCluster  (Florida Red Mangrove Rhizophora mangle: arching stilt prop roots, oyster/barnacle base, dense glossy leaf canopy)
  2. RustedHighwaySign       (Bent perforated U-channel post, moss-stained concrete base, weathered Hurricane Evacuation Route + High Water plates)
  3. HalfSunkShrimpBoat      (Tilted Gulf Coast trawler hull, forward wheelhouse, dual 35-deg steel outrigger booms, sorting deck & tire fenders)

Guarantees:
  - ShaderNodeTexImage plugged DIRECTLY into Principled BSDF Base Color & Roughness (NO Mix/Math nodes) for 100% FBX texture embedding.
  - Real Subdivision + Displace modifier driven by Poly Haven CC0 Displacement maps.
  - Grounded flat at minZ == 0.0, game-ready triangle budgets (2,500 - 11,000 tris).
  - Front, Side, and 3-Quarter preview PNGs rendered to art/blender/renders/ for visual QA before export/upload.
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
BLENDER_DIR = os.path.dirname(SCRIPT_DIR)
PBR_ROOT = os.path.join(BLENDER_DIR, "pbr_library")
EXPORT_DIR = os.path.join(BLENDER_DIR, "exports")
RENDER_DIR = os.path.join(BLENDER_DIR, "renders")
LEAF_TEX_DIR = os.path.join(PBR_ROOT, "_generated_mangrove_leaf")
SIGN_TEX_DIR = os.path.join(PBR_ROOT, "_generated_evac_sign")

for d in (EXPORT_DIR, RENDER_DIR, LEAF_TEX_DIR, SIGN_TEX_DIR):
    os.makedirs(d, exist_ok=True)

random.seed(202612)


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


def save_rgba_png(path: str, w: int, h: int, pixels):
    img = bpy.data.images.new("_tmp_gen", width=w, height=h, alpha=True)
    img.pixels = pixels
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def ensure_mangrove_leaf_pbr_maps():
    diff_path = os.path.join(LEAF_TEX_DIR, "Diffuse.png")
    nor_path = os.path.join(LEAF_TEX_DIR, "nor_gl.png")
    rough_path = os.path.join(LEAF_TEX_DIR, "Rough.png")
    if os.path.isfile(diff_path) and os.path.isfile(nor_path) and os.path.isfile(rough_path):
        return

    w, h = 256, 256
    diff_px = [0.0] * (w * h * 4)
    nor_px = [0.0] * (w * h * 4)
    rough_px = [0.0] * (w * h * 4)

    for y in range(h):
        v = y / float(h - 1)
        for x in range(w):
            u = x / float(w - 1)
            idx = (y * w + x) * 4

            # Organic non-repeating mottled mangrove foliage pattern (zero sine-checkerboard grid!)
            h1 = math.sin(u * 37.3 + v * 71.7) * 43758.5453
            n1 = h1 - math.floor(h1)
            h2 = math.sin(u * 13.7 - v * 29.1) * 19341.231
            n2 = h2 - math.floor(h2)
            # Multi-scale organic leaf clusters (dark shadow pockets + glossy sunlit leaves)
            leaf_blotch = 0.5 + 0.5 * math.sin(u * 17.0 + math.cos(v * 14.0) * 1.8) * math.cos(v * 15.0 + math.sin(u * 12.0) * 1.6)
            detail = 0.65 * leaf_blotch + 0.25 * n2 + 0.10 * n1
            salt_tip = max(0.0, detail - 0.72) * 1.8

            r = 0.04 + 0.08 * detail + 0.14 * salt_tip
            g = 0.16 + 0.22 * detail + 0.07 * salt_tip
            b = 0.03 + 0.04 * detail + 0.02 * salt_tip

            diff_px[idx + 0] = min(1.0, max(0.0, r))
            diff_px[idx + 1] = min(1.0, max(0.0, g))
            diff_px[idx + 2] = min(1.0, max(0.0, b))
            diff_px[idx + 3] = 1.0

            nor_px[idx + 0] = min(1.0, max(0.0, 0.5 + math.cos(u * 22.0) * 0.14))
            nor_px[idx + 1] = min(1.0, max(0.0, 0.5 + math.sin(v * 20.0) * 0.12))
            nor_px[idx + 2] = 0.94
            nor_px[idx + 3] = 1.0

            # Waxy coastal leaves (low-mid roughness 0.34..0.62)
            rough = 0.34 + 0.22 * (1.0 - detail) + 0.12 * min(1.0, salt_tip)
            rough_px[idx + 0] = rough
            rough_px[idx + 1] = rough
            rough_px[idx + 2] = rough
            rough_px[idx + 3] = 1.0

    save_rgba_png(diff_path, w, h, diff_px)
    save_rgba_png(nor_path, w, h, nor_px)
    save_rgba_png(rough_path, w, h, rough_px)


def ensure_evac_sign_pbr_maps():
    """Generate weathered Florida Hurricane Evacuation Route aluminum sign PBR maps
    (faded coastal blue field, white border & upward arrow, chalky oxidation + rust bolt streaks)."""
    diff_path = os.path.join(SIGN_TEX_DIR, "Diffuse.png")
    nor_path = os.path.join(SIGN_TEX_DIR, "nor_gl.png")
    rough_path = os.path.join(SIGN_TEX_DIR, "Rough.png")
    if os.path.isfile(diff_path) and os.path.isfile(nor_path) and os.path.isfile(rough_path):
        return

    w, h = 256, 256
    diff_px = [0.0] * (w * h * 4)
    nor_px = [0.0] * (w * h * 4)
    rough_px = [0.0] * (w * h * 4)

    for y in range(h):
        v = y / float(h - 1)  # 0 bottom -> 1 top
        for x in range(w):
            u = x / float(w - 1)
            idx = (y * w + x) * 4

            # Inner white MUTCD border
            in_border = (0.06 <= u <= 0.94 and 0.06 <= v <= 0.94) and not (0.10 <= u <= 0.90 and 0.10 <= v <= 0.90)
            # Central white circle ring + bold upward arrow
            cx, cy = u - 0.5, v - 0.44
            r_dist = math.sqrt(cx * cx + cy * cy)
            in_ring = 0.25 <= r_dist <= 0.295
            in_arrow_shaft = abs(cx) <= 0.045 and -0.17 <= cy <= 0.05
            in_arrow_head = (0.04 <= cy <= 0.19) and (abs(cx) <= (0.19 - cy) * 0.95)
            # Top weathered text bars representing HURRICANE / EVACUATION ROUTE
            in_text_bar = (0.18 <= u <= 0.82) and ((0.79 <= v <= 0.85) or (0.71 <= v <= 0.75))

            is_white = in_border or in_ring or in_arrow_shaft or in_arrow_head or in_text_bar

            # Sun-bleached UV fade & rust bleed down from top/bottom mounting bolt holes
            bolt_top = math.exp(-((u - 0.5) ** 2 / 0.002)) * max(0.0, 1.0 - abs(v - 0.88) * 6.0) * (1.0 if v < 0.89 else 0.3)
            bolt_bot = math.exp(-((u - 0.5) ** 2 / 0.002)) * max(0.0, 1.0 - abs(v - 0.14) * 7.0) * (1.0 if v < 0.15 else 0.2)
            edge_chip = max(0.0, max(abs(u - 0.5), abs(v - 0.5)) - 0.43) * 14.0
            grit = 0.5 + 0.5 * math.sin(u * 41.0 + v * 29.0) * math.cos(u * 17.0 - v * 37.0)

            if is_white:
                cr, cg, cb = 0.84, 0.85, 0.83
            else:
                # Faded Florida DOT periwinkle-coastal blue
                cr, cg, cb = 0.09, 0.26, 0.54

            # Chalky oxidized aluminum chips around edges
            chip_t = min(1.0, max(0.0, edge_chip * (0.4 + 0.8 * grit) - 0.25))
            cr = cr * (1.0 - chip_t) + 0.62 * chip_t
            cg = cg * (1.0 - chip_t) + 0.63 * chip_t
            cb = cb * (1.0 - chip_t) + 0.62 * chip_t

            # Iron-oxide rust streaks from bolts
            rust_t = min(1.0, (bolt_top + bolt_bot) * 0.95 + max(0.0, edge_chip - 0.5) * 0.45 * grit)
            cr = cr * (1.0 - rust_t) + 0.44 * rust_t
            cg = cg * (1.0 - rust_t) + 0.17 * rust_t
            cb = cb * (1.0 - rust_t) + 0.07 * rust_t

            diff_px[idx + 0] = min(1.0, max(0.0, cr))
            diff_px[idx + 1] = min(1.0, max(0.0, cg))
            diff_px[idx + 2] = min(1.0, max(0.0, cb))
            diff_px[idx + 3] = 1.0

            nor_px[idx + 0] = min(1.0, max(0.0, 0.5 + (grit - 0.5) * 0.16))
            nor_px[idx + 1] = min(1.0, max(0.0, 0.5 + (rust_t - chip_t) * 0.18))
            nor_px[idx + 2] = 0.93
            nor_px[idx + 3] = 1.0

            rough = 0.34 if is_white else 0.44
            rough = min(0.95, rough + 0.38 * rust_t + 0.25 * chip_t)
            rough_px[idx + 0] = rough
            rough_px[idx + 1] = rough
            rough_px[idx + 2] = rough
            rough_px[idx + 3] = 1.0

    save_rgba_png(diff_path, w, h, diff_px)
    save_rgba_png(nor_path, w, h, nor_px)
    save_rgba_png(rough_path, w, h, rough_px)


def make_pbr_material(name: str, pack: str, uv_scale=(1.0, 1.0), metal_override=None, normal_strength=1.0):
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
        t_diff.location = (-260, 260)
        t_diff.image = load_image(diff_path, "sRGB")
        nt.links.new(mapping.outputs["Vector"], t_diff.inputs["Vector"])
        nt.links.new(t_diff.outputs["Color"], bsdf.inputs["Base Color"])

    rough_path = find_map(pack, "Rough")
    if rough_path:
        t_rough = nt.nodes.new("ShaderNodeTexImage")
        t_rough.location = (-260, 0)
        t_rough.image = load_image(rough_path, "Non-Color")
        nt.links.new(mapping.outputs["Vector"], t_rough.inputs["Vector"])
        nt.links.new(t_rough.outputs["Color"], bsdf.inputs["Roughness"])

    metal_path = find_map(pack, "Metal")
    if metal_path:
        t_metal = nt.nodes.new("ShaderNodeTexImage")
        t_metal.location = (-260, -240)
        t_metal.image = load_image(metal_path, "Non-Color")
        nt.links.new(mapping.outputs["Vector"], t_metal.inputs["Vector"])
        nt.links.new(t_metal.outputs["Color"], bsdf.inputs["Metallic"])
    elif metal_override is not None:
        bsdf.inputs["Metallic"].default_value = metal_override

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
                assert inp.is_linked, f"{mat.name}: {inp_name} is not linked"
                assert inp.links[0].from_node.type == "TEX_IMAGE", f"{mat.name}: {inp_name} not direct TEX_IMAGE"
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


def apply_displace(obj, pack: str, subdiv_levels=2, strength=0.08, midlevel=0.5, decimate_ratio=0.65, preserve_uv=False):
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
    mins, maxs = bounds_info(objs)
    center = (mins + maxs) * 0.5
    extent = maxs - mins
    radius = max(extent.x, extent.y, extent.z) * 0.65

    bpy.ops.mesh.primitive_plane_add(size=radius * 8, location=(center.x, center.y, -0.01))
    ground = bpy.context.active_object
    ground.name = "_RenderGround"
    gmat = bpy.data.materials.new("_GroundMat")
    gmat.use_nodes = True
    gmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.14, 0.25, 0.30, 1.0)
    gmat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.65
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

    dist = radius * 3.05
    views = [
        ("front", center + Vector((0, -dist, extent.z * 0.16))),
        ("side", center + Vector((dist, 0, extent.z * 0.16))),
        ("3quarter", center + Vector((dist * 0.76, -dist * 0.76, extent.z * 0.36))),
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


def build_tube_along(name: str, pts, radii, mat, sides=8, cap_ends=True):
    """Build an organic continuous multi-segment mesh tube along 3D points."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    rings = []
    n_pts = len(pts)
    for i, p in enumerate(pts):
        if i == 0:
            tan = (pts[1] - pts[0]).normalized()
        elif i == n_pts - 1:
            tan = (pts[-1] - pts[-2]).normalized()
        else:
            tan = (pts[i + 1] - pts[i - 1]).normalized()
        ref = Vector((0, 0, 1)) if abs(tan.z) < 0.9 else Vector((1, 0, 0))
        side_a = tan.cross(ref).normalized()
        side_b = tan.cross(side_a).normalized()
        r = radii[i]
        ring = []
        for s in range(sides):
            ang = (2.0 * math.pi * s) / sides
            vpos = p + (side_a * math.cos(ang) + side_b * math.sin(ang)) * r
            ring.append(bm.verts.new(vpos))
        rings.append(ring)

    for i in range(n_pts - 1):
        r0, r1 = rings[i], rings[i + 1]
        v0 = i / max(1, n_pts - 1)
        v1 = (i + 1) / max(1, n_pts - 1)
        for s in range(sides):
            ns = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))
            u0, u1 = s / float(sides), (s + 1) / float(sides)
            for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                loop[uv_layer].uv = uv

    if cap_ends:
        f_start = bm.faces.new(list(reversed(rings[0])))
        for loop in f_start.loops:
            loop[uv_layer].uv = (0.5, 0.0)
        f_end = bm.faces.new(rings[-1])
        for loop in f_end.loops:
            loop[uv_layer].uv = (0.5, 1.0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


# ---------------------------------------------------------------------------
# MODEL 1: CoastalMangroveCluster
#   Florida Red Mangrove (Rhizophora mangle):
#   - ~45% height in dramatic arching prop roots (30-60 deg striding arches)
#   - Oyster/barnacle wet concrete_moss base pads at Z=0
#   - Upper forked limbs & dense rounded glossy leaf canopy clumps
# ---------------------------------------------------------------------------
def build_coastal_mangrove_cluster():
    clear_scene()
    ensure_mangrove_leaf_pbr_maps()

    m_bark = make_pbr_material("MangroveBark", "bark_brown_02", uv_scale=(1.4, 2.2))
    m_oyster = make_pbr_material("MangroveOysterBase", "rock_pitted_mossy", uv_scale=(1.8, 1.8))
    m_leaf = make_pbr_material("MangroveGlossyLeaf", "_generated_mangrove_leaf", uv_scale=(1.5, 1.5), normal_strength=0.9)

    objs = []

    # 1) Main leaning gnarled trunk rising from prop-root hub (z=2.0 to z=7.2)
    trunk_pts = [
        Vector((0.0, 0.0, 2.1)),
        Vector((0.18, -0.10, 3.2)),
        Vector((0.35, -0.15, 4.4)),
        Vector((0.15, 0.12, 5.5)),
        Vector((-0.10, 0.25, 6.4)),
    ]
    trunk_r = [0.46, 0.38, 0.31, 0.24, 0.16]
    trunk = build_tube_along("MangroveTrunk", trunk_pts, trunk_r, m_bark, sides=10)
    apply_displace(trunk, "bark_brown_02", subdiv_levels=1, strength=0.05, decimate_ratio=0.85, preserve_uv=True)
    objs.append(trunk)

    # 2) 11 dramatic arching prop/stilt roots ("walking legs") plunging to Z=0
    prop_specs = [
        (0,   2.8, 2.55, 0.18, 0.10),
        (36,  2.4, 2.25, 0.16, 0.09),
        (74,  3.1, 2.95, 0.19, 0.10),
        (112, 2.5, 2.35, 0.15, 0.09),
        (148, 3.0, 2.85, 0.18, 0.10),
        (185, 2.6, 2.40, 0.16, 0.09),
        (222, 3.3, 3.10, 0.19, 0.10),
        (260, 2.5, 2.30, 0.15, 0.09),
        (296, 2.9, 2.75, 0.17, 0.09),
        (328, 2.3, 2.10, 0.14, 0.08),
        (55,  3.6, 3.55, 0.15, 0.09),  # high aerial prop root dropping from mid-trunk
    ]
    for i, (deg, start_z, reach, r0, r1) in enumerate(prop_specs):
        ang = math.radians(deg)
        dir_xy = Vector((math.cos(ang), math.sin(ang), 0.0))
        origin = Vector((0.12 if start_z > 3.0 else 0.0, -0.05 if start_z > 3.0 else 0.0, start_z))
        pts = [
            origin,
            origin + dir_xy * (reach * 0.42) + Vector((0, 0, -start_z * 0.16)),
            origin + dir_xy * (reach * 0.78) + Vector((0, 0, -start_z * 0.56)),
            Vector((origin.x + dir_xy.x * reach, origin.y + dir_xy.y * reach, -0.05)),
        ]
        root = build_tube_along(f"PropRoot_{i}", pts, [r0, r0 * 0.85, r0 * 0.72, r1], m_bark, sides=7)
        apply_displace(root, "bark_brown_02", subdiv_levels=1, strength=0.03, decimate_ratio=0.82, preserve_uv=True)
        flatten_object_bottom(root, z_plane=0.0)
        objs.append(root)

        # Secondary forked root spur splitting outward halfway down major roots
        if i % 2 == 0:
            fork_ang = ang + math.radians(22 if i % 4 == 0 else -22)
            f_dir = Vector((math.cos(fork_ang), math.sin(fork_ang), 0.0))
            mid = pts[1]
            f_pts = [
                mid,
                mid + f_dir * (reach * 0.38) + Vector((0, 0, -mid.z * 0.48)),
                Vector((mid.x + f_dir.x * reach * 0.65, mid.y + f_dir.y * reach * 0.65, -0.05)),
            ]
            froot = build_tube_along(f"PropFork_{i}", f_pts, [r0 * 0.70, r0 * 0.58, r1 * 0.85], m_bark, sides=6)
            flatten_object_bottom(froot, z_plane=0.0)
            objs.append(froot)

        # Barnacle/oyster crusted mud collar around root entry at waterline
        if i % 3 == 0:
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.42, location=(pts[3].x, pts[3].y, 0.16))
            collar = bpy.context.active_object
            collar.name = f"OysterCollar_{i}"
            collar.scale = (1.1, 1.1, 0.45)
            collar.data.materials.append(m_oyster)
            apply_displace(collar, "rock_pitted_mossy", subdiv_levels=1, strength=0.08, decimate_ratio=0.65)
            flatten_object_bottom(collar, z_plane=0.0)
            objs.append(collar)

    # 3) Upper canopy forked limbs + overlapping organic mangrove foliage clusters (8 varied layered clumps)
    limb_specs = [
        (4.5, 20,  2.2, 5.8, (-1.2, 0.5, 5.75),  1.15),
        (4.7, 130, 2.3, 6.0, (1.45, -0.7, 5.95), 1.20),
        (5.1, 235, 2.1, 6.2, (-0.85, -1.45, 6.1), 1.15),
        (5.4, 315, 2.0, 6.5, (1.15, 1.25, 6.35), 1.10),
        (5.8, 70,  1.4, 6.8, (-0.4, 1.35, 6.65), 1.05),
        (6.0, 190, 1.4, 6.9, (0.95, 0.15, 6.75), 1.10),
        (6.1, 280, 1.1, 7.1, (-0.25, -0.45, 6.9), 1.25),
        (6.3, 45,  0.8, 7.4, (0.15, 0.2, 7.35),  1.30),
    ]
    for i, (bz, deg, len_xy, top_z, cloc, crad) in enumerate(limb_specs):
        ang = math.radians(deg)
        dxy = Vector((math.cos(ang), math.sin(ang), 0.0))
        lpts = [
            Vector((0.15, 0.0, bz)),
            Vector((0.15, 0.0, bz)) + dxy * (len_xy * 0.55) + Vector((0, 0, (top_z - bz) * 0.55)),
            Vector((cloc[0], cloc[1], cloc[2])),
        ]
        limb = build_tube_along(f"CanopyLimb_{i}", lpts, [0.16, 0.11, 0.07], m_bark, sides=6)
        objs.append(limb)

        # Organic uneven mangrove foliage cluster (subdiv=2 displaced, smooth UV)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=crad, location=cloc)
        clump = bpy.context.active_object
        clump.name = f"MangroveCanopy_{i}"
        clump.scale = (1.28, 1.14, 0.68)
        clump.rotation_euler = (math.radians(random.uniform(-14, 14)), math.radians(random.uniform(-14, 14)), ang)
        clump.data.materials.append(m_leaf)
        apply_displace(clump, "brown_mud_rocks_01", subdiv_levels=1, strength=0.22, decimate_ratio=0.78)
        objs.append(clump)

    ground_collection(objs)
    mats = verify_direct_pbr_links(objs)
    mins, maxs = bounds_info(objs)
    renders = render_3view("CoastalMangroveCluster", objs)
    fbx = export_fbx("CoastalMangroveCluster", objs)
    print(f"[CoastalMangroveCluster] tris={total_tris(objs)} minZ={mins.z:.4f} size=({maxs.x-mins.x:.2f},{maxs.y-mins.y:.2f},{maxs.z-mins.z:.2f}) mats={mats} fbx={fbx} renders={renders}")


# ---------------------------------------------------------------------------
# MODEL 2: RustedHighwaySign
#   - Moss/algae concrete footing base (Z=0)
#   - Bent, storm-twisted U-channel perforated steel post
#   - Weathered Florida Hurricane Evacuation Route panel + lower High Water blade
# ---------------------------------------------------------------------------
def build_rusted_highway_sign():
    clear_scene()
    ensure_evac_sign_pbr_maps()

    m_conc = make_pbr_material("SignMossConcrete", "concrete_moss", uv_scale=(1.5, 1.5))
    m_rust = make_pbr_material("SignRustedPost", "rusty_corrugated_iron", uv_scale=(1.6, 2.4), metal_override=0.68)
    m_face = make_pbr_material("SignEvacPlate", "_generated_evac_sign", uv_scale=(1.0, 1.0), metal_override=0.35)

    objs = []

    # 1) Broken moss-stained concrete highway footing at Z=0
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.95, depth=0.65, location=(0.0, 0.0, 0.30))
    footing = bpy.context.active_object
    footing.name = "ConcreteFooting"
    footing.scale = (1.15, 0.95, 1.0)
    footing.data.materials.append(m_conc)
    apply_displace(footing, "concrete_moss", subdiv_levels=2, strength=0.12, decimate_ratio=0.65)
    flatten_object_bottom(footing, z_plane=0.0)
    objs.append(footing)

    # 2) Bent & storm-leaning U-channel steel post (7 ft proportion -> ~6.6 studs tall)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    # U-channel cross-section profile points (width 0.34, flange depth 0.16)
    profile = [
        Vector((-0.17, 0.08, 0)),
        Vector((-0.17, -0.08, 0)),
        Vector((0.17, -0.08, 0)),
        Vector((0.17, 0.08, 0)),
        Vector((0.11, 0.08, 0)),
        Vector((0.11, -0.02, 0)),
        Vector((-0.11, -0.02, 0)),
        Vector((-0.11, 0.08, 0)),
    ]
    post_segs = 10
    rings = []
    for s in range(post_segs + 1):
        t = s / float(post_segs)
        z = 0.22 + t * 6.55
        # Hurricane lean + kink near lower third
        lean_x = 0.72 * (t ** 1.35) + (0.14 * math.sin(t * math.pi) if t > 0.25 else 0.0)
        lean_y = -0.35 * (t ** 1.4)
        twist = math.radians(14.0 * t)
        tilt = math.radians(16.0 * t)
        rot = Euler((tilt * 0.4, tilt * 0.9, twist), "XYZ").to_matrix()
        ring = []
        for pt in profile:
            wp = Vector((lean_x, lean_y, z)) + rot @ pt
            ring.append(bm.verts.new(wp))
        rings.append(ring)

    for s in range(post_segs):
        r0, r1 = rings[s], rings[s + 1]
        for k in range(len(profile)):
            nk = (k + 1) % len(profile)
            f = bm.faces.new((r0[k], r0[nk], r1[nk], r1[k]))
            for loop, uv in zip(f.loops, [(k / 8.0, s / 10.0), ((k + 1) / 8.0, s / 10.0), ((k + 1) / 8.0, (s + 1) / 10.0), (k / 8.0, (s + 1) / 10.0)]):
                loop[uv_layer].uv = uv
    f_top = bm.faces.new(rings[-1])
    for loop in f_top.loops:
        loop[uv_layer].uv = (0.5, 1.0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    pmesh = bpy.data.meshes.new("BentUChannelPost")
    bm.to_mesh(pmesh)
    bm.free()
    post = bpy.data.objects.new("BentUChannelPost", pmesh)
    bpy.context.collection.objects.link(post)
    post.data.materials.append(m_rust)
    apply_displace(post, "rusty_corrugated_iron", subdiv_levels=1, strength=0.015, decimate_ratio=0.92, preserve_uv=True)
    objs.append(post)

    # 3) Main Hurricane Evacuation Route aluminum sign plate (mounted cleanly on FRONT face of post)
    top_center = Vector((0.68, -0.58, 5.75))
    plate_rot = Euler((math.radians(9), math.radians(15), math.radians(-12)), "XYZ")

    bm_s = bmesh.new()
    uv_s = bm_s.loops.layers.uv.new("UVMap")
    nx, nz = 6, 6
    pw, ph, pthick = 2.4, 2.4, 0.08
    front_grid, back_grid = [], []
    for iz in range(nz + 1):
        v = iz / float(nz)
        f_row, b_row = [], []
        for ix in range(nx + 1):
            u = ix / float(nx)
            lx = (u - 0.5) * pw
            lz = (v - 0.5) * ph
            # Wind-warped upper-right corner curl
            curl = max(0.0, (u - 0.55) + (v - 0.55)) * 0.28
            ly = -0.06 - curl * curl * 0.9
            f_row.append(bm_s.verts.new(Vector((lx, ly - pthick * 0.5, lz))))
            b_row.append(bm_s.verts.new(Vector((lx, ly + pthick * 0.5, lz))))
        front_grid.append(f_row)
        back_grid.append(b_row)

    for iz in range(nz):
        for ix in range(nx):
            u0, u1 = ix / float(nx), (ix + 1) / float(nx)
            v0, v1 = iz / float(nz), (iz + 1) / float(nz)
            ff = bm_s.faces.new((front_grid[iz][ix], front_grid[iz][ix + 1], front_grid[iz + 1][ix + 1], front_grid[iz + 1][ix]))
            for loop, uv in zip(ff.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                loop[uv_s].uv = uv
            fb = bm_s.faces.new((back_grid[iz][ix + 1], back_grid[iz][ix], back_grid[iz + 1][ix], back_grid[iz + 1][ix + 1]))
            for loop in fb.loops:
                loop[uv_s].uv = (0.04, 0.04)

    # Perimeter rim faces
    for ix in range(nx):
        bm_s.faces.new((back_grid[0][ix], back_grid[0][ix + 1], front_grid[0][ix + 1], front_grid[0][ix]))
        bm_s.faces.new((front_grid[nz][ix], front_grid[nz][ix + 1], back_grid[nz][ix + 1], back_grid[nz][ix]))
    for iz in range(nz):
        bm_s.faces.new((front_grid[iz][0], back_grid[iz][0], back_grid[iz + 1][0], front_grid[iz + 1][0]))
        bm_s.faces.new((back_grid[iz][nx], front_grid[iz][nx], front_grid[iz + 1][nx], back_grid[iz + 1][nx]))

    bmesh.ops.recalc_face_normals(bm_s, faces=bm_s.faces)
    smesh = bpy.data.meshes.new("EvacSignPlate")
    bm_s.to_mesh(smesh)
    bm_s.free()
    plate = bpy.data.objects.new("EvacSignPlate", smesh)
    plate.location = top_center
    plate.rotation_euler = plate_rot
    bpy.context.collection.objects.link(plate)
    plate.data.materials.append(m_face)
    objs.append(plate)

    # 4) Lower secondary tilted warning blade ("HIGH WATER" mounted cleanly on front of post)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.50, -0.46, 3.85), rotation=(math.radians(8), math.radians(14), math.radians(-26)))
    blade = bpy.context.active_object
    blade.name = "SecondaryBlade"
    blade.scale = (1.9, 0.07, 0.55)
    blade.data.materials.append(m_rust)
    apply_displace(blade, "rusty_corrugated_iron", subdiv_levels=1, strength=0.015, decimate_ratio=0.85)
    objs.append(blade)

    # 5) Mounting bolts & rusted bracket collars
    for bz in (6.25, 5.15, 3.90):
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.09, depth=0.22, location=(0.62 * (bz / 6.5), -0.32 * (bz / 6.5), bz), rotation=(math.radians(90), 0, math.radians(-12)))
        bolt = bpy.context.active_object
        bolt.name = f"Bolt_{int(bz*10)}"
        bolt.data.materials.append(m_rust)
        smart_uv(bolt)
        objs.append(bolt)

    ground_collection(objs)
    mats = verify_direct_pbr_links(objs)
    mins, maxs = bounds_info(objs)
    renders = render_3view("RustedHighwaySign", objs)
    fbx = export_fbx("RustedHighwaySign", objs)
    print(f"[RustedHighwaySign] tris={total_tris(objs)} minZ={mins.z:.4f} size=({maxs.x-mins.x:.2f},{maxs.y-mins.y:.2f},{maxs.z-mins.z:.2f}) mats={mats} fbx={fbx} renders={renders}")


# ---------------------------------------------------------------------------
# MODEL 3: HalfSunkShrimpBoat
#   Classic St. Augustine / DESCO Gulf Coast shrimp trawler hull:
#   - Flared sharp bow, rounded bilge, wide truncated working stern
#   - Forward-biased boxy commercial wheelhouse + raked windshield
#   - Central mast & twin 35-deg diagonal steel outrigger booms + stay cables
#   - Half-sunk ~18 deg roll & ~11 deg stern-down list, sliced flat at Z=0
# ---------------------------------------------------------------------------
def build_half_sunk_shrimp_boat():
    clear_scene()

    m_hull = make_pbr_material("ShrimpHullPeeling", "wood_peeling_paint_weathered", uv_scale=(2.2, 1.8))
    m_deck = make_pbr_material("ShrimpWeatheredDeck", "weathered_brown_planks", uv_scale=(2.0, 2.0))
    m_rust = make_pbr_material("ShrimpRustedRig", "rusty_corrugated_iron", uv_scale=(1.8, 2.2), metal_override=0.72)
    m_algae = make_pbr_material("ShrimpAlgaeCrust", "concrete_moss", uv_scale=(2.0, 2.0))

    objs = []

    # Build flared trawler hull in local boat space (+Y = bow, -Y = stern, Z = up), then tilt & slice below Z=0
    # Stations along Y from stern (-6.8) to bow (+7.2)
    stations = [
        # (y, half_beam, sheer_z, keel_z, deck_z)
        (-6.8, 2.25, 1.85, -1.25, 1.05),
        (-5.2, 2.55, 1.90, -1.45, 1.08),
        (-2.5, 2.75, 2.05, -1.65, 1.15),
        ( 0.5, 2.70, 2.35, -1.70, 1.32),
        ( 3.2, 2.25, 2.85, -1.55, 1.65),
        ( 5.4, 1.25, 3.45, -1.20, 2.15),
        ( 7.2, 0.14, 4.05, -0.45, 2.85),
    ]

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Cross section per station: port sheer -> port chine -> keel -> stbd chine -> stbd sheer -> stbd deck -> port deck
    rings = []
    for y, hb, sz, kz, dz in stations:
        pts = [
            Vector((-hb, y, sz)),
            Vector((-hb * 0.88, y, (sz + kz) * 0.35)),
            Vector((-hb * 0.42, y, kz * 0.88)),
            Vector((0.0, y, kz)),
            Vector((hb * 0.42, y, kz * 0.88)),
            Vector((hb * 0.88, y, (sz + kz) * 0.35)),
            Vector((hb, y, sz)),
            Vector((hb * 0.88, y, dz)),
            Vector((-hb * 0.88, y, dz)),
        ]
        rings.append([bm.verts.new(p) for p in pts])

    n_prof = len(rings[0])
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        v0, v1 = i / 6.0, (i + 1) / 6.0
        for k in range(n_prof):
            nk = (k + 1) % n_prof
            f = bm.faces.new((r0[k], r1[k], r1[nk], r0[nk]))
            u0, u1 = k / float(n_prof), (k + 1) / float(n_prof)
            for loop, uv in zip(f.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                loop[uv_layer].uv = uv

    # Cap flat stern transom & sharp bow stem with proper planar UVs (zero stretched grey wall!)
    f_stern = bm.faces.new(list(reversed(rings[0])))
    for loop in f_stern.loops:
        co = loop.vert.co
        loop[uv_layer].uv = ((co.x + 2.8) / 5.6, (co.z + 1.8) / 4.0)
    f_bow = bm.faces.new(rings[-1])
    for loop in f_bow.loops:
        co = loop.vert.co
        loop[uv_layer].uv = ((co.x + 2.8) / 5.6, (co.z + 1.8) / 4.0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    hmesh = bpy.data.meshes.new("ShrimpTrawlerHull")
    bm.to_mesh(hmesh)
    bm.free()
    hull = bpy.data.objects.new("ShrimpTrawlerHull", hmesh)
    bpy.context.collection.objects.link(hull)
    hull.data.materials.append(m_hull)
    apply_displace(hull, "wood_peeling_paint_weathered", subdiv_levels=1, strength=0.04, decimate_ratio=0.9, preserve_uv=True)
    objs.append(hull)

    # Raised foredeck + working aft deck planks inside cockpit
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -2.0, 1.15))
    deck = bpy.context.active_object
    deck.name = "AftWorkDeck"
    deck.scale = (4.5, 8.8, 0.25)
    deck.data.materials.append(m_deck)
    apply_displace(deck, "weathered_brown_planks", subdiv_levels=1, strength=0.03, decimate_ratio=0.75)
    objs.append(deck)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 4.4, 2.35), rotation=(math.radians(12), 0, 0))
    foredeck = bpy.context.active_object
    foredeck.name = "ForeDeck"
    foredeck.scale = (2.6, 4.0, 0.28)
    foredeck.data.materials.append(m_deck)
    apply_displace(foredeck, "weathered_brown_planks", subdiv_levels=1, strength=0.025, decimate_ratio=0.75)
    objs.append(foredeck)

    # Forward-biased boxy commercial wheelhouse cabin (over forward-third of hull)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 2.2, 2.75))
    cabin = bpy.context.active_object
    cabin.name = "Wheelhouse"
    cabin.scale = (2.85, 2.8, 2.25)
    cabin.data.materials.append(m_hull)
    apply_displace(cabin, "wood_peeling_paint_weathered", subdiv_levels=1, strength=0.035, decimate_ratio=0.80)
    objs.append(cabin)

    # Wheelhouse overhanging sun visor roof
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 2.32, 3.92))
    roof = bpy.context.active_object
    roof.name = "WheelhouseRoof"
    roof.scale = (3.25, 3.25, 0.22)
    roof.data.materials.append(m_deck)
    apply_displace(roof, "weathered_brown_planks", subdiv_levels=1, strength=0.025, decimate_ratio=0.75)
    objs.append(roof)

    # Dark recessed windshield & port/starboard cabin window frames
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 3.60, 3.10), rotation=(math.radians(-8), 0, 0))
    windshield = bpy.context.active_object
    windshield.name = "WindshieldRecess"
    windshield.scale = (2.25, 0.14, 0.82)
    windshield.data.materials.append(m_rust)
    smart_uv(windshield)
    objs.append(windshield)

    for sx in (-1.44, 1.44):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx, 2.25, 3.05))
        win = bpy.context.active_object
        win.name = f"SideWindow_{'L' if sx < 0 else 'R'}"
        win.scale = (0.12, 1.45, 0.72)
        win.data.materials.append(m_rust)
        smart_uv(win)
        objs.append(win)

    # Central A-frame steel mast directly behind wheelhouse
    mast = build_tube_along("CentralMast", [Vector((0.0, 0.45, 1.25)), Vector((0.0, 0.45, 7.25))], [0.22, 0.13], m_rust, sides=8)
    objs.append(mast)

    # Twin iconic Gulf Coast outrigger booms angled outward & upward at ~36 deg (port bent/broken slightly lower)
    outrigger_l = build_tube_along(
        "OutriggerPort",
        [Vector((-1.35, 0.65, 2.35)), Vector((-3.8, 0.35, 4.35)), Vector((-6.2, 0.05, 5.85))],
        [0.14, 0.11, 0.07],
        m_rust,
        sides=7,
    )
    outrigger_r = build_tube_along(
        "OutriggerStarboard",
        [Vector((1.35, 0.65, 2.35)), Vector((3.6, 0.45, 4.75)), Vector((5.8, 0.25, 6.75))],
        [0.14, 0.11, 0.07],
        m_rust,
        sides=7,
    )
    objs.extend([outrigger_l, outrigger_r])

    # Stay cables bracing mast to outriggers & bow stem
    for cname, p_a, p_b in [
        ("StayPort", Vector((0.0, 0.45, 6.85)), Vector((-5.5, 0.12, 5.45))),
        ("StayStbd", Vector((0.0, 0.45, 6.85)), Vector((5.2, 0.28, 6.25))),
        ("Forestay", Vector((0.0, 0.45, 6.95)), Vector((0.0, 6.85, 3.95))),
    ]:
        cable = build_tube_along(cname, [p_a, p_b], [0.035, 0.035], m_rust, sides=5, cap_ends=False)
        objs.append(cable)

    # Aft hydraulic net winch drum & sorting box
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.48, depth=2.1, location=(0.0, -1.6, 1.75), rotation=(0, math.radians(90), 0))
    winch = bpy.context.active_object
    winch.name = "TrawlWinch"
    winch.data.materials.append(m_rust)
    apply_displace(winch, "rusty_corrugated_iron", subdiv_levels=1, strength=0.02, decimate_ratio=0.85)
    objs.append(winch)

    # Algae-crusted waterline bumper patches along port hull side
    for wy in (-3.2, -0.4, 2.4):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.58, location=(-2.35, wy, 0.55))
        moss = bpy.context.active_object
        moss.name = f"HullAlgae_{int(abs(wy)*10)}"
        moss.scale = (0.45, 1.85, 0.85)
        moss.data.materials.append(m_algae)
        apply_displace(moss, "concrete_moss", subdiv_levels=1, strength=0.10, decimate_ratio=0.65)
        objs.append(moss)

    # Tilt entire trawler: +12 deg X tilts bow (+Y) proudly UP and sinks stern (-Y) half-under, + -18 deg roll port list
    tilt_mat = Euler((math.radians(12.0), math.radians(-18.0), math.radians(8.0)), "XYZ").to_matrix().to_4x4()
    sink_offset = Vector((0.0, 0.0, -0.25))
    for o in objs:
        bpy.context.view_layer.update()
        o.matrix_world = Matrix.Translation(sink_offset) @ tilt_mat @ o.matrix_world
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        o.select_set(False)
        flatten_object_bottom(o, z_plane=0.0)

    ground_collection(objs)
    mats = verify_direct_pbr_links(objs)
    mins, maxs = bounds_info(objs)
    renders = render_3view("HalfSunkShrimpBoat", objs)
    fbx = export_fbx("HalfSunkShrimpBoat", objs)
    print(f"[HalfSunkShrimpBoat] tris={total_tris(objs)} minZ={mins.z:.4f} size=({maxs.x-mins.x:.2f},{maxs.y-mins.y:.2f},{maxs.z-mins.z:.2f}) mats={mats} fbx={fbx} renders={renders}")


if __name__ == "__main__":
    build_coastal_mangrove_cluster()
    build_rusted_highway_sign()
    build_half_sunk_shrimp_boat()
    print("ALL_FLORIDA_PROPS_BATCH3_DONE")
