import sys, os, math, json
sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Vector, Matrix
import rlib as R

args = sys.argv[sys.argv.index("--") + 1:]
NAME, REPO = "BigLid", args[0]
OUT = f"{REPO}/art/blender"
THUMB = f"{OUT}/{NAME}_thumb.png"

R.reset()
A = R.Atlas(512, 8)
A.add('wood', '#B9733A', R.p_wood('#8A4E22', '#5E3316'))
A.add('wood_d', '#8E5428')
A.add('gold', '#FFC63A', R.p_shine('#FFF0A8'))
A.add('goldf', '#F5B82E')
A.add('dark', '#2A1240')
A.add('tooth', '#FFF8E6')
A.add('tongue', '#FF6FA0')
A.add('tongue_d', '#E04A82')
A.add('eye', '#FFE14A', R.p_glow('#FFFFC8'))
A.add('pupil', '#1C1A33')
A.add('skin', '#8E5BD0')
A.add('toe', '#F3E6FF')
A.add('keyhole', '#B05CFF', R.p_glow('#E9C8FF'))
A.add('white', '#FFFFFF')
R.ATLAS = A
img = A.save(f"{R.UPLOAD}/{NAME}.png")
mat = R.material(f"M_{NAME}", img)

W, D = 4.5, 3.0         # half width / half depth of the box
Z0, Z1 = 1.5, 7.5       # body bottom / top (lid hinge height)
LT = 8.3                # lid box top; dome on top
DOME = 2.6              # dome height
B = 'Body'

# ---------------------------------------------------------- body (wood box + gold trim)
R.part('box', 'wood', B, loc=(0, 0, (Z0 + Z1) / 2), size=(2 * W, 2 * D, Z1 - Z0), bevel=0.12, uv='box', inset=0.03)
for x in (-W, W):
    for y in (-D, D):
        R.part('box', 'gold', B, loc=(x, y, (Z0 + Z1) / 2), size=(0.8, 0.8, Z1 - Z0 + 0.1), bevel=0.1, uv='z')
for z in (Z0 + 0.35, Z1 - 0.35):
    R.part('box', 'gold', B, loc=(0, 0, z), size=(2 * W + 0.16, 2 * D + 0.16, 0.5), bevel=0.06, uv='y')
# rivets on the front corner straps
for x in (-W, W):
    for z in (Z0 + 1.6, (Z0 + Z1) / 2, Z1 - 1.6):
        R.ball((x * 0.93, -D - 0.42, z), (0.14, 0.08, 0.14), 'goldf', B, seg=10, rings=6)
# lock plate (keyhole is a separate rigid mesh)
R.part('box', 'gold', B, loc=(0, -D - 0.12, Z1 - 1.35), size=(1.5, 0.3, 1.9), bevel=0.12, uv='y')
for x in (-0.52, 0.52):
    for z in (Z1 - 0.55, Z1 - 2.15):
        R.ball((x, -D - 0.28, z), (0.09, 0.05, 0.09), 'wood_d', B, seg=8, rings=4)
# dark mouth opening on top of the body + bottom teeth along the front rim
R.part('box', 'dark', B, loc=(0, 0, Z1 - 0.3), size=(2 * W - 1.1, 2 * D - 1.1, 0.64), bevel=0.05)
for i in range(7):
    x = -3.3 + i * 1.1
    R.limb((x, -D + 0.75, Z1 - 0.05), (x, -D + 0.8, Z1 + 0.42), 0.26, 0.02, 'tooth', B, seg=10)

# ---------------------------------------------------------- eyes in the dark gap (Body)
for sx in (-1, 1):
    ec = Vector((1.45 * sx, -1.75, Z1 + 0.45))
    R.ball(ec, (0.7, 0.55, 0.6), 'eye', B, seg=20, rings=12, uv='y', inset=0.02)
    R.ball(ec + Vector((-0.08 * sx, -0.47, -0.05)), (0.2, 0.12, 0.27), 'pupil', B, seg=14, rings=8)
    R.ball(ec + Vector((-0.16 * sx, -0.56, 0.1)), 0.07, 'white', B, seg=8, rings=6)

# ---------------------------------------------------------- lid
L = 'Lid'
R.part('box', 'wood', L, loc=(0, 0, (Z1 + LT) / 2), size=(2 * W, 2 * D, LT - Z1), bevel=0.1, uv='box', inset=0.03)
# dome: half cylinder along X, squashed
R.part('cyl', 'wood', L, loc=(0, 0, LT), size=(DOME, D - 0.06, 2 * W - 0.12), rot=(0, 90, 0), seg=28, uv='box', inset=0.03, clip_below=LT - 0.2)
# hide the lower half of the dome inside the lid box: it's internal; fine (closed solid)
# gold arch bands over the dome + rim band
for x in (-W + 0.35, -1.6, 1.6, W - 0.35):
    R.part('cyl', 'goldf', L, loc=(x, 0, LT), size=(DOME + 0.1, D + 0.1, 0.55), rot=(0, 90, 0), seg=28, clip_below=LT - 0.2)
