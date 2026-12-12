import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector as V
import Deepling_lib as lib
from Deepling_lib import ellipsoid, sweep, rot_to, euler, hexc

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
REPO = argv[0]
THUMBS = argv[1]
NAME = "Deepling"

bpy.ops.wm.read_factory_settings(use_empty=True)
b = lib.Builder(NAME, atlas_px=512, grid=8, unit=1.0)

# ---- palette (calm look: soft mint-and-teal baby; Deepling_Angry.png swaps to purple + red eyes)
TEAL = hexc('#2BB5A8'); MINT = hexc('#C9F5DC'); CORAL = hexc('#FF8F7A'); WEB = hexc('#FFC2B0')
NAVY = hexc('#1E2A4F'); PINK = hexc('#FF9DB4'); SHELL = hexc('#F2E3C2'); TOOTH = hexc('#FFFFFF')
b.tile('skin', TEAL, lib.spots_painter(hexc('#5FD6C6'), n=10, seed=3))
b.tile('belly', MINT, lib.bands_painter(hexc('#B4EBCB'), count=5, width=0.18, axis='v'))
b.tile('fin', CORAL, lib.bands_painter(hexc('#FFB29F'), count=5, width=0.3, axis='u'))
b.tile('web', WEB)
b.tile('eye', (1, 1, 1), lib.eye_painter(hexc('#FFD23F'), iris_r=0.40, pupil_r=0.24, ring=hexc('#1E2A4F')))
b.tile('mouth', NAVY)
b.tile('cheek', PINK)
b.tile('barnacle', SHELL, lib.spots_painter(hexc('#C9B48A'), n=6, seed=5, rmin=0.08, rmax=0.12))
b.tile('tooth', TOOTH)

ANGRY = {
    'skin': (hexc('#7A3FC4'), lib.spots_painter(hexc('#9A63E0'), n=10, seed=3)),
    'belly': (hexc('#D9B8FF'), lib.bands_painter(hexc('#C49CF5'), count=5, width=0.18, axis='v')),
    'fin': (hexc('#FF4F7B'), lib.bands_painter(hexc('#FF85A2'), count=5, width=0.3, axis='u')),
    'web': (hexc('#FF9DC0'), None),
    'eye': ((1, 0.93, 0.93), lib.eye_painter(hexc('#FF2D2D'), iris_r=0.40, pupil_r=0.12, ring=hexc('#3A0B16'), slit=True)),
    'cheek': (hexc('#C02D6E'), None),
}

# ---- bones (Blender coords, front = -Y, left = +X, feet on z=0)
b.bone('Root', None, (0, 0, 0), (0, 0, 0.6), 'root at the feet; move/turn the whole Deepling', deform=False)
b.bone('Hips', 'Root', (0, 0.02, 1.35), (0, 0.02, 1.8), 'pelvis; bob and sway')
b.bone('Spine', 'Hips', (0, 0.02, 1.8), (0, 0.0, 2.25), 'belly bend')
b.bone('Chest', 'Spine', (0, 0.0, 2.25), (0, -0.04, 2.7), 'chest/shoulders; breathing')
b.bone('Neck', 'Chest', (0, -0.04, 2.7), (0, -0.08, 2.95), 'neck')
b.bone('Head', 'Neck', (0, -0.08, 2.95), (0, -0.08, 4.35), 'head tilt / look')
b.bone('Jaw', 'Head', (0, 0.15, 3.25), (0, -0.85, 3.05), 'lower jaw; rotate on X to open the mouth')
for s, X in (('L', 1), ('R', -1)):
    b.bone('Fin_' + s, 'Head', (0.78 * X, 0.05, 3.78), (1.45 * X, 0.25, 4.3), 'ear fin; flap/wiggle')
    b.bone('UpperArm_' + s, 'Chest', (0.6 * X, 0.0, 2.55), (0.92 * X, 0.02, 1.95), 'shoulder')
    b.bone('LowerArm_' + s, 'UpperArm_' + s, (0.92 * X, 0.02, 1.95), (1.05 * X, -0.18, 1.4), 'elbow')
    b.bone('Hand_' + s, 'LowerArm_' + s, (1.05 * X, -0.18, 1.4), (1.12 * X, -0.32, 0.95), 'webbed hand')
    b.bone('UpperLeg_' + s, 'Hips', (0.36 * X, 0.02, 1.4), (0.4 * X, 0.0, 0.78), 'hip')
    b.bone('LowerLeg_' + s, 'UpperLeg_' + s, (0.4 * X, 0.0, 0.78), (0.42 * X, 0.06, 0.24), 'knee')
    b.bone('Foot_' + s, 'LowerLeg_' + s, (0.42 * X, 0.06, 0.24), (0.46 * X, -0.5, 0.07), 'flipper foot')

