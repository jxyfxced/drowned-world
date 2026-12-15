"""
Blender 4.x Python script: Sunny Bay Living Alien Bio-Pistol (Full 360° 3D Model)
Organic, expressive talking alien sidearm built with full 360° 3D geometry:
  - Curved organic blue slug-like grip + trigger nub (origin at palm grip for Roblox Tool.Handle)
  - Expressive rear face looking at the player: bulging 3D eyes, brow ridges, grin & 3D teeth
  - Separately hinged LowerJaw (pivots open/closed for firing & talking animations)
  - Separate curved Antennae with glowing coral-red clubbed tips (for idle wiggle)
  - Tapering organic barrel with magenta/coral dorsal crest spines & mottled flank nodules
  - 6 bioluminescent neon-green side energy pods (3 left, 3 right) in dark purple sockets
  - Flared organic Muzzle tip with glowing recessed plasma core

Run headlessly:
    blender --background --python alien_gun.py -- --out alien_gun.fbx
"""

import bpy
import math
import sys
import os


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.05, roughness=0.42, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def shade_smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True


def add_sphere(name, radius, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), segs=24, rings=16, mat=None):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=segs,
        ring_count=rings,
        radius=radius,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    shade_smooth(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj


def add_cyl(name, radius, depth, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), verts=20, mat=None):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=verts,
        radius=radius,
        depth=depth,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    shade_smooth(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj


def add_torus(name, major_r, minor_r, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), mat=None):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_r,
        minor_radius=minor_r,
        major_segments=24,
        minor_segments=12,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    shade_smooth(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj


def add_tube(name, points, radii, mat=None, bevel_res=6):
    curve_data = bpy.data.curves.new(name=f"{name}_Curve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.resolution_u = 10
    curve_data.bevel_depth = 1.0
    curve_data.bevel_resolution = bevel_res
    curve_data.use_fill_caps = True

    spline = curve_data.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for idx, (pt, rad) in enumerate(zip(points, radii)):
        spline.points[idx].co = (pt[0], pt[1], pt[2], 1.0)
        spline.points[idx].radius = rad

    curve_obj = bpy.data.objects.new(name, curve_data)
    bpy.context.collection.objects.link(curve_obj)
    bpy.ops.object.select_all(action="DESELECT")
    curve_obj.select_set(True)
    bpy.context.view_layer.objects.active = curve_obj
    bpy.ops.object.convert(target="MESH")
    mesh_obj = bpy.context.active_object
    mesh_obj.name = name
    shade_smooth(mesh_obj)
    if mat:
        mesh_obj.data.materials.append(mat)
    return mesh_obj


def join_objects(name, objs, origin=(0, 0, 0)):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    bpy.context.scene.cursor.location = origin
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    return obj


def build_alien_gun():
    clear_scene()

    # Materials: vibrant living bio-pistol palette
    mat_skin_blue = make_mat("AlienSkinBlue", (0.05, 0.42, 0.94), metallic=0.04, roughness=0.36)
    mat_skin_deep = make_mat("AlienSkinDeepBlue", (0.03, 0.24, 0.68), metallic=0.05, roughness=0.40)
    mat_purple = make_mat("AlienBioPurple", (0.34, 0.10, 0.56), metallic=0.06, roughness=0.38)
    mat_magenta = make_mat("AlienBioMagenta", (0.82, 0.16, 0.52), metallic=0.05, roughness=0.36)
    mat_coral = make_mat("AlienBioCoral", (0.96, 0.34, 0.18), metallic=0.04, roughness=0.34)
    mat_antenna_tip = make_mat("AntennaTipGlow", (0.96, 0.14, 0.14), metallic=0.02, roughness=0.25, emission=(1.0, 0.18, 0.12), emission_strength=1.4)
    mat_eye_white = make_mat("EyeWhite", (0.96, 0.97, 0.95), metallic=0.0, roughness=0.18)
    mat_pupil = make_mat("EyePupil", (0.03, 0.03, 0.04), metallic=0.0, roughness=0.10)
    mat_mouth_dark = make_mat("MouthInterior", (0.14, 0.03, 0.06), metallic=0.0, roughness=0.65)
    mat_teeth = make_mat("AlienTeeth", (0.95, 0.94, 0.88), metallic=0.0, roughness=0.22)
    mat_glow_green = make_mat("BioPodGlow", (0.58, 1.0, 0.14), metallic=0.0, roughness=0.14, emission=(0.52, 1.0, 0.12), emission_strength=4.5)
    mat_muzzle_glow = make_mat("MuzzleCoreGlow", (0.16, 0.92, 1.0), metallic=0.0, roughness=0.12, emission=(0.14, 0.90, 1.0), emission_strength=5.0)

    # ------------------------------------------------------------------
    # 1. HANDLE (Main body, curved organic grip, barrel, face, bio-pods)
    #    +Y = Forward barrel, -Y = Rear face looking at player
    #    Origin at (0, -0.38, -0.58) so Roblox Tool.Handle sits in palm
    # ------------------------------------------------------------------
    handle_parts = []

    # Curved organic grip (neck-like fleshy handle descending downward)
    grip_pts = [
        (0.0, -0.26, -0.10),
        (0.0, -0.32, -0.36),
        (0.0, -0.39, -0.62),
        (0.0, -0.45, -0.88),
        (0.0, -0.49, -1.06),
    ]
    grip_rads = [0.24, 0.19, 0.18, 0.20, 0.17]
    handle_parts.append(add_tube("OrganicGrip", grip_pts, grip_rads, mat=mat_skin_blue))
    # Rounded fleshy pommel cap at bottom of grip
    handle_parts.append(add_sphere("GripPommel", 0.19, loc=(0.0, -0.49, -1.08), scale=(0.95, 1.05, 0.85), mat=mat_skin_deep))
    # Subtle grip ribs on the front of the handle for finger traction
    for idx, rz in enumerate((-0.44, -0.60, -0.76)):
        ry = -0.20 - idx * 0.05
        handle_parts.append(add_sphere(f"GripRib_{idx}", 0.09, loc=(0.0, ry, rz), scale=(1.55, 0.55, 0.55), mat=mat_skin_deep))
    # Organic trigger nub in front of upper grip
    handle_parts.append(add_tube(
        "TriggerNub",
        [(0.0, -0.16, -0.26), (0.0, -0.02, -0.34), (0.0, -0.08, -0.46)],
        [0.06, 0.045, 0.038],
        mat=mat_purple,
    ))

    # Main head & tapering bio-barrel spine (+Y forward)
    body_pts = [
        (0.0, -0.42, 0.10),
        (0.0, -0.12, 0.14),
        (0.0,  0.26, 0.16),
        (0.0,  0.68, 0.15),
        (0.0,  1.12, 0.12),
        (0.0,  1.52, 0.09),
    ]
    body_rads = [0.36, 0.38, 0.35, 0.30, 0.25, 0.19]
    handle_parts.append(add_tube("MainBioBody", body_pts, body_rads, mat=mat_skin_blue))

    # Rounded rear skull / forehead dome + cheek puffs for expressive face
    handle_parts.append(add_sphere("HeadDome", 0.39, loc=(0.0, -0.34, 0.14), scale=(1.04, 1.08, 0.98), mat=mat_skin_blue))
    for sx in (-0.25, 0.25):
        handle_parts.append(add_sphere(f"Cheek_{sx}", 0.17, loc=(sx, -0.52, -0.01), scale=(1.0, 0.9, 0.85), mat=mat_skin_blue))

    # Expressive 3D bulging cartoon eyes facing the player (-Y)
    for sx, tilt in ((-0.16, -0.22), (0.16, 0.22)):
        sign = 1 if sx > 0 else -1
        # Eyeball
        handle_parts.append(add_sphere(f"Eyeball_{sx}", 0.135, loc=(sx, -0.66, 0.20), scale=(0.98, 0.85, 1.08), mat=mat_eye_white))
        # Dark pupil slightly inward & facing player
        handle_parts.append(add_sphere(f"Pupil_{sx}", 0.055, loc=(sx - sign * 0.02, -0.765, 0.20), scale=(0.9, 0.45, 1.0), mat=mat_pupil))
        # Expressive upper eyelid / brow ridge
        handle_parts.append(add_sphere(
            f"BrowRidge_{sx}",
            0.14,
            loc=(sx, -0.63, 0.30),
            scale=(1.15, 0.95, 0.46),
            rot=(math.radians(16), tilt, 0),
            mat=mat_skin_blue,
        ))
        # Subtle lower eyelid rim
        handle_parts.append(add_sphere(
            f"LowerLid_{sx}",
            0.11,
            loc=(sx, -0.64, 0.09),
            scale=(1.05, 0.80, 0.30),
            mat=mat_skin_deep,
        ))

    # Recessed dark mouth interior + upper lip + upper teeth row
    handle_parts.append(add_sphere("MouthCavity", 0.22, loc=(0.0, -0.58, -0.06), scale=(1.18, 0.72, 0.56), mat=mat_mouth_dark))
    handle_parts.append(add_torus(
        "UpperLip",
        0.22,
        0.048,
        loc=(0.0, -0.61, -0.01),
        rot=(math.radians(82), 0, 0),
        scale=(1.18, 0.75, 0.60),
        mat=mat_skin_blue,
    ))
    for i in range(-3, 4):
        ang = i * 0.19
        tx = math.sin(ang) * 0.22
        ty = -0.67 - math.cos(ang) * 0.05
        handle_parts.append(add_sphere(f"UpperTooth_{i}", 0.036, loc=(tx, ty, -0.035), scale=(0.85, 0.55, 1.05), mat=mat_teeth))

    # Mottled purple/magenta/coral dorsal armor & organic spine fins along top of barrel
    dorsal_specs = [
        (0.05, 0.48, 0.17, mat_purple),
        (0.32, 0.49, 0.16, mat_purple),
        (0.58, 0.47, 0.15, mat_magenta),
        (0.84, 0.43, 0.14, mat_magenta),
        (1.08, 0.39, 0.12, mat_coral),
        (1.32, 0.34, 0.11, mat_coral),
    ]
    for idx, (dy, dz, rad, mat) in enumerate(dorsal_specs):
        handle_parts.append(add_sphere(
            f"DorsalCrest_{idx}",
            rad,
            loc=(0.0, dy, dz),
            scale=(0.82, 1.35, 0.85),
            rot=(math.radians(-18), 0, 0),
            mat=mat,
        ))

    # Organic purple-to-coral flank spots/nodules on BOTH left and right sides
    flank_spots = [
        (0.22, 0.32, 0.26, 0.12, mat_purple),
        (0.54, 0.30, 0.24, 0.11, mat_magenta),
        (0.88, 0.26, 0.21, 0.10, mat_coral),
        (1.22, 0.22, 0.18, 0.09, mat_coral),
    ]
    for sx_sign in (-1, 1):
        for idx, (fy, fz, fx_off, frad, fmat) in enumerate(flank_spots):
            handle_parts.append(add_sphere(
                f"FlankSpot_{sx_sign}_{idx}",
                frad,
                loc=(sx_sign * fx_off, fy, fz),
                scale=(0.62, 1.25, 0.90),
                mat=fmat,
            ))

    # 6 Bioluminescent neon-green side energy pods (3 left, 3 right) in dark purple sockets
    pod_specs = [
        (0.38, 0.05, 0.30, 0.105),
        (0.76, 0.05, 0.27, 0.095),
        (1.12, 0.05, 0.23, 0.085),
    ]
    for sx_sign in (-1, 1):
        for idx, (py, pz, px_off, prad) in enumerate(pod_specs):
            # Dark purple fleshy socket ring
            handle_parts.append(add_torus(
                f"BioSocket_{sx_sign}_{idx}",
                prad * 1.12,
                prad * 0.36,
                loc=(sx_sign * px_off, py, pz),
                rot=(0, math.radians(90), 0),
                mat=mat_purple,
            ))
            # Glowing neon-green energy orb nestled inside
            handle_parts.append(add_sphere(
                f"BioGlowOrb_{sx_sign}_{idx}",
                prad * 0.92,
                loc=(sx_sign * (px_off + sx_sign * 0.025), py, pz),
                scale=(0.68, 1.05, 1.05),
                mat=mat_glow_green,
            ))

    # Underside dark purple belly ridge running cleanly under the barrel
    belly_pts = [
        (0.0, 0.02, -0.15),
        (0.0, 0.55, -0.14),
        (0.0, 1.08, -0.10),
        (0.0, 1.46, -0.07),
    ]
    belly_rads = [0.20, 0.18, 0.14, 0.10]
    handle_parts.append(add_tube("BellyRidge", belly_pts, belly_rads, mat=mat_purple))

    handle = join_objects("Handle", handle_parts, origin=(0.0, -0.38, -0.58))

    # ------------------------------------------------------------------
    # 2. LOWER JAW (Hinged at (0, -0.38, -0.14) for talking/firing anims)
    # ------------------------------------------------------------------
    jaw_parts = []
    jaw_parts.append(add_sphere("LowerChin", 0.24, loc=(0.0, -0.56, -0.14), scale=(1.12, 0.92, 0.55), mat=mat_skin_blue))
    jaw_parts.append(add_torus(
        "LowerLip",
        0.21,
        0.044,
        loc=(0.0, -0.60, -0.11),
        rot=(math.radians(82), 0, 0),
        scale=(1.15, 0.72, 0.55),
        mat=mat_skin_blue,
    ))
    for i in range(-2, 3):
        ang = i * 0.21
        tx = math.sin(ang) * 0.20
        ty = -0.66 - math.cos(ang) * 0.045
        jaw_parts.append(add_sphere(f"LowerTooth_{i}", 0.032, loc=(tx, ty, -0.085), scale=(0.85, 0.55, 0.95), mat=mat_teeth))

    lower_jaw = join_objects("LowerJaw", jaw_parts, origin=(0.0, -0.38, -0.14))
    lower_jaw.parent = handle

    # ------------------------------------------------------------------
    # 3. ANTENNAE (Parented to Handle, origin at crown for idle bounce)
    # ------------------------------------------------------------------
    ant_parts = []
    for sx_sign in (-1, 1):
        ant_pts = [
            (sx_sign * 0.12, -0.26, 0.44),
            (sx_sign * 0.18, -0.22, 0.62),
            (sx_sign * 0.28, -0.14, 0.76),
            (sx_sign * 0.36, -0.06, 0.83),
        ]
        ant_rads = [0.042, 0.030, 0.024, 0.034]
        ant_parts.append(add_tube(f"AntennaStalk_{sx_sign}", ant_pts, ant_rads, mat=mat_purple))
        ant_parts.append(add_sphere(
            f"AntennaTip_{sx_sign}",
            0.058,
            loc=(sx_sign * 0.38, -0.04, 0.85),
            scale=(0.85, 1.35, 0.90),
            rot=(math.radians(22), 0, sx_sign * math.radians(-28)),
            mat=mat_antenna_tip,
        ))

    antennae = join_objects("Antennae", ant_parts, origin=(0.0, -0.24, 0.44))
    antennae.parent = handle

    # ------------------------------------------------------------------
    # 4. MUZZLE (Flared organic nozzle + glowing plasma core at front tip)
    # ------------------------------------------------------------------
    muzzle_parts = []
    muzzle_parts.append(add_torus(
        "MuzzleLip",
        0.16,
        0.062,
        loc=(0.0, 1.62, 0.08),
        rot=(math.radians(90), 0, 0),
        mat=mat_skin_blue,
    ))
    muzzle_parts.append(add_cyl(
        "MuzzleNeck",
        0.16,
        0.18,
        loc=(0.0, 1.54, 0.08),
        rot=(math.radians(90), 0, 0),
        mat=mat_coral,
    ))
    muzzle_parts.append(add_sphere(
        "MuzzleCore",
        0.115,
        loc=(0.0, 1.61, 0.08),
        scale=(1.0, 0.55, 1.0),
        mat=mat_muzzle_glow,
    ))

    muzzle = join_objects("Muzzle", muzzle_parts, origin=(0.0, 1.68, 0.08))
    muzzle.parent = handle


def main():
    out_path = "alien_gun.fbx"
    if "--" in sys.argv:
        args = sys.argv[sys.argv.index("--") + 1:]
        if "--out" in args:
            out_path = args[args.index("--out") + 1]

    build_alien_gun()
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    bpy.ops.export_scene.fbx(
        filepath=out_path,
        use_selection=False,
        global_scale=0.01,
        apply_unit_scale=True,
        bake_space_transform=True,
        path_mode="COPY",
        embed_textures=True,
    )
    print(f"[alien_gun.py] Exported {out_path}")


if __name__ == "__main__":
    main()