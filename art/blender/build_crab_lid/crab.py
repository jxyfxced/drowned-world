import sys, os, math, json
sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Vector
import rlib as R

args = sys.argv[sys.argv.index("--") + 1:]
NAME, REPO = args[0], args[1]
BOSS = NAME == "Shellback"
OUT_BLEND = f"{REPO}/art/blender"
THUMB = f"{OUT_BLEND}/{NAME}_thumb.png"

R.reset()
A = R.Atlas(512, 8)
if BOSS:
    A.add('shell', '#F07A22', R.p_spots('#FFC27A', 10, 4, .06, .12))
    A.add('shell2', '#F59A3A')
    A.add('claw', '#E8571E')
else:
    A.add('shell', '#EE4A2E', R.p_spots('#FF8A5B', 8, 2, .05, .1))
    A.add('shell2', '#F7713F')
    A.add('claw', '#E23B28')
A.add('belly', '#FFE2B0')
A.add('white', '#FFFFFF')
A.add('pupil', '#1C1A33')
A.add('tip', '#6B1E1A')
A.add('mouth', '#4A1530')
A.add('tooth', '#FFF8E6')
A.add('brow', '#5A1E14')
A.add('barnacle', '#E6D9BC')
A.add('barncap', '#9C8466')
A.add('weed', '#43B04A')
A.add('iron', '#3E4C63', R.p_rust('#B4652E'))
A.add('lens', '#FFF3B0', R.p_glow('#FFFFFF'))
A.add('stalk', '#F2A65A')
R.ATLAS = A
if BOSS:  # boss gets rounder limbs (more segments)
    R.limb.__defaults__ = (16,)
    R.ball.__defaults__ = (22, 11)
img = A.save(f"{R.UPLOAD}/{NAME}.png")
mat = R.material(f"M_{NAME}", img)

BODY = 'Body' if not BOSS else 'Body'
G_BODY = 'main' if not BOSS else 'Body'
G_LIMB = 'main' if not BOSS else 'Limbs'

# ---------------------------------------------------------- body
sr = (0.84, 0.68, 0.46) if BOSS else (0.82, 0.66, 0.44)
sc = (0, 0, 0.84)
R.ball(sc, sr, 'shell', 'Body', seg=40 if BOSS else 32, rings=20 if BOSS else 16, uv='z', group=G_BODY)
R.ball((0, 0, 0.68), (sr[0] * .92, sr[1] * .9, 0.3), 'belly', 'Body', seg=28, rings=12, group=G_BODY)
# shell rim lip: flattened ring of lighter shell
R.ball((0, 0.02, 0.74), (sr[0] * 1.02, sr[1] * 1.0, 0.16), 'shell2', 'Body', seg=32, rings=10, group=G_BODY)
# three friendly bumps on top
for x, y in ((-0.28, -0.12), (0.28, -0.12), (0, 0.18)):
    R.ball((x, y, sc[2] + sr[2] * 0.93), (0.14, 0.12, 0.08), 'shell2', 'Body', seg=12, rings=6, group=G_BODY)


def shell_point(u, v):
    """point on top shell ellipsoid; u=angle around, v=elevation 0..1"""
    el = math.radians(20 + 60 * v)
    p = Vector((sr[0] * math.cos(el) * math.cos(u), sr[1] * math.cos(el) * math.sin(u), sr[2] * math.sin(el)))
    n = Vector((p.x / sr[0] ** 2, p.y / sr[1] ** 2, p.z / sr[2] ** 2)).normalized()
    return Vector(sc) + p, n


if BOSS:
    import random
    rnd = random.Random(7)
    spots = [(rnd.uniform(0, math.pi * 2), rnd.uniform(0.0, 0.9)) for _ in range(160)]
    placed = []
    for u, v in spots:
        if len(placed) >= 26:
            break
        p, n = shell_point(u, v)
        if p.y < -0.35:  # keep the face clear
            continue
        if any((p - q).length < 0.24 for q in placed):
            continue
        placed.append(p)
        r = rnd.uniform(0.08, 0.14)
        R.limb(p - n * 0.02, p + n * r * 0.9, r, r * 0.62, 'barnacle', 'Body', seg=10, group=G_BODY)
        R.part('sphere', 'barncap', 'Body', size=(r * 0.56, r * 0.56, r * 0.1), seg=10, rings=5,
               matrix=__import__('mathutils').Matrix.Translation(p + n * r * 0.9) @ n.to_track_quat('Z', 'Y').to_matrix().to_4x4(),
               group=G_BODY)
    # seaweed strands hanging off the back rim
    for u, ln in ((math.radians(60), .35), (math.radians(100), .45), (math.radians(125), .3), (math.radians(80), .28)):
        p, n = shell_point(u, 0.0)
        R.limb(p + Vector((0, 0, 0.05)), p + Vector((0, 0.05, -ln)), 0.045, 0.012, 'weed', 'Body', seg=8,
               group=G_BODY)

