# Cartzilla — Complete Remake from Nano Banana 3 turnaround `cartzilla_remade_turnaround_v2_1797564434452.jpg`.
# Hunched Shopping-Cart Crustacean Colossus:
# - Bent tubular stainless-steel & salt-weathered shopping-cart ribcage carapace wrapping an open chest cavity
# - Glowing bioluminescent ocean-teal & amber monster core suspended inside the cage (NO purple/green blobs)
# - Arched red/brushed-steel `CART RETURN` marquee visor brow over glowing teal eyes & jagged iron fangs
# - Dual heavy articulated cart-handle pincer forelimbs with red molded grips, wheel-hub shoulder joints & giant claws
# - Four heavy-tread caster-wheel strut legs grounded cleanly at minZ == 0.0 + natural draped coastal kelp ribbons
# Units: Blender units = studs, Z up, faces -Y, grounded at Z = 0.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rlib
from rlib import *
import rdeep
from rdeep import *
import numpy as np
from mathutils import Vector, Euler

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = os.path.abspath(argv[0]), os.path.abspath(argv[1])
NAME = "Cartzilla"
os.makedirs(OUT, exist_ok=True)
RENDERS = os.path.join(REPO, "art", "blender", "renders")
os.makedirs(RENDERS, exist_ok=True)
reset()

BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 1)),
    ("Body", "Root", (0, 0.2, 6.2), (0, 0.2, 13.8)),
    ("Mouth", "Body", (0, -3.5, 11.4), (0, -5.2, 11.4)),
    ("ArmR", "Body", (-4.8, -0.4, 10.8), (-6.8, -2.5, 4.5)),
    ("ArmL", "Body", (4.8, -0.4, 10.8), (6.8, -2.5, 4.5)),
    ("LegR", "Body", (-2.6, 0.3, 5.4), (-3.8, -0.2, 0.4)),
    ("LegL", "Body", (2.6, 0.3, 5.4), (3.8, -0.2, 0.4)),
]

tagged = []  # (kind, obj, bone_or_None)

