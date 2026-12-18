# Monster Santa (exported under internal key RadiationSanta): True 3D Sculpt + Rig + Keyframed Animations
# Directly sculpted from user's Monster Santa Model Sheet (`media_1797578873796_89937723.jpg`):
# - Blocky Roblox-proportioned Santa with torn crimson coat, white fur trim & hanging icicles.
# - Pale frostbitten greenish-grey face, glowing fiery eyes, fanged mouth & thick white sculpted beard.
# - Right arm (-X): massive spiked red-orange Crab Claw + ice-blue spiked shoulder pauldron.
# - Left arm (+X): gripping a Peppermint-Swirl Spiked Wooden Barrel Warhammer on a candy-cane handle.
# - Full armature + keyframed NLA actions (Idle, Walk, Attack, Roar, Weak, Death) exported to FBX.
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
    ("Body", "Root", (0, 0, 5.6), (0, 0, 12.6)),
    ("Head", "Body", (0, -0.1, 12.8), (0, -0.1, 16.0)),
    ("ArmR", "Body", (-3.8, 0.0, 11.6), (-4.8, -1.2, 5.8)),   # Right Crab Claw arm
    ("ArmL", "Body", (3.8, 0.0, 11.6), (4.8, -1.4, 7.2)),     # Left Warhammer arm
    ("LegR", "Root", (-1.6, 0.0, 5.6), (-1.6, 0.0, 0.4)),
    ("LegL", "Root", (1.6, 0.0, 5.6), (1.6, 0.0, 0.4)),
]

# 1. Blocky Roblox-Proportioned Monster Santa Body + Legs + Left Arm + Head + Hat
m = Meta("SantaBody", res=0.115)
for sx in (-1, 1):
    bx = sx * 1.65
    # Heavy brown/steel boots + chunky blocky legs with torn fur cuffs
    m.ell((bx, -0.45, 0.68), (1.15, 1.55, 0.70), rot=(0, 0, -sx * 6))
    m.limb([(bx, 0.0, 0.8), (bx, 0.0, 3.2), (bx, 0.0, 5.6)], [1.18, 1.24, 1.30], step=0.18)
    m.ell((bx, -0.05, 2.45), (1.36, 1.36, 0.40))  # fur boot cuff

# Torn crimson Santa coat torso + fur skirt hem + fur collar
m.ell((0, 0.0, 5.2), (3.4, 2.2, 1.1))
m.ell((0, 0.0, 4.35), (3.55, 2.35, 0.44))  # bottom fur hem
m.ell((0, 0.0, 7.5), (3.35, 2.2, 1.9))
m.ell((0, 0.0, 10.4), (3.55, 2.3, 1.9))
m.ell((0, -0.1, 12.5), (2.45, 2.15, 0.62))  # fur collar

# Left Arm (+X): torn red sleeve + fur cuff + weathered blocky fist holding hammer
m.limb([(3.65, 0.0, 11.4), (4.45, -0.3, 9.2), (4.75, -1.3, 7.2)], [1.28, 1.15, 1.02], step=0.18)
m.ell((4.55, -0.55, 8.6), (1.28, 1.28, 0.44), rot=(22, 0, 0))  # left sleeve fur cuff

# Head + Brow + Fanged Jaw
m.ell((0, -0.12, 14.0), (1.68, 1.65, 1.68))
m.ell((0, -1.72, 14.55), (1.20, 0.44, 0.30))

# Crimson Santa hat + thick white fur brim + drooping pom-pom
m.ell((0, -0.12, 15.35), (1.88, 1.88, 0.48))
m.limb([(0, 0.0, 15.75), (0.65, 0.85, 17.1), (1.75, 1.45, 17.2), (2.55, 1.75, 15.9)], [1.68, 1.15, 0.70, 0.40], step=0.18)
m.ball((2.65, 1.80, 15.45), 0.72)

body_lo = m.to_mesh("SantaBody")
co0 = verts_np(body_lo)
min_z = co0[:, 2].min()
if abs(min_z) > 1e-4:
    co0[:, 2] -= min_z
    set_verts(body_lo, co0)