# ---------------------------------------------------------- face
if BOSS:
    # mouth: dark slot, upper teeth (Body), hinged lower jaw plate with teeth (Mouth)
    R.ball((0, -0.645, 0.64), (0.27, 0.08, 0.1), 'mouth', 'Body', seg=20, rings=10, group=G_BODY)
    for x in (-0.15, 0, 0.15):
        R.limb((x, -0.69, 0.66), (x, -0.72, 0.57), 0.04, 0.005, 'tooth', 'Body', seg=8, group=G_BODY)
    R.ball((0, -0.64, 0.55), (0.3, 0.13, 0.065), 'shell2', 'Mouth', seg=20, rings=8, group=G_BODY)
    for x in (-0.2, -0.07, 0.07, 0.2):
        R.limb((x, -0.72, 0.55), (x, -0.75, 0.63), 0.035, 0.005, 'tooth', 'Mouth', seg=8, group=G_BODY)
else:
    R.ball((0, -0.635, 0.71), (0.2, 0.05, 0.07), 'mouth', 'Body', seg=16, rings=8, group=G_BODY)
    R.limb((0.09, -0.675, 0.70), (0.09, -0.685, 0.63), 0.03, 0.004, 'tooth', 'Body', seg=8, group=G_BODY)

for side, sx in (('L', 1), ('R', -1)):
    bone = f'EyeStalk_{side}'
    base = Vector((0.26 * sx, -0.4, 1.12))
    top = Vector((0.34 * sx, -0.5, 1.46))
    R.limb(base, top, 0.085 if BOSS else 0.07, 0.065 if BOSS else 0.055, 'stalk' if BOSS else 'shell2', bone,
           seg=12, group=G_BODY)
    ec = top + Vector((0, -0.02, 0.06))
    if BOSS:
        # floodlight: iron lamp housing facing forward + glowing lens
        R.part('cyl', 'iron', bone, loc=ec, size=(0.2, 0.2, 0.26), rot=(90, 0, 0), seg=20, uv='box',
               inset=0.05, group=G_BODY)
        R.part('cyl', 'iron', bone, loc=ec + Vector((0, -0.13, 0)), size=(0.225, 0.225, 0.05), rot=(90, 0, 0),
               seg=20, group=G_BODY)
        R.part('cyl', 'lens', bone, loc=ec + Vector((0, -0.145, 0)), size=(0.175, 0.175, 0.04), rot=(90, 0, 0),
               seg=20, uv='y', inset=0.02, group=G_BODY)
        # visor brow (angry-friendly)
        R.part('box', 'brow', bone, loc=ec + Vector((0, -0.08, 0.24)), size=(0.36, 0.14, 0.06),
               rot=(15, -18 * sx, 0), bevel=0.02, group=G_BODY)
    else:
        R.ball(ec, 0.2, 'white', bone, seg=20, rings=12, group=G_BODY)
        R.ball(ec + Vector((-0.02 * sx, -0.165, -0.01)), (0.11, 0.06, 0.125), 'pupil', bone, seg=16, rings=8,
               group=G_BODY)
        R.ball(ec + Vector((0.02 * sx, -0.215, 0.04)), 0.035, 'white', bone, seg=8, rings=6, group=G_BODY)
        R.part('box', 'brow', bone, loc=ec + Vector((0, -0.07, 0.205)), size=(0.26, 0.08, 0.07),
               rot=(0, -22 * sx, 0), bevel=0.02, group=G_BODY)

# ---------------------------------------------------------- claws
bones = [dict(name='Root', parent=None, head=(0, 0, 0), tail=(0, 0, 0.3), role='ground pivot, move/turn whole crab'),
         dict(name='Body', parent='Root', head=(0, 0, 0.7), tail=(0, 0, 1.1), role='shell + face; bob/tilt')]