def add_cyl(kind, loc, r, h, rot=(0, 0, 0), verts=14, bone=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    tagged.append((kind, o, bone))
    return o

def add_box(kind, loc, scale, rot=(0, 0, 0), bone=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    tagged.append((kind, o, bone))
    return o

def add_tube_pts(kind, pts, rad, segs=10, bone=None):
    curve = bpy.data.curves.new("Tube", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = rad
    curve.bevel_resolution = 2
    spl = curve.splines.new("POLY")
    spl.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        spl.points[i].co = (p[0], p[1], p[2], 1.0)
    co = bpy.data.objects.new("TubeObj", curve)
    bpy.context.scene.collection.objects.link(co)
    select_only(co)
    bpy.ops.object.convert(target="MESH")
    tagged.append((kind, co, bone))
    return co

# 1. Central Pelvis & Glowing Bioluminescent Monster Core inside Open Cage
mb_pelvis = Meta("CartPelvis", res=0.14)
mb_pelvis.ell((0, 0.2, 5.6), (2.4, 2.0, 1.35))
pelvis_obj = mb_pelvis.to_mesh("CartPelvis")
tagged.append(("Steel", pelvis_obj, "Body"))

mb_core = Meta("CartCore", res=0.11)
mb_core.ell((0, -0.35, 8.85), (2.15, 1.85, 2.55))
mb_core.ell((0, -1.65, 8.4), (1.35, 1.15, 1.65))
core_obj = mb_core.to_mesh("CartCore")
tagged.append(("TealCore", core_obj, "Body"))

# 2. Hunched Tubular Steel Shopping-Cart Ribcage & Back Basket Carapace
# Outer arched side chassis & shoulder hoops
for sx in (-1, 1):
    pts = [
        (sx * 2.1, -0.5, 5.4),
        (sx * 3.85, -1.2, 8.2),
        (sx * 4.15, 0.2, 12.6),
        (sx * 3.25, 2.8, 14.8),
        (sx * 1.9, 3.6, 11.4),
        (sx * 1.6, 2.4, 6.2),
    ]
    add_tube_pts("Steel", pts, 0.24, bone="Body")

# Interlocking curved front chest ribs exposing glowing TealCore inside
for rz in (6.8, 8.1, 9.4, 10.6):
    r_x = 3.6 - abs(rz - 8.7) * 0.28
    for sx in (-1, 1):
        rib = [
            (sx * 1.1, 2.7, rz + 0.5),
            (sx * r_x, 0.2, rz + 0.25),
            (sx * (r_x * 0.92), -2.4, rz - 0.15),
            (sx * 0.72, -2.95, rz - 0.35),
        ]
        add_tube_pts("Steel", rib, 0.15, bone="Body")

# Arched top carapace wire-mesh dome over back + vertical spine ribs + classic red cart pushbar on top ridge!
for i in range(-3, 4):
    x0 = i * 0.95
    arch = [
        (x0 * 0.9, -2.9, 13.6),
        (x0 * 1.08, -0.6, 15.1 - abs(x0) * 0.18),
        (x0 * 1.02, 2.3, 14.5 - abs(x0) * 0.18),
        (x0 * 0.75, 3.7, 9.2),
        (x0 * 0.6, 2.6, 6.0),
    ]
    add_tube_pts("WireMesh", arch, 0.12, bone="Body")
for bz in (7.4, 9.2, 11.0, 12.6, 14.0):
    bar = [(-3.3, 3.2 - (14.0 - bz) * 0.1, bz), (0, 3.9 - (14.0 - bz) * 0.08, bz + 0.3), (3.3, 3.2 - (14.0 - bz) * 0.1, bz)]
    add_tube_pts("WireMesh", bar, 0.11, bone="Body")

# Iconic Red Plastic Cart Pushbar Handle arching cleanly above dorsal carapace
add_cyl("RedPlastic", (0, 1.85, 15.55), 0.26, 6.2, rot=(0, math.pi / 2, 0), bone="Body")
for sx in (-2.95, 2.95):
    add_cyl("Steel", (sx, 2.05, 14.85), 0.16, 1.75, rot=(-0.25, 0, 0), bone="Body")

# 3. Integrated Arched `CART RETURN` Visor Brow + Glowing Teal Eyes + Jagged Fangs (`Mouth`)
visor_pts = [(-3.4, -2.6, 12.8), (-1.9, -4.15, 13.45), (0, -4.55, 13.65), (1.9, -4.15, 13.45), (3.4, -2.6, 12.8)]
add_tube_pts("CartVisor", visor_pts, 0.56, bone="Mouth")
# Dark recessed skull cavity + glowing teal eyes + upper/lower jagged metal teeth
add_box("Steel", (0, -3.35, 11.75), (4.6, 2.2, 2.4), bone="Mouth")
for sx in (-1.28, 1.28):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.52, location=(sx, -4.35, 12.05))
    tagged.append(("TealCore", bpy.context.active_object, "Mouth"))
for ti in range(-3, 4):
    tx = ti * 0.58
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.30, radius2=0.04, depth=0.95, location=(tx, -4.45, 11.18), rotation=(math.pi, 0, 0))
    tagged.append(("Steel", bpy.context.active_object, "Mouth"))
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.26, radius2=0.04, depth=0.82, location=(tx + 0.25 if ti < 3 else tx - 0.25, -4.35, 10.18))
    tagged.append(("Steel", bpy.context.active_object, "Mouth"))

# 4. Massive Articulated Shopping-Cart Pincer Arms (`ArmR` = -X, `ArmL` = +X)
for sx, bone in ((-1, "ArmR"), (1, "ArmL")):
    # Cylindrical bolted wheel-hub shoulder
    add_cyl("Steel", (sx * 4.55, -0.35, 11.15), 1.38, 1.65, rot=(0, math.pi / 2, 0), bone=bone)
    # Upper piston arm segment
    add_tube_pts("Steel", [(sx * 4.85, -0.35, 10.95), (sx * 5.85, -1.05, 8.2)], 0.72, bone=bone)
    # Forearm wire-basket armor cuff + red plastic handle rail
    add_tube_pts("WireMesh", [(sx * 5.85, -1.05, 8.2), (sx * 6.35, -2.05, 5.4)], 0.92, bone=bone)
    add_cyl("RedPlastic", (sx * 7.25, -1.65, 6.95), 0.20, 3.1, rot=(0.45, 0, sx * 0.25), bone=bone)
    # Massive snapping rusted-steel crusher claw jaws
    mb_claw = Meta(f"Claw_{bone}", res=0.11)
    mb_claw.limb([(sx * 6.45, -2.25, 5.15), (sx * 6.85, -3.55, 3.65), (sx * 5.85, -3.95, 2.55)], [0.85, 0.65, 0.26], step=0.18)
    mb_claw.limb([(sx * 5.55, -2.35, 4.95), (sx * 5.15, -3.45, 3.75), (sx * 5.55, -3.85, 2.85)], [0.68, 0.50, 0.22], step=0.18)
    tagged.append(("ClawMetal", mb_claw.to_mesh(f"ClawMesh_{bone}"), bone))