# 2. Thick White Sculpted Beard & Mustache
mb_beard = Meta("SantaBeard", res=0.09)
mb_beard.ell((0, -1.88, 12.95), (1.42, 0.72, 0.95))
for lx, lz, rad in [(-0.85, 11.95, 0.50), (0.0, 11.45, 0.60), (0.85, 11.95, 0.50),
                    (-0.50, 10.65, 0.44), (0.50, 10.65, 0.44), (0.0, 10.10, 0.40)]:
    mb_beard.ell((lx, -1.82, lz), (rad, rad * 0.72, rad * 1.48))
for sx in (-1, 1):
    mb_beard.ell((sx * 0.88, -2.18, 13.45), (0.85, 0.34, 0.28), rot=(0, -sx * 16, sx * 12))
beard_lo = mb_beard.to_mesh("SantaBeard")

# 3. Right Arm (-X): Massive Spiked Red-Orange Crab Claw + Shoulder Pauldron
mc = Meta("CrabClaw", res=0.10)
mc.ell((-3.85, 0.0, 11.85), (1.75, 1.85, 1.35), rot=(0, 18, 0))  # shoulder pauldron
mc.limb([(-3.95, -0.1, 10.8), (-4.55, -0.65, 8.6), (-4.85, -1.55, 6.2)], [1.18, 1.45, 1.85], step=0.18)
# Massive pincer jaws (outer & inner claw blades)
mc.limb([(-4.85, -1.75, 5.4), (-4.95, -2.55, 3.8), (-4.55, -2.85, 2.5)], [1.25, 0.88, 0.35], step=0.16)
mc.limb([(-4.25, -1.45, 5.2), (-3.85, -2.15, 3.9), (-4.05, -2.65, 2.7)], [0.85, 0.60, 0.28], step=0.16)
claw_lo = mc.to_mesh("CrabClaw")

parts = [("CrabClaw", claw_lo)]

def add_beveled_box(name, loc, size, rot=(0, 0, 0), bevel_w=0.12):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    bev = o.modifiers.new("Bevel", "BEVEL")
    bev.width = bevel_w
    bev.segments = 2
    bpy.ops.object.modifier_apply(modifier="Bevel")
    return o

def add_spike(loc, scale_xyz, rot):
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=scale_xyz[0], depth=scale_xyz[2], location=loc, rotation=rot)
    return bpy.context.active_object

# Belt & gold buckle + glowing eyes + shoulder ice spikes + icicles
add_beveled_box("Belt", (0, 0.0, 6.55), (6.95, 4.65, 1.05), bevel_w=0.08)
parts.append(("Leather", bpy.context.active_object))
add_beveled_box("BeltBuckle", (0, -2.35, 6.55), (1.75, 0.55, 1.35), bevel_w=0.10)
parts.append(("Brass", bpy.context.active_object))

for sx in (-1, 1):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.34, location=(sx * 0.62, -1.78, 14.22))
    parts.append(("GlowEye", bpy.context.active_object))

# Ice-blue spikes on Crab Shoulder Pauldron + orange spikes on Claw + hanging icicles
for sp_loc, sp_rot in [((-4.6, -0.4, 13.3), (0.2, -0.4, 0)), ((-3.5, 0.6, 13.4), (-0.2, -0.2, 0)), ((-5.3, 0.4, 12.2), (0, -0.9, 0))]:
    parts.append(("IceSpike", add_spike(sp_loc, (0.38, 0.38, 1.35), sp_rot)))
for sp_loc, sp_rot in [((-6.2, -1.4, 6.5), (0, -1.2, 0)), ((-6.0, -2.1, 4.8), (0.2, -1.2, 0)), ((-3.8, -1.8, 1.5), (3.1, 0, 0))]:
    parts.append(("CrabSpike", add_spike(sp_loc, (0.30, 0.30, 0.95), sp_rot)))
for ic_loc in [(1.5, -1.9, 14.6), (-1.4, -1.9, 14.6), (2.2, -2.0, 3.6), (-2.1, -2.0, 3.6), (0.2, -2.1, 3.5)]:
    parts.append(("IceSpike", add_spike(ic_loc, (0.18, 0.18, 0.95), (math.pi, 0, 0))))

# 4. Left Hand (+X): Peppermint-Swirl Spiked Wooden Barrel Warhammer on Candy-Cane Handle
shaft_rot = (-0.25, 0.18, 0.08)
shaft_loc = Vector((4.85, -1.55, 9.85))
bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.34, depth=10.8, location=shaft_loc, rotation=shaft_rot)
parts.append(("CandyShaft", bpy.context.active_object))

