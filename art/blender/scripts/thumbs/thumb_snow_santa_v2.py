r"""
Pure Blender 5.3 Cycles 2K (2560x1440) Game Thumbnail Renderer — Snow Biome (Radiation Santa vs Blorp Blaster)
Guided strictly by Nano Banana 3 concept: snow_biome_thumbnail_ref_1797560397032.jpg

Uses REAL in-game FBX + CC0/baked PBR assets (zero external AI image compositing):
  - RadiationSanta.fbx (+ Color/Normal/Rough/Metal + emissive cyan visor/green reactor glow)
  - guns2/v7/AlienBlaster.fbx + AlienBlaster_Head_Mad.fbx + AlienBlaster_Eye.fbx (Blorp Blaster!)
  - real6/Fin.fbx (breaching Great White Sharks)
  - BiomeGlacierMassif.fbx & BiomeFrostPine.fbx (Arctic glaciers & frosted pines with string lights)
  - SurvivalCampfire.fbx on a weathered_brown_planks survivor raft
  - Articulated blocky R15 winter survivor firing glowing cyan plasma beam -> Radiation Santa chest impact
  - Procedural Northern Lights Aurora Borealis sky + displaced dark Arctic sea + Compositor FOG_GLOW + AgX

Usage:
  blender --background --factory-startup --python art/blender/scripts/thumbs/thumb_snow_santa_v2.py -- --preview
  blender --background --factory-startup --python art/blender/scripts/thumbs/thumb_snow_santa_v2.py
"""

import math
import os
import random
import sys
import bpy
import bmesh
from mathutils import Vector, Euler

REPO = r"C:\Users\glory\Downloads\drowned-world\drowned-world"
SBY = r"C:\Users\glory\Documents\SunnyBayUploads"
PBR_ROOT = r"C:\drowned-world\art\blender\pbr_library"
OUT_DIR = os.path.join(REPO, "art", "blender", "renders")
os.makedirs(OUT_DIR, exist_ok=True)

PREVIEW = "--preview" in sys.argv
OUT_PATH = os.path.join(OUT_DIR, "thumb_snow_santa_v2_preview.png" if PREVIEW else "thumb_snow_santa_v2_2k.png")

random.seed(1217)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_img(path: str, cs: str = "sRGB"):
    if not path or not os.path.isfile(path):
        return None
    img = bpy.data.images.load(path, check_existing=True)
    try:
        img.colorspace_settings.name = cs
    except Exception:
        pass
    return img


