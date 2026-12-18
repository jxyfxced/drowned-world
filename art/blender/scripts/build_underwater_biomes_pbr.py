r"""
Headless Blender 5.3.0 — Underwater 10-Biome PBR Scenery, Ruins, Atlantis & Sea Lion Kit
Guided directly by the user's 10 underwater photographic/art references + Nano Banana 3 turnaround sheets:
  - underwater_arch_turnaround_1797564424910.jpg
  - underwater_wildlife_flora_turnaround_1797564426301.jpg

Exports 8 static FBXs into art/blender/exports/underwater/ with embedded CC0 / custom-baked 4-map PBR
and renders 3-view QA PNGs into art/blender/renders/:
  1. UnderwaterAtlantisDome      (Ref #6: Geodesic bio-dome, glowing inner spires, cliff pedestal, transit tube)
  2. UnderwaterAtlantisRuins     (Ref #7: Mossy carved portico archway, grand steps, amber lamps, quartz crystals)
  3. UnderwaterRockArch          (Ref #9: Monumental natural sea-arch encrusted with shelf coral & kelp)
  4. UnderwaterSunkenChurch      (Ref #8: Flooded gothic neighborhood church with spire & sunken nave)
  5. UnderwaterSunkenTower       (Ref #10: Deep-water sunken metropolis high-rise skyscraper)
  6. UnderwaterSeaLion           (Ref #1: Sleek playful coastal Sea Lion with wet-fur PBR & flippers)
  7. UnderwaterGoldenKelp        (Ref #5: Towering amber-gold Giant Kelp stalks & serrated blades)
  8. UnderwaterCoralCluster      (Refs #2 & #3: Ridged Brain Coral, Pink Staghorn & Magenta-Teal Shelf Coral)

ZERO green radiation textures, ZERO circular polka-dot craters.
Run:
  "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python art/blender/scripts/build_underwater_biomes_pbr.py
"""

import math
import os
import random
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Euler, Matrix

PBR_ROOT = r"C:\drowned-world\art\blender\pbr_library"
EXPORT_DIR = r"C:\Users\glory\Downloads\drowned-world\drowned-world\art\blender\exports\underwater"
TEX_DIR = os.path.join(EXPORT_DIR, "tex")
RENDER_DIR = r"C:\Users\glory\Downloads\drowned-world\drowned-world\art\blender\renders"

os.makedirs(EXPORT_DIR, exist_ok=True)
os.makedirs(TEX_DIR, exist_ok=True)
os.makedirs(RENDER_DIR, exist_ok=True)

ALLOWED_PACKS = {
    "wood_peeling_paint_weathered",
    "weathered_brown_planks",
    "rusty_corrugated_iron",
    "concrete_moss",
    "bark_brown_02",
    "rock_pitted_mossy",
    "brown_mud_rocks_01",
}

random.seed(202612)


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


def load_image(path: str, colorspace: str = "sRGB", tag: str = ""):
    if not path or not os.path.isfile(path):
        return None
    img = bpy.data.images.load(path, check_existing=False)
    if tag:
        img.name = tag + "_" + os.path.basename(path)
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


def make_cc0_mat(name: str, pack: str, uv_scale=(1.5, 1.5), metal=None, rough_def=None, nor_str=1.25):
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
    elif rough_def is not None:
        bsdf.inputs["Roughness"].default_value = rough_def

    if metal is not None:
        bsdf.inputs["Metallic"].default_value = metal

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