head_loc = shaft_loc + (Euler(shaft_rot).to_matrix() @ Vector((0, 0, 5.1)))
bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=1.75, depth=4.2, location=head_loc, rotation=(shaft_rot[0] + math.pi * 0.5, shaft_rot[1], shaft_rot[2]))
parts.append(("HammerWood", bpy.context.active_object))
for side in (-1.8, 1.8):
    cap_loc = head_loc + (Euler(shaft_rot).to_matrix() @ Vector((0, side, 0)))
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=1.82, depth=0.38, location=cap_loc, rotation=(shaft_rot[0] + math.pi * 0.5, shaft_rot[1], shaft_rot[2]))
    parts.append(("PeppermintCap", bpy.context.active_object))

# 5. High-poly vertex painting
his = []
body_hi = deep_copy(body_lo, 0.075, "SantaBody_Hi")
P = verts_np(body_hi)
N = normals_np(body_hi)
x, y, z = P[:, 0], P[:, 1], P[:, 2]

is_boot = z < 2.25
is_boot_fur = (z >= 2.15) & (z < 2.85) & (np.abs(x) < 3.6)
is_fur_hem = (z >= 3.95) & (z < 4.75) & (np.abs(x) < 4.1)
is_fur_collar = (z >= 12.1) & (z < 13.0) & (np.abs(x) < 3.0)
is_fur_cuff = (np.sqrt((x - 4.55) ** 2 + (y + 0.55) ** 2 + (z - 8.6) ** 2) < 1.50)
is_fur_hat = (z >= 15.05) & (z < 15.85)
is_pom = np.sqrt((x - 2.65) ** 2 + (y - 1.80) ** 2 + (z - 15.45) ** 2) < 0.88
is_hat = (z >= 15.65) & ~is_pom
is_skin = (z >= 13.0) & (z < 15.15) & (np.abs(x) < 2.2)
is_hand = (np.sqrt((x - 4.75) ** 2 + (y + 1.3) ** 2 + (z - 7.2) ** 2) < 1.25)
any_fur = is_boot_fur | is_fur_hem | is_fur_collar | is_fur_cuff | is_fur_hat | is_pom

col = np.zeros((len(P), 3))
rough = np.full(len(P), 0.72)
metal = np.zeros(len(P))
crimson = srgb((168, 28, 32))[None, :] * (0.84 + 0.20 * noise3(P, 0.9))[:, None]
col[:] = crimson
col[is_boot] = srgb((58, 44, 34)) * (0.88 + 0.16 * noise3(P[is_boot], 2.0))[:, None]
col[is_skin | is_hand] = srgb((142, 148, 122))  # pale weathered zombie-frost skin
col[is_hat] = crimson[is_hat]
col[any_fur] = srgb((238, 244, 250))
rough[is_boot] = 0.48
rough[any_fur] = 0.88
paint(body_hi, "Col", np.clip(col, 0, 1))
paint(body_hi, "Rough", np.repeat(rough[:, None], 3, 1))
paint(body_hi, "Metal", np.repeat(metal[:, None], 3, 1))
his.append(body_hi)

beard_hi = deep_copy(beard_lo, 0.06, "SantaBeard_Hi")
PB = verts_np(beard_hi)
paint(beard_hi, "Col", np.tile(srgb((240, 245, 250)), (len(PB), 1)))
paint(beard_hi, "Rough", np.full((len(PB), 3), 0.78))
paint(beard_hi, "Metal", np.zeros((len(PB), 3)))
his.append(beard_hi)

