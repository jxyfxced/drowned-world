# FrostbiteSanta (exported under internal key RadiationSanta): Complete Remake (blender-3d-asset.md, rlib + rdeep).
# Built directly from Nano Banana 3 turnaround reference `santa_redone_turnaround_1797564415109.jpg`:
# - ZERO radiation textures, ZERO toxic green slime, ZERO barnacle/polka-dot craters.
# - Heavy dark-crimson storm parka with charcoal piping, plush snow-white fur trim, leather belt & brass anchor buckle,
#   dark rugged trousers & heavy oiled-leather sea boots grounded cleanly at Z = 0.
# - Sculpted frosted snow-white beard & mustache, dark-brass arctic storm goggles with glowing glacier-cyan lenses,
#   slouching Santa cap with white fur cuff & pom-pom.
# - Left arm (+X): faceted sapphire glacier ice-plate gauntlet & clawed frost fist with dark iron bands.
# - Right arm (-X): rugged leather glove wielding an industrial frosted-iron & candy-cane-striped warhammer.
# - Back: weathered canvas winter gift pack + brass cylindrical frost lantern core glowing crisp arctic sapphire-blue.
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
OUT, REPO = argv[0], argv[1]
NAME = "RadiationSanta"
os.makedirs(OUT, exist_ok=True)
RENDERS = os.path.join(REPO, "art", "blender", "renders")
os.makedirs(RENDERS, exist_ok=True)
reset()

# Blender axes: Z-up, creature faces -Y. Facing -Y, -X is character right, +X is character left.
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 1)),
    ("Body", "Root", (0, 0, 5.2), (0, 0, 12.2)),
    ("Head", "Body", (0, -0.1, 12.4), (0, -0.1, 15.6)),
    ("ArmR", "Body", (-3.7, 0.0, 11.4), (-5.0, -1.2, 6.2)),
    ("ArmL", "Body", (3.7, 0.0, 11.4), (5.0, -1.0, 6.0)),
    ("Reactor", "Body", (0, 2.7, 8.8), (0, 3.6, 12.2)),
]

# 1. Sculpted Organic Body: Boots, Trousers, Crimson Parka Coat, Hood/Collar, Hat, Right Arm, Left Shoulder
m = Meta("SantaBody", res=0.12)
for sx in (-1.75, 1.75):
    # Grounded heavy oiled-leather sea boots + rugged trouser thighs
    m.ell((sx, -0.45, 0.78), (1.18, 1.72, 0.80))
    m.limb([(sx, 0.0, 0.9), (sx * 1.02, 0.0, 5.2)], [1.08, 1.26], step=0.22)
    # Fluffy snow-white boot top cuff
    m.ell((sx, -0.08, 2.75), (1.30, 1.32, 0.45))

# Heroic barrel chest + flared crimson storm parka skirt
m.ell((0, 0.05, 5.6), (3.55, 2.75, 1.95))
m.ell((0, 0.08, 8.8), (3.75, 2.85, 2.85))
m.ell((0, -0.12, 11.2), (3.95, 2.65, 1.55))
# Fur hem & collar cuff rings
m.ell((0, 0.05, 4.35), (3.75, 2.95, 0.45))
m.ell((0, -0.15, 12.55), (2.55, 2.35, 0.65))

# Right Arm (-X): heavy coat sleeve, fur cuff & gloved hand for warhammer
m.limb([(-3.55, 0.0, 11.3), (-4.45, -0.45, 8.9), (-4.95, -1.35, 6.4)], [1.32, 1.08, 0.96], step=0.20)
m.ell((-4.82, -1.15, 6.95), (1.14, 1.14, 0.42))
m.ell((-5.05, -1.55, 5.95), (0.98, 1.05, 0.95))

# Left Arm (+X): upper crimson coat sleeve leading into sculpted ice-plate gauntlet cuff
m.limb([(3.55, 0.0, 11.3), (4.35, -0.35, 9.2)], [1.34, 1.14], step=0.20)
m.ell((4.45, -0.45, 8.95), (1.28, 1.24, 0.46))

# Head, brow & nose
m.ell((0, -0.15, 13.75), (1.68, 1.72, 1.75))
m.ell((0, -1.85, 13.65), (0.42, 0.44, 0.36))

