# RadiationSanta: Mutated Frostbite Cove Santa Boss (blender-3d-asset.md, rlib + rdeep).
# Built directly from NanoBanana turnaround reference `ref_mutated_santa_boss_1797540277888.jpg`:
# - Hulking crimson storm-soaked Santa coat with crisp white fur trim, leather belt & brass buckle,
#   weathered trousers & heavy dark boots grounded at Z = 0
# - Fierce mutated Santa face with jagged frosted-white beard, icy-blue glowing goggles, slouched Santa hat
# - Oversized mutated crab-shell left claw arm encrusted with barnacles and frost/ice crystals
# - Right hand wielding an industrial rusted-iron & candy-cane-striped warhammer
# - Rusted-steel barnacle-crusted salvage tank & weathered canvas gift sack strapped to his back
# - Crisp, sharp PBR textures (ZERO blurry radiation splatters).
# Units: 1 Blender unit = 1 stud, Z up, faces -Y, grounded at minZ == 0.0.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rlib
from rlib import *
import rdeep
from rdeep import *
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
NAME = "RadiationSanta"
os.makedirs(OUT, exist_ok=True)
RENDERS = os.path.join(REPO, "art", "blender", "renders")
os.makedirs(RENDERS, exist_ok=True)
reset()

BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 1)),
    ("Body", "Root", (0, 0, 4.8), (0, 0, 10.5)),
    ("Head", "Body", (0, -0.2, 10.8), (0, -0.2, 13.8)),
    ("ArmR", "Body", (3.6, 0, 9.6), (5.0, -1.0, 5.4)),
    ("ArmL", "Body", (-3.8, 0, 9.6), (-5.2, -0.8, 4.6)),
    ("Reactor", "Body", (0, 2.5, 7.6), (0, 3.2, 10.6)),
]

# 1. Organic body + coat + trousers + boots + right arm + mutated left crab-claw arm + hat
m = Meta("SantaBody", res=0.13)
# Heavy distinct boots & trouser legs (grounded cleanly at Z = 0)
for sx in (-1.75, 1.75):
    m.ell((sx, -0.3, 0.85), (1.25, 1.75, 0.88))
    m.limb([(sx, 0.0, 1.1), (sx * 1.02, 0.0, 4.5)], [1.12, 1.28], step=0.25)
# Barrel torso & Santa coat
m.ell((0, 0.1, 6.7), (3.4, 2.7, 3.4))
m.ell((0, -0.2, 9.4), (3.7, 2.5, 2.1))
# Right arm (normal heavy arm holding warhammer)
m.limb([(3.4, 0.0, 9.6), (4.5, -0.4, 7.6), (4.9, -1.2, 5.5)], [1.3, 1.05, 1.0], step=0.22)
m.ball((5.0, -1.4, 5.2), 1.0)
# Left arm (oversized mutated crab-claw arm)
m.ell((-4.0, 0.0, 9.6), (1.75, 1.55, 1.55))  # armored crab shoulder pad
m.limb([(-4.2, -0.1, 8.6), (-4.9, -0.4, 6.8)], [1.2, 1.35], step=0.22)
m.ell((-5.2, -0.8, 5.2), (1.65, 2.1, 1.65))  # massive crab forearm/claw palm
m.limb([(-5.6, -1.8, 4.5), (-5.8, -2.5, 3.1), (-5.2, -2.2, 2.3)], [0.9, 0.65, 0.3], step=0.18)  # outer pincer
m.limb([(-4.4, -1.7, 4.4), (-4.3, -2.3, 3.2), (-4.8, -2.1, 2.5)], [0.75, 0.55, 0.28], step=0.18)  # inner pincer
# Head & thick neck
m.ell((0, -0.2, 12.2), (1.8, 1.8, 1.9))
# Slouched Santa hat + pom-pom
m.limb([(0, 0.0, 13.6), (0.4, 0.6, 15.2), (1.3, 1.5, 15.9), (2.1, 1.9, 15.0)], [1.95, 1.35, 0.85, 0.45], step=0.22)
m.ball((2.2, 2.0, 14.7), 0.72)