def wire_fbx_pbr(obj_list, col_p, nor_p, rgh_p, met_p=None, uv_scale=(1.0, 1.0), emissive_hint=None):
    for o in obj_list:
        if o.type != "MESH":
            continue
        mat = bpy.data.materials.new(name=f"PBR_{o.name}")
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        if col_p and os.path.isfile(col_p):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = load_img(col_p, "sRGB")
            nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
        if rgh_p and os.path.isfile(rgh_p):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = load_img(rgh_p, "Non-Color")
            nt.links.new(t.outputs["Color"], bsdf.inputs["Roughness"])
        if met_p and os.path.isfile(met_p):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = load_img(met_p, "Non-Color")
            nt.links.new(t.outputs["Color"], bsdf.inputs["Metallic"])
        if nor_p and os.path.isfile(nor_p):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = load_img(nor_p, "Non-Color")
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nm.inputs["Strength"].default_value = 1.15
            nt.links.new(t.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

        if emissive_hint == "santa" and col_p and os.path.isfile(col_p):
            # Emissive glow strictly on cyan visor & lime-green reactor pixels (zero glow on red suit/skin!)
            t_em = nt.nodes.new("ShaderNodeTexImage")
            t_em.image = load_img(col_p, "sRGB")
            sep_c = nt.nodes.new("ShaderNodeSeparateColor")
            nt.links.new(t_em.outputs["Color"], sep_c.inputs["Color"])
            sub_r = nt.nodes.new("ShaderNodeMath")
            sub_r.operation = "SUBTRACT"
            nt.links.new(sep_c.outputs["Green"], sub_r.inputs[0])
            nt.links.new(sep_c.outputs["Red"], sub_r.inputs[1])
            em_mask = nt.nodes.new("ShaderNodeValToRGB")
            em_mask.color_ramp.elements[0].position = 0.12
            em_mask.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
            em_mask.color_ramp.elements[1].position = 0.30
            em_mask.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
            nt.links.new(sub_r.outputs["Value"], em_mask.inputs["Fac"])
            em_mul = nt.nodes.new("ShaderNodeMath")
            em_mul.operation = "MULTIPLY"
            em_mul.inputs[1].default_value = 9.0
            nt.links.new(em_mask.outputs["Color"], em_mul.inputs[0])
            nt.links.new(t_em.outputs["Color"], bsdf.inputs["Emission Color"])
            nt.links.new(em_mul.outputs["Value"], bsdf.inputs["Emission Strength"])

        o.data.materials.clear()
        o.data.materials.append(mat)
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        bpy.ops.object.shade_smooth()
        o.select_set(False)


def import_fbx_group(path: str, name_prefix: str):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    added = [o for o in bpy.data.objects if o not in before]
    root = bpy.data.objects.new(name_prefix + "_Root", None)
    bpy.context.collection.objects.link(root)
    for o in added:
        if o.parent is None:
            o.parent = root
    return root, [o for o in added if o.type == "MESH"]


def make_cc0_mat(name: str, pack: str, uv_scale=(1.0, 1.0), tint=None, rough_bias=0.0):
    folder = os.path.join(PBR_ROOT, pack)
    mat = bpy.data.materials.new(name)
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

    def find(pre):
        for fn in os.listdir(folder):
            if fn.lower().startswith(pre.lower()):
                return os.path.join(folder, fn)
        return None

    dp = find("Diffuse")
    if dp:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = load_img(dp, "sRGB")
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
        if tint:
            mx = nt.nodes.new("ShaderNodeMix")
            mx.data_type = "RGBA"
            mx.blend_type = "MULTIPLY"
            mx.inputs["Factor"].default_value = 0.65
            mx.inputs["B"].default_value = (*tint, 1.0)
            nt.links.new(t.outputs["Color"], mx.inputs["A"])
            nt.links.new(mx.outputs["Result"], bsdf.inputs["Base Color"])
        else:
            nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    rp = find("Rough")
    if rp:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = load_img(rp, "Non-Color")
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
        nt.links.new(t.outputs["Color"], bsdf.inputs["Roughness"])
    np_ = find("nor_gl")
    if np_:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = load_img(np_, "Non-Color")
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(t.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_emissive_mat(name: str, rgb: tuple, strength: float):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*rgb, 1.0)
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return mat


def make_solid_mat(name: str, rgb: tuple, rough=0.4, metal=0.0, coat=0.0, subsurf=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = subsurf
    return mat


def setup_aurora_world():
    scene = bpy.context.scene
    w = bpy.data.worlds.new("AuroraWorld")
    scene.world = w
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 1.0
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])

    # Vertical sky gradient (deep Arctic midnight blue -> slate teal horizon)
    ramp_sky = nt.nodes.new("ShaderNodeValToRGB")
    ramp_sky.color_ramp.elements[0].position = 0.0
    ramp_sky.color_ramp.elements[0].color = (0.015, 0.045, 0.095, 1.0)
    ramp_sky.color_ramp.elements[1].position = 0.72
    ramp_sky.color_ramp.elements[1].color = (0.008, 0.016, 0.038, 1.0)
    nt.links.new(sep.outputs["Z"], ramp_sky.inputs["Fac"])

    # Soft wide dreamy Aurora Borealis curtains in Arctic sky (no harsh stripes!)
    mp_au = nt.nodes.new("ShaderNodeMapping")
    mp_au.inputs["Scale"].default_value = (0.85, 0.85, 1.6)
    nt.links.new(tc.outputs["Generated"], mp_au.inputs["Vector"])

    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "BANDS"
    wave.bands_direction = "DIAGONAL"
    wave.inputs["Scale"].default_value = 0.95
    wave.inputs["Distortion"].default_value = 11.5
    wave.inputs["Detail"].default_value = 4.0
    nt.links.new(mp_au.outputs["Vector"], wave.inputs["Vector"])

    ramp_au = nt.nodes.new("ShaderNodeValToRGB")
    ramp_au.color_ramp.elements[0].position = 0.48
    ramp_au.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    e1 = ramp_au.color_ramp.elements.new(0.75)
    e1.color = (0.03, 0.88, 0.56, 1.0)
    ramp_au.color_ramp.elements[-1].position = 0.97
    ramp_au.color_ramp.elements[-1].color = (0.18, 0.95, 0.85, 1.0)
    nt.links.new(wave.outputs["Fac"], ramp_au.inputs["Fac"])

    # Soft aurora glow window between Z=0.05..0.42
    mask_ramp = nt.nodes.new("ShaderNodeValToRGB")
    mask_ramp.color_ramp.elements[0].position = 0.05
    mask_ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    e_mid = mask_ramp.color_ramp.elements.new(0.22)
    e_mid.color = (0.42, 0.42, 0.42, 1.0)
    mask_ramp.color_ramp.elements[-1].position = 0.46
    mask_ramp.color_ramp.elements[-1].color = (0.05, 0.05, 0.05, 1.0)
    nt.links.new(sep.outputs["Z"], mask_ramp.inputs["Fac"])

    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    nt.links.new(ramp_au.outputs["Color"], mul.inputs["A"])
    nt.links.new(mask_ramp.outputs["Color"], mul.inputs["B"])

    # Pinpoint twinkling Arctic stars across the night sky
    vor_stars = nt.nodes.new("ShaderNodeTexVoronoi")
    vor_stars.inputs["Scale"].default_value = 85.0
    nt.links.new(tc.outputs["Generated"], vor_stars.inputs["Vector"])
    star_ramp = nt.nodes.new("ShaderNodeValToRGB")
    star_ramp.color_ramp.elements[0].position = 0.0
    star_ramp.color_ramp.elements[0].color = (1.0, 1.0, 1.0, 1.0)
    star_ramp.color_ramp.elements[1].position = 0.075
    star_ramp.color_ramp.elements[1].color = (0.0, 0.0, 0.0, 1.0)
    nt.links.new(vor_stars.outputs["Distance"], star_ramp.inputs["Fac"])

    add_stars = nt.nodes.new("ShaderNodeMix")
    add_stars.data_type = "RGBA"
    add_stars.blend_type = "ADD"
    add_stars.inputs["Factor"].default_value = 0.65
    nt.links.new(mul.outputs["Result"], add_stars.inputs["A"])
    nt.links.new(star_ramp.outputs["Color"], add_stars.inputs["B"])

    add_sky = nt.nodes.new("ShaderNodeMix")
    add_sky.data_type = "RGBA"
    add_sky.blend_type = "ADD"
    add_sky.inputs["Factor"].default_value = 1.0
    nt.links.new(ramp_sky.outputs["Color"], add_sky.inputs["A"])
    nt.links.new(add_stars.outputs["Result"], add_sky.inputs["B"])

    nt.links.new(add_sky.outputs["Result"], bg.inputs["Color"])