# Slouched crimson Santa cap + white fur headband + fluffy pom-pom
m.ell((0, -0.15, 15.15), (1.88, 1.88, 0.46))
m.limb([(0, 0.0, 15.55), (0.45, 0.65, 17.0), (1.35, 1.55, 17.45), (2.05, 1.95, 16.35)], [1.72, 1.22, 0.76, 0.42], step=0.20)
m.ball((2.15, 2.02, 16.0), 0.68)

body_lo = m.to_mesh("SantaBody")
co0 = verts_np(body_lo)
min_z = co0[:, 2].min()
if abs(min_z) > 1e-4:
    co0[:, 2] -= min_z
    set_verts(body_lo, co0)

# 2. Separate Carved Flowing Frosted Snow-White Beard & Sweeping Mustache (pushed cleanly IN FRONT of coat chest!)
mb_beard = Meta("SantaBeard", res=0.09)
mb_beard.ell((0, -2.18, 12.65), (1.52, 0.82, 1.15))
mb_beard.ell((0, -2.72, 11.45), (1.55, 0.85, 1.48))
mb_beard.ell((0, -2.88, 9.95), (1.15, 0.72, 1.35))
mb_beard.ell((-0.55, -2.95, 9.45), (0.62, 0.48, 0.92))
mb_beard.ell((0.55, -2.95, 9.45), (0.62, 0.48, 0.92))
mb_beard.ell((0, -2.92, 8.85), (0.58, 0.46, 0.82))
mb_beard.ell((-0.82, -2.35, 13.05), (0.92, 0.52, 0.46), rot=(0, -18, 0))
mb_beard.ell((0.82, -2.35, 13.05), (0.92, 0.52, 0.46), rot=(0, 18, 0))
beard_lo = mb_beard.to_mesh("SantaBeard")

# 3. Angular Faceted Sapphire Glacier Ice-Plate Gauntlet on Left Arm (+X) — NO round egg blob!
parts = []

def add_ice_shard(loc, scale, rot):
    bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=1.0, radius2=0.12, depth=2.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    parts.append(("IceGauntlet", obj))
    return obj

# Angular chiseled forearm + heavy articulated knuckle fist (strictly octagonal angular silhouettes)
bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=1.02, depth=3.1, location=(4.72, -0.75, 7.25), rotation=(0.24, -0.18, 0))
parts.append(("IceGauntlet", bpy.context.active_object))
bpy.ops.mesh.primitive_cube_add(size=1, location=(5.05, -1.18, 5.45), rotation=(0.15, -0.12, 0.2))
gfist = bpy.context.active_object
gfist.scale = (2.15, 2.25, 2.05)
bpy.ops.object.transform_apply(scale=True)
parts.append(("IceGauntlet", gfist))

# Prominent overlapping angular glacier ice blades + fist crystal spikes & shoulder crystal Pauldron!
ice_plates = [
    ((5.05, 0.05, 9.65), (0.95, 0.85, 1.85), (0.18, 0.72, -0.25)),
    ((5.45, -0.65, 8.25), (0.78, 0.68, 1.75), (0.28, 0.88, 0.15)),
    ((5.55, -1.35, 6.85), (0.72, 0.64, 1.55), (-0.35, 0.75, 0.25)),
    ((6.15, -1.25, 5.55), (0.62, 0.62, 1.45), (0.15, 1.25, 0.0)),
    ((5.45, -2.35, 4.95), (0.48, 0.48, 1.05), (-1.15, 0.22, 0.15)),
    ((4.55, -2.35, 5.05), (0.48, 0.48, 1.05), (-1.15, -0.22, -0.15)),
]
for loc, sc, rot in ice_plates:
    add_ice_shard(loc, sc, rot)

# Dark iron forearm bands clasping cleanly around the ice gauntlet
for gz, gy in ((8.45, -0.52), (6.75, -0.88)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=1.18, depth=0.38, location=(4.72, gy, gz), rotation=(0.24, -0.18, 0))
    parts.append(("IronBand", bpy.context.active_object))

# 4. Belt + Ornate Brass Anchor Buckle (cleanly aligned front belt strap; no chest poke-through!)
bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=3.65, depth=1.05, location=(0, 0.06, 7.15))
belt = bpy.context.active_object
belt.scale = (1.02, 0.78, 1.0)
bpy.ops.object.transform_apply(scale=True)
parts.append(("Leather", belt))

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -2.85, 7.15))
bkl = bpy.context.active_object
bkl.scale = (1.95, 0.46, 1.48)
bpy.ops.object.transform_apply(scale=True)
parts.append(("Brass", bkl))

bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.16, depth=1.25, location=(0, -3.12, 7.15))
parts.append(("Brass", bpy.context.active_object))
bpy.ops.mesh.primitive_torus_add(major_radius=0.45, minor_radius=0.11, location=(0, -3.12, 6.90), rotation=(math.pi / 2, 0, 0))
parts.append(("Brass", bpy.context.active_object))

# Back harness shoulder straps draped cleanly OVER the collar & back only
for sx in (-1.85, 1.85):
    bpy.ops.mesh.primitive_torus_add(major_radius=2.15, minor_radius=0.22, location=(sx, 0.65, 10.65), rotation=(0.08, math.pi / 2, 0))
    stp = bpy.context.active_object
    stp.scale = (0.45, 0.92, 1.15)
    bpy.ops.object.transform_apply(scale=True)
    parts.append(("Leather", stp))

# 5. Arctic Storm Goggles (brass rim + leather strap + icy-cyan glowing lenses)
bpy.ops.mesh.primitive_cylinder_add(vertices=22, radius=1.82, depth=0.44, location=(0, -0.15, 14.12))
parts.append(("Leather", bpy.context.active_object))
for sx in (-0.68, 0.68):
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.52, depth=0.55, location=(sx, -1.92, 14.12), rotation=(math.pi / 2, 0, 0))
    parts.append(("Goggle", bpy.context.active_object))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.52, minor_radius=0.13, location=(sx, -2.14, 14.12), rotation=(math.pi / 2, 0, 0))
    parts.append(("Brass", bpy.context.active_object))

# 6. Sculpted Rounded Canvas Winter Backpack + Glowing Arctic Sapphire Brass Lantern on Back (`Reactor`)
mb_pack = Meta("CanvasPack", res=0.13)
mb_pack.ell((0, 3.05, 9.6), (1.85, 1.15, 2.05))
mb_pack.ell((0, 3.15, 11.4), (1.65, 1.05, 0.72))
mb_pack.ell((-1.85, 3.15, 9.1), (0.55, 0.65, 1.15))
mb_pack.ell((1.85, 3.15, 9.1), (0.55, 0.65, 1.15))
parts.append(("Canvas", mb_pack.to_mesh("CanvasPack")))

bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=1.08, depth=3.1, location=(0, 4.35, 9.65))
parts.append(("FrostCore", bpy.context.active_object))
for lz in (7.98, 9.65, 11.32):
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=1.22, depth=0.34, location=(0, 4.35, lz))
    parts.append(("Brass", bpy.context.active_object))
bpy.ops.mesh.primitive_cone_add(vertices=18, radius1=1.32, radius2=0.35, depth=0.75, location=(0, 4.35, 11.82))
parts.append(("Brass", bpy.context.active_object))
for ai in range(4):
    ang = ai * math.pi / 2 + math.pi / 4
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.11, depth=3.2, location=(math.cos(ang) * 1.15, 4.35 + math.sin(ang) * 1.15, 9.65))
    parts.append(("Brass", bpy.context.active_object))

# 7. Glacier Warhammer + Candy-Cane Shaft in Right Hand (-X)
shaft_rot = (0.42, -0.18, 0.08)
shaft_loc = Vector((-5.15, -2.25, 5.25))
bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.34, depth=9.2, location=shaft_loc, rotation=shaft_rot)
parts.append(("CandyShaft", bpy.context.active_object))

head_loc = shaft_loc + (Euler(shaft_rot).to_matrix() @ Vector((0, 0, -4.45)))
bpy.ops.mesh.primitive_cube_add(size=1, location=head_loc, rotation=shaft_rot)
hhead = bpy.context.active_object
hhead.scale = (2.35, 3.65, 2.25)
bpy.ops.object.transform_apply(scale=True)
parts.append(("HammerSteel", hhead))

# Ice spike crown bursting from hammer top
crown_loc = head_loc + (Euler(shaft_rot).to_matrix() @ Vector((0, -1.75, 0.35)))
bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.85, radius2=0.10, depth=2.1, location=crown_loc, rotation=(shaft_rot[0] - 1.2, shaft_rot[1], shaft_rot[2]))
parts.append(("IceGauntlet", bpy.context.active_object))