BODY = ['Hips', 'Spine', 'Chest']
# ---- body
b.add(ellipsoid((0, 0.02, 2.0), (0.7, 0.6, 0.88), segs=22, rings=12), 'skin', BODY, uv='param', name='body')
b.add(ellipsoid((0, -0.3, 1.92), (0.52, 0.34, 0.7), segs=18, rings=10), 'belly', BODY, uv='param', name='belly')
# dorsal fin
b.add(ellipsoid((0, 0.55, 2.35), (0.07, 0.32, 0.55), R=euler(-25, 0, 0), segs=14, rings=10), 'fin',
      ['Spine', 'Chest'], uv='planar', proj=((0, 0.55, 2.35), (0, 1, 0), (0, 0, 1), 0.6), name='dorsal')
# barnacles on the left shoulder / back
for (x, y, z, r) in ((0.42, 0.38, 2.55, 0.09), (0.25, 0.5, 2.38, 0.07), (0.5, 0.28, 2.3, 0.06)):
    n = V((x, y - 0.02, z - 2.0)).normalized()
    p = V((x, y, z))
    b.add(sweep([p - n * 0.05, p + n * r * 0.9], [r, r * 0.55], segs=10, cap=2, capscale=(0.6, 0.4)), 'barnacle',
          ['Chest', 'Spine'], uv='param', name='barnacle')

# ---- head
HEAD = ['Head', 'Neck']
b.add(ellipsoid((0, -0.1, 3.68), (0.95, 0.84, 0.8), segs=26, rings=14), 'skin', ['Head', 'Neck', 'Chest'], uv='param', name='head', power=6)
b.add(ellipsoid((0, -0.32, 3.1), (0.8, 0.64, 0.36), segs=20, rings=10), 'belly', ['Jaw'], uv='param', name='jaw')
b.add(ellipsoid((0, -0.7, 3.27), (0.6, 0.22, 0.09), segs=18, rings=8), 'mouth', ['Head', 'Jaw'], name='mouth')
# head crest fin
b.add(ellipsoid((0, 0.18, 4.42), (0.06, 0.38, 0.3), R=euler(-20, 0, 0), segs=12, rings=8), 'fin', ['Head'],
      uv='planar', proj=((0, 0.18, 4.42), (0, 1, 0), (0, 0, 1), 0.4), name='crest')