def build_choppy_arctic_ocean():
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=140, y_subdivisions=140, size=220, location=(0, 20, -0.35))
    sea = bpy.context.active_object
    sea.name = "ArcticOcean"

    # Procedural wave displacement + Voronoi foam specular response!
    bm = bmesh.new()
    bm.from_mesh(sea.data)
    for v in bm.verts:
        x, y = v.co.x, v.co.y
        h = (
            math.sin(x * 0.24 + y * 0.14) * 0.42
            + math.cos(x * 0.55 - y * 0.42) * 0.22
            + math.sin(x * 1.15 + y * 0.95) * 0.08
        )
        v.co.z += h
    bm.to_mesh(sea.data)
    bm.free()

    bpy.ops.object.shade_smooth()
    mat = bpy.data.materials.new("ArcticSeaMat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.12
    bsdf.inputs["IOR"].default_value = 1.333
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.85

    tc = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 12.0
    noise.inputs["Detail"].default_value = 6.0
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])

    # Foam crest subtle color mix based on Z wave height
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geom.outputs["Position"], sep.inputs["Vector"])
    foam_ramp = nt.nodes.new("ShaderNodeValToRGB")
    foam_ramp.color_ramp.elements[0].position = 0.15
    foam_ramp.color_ramp.elements[0].color = (0.018, 0.095, 0.145, 1.0)
    foam_ramp.color_ramp.elements[1].position = 0.36
    foam_ramp.color_ramp.elements[1].color = (0.55, 0.78, 0.88, 1.0)
    nt.links.new(sep.outputs["Z"], foam_ramp.inputs["Fac"])
    nt.links.new(foam_ramp.outputs["Color"], bsdf.inputs["Base Color"])

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.32
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    sea.data.materials.append(mat)


def build_hero_ice_floe():
    # Jagged sculpted hexagonal/serrated glacier floe shelf under Radiation Santa
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=17.0, depth=6.0, location=(-10.0, 13.5, -0.7))
    floe = bpy.context.active_object
    floe.name = "HeroIceFloe"
    bm = bmesh.new()
    bm.from_mesh(floe.data)
    for v in bm.verts:
        ang = math.atan2(v.co.y, v.co.x)
        r = 1.0 + 0.22 * math.sin(ang * 5.0 + 0.4) + 0.12 * math.cos(ang * 9.0)
        if v.co.z > 0:
            v.co.x *= r * 0.94
            v.co.y *= r * 0.78
            v.co.z += 0.22 * math.sin(v.co.x * 0.28) * math.cos(v.co.y * 0.28)
        else:
            v.co.x *= r * 1.08
            v.co.y *= r * 0.86
    bm.to_mesh(floe.data)
    bm.free()
    bpy.ops.object.shade_smooth()

    # Crisp icy turquoise vertical rim + bright frosted snow top blended by Normal.Z!
    mat = bpy.data.materials.new("IceFloeMat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.28
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = 0.35

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geom.outputs["Normal"], sep.inputs["Vector"])
    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.elements[0].position = 0.45
    cr.color_ramp.elements[0].color = (0.18, 0.72, 0.95, 1.0)
    cr.color_ramp.elements[1].position = 0.78
    cr.color_ramp.elements[1].color = (0.90, 0.96, 1.0, 1.0)
    nt.links.new(sep.outputs["Z"], cr.inputs["Fac"])
    nt.links.new(cr.outputs["Color"], bsdf.inputs["Base Color"])

    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 8.0
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.25
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    floe.data.materials.append(mat)
    return floe