def make_custom_pbr_mat(name: str, rgb: tuple, rough=0.35, metal=0.0, seed=1, pattern="organic", secondary=None):
    """Generates clean 256x256 PBR maps (Color + Rough + Normal) for bespoke organic/glass/coral/fur surfaces."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    col_p = os.path.join(TEX_DIR, f"{name}_Diffuse.png")
    rgh_p = os.path.join(TEX_DIR, f"{name}_Rough.png")
    nor_p = os.path.join(TEX_DIR, f"{name}_Normal.png")

    if not os.path.exists(col_p):
        sz = 256
        rng = np.random.default_rng(seed)
        ys, xs = np.mgrid[0:sz, 0:sz]
        if pattern == "brain_coral":
            # Sinuous maze ridges matching brain coral reference!
            hfield = np.sin(xs * 0.22 + np.sin(ys * 0.16) * 2.4) * np.cos(ys * 0.20 + np.cos(xs * 0.15) * 2.0)
        elif pattern == "kelp_rib":
            hfield = np.sin(xs * 0.45) * 0.55 + np.sin(ys * 0.14 + xs * 0.08) * 0.45
        elif pattern == "window_grid":
            gx = np.abs(((xs * 4 / sz) % 1.0) - 0.5) < 0.12
            gy = np.abs(((ys * 6 / sz) % 1.0) - 0.5) < 0.12
            hfield = np.where(gx | gy, -0.6, 0.5)
        elif pattern == "fur_sleek":
            hfield = np.sin(ys * 0.6 + xs * 0.05) * 0.25 + rng.normal(0, 0.08, (sz, sz))
        else:
            hfield = (
                np.sin(xs * 0.15 + rng.uniform(0, 6)) * np.cos(ys * 0.15 + rng.uniform(0, 6)) * 0.55
                + rng.normal(0, 0.18, (sz, sz))
            )

        t = np.clip(hfield * 0.5 + 0.5, 0.0, 1.0)
        base = np.zeros((sz, sz, 3), dtype=np.float32)
        sec = secondary if secondary is not None else (rgb[0] * 0.68, rgb[1] * 0.68, rgb[2] * 0.68)
        for ch in range(3):
            base[:, :, ch] = np.clip(sec[ch] * (1.0 - t) + rgb[ch] * t, 0.0, 1.0)
        _save_np_png(base, col_p, "sRGB")

        r_val = np.clip(rough + (0.5 - t) * 0.22, 0.05, 0.96).astype(np.float32)
        _save_np_png(np.stack([r_val, r_val, r_val], axis=-1), rgh_p, "Non-Color")

        gx_n = np.gradient(hfield, axis=1) * 0.45
        gy_n = np.gradient(hfield, axis=0) * 0.45
        nx = np.clip(0.5 - gx_n, 0.0, 1.0)
        ny = np.clip(0.5 - gy_n, 0.0, 1.0)
        nz = np.ones((sz, sz), dtype=np.float32) * 0.94
        norm = np.stack([nx, ny, nz], axis=-1).astype(np.float32)
        _save_np_png(norm, nor_p, "Non-Color")

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = metal
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    for slot, p, cs in (("Base Color", col_p, "sRGB"), ("Roughness", rgh_p, "Non-Color")):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = load_image(p, cs, name + "_" + slot[:1])
        nt.links.new(tc.outputs["UV"], t.inputs["Vector"])
        nt.links.new(t.outputs["Color"], bsdf.inputs[slot])

    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = load_image(nor_p, "Non-Color", name + "_N")
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 1.15
    nt.links.new(tc.outputs["UV"], tn.inputs["Vector"])
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def auto_box_uv(obj, scale=0.16):
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    bm = bmesh.new()
    bm.from_mesh(me)
    uv_lay = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            v = loop.vert.co
            if az >= ax and az >= ay:
                u, w = v.x * scale, v.y * scale
            elif ax >= ay and ax >= az:
                u, w = v.y * scale, v.z * scale
            else:
                u, w = v.x * scale, v.z * scale
            loop[uv_lay].uv = (u, w)
    bm.to_mesh(me)
    bm.free()


def join_objects(objs, name: str):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    out = bpy.context.active_object
    out.name = name
    for p in out.data.polygons:
        p.use_smooth = True
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return out


def setup_render_world():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 640
    sc.render.resolution_y = 640
    world = bpy.data.worlds.new("QAUW")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.14, 0.42, 0.56, 1.0)
        bg.inputs["Strength"].default_value = 1.15
    sc.world = world

    bpy.ops.object.light_add(type="SUN", location=(20, -25, 40))
    sun = bpy.context.active_object
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(40), math.radians(15), math.radians(25))


def qa_render_3views(obj, base_name: str):
    setup_render_world()
    bb = [obj.matrix_world @ Vector(b) for b in obj.bound_box]
    ctr = sum(bb, Vector()) / 8.0
    span = max((max(v[i] for v in bb) - min(v[i] for v in bb)) for i in range(3))
    dist = max(span * 1.48, 6.0)
    cam_data = bpy.data.cameras.new("QACam")
    cam_data.clip_end = 5000.0
    cam = bpy.data.objects.new("QACam", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam

    views = {
        "front": Vector((0.0, -1.0, 0.14)).normalized(),
        "side": Vector((1.0, 0.0, 0.14)).normalized(),
        "3quarter": Vector((-0.62, -0.78, 0.30)).normalized(),
    }
    for vname, vdir in views.items():
        cam.location = ctr + vdir * dist
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.scene.render.filepath = os.path.join(RENDER_DIR, f"{base_name}_{vname}.png")
        bpy.ops.render.render(write_still=True)


def export_static_model(obj, name: str):
    fbx_path = os.path.join(EXPORT_DIR, f"{name}.fbx")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=True,
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL",
        axis_forward="-Z",
        axis_up="Y",
        path_mode="COPY",
        embed_textures=True,
        bake_anim=False,
    )
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    print(f"EXPORTED {name}: tris={tris} fbx={fbx_path} ({os.path.getsize(fbx_path)/1024:.0f} KB)", flush=True)


# ------------------------------------------------------------------ Builders
def build_atlantis_dome():
    """Ref #6: Geodesic bio-dome perched on basalt reef platform + lighted mini spires + cyan transit tunnel."""
    clear_scene()
    m_rock = make_cc0_mat("UW_BasaltCliff", "rock_pitted_mossy", (2.0, 2.0), metal=0.0)
    m_metal = make_custom_pbr_mat("UW_TitaniumFrame", (0.28, 0.38, 0.44), rough=0.30, metal=0.82, seed=11, secondary=(0.16, 0.24, 0.30))
    m_glass = make_custom_pbr_mat("UW_BioGlass", (0.42, 0.85, 0.96), rough=0.08, metal=0.08, seed=12, secondary=(0.24, 0.65, 0.82))
    m_tower = make_custom_pbr_mat("UW_DomeCityTowers", (0.20, 0.78, 0.88), rough=0.22, metal=0.35, seed=13, pattern="window_grid", secondary=(0.10, 0.22, 0.32))
    m_tunnel = make_custom_pbr_mat("UW_CyanTunnel", (0.34, 0.88, 0.95), rough=0.14, metal=0.15, seed=14, secondary=(0.18, 0.56, 0.72))

    parts = []
    # Basalt reef pedestal (grounded Z = 0..4)
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=13.5, depth=4.2, location=(0, 0, 2.1))
    ped = bpy.context.active_object
    bm = bmesh.new()
    bm.from_mesh(ped.data)
    for v in bm.verts:
        ang = math.atan2(v.co.y, v.co.x)
        r_j = 1.0 + 0.14 * math.sin(ang * 5.0) + 0.08 * math.cos(v.co.z * 2.0)
        if v.co.z > 0:
            v.co.x *= 0.88 * r_j
            v.co.y *= 0.88 * r_j
        else:
            v.co.x *= 1.05 * r_j
            v.co.y *= 1.05 * r_j
    bm.to_mesh(ped.data)
    bm.free()
    auto_box_uv(ped, 0.14)
    ped.data.materials.append(m_rock)
    parts.append(ped)

    # Metallic base deck collar ring + lower utility rim
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=11.4, depth=1.2, location=(0, 0, 4.5))
    rim = bpy.context.active_object
    auto_box_uv(rim, 0.18)
    rim.data.materials.append(m_metal)
    parts.append(rim)

    # Geodesic glass dome hemisphere (radius 10.6 seated at Z = 4.9)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=10.4, location=(0, 0, 4.9))
    dome = bpy.context.active_object
    bm = bmesh.new()
    bm.from_mesh(dome.data)
    del_verts = [v for v in bm.verts if v.co.z < -0.15]
    bmesh.ops.delete(bm, geom=del_verts, context="VERTS")
    bm.to_mesh(dome.data)
    bm.free()
    auto_box_uv(dome, 0.22)
    dome.data.materials.append(m_glass)

    # Geodesic metal frame struts copied smoothly along edges via wireframe modifier
    frame = dome.copy()
    frame.data = dome.data.copy()
    bpy.context.scene.collection.objects.link(frame)
    wf = frame.modifiers.new("GeodesicStruts", "WIREFRAME")
    wf.thickness = 0.24
    wf.use_replace = True
    bpy.ops.object.select_all(action="DESELECT")
    frame.select_set(True)
    bpy.context.view_layer.objects.active = frame
    bpy.ops.object.modifier_apply(modifier=wf.name)
    auto_box_uv(frame, 0.25)
    frame.data.materials.clear()
    frame.data.materials.append(m_metal)
    parts.extend([dome, frame])

    # Interior glowing city spires inside dome
    spire_specs = [
        (0, 0, 8.2, 2.2), (-3.2, 1.8, 5.8, 1.6), (3.4, -1.6, 5.4, 1.5),
        (-2.2, -3.4, 4.4, 1.4), (2.4, 3.2, 4.6, 1.4), (4.8, 0.5, 3.4, 1.2), (-4.6, -0.4, 3.6, 1.3),
    ]
    for sx, sy, sh, sw in spire_specs:
        bpy.ops.mesh.primitive_cube_add(size=1, location=(sx, sy, 4.9 + sh * 0.5))
        tw = bpy.context.active_object
        tw.scale = (sw, sw, sh)
        bpy.ops.object.transform_apply(scale=True)
        auto_box_uv(tw, 0.25)
        tw.data.materials.append(m_tower)
        parts.append(tw)

    # Pressurized glowing cyan transit tunnel extending from +X side + airlock collars
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=1.9, depth=8.5, location=(12.2, 0, 6.4), rotation=(0, math.pi / 2, 0))
    tun = bpy.context.active_object
    auto_box_uv(tun, 0.22)
    tun.data.materials.append(m_tunnel)
    parts.append(tun)
    for tx in (9.8, 13.0, 16.0):
        bpy.ops.mesh.primitive_torus_add(major_radius=2.02, minor_radius=0.22, location=(tx, 0, 6.4), rotation=(0, math.pi / 2, 0))
        rng = bpy.context.active_object
        auto_box_uv(rng, 0.25)
        rng.data.materials.append(m_metal)
        parts.append(rng)

    obj = join_objects(parts, "UnderwaterAtlantisDome")
    export_static_model(obj, "UnderwaterAtlantisDome")
    qa_render_3views(obj, "UnderwaterAtlantisDome")