# 8. High-poly attribute painting + 3D cloth/fur/ice displacement (NO barnacles/spots!)
his = []
body_hi = deep_copy(body_lo, 0.075, "SantaBody_Hi")
P = verts_np(body_hi)
N = normals_np(body_hi)
x, y, z = P[:, 0], P[:, 1], P[:, 2]

is_boot = z < 2.55
is_boot_fur = (z >= 2.35) & (z < 3.25) & (np.abs(x) < 3.8)
is_trouser = (z >= 3.15) & (z < 4.35) & (np.abs(x) < 3.8)
is_fur_hem = (z >= 4.05) & (z < 4.82) & (np.abs(x) < 4.1)
is_fur_collar = (z >= 12.1) & (z < 13.0) & (np.abs(x) < 3.0)
is_fur_cuff = ((np.sqrt((x + 4.82) ** 2 + (z - 6.95) ** 2) < 1.38) | (np.sqrt((x - 4.45) ** 2 + (z - 8.95) ** 2) < 1.52))
is_fur_hat = (z >= 14.85) & (z < 15.65)
is_pom = np.sqrt((x - 2.15) ** 2 + (y - 2.02) ** 2 + (z - 16.0) ** 2) < 0.85
is_hat = (z >= 15.45) & ~is_pom
is_skin = (z >= 12.85) & (z < 14.95) & (np.abs(x) < 2.2)
is_glove = (np.sqrt((x + 5.05) ** 2 + (y + 1.55) ** 2 + (z - 5.95) ** 2) < 1.25)
is_seam = (np.abs(x) < 0.38) & (y < -1.5) & (z >= 4.8) & (z < 12.2)

any_fur = is_boot_fur | is_fur_hem | is_fur_collar | is_fur_cuff | is_fur_hat | is_pom
cloth_mask = (~(is_boot | is_skin | is_glove | any_fur)).astype(float)

folds = 0.07 * noise3(P, 0.72, octaves=3) * cloth_mask
fur_d = 0.11 * noise3(P, 2.5, octaves=2) * any_fur.astype(float)
set_verts(body_hi, P + N * (folds + fur_d)[:, None])

col = np.zeros((len(P), 3))
rough = np.full(len(P), 0.74)
metal = np.zeros(len(P))

crimson_fabric = srgb((148, 26, 30))[None, :] * (0.84 + 0.20 * noise3(P, 0.95))[:, None]
col[:] = crimson_fabric
col[is_seam] = srgb((62, 66, 74))
col[is_trouser] = srgb((68, 56, 44))
col[is_boot] = srgb((46, 36, 28)) * (0.90 + 0.16 * noise3(P[is_boot], 2.0))[:, None]
col[is_skin] = srgb((206, 162, 138))
col[is_glove] = srgb((74, 52, 38))
col[is_hat] = crimson_fabric[is_hat]
col[any_fur] = srgb((238, 244, 250))

rough[is_boot | is_glove] = 0.50
rough[any_fur] = 0.88

paint(body_hi, "Col", np.clip(col, 0, 1))
paint(body_hi, "Rough", np.repeat(rough[:, None], 3, 1))
paint(body_hi, "Metal", np.repeat(metal[:, None], 3, 1))
his.append(body_hi)