R.part('box', 'gold', L, loc=(0, 0, (Z1 + LT) / 2), size=(2 * W + 0.16, 2 * D + 0.16, 0.55), bevel=0.06, uv='y')
for x in (-W, W):
    R.part('box', 'gold', L, loc=(x, -D, (Z1 + LT) / 2), size=(0.8, 0.8, LT - Z1 - 0.04), bevel=0.1, uv='z')
    R.part('box', 'gold', L, loc=(x, D, (Z1 + LT) / 2), size=(0.8, 0.8, LT - Z1 - 0.04), bevel=0.1, uv='z')
# hasp: gold tab hanging over the lock plate
R.part('box', 'gold', L, loc=(0, -D - 0.12, Z1 + 0.1), size=(0.9, 0.28, 0.8), bevel=0.1, uv='y')
# lid underside: dark, with top teeth along the front edge
R.part('box', 'dark', L, loc=(0, 0, Z1 + 0.06), size=(2 * W - 1.1, 2 * D - 1.1, 0.2), bevel=0.04)
for i in range(6):
    x = -2.75 + i * 1.1
    R.limb((x, -D + 0.75, Z1 + 0.1), (x, -D + 0.8, Z1 - 0.5), 0.3, 0.02, 'tooth', L, seg=10)

# ---------------------------------------------------------- tongue (3-bone chain, smooth gradient weights)
tongue_pts = [Vector((0, 1.6, Z1 + 0.05)), Vector((0, 0.3, Z1 + 0.2)), Vector((0, -0.9, Z1 + 0.2)),
              Vector((0, -2.2, Z1 + 0.15))]


def tongue_w(co):
    y = co.y
    # bone influence peaks at each segment middle; blend across joints
    mids = [(tongue_pts[i].y + tongue_pts[i + 1].y) / 2 for i in range(3)]
    ws = {}
    for i, m in enumerate(mids):
        ws[f'Tongue{i + 1}'] = max(0.0, 1.0 - abs(y - m) / 1.3)
    if y > mids[0]:
        ws = {'Tongue1': 1.0}
    if y < mids[2]:
        ws = {'Tongue3': 1.0}
    s = sum(ws.values()) or 1
    return {k: v / s for k, v in ws.items()}


tc = Vector((0, -0.3, Z1 + 0.16))
R.part('sphere', 'tongue', None, size=(0.95, 2.0, 0.22), loc=tc, seg=18, rings=18, weights=tongue_w)
# center groove
R.part('box', 'tongue_d', None, size=(0.08, 3.2, 0.06), loc=tc + Vector((0, -0.1, 0.18)), weights=tongue_w)

# ---------------------------------------------------------- stubby legs
bones = [dict(name='Root', parent=None, head=(0, 0, 0), tail=(0, 0, 1.0), role='ground pivot'),
         dict(name='Body', parent='Root', head=(0, 0, Z0), tail=(0, 0, Z1), role='chest box, eyes, lower teeth; hop/squash'),
         dict(name='Lid', parent='Body', head=(0, D, Z1), tail=(0, -D, Z1),
              role='lid hinged on the back top edge; open = rotate about local X by +0..+80 deg (positive lifts the front)')]
for i in range(3):
    bones.append(dict(name=f'Tongue{i + 1}', parent='Body' if i == 0 else f'Tongue{i}',
                      head=tuple(tongue_pts[i]), tail=tuple(tongue_pts[i + 1]),
                      role='tongue chain; curl = rotate local X, wag = local Z'))
for nm, sx, sy in (('FL', 1, -1), ('FR', -1, -1), ('BL', 1, 1), ('BR', -1, 1)):
    top = Vector((3.2 * sx, 1.9 * sy, Z0 + 0.3))
    foot = Vector((3.35 * sx, 1.95 * sy, 0.45))
    bn = f'Leg_{nm}'
    R.limb(top, foot, 0.75, 0.62, 'skin', bn, seg=16)
    R.ball(foot + Vector((0, -0.12, -0.05)), (0.85, 0.95, 0.45), 'skin', bn, seg=16, rings=8)
    for dx in (-0.4, 0, 0.4):
        R.ball(foot + Vector((dx, -0.95, -0.12)), (0.2, 0.2, 0.18), 'toe', bn, seg=10, rings=6)
    bones.append(dict(name=bn, parent='Body', head=tuple(top), tail=tuple(Vector((foot.x, foot.y, 0.0))),
                      role='stubby leg; step = rotate local X'))