def build_atlantis_ruins():
    """Ref #7: Mossy ancient Atlantis stone temple archway, steps, fluted columns, amber lanterns & quartz crystals."""
    clear_scene()
    m_stone = make_cc0_mat("UW_MossyTempleStone", "concrete_moss", (2.0, 2.0), metal=0.0)
    m_amber = make_custom_pbr_mat("UW_AmberLamp", (1.0, 0.72, 0.24), rough=0.14, metal=0.0, seed=21, secondary=(0.92, 0.48, 0.10))
    m_quartz = make_custom_pbr_mat("UW_CrystalQuartz", (0.76, 0.94, 1.0), rough=0.10, metal=0.05, seed=22, secondary=(0.50, 0.78, 0.92))

    parts = []
    # Stepped temple base pyramid (3 tiers grounded cleanly Z = 0..3.6)
    for step_i, (w, d, h, z) in enumerate([(22.0, 18.0, 1.2, 0.6), (19.6, 15.6, 1.2, 1.8), (17.4, 13.6, 1.2, 3.0)]):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, z))
        st = bpy.context.active_object
        st.scale = (w, d, h)
        bpy.ops.object.transform_apply(scale=True)
        auto_box_uv(st, 0.18)
        st.data.materials.append(m_stone)
        parts.append(st)

    # Grand front staircase stairs descending along -Y
    for s_i in range(6):
        z = 0.3 + s_i * 0.55
        y = -11.4 + s_i * 0.85
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, y, z))
        sr = bpy.context.active_object
        sr.scale = (9.6, 1.1, 0.6)
        bpy.ops.object.transform_apply(scale=True)
        auto_box_uv(sr, 0.2)
        sr.data.materials.append(m_stone)
        parts.append(sr)

    # 6 fluted classical temple columns (3 left, 3 right + rear arch wall)
    for sx in (-6.2, -3.2, 3.2, 6.2):
        for sy in (-4.4, 2.8):
            bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.88, depth=9.2, location=(sx, sy, 8.2))
            col = bpy.context.active_object
            auto_box_uv(col, 0.24)
            col.data.materials.append(m_stone)
            parts.append(col)
            # Column plinth & capital
            for pz in (3.85, 12.6):
                bpy.ops.mesh.primitive_cube_add(size=1, location=(sx, sy, pz))
                cap = bpy.context.active_object
                cap.scale = (2.15, 2.15, 0.65)
                bpy.ops.object.transform_apply(scale=True)
                auto_box_uv(cap, 0.24)
                cap.data.materials.append(m_stone)
                parts.append(cap)

    # Broken/mossy entablature beam & triangular pediment gable
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.8, 13.5))
    beam = bpy.context.active_object
    beam.scale = (16.4, 10.6, 1.5)
    bpy.ops.object.transform_apply(scale=True)
    auto_box_uv(beam, 0.2)
    beam.data.materials.append(m_stone)
    parts.append(beam)

    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=8.6, radius2=0.1, depth=3.8, location=(0, -4.8, 16.0), rotation=(0, 0, math.pi / 4))
    pediment = bpy.context.active_object
    pediment.scale = (1.35, 0.35, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    auto_box_uv(pediment, 0.2)
    pediment.data.materials.append(m_stone)
    parts.append(pediment)

    # Twin warm amber pedestal lamps + luminous crystal clusters on flanking piers
    for sx in (-6.8, 6.8):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(sx, -8.2, 2.4))
        post = bpy.context.active_object
        post.scale = (1.6, 1.6, 2.4)
        bpy.ops.object.transform_apply(scale=True)
        auto_box_uv(post, 0.22)
        post.data.materials.append(m_stone)
        parts.append(post)

        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.68, location=(sx, -8.2, 4.1))
        bulb = bpy.context.active_object
        auto_box_uv(bulb, 0.3)
        bulb.data.materials.append(m_amber)
        parts.append(bulb)

        for ci, (ox, oy, h, rot) in enumerate([(-1.2, -0.4, 2.8, (0.2, 0.3, 0.2)), (1.1, 0.5, 2.3, (-0.15, -0.3, 0.5)), (0.2, -1.2, 3.1, (0.35, -0.1, 0.0))]):
            bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.48, radius2=0.04, depth=h, location=(sx * 1.18 + ox, -7.2 + oy, h * 0.48), rotation=rot)
            cr = bpy.context.active_object
            auto_box_uv(cr, 0.3)
            cr.data.materials.append(m_quartz)
            parts.append(cr)

    obj = join_objects(parts, "UnderwaterAtlantisRuins")
    export_static_model(obj, "UnderwaterAtlantisRuins")
    qa_render_3views(obj, "UnderwaterAtlantisRuins")