body_lo = m.to_mesh("SantaBody")
co0 = verts_np(body_lo)
min_z = co0[:, 2].min()
if abs(min_z) > 1e-4:
    co0[:, 2] -= min_z
    set_verts(body_lo, co0)
    co0 = verts_np(body_lo)

# Separate sculpted jagged frosted-white beard + mustache
bm_beard = Meta("SantaBeard", res=0.11)
bm_beard.ell((0, -2.05, 10.8), (1.55, 0.75, 1.45))
bm_beard.ell((0, -2.2, 9.5), (1.05, 0.6, 1.15))
bm_beard.ell((-0.75, -2.25, 11.45), (0.8, 0.5, 0.45))
bm_beard.ell((0.75, -2.25, 11.45), (0.8, 0.5, 0.45))
beard_lo = bm_beard.to_mesh("SantaBeard")

# 2. Hard-surface gear: Belt + Brass Buckle, Icy-Blue Goggles, Rusted Salvage Tank + Canvas Sack, Candy-Cane Warhammer, Ice Crystals on Claw
parts = []

bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=3.55, depth=1.05, location=(0, 0.05, 6.2))
belt = bpy.context.active_object
belt.scale = (1.0, 0.82, 1.0)
bpy.ops.object.transform_apply(scale=True)
parts.append(("Belt", belt))

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -2.92, 6.2))
buckle = bpy.context.active_object
buckle.scale = (1.8, 0.45, 1.35)
bpy.ops.object.transform_apply(scale=True)
parts.append(("Buckle", buckle))

# Icy-blue glowing goggles + dark frame & strap
bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=1.92, depth=0.45, location=(0, -0.2, 12.55))
parts.append(("Belt", bpy.context.active_object))
for sx in (-0.74, 0.74):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.58, depth=0.65, location=(sx, -2.08, 12.55), rotation=(math.pi / 2, 0, 0))
    parts.append(("Goggle", bpy.context.active_object))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.58, minor_radius=0.14, location=(sx, -2.35, 12.55), rotation=(math.pi / 2, 0, 0))
    parts.append(("Belt", bpy.context.active_object))

# Rusted-steel Deepwell salvage tank + valve on left-back & weathered canvas gift sack on right-back
bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=1.45, depth=4.6, location=(-1.3, 3.25, 8.6), rotation=(0.12, 0, 0))
parts.append(("Tank", bpy.context.active_object))
bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=1.45, location=(-1.3, 3.0, 10.85))
parts.append(("Tank", bpy.context.active_object))
bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.55, depth=0.3, location=(-1.3, 2.85, 12.5))
parts.append(("TankBand", bpy.context.active_object))

# Weathered canvas gift sack
bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=1.75, location=(1.35, 3.3, 8.2))
sack = bpy.context.active_object
sack.scale = (0.95, 0.9, 1.35)
bpy.ops.object.transform_apply(scale=True)
parts.append(("Sack", sack))

# Ice crystals growing out of the mutated crab claw shoulder/forearm
for (ix, iy, iz, rx, rz, r) in [(-4.8, -0.3, 6.9, 0.3, 0.5, 0.55), (-5.4, -0.8, 6.2, 0.4, 0.7, 0.45), (-4.4, 0.2, 10.8, -0.2, 0.4, 0.5)]:
    bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=r, radius2=0.05, depth=r * 3.2, location=(ix, iy, iz), rotation=(rx, 0, rz))
    parts.append(("IceCrystal", bpy.context.active_object))

# Industrial Candy-Cane Warhammer in Right Hand (5.0, -1.4, 5.2)
from mathutils import Euler
shaft_rot = (0.45, 0.1, 0.0)
shaft_loc = Vector((5.1, -2.1, 4.8))
bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.36, depth=8.8, location=shaft_loc, rotation=shaft_rot)
parts.append(("HammerShaft", bpy.context.active_object))