def claw(side, sx, k):
    """k = size multiplier about the shoulder"""
    sh = Vector((0.58 * sx, -0.38, 0.78))
    # local offsets from shoulder, scaled by k
    def L(x, y, z):
        return sh + Vector((x * sx, y, z)) * k
    up, pin = f'Claw_{side}_Upper', f'Claw_{side}_Pincer'
    elbow = L(0.32, -0.32, 0.1)
    palm = L(0.42, -0.66, 0.12)
    R.ball(sh, 0.12 * k, 'claw', up, seg=12, rings=6, group=G_LIMB)
    R.limb(sh, elbow, 0.11 * k, 0.1 * k, 'claw', up, group=G_LIMB)
    R.ball(elbow, 0.12 * k, 'claw', up, seg=12, rings=6, group=G_LIMB)
    R.limb(elbow, palm, 0.11 * k, 0.15 * k, 'claw', up, group=G_LIMB)
    R.ball(palm, (0.27 * k, 0.33 * k, 0.24 * k), 'claw', up, seg=20, rings=10, group=G_LIMB)
    if BOSS:  # knobbly claw shell
        for dx, dy in ((0.0, -0.12), (0.1, 0.05), (-0.1, 0.06), (0.0, 0.2)):
            R.ball(palm + Vector((dx * k * sx, dy * k, 0.2 * k)), 0.07 * k, 'shell2', up, seg=12, rings=6,
                   group=G_LIMB)
    # fixed lower finger
    f0, f1 = L(0.44, -0.86, 0.04), L(0.42, -1.18, 0.15)
    R.limb(f0, f1, 0.12 * k, 0.05 * k, 'claw', up, group=G_LIMB)
    R.limb(f1, f1 + (f1 - f0).normalized() * 0.08 * k, 0.05 * k, 0.01 * k, 'tip', up, seg=8, group=G_LIMB)
    # moving upper pincer (dactyl) hinged at top of palm
    h0, h1 = L(0.42, -0.84, 0.3), L(0.42, -1.18, 0.21)
    R.ball(h0, 0.11 * k, 'claw', pin, seg=12, rings=6, group=G_LIMB)
    R.limb(h0, h1, 0.11 * k, 0.045 * k, 'claw', pin, group=G_LIMB)
    R.limb(h1, h1 + (h1 - h0).normalized() * 0.08 * k, 0.045 * k, 0.01 * k, 'tip', pin, seg=8, group=G_LIMB)
    bones.append(dict(name=up, parent='Body', head=tuple(sh), tail=tuple(palm),
                      role='whole arm + palm + fixed finger; swing/raise claw'))
    bones.append(dict(name=pin, parent=up, head=tuple(h0), tail=tuple(h1),
                      role='moving finger; open = rotate about local X (+ opens up), 0-40 deg'))


if BOSS:
    claw('L', 1, 1.0)
    claw('R', -1, 1.55)
else:
    claw('L', 1, 1.0)
    claw('R', -1, 1.0)

# ---------------------------------------------------------- legs
legs = [(1, -0.12, -0.42), (2, 0.16, 0.12), (3, 0.42, 0.62)]
for side, sx in (('L', 1), ('R', -1)):
    for i, hy, fy in legs:
        hip = Vector((0.66 * sx, hy, 0.74))
        knee = Vector((1.12 * sx, (hy + fy) / 2 - 0.02, 1.02))
        foot = Vector((1.5 * sx, fy, 0.0))
        u, l = f'Leg_{side}{i}_Upper', f'Leg_{side}{i}_Lower'
        R.limb(hip, knee, 0.12, 0.1, 'shell2', u, group=G_LIMB)
        R.ball(knee, 0.115, 'claw', u, seg=12, rings=6, group=G_LIMB)
        if BOSS:  # little spike on each upper leg
            mid = hip.lerp(knee, 0.55)
            R.limb(mid, mid + Vector((0.03 * sx, 0, 0.16)), 0.05, 0.005, 'tip', u, seg=10, group=G_LIMB)
        R.limb(knee, foot.lerp(knee, 0.2), 0.1, 0.065, 'shell2', l, group=G_LIMB)
        R.limb(foot.lerp(knee, 0.2), foot, 0.065, 0.015, 'tip', l, seg=10, group=G_LIMB)
        bones.append(dict(name=u, parent='Body', head=tuple(hip), tail=tuple(knee), role='leg upper; lift = rotate local X'))
        bones.append(dict(name=l, parent=u, head=tuple(knee), tail=tuple(foot), role='leg lower to foot tip'))

