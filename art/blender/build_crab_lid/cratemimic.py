# Crate mimic (a/blender-2, 2026-12-12): the night raider that hides as a crate/plank. Boss: enemies look "rough
# compared to something made in Blender". A clean wooden crate with a plank lid that is its mouth (Lid bone), white
# teeth, a pink tongue (Tongue1-3), big glowing yellow eyes in the dark gap and four stubby purple crab legs.
# Same rig layout as Big Lid (BoneRig profile "BigLid" works on it): Root, Body, Lid, Tongue1-3, Leg_FL/FR/BL/BR.
# Run: blender --background --factory-startup --python cratemimic.py -- <repo>
import sys, os, math, json
sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Vector
import rlib as R

args = sys.argv[sys.argv.index("--") + 1:]
NAME, REPO = "CrateMimic", args[0]
OUT = f"{REPO}/art/blender"
THUMB = f"{OUT}/thumbs/{NAME}.png"

R.reset()
A = R.Atlas(512, 8)
A.add('wood', '#C98A4B', R.p_wood('#9A5E2C', '#6B3C18'))
A.add('wood_d', '#8E5428')
A.add('metal', '#6E7FA8', R.p_shine('#B8C6E8'))
A.add('nail', '#3B3F55')
A.add('dark', '#2A1240')
A.add('tooth', '#FFF8E6')
A.add('tongue', '#FF6FA0')
A.add('tongue_d', '#E04A82')
A.add('eye', '#FFE14A', R.p_glow('#FFFFC8'))
A.add('pupil', '#5A1A7A')
A.add('skin', '#9B5BE0')
A.add('toe', '#F3E6FF')
A.add('white', '#FFFFFF')
A.add('rope', '#E8C98A', R.p_wood('#C9A766', '#B08A4A'))
R.ATLAS = A
img = A.save(f"{R.UPLOAD}/{NAME}.png")
mat = R.material(f"M_{NAME}", img)

W, D = 2.2, 2.0         # half width / half depth of the crate
Z0, Z1 = 1.3, 4.6       # crate bottom / top (lid hinge height)
LT = 5.3                # lid top
B = 'Body'

# ---------------------------------------------------------- crate (planks + metal corners + rope band)
R.part('box', 'wood', B, loc=(0, 0, (Z0 + Z1) / 2), size=(2 * W, 2 * D, Z1 - Z0), bevel=0.1, uv='box', inset=0.03)
for x in (-W, W):
    for y in (-D, D):
        R.part('box', 'metal', B, loc=(x, y, (Z0 + Z1) / 2), size=(0.5, 0.5, Z1 - Z0 + 0.06), bevel=0.08, uv='z')
# cross planks on the front and sides (classic crate X brace)
for (cy, sx) in ((-D - 0.08, 1), (-D - 0.08, -1)):
    a = math.degrees(math.atan2(Z1 - Z0 - 0.6, 2 * W - 0.8))
    R.part('box', 'wood_d', B, loc=(0, cy, (Z0 + Z1) / 2 - 0.25), size=(2 * W * 1.08, 0.16, 0.42), rot=(0, sx * a, 0),
           bevel=0.05, uv='y')
for x in (-W - 0.08, W + 0.08):
    R.part('box', 'wood_d', B, loc=(x, 0, (Z0 + Z1) / 2 - 0.25), size=(0.16, 2 * D * 0.92, 0.42), bevel=0.05, uv='x')
# nails
for x in (-W + 0.55, W - 0.55):
    for z in (Z0 + 0.4, Z1 - 0.9):
        R.ball((x, -D - 0.16, z), (0.09, 0.05, 0.09), 'nail', B, seg=8, rings=4)
# rope band round the middle
R.part('box', 'rope', B, loc=(0, 0, Z0 + 0.55), size=(2 * W + 0.12, 2 * D + 0.12, 0.28), bevel=0.1, uv='y')
# dark mouth gap + bottom teeth on the front rim
R.part('box', 'dark', B, loc=(0, 0, Z1 - 0.25), size=(2 * W - 0.7, 2 * D - 0.7, 0.54), bevel=0.05)
for i in range(5):
    x = -1.6 + i * 0.8
    R.limb((x, -D + 0.45, Z1 - 0.05), (x, -D + 0.5, Z1 + 0.32), 0.2, 0.02, 'tooth', B, seg=10)

# ---------------------------------------------------------- eyes in the dark gap (Body)
for sx in (-1, 1):
    ec = Vector((0.95 * sx, -1.05, Z1 + 0.12))
    R.ball(ec, (0.5, 0.42, 0.46), 'eye', B, seg=20, rings=12, uv='y', inset=0.02)
    R.ball(ec + Vector((-0.05 * sx, -0.36, -0.04)), (0.15, 0.09, 0.22), 'pupil', B, seg=14, rings=8)
    R.ball(ec + Vector((-0.12 * sx, -0.43, 0.09)), 0.055, 'white', B, seg=8, rings=6)

# ---------------------------------------------------------- lid: three planks, nailed, teeth underneath
L = 'Lid'
for i, y in enumerate((-D * 2 / 3, 0, D * 2 / 3)):
    R.part('box', 'wood', L, loc=(0, y, (Z1 + LT) / 2), size=(2 * W + 0.3, 2 * D / 3 - 0.06, LT - Z1),
           bevel=0.08, uv='box', inset=0.03)
for x in (-W + 0.15, W - 0.15):
    R.part('box', 'wood_d', L, loc=(x, 0, LT + 0.06), size=(0.36, 2 * D + 0.1, 0.16), bevel=0.04, uv='z')
    for y in (-D + 0.3, D - 0.3):
        R.ball((x, y, LT + 0.16), (0.08, 0.08, 0.05), 'nail', L, seg=8, rings=4)
