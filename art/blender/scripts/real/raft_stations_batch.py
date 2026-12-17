# raft_stations_batch.py: Build & bake 3D PBR assets for ScrapShredder, CraftingWorkbench, SunkenChest, SurvivalCampfire
# Directly modeled from NanoBanana 3 turnaround sheets in art/blender/refs/.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rlib
from rlib import *
import rdeep
from rdeep import *
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
REPO = argv[0]
EXPORTS = os.path.join(REPO, "art", "blender", "exports")
RENDERS = os.path.join(REPO, "art", "blender", "renders")
os.makedirs(EXPORTS, exist_ok=True)
os.makedirs(RENDERS, exist_ok=True)


def add_box(size, loc, rot=(0, 0, 0), bevel_w=0.04):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel_w > 0:
        b = obj.modifiers.new("Bevel", "BEVEL")
        b.width = bevel_w
        b.segments = 2
        bpy.ops.object.modifier_apply(modifier=b.name)
    return obj


def add_cyl(r, d, loc, rot=(0, 0, 0), verts=20):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d, location=loc, rotation=rot)
    return bpy.context.active_object


def add_cone(r1, r2, d, loc, rot=(0, 0, 0), verts=16):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=d, location=loc, rotation=rot)
    return bpy.context.active_object


def prep_and_bake(name, tagged_parts, target_tris=7500, cam_dist=10.0):
    out_dir = os.path.join(EXPORTS, name)
    os.makedirs(out_dir, exist_ok=True)
    base = os.path.join(out_dir, name)

    lo_parts = []
    his = []
    for kind, obj in tagged_parts:
        lo_parts.append(obj)
        hp = obj.copy()
        hp.data = obj.data.copy()
        bpy.context.collection.objects.link(hp)
        bpy.context.view_layer.objects.active = hp
        m = hp.modifiers.new("Sub", "SUBSURF")
        m.subdivision_type = "SIMPLE"
        m.levels = 1
        m.render_levels = 1
        bpy.ops.object.modifier_apply(modifier=m.name)
        PP = verts_np(hp)
        NN = normals_np(hp)
        n = len(PP)
        c = np.zeros((n, 3))
        rg = np.full(n, 0.5)
        mt = np.zeros(n)

        n_low = noise3(PP, 1.4)
        n_hi = noise3(PP, 7.5)
        rust = np.clip((noise3(PP + 4.1, 3.2) - 0.52) * 3.0, 0.0, 1.0)

        if kind == "YellowSteel":
            base_y = mix(srgb((204, 152, 34)), srgb((165, 114, 24)), n_low)
            c[:] = mix(base_y, srgb((98, 52, 28)), rust * 0.65)
            rg[:] = 0.44 + 0.36 * rust + 0.1 * n_hi
            mt[:] = 0.72 * (1.0 - rust * 0.55)
        elif kind == "Gunmetal":
            base_g = mix(srgb((72, 78, 86)), srgb((52, 56, 62)), n_low)
            c[:] = mix(base_g, srgb((105, 56, 30)), rust * 0.45)
            rg[:] = 0.38 + 0.4 * rust + 0.08 * n_hi
            mt[:] = 0.86 * (1.0 - rust * 0.5)
        elif kind == "Hazard":
            stripe = (np.sin((PP[:, 0] + PP[:, 2]) * 6.5) > 0).astype(float)
            c[:] = mix(srgb((32, 34, 38)), srgb((212, 162, 36)), stripe) * (0.85 + 0.2 * n_low)[:, None]
            rg[:] = 0.48 + 0.2 * rust
            mt[:] = 0.65
        elif kind == "OakWood":
            grain = noise3(PP * np.array([1.2, 6.0, 1.2]), 2.5)
            c[:] = mix(srgb((128, 92, 58)), srgb((86, 58, 34)), grain) * (0.88 + 0.18 * n_hi)[:, None]
            set_verts(hp, PP + NN * ((grain - 0.5) * 0.02)[:, None])
            rg[:] = 0.76 + 0.16 * n_hi
            mt[:] = 0.0
        elif kind == "DriftWood":
            grain = noise3(PP * np.array([6.0, 1.4, 1.4]), 2.8)
            moss = np.clip((noise3(PP + 2.0, 2.2) - 0.58) * 3.0, 0.0, 1.0)
            wood = mix(srgb((118, 108, 84)), srgb((78, 72, 54)), grain)
            c[:] = mix(wood, srgb((74, 96, 62)), moss * 0.55)
            set_verts(hp, PP + NN * ((grain - 0.5) * 0.025)[:, None])
            rg[:] = 0.82 + 0.12 * n_hi
            mt[:] = 0.0
        elif kind == "Brass":
            c[:] = mix(srgb((176, 138, 62)), srgb((112, 92, 48)), rust * 0.6)
            rg[:] = 0.34 + 0.32 * rust
            mt[:] = 0.88 * (1.0 - rust * 0.4)
        elif kind == "Stone":
            c[:] = mix(srgb((108, 102, 92)), srgb((72, 68, 62)), n_low) * (0.85 + 0.22 * n_hi)[:, None]
            set_verts(hp, PP + NN * ((n_hi - 0.5) * 0.06)[:, None])
            rg[:] = 0.88 + 0.1 * n_hi
            mt[:] = 0.0
        elif kind == "CharredLog":
            ember = np.clip(1.0 - PP[:, 2] * 1.4, 0.0, 1.0) * np.clip((n_hi - 0.55) * 3.0, 0.0, 1.0)
            c[:] = mix(srgb((38, 30, 26)), srgb((220, 74, 22)), ember * 0.7)
            rg[:] = 0.92
            mt[:] = 0.0
        elif kind == "Canvas":
            c[:] = srgb((176, 162, 132))[None, :] * (0.88 + 0.18 * n_hi)[:, None]
            rg[:] = 0.88
            mt[:] = 0.0

        paint(hp, "Col", c)
        paint(hp, "Rough", np.repeat(rg[:, None], 3, 1))
        paint(hp, "Metal", np.repeat(mt[:, None], 3, 1))
        his.append(hp)

    lo = join(lo_parts, name)
    co = verts_np(lo)
    min_z = co[:, 2].min()
    if abs(min_z) > 1e-4:
        co[:, 2] -= min_z
        set_verts(lo, co)
    decimate(lo, target_tris)
    smart_uv(lo, margin=0.004, angle=60)
    bake_deep(lo, his, base, tex=1024, size=1024, ext=0.12, ray=0.25, ao_samples=10, metal=True)

    for h in his:
        bpy.data.objects.remove(h, do_unlink=True)

    pbr_preview_material(lo, base)
    bb = [Vector(b) for b in lo.bound_box]
    center = sum(bb, Vector()) / 8.0
    preview(os.path.join(RENDERS, f"{name}_front.png"), center, cam_dist, direction=(0, -1, 0.15), size=640)
    preview(os.path.join(RENDERS, f"{name}_side.png"), center, cam_dist, direction=(1, 0, 0.15), size=640)
    preview(os.path.join(RENDERS, f"{name}_3quarter.png"), center, cam_dist * 1.08, direction=(-0.65, -0.75, 0.35), size=640)

    fbx_material(lo, base, name + "_Mat")
    fbx_path = os.path.join(out_dir, name + ".fbx")
    bpy.ops.object.select_all(action="DESELECT")
    lo.select_set(True)
    bpy.context.view_layer.objects.active = lo
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=True,
        apply_scale_options="FBX_SCALE_UNITS",
        object_types={"MESH"},
        use_mesh_modifiers=True,
        path_mode="COPY",
        embed_textures=True,
    )
    write_manifest(base + ".json", name, [lo], [], {"tris": tris_of(lo), "fbx": fbx_path})
    print(f"DONE {name}: tris={tris_of(lo)} fbx={fbx_path}", flush=True)