# 5. Four Heavy-Tread Industrial Caster-Wheel Legs Grounded Cleanly at Z = 0 (`LegR` = -X, `LegL` = +X)
for sx, bone in ((-1, "LegR"), (1, "LegL")):
    # Hip wheel-hub
    add_cyl("Steel", (sx * 2.55, 0.25, 5.35), 1.02, 1.35, rot=(0, math.pi / 2, 0), bone=bone)
    # Twin articulated strut leg bones down to front & rear heavy caster wheels
    for wy in (-2.05, 1.85):
        lx = sx * (3.65 if wy < 0 else 3.25)
        knee = (sx * 3.45, wy * 0.35 + 0.5, 3.45)
        add_tube_pts("Steel", [(sx * 2.65, 0.25, 5.25), knee, (lx, wy, 1.45)], 0.44, bone=bone)
        # Caster fork collar & heavy tread wheel (wheel radius 1.15 seated at Z = 1.15 -> bottom tangent Z = 0.0!)
        add_box("Steel", (lx, wy, 1.55), (0.95, 1.15, 0.65), bone=bone)
        add_cyl("RubberWheel", (lx, wy, 1.15), 1.15, 0.78, rot=(0, math.pi / 2, 0), verts=18, bone=bone)
        add_cyl("Steel", (lx, wy, 1.15), 0.52, 0.84, rot=(0, math.pi / 2, 0), verts=12, bone=bone)
    # Trailing coastal kelp ribbons wrapped around lower caster frame
    for ky in (-1.35, 0.45):
        kelp_pts = [(sx * 3.55, ky, 3.2), (sx * 3.95, ky - 0.35, 2.0), (sx * 4.15, ky + 0.25, 0.95)]
        add_tube_pts("Kelp", kelp_pts, 0.20, bone=bone)

# High-poly vertex painting & rust/metal/wire detail baking
los_info = []
his = []