def build_monumental_rock_arch():
    """Ref #9: Towering natural seabed basalt rock arch encrusted in vibrant shelf coral."""
    clear_scene()
    m_rock = make_cc0_mat("UW_ArchBasalt", "brown_mud_rocks_01", (2.2, 2.2), metal=0.0)
    m_coral_mag = make_custom_pbr_mat("UW_ShelfCoralMag", (0.90, 0.32, 0.58), rough=0.42, metal=0.0, seed=31, secondary=(0.24, 0.72, 0.76))
    m_coral_ora = make_custom_pbr_mat("UW_ShelfCoralOra", (0.94, 0.54, 0.24), rough=0.40, metal=0.0, seed=32, secondary=(0.68, 0.26, 0.14))

    parts = []
    # Displaced natural arch segments sweeping over a ~28-stud channel (grounded cleanly at Z = 0)
    rng = random.Random(409)
    n_seg = 15
    for i in range(n_seg):
        t = i / (n_seg - 1)
        ang = t * math.pi  # 0 (+X) -> pi (-X)
        x = math.cos(ang) * 14.0
        z = math.sin(ang) * 15.5 + 1.2
        rad = 4.2 - 1.5 * math.sin(ang) + rng.uniform(-0.25, 0.35)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=rad, location=(x, rng.uniform(-0.7, 0.7), max(2.2, z)))
        b = bpy.context.active_object
        bm = bmesh.new()
        bm.from_mesh(b.data)
        for v in bm.verts:
            d = 1.0 + 0.22 * math.sin(v.co.x * 1.4 + i) * math.cos(v.co.z * 1.3 - i)
            v.co.x *= 1.15 * d
            v.co.y *= 0.85 * d
            v.co.z *= 1.10 * d
        bm.to_mesh(b.data)
        bm.free()
        auto_box_uv(b, 0.14)
        b.data.materials.append(m_rock)
        parts.append(b)

    # Shelf coral ledges sprouting organically along piers
    for cx, cy, cz, cr, mat in [
        (-13.5, -2.5, 4.2, 2.2, m_coral_mag), (-11.8, 1.8, 7.6, 1.9, m_coral_ora),
        (-9.6, -2.2, 10.8, 1.7, m_coral_mag), (13.2, -2.4, 5.2, 2.3, m_coral_ora),
        (11.0, 2.0, 8.8, 1.8, m_coral_mag), (9.2, -1.8, 12.2, 1.5, m_coral_ora),
    ]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=cr, depth=0.45, location=(cx, cy, cz), rotation=(rng.uniform(-0.15, 0.15), rng.uniform(-0.2, 0.2), 0))
        sh = bpy.context.active_object
        sh.scale = (1.15, 0.85, 1.0)
        bpy.ops.object.transform_apply(scale=True)
        auto_box_uv(sh, 0.3)
        sh.data.materials.append(mat)
        parts.append(sh)

    obj = join_objects(parts, "UnderwaterRockArch")
    # Snap minZ to 0.0
    bb_min = min((obj.matrix_world @ Vector(v)).z for v in obj.bound_box)
    if abs(bb_min) > 1e-4:
        for v in obj.data.vertices:
            v.co.z -= bb_min
    export_static_model(obj, "UnderwaterRockArch")
    qa_render_3views(obj, "UnderwaterRockArch")