def build_driftwood_raft_with_survivor():
    m_plank = make_cc0_mat("RaftWood", "weathered_brown_planks", uv_scale=(2.0, 1.5))
    m_bark = make_cc0_mat("RaftLogs", "bark_brown_02", uv_scale=(1.5, 2.0))
    m_snow = make_solid_mat("RaftSnow", (0.92, 0.96, 1.0), rough=0.58)
    m_coat = make_solid_mat("ParkaNavy", (0.025, 0.045, 0.095), rough=0.84)
    m_fur = make_solid_mat("ParkaFur", (0.58, 0.46, 0.34), rough=0.92)
    m_skin = make_solid_mat("SurvivorSkin", (0.88, 0.66, 0.50), rough=0.52)
    m_hair = make_solid_mat("SurvivorHair", (0.22, 0.11, 0.06), rough=0.65)
    m_pants = make_solid_mat("SurvivorPants", (0.08, 0.10, 0.14), rough=0.85)
    m_boot = make_solid_mat("SurvivorBoot", (0.24, 0.12, 0.06), rough=0.65)

    raft_center = Vector((9.2, -3.5, 0.0))

    # 8 weathered timber deck planks + 2 cross-log floats
    for lx in (-4.8, 4.8):
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.65, depth=13.5, location=(raft_center.x + lx, raft_center.y, 0.1), rotation=(math.radians(90), 0, math.radians(-12)))
        lg = bpy.context.active_object
        lg.data.materials.append(m_bark)

    for i in range(9):
        px = raft_center.x - 5.2 + i * 1.32 + random.uniform(-0.04, 0.04)
        py = raft_center.y + random.uniform(-0.18, 0.18)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(px, py, 0.82), rotation=(0, 0, math.radians(-12 + random.uniform(-1.5, 1.5))))
        pl = bpy.ops.active_object if False else bpy.context.active_object
        pl.scale = (1.16, 11.8 + random.uniform(-0.4, 0.5), 0.42)
        pl.data.materials.append(m_plank)
        bpy.ops.object.shade_smooth()

    # Snow drift mounds on raft corners
    for sx, sy in [(5.4, -4.5), (12.8, 0.8)]:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.8, location=(sx, sy, 1.05))
        sn = bpy.context.active_object
        sn.scale = (1.3, 0.9, 0.35)
        sn.data.materials.append(m_snow)
        bpy.ops.object.shade_smooth()

    # Import SurvivalCampfire cleanly framed inside right side of raft (never cropped off edge!)
    cf_root, cf_meshes = import_fbx_group(
        os.path.join(REPO, "art", "blender", "exports", "SurvivalCampfire", "SurvivalCampfire.fbx"),
        "Campfire",
    )
    wire_fbx_pbr(
        cf_meshes,
        os.path.join(REPO, "art", "blender", "exports", "SurvivalCampfire", "SurvivalCampfire_Color.png"),
        os.path.join(REPO, "art", "blender", "exports", "SurvivalCampfire", "SurvivalCampfire_Normal.png"),
        os.path.join(REPO, "art", "blender", "exports", "SurvivalCampfire", "SurvivalCampfire_Rough.png"),
    )
    cf_root.location = (10.8, -5.0, 1.05)
    cf_root.scale = (0.76, 0.76, 0.76)

    # Emissive campfire flame tongues + warm fire PointLight
    for fx, fy, fz, fh in [(0.0, 0.0, 1.85, 1.7), (-0.3, 0.25, 1.65, 1.25), (0.3, -0.2, 1.7, 1.35)]:
        bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=0.45, radius2=0.03, depth=fh, location=(10.8 + fx, -5.0 + fy, fz))
        fl = bpy.context.active_object
        fl.data.materials.append(make_emissive_mat(f"Flame_{fh}", (1.0, 0.36, 0.04), 12.0))

    fire_ld = bpy.data.lights.new("CampfireLight", "POINT")
    fire_ld.energy = 2400.0
    fire_ld.color = (1.0, 0.52, 0.16)
    fire_ld.shadow_soft_size = 0.8
    fire_o = bpy.data.objects.new("CampfireLight", fire_ld)
    fire_o.location = (10.8, -5.0, 3.2)
    bpy.context.collection.objects.link(fire_o)

    # Articulated Blocky Roblox Winter Survivor aiming toward Radiation Santa (-9.5, 12.5, 10.2)
    surv_pos = Vector((6.8, -3.4, 1.05))
    aim_target = Vector((-9.4, 11.4, 10.6))
    aim_dir = (aim_target - Vector((surv_pos.x, surv_pos.y, 4.6))).normalized()
    surv = bpy.data.objects.new("SurvivorRoot", None)
    bpy.context.collection.objects.link(surv)
    surv.location = surv_pos
    surv.rotation_euler = aim_dir.to_track_quat("-Y", "Z").to_euler()

    def box(name, loc, scale, rot, mat):
        bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
        b = bpy.context.active_object
        b.name = name
        b.scale = scale
        b.data.materials.append(mat)
        b.parent = surv
        bev = b.modifiers.new("Bev", "BEVEL")
        bev.width = 0.08
        bev.segments = 2
        return b

    # Boots + Legs in wide action stance
    box("BootL", (-0.65, 0.3, 0.55), (1.05, 1.25, 1.1), (0, 0, 0.1), m_boot)
    box("BootR", (0.65, -0.35, 0.55), (1.05, 1.25, 1.1), (0, 0, -0.1), m_boot)
    box("LegL", (-0.65, 0.15, 1.8), (0.95, 0.95, 1.8), (math.radians(-12), 0, 0), m_pants)
    box("LegR", (0.65, -0.2, 1.8), (0.95, 0.95, 1.8), (math.radians(14), 0, 0), m_pants)
    # Winter parka torso + fluffy fur collar
    box("Torso", (0, 0, 3.65), (2.2, 1.25, 2.3), (math.radians(6), 0, 0), m_coat)
    box("FurCollar", (0, 0, 4.75), (2.45, 1.55, 0.55), (0, 0, 0), m_fur)
    # Left arm braced + Right extended gun arm aiming forward along -Y
    box("ArmL", (-1.55, -0.2, 3.45), (0.85, 0.85, 2.1), (math.radians(25), 0, math.radians(-12)), m_coat)
    box("ArmR", (1.35, -1.0, 4.1), (0.85, 2.15, 0.85), (math.radians(12), 0, 0), m_coat)

    # Head + face turned +58 deg toward 3/4 front-left so determined eyes, brows & mouth read crisp toward camera!
    hd_piv = bpy.data.objects.new("HeadPivot", None)
    bpy.context.collection.objects.link(hd_piv)
    hd_piv.parent = surv
    hd_piv.location = (0, 0, 5.55)
    hd_piv.rotation_euler = (0, 0, math.radians(58))

    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.78, depth=1.35, location=(0, 0, 0))
    hd = bpy.context.active_object
    hd.data.materials.append(m_skin)
    hd.parent = hd_piv
    bpy.ops.object.shade_smooth()
    for bnm, bloc, bsc, brot, bmt in [
        ("HairTop", (0, 0.06, 0.73), (1.72, 1.65, 0.65), (math.radians(-8), 0, 0), m_hair),
        ("HairBack", (0, 0.72, 0.17), (1.62, 0.5, 1.15), (0, 0, 0), m_hair),
        ("EyeL", (-0.28, -0.78, 0.08), (0.17, 0.08, 0.25), (0, 0, 0), make_solid_mat("EyeK", (0.04, 0.04, 0.05), 0.1)),
        ("EyeR", (0.28, -0.78, 0.08), (0.17, 0.08, 0.25), (0, 0, 0), make_solid_mat("EyeK2", (0.04, 0.04, 0.05), 0.1)),
        ("BrowL", (-0.28, -0.80, 0.28), (0.36, 0.08, 0.10), (0, math.radians(-16), 0), m_hair),
        ("BrowR", (0.28, -0.80, 0.28), (0.36, 0.08, 0.10), (0, math.radians(16), 0), m_hair),
        ("Mouth", (0, -0.79, -0.25), (0.42, 0.08, 0.10), (0, math.radians(8), 0), make_solid_mat("MouthK", (0.12, 0.04, 0.04), 0.3)),
    ]:
        bx = box(bnm, bloc, bsc, brot, bmt)
        bx.parent = hd_piv

    # Attach REAL Blorp Blaster FBX firmly gripped in right hand!
    gun_v7 = os.path.join(SBY, "guns2", "v7")
    g_root, g_meshes = import_fbx_group(os.path.join(gun_v7, "AlienBlaster.fbx"), "BlorpBody")
    wire_fbx_pbr(
        g_meshes,
        os.path.join(gun_v7, "AlienBlaster_Color.png"),
        os.path.join(gun_v7, "AlienBlaster_Normal.png"),
        os.path.join(gun_v7, "AlienBlaster_Rough.png"),
    )
    h_root, h_meshes = import_fbx_group(os.path.join(gun_v7, "AlienBlaster_Head_Mad.fbx"), "BlorpHead")
    wire_fbx_pbr(
        h_meshes,
        os.path.join(gun_v7, "AlienBlaster_Head_Mad_Color.png"),
        os.path.join(gun_v7, "AlienBlaster_Head_Mad_Normal.png"),
        os.path.join(gun_v7, "AlienBlaster_Head_Mad_Rough.png"),
    )
    for part_r in (g_root, h_root):
        part_r.parent = surv
        part_r.location = (1.35, -2.05, 4.45)
        part_r.scale = (1.35, 1.35, 1.35)
        part_r.rotation_euler = (math.radians(-12), 0, 0)

    # Muzzle tip -> Radiation Santa chest left of candy-cane hammer!
    bpy.context.view_layer.update()
    muzzle = g_root.matrix_world @ Vector((0.0, -1.68, 0.72))
    impact = Vector((-9.4, 11.4, 10.6))
    return muzzle, impact