# Beard high-poly (crisp flowing white frosted blue at lower beard tips)
beard_hi = deep_copy(beard_lo, 0.06, "SantaBeard_Hi")
PB = verts_np(beard_hi)
NB = normals_np(beard_hi)
strands = 0.085 * np.sin(PB[:, 0] * 18.0 + 1.8 * noise3(PB, 1.6)) * smooth(13.2, 10.0, PB[:, 2])
set_verts(beard_hi, PB + NB * strands[:, None])
b_col = mix(srgb((242, 248, 255)), srgb((168, 218, 248)), smooth(11.8, 9.4, PB[:, 2]))
paint(beard_hi, "Col", b_col)
paint(beard_hi, "Rough", np.full((len(PB), 3), 0.42))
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
        c[:] = srgb((58, 40, 28))[None, :] * (0.9 + 0.16 * noise3(PP, 2.2))[:, None]
        rg[:] = 0.52
    elif kind == "Brass":
        c[:] = mix(srgb((194, 152, 62)), srgb((118, 84, 34)), r_patch * 0.65)
        rg[:] = 0.28 + 0.40 * r_patch
        mt[:] = 0.90 * (1.0 - r_patch * 0.5)
    elif kind == "Goggle":
        c[:] = srgb((105, 232, 255))
        rg[:] = 0.12
    elif kind == "IceGauntlet":
        facet = smooth(0.15, 0.65, np.abs(NN[:, 0]) * 0.5 + np.abs(NN[:, 2]) * 0.5)
        c[:] = mix(srgb((72, 162, 232)), srgb((185, 235, 255)), facet * 0.75)
        rg[:] = 0.10
        mt[:] = 0.15
    elif kind == "IronBand":
        c[:] = mix(srgb((84, 92, 102)), srgb((68, 44, 30)), r_patch * 0.5)
        rg[:] = 0.42 + 0.35 * r_patch
        mt[:] = 0.85 * (1.0 - r_patch * 0.5)
    elif kind == "Canvas":
        c[:] = srgb((148, 132, 98))[None, :] * (0.86 + 0.22 * noise3(PP, 1.8))[:, None]
        rg[:] = 0.84
    elif kind == "FrostCore":
        c[:] = mix(srgb((72, 198, 255)), srgb((196, 244, 255)), 0.5 + 0.5 * noise3(PP, 2.4))
        rg[:] = 0.12
    elif kind == "CandyShaft":
        stripes = (np.sin((PP[:, 2] + PP[:, 0]) * 3.4) > 0).astype(float)
        c[:] = mix(srgb((238, 242, 246)), srgb((198, 36, 38)), stripes)
        rg[:] = 0.38
    elif kind == "HammerSteel":
        c[:] = mix(srgb((118, 128, 138)), srgb((86, 104, 120)), r_patch * 0.45)
        set_verts(hp, PP - NN * (r_pit * 0.04)[:, None])
        rg[:] = 0.34 + 0.35 * r_patch
        mt[:] = 0.88 * (1.0 - r_patch * 0.45)
    paint(hp, "Col", np.clip(c, 0, 1))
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
# Assign any disconnected rigid sub-parts (goggles, hammer, ice crystals, lantern) to their nearest deform bone (zero unweighted vertices!)
def _assign_unweighted_nearest(mesh_obj, arm_obj):
    bones = [b for b in arm_obj.data.bones if b.name != "Root" and b.use_deform]
    mw = mesh_obj.matrix_world
    am = arm_obj.matrix_world
    b_mids = [(b.name, am @ ((b.head_local + b.tail_local) * 0.5)) for b in bones]
    for bname, _ in b_mids:
        if bname not in mesh_obj.vertex_groups:
            mesh_obj.vertex_groups.new(name=bname)
    for v in mesh_obj.data.vertices:
        if not v.groups or sum(g.weight for g in v.groups) < 0.01:
            wco = mw @ v.co
            best = min(b_mids, key=lambda pair: (wco - pair[1]).length)[0]
            mesh_obj.vertex_groups[best].add([v.index], 1.0, "REPLACE")

_assign_unweighted_nearest(lo, arm)
bad = limit_weights(lo, maxn=4, root="Root")
fbx_material(lo, base, NAME + "_Mat")

# Render 3 QA views
pbr_preview_material(lo, base)
bb = [Vector(b) for b in lo.bound_box]
center = sum(bb, Vector()) / 8.0
preview(os.path.join(RENDERS, f"{NAME}_front.png"), center, 31, direction=(0, -1, 0.10), size=640)
preview(os.path.join(RENDERS, f"{NAME}_side.png"), center, 31, direction=(1, 0, 0.10), size=640)
preview(os.path.join(RENDERS, f"{NAME}_3quarter.png"), center, 32, direction=(-0.58, -0.82, 0.24), size=640)

fbx_material(lo, base, NAME + "_Mat")
fbx_path = os.path.join(OUT, NAME + ".fbx")
export_fbx([lo], arm, fbx_path)
tick("export")
write_manifest(base + ".json", NAME, [lo], BONES, {"tris": tris_of(lo), "unweighted": bad, "fbx": fbx_path})
print(f"DONE {NAME}: tris={tris_of(lo)} unweighted={bad} fbx={fbx_path}", flush=True)