def build_shredder():
    reset()
    parts = []
    # Base steel frame legs + hazard rail
    for sx in (-1.35, 1.35):
        for sy in (-1.15, 1.15):
            parts.append(("Gunmetal", add_box((0.36, 0.36, 1.7), (sx, sy, 0.85), bevel_w=0.03)))
            parts.append(("Gunmetal", add_box((0.56, 0.56, 0.18), (sx, sy, 0.09), bevel_w=0.02)))
    for sy in (-1.15, 1.15):
        parts.append(("Gunmetal", add_box((3.0, 0.28, 0.24), (0, sy, 0.45), bevel_w=0.02)))
    for sx in (-1.35, 1.35):
        parts.append(("Gunmetal", add_box((0.28, 2.5, 0.24), (sx, 0, 0.45), bevel_w=0.02)))
    # Hazard-striped deck & output chute
    parts.append(("Hazard", add_box((3.2, 2.7, 0.38), (0, 0, 1.85), bevel_w=0.03)))
    parts.append(("Gunmetal", add_box((1.5, 1.8, 0.16), (0, -1.0, 1.05), rot=(math.radians(24), 0, 0), bevel_w=0.02)))
    for sx in (-0.72, 0.72):
        parts.append(("Gunmetal", add_box((0.14, 1.8, 0.52), (sx, -1.0, 1.25), rot=(math.radians(24), 0, 0), bevel_w=0.02)))
    # Yellow steel crusher housing + bolted patch plates
    parts.append(("YellowSteel", add_box((2.5, 2.2, 2.2), (0, 0, 3.1), bevel_w=0.08)))
    parts.append(("Gunmetal", add_box((1.1, 0.16, 1.0), (-0.35, -1.14, 3.0), bevel_w=0.02)))
    parts.append(("Gunmetal", add_box((0.8, 0.16, 0.8), (0.55, -1.14, 3.3), bevel_w=0.02)))
    # Side motor & drive gears + belt guard
    parts.append(("Gunmetal", add_cyl(0.62, 0.9, (-1.65, 0.2, 2.85), rot=(0, math.radians(90), 0), verts=18)))
    parts.append(("Gunmetal", add_cyl(0.75, 0.28, (1.42, 0.35, 3.4), rot=(0, math.radians(90), 0), verts=20)))
    parts.append(("Gunmetal", add_cyl(0.45, 0.28, (1.42, -0.45, 2.55), rot=(0, math.radians(90), 0), verts=16)))
    parts.append(("YellowSteel", add_box((0.26, 1.35, 0.55), (1.58, -0.05, 2.98), rot=(math.radians(42), 0, 0), bevel_w=0.04)))
    # Flared iron hopper chute + crusher teeth inside
    parts.append(("Gunmetal", add_cone(1.25, 2.25, 1.7, (0, 0, 5.05), rot=(0, 0, math.radians(45)), verts=4)))
    parts.append(("Gunmetal", add_box((3.3, 3.3, 0.24), (0, 0, 5.9), bevel_w=0.04)))
    for ix in (-0.75, -0.25, 0.25, 0.75):
        parts.append(("Gunmetal", add_cyl(0.32, 1.9, (ix, 0, 4.95), rot=(math.radians(90), 0, 0), verts=10)))
    prep_and_bake("ScrapShredder", parts, target_tris=7500, cam_dist=11.0)