for s, X in (('L', 1), ('R', -1)):
    # big round eyes, looking slightly outward
    ed = V((0.32 * X, -1, 0.08)).normalized()
    ec = V((0.44 * X, -0.7, 3.86))
    R = rot_to(ed)
    b.add(ellipsoid(ec, (0.36, 0.36, 0.36), R=R, segs=18, rings=10), 'eye', ['Head'], uv='planar',
          proj=(ec, R @ V((-1, 0, 0)), R @ V((0, 0, -1)), 0.37), name='eye_' + s)  # rot_to's local Z points down: flipped so the eye shine sits top-left
    # rosy cheek
    cd = V((0.75 * X, -0.65, -0.1)).normalized()
    b.add(ellipsoid((0.62 * X, -0.6, 3.42), (0.2, 0.05, 0.13), R=rot_to(cd), segs=12, rings=6), 'cheek', ['Head'], name='cheek')
    # ear fin: flat fan along the Fin bone
    fb = b.bmap()['Fin_' + s]
    fd = (fb['tail'] - fb['head']).normalized()
    mid = fb['head'] + fd * 0.38
    from mathutils import Matrix
    thin = (V((0, -1, 0)) - fd * fd.dot(V((0, -1, 0)))).normalized()
    wid = fd.cross(thin).normalized()
    b.add(ellipsoid(mid, (0.07, 0.52, 0.3), R=Matrix((thin, fd, wid)).transposed(), segs=14, rings=10), 'fin',
          ['Head', 'Fin_' + s], uv='planar', proj=(mid, wid, fd, 0.55), name='earfin', power=6)
    # tiny fangs
    b.add(sweep([(0.2 * X, -0.86, 3.32), (0.22 * X, -0.9, 3.17)], [0.055, 0.008], segs=8, cap=1, capscale=(0.5, 0.3)),
          'tooth', ['Head'], name='fang')

    # ---- arms
    ua, la, hd = b.bmap()['UpperArm_' + s], b.bmap()['LowerArm_' + s], b.bmap()['Hand_' + s]
    b.add(sweep([ua['head'], ua['tail']], [0.19, 0.162], segs=10, samples=3), 'skin', ['Chest', 'UpperArm_' + s, 'LowerArm_' + s], uv='param', name='uarm')
    b.add(sweep([la['head'], la['tail']], [0.14, 0.13], segs=10, samples=3), 'skin', ['UpperArm_' + s, 'LowerArm_' + s, 'Hand_' + s], uv='param', name='larm')
    hdir = (hd['tail'] - hd['head']).normalized()
    side = V((X, 0, 0))
    sd = (side * 0.75 + V((0, -0.65, 0))).normalized()
    flat_n = (sd - hdir * sd.dot(hdir)).normalized()       # palm faces the body side
    wide = hdir.cross(flat_n).normalized()
    Rh = Matrix((flat_n, hdir, wide)).transposed()
    pc = hd['head'] + hdir * 0.2
    b.add(ellipsoid(pc, (0.1, 0.2, 0.17), R=Rh, segs=12, rings=8), 'skin', ['LowerArm_' + s, 'Hand_' + s], name='palm')
    b.add(ellipsoid(hd['head'] + hdir * 0.38, (0.04, 0.36, 0.36), R=Rh, segs=14, rings=8), 'web', ['Hand_' + s], name='web')
    for k, ang in enumerate((-30, 0, 30)):
        a = math.radians(ang)
        fdir = (hdir * math.cos(a) + wide * math.sin(a)).normalized()
        f0 = pc + fdir * 0.1
        f1 = pc + fdir * 0.48
        b.add(sweep([f0, f1], [0.075, 0.06], segs=8, samples=2, cap=2), 'skin', ['Hand_' + s], name='finger')
        b.add(ellipsoid(f1 + fdir * 0.04, (0.085, 0.085, 0.085), segs=8, rings=6), 'skin', ['Hand_' + s], name='fingertip')

    # ---- legs
    ul, ll, ft = b.bmap()['UpperLeg_' + s], b.bmap()['LowerLeg_' + s], b.bmap()['Foot_' + s]
    b.add(sweep([ul['head'], ul['tail']], [0.22, 0.178], segs=10, samples=3), 'skin', ['Hips', 'UpperLeg_' + s, 'LowerLeg_' + s], uv='param', name='uleg')
    b.add(sweep([ll['head'], ll['tail']], [0.152, 0.14], segs=10, samples=3), 'skin', ['UpperLeg_' + s, 'LowerLeg_' + s, 'Foot_' + s], uv='param', name='lleg')
    fdir = (ft['tail'] - ft['head']); fdir.z = 0; fdir.normalize()
    Rft = rot_to(fdir)
    b.add(ellipsoid(ft['head'] + V((0, -0.1, -0.1)), (0.17, 0.22, 0.12), R=Rft, segs=12, rings=8), 'skin', ['LowerLeg_' + s, 'Foot_' + s], name='heel')
    b.add(ellipsoid(ft['head'] + V((0.03 * X, -0.4, -0.15)), (0.3, 0.36, 0.05), R=Rft, segs=14, rings=8), 'fin',
          ['Foot_' + s], uv='planar', proj=(ft['head'] + V((0, -0.4, 0)), (1, 0, 0), (0, -1, 0), 0.4), name='flipper')

