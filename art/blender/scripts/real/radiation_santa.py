# FrostbiteSanta (exported under internal key RadiationSanta): True 3D Heroic Sculpt (blender-3d-asset.md, rlib + rdeep).
# Directly sculpted from Nano Banana 3 turnaround `santa_redone_turnaround_1797564415109.jpg`:
# - ZERO radiation textures, ZERO green slime, ZERO polka-dot craters.
# - True 3D heroic silhouette: wide-stanced boots & muscular thighs, cinched waist under anchor-buckle belt,
#   split front coat-tails, sculpted fur collar/cuffs/hem, elbow pads, coat pockets, and layered beard locks.
# - Left arm (+X): articulated faceted sapphire glacier ice-plate gauntlet with sculpted fingers & shoulder crystal.
# - Right arm (-X): dynamic angled grip holding a beveled industrial frosted-iron & candy-cane warhammer.
# - Back: rounded weathered canvas winter pack + brass/sapphire arctic frost lantern (`Reactor` weak spot).
# Units: 1 Blender unit = 1 stud, Z up, faces -Y, grounded at minZ == 0.0.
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
NAME = "RadiationSanta"
os.makedirs(OUT, exist_ok=True)
RENDERS = os.path.join(REPO, "art", "blender", "renders")
os.makedirs(RENDERS, exist_ok=True)
reset()

# Facing -Y: -X is character right, +X is character left.
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 1)),
    ("Body", "Root", (0, 0, 5.8), (0, 0, 12.6)),
    ("Head", "Body", (0, -0.15, 12.8), (0, -0.15, 16.0)),
    ("ArmR", "Body", (-3.8, 0.0, 11.6), (-5.3, -1.6, 6.6)),
    ("ArmL", "Body", (3.8, 0.0, 11.6), (5.2, -1.2, 6.4)),
    ("Reactor", "Body", (0, 2.8, 9.2), (0, 3.8, 12.4)),
]

# 1. Heroic 3D Organic Body (wide stance, cinched waist, split coat tails, muscular arms, brow, hat)
m = Meta("SantaBody", res=0.115)
for sx in (-1, 1):
    # Wide-stanced oiled-leather sea boots (angled slightly outward) + muscular thighs
    bx = sx * 2.05
    m.ell((bx, -0.55, 0.72), (1.12, 1.65, 0.74), rot=(0, 0, -sx * 10))
    m.limb([(bx, -0.05, 0.8), (sx * 1.95, 0.0, 3.1), (sx * 1.75, 0.05, 5.8)], [0.98, 1.12, 1.32], step=0.20)
    # Rolled white fur boot cuff
    m.ell((sx * 1.95, -0.05, 3.05), (1.28, 1.30, 0.42))

# Flared split crimson coat-tails (left/right skirt panels below belt, open center V-slit)
for sx in (-1, 1):
    m.ell((sx * 1.95, 0.15, 5.55), (1.85, 2.35, 1.65), rot=(0, -sx * 8, 0))
    m.ell((sx * 2.05, 0.15, 4.25), (1.92, 2.45, 0.42))  # fur skirt hem

# Cinched waist -> broad muscular barrel chest & shoulders
m.ell((0, 0.05, 7.15), (3.10, 2.30, 1.25))
m.ell((0, -0.05, 9.55), (3.65, 2.65, 2.25))
m.ell((0, -0.15, 11.45), (3.95, 2.55, 1.45))

# Sculpted V-neck plush fur collar wrapping shoulders
m.ell((0, -0.25, 12.65), (2.55, 2.25, 0.68))
for sx in (-1, 1):
    m.ell((sx * 1.55, -1.65, 11.85), (0.85, 0.72, 1.15), rot=(18, 0, sx * 22))

# Right Arm (-X): heroic bent arm + elbow pad + fur cuff + gloved fist
m.limb([(-3.75, 0.0, 11.5), (-4.75, 0.15, 9.2), (-5.25, -1.45, 6.8)], [1.32, 1.08, 0.96], step=0.18)
m.ell((-5.08, -0.95, 7.35), (1.16, 1.16, 0.42), rot=(32, 0, 0))
m.ell((-5.32, -1.68, 6.45), (1.02, 1.12, 0.98))

# Left Arm (+X): upper crimson coat sleeve + fur cuff leading into ice-plate gauntlet
m.limb([(3.75, 0.0, 11.5), (4.55, -0.25, 9.4)], [1.34, 1.14], step=0.18)
m.ell((4.62, -0.35, 9.15), (1.28, 1.24, 0.45), rot=(18, 0, 0))

