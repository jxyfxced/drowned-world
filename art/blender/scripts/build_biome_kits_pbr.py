r"""
Headless Blender 5.3.0 — Real CC0 PBR + Displace Biome & Underwater Scenery Kit
Guided directly by our Nano Banana 3 architectural concept sheets:
  - frostbite_cove_reference_sheet (Snow Biome)
  - flooded_coastal_boss_arenas_sheet (SuperMart / FireStation / Lighthouse)
  - tropical_flooded_biomes_reference (Splash Cove / Gator Golf / Shrimp Wharf / Seabed)

Builds 6 true-3D Displaced CC0 PBR Biome & Underwater assets using C:\drowned-world\art\blender\pbr_library\:
  1. BiomeGlacierMassif    (Sculpted granite-and-ice glacier cliff massif + submerged root extension)
  2. BiomeFrostPine        (Sculpted bark_brown_02 trunk + layered drooping snow-draped pine cones)
  3. BiomeRockFoundation   (Massive pitted mossy coastal rock sea-stack descending to seabed -44 studs)
  4. BiomePilingsPier      (Heavy concrete + weathered plank piling foundation descending to seabed)
  5. BiomeOpenGantry       (Tall open-sky rusted steel floodlight truss gantry - never blocks camera/boss)
  6. BiomeUnderwaterReef   (Seabed coral-moss rubble, sunken pipe, boulders & kelp blades)

AllShaderNodeTexImage links plug DIRECTLY into Principled BSDF (ZERO Mix/Math nodes) so FBX embeds textures cleanly.
Exports 3-view PNGs to art/blender/renders/ and FBXs to art/blender/exports/.

Run:
  "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python art/blender/scripts/build_biome_kits_pbr.py
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Euler

PBR_ROOT = r"C:\drowned-world\art\blender\pbr_library"
EXPORT_DIR = r"C:\Users\glory\Downloads\drowned-world\drowned-world\art\blender\exports"
RENDER_DIR = r"C:\Users\glory\Downloads\drowned-world\drowned-world\art\blender\renders"

os.makedirs(EXPORT_DIR, exist_ok=True)
os.makedirs(RENDER_DIR, exist_ok=True)

ALLOWED_PACKS = {
    "wood_peeling_paint_weathered",
    "weathered_brown_planks",
    "rusty_corrugated_iron",
    "concrete_moss",
    "bark_brown_02",
    "rock_pitted_mossy",
    "brown_mud_rocks_01",
    "_generated_palm_frond",
}

random.seed(5109)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def find_map(pack: str, prefix: str):
    assert pack in ALLOWED_PACKS, f"Disallowed pack: {pack}"
    folder = os.path.join(PBR_ROOT, pack)
    if not os.path.isdir(folder):
        return None
    for fname in os.listdir(folder):
        if fname.lower().startswith(prefix.lower()):
            return os.path.join(folder, fname)
    return None


def load_image(path: str, colorspace: str = "sRGB", unique_tag: str = ""):
    if not path or not os.path.isfile(path):
        return None
    img = bpy.data.images.load(path, check_existing=False)
    if unique_tag:
        img.name = unique_tag + "_" + os.path.basename(path)
    try:
        if max(img.size[0], img.size[1]) > 1024:
            img.scale(1024, 1024)
    except Exception:
        pass
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    try:
        img.pack()
    except Exception:
        pass
    return img


def make_pbr_mat(name: str, pack: str, uv_scale=(1.0, 1.0), metal_val=None, rough_default=None, nor_str=1.2):
    """Strict direct ShaderNodeTexImage -> Principled BSDF (for Studio FBX texture embedding)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    diff = find_map(pack, "Diffuse")
    if diff:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = load_image(diff, "sRGB", name + "_c")
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
        nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])

    rough = find_map(pack, "Rough")
    if rough:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = load_image(rough, "Non-Color", name + "_r")
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
        nt.links.new(t.outputs["Color"], bsdf.inputs["Roughness"])
    elif rough_default is not None:
        bsdf.inputs["Roughness"].default_value = rough_default

    if metal_val is not None:
        bsdf.inputs["Metallic"].default_value = metal_val

    nor = find_map(pack, "nor_gl")
    if nor:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = load_image(nor, "Non-Color", name + "_n")
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = nor_str
        nt.links.new(t.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def _save_np_png(arr_rgb, path: str, colorspace: str):
    import numpy as np

    h, w, _ = arr_rgb.shape
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(arr_rgb, 0.0, 1.0)
    img = bpy.data.images.new(os.path.basename(path) + "_gen", width=w, height=h, alpha=False)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def make_solid_baked_pbr(name: str, rgb: tuple, rough=0.35, metal=0.0, seed=1):
    """Generates 256x256 PNG maps in EXPORT_DIR/biome_tex via native bpy.data.images (no PIL needed)."""
    import numpy as np

    tex_dir = os.path.join(EXPORT_DIR, "biome_tex")
    os.makedirs(tex_dir, exist_ok=True)
    col_p = os.path.join(tex_dir, f"{name}_Diffuse.png")
    rgh_p = os.path.join(tex_dir, f"{name}_Rough.png")
    nor_p = os.path.join(tex_dir, f"{name}_Normal.png")

    if not os.path.exists(col_p):
        sz = 256
        rng = np.random.default_rng(seed)
        ys, xs = np.mgrid[0:sz, 0:sz]
        n = (
            np.sin(xs * 0.14 + rng.uniform(0, 6)) * np.cos(ys * 0.14 + rng.uniform(0, 6)) * 0.5
            + rng.normal(0, 0.25, (sz, sz))
        )
        n = np.clip(n * 0.08 + 1.0, 0.78, 1.15)
        base = np.zeros((sz, sz, 3), dtype=np.float32)
        for ch in range(3):
            base[:, :, ch] = np.clip(rgb[ch] * n, 0.0, 1.0)
        _save_np_png(base, col_p, "sRGB")

        r_val = np.clip(rough + (n - 1.0) * 0.4, 0.05, 0.96).astype(np.float32)
        _save_np_png(np.stack([r_val, r_val, r_val], axis=-1), rgh_p, "Non-Color")

        gx = np.gradient(n, axis=1) * 18.0
        gy = np.gradient(n, axis=0) * 18.0
        nz = np.ones_like(gx)
        norm = np.sqrt(gx * gx + gy * gy + nz * nz)
        nmap = np.stack([((-gx / norm) * 0.5 + 0.5), ((-gy / norm) * 0.5 + 0.5), ((nz / norm) * 0.5 + 0.5)], axis=-1)
        _save_np_png(np.clip(nmap, 0.0, 1.0).astype(np.float32), nor_p, "Non-Color")

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = metal
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    t_c = nt.nodes.new("ShaderNodeTexImage")
    t_c.image = load_image(col_p, "sRGB", name + "_dc")
    nt.links.new(t_c.outputs["Color"], bsdf.inputs["Base Color"])

    t_r = nt.nodes.new("ShaderNodeTexImage")
    t_r.image = load_image(rgh_p, "Non-Color", name + "_dr")
    nt.links.new(t_r.outputs["Color"], bsdf.inputs["Roughness"])

    t_n = nt.nodes.new("ShaderNodeTexImage")
    t_n.image = load_image(nor_p, "Non-Color", name + "_dn")
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 0.85
    nt.links.new(t_n.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def smart_uv(obj, cube_size=4.0):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=cube_size)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)