os.makedirs(lib.UPLOADS, exist_ok=True)
tex = os.path.join(lib.UPLOADS, NAME + ".png")
lib.save_png(b.paint(), tex)
lib.save_png(b.paint(ANGRY), os.path.join(lib.UPLOADS, NAME + "_Angry.png"))
arm, meshes = b.build(tex)
stats = b.stats()
print("STATS", json.dumps(stats))

cam = lib.setup_render()
lib.frame(cam, meshes)
lib.render(os.path.join(THUMBS, NAME + "_rest.png"))
lib.frame(cam, meshes, direction=(0.0, -1.0, 0.15))
lib.render(os.path.join(THUMBS, NAME + "_front.png"))
lib.pose(arm, {'UpperArm_L': (-70, 0, 0), 'LowerArm_L': (-30, 0, 0), 'UpperArm_R': (-50, 0, 0), 'Jaw': (25, 0, 0),
               'Head': (10, 0, 12), 'UpperLeg_R': (-35, 0, 0), 'LowerLeg_R': (50, 0, 0), 'Fin_L': (0, 0, 25),
               'Spine': (8, 0, 0)})
lib.frame(cam, meshes)
lib.render(os.path.join(THUMBS, NAME + "_pose.png"))
# angry swap preview
b.img.filepath = os.path.join(lib.UPLOADS, NAME + "_Angry.png"); b.img.reload()
lib.render(os.path.join(THUMBS, NAME + "_angry.png"))
b.img.filepath = tex; b.img.reload()
lib.pose(arm, {})

lib.export_fbx(b, os.path.join(lib.UPLOADS, NAME + ".fbx"))
os.makedirs(os.path.join(REPO, "art", "blender"), exist_ok=True)
notes = ("Small friendly-creepy fish-person. Calm texture Deepling.png (mint/teal, rosy cheeks, yellow eyes); "
         "Deepling_Angry.png has the same UV layout (purple skin, red slit eyes) for the 'purple = attacking' swap. "
         "Pose bones by name with Bone.Transform; Jaw opens on its X axis, Fin_L/R flap, Root is not deforming. "
         "Weights: distance-to-bone falloff per body part (each part lists the bones it may follow), max 4 influences, normalized. "
         "Import: 3D Importer, rig type R15-like custom; file unit 1 = 1 stud (set Scale Unit to Stud if the size is off).")
lib.manifest(b, os.path.join(REPO, "art", "blender", NAME + ".json"), [round(x, 2) for x in (1, 1, 1)], notes,
             dict(main=NAME + ".png", alt=[NAME + "_Angry.png"], size_px=512), stats)
# real size
dg = bpy.context.evaluated_depsgraph_get()
pts = [m.matrix_world @ v.co for m in meshes for v in m.data.vertices]
size = [round(max(p[i] for p in pts) - min(p[i] for p in pts), 2) for i in range(3)]
d = json.load(open(os.path.join(REPO, "art", "blender", NAME + ".json")))
d['size_studs'] = dict(width_x=size[0], height_y=size[2], depth_z=size[1])
json.dump(d, open(os.path.join(REPO, "art", "blender", NAME + ".json"), 'w'), indent=2)
# keep only the rig + meshes + preview camera/sun in the .blend
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", NAME + ".blend"), compress=True)
print("SIZE", size)