# Head, expressive brow ridge, cheekbones & nose
m.ell((0, -0.18, 14.05), (1.62, 1.66, 1.72))
m.ell((0, -1.78, 14.62), (1.18, 0.48, 0.32))
m.ell((0, -1.85, 13.85), (0.42, 0.46, 0.36))

# Slouched crimson Santa cap + thick sculpted fur headband + drooping pom-pom
m.ell((0, -0.18, 15.35), (1.86, 1.86, 0.48))
m.limb([(0, 0.0, 15.75), (0.55, 0.72, 17.15), (1.45, 1.65, 17.45), (2.25, 2.05, 16.25)], [1.70, 1.18, 0.72, 0.40], step=0.18)
m.ball((2.35, 2.15, 15.85), 0.70)

body_lo = m.to_mesh("SantaBody")
co0 = verts_np(body_lo)
min_z = co0[:, 2].min()
if abs(min_z) > 1e-4:
    co0[:, 2] -= min_z
    set_verts(body_lo, co0)

# 2. Flowing Multi-Lock Carved Snow-White Beard & Sweeping Mustache
mb_beard = Meta("SantaBeard", res=0.09)
mb_beard.ell((0, -2.05, 12.85), (1.48, 0.78, 1.05))
mb_beard.ell((0, -2.42, 11.75), (1.42, 0.78, 1.35))
for sx, dx, dz in ((-0.75, -0.15, 10.45), (0.0, 0.0, 9.85), (0.75, 0.15, 10.45)):
    mb_beard.limb([(sx, -2.25, 11.9), (sx + dx, -2.48, dz), (sx * 0.75, -2.35, dz - 0.85)], [0.68, 0.52, 0.22], step=0.16)
mb_beard.ell((-0.82, -2.28, 13.28), (0.90, 0.50, 0.44), rot=(0, -18, 0))
mb_beard.ell((0.82, -2.28, 13.28), (0.90, 0.50, 0.44), rot=(0, 18, 0))
beard_lo = mb_beard.to_mesh("SantaBeard")

# 3. Articulated Faceted Sapphire Glacier Ice-Plate Gauntlet (+X) with Sculpted Fingers & Shoulder Pauldron
parts = []

def add_beveled_box(kind, loc, scale, rot=(0, 0, 0), bevel_w=0.08):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    bev = o.modifiers.new("Bev", "BEVEL")
    bev.width = bevel_w
    bev.segments = 2
    select_only(o)
    bpy.ops.object.modifier_apply(modifier=bev.name)
    parts.append((kind, o))
    return o

def add_ice_shard(loc, scale, rot):
    bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=1.0, radius2=0.10, depth=2.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    parts.append(("IceGauntlet", o))
    return o

# Layered angular forearm & fist plates + 4 curled fingers + thumb
add_beveled_box("IceGauntlet", (4.85, -0.68, 7.65), (2.05, 2.05, 2.85), rot=(0.24, -0.18, 0.12), bevel_w=0.18)
add_beveled_box("IceGauntlet", (5.15, -1.25, 5.65), (2.15, 2.15, 1.85), rot=(0.15, -0.12, 0.25), bevel_w=0.18)
for fi, fx in enumerate((4.55, 4.98, 5.42, 5.82)):
    add_beveled_box("IceGauntlet", (fx, -1.95, 4.68), (0.42, 0.85, 0.95), rot=(-0.45, 0.08 * (fi - 1.5), 0), bevel_w=0.06)
add_beveled_box("IceGauntlet", (4.22, -1.78, 5.35), (0.52, 0.95, 0.52), rot=(-0.25, 0.35, -0.35), bevel_w=0.06)

ice_plates = [
    ((5.15, 0.05, 9.75), (0.92, 0.82, 1.85), (0.18, 0.72, -0.25)),
    ((5.65, -0.65, 8.35), (0.78, 0.68, 1.65), (0.28, 0.88, 0.15)),
    ((5.95, -1.25, 6.75), (0.68, 0.60, 1.45), (-0.35, 0.85, 0.25)),
    ((6.25, -1.35, 5.55), (0.58, 0.58, 1.35), (0.15, 1.25, 0.0)),
]
for loc, sc, rot in ice_plates:
    add_ice_shard(loc, sc, rot)

for gz, gy in ((8.55, -0.45), (6.95, -0.92)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=1.22, depth=0.34, location=(4.85, gy, gz), rotation=(0.24, -0.18, 0))
    parts.append(("IronBand", bpy.context.active_object))