def displace_with_pack(obj, pack: str, subdiv=2, strength=0.35, decimate=0.65, uv_size=4.0):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    smart_uv(obj, cube_size=uv_size)

    if subdiv > 0:
        s = obj.modifiers.new("Subsurf", "SUBSURF")
        s.subdivision_type = "SIMPLE"
        s.levels = subdiv
        s.render_levels = subdiv
        bpy.ops.object.modifier_apply(modifier=s.name)

    disp_path = find_map(pack, "Displacement")
    tex = bpy.data.textures.new("Disp_" + pack + "_" + obj.name, type="IMAGE" if disp_path else "CLOUDS")
    if disp_path:
        tex.image = load_image(disp_path, "Non-Color", "d_" + obj.name)
    dm = obj.modifiers.new("Displace", "DISPLACE")
    dm.texture = tex
    dm.texture_coords = "UV"
    dm.strength = strength
    dm.mid_level = 0.5
    bpy.ops.object.modifier_apply(modifier=dm.name)

    if decimate < 0.99:
        dec = obj.modifiers.new("Decimate", "DECIMATE")
        dec.ratio = decimate
        bpy.ops.object.modifier_apply(modifier=dec.name)

    bpy.ops.object.shade_smooth()
    obj.select_set(False)


def finalize_and_export(name: str, objs: list):
    """Ground model minZ == 0 (if requested) or preserve Z, verify PBR links, render 3 views, export FBX."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        for slot in o.material_slots:
            m = slot.material
            assert m, f"{name}: missing material"
            bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            assert bsdf and bsdf.inputs["Base Color"].is_linked and bsdf.inputs["Roughness"].is_linked, f"{name}/{m.name} missing PBR links"
            assert bsdf.inputs["Base Color"].links[0].from_node.type == "TEX_IMAGE"
            assert bsdf.inputs["Roughness"].links[0].from_node.type == "TEX_IMAGE"

    # Ground group so lowest vertex touches Z=0
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    min_z = min(p.z for p in pts)
    cx = (min(p.x for p in pts) + max(p.x for p in pts)) * 0.5
    cy = (min(p.y for p in pts) + max(p.y for p in pts)) * 0.5
    for o in objs:
        o.location = (o.location.x - cx, o.location.y - cy, o.location.z - min_z)
    bpy.context.view_layer.update()

    # 3-view render verification (Workbench/EEVEE fast shaded PBR check)
    render_3_views(name, objs)

    # Export FBX
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    fbx_path = os.path.join(EXPORT_DIR, f"{name}.fbx")
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=True,
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL",
        axis_forward="-Z",
        axis_up="Y",
        bake_space_transform=True,
        object_types={"MESH"},
        use_mesh_modifiers=True,
        mesh_smooth_type="FACE",
        path_mode="COPY",
        embed_textures=True,
    )
    tris = sum(len(o.data.polygons) for o in objs)
    sz_mb = os.path.getsize(fbx_path) / (1024 * 1024)
    print(f"[EXPORTED] {name}.fbx | parts={len(objs)} tris={tris} size={sz_mb:.2f}MB")


def render_3_views(name: str, objs: list):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items else "CYCLES"
    if scene.render.engine == "CYCLES":
        scene.cycles.samples = 16
        scene.cycles.use_denoising = True
    scene.render.resolution_x = 640
    scene.render.resolution_y = 480

    w = bpy.data.worlds.new("PreviewW")
    scene.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.45, 0.62, 0.80, 1.0)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9

    bpy.ops.object.light_add(type="SUN", location=(25, -30, 40))
    sun = bpy.context.active_object
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(48), math.radians(15), math.radians(-30))

    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (mn + mx) * 0.5
    span = max((mx - mn).length, 4.0)

    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    scene.camera = cam
    cam.data.lens = 35
    cam.data.clip_end = 1000.0

    views = {
        "front": Vector((0, -span * 1.35, span * 0.12)),
        "side": Vector((span * 1.35, 0, span * 0.12)),
        "3quarter": Vector((span * 0.95, -span * 0.95, span * 0.52)),
    }
    for label, off in views.items():
        cam.location = ctr + off
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(RENDER_DIR, f"{name}_{label}.png")
        bpy.ops.render.render(write_still=True)

    # Remove preview cam/light so they aren't left in scene
    bpy.data.objects.remove(cam, do_unlink=True)
    bpy.data.objects.remove(sun, do_unlink=True)


# ------------------------------------------------------------------
# Model 1: BiomeGlacierMassif (Sculpted rocky snow cliff + translucent ice spires + underwater root!)
# Height ~44 units total (bottom ~ -26 underground, waterline 26, top peaks +18 -> scaled in Studio)
# ------------------------------------------------------------------
def build_glacier_massif():
    clear_scene()
    m_rock = make_pbr_mat("GlacierRock", "rock_pitted_mossy", uv_scale=(1.0, 1.0), nor_str=1.3)
    m_snow = make_solid_baked_pbr("GlacierSnow", (0.90, 0.96, 1.0), rough=0.46, seed=11)
    m_ice = make_solid_baked_pbr("GlacierIce", (0.34, 0.78, 0.99), rough=0.14, seed=12)
    m_deep = make_solid_baked_pbr("GlacierDeepIce", (0.14, 0.48, 0.84), rough=0.20, seed=14)

    objs = []
    # 1. Submerged granite seabed root (stays mostly below waterline Z 0..14!)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=8.6, location=(0, 0, 7.0))
    cliff = bpy.context.active_object
    cliff.name = "SubmergedRockFoot"
    cliff.scale = (1.32, 1.12, 0.72)
    displace_with_pack(cliff, "rock_pitted_mossy", subdiv=1, strength=1.1, decimate=0.45, uv_size=8.0)
    cliff.data.materials.append(m_rock)
    objs.append(cliff)

    # 2. Faceted sapphire glacier ice body towering cleanly above the rock foundation (Z 10..26)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=8.2, location=(-0.6, 0.0, 17.5))
    ice_core = bpy.context.active_object
    ice_core.name = "GlacierCore"
    ice_core.scale = (1.28, 1.02, 1.05)
    displace_with_pack(ice_core, "concrete_moss", subdiv=1, strength=0.95, decimate=0.42, uv_size=5.0)
    ice_core.data.materials.append(m_deep)
    objs.append(ice_core)

    # 3. Drifting snow shelf draped across upper glacier crown
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=8.0, location=(1.4, 0.5, 22.8))
    sn = bpy.context.active_object
    sn.name = "SnowCapMass"
    sn.scale = (1.32, 1.08, 0.45)
    displace_with_pack(sn, "brown_mud_rocks_01", subdiv=1, strength=0.75, decimate=0.48, uv_size=6.0)
    sn.data.materials.append(m_snow)
    objs.append(sn)

    # 4. Towering crystalline blue glacier spires jutting visibly upward (and plunged below)
    spire_specs = [
        (-4.8, -1.6, 26.5, 3.2, 17.5, (0.14, -0.08, 0.3)),
        (-1.2, -4.4, 24.5, 2.6, 15.0, (-0.12, 0.16, 0.9)),
        (-6.2, 2.5, 22.5, 2.8, 14.5, (0.18, 0.12, -0.4)),
        (5.4, 2.8, 23.0, 2.7, 15.5, (-0.15, -0.1, 1.2)),
        (2.0, -3.0, 28.5, 2.4, 19.0, (0.06, -0.05, 2.1)),
        (-4.2, -0.5, 6.0, 3.4, 13.0, (2.95, 0.18, 0.4)),
    ]
    for i, (sx, sy, sz, sr, sh_z, rot) in enumerate(spire_specs):
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=sr, radius2=0.14, depth=sh_z, location=(sx, sy, sz), rotation=rot)
        sp = bpy.context.active_object
        sp.name = f"IceSpire_{i}"
        displace_with_pack(sp, "concrete_moss", subdiv=1, strength=0.28, decimate=0.82, uv_size=4.0)
        sp.data.materials.append(m_ice)
        objs.append(sp)

    finalize_and_export("BiomeGlacierMassif", objs)


# ------------------------------------------------------------------
# Model 2: BiomeFrostPine (Organic conical Christmas pine with bark_brown_02 + snow boughs)
# ------------------------------------------------------------------
def build_frost_pine():
    clear_scene()
    m_bark = make_pbr_mat("PineBark", "bark_brown_02", uv_scale=(1.5, 2.5), nor_str=1.2)
    m_needle = make_solid_baked_pbr("PineNeedles", (0.06, 0.24, 0.12), rough=0.82, seed=21)
    m_snow = make_solid_baked_pbr("PineSnow", (0.88, 0.95, 1.0), rough=0.55, seed=22)

    objs = []
    # Displaced tapered trunk with splayed root base
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=1.15, radius2=0.22, depth=13.0, location=(0, 0, 6.5))
    tr = bpy.context.active_object
    tr.name = "PineTrunk"
    displace_with_pack(tr, "bark_brown_02", subdiv=1, strength=0.14, decimate=0.75, uv_size=2.5)
    tr.data.materials.append(m_bark)
    objs.append(tr)

    # 5 fluted organically scalloped conifer bough cones + heavy top snow caps
    tiers = [
        (4.6, 4.8, 3.6),
        (6.8, 4.0, 3.4),
        (9.0, 3.2, 3.0),
        (11.1, 2.4, 2.7),
        (13.0, 1.6, 2.3),
    ]
    for i, (tz, rad, depth) in enumerate(tiers):
        bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=rad, radius2=0.18, depth=depth, location=(0, 0, tz))
        bg = bpy.context.active_object
        bg.name = f"PineBough_{i}"
        # Scallop outer rim vertices in bmesh to look like natural overhanging branches!
        bm = bmesh.new()
        bm.from_mesh(bg.data)
        for v in bm.verts:
            if v.co.z < -depth * 0.15:
                ang = math.atan2(v.co.y, v.co.x) + i * 0.55
                flute = 1.0 + 0.18 * math.sin(ang * 7.0)
                v.co.x *= flute
                v.co.y *= flute
                v.co.z -= abs(math.sin(ang * 7.0)) * 0.35
        bm.to_mesh(bg.data)
        bm.free()
        smart_uv(bg, 3.0)
        bpy.ops.object.shade_smooth()
        bg.data.materials.append(m_needle)
        objs.append(bg)

        # Snow drape tier nested cleanly just above each needle skirt
        bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=rad * 0.90, radius2=0.16, depth=depth * 0.65, location=(0, 0, tz + depth * 0.22))
        sc = bpy.context.active_object
        sc.name = f"PineSnowCap_{i}"
        bm2 = bmesh.new()
        bm2.from_mesh(sc.data)
        for v in bm2.verts:
            if v.co.z < 0:
                ang = math.atan2(v.co.y, v.co.x) + i * 0.55
                flute = 1.0 + 0.14 * math.sin(ang * 7.0)
                v.co.x *= flute
                v.co.y *= flute
        bm2.to_mesh(sc.data)
        bm2.free()
        smart_uv(sc, 3.0)
        bpy.ops.object.shade_smooth()
        sc.data.materials.append(m_snow)
        objs.append(sc)

    finalize_and_export("BiomeFrostPine", objs)


# ------------------------------------------------------------------
# Model 3: BiomeRockFoundation (Mossy coastal sea-stack / reef island base extending deep underwater)
# ------------------------------------------------------------------
def build_rock_foundation():
    clear_scene()
    m_rock = make_pbr_mat("CoastalReefRock", "rock_pitted_mossy", uv_scale=(0.85, 0.85), nor_str=1.35)
    m_mud = make_pbr_mat("CoastalMudBase", "brown_mud_rocks_01", uv_scale=(0.9, 0.9), nor_str=1.25)
    m_moss = make_pbr_mat("CoastalMossCrown", "concrete_moss", uv_scale=(0.95, 0.95), nor_str=1.2)

    objs = []
    # Craggy sculpted coastal sea-stack massif (organic boulders & ledges instead of flat cylinder)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=12.5, location=(0, 0, 12.0))
    base = bpy.context.active_object
    base.name = "ReefCore"
    base.scale = (1.15, 1.02, 1.1)
    displace_with_pack(base, "rock_pitted_mossy", subdiv=1, strength=1.8, decimate=0.45, uv_size=10.0)
    base.data.materials.append(m_rock)
    objs.append(base)

    # Mossy craggy ledge shoulders around rim
    for i, (ang, r, pz, sc) in enumerate([(0.3, 10.5, 10.5, 5.4), (2.2, 9.8, 13.0, 5.0), (4.4, 10.2, 9.8, 5.6)]):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=sc, location=(math.cos(ang) * r, math.sin(ang) * r, pz))
        b = bpy.context.active_object
        b.name = f"ReefBoulder_{i}"
        b.scale = (1.3, 0.95, 1.2)
        displace_with_pack(b, "brown_mud_rocks_01", subdiv=1, strength=0.95, decimate=0.5, uv_size=6.0)
        b.data.materials.append(m_mud if i % 2 == 0 else m_moss)
        objs.append(b)

    finalize_and_export("BiomeRockFoundation", objs)


# ------------------------------------------------------------------
# Model 4: BiomeCoastalPilings (Heavy moss-concrete piers + weathered timber dock pilings & bracing down to seabed)
# ------------------------------------------------------------------
def build_coastal_pilings():
    clear_scene()
    m_conc = make_pbr_mat("MossConcretePier", "concrete_moss", uv_scale=(2.0, 2.5), nor_str=1.3)
    m_wood = make_pbr_mat("WeatheredPierWood", "weathered_brown_planks", uv_scale=(1.5, 3.0), nor_str=1.2)
    m_rust = make_pbr_mat("PierRustBrace", "rusty_corrugated_iron", uv_scale=(1.5, 1.5), metal_val=0.75, nor_str=1.15)

    objs = []
    # Main concrete pier footings
    for ix, px in enumerate((-4.5, 4.5)):
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=1.55, depth=18.0, location=(px, 0, 9.0))
        c = bpy.context.active_object
        c.name = f"ConcretePiling_{ix}"
        displace_with_pack(c, "concrete_moss", subdiv=1, strength=0.14, decimate=0.65, uv_size=3.5)
        c.data.materials.append(m_conc)
        objs.append(c)

    # Secondary heavy timber pilings + concrete footing collars
    for ix, (px, py) in enumerate([(-4.5, -4.8), (4.5, -4.8), (-4.5, 4.8), (4.5, 4.8)]):
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.68, depth=20.0, location=(px, py, 10.0))
        tp = bpy.context.active_object
        tp.name = f"TimberPiling_{ix}"
        displace_with_pack(tp, "bark_brown_02", subdiv=1, strength=0.08, decimate=0.65, uv_size=3.0)
        tp.data.materials.append(m_wood)
        objs.append(tp)

    # Cross-beams & diagonal steel/iron braces tying pilings into one rigid coastal sub-structure
    for bz in (6.5, 14.5):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, bz))
        bm = bpy.context.active_object
        bm.name = f"CrossGirder_{bz}"
        bm.scale = (11.2, 11.2, 0.9)
        displace_with_pack(bm, "weathered_brown_planks", subdiv=1, strength=0.05, decimate=0.8, uv_size=3.0)
        bm.data.materials.append(m_wood)
        objs.append(bm)

    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 10.5), rotation=(0, math.radians(38), 0))
    br = bpy.context.active_object
    br.name = "DiagBrace"
    br.scale = (11.0, 0.45, 0.55)
    smart_uv(br, 2.0)
    br.data.materials.append(m_rust)
    objs.append(br)

    finalize_and_export("BiomeCoastalPilings", objs)


# ------------------------------------------------------------------
# Model 5: BiomeOpenGantry (Tall open-sky rusted steel truss arch + industrial lamp housings)
# ------------------------------------------------------------------
def build_open_gantry():
    clear_scene()
    m_rust = make_pbr_mat("GantryRust", "rusty_corrugated_iron", uv_scale=(2.0, 2.0), metal_val=0.8, nor_str=1.25)
    m_conc = make_pbr_mat("GantryFoot", "concrete_moss", uv_scale=(1.5, 1.5), nor_str=1.2)
    m_bulb = make_solid_baked_pbr("GantryLampFace", (1.0, 0.88, 0.58), rough=0.15, seed=51)

    objs = []
    # Tall twin lattice towers (x = -12, +12; height = 22) + concrete footings
    for side in (-1, 1):
        cx = side * 12.0
        bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, 0, 1.2))
        foot = bpy.context.active_object
        foot.name = f"Foot_{side}"
        foot.scale = (2.6, 2.6, 2.4)
        displace_with_pack(foot, "concrete_moss", subdiv=1, strength=0.06, decimate=0.8, uv_size=2.0)
        foot.data.materials.append(m_conc)
        objs.append(foot)

        for rx in (-0.65, 0.65):
            for ry in (-0.65, 0.65):
                bpy.ops.mesh.primitive_cube_add(size=1, location=(cx + rx, ry, 12.0))
                col = bpy.context.active_object
                col.name = f"Col_{side}_{rx}_{ry}"
                col.scale = (0.28, 0.28, 20.0)
                smart_uv(col, 2.0)
                col.data.materials.append(m_rust)
                objs.append(col)

    # Overhead horizontal open truss bridge (no roof blocking!) + 4 downward industrial floodlight hoods
    for hz in (20.2, 22.0):
        for ry in (-0.65, 0.65):
            bpy.ops.mesh.primitive_cube_add(size=1, location=(0, ry, hz))
            chord = bpy.context.active_object
            chord.name = f"Chord_{hz}_{ry}"
            chord.scale = (25.6, 0.3, 0.32)
            smart_uv(chord, 2.0)
            chord.data.materials.append(m_rust)
            objs.append(chord)

    for ix in range(-9, 10, 3):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(ix, 0, 21.1), rotation=(0, math.radians(38 * (1 if ix % 2 == 0 else -1)), 0))
        d = bpy.context.active_object
        d.name = f"Web_{ix}"
        d.scale = (0.22, 1.2, 2.4)
        smart_uv(d, 2.0)
        d.data.materials.append(m_rust)
        objs.append(d)

    for lx in (-7.5, -2.5, 2.5, 7.5):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(lx, 0, 19.6))
        hood = bpy.context.active_object
        hood.name = f"LampHood_{lx}"
        hood.scale = (1.8, 1.4, 0.7)
        smart_uv(hood, 1.5)
        hood.data.materials.append(m_rust)
        objs.append(hood)

        bpy.ops.mesh.primitive_cube_add(size=1, location=(lx, 0, 19.15))
        lens = bpy.context.active_object
        lens.name = f"LampLens_{lx}"
        lens.scale = (1.4, 1.0, 0.2)
        smart_uv(lens, 1.5)
        lens.data.materials.append(m_bulb)
        objs.append(lens)

    finalize_and_export("BiomeOpenGantry", objs)


# ------------------------------------------------------------------
# Model 6: BiomeUnderwaterReef (Sunken concrete slab, rusted pipe, mossy coral rock & swaying kelp cluster)
# ------------------------------------------------------------------
def build_underwater_reef():
    clear_scene()
    m_rock = make_pbr_mat("SeabedRock", "rock_pitted_mossy", uv_scale=(2.0, 2.0), nor_str=1.3)
    m_conc = make_pbr_mat("SunkenSlab", "concrete_moss", uv_scale=(1.8, 1.8), nor_str=1.25)
    m_rust = make_pbr_mat("SunkenPipe", "rusty_corrugated_iron", uv_scale=(2.0, 2.0), metal_val=0.72, nor_str=1.2)
    m_kelp = make_pbr_mat("SeabedKelp", "_generated_palm_frond", uv_scale=(1.0, 1.0), nor_str=1.0)
    m_coral = make_solid_baked_pbr("ReefCoral", (0.20, 0.85, 0.78), rough=0.45, seed=61)

    objs = []
    # Base rocky seabed shelf (flatter profile so sunken rubble, pipe, and coral pop!)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=6.4, location=(0, 0, 0.7))
    shelf = bpy.context.active_object
    shelf.name = "SeabedShelf"
    shelf.scale = (1.42, 1.18, 0.24)
    displace_with_pack(shelf, "rock_pitted_mossy", subdiv=1, strength=0.45, decimate=0.45, uv_size=6.0)
    shelf.data.materials.append(m_rock)
    objs.append(shelf)

    # Half-buried tilted concrete highway rubble slab
    bpy.ops.mesh.primitive_cube_add(size=1, location=(-2.2, 1.2, 2.7), rotation=(math.radians(24), math.radians(-18), math.radians(32)))
    slab = bpy.context.active_object
    slab.name = "SunkenConcreteSlab"
    slab.scale = (6.6, 4.4, 1.1)
    displace_with_pack(slab, "concrete_moss", subdiv=1, strength=0.22, decimate=0.55, uv_size=3.0)
    slab.data.materials.append(m_conc)
    objs.append(slab)

    # Rusted sunken industrial drainage pipe
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=1.1, depth=8.0, location=(2.6, -1.0, 2.6), rotation=(math.radians(78), 0, math.radians(-28)))
    pipe = bpy.context.active_object
    pipe.name = "SunkenDrainPipe"
    displace_with_pack(pipe, "rusty_corrugated_iron", subdiv=1, strength=0.08, decimate=0.7, uv_size=3.0)
    pipe.data.materials.append(m_rust)
    objs.append(pipe)

    # Vibrant reef coral fans
    for ci, (cx, cy, cz, cr) in enumerate([(1.2, 2.2, 3.6, 1.35), (-1.4, -2.5, 3.3, 1.2), (3.5, 1.6, 3.1, 1.1)]):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=cr, location=(cx, cy, cz))
        cor = bpy.context.active_object
        cor.name = f"Coral_{ci}"
        cor.scale = (1.3, 0.65, 1.1)
        displace_with_pack(cor, "concrete_moss", subdiv=1, strength=0.24, decimate=0.5, uv_size=1.8)
        cor.data.materials.append(m_coral)
        objs.append(cor)

    # Tall undulating sea kelp stalks
    for ki, (kx, ky, kh, krot) in enumerate([(-4.0, -1.5, 8.5, 0.2), (-3.2, 2.8, 7.2, 1.4), (4.2, -2.2, 9.2, 2.6), (0.5, -3.6, 6.8, 4.1)]):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(kx, ky, 1.8 + kh * 0.5), rotation=(math.radians(8), math.radians(-6), krot))
        kp = bpy.context.active_object
        kp.name = f"KelpBlade_{ki}"
        kp.scale = (0.75, 0.14, kh)
        bm = bmesh.new()
        bm.from_mesh(kp.data)
        bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=5, use_grid_fill=True)
        for v in bm.verts:
            v.co.x += math.sin(v.co.z * 1.1 + ki) * 0.55
            v.co.y += math.cos(v.co.z * 0.9 + ki) * 0.35
        bm.to_mesh(kp.data)
        bm.free()
        smart_uv(kp, 2.0)
        bpy.ops.object.shade_smooth()
        kp.data.materials.append(m_kelp)
        objs.append(kp)

    finalize_and_export("BiomeUnderwaterReef", objs)


# ------------------------------------------------------------------
# Model 7: BiomeCurvedWaterSlide (Continuous curved fiberglass waterpark flume + steel piers)
# ------------------------------------------------------------------
def build_curved_water_slide():
    clear_scene()
    m_flume = make_solid_baked_pbr("SlideFiberglass", (0.14, 0.72, 0.94), rough=0.22, seed=71)
    m_rail = make_solid_baked_pbr("SlideTrimYellow", (0.96, 0.76, 0.16), rough=0.35, seed=72)
    m_steel = make_pbr_mat("SlidePierRust", "rusty_corrugated_iron", uv_scale=(1.5, 2.0), metal_val=0.78, nor_str=1.2)
    m_conc = make_pbr_mat("SlideConcFoot", "concrete_moss", uv_scale=(1.5, 1.5), nor_str=1.25)

    objs = []
    # Continuous extruded U-shaped curved helical flume (18 segments -> never disconnected boxes!)
    steps = 18
    bm = bmesh.new()
    prof_pts = [(-1.85, 0.95), (-1.55, 0.15), (-0.7, -0.35), (0.7, -0.35), (1.55, 0.15), (1.85, 0.95)]
    rings = []
    pier_pts = []
    top_pt = Vector((0, 0, 17.9))
    for i in range(steps + 1):
        t = i / steps
        ang = t * math.radians(195) - math.radians(20)
        rad = 7.5 - 1.2 * math.sin(t * math.pi)
        cx = math.cos(ang) * rad - 3.5
        cy = math.sin(ang) * rad
        cz = 16.5 * (1.0 - t) ** 1.15 + 1.4
        if i == 0:
            top_pt = Vector((cx, cy, cz))
        if i % 4 == 0 and i < steps:
            pier_pts.append((cx, cy, cz - 0.4))
        tangent = Vector((-math.sin(ang), math.cos(ang), -1.0)).normalized()
        side_v = tangent.cross(Vector((0, 0, 1))).normalized()
        up_v = side_v.cross(tangent).normalized()
        ring = []
        for sx, sz in prof_pts:
            p = Vector((cx, cy, cz)) + side_v * sx + up_v * sz
            ring.append(bm.verts.new(p))
        rings.append(ring)
    for i in range(steps):
        for j in range(len(prof_pts) - 1):
            bm.faces.new((rings[i][j], rings[i][j + 1], rings[i + 1][j + 1], rings[i + 1][j]))
    mesh = bpy.data.meshes.new("SlideChuteMesh")
    bm.to_mesh(mesh)
    bm.free()
    chute = bpy.data.objects.new("SlideChute", mesh)
    bpy.context.collection.objects.link(chute)
    sol = chute.modifiers.new("Solidify", "SOLIDIFY")
    sol.thickness = 0.24
    bpy.context.view_layer.objects.active = chute
    chute.select_set(True)
    bpy.ops.object.modifier_apply(modifier=sol.name)
    smart_uv(chute, 3.0)
    bpy.ops.object.shade_smooth()
    chute.data.materials.append(m_flume)
    objs.append(chute)

    # Top launch platform + yellow arch safety bar
    bpy.ops.mesh.primitive_cube_add(size=1, location=(top_pt.x, top_pt.y, top_pt.z - 0.6))
    plat = bpy.context.active_object
    plat.name = "LaunchDeck"
    plat.scale = (4.6, 4.6, 0.7)
    displace_with_pack(plat, "concrete_moss", subdiv=1, strength=0.05, decimate=0.8, uv_size=2.0)
    plat.data.materials.append(m_conc)
    objs.append(plat)

    bpy.ops.mesh.primitive_torus_add(major_radius=1.6, minor_radius=0.16, location=(top_pt.x, top_pt.y, top_pt.z + 1.8), rotation=(math.radians(90), 0, math.radians(20)))
    arch = bpy.context.active_object
    arch.name = "LaunchArch"
    smart_uv(arch, 1.5)
    bpy.ops.object.shade_smooth()
    arch.data.materials.append(m_rail)
    objs.append(arch)

    # Continuous vertical rusted steel piers from each chute bend down below Y=0
    for idx, (px, py, pz) in enumerate(pier_pts):
        h = max(pz + 1.0, 2.0)
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.45, depth=h, location=(px, py, h * 0.5 - 1.0))
        col = bpy.context.active_object
        col.name = f"SlidePier_{idx}"
        displace_with_pack(col, "rusty_corrugated_iron", subdiv=1, strength=0.05, decimate=0.75, uv_size=2.5)
        col.data.materials.append(m_steel)
        objs.append(col)

    finalize_and_export("BiomeCurvedWaterSlide", objs)


# ------------------------------------------------------------------
# Model 8: BiomeDestroyedWindmill (Mossy Gator Golf miniature windmill ruin + broken timber vanes)
# ------------------------------------------------------------------
def build_destroyed_windmill():
    clear_scene()
    m_wood = make_pbr_mat("WindmillWood", "wood_peeling_paint_weathered", uv_scale=(1.5, 2.0), nor_str=1.25)
    m_plank = make_pbr_mat("WindmillPlanks", "weathered_brown_planks", uv_scale=(1.5, 2.0), nor_str=1.2)
    m_conc = make_pbr_mat("WindmillBaseConc", "concrete_moss", uv_scale=(1.8, 1.8), nor_str=1.3)

    objs = []
    # Mossy octagonal concrete plinth descending into water
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=3.8, depth=4.5, location=(0, 0, 2.25))
    plinth = bpy.context.active_object
    plinth.name = "WindmillPlinth"
    displace_with_pack(plinth, "concrete_moss", subdiv=1, strength=0.18, decimate=0.65, uv_size=3.0)
    plinth.data.materials.append(m_conc)
    objs.append(plinth)

    # Slightly tilted tapered peeling-paint wooden mill tower
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=3.2, radius2=1.9, depth=10.5, location=(0, 0, 9.2), rotation=(math.radians(4), math.radians(-3), 0))
    tower = bpy.context.active_object
    tower.name = "WindmillTower"
    displace_with_pack(tower, "wood_peeling_paint_weathered", subdiv=1, strength=0.12, decimate=0.65, uv_size=3.5)
    tower.data.materials.append(m_wood)
    objs.append(tower)

    # Conical shingled cap (slightly askew / storm-damaged)
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=2.45, radius2=0.18, depth=3.4, location=(-0.15, 0.1, 15.8), rotation=(math.radians(7), math.radians(-5), 0))
    cap = bpy.context.active_object
    cap.name = "WindmillCap"
    displace_with_pack(cap, "weathered_brown_planks", subdiv=1, strength=0.10, decimate=0.7, uv_size=2.5)
    cap.data.materials.append(m_plank)
    objs.append(cap)

    # Hub + 4 weathered asymmetrical broken windmill sails
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.55, depth=1.6, location=(0.2, -2.5, 13.4), rotation=(math.radians(90), 0, 0))
    hub = bpy.context.active_object
    hub.name = "WindmillHub"
    smart_uv(hub, 1.5)
    hub.data.materials.append(m_plank)
    objs.append(hub)

    for bi, (ang_deg, blen) in enumerate([(22, 6.2), (112, 4.4), (202, 5.8), (292, 3.1)]):
        rad = math.radians(ang_deg)
        sx = 0.2 + math.cos(rad) * (blen * 0.5)
        sz = 13.4 + math.sin(rad) * (blen * 0.5)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(sx, -3.15, sz), rotation=(0, rad + math.radians(90), 0))
        spar = bpy.context.active_object
        spar.name = f"SailSpar_{bi}"
        spar.scale = (0.28, 0.24, blen)
        smart_uv(spar, 2.0)
        spar.data.materials.append(m_plank)
        objs.append(spar)

        bpy.ops.mesh.primitive_cube_add(size=1, location=(sx + math.cos(rad) * 0.35, -3.32, sz + math.sin(rad) * 0.35), rotation=(math.radians(8), rad + math.radians(90), 0))
        lat = bpy.context.active_object
        lat.name = f"SailLattice_{bi}"
        lat.scale = (1.15, 0.12, blen * 0.72)
        displace_with_pack(lat, "weathered_brown_planks", subdiv=1, strength=0.04, decimate=0.8, uv_size=2.0)
        lat.data.materials.append(m_wood)
        objs.append(lat)

    finalize_and_export("BiomeDestroyedWindmill", objs)


if __name__ == "__main__":
    build_glacier_massif()
    build_frost_pine()
    build_rock_foundation()
    build_coastal_pilings()
    build_open_gantry()
    build_underwater_reef()
    build_curved_water_slide()
    build_destroyed_windmill()
    print("[build_biome_kits_pbr] All 8 CC0 PBR + Displace biome assets built & exported!")