def build_plasma_beam(muzzle: Vector, impact: Vector):
    m_core = make_emissive_mat("PlasmaCore", (0.75, 0.98, 1.0), 48.0)
    m_halo = make_emissive_mat("PlasmaHalo", (0.06, 0.85, 1.0), 22.0)

    mid = (muzzle + impact) * 0.5
    vec = impact - muzzle
    length = vec.length
    quat = vec.normalized().to_track_quat("Z", "Y")

    # Inner sharp bright beam core
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.09, depth=length, location=mid)
    b1 = bpy.context.active_object
    b1.rotation_euler = quat.to_euler()
    b1.data.materials.append(m_core)

    # Outer cyan translucent glow sheath
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.22, depth=length, location=mid)
    b2 = bpy.context.active_object
    b2.rotation_euler = quat.to_euler()
    b2.data.materials.append(m_halo)
    # Give outer halo glassy Additive/Transparent falloff cleanly via Mix Shader?
    # Pure additive glass-like look works cleanly with emission + low opacity
    mat2 = b2.data.materials[0]
    nt = mat2.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    mixs = nt.nodes.new("ShaderNodeMixShader")
    mixs.inputs["Fac"].default_value = 0.35
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (0.05, 0.88, 1.0, 1.0)
    em.inputs["Strength"].default_value = 18.0
    nt.links.new(tr.outputs["BSDF"], mixs.inputs[1])
    nt.links.new(em.outputs["Emission"], mixs.inputs[2])
    nt.links.new(mixs.outputs["Shader"], out.inputs["Surface"])

    # Muzzle flash & Chest Impact burst spikes + real cyan PointLights (sleek, never covering gun!)
    for spot, rad, eng in [(muzzle, 0.18, 1600.0), (impact, 0.45, 4800.0)]:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=rad, location=spot)
        sp = bpy.context.active_object
        sp.data.materials.append(m_core)
        for s_i in range(8):
            dir_v = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-1, 1))).normalized()
            bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=rad * 0.28, radius2=0.015, depth=rad * 3.2, location=spot + dir_v * rad * 1.4)
            sk = bpy.context.active_object
            sk.rotation_euler = dir_v.to_track_quat("Z", "Y").to_euler()
            sk.data.materials.append(m_halo)
        ld = bpy.data.lights.new("PlasmaLight", "POINT")
        ld.energy = eng
        ld.color = (0.15, 0.92, 1.0)
        ld.shadow_soft_size = 1.0
        lo = bpy.data.objects.new("PlasmaLight", ld)
        lo.location = spot + Vector((0, -1.5, 0.5))
        bpy.context.collection.objects.link(lo)