def build_workbench():
    reset()
    parts = []
    # 4 heavy oak legs + lower shelf + diagonal brace
    for sx in (-1.85, 1.85):
        for sy in (-1.05, 1.05):
            parts.append(("OakWood", add_box((0.36, 0.36, 2.5), (sx, sy, 1.25), bevel_w=0.03)))
            parts.append(("Gunmetal", add_box((0.42, 0.42, 0.26), (sx, sy, 0.35), bevel_w=0.02)))
            parts.append(("Gunmetal", add_box((0.42, 0.42, 0.28), (sx, sy, 2.3), bevel_w=0.02)))
    # Tabletop planks
    for py in (-0.72, 0.0, 0.72):
        parts.append(("OakWood", add_box((4.4, 0.68, 0.28), (0, py, 2.62), bevel_w=0.03)))
    # Lower shelf
    for py in (-0.55, 0.0, 0.55):
        parts.append(("OakWood", add_box((3.8, 0.52, 0.16), (0, py, 0.72), bevel_w=0.02)))
    # Rear pegboard + posts
    for sx in (-1.85, 1.85):
        parts.append(("OakWood", add_box((0.32, 0.32, 3.0), (sx, 1.08, 4.1), bevel_w=0.03)))
    for pz in (3.3, 3.95, 4.6, 5.25):
        parts.append(("OakWood", add_box((4.2, 0.18, 0.58), (0, 0.92, pz), bevel_w=0.02)))
    # Tools on pegboard: hammer, wrench, gears
    parts.append(("OakWood", add_cyl(0.08, 1.2, (0.3, 0.78, 4.3), rot=(0, 0, 0), verts=10)))
    parts.append(("Gunmetal", add_box((0.55, 0.16, 0.22), (0.3, 0.78, 4.85), bevel_w=0.02)))
    parts.append(("Gunmetal", add_box((0.16, 0.12, 1.15), (-1.2, 0.78, 4.4), bevel_w=0.02)))
    parts.append(("Brass", add_cyl(0.32, 0.12, (-0.5, 0.78, 4.55), rot=(math.radians(90), 0, 0), verts=16)))
    # Cast-iron bench vise + rolled blueprint + hanging lantern
    parts.append(("Gunmetal", add_box((0.75, 0.95, 0.65), (-1.55, -0.75, 3.05), bevel_w=0.04)))
    parts.append(("Gunmetal", add_cyl(0.06, 0.8, (-1.55, -1.25, 3.0), rot=(0, math.radians(90), 0), verts=10)))
    parts.append(("Canvas", add_cyl(0.18, 1.35, (-2.35, -0.35, 2.2), rot=(math.radians(15), 0, 0), verts=12)))
    parts.append(("Brass", add_cyl(0.28, 0.65, (-2.35, 0.85, 4.35), rot=(0, 0, 0), verts=12)))
    parts.append(("Gunmetal", add_box((0.6, 0.12, 0.12), (-2.1, 0.85, 4.95), bevel_w=0.02)))
    prep_and_bake("CraftingWorkbench", parts, target_tris=7500, cam_dist=10.5)