head_loc = shaft_loc + (Euler(shaft_rot).to_matrix() @ Vector((0, 0, -4.4)))
bpy.ops.mesh.primitive_cube_add(size=1, location=head_loc, rotation=shaft_rot)
hhead = bpy.context.active_object
hhead.scale = (2.2, 3.3, 2.1)
bpy.ops.object.transform_apply(scale=True)
parts.append(("HammerHead", hhead))

# High-poly copies for Cycles attribute baking
his = []
body_hi = deep_copy(body_lo, 0.075, "SantaBody_Hi")
P = verts_np(body_hi)
N = normals_np(body_hi)
x, y, z = P[:, 0], P[:, 1], P[:, 2]

is_boot = z < 2.4
is_trouser = (z >= 2.4) & (z < 3.6) & (np.abs(x) < 3.5)
is_coat = (z >= 3.6) & (z < 10.6) & (x > -3.4)
is_fur_hem = (z >= 3.4) & (z < 4.2) & (x > -3.4)
is_fur_hat = (z >= 13.0) & (z < 14.0)
is_hat = z >= 13.8
is_skin = (z >= 11.4) & (z < 13.2)
is_glove = (np.sqrt((x - 5.0) ** 2 + (z - 5.2) ** 2) < 1.35)
is_crab_arm = (x <= -3.4) & (z < 10.9)

# 3D displacement: barnacles on boots AND on mutated crab claw arm; cloth folds on coat; fur on trim
barn_mask = ((z < 2.8) | is_crab_arm).astype(float)
barn_h, barn_m = barnacles(P, N, barn_mask, scale=1.5, h=0.15, seed=9.0)
folds = 0.07 * noise3(P, 0.7, octaves=3) * is_coat.astype(float)
fur_d = 0.09 * noise3(P, 2.2, octaves=2) * (is_fur_hem | is_fur_hat).astype(float)
set_verts(body_hi, P + N * (barn_h + folds + fur_d)[:, None])

col = np.zeros((len(P), 3))
rough = np.full(len(P), 0.76)
metal = np.zeros(len(P))

coat_col = srgb((156, 26, 30))[None, :] * (0.82 + 0.22 * noise3(P, 0.9))[:, None]
trouser_col = srgb((74, 64, 48))
boot_col = srgb((36, 34, 32))
skin_col = srgb((198, 158, 140))
fur_col = srgb((232, 236, 240))
glove_col = srgb((68, 50, 38))
crab_col = mix(srgb((196, 78, 42)), srgb((142, 38, 28)), smooth(4.5, 9.5, z))

col[:] = coat_col
col[is_trouser] = trouser_col
col[is_boot] = boot_col
col[is_skin] = skin_col
col[is_fur_hem | is_fur_hat] = fur_col
col[is_glove] = glove_col
col[is_hat] = coat_col[is_hat]
col[is_crab_arm] = crab_col[is_crab_arm]
# Crisp barnacle shells on boots & mutated crab arm (NO green radiation splatters!)
col = mix(col, srgb((204, 196, 178)), np.clip(barn_m, 0, 1))

rough[is_boot | is_glove] = 0.55
rough[is_crab_arm] = 0.44

paint(body_hi, "Col", col)
paint(body_hi, "Rough", np.repeat(rough[:, None], 3, 1))
paint(body_hi, "Metal", np.repeat(metal[:, None], 3, 1))
his.append(body_hi)

# Beard high-poly (crisp frosted white/icy-blue)
beard_hi = deep_copy(beard_lo, 0.065, "SantaBeard_Hi")
PB = verts_np(beard_hi)
NB = normals_np(beard_hi)
set_verts(beard_hi, PB + NB * (0.11 * noise3(PB, 2.4, octaves=2))[:, None])
b_col = mix(srgb((235, 246, 255)), srgb((165, 215, 245)), smooth(9.0, 11.4, PB[:, 2]))
paint(beard_hi, "Col", b_col)
paint(beard_hi, "Rough", np.full((len(PB), 3), 0.45))
paint(beard_hi, "Metal", np.zeros((len(PB), 3)))
his.append(beard_hi)