# 4. Sculpted Belt + Ornate Beveled Brass Anchor Buckle + Coat Pockets + Elbow Pads + Back Straps
bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=3.28, depth=1.05, location=(0, 0.05, 7.25))
belt = bpy.context.active_object
belt.scale = (1.02, 0.76, 1.0)
bpy.ops.object.transform_apply(scale=True)
parts.append(("Leather", belt))

add_beveled_box("Brass", (0, -2.52, 7.25), (1.95, 0.48, 1.45), bevel_w=0.08)
bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.16, depth=1.25, location=(0, -2.78, 7.25))
parts.append(("Brass", bpy.context.active_object))
bpy.ops.mesh.primitive_torus_add(major_radius=0.45, minor_radius=0.11, location=(0, -2.78, 7.0), rotation=(math.pi / 2, 0, 0))
parts.append(("Brass", bpy.context.active_object))

# Front coat pockets + elbow patches (seated cleanly on sleeves, never floating!)
for s_sign in (-1, 1):
    add_beveled_box("CoatTrim", (s_sign * 1.85, -2.25, 5.75), (1.15, 0.35, 1.15), rot=(0.08, -s_sign * 0.12, 0), bevel_w=0.06)
    add_beveled_box("CoatTrim", (s_sign * 4.65, 0.45, 9.25), (0.55, 0.72, 0.95), bevel_w=0.08)

for sx in (-1.75, 1.75):
    bpy.ops.mesh.primitive_torus_add(major_radius=2.15, minor_radius=0.20, location=(sx, 0.65, 10.75), rotation=(0.08, math.pi / 2, 0))
    stp = bpy.context.active_object
    stp.scale = (0.45, 0.92, 1.15)
    bpy.ops.object.transform_apply(scale=True)
    parts.append(("Leather", stp))

# 5. Arctic Storm Goggles (brass rim + leather strap + icy-cyan glowing lenses)
bpy.ops.mesh.primitive_cylinder_add(vertices=22, radius=1.78, depth=0.44, location=(0, -0.18, 14.32))
parts.append(("Leather", bpy.context.active_object))
for sx in (-0.66, 0.66):
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.50, depth=0.55, location=(sx, -1.88, 14.32), rotation=(math.pi / 2, 0, 0))
    parts.append(("Goggle", bpy.context.active_object))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.50, minor_radius=0.13, location=(sx, -2.10, 14.32), rotation=(math.pi / 2, 0, 0))
    parts.append(("Brass", bpy.context.active_object))

# 6. Rounded Canvas Winter Backpack + Glowing Arctic Sapphire Brass Lantern (`Reactor`)
mb_pack = Meta("CanvasPack", res=0.13)
mb_pack.ell((0, 2.95, 9.8), (1.85, 1.15, 2.05))
mb_pack.ell((0, 3.05, 11.6), (1.65, 1.05, 0.72))
mb_pack.ell((-1.85, 3.05, 9.3), (0.55, 0.65, 1.15))
mb_pack.ell((1.85, 3.05, 9.3), (0.55, 0.65, 1.15))
parts.append(("Canvas", mb_pack.to_mesh("CanvasPack")))

bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=1.08, depth=3.1, location=(0, 4.25, 9.85))
parts.append(("FrostCore", bpy.context.active_object))
for lz in (8.18, 9.85, 11.52):
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=1.22, depth=0.34, location=(0, 4.25, lz))
    parts.append(("Brass", bpy.context.active_object))
bpy.ops.mesh.primitive_cone_add(vertices=18, radius1=1.32, radius2=0.35, depth=0.75, location=(0, 4.25, 12.02))
parts.append(("Brass", bpy.context.active_object))

# 7. Beveled Industrial Glacier Warhammer + Candy-Cane Shaft in Right Hand (-X)
shaft_rot = (0.52, -0.22, 0.12)
shaft_loc = Vector((-5.55, -2.55, 5.85))
bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.34, depth=9.6, location=shaft_loc, rotation=shaft_rot)
parts.append(("CandyShaft", bpy.context.active_object))

head_loc = shaft_loc + (Euler(shaft_rot).to_matrix() @ Vector((0, 0, -4.55)))
add_beveled_box("HammerSteel", head_loc, (2.45, 3.75, 2.35), rot=shaft_rot, bevel_w=0.22)
# Steel end-cap plates + frost crystal spike on hammer head
for side in (-1.85, 1.85):
    cap_loc = head_loc + (Euler(shaft_rot).to_matrix() @ Vector((0, side, 0)))
    add_beveled_box("IronBand", cap_loc, (2.60, 0.35, 2.50), rot=shaft_rot, bevel_w=0.06)