def build_sunken_church():
    """Ref #8: Submerged gothic town church with vaulted nave, rose gable & steeple spire."""
    clear_scene()
    m_stone = make_cc0_mat("UW_ChurchStone", "concrete_moss", (2.2, 2.2), metal=0.0)
    m_roof = make_cc0_mat("UW_ChurchSlate", "weathered_brown_planks", (2.0, 2.0), metal=0.0)

    parts = []
    # Base plinth sidewalk
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.45))
    b = bpy.context.active_object
    b.scale = (14.5, 22.0, 0.9)
    bpy.ops.object.transform_apply(scale=True)
    auto_box_uv(b, 0.18)
    b.data.materials.append(m_stone)
    parts.append(b)

    # Nave body
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 2.0, 5.2))
    nave = bpy.context.active_object
    nave.scale = (10.5, 14.5, 8.6)
    bpy.ops.object.transform_apply(scale=True)
    auto_box_uv(nave, 0.18)
    nave.data.materials.append(m_stone)
    parts.append(nave)

    # Pitched nave gable roof
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=7.6, radius2=0.1, depth=4.6, location=(0, 2.0, 11.7), rotation=(0, 0, math.pi / 4))
    roof = bpy.context.active_object
    roof.scale = (1.0, 1.42, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    auto_box_uv(roof, 0.22)
    roof.data.materials.append(m_roof)
    parts.append(roof)

    # Bell tower & tall needle spire at front (-Y)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -6.2, 8.6))
    belfry = bpy.context.active_object
    belfry.scale = (5.4, 5.4, 15.6)
    bpy.ops.object.transform_apply(scale=True)
    auto_box_uv(belfry, 0.18)
    belfry.data.materials.append(m_stone)
    parts.append(belfry)

    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=3.7, radius2=0.14, depth=10.5, location=(0, -6.2, 21.5), rotation=(0, 0, math.pi / 4))
    spire = bpy.context.active_object
    auto_box_uv(spire, 0.22)
    spire.data.materials.append(m_roof)
    parts.append(spire)

    # Side buttresses along nave
    for sx in (-5.6, 5.6):
        for sy in (-1.5, 2.5, 6.5):
            bpy.ops.mesh.primitive_cube_add(size=1, location=(sx, sy, 4.2))
            bt = bpy.context.active_object
            bt.scale = (1.2, 1.4, 6.8)
            bpy.ops.object.transform_apply(scale=True)
            auto_box_uv(bt, 0.22)
            bt.data.materials.append(m_stone)
            parts.append(bt)

    obj = join_objects(parts, "UnderwaterSunkenChurch")
    export_static_model(obj, "UnderwaterSunkenChurch")
    qa_render_3views(obj, "UnderwaterSunkenChurch")