R.part('box', 'dark', L, loc=(0, 0, Z1 + 0.05), size=(2 * W - 0.7, 2 * D - 0.7, 0.16), bevel=0.04)
for i in range(4):
    x = -1.2 + i * 0.8
    R.limb((x, -D + 0.45, Z1 + 0.08), (x, -D + 0.5, Z1 - 0.36), 0.22, 0.02, 'tooth', L, seg=10)

# ---------------------------------------------------------- tongue (3-bone chain)
tongue_pts = [Vector((0, 1.0, Z1 + 0.05)), Vector((0, 0.2, Z1 + 0.15)), Vector((0, -0.6, Z1 + 0.15)),
              Vector((0, -1.5, Z1 + 0.1))]


def tongue_w(co):
    y = co.y
    mids = [(tongue_pts[i].y + tongue_pts[i + 1].y) / 2 for i in range(3)]
    ws = {}
    for i, m in enumerate(mids):
        ws[f'Tongue{i + 1}'] = max(0.0, 1.0 - abs(y - m) / 0.8)
    if y > mids[0]:
        ws = {'Tongue1': 1.0}
    if y < mids[2]:
        ws = {'Tongue3': 1.0}
    s = sum(ws.values()) or 1
    return {k: v / s for k, v in ws.items()}


tc = Vector((0, -0.25, Z1 + 0.12))
R.part('sphere', 'tongue', None, size=(0.62, 1.3, 0.16), loc=tc, seg=18, rings=14, weights=tongue_w)
R.part('box', 'tongue_d', None, size=(0.06, 2.0, 0.05), loc=tc + Vector((0, -0.05, 0.13)), weights=tongue_w)

# ---------------------------------------------------------- four stubby purple legs
bones = [dict(name='Root', parent=None, head=(0, 0, 0), tail=(0, 0, 1.0), role='ground pivot'),
         dict(name='Body', parent='Root', head=(0, 0, Z0), tail=(0, 0, Z1), role='crate, eyes, lower teeth'),
         dict(name='Lid', parent='Body', head=(0, D, Z1), tail=(0, -D, Z1),
              role='plank lid hinged on the back top edge (its mouth); open = rotate local X'),]
for i in range(3):
    bones.append(dict(name=f'Tongue{i + 1}', parent='Body' if i == 0 else f'Tongue{i}',
                      head=tuple(tongue_pts[i]), tail=tuple(tongue_pts[i + 1]), role='tongue chain'))
for nm, sx, sy in (('FL', 1, -1), ('FR', -1, -1), ('BL', 1, 1), ('BR', -1, 1)):
    top = Vector((1.55 * sx, 1.3 * sy, Z0 + 0.25))
    knee = Vector((2.25 * sx, 1.55 * sy, Z0 - 0.15))
    foot = Vector((2.35 * sx, 1.6 * sy, 0.3))
    bn = f'Leg_{nm}'
    R.limb(top, knee, 0.42, 0.34, 'skin', bn, seg=14)
    R.limb(knee, foot, 0.34, 0.3, 'skin', bn, seg=14)
    R.ball(foot + Vector((0, -0.1, -0.05)), (0.5, 0.58, 0.3), 'skin', bn, seg=14, rings=8)
    for dx in (-0.25, 0, 0.25):
        R.ball(foot + Vector((dx, -0.6, -0.1)), (0.13, 0.13, 0.12), 'toe', bn, seg=10, rings=6)
    bones.append(dict(name=bn, parent='Body', head=tuple(top), tail=tuple(Vector((foot.x, foot.y, 0.0))),
                      role='stubby leg; step = rotate local X'))
meshes = R.join_groups(NAME, mat)
body = meshes['main']
body.name = body.data.name = NAME

arm = R.armature(f"{NAME}Rig", bones)
f = R.normalize(arm, [body], 2, 4.0)
R.bind(arm, [body])

pb = arm.pose.bones
for b in pb:
    b.rotation_mode = 'XYZ'
pb['Lid'].rotation_euler.x = math.radians(35)
pb['Tongue2'].rotation_euler.x = math.radians(-20)
pb['Tongue3'].rotation_euler.x = math.radians(-30)
pb['Leg_FL'].rotation_euler.x = math.radians(20)
bpy.context.view_layer.update()
R.render(THUMB, [body])
R.rest_pose(arm)
bpy.context.view_layer.update()
R.render(THUMB.replace(".png", "_shut.png"), [body], view=(0.6, -1.0, 0.45))
R.rest_pose(arm)
bpy.context.view_layer.update()

roles = {b['name']: b['role'] for b in bones}
mn, mx = R.bbox([body])
manifest = {
    "name": NAME,
    "size_studs": {"width_x": round(mx.x - mn.x, 2), "height_y": round(mx.z - mn.z, 2), "depth_z": round(mx.y - mn.y, 2)},
    "axes": "Roblox axes: X right, Y up, front faces -Z; origin = ground under the crate centre.",
    "bones": R.bone_manifest(arm, roles),
    "meshes": [{"name": NAME, "tris": R.tris(body), "skinned": True}],
    "tris": R.tris(body),
    "texture": f"{NAME}.png (512 colour atlas: painted planks, metal corners, rope, glowing eyes)",
    "notes": "Same bone names as Big Lid: BoneRig profile 'BigLid' (Jaw = Lid, Sway = Tongue, Legs = Leg_*) drives it.",
}
R.export(NAME, arm, [body], blend_dir=OUT)
with open(f"{OUT}/{NAME}.json", "w") as fh:
    json.dump(manifest, fh, indent=1)
print("RESULT", json.dumps({"tris": manifest["tris"], "size": manifest["size_studs"], "scale": f}))