# Hard-surface parts high-poly
part_objs = []
for kind, obj in parts:
    part_objs.append(obj)
    hp = deep_copy(obj, 0.08, obj.name + "_Hi")
    PP = verts_np(hp)
    NN = normals_np(hp)
    r_patch, r_pit = rust(PP, scale=1.2)
    c = np.zeros((len(PP), 3))
    rg = np.full(len(PP), 0.5)
    mt = np.zeros(len(PP))
    if kind == "Belt":
        c[:] = srgb((48, 34, 24))
        rg[:] = 0.65
    elif kind in ("Buckle", "TankBand"):
        c[:] = mix(srgb((176, 138, 52)), srgb((92, 54, 28)), r_patch)
        rg[:] = 0.35 + 0.45 * r_patch
        mt[:] = 0.85 * (1.0 - r_patch * 0.7)
    elif kind == "Goggle":
        c[:] = srgb((90, 225, 255))
        rg[:] = 0.15
    elif kind == "IceCrystal":
        c[:] = srgb((145, 225, 255))
        rg[:] = 0.18
    elif kind == "Sack":
        c[:] = srgb((168, 152, 122))[None, :] * (0.85 + 0.2 * noise3(PP, 1.5))[:, None]
        rg[:] = 0.88
    elif kind == "Tank":
        c[:] = mix(srgb((92, 102, 110)), srgb((112, 62, 34)), r_patch)
        set_verts(hp, PP - NN * (r_pit * 0.05)[:, None])
        rg[:] = 0.42 + 0.4 * r_patch
        mt[:] = 0.8 * (1.0 - r_patch * 0.6)
    elif kind == "HammerShaft":
        stripes = (np.sin((PP[:, 2] + PP[:, 1]) * 3.2) > 0).astype(float)
        c[:] = mix(srgb((222, 226, 232)), srgb((195, 34, 34)), stripes)
        rg[:] = 0.42
    elif kind == "HammerHead":
        c[:] = mix(srgb((118, 126, 136)), srgb((108, 58, 32)), r_patch)
        set_verts(hp, PP - NN * (r_pit * 0.06)[:, None])
        rg[:] = 0.38 + 0.45 * r_patch
        mt[:] = 0.85 * (1.0 - r_patch * 0.6)
    paint(hp, "Col", c)
    paint(hp, "Rough", np.repeat(rg[:, None], 3, 1))
    paint(hp, "Metal", np.repeat(mt[:, None], 3, 1))
    his.append(hp)

lo = join([body_lo, beard_lo] + part_objs, NAME)
decimate(lo, 9500)
smart_uv(lo, margin=0.004, angle=60)
tick("mesh+uv")

base = os.path.join(OUT, NAME)
bake_deep(lo, his, base, tex=1024, size=1024, ext=0.14, ray=0.28, ao_samples=12, metal=True)
tick("bake")

for h in his:
    bpy.data.objects.remove(h, do_unlink=True)

arm = armature(NAME + "_Arm", BONES)
skin_auto(lo, arm)
limit_weights(lo, maxn=4, root="Root")
fbx_material(lo, base, NAME + "_Mat")

# Render 3 QA views
pbr_preview_material(lo, base)
bb = [Vector(b) for b in lo.bound_box]
center = sum(bb, Vector()) / 8.0
preview(os.path.join(RENDERS, f"{NAME}_front.png"), center, 22, direction=(0, -1, 0.12), size=640)
preview(os.path.join(RENDERS, f"{NAME}_side.png"), center, 22, direction=(1, 0, 0.12), size=640)
preview(os.path.join(RENDERS, f"{NAME}_3quarter.png"), center, 23, direction=(-0.62, -0.78, 0.28), size=640)

fbx_material(lo, base, NAME + "_Mat")
fbx_path = os.path.join(OUT, NAME + ".fbx")
export_fbx([lo], arm, fbx_path)
tick("export")
write_manifest(base + ".json", NAME, [lo], BONES, {"tris": tris_of(lo), "fbx": fbx_path})
print(f"DONE {NAME}: tris={tris_of(lo)} fbx={fbx_path}", flush=True)