def build_sunken_tower():
    """Ref #10: Deep-water sunken metropolis skyscraper with stepped setbacks & sunken glass-grid mullions."""
    clear_scene()
    m_conc = make_cc0_mat("UW_MetroConcrete", "concrete_moss", (2.5, 3.0), metal=0.0)
    m_win = make_custom_pbr_mat("UW_SunkenTowerGlass", (0.14, 0.34, 0.38), rough=0.18, metal=0.28, seed=41, pattern="window_grid", secondary=(0.06, 0.16, 0.18))

    parts = []
    tiers = [(0, 0, 12.0, 14.0, 14.0), (0, 0, 18.0, 11.4, 11.4), (0, 0, 26.0, 8.8, 8.8), (0, 0, 32.0, 5.4, 5.4)]
    z_cursor = 0.0
    for idx, (ox, oy, h, w, d) in enumerate(tiers):
        seg_h = h if idx == 0 else h - tiers[idx - 1][2]
        bpy.ops.mesh.primitive_cube_add(size=1, location=(ox, oy, z_cursor + seg_h * 0.5))
        box = bpy.context.active_object
        box.scale = (w, d, seg_h)
        bpy.ops.object.transform_apply(scale=True)
        auto_box_uv(box, 0.14)
        box.data.materials.append(m_conc)
        parts.append(box)

        # Slightly recessed window curtain-wall band
        bpy.ops.mesh.primitive_cube_add(size=1, location=(ox, oy, z_cursor + seg_h * 0.5))
        win = bpy.context.active_object
        win.scale = (w + 0.16, d * 0.84, seg_h * 0.82)
        bpy.ops.object.transform_apply(scale=True)
        auto_box_uv(win, 0.18)
        win.data.materials.append(m_win)
        parts.append(win)
        z_cursor += seg_h

    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.45, depth=7.5, location=(0, 0, z_cursor + 3.7))
    ant = bpy.context.active_object
    auto_box_uv(ant, 0.25)
    ant.data.materials.append(m_conc)
    parts.append(ant)

    obj = join_objects(parts, "UnderwaterSunkenTower")
    export_static_model(obj, "UnderwaterSunkenTower")
    qa_render_3views(obj, "UnderwaterSunkenTower")