def build_presents_and_decorated_pines():
    gift_cols = [(0.86, 0.14, 0.18), (0.14, 0.52, 0.88), (0.18, 0.72, 0.34), (0.62, 0.20, 0.78), (0.95, 0.76, 0.14)]
    rib_cols = [(0.98, 0.82, 0.20), (0.95, 0.95, 0.98)]
    gift_spots = [
        (-16.5, 10.5, 2.0, 2.2, 0.3), (-14.2, 8.8, 1.9, 1.8, -0.5),
        (-3.2, 9.2, 2.1, 2.4, 0.4), (-0.8, 11.4, 1.8, 1.7, -0.2),
        (-19.5, 14.5, 2.1, 2.5, 0.7), (16.5, 18.0, 1.6, 2.0, -0.4),
    ]
    for idx, (gx, gy, gz, sz, rot) in enumerate(gift_spots):
        gm = make_solid_mat(f"GiftBox_{idx}", gift_cols[idx % len(gift_cols)], rough=0.35)
        rm = make_solid_mat(f"GiftRib_{idx}", rib_cols[idx % len(rib_cols)], rough=0.22, metal=0.6)
        bpy.ops.mesh.primitive_cube_add(size=sz, location=(gx, gy, gz + sz * 0.5), rotation=(0, 0, rot))
        b = bpy.context.active_object
        b.data.materials.append(gm)
        for rx, ry in [(sz + 0.12, sz * 0.18), (sz * 0.18, sz + 0.12)]:
            bpy.ops.mesh.primitive_cube_add(size=1, location=(gx, gy, gz + sz * 0.52), rotation=(0, 0, rot))
            r = bpy.context.active_object
            r.scale = (rx, ry, sz + 0.12)
            r.data.materials.append(rm)

    # Frosted pines left & right + glowing multicolor string bulbs!
    pine_fbx = os.path.join(REPO, "art", "blender", "exports", "BiomeFrostPine.fbx")
    bulb_cols = [(1.0, 0.2, 0.15), (1.0, 0.85, 0.15), (0.15, 0.95, 0.45), (0.2, 0.75, 1.0)]
    for idx, (px, py, pz, sc) in enumerate([
        (-21.5, 13.5, 0.2, 1.45), (-25.0, 19.0, 0.0, 1.15),
        (17.5, 12.0, 0.0, 1.35), (21.5, 18.5, 0.0, 1.10),
    ]):
        pr, _ = import_fbx_group(pine_fbx, f"Pine_{idx}")
        pr.location = (px, py, pz)
        pr.scale = (sc, sc, sc)
        # Twinkle ornament bulbs spiraled around the tree!
        if idx in (0, 2):
            for bi in range(18):
                t = bi / 17.0
                ang = t * math.pi * 6.0 + idx
                rad = (4.6 - t * 3.1) * sc
                bz = pz + (3.6 + t * 9.5) * sc
                bpy.ops.mesh.primitive_uv_sphere_add(radius=0.28 * sc, location=(px + math.cos(ang) * rad, py + math.sin(ang) * rad, bz))
                bb = bpy.context.active_object
                bb.data.materials.append(make_emissive_mat(f"Bulb_{idx}_{bi}", bulb_cols[bi % len(bulb_cols)], 14.0))