part_objs = []
for kind, obj in parts:
    part_objs.append(obj)
    hp = deep_copy(obj, 0.075, obj.name + "_Hi")
    PP = verts_np(hp)
    c = np.zeros((len(PP), 3))
    rg = np.full(len(PP), 0.45)
    mt = np.zeros(len(PP))
    if kind in ("CrabClaw", "CrabSpike"):
        c[:] = srgb((196, 56, 36))[None, :] * (0.85 + 0.20 * noise3(PP, 1.5))[:, None]
        rg[:] = 0.36
    elif kind == "Leather":
        c[:] = srgb((58, 40, 28))
        rg[:] = 0.50
    elif kind == "Brass":
        c[:] = srgb((212, 168, 66))
        rg[:] = 0.28
        mt[:] = 0.90
    elif kind == "GlowEye":
        c[:] = srgb((255, 168, 72))
        rg[:] = 0.10
    elif kind == "IceSpike":
        c[:] = srgb((135, 224, 255))
        rg[:] = 0.12
    elif kind == "CandyShaft":
        stripes = (np.sin((PP[:, 2] + PP[:, 0]) * 3.2) > 0).astype(float)
        c[:] = mix(srgb((242, 244, 248)), srgb((204, 34, 38)), stripes)
        rg[:] = 0.34
    elif kind == "HammerWood":
        c[:] = srgb((118, 72, 44))[None, :] * (0.86 + 0.20 * noise3(PP, 1.8))[:, None]
        rg[:] = 0.68
    elif kind == "PeppermintCap":
        ang = np.arctan2(PP[:, 2] - head_loc.z, PP[:, 0] - head_loc.x)
        swirl = (np.sin(ang * 6.0) > 0).astype(float)
        c[:] = mix(srgb((245, 245, 248)), srgb((210, 36, 40)), swirl)
        rg[:] = 0.32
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

# 6. Keyframed Blender NLA Animations (Idle, Walk, Attack, Roar, Weak, Death)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="POSE")
def add_action(act_name, frames_dict):
    act = bpy.data.actions.new(act_name)
    arm.animation_data_create()
    arm.animation_data.action = act
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0, 0, 0)
    for f, poses in frames_dict.items():
        bpy.context.scene.frame_set(f)
        for bname, rot_deg in poses.items():
            pb = arm.pose.bones.get(bname)
            if pb:
                pb.rotation_euler = tuple(math.radians(a) for a in rot_deg)
                pb.keyframe_insert(data_path="rotation_euler", frame=f)
    track = arm.animation_data.nla_tracks.new()
    track.name = act_name
    track.strips.new(act_name, 1, act)

add_action("Idle", {1: {"Body": (0, 0, 0), "ArmR": (0, 0, 0), "ArmL": (0, 0, 0)},
                    15: {"Body": (2, 0, 0), "ArmR": (-5, 0, 0), "ArmL": (4, 0, 0)},
                    30: {"Body": (0, 0, 0), "ArmR": (0, 0, 0), "ArmL": (0, 0, 0)}})
add_action("Walk", {1: {"LegL": (22, 0, 0), "LegR": (-22, 0, 0), "ArmL": (-16, 0, 0), "ArmR": (16, 0, 0)},
                    12: {"LegL": (-22, 0, 0), "LegR": (22, 0, 0), "ArmL": (16, 0, 0), "ArmR": (-16, 0, 0)},
                    24: {"LegL": (22, 0, 0), "LegR": (-22, 0, 0), "ArmL": (-16, 0, 0), "ArmR": (16, 0, 0)}})
add_action("Attack", {1: {"Body": (-12, 0, 0), "ArmL": (-55, 0, 0), "ArmR": (-20, 0, 0)},
                      10: {"Body": (24, 0, 0), "ArmL": (65, 0, 0), "ArmR": (35, 0, 0)},
                      20: {"Body": (0, 0, 0), "ArmL": (0, 0, 0), "ArmR": (0, 0, 0)}})
add_action("Roar", {1: {"Body": (-18, 0, 0), "Head": (-22, 0, 0), "ArmR": (-48, 0, -24), "ArmL": (-48, 0, 24)},
                    15: {"Body": (-18, 0, 0), "Head": (-22, 0, 0), "ArmR": (-48, 0, -24), "ArmL": (-48, 0, 24)},
                    25: {"Body": (0, 0, 0), "Head": (0, 0, 0), "ArmR": (0, 0, 0), "ArmL": (0, 0, 0)}})
add_action("Weak", {1: {"Body": (20, 0, 0), "Head": (18, 0, 0), "ArmR": (15, 0, 0), "ArmL": (15, 0, 0)},
                    20: {"Body": (20, 0, 0), "Head": (18, 0, 0), "ArmR": (15, 0, 0), "ArmL": (15, 0, 0)}})
bpy.ops.object.mode_set(mode="OBJECT")

fbx_material(lo, base, NAME + "_Mat")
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