for side, sx in (('L', 1), ('R', -1)):
    bones.append(dict(name=f'EyeStalk_{side}', parent='Body', head=(0.26 * sx, -0.4, 1.12),
                      tail=(0.34 * sx, -0.5, 1.46), role='eye stalk + ' + ('floodlight lamp (lens faces -Z)' if BOSS else 'eye + brow')))
if BOSS:
    bones.append(dict(name='Mouth', parent='Body', head=(0, -0.5, 0.56), tail=(0, -0.75, 0.56),
                      role='lower jaw with teeth; open = rotate local X'))

meshes = R.join_groups(NAME + ("_" if BOSS else ""), mat)
if not BOSS:
    meshes['main'].name = meshes['main'].data.name = NAME
arm = R.armature(f"{NAME}Rig", bones)
mesh_list = list(meshes.values())
f = R.normalize(arm, mesh_list, 0, 70.0 if BOSS else 3.0)
R.bind(arm, mesh_list)

# ---------------------------------------------------------- posed thumbnail (proves bones deform)
pb = arm.pose.bones
for b in pb:
    b.rotation_mode = 'XYZ'
for side in 'LR':
    pb[f'Claw_{side}_Pincer'].rotation_euler.x = math.radians(35)
    pb[f'Claw_{side}_Upper'].rotation_euler.x = math.radians(-12)
pb['EyeStalk_L'].rotation_euler.z = math.radians(10)
pb['Leg_L1_Upper'].rotation_euler.x = math.radians(15)
if BOSS:
    pb['Mouth'].rotation_euler.x = math.radians(25)
bpy.context.view_layer.update()
R.render(THUMB, mesh_list)
R.rest_pose(arm)
bpy.context.view_layer.update()
R.render(THUMB.replace("_thumb", "_front"), mesh_list, view=(0.0, -1.0, 0.35))
if os.environ.get("TOPVIEW"):
    R.render(THUMB.replace("_thumb", "_top"), mesh_list, view=(0.2, -0.5, 1.6))

roles = {b['name']: b['role'] for b in bones}
mn, mx = R.bbox(mesh_list)
manifest = {
    "name": NAME,
    "size_studs": {"width_x": round(mx.x - mn.x, 2), "height_y": round(mx.z - mn.z, 2), "depth_z": round(mx.y - mn.y, 2)},
    "axes": "Roblox axes: X = right of viewer, Y up, character faces -Z. head/tail in studs relative to the model origin "
            "(ground under the body centre). head_blender = same point in Blender (front = -Y, up = Z).",
    "bones": R.bone_manifest(arm, roles),
    "meshes": [{"name": m.name, "tris": R.tris(m), "skinned": True} for m in mesh_list],
    "tris": sum(R.tris(m) for m in mesh_list),
    "texture": f"{NAME}.png (512x512 colour atlas, 8x8 palette cells, painted spots/barnacles/rust/lens glow)",
    "files": {"fbx": f"{R.UPLOAD}/{NAME}.fbx", "png": f"{R.UPLOAD}/{NAME}.png", "blend": f"art/blender/{NAME}.blend"},
    "notes": "",
}
R.export(NAME, arm, mesh_list, blend_dir=OUT_BLEND)
manifest["notes"] = (
    "Hard-shell crab: each part is rigidly weighted to one bone (1 influence per vertex, normalized), like a real "
    "exoskeleton, so joints bend cleanly with no stretching. Bones point along their limb (bone Y), roll so local Z is "
    "up; pose with Bone.Transform rotations about local X (lift/open). Pincers open about local X (positive opens). "
    + ("Floodlight lenses on EyeStalk_L/R: put a SpotLight + Neon glow at each EyeStalk bone tip in code. "
       "Two skinned meshes share one rig (Shellback_Body, Shellback_Limbs); the big claw is Claw_R_Upper/Claw_R_Pincer (the crab's own right, Roblox +X). "
       if BOSS else "") +
    "Import in Studio 3D Importer as a rig; check the imported size matches size_studs (FBX written in studs, "
    "1 Blender unit = 1 stud).")
with open(f"{OUT_BLEND}/{NAME}.json", "w") as fh:
    json.dump(manifest, fh, indent=1)
print("RESULT", json.dumps({"tris": manifest["tris"], "meshes": manifest["meshes"], "size": manifest["size_studs"],
                            "bones": len(manifest["bones"]), "scale": f}))