for idx, (kind, o, bone) in enumerate(tagged):
    is_hi_small = min(o.dimensions) < 0.45
    lo = duplicate(o, f"{o.name}_Lo_{idx}")
    decimate(lo, 420 if kind in ("TealCore", "ClawMetal", "Steel") else 180)
    hi = deep_copy(o, 0.045 if is_hi_small else 0.065, f"{o.name}_Hi_{idx}")
    o.hide_render = True
    bpy.data.objects.remove(o, do_unlink=True)

    PP = verts_np(hi)
    NN = normals_np(hi)
    r_patch, r_pit = rust(PP, scale=1.35)
    c = np.zeros((len(PP), 3))
    rg = np.full(len(PP), 0.35)
    mt = np.zeros(len(PP))

    if kind == "Steel":
        c[:] = mix(srgb((176, 184, 194)), srgb((108, 62, 34)), r_patch * 0.72)
        set_verts(hi, PP - NN * (r_pit * 0.035)[:, None])
        rg[:] = 0.24 + 0.48 * r_patch
        mt[:] = 0.88 * (1.0 - r_patch * 0.65)
    elif kind == "WireMesh":
        u = (PP[:, 0] * 3.2 + PP[:, 1] * 3.2) % 1.0
        v = (PP[:, 2] * 3.2) % 1.0
        wire = np.maximum(smooth(0.22, 0.0, np.abs(u - 0.5)), smooth(0.22, 0.0, np.abs(v - 0.5)))
        c[:] = mix(srgb((196, 202, 210)), srgb((106, 62, 36)), r_patch * 0.55)
        c[:] *= (0.72 + 0.28 * wire)[:, None]
        rg[:] = 0.22 + 0.42 * r_patch
        mt[:] = 0.90 * (1.0 - r_patch * 0.55)
    elif kind == "CartVisor":
        band = smooth(0.2, 0.0, np.abs(PP[:, 2] - 13.45))
        c[:] = mix(srgb((185, 36, 36)), srgb((238, 240, 244)), band * 0.55)
        c[:] = mix(c, srgb((102, 58, 34)), r_patch * 0.35)
        rg[:] = 0.34 + 0.25 * r_patch
        mt[:] = 0.25
    elif kind == "RedPlastic":
        c[:] = srgb((206, 38, 38))[None, :] * (0.90 + 0.14 * noise3(PP, 3.0))[:, None]
        rg[:] = 0.32
    elif kind == "TealCore":
        n_core = 0.5 + 0.5 * noise3(PP, 1.9, octaves=2)
        c[:] = mix(srgb((42, 224, 218)), srgb((255, 168, 86)), smooth(0.58, 0.88, n_core) * 0.55)
        set_verts(hi, PP + NN * (0.06 * noise3(PP, 2.5))[:, None])
        rg[:] = 0.12
    elif kind == "ClawMetal":
        c[:] = mix(srgb((148, 154, 164)), srgb((118, 60, 32)), r_patch * 0.8)
        set_verts(hi, PP - NN * (r_pit * 0.045)[:, None])
        rg[:] = 0.28 + 0.45 * r_patch
        mt[:] = 0.86 * (1.0 - r_patch * 0.55)
    elif kind == "RubberWheel":
        tread = np.sin(PP[:, 1] * 18 + PP[:, 2] * 18) > 0.25
        c[:] = np.where(tread[:, None], srgb((32, 34, 38)), srgb((46, 48, 54)))
        rg[:] = 0.78
    elif kind == "Kelp":
        c[:] = mix(srgb((58, 92, 42)), srgb((88, 124, 52)), 0.5 + 0.5 * noise3(PP, 2.5))
        rg[:] = 0.38

    paint(hi, "Col", np.clip(c, 0, 1))
    paint(hi, "Rough", np.repeat(rg[:, None], 3, 1))
    paint(hi, "Metal", np.repeat(mt[:, None], 3, 1))
    his.append(hi)
    los_info.append((lo, bone))

arm = armature(NAME + "_Arm", BONES)
for lo, b in los_info:
    skin_rigid(lo, arm, b or "Body")
lo = join([x[0] for x in los_info], NAME)
select_only(lo)
bpy.ops.object.shade_smooth()
decimate(lo, 9800)
bad = limit_weights(lo, maxn=4, root="Root")
smart_uv(lo, margin=0.004, angle=60)
tick("mesh+rig+uv")

# Ground check so minZ == 0.0
co_final = verts_np(lo)
if abs(co_final[:, 2].min()) > 1e-4:
    shift_z = -co_final[:, 2].min()
    co_final[:, 2] += shift_z
    set_verts(lo, co_final)
    for h in his:
        ch = verts_np(h)
        ch[:, 2] += shift_z
        set_verts(h, ch)

base = os.path.join(OUT, NAME)
bake_deep(lo, his, base, tex=1024, size=1024, ext=0.14, ray=0.30, ao_samples=12, metal=True)
tick("bake")

for h in his:
    bpy.data.objects.remove(h, do_unlink=True)

# Render 3 QA views with strong directional shadows & specular depth (true 3D readability)
pbr_preview_material(lo, base)
bb = [Vector(b) for b in lo.bound_box]
center = sum(bb, Vector()) / 8.0
preview(os.path.join(RENDERS, f"{NAME}_front.png"), center, 34, direction=(0, -1, 0.14), size=640, lens=42, sun=(35, 18, -42))
preview(os.path.join(RENDERS, f"{NAME}_side.png"), center, 34, direction=(1, 0, 0.14), size=640, lens=42, sun=(35, 18, -42))
preview(os.path.join(RENDERS, f"{NAME}_3quarter.png"), center, 35, direction=(-0.58, -0.82, 0.28), size=640, lens=42, sun=(35, 18, -42))

fbx_material(lo, base, NAME + "_Mat")
fbx_path = os.path.join(OUT, NAME + ".fbx")
export_fbx([lo], arm, fbx_path)
tick("export")
write_manifest(base + ".json", NAME, [lo], BONES, {"tris": tris_of(lo), "unweighted": bad, "fbx": fbx_path})
print(f"DONE {NAME}: tris={tris_of(lo)} unweighted={bad} fbx={fbx_path}", flush=True)