def build_sea_lion():
    """Ref #1 & Nano Banana 3 turnaround: Playful streamlined coastal Sea Lion swimming cleanly."""
    clear_scene()
    m_fur = make_custom_pbr_mat("UW_SeaLionCoat", (0.28, 0.23, 0.16), rough=0.32, metal=0.0, seed=51, pattern="fur_sleek", secondary=(0.56, 0.44, 0.28))
    m_eye = make_custom_pbr_mat("UW_SeaLionEye", (0.04, 0.04, 0.05), rough=0.05, metal=0.0, seed=52, secondary=(0.02, 0.02, 0.02))

    # Build clean smooth metaball sea lion (Z-up, faces -Y, dynamically swimming)
    mb = bpy.data.metaballs.new("SeaLionMB")
    mb.resolution = 0.14
    mb.render_resolution = 0.14
    mb.threshold = 0.6
    mb_obj = bpy.data.objects.new("SeaLionMB", mb)
    bpy.context.scene.collection.objects.link(mb_obj)

    def add_mb(kind, co, rad, size=(1, 1, 1), rot=(0, 0, 0)):
        e = mb.elements.new()
        e.type = kind
        e.co = Vector(co)
        e.radius = rad / 0.575
        e.size_x, e.size_y, e.size_z = size
        e.rotation = Euler(tuple(math.radians(a) for a in rot), "XYZ").to_quaternion()

    # Streamlined arched swimmer spine & chest -> tapering tail
    spine = [((0, -2.5, 2.3), 1.08), ((0, -1.6, 2.1), 1.28), ((0, -0.3, 1.85), 1.38), ((0, 1.2, 1.75), 1.15), ((0, 2.7, 1.9), 0.78), ((0, 4.1, 2.25), 0.45)]
    for pos, r in spine:
        add_mb("ELLIPSOID", pos, r, (0.95, 1.25, 0.92))
    # Neck & playful lifted head & snout
    add_mb("ELLIPSOID", (0, -3.1, 3.1), 0.92, (0.9, 1.1, 1.1))
    add_mb("ELLIPSOID", (0, -3.7, 3.85), 0.85, (1.0, 1.15, 0.92))
    add_mb("ELLIPSOID", (0, -4.65, 3.72), 0.52, (0.88, 1.25, 0.72))  # rounded whiskered muzzle

    # Sweeping pectoral fore-flippers (solid overlapping ellipsoids so zero floating beads)
    for sx in (-1, 1):
        for step_k in range(6):
            ft = step_k / 5.0
            fx = sx * (1.1 + ft * 2.45)
            fy = -1.6 + ft * 0.65
            fz = 1.65 - ft * 0.35
            add_mb("ELLIPSOID", (fx, fy, fz), 0.72 - 0.24 * ft, (1.45, 0.92, 0.32), rot=(12, -sx * 16, -sx * 18))

    # Split hind tail flippers
    for sx in (-1, 1):
        for tk in range(3):
            tf = tk / 2.0
            add_mb("ELLIPSOID", (sx * (0.28 + tf * 0.45), 4.45 + tf * 0.95, 2.35 + tf * 0.25), 0.62 - 0.14 * tf, (0.65, 1.45, 0.26), rot=(18, 0, sx * 22))

    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(mb_obj.evaluated_get(dg))
    body = bpy.data.objects.new("UnderwaterSeaLion", me)
    bpy.context.scene.collection.objects.link(body)
    bpy.data.objects.remove(mb_obj)

    dec = body.modifiers.new("Dec", "DECIMATE")
    dec.ratio = 0.38
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.modifier_apply(modifier=dec.name)
    auto_box_uv(body, 0.24)
    body.data.materials.append(m_fur)

    # Big expressive dark glossy eyes + black nose
    parts = [body]
    for sx in (-0.54, 0.54):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.22, location=(sx, -4.35, 4.05))
        ey = bpy.context.active_object
        auto_box_uv(ey, 0.5)
        ey.data.materials.append(m_eye)
        parts.append(ey)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.20, location=(0, -5.28, 3.82))
    nose = bpy.context.active_object
    auto_box_uv(nose, 0.5)
    nose.data.materials.append(m_eye)
    parts.append(nose)

    obj = join_objects(parts, "UnderwaterSeaLion")
    export_static_model(obj, "UnderwaterSeaLion")
    qa_render_3views(obj, "UnderwaterSeaLion")


def build_golden_kelp():
    """Ref #5: Towering amber-gold Giant Kelp cluster with helical stalks & translucent golden blades."""
    clear_scene()
    m_kelp = make_custom_pbr_mat("UW_GoldenKelp", (0.82, 0.64, 0.16), rough=0.30, metal=0.0, seed=61, pattern="kelp_rib", secondary=(0.48, 0.38, 0.08))
    m_hold = make_cc0_mat("UW_KelpRock", "rock_pitted_mossy", (2.0, 2.0), metal=0.0)

    parts = []
    # Anchoring seabed holdfast rock mound at Z = 0..1.4
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.9, location=(0, 0, 0.7))
    rock = bpy.context.active_object
    rock.scale = (1.2, 1.1, 0.55)
    bpy.ops.object.transform_apply(scale=True)
    auto_box_uv(rock, 0.25)
    rock.data.materials.append(m_hold)
    parts.append(rock)

    # 3 tall swaying helical kelp stalks rising ~20 studs with alternating golden blades
    for st_i, (bx, by, h_max, ph) in enumerate([(0.0, 0.0, 21.0, 0.0), (-1.1, 0.8, 17.5, 2.1), (1.1, -0.7, 15.5, 4.2)]):
        curve = bpy.data.curves.new(f"KelpStalk_{st_i}", "CURVE")
        curve.dimensions = "3D"
        curve.bevel_depth = 0.14
        curve.bevel_resolution = 2
        spl = curve.splines.new("POLY")
        n_pts = 11
        spl.points.add(n_pts - 1)
        pts = []
        for k in range(n_pts):
            t = k / (n_pts - 1)
            pz = 0.6 + t * h_max
            px = bx + math.sin(t * 4.5 + ph) * (0.4 + t * 0.9)
            py = by + math.cos(t * 4.2 + ph) * (0.4 + t * 0.8)
            spl.points[k].co = (px, py, pz, 1.0)
            pts.append((px, py, pz))
        so = bpy.data.objects.new(f"KelpStalkMesh_{st_i}", curve)
        bpy.context.scene.collection.objects.link(so)
        bpy.ops.object.select_all(action="DESELECT")
        so.select_set(True)
        bpy.context.view_layer.objects.active = so
        bpy.ops.object.convert(target="MESH")
        auto_box_uv(so, 0.28)
        so.data.materials.append(m_kelp)
        parts.append(so)

        # Leaf blades sprouting gracefully off nodes
        for k in range(2, n_pts):
            px, py, pz = pts[k]
            ang = k * 1.45 + ph
            bpy.ops.mesh.primitive_cube_add(size=1, location=(px + math.cos(ang) * 0.95, py + math.sin(ang) * 0.95, pz + 0.35), rotation=(0.35, 0.25 * math.sin(ang), ang))
            leaf = bpy.context.active_object
            leaf.scale = (2.15, 0.62, 0.06)
            bpy.ops.object.transform_apply(scale=True)
            auto_box_uv(leaf, 0.4)
            leaf.data.materials.append(m_kelp)
            parts.append(leaf)

    obj = join_objects(parts, "UnderwaterGoldenKelp")
    export_static_model(obj, "UnderwaterGoldenKelp")
    qa_render_3views(obj, "UnderwaterGoldenKelp")