meshes = R.join_groups(NAME, mat)
body = meshes['main']
body.name = body.data.name = NAME

# ---------------------------------------------------------- separate Keyhole mesh (glow purple), skinned 100% to Body
# so it follows Body hops/squash without a weld; separate only so Roblox can give it Material Neon
R.ball((0, -D - 0.3, Z1 - 1.05), (0.3, 0.08, 0.3), 'keyhole', 'Body', seg=16, rings=8, uv='y', inset=0.02)
R.limb((0, -D - 0.3, Z1 - 1.1), (0, -D - 0.3, Z1 - 1.85), 0.12, 0.25, 'keyhole', 'Body', seg=12)
km = R.join_groups("", mat)['main']
km.name = km.data.name = "Keyhole"

arm = R.armature(f"{NAME}Rig", bones)
f = R.normalize(arm, [body, km], 2, 12.0)
R.bind(arm, [body, km])

pb = arm.pose.bones
for b in pb:
    b.rotation_mode = 'XYZ'
OPEN_SIGN = float(os.environ.get("OPEN_SIGN", "1"))
pb['Lid'].rotation_euler.x = math.radians(50) * OPEN_SIGN
pb['Tongue1'].rotation_euler.x = math.radians(15)
pb['Tongue2'].rotation_euler.x = math.radians(-20)
pb['Tongue3'].rotation_euler.x = math.radians(-30)
pb['Leg_FL'].rotation_euler.x = math.radians(20)
bpy.context.view_layer.update()
R.render(THUMB, [body, km])
R.rest_pose(arm)
pb['Lid'].rotation_euler.x = math.radians(18) * OPEN_SIGN
bpy.context.view_layer.update()
R.render(THUMB.replace("_thumb", "_front"), [body, km], view=(0.25, -1.0, 0.3))
if os.environ.get("INSIDE"):
    R.rest_pose(arm)
    pb['Lid'].rotation_euler.x = math.radians(80) * OPEN_SIGN
    bpy.context.view_layer.update()
    R.render(THUMB.replace("_thumb", "_open"), [body, km], view=(0.1, -1.0, 0.9), fill=0.8)
R.rest_pose(arm)
bpy.context.view_layer.update()

roles = {b['name']: b['role'] for b in bones}
mn, mx = R.bbox([body, km])
kmn, kmx = R.bbox([km])
kc = (kmn + kmx) / 2
manifest = {
    "name": NAME,
    "size_studs": {"width_x": round(mx.x - mn.x, 2), "height_y": round(mx.z - mn.z, 2), "depth_z": round(mx.y - mn.y, 2)},
    "axes": "Roblox axes: X = right of viewer, Y up, chest front faces -Z. head/tail in studs from the model origin "
            "(ground under the chest centre). head_blender = same point in Blender (front = -Y, up = Z).",
    "bones": R.bone_manifest(arm, roles),
    "meshes": [{"name": NAME, "tris": R.tris(body), "skinned": True},
               {"name": "Keyhole", "tris": R.tris(km), "skinned": True,
                "center_studs": [round(-kc.x, 3), round(kc.z, 3), round(kc.y, 3)],
                "note": "separate mesh skinned 100% to Body (moves with it, no weld needed); set Material Neon or an emissive SurfaceAppearance"}],
    "tris": R.tris(body) + R.tris(km),
    "texture": f"{NAME}.png (512x512 colour atlas: painted wood planks, shiny gold, glowing eye + keyhole cells)",
    "files": {"fbx": f"{R.UPLOAD}/{NAME}.fbx", "png": f"{R.UPLOAD}/{NAME}.png", "blend": f"art/blender/{NAME}.blend"},
    "notes": ("Lid bone sits on the back top edge and points to the front edge; opening is a rotation about the bone's "
              f"local X axis, {'negative' if OPEN_SIGN < 0 else 'positive'} values lift the front (0 = shut, 80 deg = wide open; "
              "about 15-18 deg shows the glowing eyes in the dark gap). Lid, hasp, lid gold bands and top teeth are "
              "rigid on Lid; box, gold trim, lock plate, eyes, bottom teeth on Body; tongue has smooth gradient weights "
              "over Tongue1-3 (max 2 influences); legs rigid on Leg_FL/FR/BL/BR. "
              "FBX written in studs (Blender unit scale 0.01, FBX Units Scale), so 1 unit = 1 stud."),
}
R.export(NAME, arm, [body, km], blend_dir=OUT)
with open(f"{OUT}/{NAME}.json", "w") as fh:
    json.dump(manifest, fh, indent=1)
print("RESULT", json.dumps({"tris": manifest["tris"], "meshes": manifest["meshes"], "size": manifest["size_studs"],
                            "bones": len(manifest["bones"]), "scale": f}))