def build_scene():
    clear_scene()
    setup_aurora_world()
    build_choppy_arctic_ocean()
    build_hero_ice_floe()

    # Hero 1: RadiationSanta FBX on HeroIceFloe
    santa_dir = os.path.join(REPO, "art", "blender", "exports", "RadiationSanta")
    s_root, s_meshes = import_fbx_group(os.path.join(santa_dir, "RadiationSanta.fbx"), "RadiationSanta")
    wire_fbx_pbr(
        s_meshes,
        os.path.join(santa_dir, "RadiationSanta_Color.png"),
        os.path.join(santa_dir, "RadiationSanta_Normal.png"),
        os.path.join(santa_dir, "RadiationSanta_Rough.png"),
        os.path.join(santa_dir, "RadiationSanta_Metal.png"),
        emissive_hint="santa",
    )
    s_root.location = (-9.5, 12.5, 1.65)
    s_root.scale = (1.02, 1.02, 1.02)
    s_root.rotation_euler = (0, 0, math.radians(-22))

    # Ambient toxic lime backlight on Radiation Santa's glowing reactor tank!
    reac_ld = bpy.data.lights.new("ReactorGlow", "POINT")
    reac_ld.energy = 3200.0
    reac_ld.color = (0.35, 1.0, 0.25)
    reac_ld.shadow_soft_size = 1.5
    reac_o = bpy.data.objects.new("ReactorGlow", reac_ld)
    reac_o.location = (-12.5, 15.5, 11.5)
    bpy.context.collection.objects.link(reac_o)

    # Hero 2: Driftwood Raft + Winter Survivor + Blorp Blaster + Campfire
    muzzle, impact = build_driftwood_raft_with_survivor()
    build_plasma_beam(muzzle, impact)

    # Sharks: real Fin.fbx leaping cleanly out in open water (zero ice clipping!)
    fin_fbx = os.path.join(SBY, "real6", "Fin.fbx")
    fin_specs = [
        ((-12.2, -5.2, -1.1), (math.radians(-16), math.radians(10), math.radians(122)), 1.0),
        ((0.8, -5.8, -1.35), (math.radians(-18), math.radians(-8), math.radians(142)), 0.85),
    ]
    for si, (loc, rot, sc) in enumerate(fin_specs):
        fr, fmeshes = import_fbx_group(fin_fbx, f"Shark_{si}")
        wire_fbx_pbr(
            fmeshes,
            os.path.join(SBY, "real6", "Fin_Color.png"),
            os.path.join(SBY, "real6", "Fin_Normal.png"),
            os.path.join(SBY, "real6", "Fin_Rough.png"),
        )
        fr.location = loc
        fr.rotation_euler = rot
        fr.scale = (sc, sc, sc)

    # Framing Distant Background Glaciers (smooth shaded + pushed cleanly onto distant horizon!)
    glac_fbx = os.path.join(REPO, "art", "blender", "exports", "BiomeGlacierMassif.fbx")
    for gi, (gx, gy, gz, grot, gsc) in enumerate([
        (-29.0, 48.0, -10.0, 0.3, (1.45, 1.35, 1.35)),
        (31.0, 50.0, -10.0, -0.8, (1.35, 1.35, 1.25)),
        (6.0, 82.0, -14.0, 1.4, (1.6, 1.5, 0.95)),
    ]):
        gr, gmeshes = import_fbx_group(glac_fbx, f"Glacier_{gi}")
        gr.location = (gx, gy, gz)
        gr.rotation_euler = (0, 0, grot)
        gr.scale = gsc
        for gm in gmeshes:
            bpy.context.view_layer.objects.active = gm
            gm.select_set(True)
            bpy.ops.object.shade_smooth()
            gm.select_set(False)

    build_presents_and_decorated_pines()

    # Falling 3D Ice Snowflakes for authentic depth of field
    m_flake = make_emissive_mat("SnowflakeGlow", (0.92, 0.97, 1.0), 3.0)
    for _ in range(90):
        bpy.ops.mesh.primitive_ico_sphere_add(
            subdivisions=1,
            radius=random.uniform(0.06, 0.14),
            location=(random.uniform(-24, 24), random.uniform(-6, 36), random.uniform(1.5, 22.0)),
        )
        flk = bpy.context.active_object
        flk.data.materials.append(m_flake)

    # Studio 3-point + dramatic aurora key light + moonlight rim
    sun_ld = bpy.data.lights.new("ArcticMoonKey", "SUN")
    sun_ld.energy = 2.8
    sun_ld.color = (0.76, 0.90, 1.0)
    sun_ld.angle = math.radians(8.0)
    sun_o = bpy.data.objects.new("ArcticMoonKey", sun_ld)
    sun_o.rotation_euler = (math.radians(52), math.radians(-18), math.radians(-38))
    bpy.context.collection.objects.link(sun_o)

    rim_ld = bpy.data.lights.new("AuroraRim", "AREA")
    rim_ld.energy = 9000.0
    rim_ld.size = 22.0
    rim_ld.color = (0.18, 0.95, 0.72)
    rim_o = bpy.data.objects.new("AuroraRim", rim_ld)
    rim_o.location = (0, 34, 28)
    rim_o.rotation_euler = (Vector((-2, 6, 6)) - rim_o.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(rim_o)

    fill_ld = bpy.data.lights.new("CoolFill", "AREA")
    fill_ld.energy = 3200.0
    fill_ld.size = 18.0
    fill_ld.color = (0.45, 0.72, 1.0)
    fill_o = bpy.data.objects.new("CoolFill", fill_ld)
    fill_o.location = (18, -16, 12)
    fill_o.rotation_euler = (Vector((-4, 8, 6)) - fill_o.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(fill_o)

    # Hero Wide 25mm Low-Angle Cinematic Camera framing Santa head-to-toe (left), Sharks, Campfire Raft & Blorp Blaster (right)
    cam_d = bpy.data.cameras.new("ThumbCam")
    cam_d.lens = 25.0
    cam_d.clip_end = 500.0
    cam_o = bpy.data.objects.new("ThumbCam", cam_d)
    bpy.context.collection.objects.link(cam_o)
    cam_o.location = (1.6, -24.5, 6.4)
    focus_pt = Vector((-1.4, 10.0, 7.6))
    cam_o.rotation_euler = (focus_pt - cam_o.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_o

    # Render settings: Cycles + OpenImageDenoise + AgX + Compositor FOG_GLOW!
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24 if PREVIEW else 96
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 960 if PREVIEW else 2560
    scene.render.resolution_y = 540 if PREVIEW else 1440
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = OUT_PATH

    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    scene.view_settings.exposure = 0.25

    # Blender 5.3 Compositor setup (cg.interface socket + NodeGroupOutput -> Fog Glow!)
    try:
        cg = bpy.data.node_groups.new("ThumbComp", "CompositorNodeTree")
        cg.interface.new_socket(name="Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        scene.compositing_node_group = cg
        rl = cg.nodes.new("CompositorNodeRLayers")
        gl = cg.nodes.new("CompositorNodeGlare")
        gl.inputs["Type"].default_value = "Fog Glow"
        gl.inputs["Quality"].default_value = "Medium" if PREVIEW else "High"
        gl.inputs["Threshold"].default_value = 1.4
        gl.inputs["Strength"].default_value = 0.45
        gl.inputs["Size"].default_value = 7
        co = cg.nodes.new("NodeGroupOutput")
        cg.links.new(rl.outputs["Image"], gl.inputs["Image"])
        cg.links.new(gl.outputs["Image"], co.inputs["Image"])
    except Exception as exc:
        print("[compositor skipped]", exc)

    bpy.ops.render.render(write_still=True)
    print(f"[thumb_snow_santa_v2] Saved pure Cycles render -> {OUT_PATH}")


if __name__ == "__main__":
    build_scene()