crown_loc = head_loc + (Euler(shaft_rot).to_matrix() @ Vector((0, -1.85, 0.45)))
add_ice_shard(crown_loc, (0.75, 0.75, 1.15), (shaft_rot[0] - 1.2, shaft_rot[1], shaft_rot[2]))

# 8. High-poly vertex painting + cloth folds & fur displacement (zero spots!)
his = []
body_hi = deep_copy(body_lo, 0.075, "SantaBody_Hi")
P = verts_np(body_hi)
N = normals_np(body_hi)
x, y, z = P[:, 0], P[:, 1], P[:, 2]

is_boot = z < 2.85
is_boot_fur = (z >= 2.65) & (z < 3.45) & (np.abs(x) < 3.8)
is_trouser = (z >= 3.35) & (z < 4.55) & (np.abs(x) < 3.8)
is_fur_hem = (z >= 4.0) & (z < 4.75) & (np.abs(x) < 4.3)
is_fur_collar = (z >= 12.1) & (z < 13.1) & (np.abs(x) < 3.1)
is_fur_cuff = ((np.sqrt((x + 5.08) ** 2 + (y + 0.95) ** 2 + (z - 7.35) ** 2) < 1.38)
               | (np.sqrt((x - 4.62) ** 2 + (y + 0.35) ** 2 + (z - 9.15) ** 2) < 1.52))
is_fur_hat = (z >= 15.05) & (z < 15.85)
is_pom = np.sqrt((x - 2.35) ** 2 + (y - 2.15) ** 2 + (z - 15.85) ** 2) < 0.88
is_hat = (z >= 15.65) & ~is_pom
is_skin = (z >= 13.1) & (z < 15.15) & (np.abs(x) < 2.2)
is_glove = (np.sqrt((x + 5.32) ** 2 + (y + 1.68) ** 2 + (z - 6.45) ** 2) < 1.28)
is_seam = (np.abs(x) < 0.32) & (y < -1.5) & (z >= 4.8) & (z < 12.2)

any_fur = is_boot_fur | is_fur_hem | is_fur_collar | is_fur_cuff | is_fur_hat | is_pom
cloth_mask = (~(is_boot | is_skin | is_glove | any_fur)).astype(float)

folds = 0.075 * noise3(P, 0.72, octaves=3) * cloth_mask
fur_d = 0.12 * noise3(P, 2.5, octaves=2) * any_fur.astype(float)
set_verts(body_hi, P + N * (folds + fur_d)[:, None])

col = np.zeros((len(P), 3))
rough = np.full(len(P), 0.74)
metal = np.zeros(len(P))

crimson_fabric = srgb((152, 26, 30))[None, :] * (0.82 + 0.22 * noise3(P, 0.95))[:, None]
col[:] = crimson_fabric
col[is_seam] = srgb((58, 62, 70))
col[is_trouser] = srgb((68, 56, 44))
col[is_boot] = srgb((46, 36, 28)) * (0.88 + 0.18 * noise3(P[is_boot], 2.0))[:, None]
col[is_skin] = srgb((206, 162, 138))
col[is_glove] = srgb((74, 52, 38))
col[is_hat] = crimson_fabric[is_hat]
col[any_fur] = srgb((238, 244, 250))

rough[is_boot | is_glove] = 0.48
rough[any_fur] = 0.88

paint(body_hi, "Col", np.clip(col, 0, 1))
paint(body_hi, "Rough", np.repeat(rough[:, None], 3, 1))
paint(body_hi, "Metal", np.repeat(metal[:, None], 3, 1))
his.append(body_hi)

beard_hi = deep_copy(beard_lo, 0.06, "SantaBeard_Hi")
PB = verts_np(beard_hi)
NB = normals_np(beard_hi)
strands = 0.095 * np.sin(PB[:, 0] * 18.0 + 1.8 * noise3(PB, 1.6)) * smooth(13.4, 10.0, PB[:, 2])
set_verts(beard_hi, PB + NB * strands[:, None])
b_col = mix(srgb((242, 248, 255)), srgb((162, 214, 248)), smooth(12.0, 9.6, PB[:, 2]))
paint(beard_hi, "Col", b_col)
paint(beard_hi, "Rough", np.full((len(PB), 3), 0.40))
paint(beard_hi, "Metal", np.zeros((len(PB), 3)))
his.append(beard_hi)

