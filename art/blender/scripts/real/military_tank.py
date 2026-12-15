"""
Blender 4.x Python script: Sunny Bay Amphibious Patrol Tank (Full 360° 3D Model)
Matches the stylized amphibious tank design with:
  - Sloped boat-bow hull + yellow/black hazard bumper & side plates
  - Big round front glowing headlight with bezel
  - Side buoyancy sponsons + chunky gear-wheeled treads (LeftTread / RightTread)
  - Turret with orange life-preserver ring, radar dish, whip antenna, commander hatch
  - Independently pivotable Barrel with muzzle brake & mantlet
  - Twin rear exhaust stacks + amphibious water-jet pods

Run headlessly:
    blender --background --python military_tank.py -- --out military_tank.fbx
"""

import bpy
import math
import sys
import os

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def make_mat(name, color, metallic=0.15, roughness=0.55, emission=None, emission_strength=0.0):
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

def add_box(name, size, loc=(0, 0, 0), rot=(0, 0, 0), mat=None, bevel=0.06):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if mat:
        obj.data.materials.append(mat)
    return obj

def add_cyl(name, radius, depth, loc=(0, 0, 0), rot=(0, 0, 0), verts=16, mat=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if mat:
        obj.data.materials.append(mat)
    return obj

def add_torus(name, major_r, minor_r, loc=(0, 0, 0), rot=(0, 0, 0), mat=None):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_r,
        minor_radius=minor_r,
        major_segments=20,
        minor_segments=10,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.active_object
    obj.name = name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if mat:
        obj.data.materials.append(mat)
    return obj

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

def build_tank():
    clear_scene()

    mat_olive = make_mat("TankOlive", (0.34, 0.44, 0.22), metallic=0.18, roughness=0.52)
    mat_olive_dark = make_mat("TankOliveDark", (0.22, 0.29, 0.14), metallic=0.22, roughness=0.58)
    mat_steel = make_mat("TankSteel", (0.20, 0.22, 0.23), metallic=0.65, roughness=0.38)
    mat_tread = make_mat("TankTread", (0.12, 0.11, 0.10), metallic=0.15, roughness=0.82)
    mat_yellow = make_mat("HazardYellow", (0.94, 0.72, 0.10), metallic=0.08, roughness=0.42)
    mat_black = make_mat("HazardBlack", (0.06, 0.06, 0.07), metallic=0.10, roughness=0.50)
    mat_orange = make_mat("LifeRingOrange", (0.92, 0.34, 0.10), metallic=0.05, roughness=0.45)
    mat_white = make_mat("LifeRingWhite", (0.94, 0.94, 0.92), metallic=0.02, roughness=0.45)
    mat_light = make_mat("HeadlightGlow", (1.0, 0.92, 0.58), metallic=0.0, roughness=0.12, emission=(1.0, 0.90, 0.55), emission_strength=4.0)

    # ------------------------------------------------------------------
    # 1. HULL (Full 360° amphibious boat-bow body + headlight + exhausts)
    # ------------------------------------------------------------------
    hull_parts = []
    # Main lower boat hull & sloped upper glacis
    hull_parts.append(add_box("HullLower", (8.0, 14.8, 2.8), loc=(0, -0.2, 2.3), mat=mat_olive, bevel=0.30))
    hull_parts.append(add_box("HullUpper", (7.4, 12.2, 1.9), loc=(0, -0.8, 4.2), mat=mat_olive, bevel=0.22))
    hull_parts.append(add_box("BoatBow", (7.8, 4.4, 2.2), loc=(0, 7.6, 2.8), rot=(math.radians(24), 0, 0), mat=mat_olive, bevel=0.22))
    # Front yellow/black hazard bumper strip
    hull_parts.append(add_box("FrontBumper", (8.3, 0.7, 1.0), loc=(0, 9.2, 2.9), mat=mat_yellow, bevel=0.08))
    for i in range(-3, 4, 2):
        hull_parts.append(add_box(f"FrontStripe_{i}", (0.85, 0.78, 1.04), loc=(i * 1.1, 9.22, 2.9), rot=(0, math.radians(22), 0), mat=mat_black, bevel=0.02))

    # Big round center glowing headlight + steel bezel
    hull_parts.append(add_cyl("HeadlightHousing", 1.35, 1.1, loc=(0, 7.5, 4.55), rot=(math.radians(90), 0, 0), verts=20, mat=mat_steel))
    hull_parts.append(add_cyl("HeadlightLens", 1.12, 0.45, loc=(0, 8.0, 4.55), rot=(math.radians(90), 0, 0), verts=20, mat=mat_light))

    # Side buoyancy pontoons + hazard plates (both left and right)
    for sx in (-4.7, 4.7):
        sign = 1 if sx > 0 else -1
        hull_parts.append(add_box(f"Fender_{sx}", (1.9, 15.2, 1.2), loc=(sx, -0.2, 3.6), mat=mat_olive, bevel=0.14))
        hull_parts.append(add_box(f"SponsonBox_{sx}", (1.3, 6.2, 2.0), loc=(sx + sign * 0.45, -1.0, 2.6), mat=mat_olive_dark, bevel=0.12))
        hull_parts.append(add_box(f"SideHazard_{sx}", (0.28, 5.2, 0.85), loc=(sx + sign * 0.98, 2.6, 4.1), mat=mat_yellow, bevel=0.03))
        for k in (-1.6, 0.0, 1.6):
            hull_parts.append(add_box(f"SideStripe_{sx}_{k}", (0.32, 0.65, 0.88), loc=(sx + sign * 1.0, 2.6 + k, 4.1), rot=(math.radians(22), 0, 0), mat=mat_black, bevel=0.01))

    # Twin rear exhaust mufflers + vertical curved tailpipes + amphibious water-jet pods
    for sx in (-2.2, 2.2):
        hull_parts.append(add_cyl(f"JetPod_{sx}", 0.95, 2.2, loc=(sx, -7.8, 2.0), rot=(math.radians(90), 0, 0), mat=mat_steel))
        hull_parts.append(add_cyl(f"Muffler_{sx}", 0.55, 2.2, loc=(sx, -6.9, 4.3), rot=(0, math.radians(90), 0), mat=mat_steel))
        hull_parts.append(add_cyl(f"ExhaustPipe_{sx}", 0.28, 2.4, loc=(sx, -7.3, 5.5), mat=mat_steel))
        hull_parts.append(add_box(f"EngineGrill_{sx}", (2.1, 2.6, 0.35), loc=(sx, -4.8, 5.2), mat=mat_olive_dark, bevel=0.05))

    hull = join_objects("Hull", hull_parts, origin=(0, 0, 2.5))

    # ------------------------------------------------------------------
    # 2. TREADS (Left & Right chunky belts + 5 geared road wheels each)
    # ------------------------------------------------------------------
    for side_name, sx in (("LeftTread", -4.6), ("RightTread", 4.6)):
        t_parts = []
        t_parts.append(add_box(f"{side_name}_Belt", (1.85, 14.4, 2.5), loc=(sx, -0.2, 1.45), mat=mat_tread, bevel=0.45))
        for wy in (-5.4, -2.7, 0.0, 2.7, 5.4):
            t_parts.append(add_cyl(f"{side_name}_Wheel_{wy}", 1.08, 2.05, loc=(sx, wy, 1.45), rot=(0, math.radians(90), 0), verts=14, mat=mat_olive_dark))
            t_parts.append(add_cyl(f"{side_name}_Hub_{wy}", 0.45, 2.22, loc=(sx, wy, 1.45), rot=(0, math.radians(90), 0), verts=10, mat=mat_steel))
        tread = join_objects(side_name, t_parts, origin=(sx, -0.2, 1.45))
        tread.parent = hull

    # ------------------------------------------------------------------
    # 3. TURRET (pivots around (0, 0.0, 5.3) + life-preserver ring + radar)
    # ------------------------------------------------------------------
    turret_parts = []
    turret_parts.append(add_box("TurretMain", (5.8, 6.8, 2.5), loc=(0, -0.2, 6.35), mat=mat_olive, bevel=0.35))
    turret_parts.append(add_box("TurretBustle", (4.6, 2.6, 1.9), loc=(0, -4.1, 6.45), mat=mat_olive_dark, bevel=0.18))
    turret_parts.append(add_box("Mantlet", (2.6, 1.6, 1.6), loc=(0, 3.4, 6.35), mat=mat_olive_dark, bevel=0.18))
    # Commander hatch
    turret_parts.append(add_cyl("CommanderHatch", 1.15, 0.55, loc=(0.8, -0.6, 7.75), verts=16, mat=mat_olive_dark))
    # Radar dish + stalk
    turret_parts.append(add_cyl("RadarStalk", 0.25, 1.4, loc=(-1.3, 1.2, 8.1), verts=10, mat=mat_steel))
    turret_parts.append(add_cyl("RadarDish", 0.95, 0.35, loc=(-1.3, 1.35, 8.95), rot=(math.radians(70), 0, 0), verts=16, mat=mat_steel))
    # Whip antenna
    turret_parts.append(add_cyl("Antenna", 0.10, 3.4, loc=(1.8, -2.5, 9.2), verts=8, mat=mat_black))
    # Signature orange & white life-preserver ring mounted on right side of turret
    turret_parts.append(add_torus("LifeRing", 1.05, 0.34, loc=(3.15, -0.8, 6.5), rot=(0, math.radians(90), 0), mat=mat_orange))
    for ang in (0, 90, 180, 270):
        rad = math.radians(ang)
        turret_parts.append(add_box(
            f"LifeStrap_{ang}",
            (0.75, 0.32, 0.72),
            loc=(3.15, -0.8 + math.cos(rad) * 1.05, 6.5 + math.sin(rad) * 1.05),
            rot=(rad, 0, 0),
            mat=mat_white,
            bevel=0.02,
        ))
    turret = join_objects("Turret", turret_parts, origin=(0, 0.0, 5.3))
    turret.parent = hull

    # ------------------------------------------------------------------
    # 4. CANNON BARREL (pivots around (0, 3.8, 6.35) for elevation)
    # ------------------------------------------------------------------
    barrel_parts = []
    barrel_parts.append(add_cyl("BarrelTube", 0.46, 7.8, loc=(0, 7.5, 6.35), rot=(math.radians(90), 0, 0), verts=16, mat=mat_olive))
    barrel_parts.append(add_cyl("BarrelCollar", 0.65, 1.5, loc=(0, 5.2, 6.35), rot=(math.radians(90), 0, 0), verts=16, mat=mat_olive_dark))
    barrel_parts.append(add_cyl("MuzzleBrake", 0.62, 1.3, loc=(0, 11.4, 6.35), rot=(math.radians(90), 0, 0), verts=16, mat=mat_steel))
    barrel = join_objects("Barrel", barrel_parts, origin=(0, 3.8, 6.35))
    barrel.parent = turret

def main():
    out_path = "military_tank.fbx"
    if "--" in sys.argv:
        args = sys.argv[sys.argv.index("--") + 1:]
        if "--out" in args:
            out_path = args[args.index("--out") + 1]

    build_tank()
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
    print(f"[military_tank.py] Exported {out_path}")

if __name__ == "__main__":
    main()