def build_coral_cluster():
    """Refs #2 & #3: Ridged Brain Coral mound, Pink Staghorn branches & Magenta-Teal Shelf Coral on reef base."""
    clear_scene()
    m_base = make_cc0_mat("UW_ReefRock", "rock_pitted_mossy", (2.0, 2.0), metal=0.0)
    m_brain = make_custom_pbr_mat("UW_BrainCoral", (0.24, 0.72, 0.64), rough=0.45, metal=0.0, seed=71, pattern="brain_coral", secondary=(0.86, 0.74, 0.28))
    m_stag = make_custom_pbr_mat("UW_StaghornPink", (0.94, 0.42, 0.38), rough=0.38, metal=0.0, seed=72, secondary=(0.74, 0.20, 0.26))
    m_plate = make_custom_pbr_mat("UW_TablePlateCoral", (0.86, 0.28, 0.56), rough=0.36, metal=0.0, seed=73, secondary=(0.24, 0.74, 0.78))

    parts = []
    # Reef limestone base slab (Z = 0..1.4)
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=4.8, depth=1.4, location=(0, 0, 0.7))
    rbase = bpy.context.active_object
    auto_box_uv(rbase, 0.22)
    rbase.data.materials.append(m_base)
    parts.append(rbase)

    # Sinuous grooved Brain Coral Dome
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=1.9, location=(-1.5, -0.9, 1.85))
    br = bpy.context.active_object
    br.scale = (1.1, 1.0, 0.78)
    bpy.ops.object.transform_apply(scale=True)
    auto_box_uv(br, 0.35)
    br.data.materials.append(m_brain)
    parts.append(br)

    # Tiered Table/Plate Coral funnels on central stalk
    for tz, tr in [(2.6, 1.75), (3.35, 2.35)]:
        bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.45, radius2=tr, depth=0.95, location=(0.6, 0.8, tz))
        pl = bpy.context.active_object
        auto_box_uv(pl, 0.32)
        pl.data.materials.append(m_plate)
        parts.append(pl)

    # Branching Staghorn antlers
    stag_branches = [
        [(2.1, -0.9, 1.1), (2.4, -1.1, 2.8), (2.9, -1.4, 4.4)],
        [(2.4, -1.1, 2.8), (1.7, -0.8, 4.1)],
        [(2.3, -1.2, 2.2), (3.2, -0.5, 3.6)],
        [(-2.5, 1.2, 1.1), (-2.8, 1.5, 3.0), (-3.2, 1.8, 4.3)],
        [(-2.8, 1.5, 2.8), (-1.9, 1.4, 3.9)],
    ]
    for bpts in stag_branches:
        curve = bpy.data.curves.new("Stag", "CURVE")
        curve.dimensions = "3D"
        curve.bevel_depth = 0.24
        curve.bevel_resolution = 2
        spl = curve.splines.new("POLY")
        spl.points.add(len(bpts) - 1)
        for k, pt in enumerate(bpts):
            spl.points[k].co = (pt[0], pt[1], pt[2], 1.0)
        so = bpy.data.objects.new("StagMesh", curve)
        bpy.context.scene.collection.objects.link(so)
        bpy.ops.object.select_all(action="DESELECT")
        so.select_set(True)
        bpy.context.view_layer.objects.active = so
        bpy.ops.object.convert(target="MESH")
        auto_box_uv(so, 0.35)
        so.data.materials.append(m_stag)
        parts.append(so)

    obj = join_objects(parts, "UnderwaterCoralCluster")
    export_static_model(obj, "UnderwaterCoralCluster")
    qa_render_3views(obj, "UnderwaterCoralCluster")


def main():
    build_atlantis_dome()
    build_atlantis_ruins()
    build_monumental_rock_arch()
    build_sunken_church()
    build_sunken_tower()
    build_sea_lion()
    build_golden_kelp()
    build_coral_cluster()
    print("ALL 8 UNDERWATER BIOME ASSETS EXPORTED CLEANLY.", flush=True)


if __name__ == "__main__":
    main()