part_objs = []
for kind, obj in parts:
    part_objs.append(obj)
    hp = deep_copy(obj, 0.075 if kind != "IceGauntlet" else 0.065, obj.name + "_Hi")
    PP = verts_np(hp)
    NN = normals_np(hp)
    r_patch, r_pit = rust(PP, scale=1.4)
    c = np.zeros((len(PP), 3))
    rg = np.full(len(PP), 0.45)
    mt = np.zeros(len(PP))
    if kind == "Leather":
        c[:] = srgb((58, 40, 28))[None, :] * (0.88 + 0.18 * noise3(PP, 2.2))[:, None]
        rg[:] = 0.50
    elif kind == "CoatTrim":
        c[:] = srgb((62, 66, 74))
        rg[:] = 0.72
    elif kind == "Brass":
        c[:] = mix(srgb((204, 160, 66)), srgb((118, 84, 34)), r_patch * 0.55)
        rg[:] = 0.26 + 0.35 * r_patch
        mt[:] = 0.90 * (1.0 - r_patch * 0.45)
    elif kind == "Goggle":
        c[:] = srgb((105, 232, 255))
        rg[:] = 0.10
    elif kind == "IceGauntlet":
        facet = smooth(0.15, 0.75, np.abs(NN[:, 0]) * 0.5 + np.abs(NN[:, 2]) * 0.5)
        c[:] = mix(srgb((68, 156, 228)), srgb((196, 240, 255)), facet * 0.78)
        rg[:] = 0.09
        mt[:] = 0.14
    elif kind == "IronBand":
        c[:] = mix(srgb((78, 86, 98)), srgb((58, 42, 34)), r_patch * 0.45)
        rg[:] = 0.38 + 0.35 * r_patch
        mt[:] = 0.88 * (1.0 - r_patch * 0.45)
    elif kind == "Canvas":
        c[:] = srgb((148, 132, 98))[None, :] * (0.84 + 0.22 * noise3(PP, 1.8))[:, None]
        rg[:] = 0.84
    elif kind == "FrostCore":
        c[:] = mix(srgb((72, 198, 255)), srgb((196, 244, 255)), 0.5 + 0.5 * noise3(PP, 2.4))
        rg[:] = 0.10
    elif kind == "CandyShaft":
        stripes = (np.sin((PP[:, 2] + PP[:, 0]) * 3.4) > 0).astype(float)
        c[:] = mix(srgb((238, 242, 246)), srgb((198, 36, 38)), stripes)
        rg[:] = 0.36
    elif kind == "HammerSteel":
        c[:] = mix(srgb((118, 128, 138)), srgb((86, 104, 120)), r_patch * 0.45)
        set_verts(hp, PP - NN * (r_pit * 0.04)[:, None])
        rg[:] = 0.32 + 0.35 * r_patch
        mt[:] = 0.88 * (1.0 - r_patch * 0.45)
    paint(hp, "Col", np.clip(c, 0, 1))
    paint(hp, "Rough", np.repeat(rg[:, None], 3, 1))
    paint(hp, "Metal", np.repeat(mt[:, None], 3, 1))
    his.append(hp)

lo = join([body_lo, beard_lo] + part_objs, NAME)
decimate(lo, 9800)
smart_uv(lo, margin=0.004, angle=60)
tick("mesh+uv")

base = os.path.join(OUT, NAME)
bake_deep(lo, his, base, tex=1024, size=1024, ext=0.14, ray=0.28, ao_samples=12, metal=True)
tick("bake")

for h in his:
    bpy.data.objects.remove(h, do_unlink=True)

arm = armature(NAME + "_Arm", BONES)
skin_auto(lo, arm)
bones = [b for b in arm.data.bones if b.name != "Root" and b.use_deform]
mw = lo.matrix_world
am = arm.matrix_world
b_mids = [(b.name, am @ ((b.head_local + b.tail_local) * 0.5)) for b in bones]
for bname, _ in b_mids:
    if bname not in lo.vertex_groups:
        lo.vertex_groups.new(name=bname)
for v in lo.data.vertices:
    if not v.groups or sum(g.weight for g in v.groups) < 0.01:
        wco = mw @ v.co
        best = min(b_mids, key=lambda pair: (wco - pair[1]).length)[0]
        lo.vertex_groups[best].add([v.index], 1.0, "REPLACE")

bad = limit_weights(lo, maxn=4, root="Root")
fbx_material(lo, base, NAME + "_Mat")

# Render 3 QA views with strong directional shadows & true 3D depth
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