def build_chest():
    reset()
    parts = []
    # Lower wooden chest box
    parts.append(("DriftWood", add_box((3.2, 2.1, 1.4), (0, 0, 0.75), bevel_w=0.04)))
    # Curved barrel lid
    parts.append(("DriftWood", add_cyl(1.05, 3.2, (0, 0, 1.45), rot=(0, math.radians(90), 0), verts=18)))
    # Rusted iron bands
    for bx in (-1.35, -0.45, 0.45, 1.35):
        parts.append(("Gunmetal", add_box((0.24, 2.22, 1.48), (bx, 0, 0.76), bevel_w=0.02)))
        parts.append(("Gunmetal", add_cyl(1.11, 0.24, (bx, 0, 1.45), rot=(0, math.radians(90), 0), verts=18)))
    # Brass lockplate & padlock + side handles
    parts.append(("Brass", add_box((0.55, 0.18, 0.72), (0, -1.12, 1.25), bevel_w=0.03)))
    parts.append(("Brass", add_box((0.36, 0.16, 0.42), (0, -1.2, 0.85), bevel_w=0.03)))
    for sx in (-1.66, 1.66):
        parts.append(("Gunmetal", add_box((0.14, 0.65, 0.35), (sx, 0, 0.8), bevel_w=0.02)))
    prep_and_bake("SunkenChest", parts, target_tris=5500, cam_dist=7.5)


def build_campfire():
    reset()
    parts = []
    # Stone ring (12 organic river stones)
    for i in range(12):
        ang = i * (2 * math.pi / 12)
        rx, ry = math.cos(ang) * 1.9, math.sin(ang) * 1.9
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.42, location=(rx, ry, 0.22))
        st = bpy.context.active_object
        st.scale = (1.15, 0.92, 0.62)
        st.rotation_euler = (0.08 * math.sin(i * 2.1), 0.08 * math.cos(i * 1.7), ang)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        parts.append(("Stone", st))
    # Charred driftwood logs
    for i in range(5):
        ang = i * (2 * math.pi / 5) + 0.3
        parts.append(("CharredLog", add_cyl(0.18, 2.2, (math.cos(ang) * 0.45, math.sin(ang) * 0.45, 0.42),
                                            rot=(math.radians(68), 0, ang), verts=10)))
    # Wrought-iron tripod + hanging stew pot
    for i in range(3):
        ang = i * (2 * math.pi / 3)
        parts.append(("Gunmetal", add_cyl(0.08, 4.8, (math.cos(ang) * 1.05, math.sin(ang) * 1.05, 2.2),
                                          rot=(math.sin(ang) * 0.42, -math.cos(ang) * 0.42, 0), verts=10)))
    parts.append(("Gunmetal", add_cyl(0.04, 1.3, (0, 0, 3.4), rot=(0, 0, 0), verts=8)))
    parts.append(("Gunmetal", add_cyl(0.75, 0.95, (0, 0, 2.15), rot=(0, 0, 0), verts=18)))
    parts.append(("Gunmetal", add_box((1.7, 0.14, 0.14), (0, 0, 2.5), bevel_w=0.02)))
    prep_and_bake("SurvivalCampfire", parts, target_tris=6500, cam_dist=9.5)


build_shredder()
build_workbench()
build_chest()
build_campfire()
print("ALL_4_STATIONS_BUILT", flush=True)
