import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector as V, Matrix
import Deepling_lib as lib
from Deepling_lib import ellipsoid, sweep, rot_to, euler, hexc

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
REPO = argv[0]
THUMBS = argv[1]
NAME = "IggyRex"
CLAW = 'L'          # which arm ends in the crab claw ('L' per the task; story.md says right: flip here)
BODY_G, LIMB_G = NAME + "_Body", NAME + "_Limbs"
HAT_G = LIMB_G      # boss rule: at most 2 meshes and 18000 tris, so the rigid hat (100% Head) lives in the Limbs mesh

bpy.ops.wm.read_factory_settings(use_empty=True)
b = lib.Builder(NAME, atlas_px=1024, grid=8, unit=6.0)

GREEN = hexc('#4CC23A'); BELLY = hexc('#E3EC7A'); ORANGE = hexc('#FF8A1E'); VEST = hexc('#FF6A13')
RED = hexc('#E8382E'); CREAM = hexc('#FFF1CF'); DARK = hexc('#5A1424')
b.tile('skin', GREEN, lib.spots_painter(hexc('#3AA52E'), n=14, seed=7, rmin=0.035, rmax=0.07))
b.tile('belly', BELLY, lib.bands_painter(hexc('#CBD862'), count=6, width=0.16, axis='v'))
b.tile('tail', GREEN, lib.bands_painter(hexc('#2E8F2A'), count=7, width=0.3, axis='u'))
b.tile('vest', VEST, lib.stripes_painter([(hexc('#F4F7FF'), 0.30, 0.40), (hexc('#FFE34D'), 0.40, 0.44),
                                          (hexc('#F4F7FF'), 0.62, 0.72), (hexc('#FFE34D'), 0.72, 0.76)]))
b.tile('shell', hexc('#FF7A2E'), lib.spots_painter(hexc('#FFB067'), n=10, seed=11, rmin=0.05, rmax=0.09))
b.tile('claw', RED, lib.spots_painter(hexc('#FF6B5C'), n=10, seed=13, rmin=0.04, rmax=0.08))
b.tile('cream', CREAM)
b.tile('eye', (1, 1, 1), lib.eye_painter(hexc('#FFD21F'), iris_r=0.38, pupil_r=0.2, ring=hexc('#7A4A00')))
b.tile('mouth', DARK)
b.tile('tongue', hexc('#FF7FA8'))
b.tile('dewlap', hexc('#FFA24D'), lib.bands_painter(hexc('#FF8A3D'), count=5, width=0.25, axis='v'))
b.tile('cheek', hexc('#A8ECE6'), lambda t, u, v: lib.disc(t, u, v, .5, .5, .3, hexc('#7FD6D0')))
b.tile('hat', ORANGE)
b.tile('label', (1, 1, 1), lib.text_painter("REX", hexc('#1E2A4F'), x0=0.165, y0=0.38, h=0.24))
b.tile('stache', hexc('#7A4A2A'), lib.bands_painter(hexc('#94603A'), count=6, width=0.3, axis='u'))
b.tile('nostril', hexc('#1F5A1A'))

# ---------------------------------------------------------------- bones
b.bone('Root', None, (0, 0, 0), (0, 0, 3), 'root at the feet; move/turn Iggy', deform=False)
b.bone('Hips', 'Root', (0, 1.2, 9.5), (0, 0.6, 13), 'pelvis')
b.bone('Spine', 'Hips', (0, 0.6, 13), (0, 0.1, 16.5), 'belly')
b.bone('Chest', 'Spine', (0, 0.1, 16.5), (0, -0.5, 19.8), 'chest + vest; breathe/roar lean')
b.bone('Neck', 'Chest', (0, -0.5, 19.8), (0, -1.5, 22.0), 'neck')
b.bone('Head', 'Neck', (0, -1.5, 22.0), (0, -1.5, 28.0), 'head (the HardHat mesh rides this bone)')
b.bone('Jaw', 'Head', (0, -0.3, 22.6), (0, -7.0, 21.9), 'lower jaw; rotate on X to open (roar/snap)')
b.bone('Tongue', 'Jaw', (0, -2.5, 22.7), (0, -6.6, 22.9), 'tongue flick (rotate / scale on Y)')
b.bone('Dewlap', 'Neck', (0, -2.4, 21.6), (0, -3.2, 18.8), 'orange throat flap; wobble')
TP = [V(p) for p in ((0, 2.8, 9.6), (0, 6.5, 7.0), (0, 10.2, 4.0), (0, 13.8, 2.0), (0, 17.4, 1.25), (0.8, 21.0, 0.85), (2.6, 24.4, 0.6))]
TR = [3.0, 2.6, 2.1, 1.6, 1.15, 0.78, 0.42]
for i in range(6):
    b.bone('Tail%d' % (i + 1), 'Hips' if i == 0 else 'Tail%d' % i, TP[i], TP[i + 1], 'tail segment %d (1 = base); swish on Z' % (i + 1))
for s, X in (('L', 1), ('R', -1)):
    b.bone('UpperArm_' + s, 'Chest', (4.8 * X, -0.2, 19.0), (7.0 * X, -0.6, 15.2), 'shoulder')
    if s == CLAW:
        b.bone('LowerArm_' + s, 'UpperArm_' + s, (7.0 * X, -0.6, 15.2), (8.0 * X, -3.8, 13.4), 'elbow')
        b.bone('Hand_' + s, 'LowerArm_' + s, (8.0 * X, -3.8, 13.4), (8.5 * X, -10.8, 13.2), 'crab claw body + top (fixed) finger')
        b.bone('Pincer_' + s, 'Hand_' + s, (8.35 * X, -8.6, 12.3), (8.7 * X, -13.0, 11.6), 'claw bottom finger; rotate on X to open/snap')
    else:
        b.bone('LowerArm_' + s, 'UpperArm_' + s, (7.0 * X, -0.6, 15.2), (7.6 * X, -3.8, 13.6), 'elbow')
        b.bone('Hand_' + s, 'LowerArm_' + s, (7.6 * X, -3.8, 13.6), (7.9 * X, -6.4, 12.6), 'lizard hand')
    b.bone('UpperLeg_' + s, 'Hips', (3.4 * X, 1.0, 10.0), (4.4 * X, -1.6, 5.6), 'hip')
    b.bone('LowerLeg_' + s, 'UpperLeg_' + s, (4.4 * X, -1.6, 5.6), (4.2 * X, 0.4, 1.3), 'knee')
    b.bone('Foot_' + s, 'LowerLeg_' + s, (4.2 * X, 0.4, 1.3), (4.4 * X, -3.8, 0.4), 'foot')
BM = b.bmap()
TAILB = ['Tail%d' % i for i in range(1, 7)]

# ---------------------------------------------------------------- torso
TORSO = ['Hips', 'Spine', 'Chest']
b.add(ellipsoid((0, 0.4, 13.6), (5.0, 4.4, 5.4), segs=22, rings=12), 'skin', TORSO, uv='param', group=BODY_G, name='torso')
b.add(ellipsoid((0, -0.2, 18.0), (5.2, 3.8, 3.0), segs=22, rings=10), 'skin', ['Spine', 'Chest', 'Neck'], uv='param', group=BODY_G, name='torso')
b.add(ellipsoid((0, 1.6, 10.6), (4.6, 4.0, 3.2), segs=20, rings=10), 'skin', ['Hips', 'Spine', 'Tail1'], uv='param', group=BODY_G, name='torso')
b.add(ellipsoid((0, -2.0, 12.9), (3.6, 2.7, 4.6), segs=20, rings=10), 'belly', TORSO, uv='param', group=BODY_G, name='torso')

# vest: thick sheet fitted to the torso by ray casts, open at the front, torn bottom edge
tb = b.bvh(lambda p: p['name'] == 'torso')
rows, cols = 8, 28
z0, z1 = 12.4, 20.3
open_a = math.radians(24)
outer, inner = [], []
for r in range(rows):
    for c in range(cols):
        a = open_a + (2 * math.pi - 2 * open_a) * c / (cols - 1)      # angle from the front (-Y)
        z = z0 + (z1 - z0) * r / (rows - 1)
        if r == 0 and c % 2 == 1:
            z += 0.8                                                      # torn zig-zag hem
        d = V((math.sin(a), -math.cos(a), 0))
        o = V((0, 0.2, z)) + d * 30
        hit, nrm, idx, dist = tb.ray_cast(o, -d, 60)
        if hit is None:
            hit = V((0, 0.2, z)) + d * 4
        top = 1.0 - max(0.0, (r - (rows - 3)) / 2) * 0.25                  # hug the shoulders a bit more
        outer.append(hit + d * 0.42 * top)
        inner.append(hit + d * 0.14)
verts = outer + inner
faces, params = [], []
N = rows * cols
def vid(r, c, sh):
    return sh * N + r * cols + c
for r in range(rows - 1):
    for c in range(cols - 1):
        s0, s1, t0, t1 = c / (cols - 1), (c + 1) / (cols - 1), 1 - r / (rows - 1), 1 - (r + 1) / (rows - 1)
        faces.append((vid(r, c, 0), vid(r, c + 1, 0), vid(r + 1, c + 1, 0), vid(r + 1, c, 0)))
        params.append([(s0, t0), (s1, t0), (s1, t1), (s0, t1)])
        faces.append((vid(r, c, 1), vid(r + 1, c, 1), vid(r + 1, c + 1, 1), vid(r, c + 1, 1)))
        params.append([(s0, t0), (s0, t1), (s1, t1), (s1, t0)])
for c in range(cols - 1):  # bottom + top rims
    for r in (0, rows - 1):
        s0, s1, t = c / (cols - 1), (c + 1) / (cols - 1), 1 - r / (rows - 1)
        faces.append((vid(r, c, 0), vid(r, c, 1), vid(r, c + 1, 1), vid(r, c + 1, 0)))
        params.append([(s0, t), (s0, t), (s1, t), (s1, t)])
for r in range(rows - 1):  # front opening edges
    for c in (0, cols - 1):
        s, t0, t1 = c / (cols - 1), 1 - r / (rows - 1), 1 - (r + 1) / (rows - 1)
        faces.append((vid(r, c, 0), vid(r + 1, c, 0), vid(r + 1, c, 1), vid(r, c, 1)))
        params.append([(s, t0), (s, t1), (s, t1), (s, t0)])
b.add((verts, faces, params), 'vest', TORSO, uv='param', group=BODY_G, name='vest')

# neck, head
b.add(sweep([(0, 0.2, 18.2), (0, -0.8, 20.8), (0, -1.6, 22.9)], [3.4, 2.9, 2.6], segs=20, samples=4, cap=2),
      'skin', ['Chest', 'Neck', 'Head'], uv='param', group=BODY_G, name='neck')
HEADB = ['Head']
b.add(ellipsoid((0, -1.8, 24.6), (3.1, 3.4, 2.6), segs=24, rings=12), 'skin', ['Head', 'Neck'], uv='param', group=BODY_G, name='head', power=6)
b.add(ellipsoid((0, -5.2, 23.9), (2.4, 3.0, 1.6), segs=22, rings=10), 'skin', HEADB, uv='param', group=BODY_G, name='snout')
b.add(ellipsoid((0, -4.2, 22.4), (2.5, 3.4, 0.95), segs=24, rings=10), 'belly', ['Jaw'], uv='param', group=BODY_G, name='jaw')
b.add(ellipsoid((0, -5.3, 23.0), (2.2, 2.6, 0.32), segs=20, rings=8), 'mouth', ['Head', 'Jaw'], group=BODY_G, name='mouth')
b.add(sweep([(0, -2.5, 22.75), (0, -5.0, 22.8), (0, -6.8, 22.95)], [0.6, 0.55, 0.45], segs=12, samples=3, cap=2, sx=1.0, sy=0.55, ref=(1, 0, 0)),
      'tongue', ['Jaw', 'Tongue'], group=BODY_G, name='tongue')
for X in (1, -1):
    b.add(sweep([(0, -6.8, 22.95), (0.45 * X, -7.6, 23.0)], [0.3, 0.16], segs=8, samples=2, cap=2), 'tongue', ['Tongue'], group=BODY_G, name='fork')
    ed = V((0.42 * X, -0.88, 0.2)).normalized(); ec = V((2.15 * X, -3.3, 25.45)); R = rot_to(ed)
    b.add(ellipsoid(ec, (1.55, 1.55, 1.55), R=R, segs=16, rings=9), 'eye', HEADB, uv='planar',
          proj=(ec, R @ V((-1, 0, 0)), R @ V((0, 0, -1)), 1.58), group=BODY_G, name='eye')  # rot_to's local Z points down: flipped so the eye shine sits top-left
    # eyelid ring: lower lid so the eye reads goofy-friendly
    b.add(ellipsoid(ec + V((0, 0.15, -0.85)), (1.62, 1.45, 0.75), R=R, segs=16, rings=7), 'skin', HEADB, uv='param', group=BODY_G, name='lid')
    b.add(ellipsoid((2.7 * X, -1.3, 23.0), (0.95, 0.2, 0.95), R=rot_to(V((X, -0.25, 0))), segs=16, rings=8), 'cheek', HEADB,
          uv='planar', proj=((2.7 * X, -1.3, 23.0), (0, 1, 0), (0, 0, 1), 1.0), group=BODY_G, name='cheekshield')
    b.add(ellipsoid((0.8 * X, -7.75, 24.6), (0.32, 0.25, 0.22), segs=10, rings=6), 'nostril', HEADB, group=BODY_G, name='nostril')
    b.add(sweep([(0.25 * X, -8.05, 23.95), (1.5 * X, -7.85, 23.7), (2.5 * X, -7.1, 22.9)], [0.55, 0.62, 0.3], segs=12, samples=4, cap=2),
          'stache', HEADB, uv='param_t', group=BODY_G, name='stache')
    for (x, y) in ((1.15, -7.35), (1.95, -6.5)):
        b.add(sweep([(x * X, y, 23.25), (x * X, y - 0.05, 22.55)], [0.26, 0.04], segs=8, samples=1, cap=1, capscale=(0.4, 0.4)),
              'cream', HEADB, group=BODY_G, name='tooth')
b.add(ellipsoid((0, -3.1, 20.4), (0.75, 2.3, 2.1), segs=16, rings=10), 'dewlap', ['Dewlap', 'Jaw', 'Neck'], uv='planar',
      proj=((0, -3.1, 20.4), (0, -1, 0), (0, 0, 1), 2.4), group=BODY_G, name='dewlap')

# tail
b.add(sweep([TP[0] + V((0, -2.0, 1.0))] + TP, [3.3] + TR, segs=16, samples=20, cap=2, capscale=(1, 1.4)),
      'tail', ['Hips'] + TAILB, uv='param_t', group=LIMB_G, name='tail')

# crest: orange crab-shell plates down the back and tail, sitting on the vest/body
cb = b.bvh(lambda p: p['name'] in ('torso', 'vest', 'neck', 'tail', 'head'))
CL = [V((0, -1.0, 23.2)), V((0, -0.4, 21.2)), V((0, 0.2, 19.0)), V((0, 0.6, 16.6)), V((0, 0.9, 14.2)), V((0, 1.2, 11.8))] + \
     [TP[0].lerp(TP[1], 0.5), TP[1], TP[1].lerp(TP[2], 0.5), TP[2], TP[2].lerp(TP[3], 0.5), TP[3], TP[4]]
SZ = [1.0, 1.35, 1.6, 1.6, 1.5, 1.4, 1.3, 1.2, 1.05, 0.9, 0.75, 0.62, 0.45]
CRESTB = ['Neck', 'Chest', 'Spine', 'Hips'] + TAILB
for i, p in enumerate(CL):
    if i < 6:
        n = V((0, 1, 0.35 + 0.12 * (5 - i))).normalized()
    else:
        n = V((0, 0.25, 1)).normalized()
    hit, nrm, _, _ = cb.ray_cast(p + n * 30, -n, 60)
    if hit is None:
        continue
    tan = (CL[min(i + 1, len(CL) - 1)] - CL[max(i - 1, 0)]).normalized()
    tan = (tan - n * tan.dot(n)).normalized()
    thin = tan.cross(n).normalized()
    s = SZ[i]
    tipd = (n - tan * 0.55).normalized()       # plates lean back like shingles
    base = hit - n * 0.5 * s
    b.add(sweep([base, base + tipd * 2.6 * s], [1.25 * s, 0.18 * s], segs=8, samples=2, cap=2, capscale=(0.5, 1.0),
                sx=0.3, sy=1.0, ref=thin), 'shell', CRESTB, uv='param', group=BODY_G, name='plate', power=8)

# ---------------------------------------------------------------- limbs
for s, X in (('L', 1), ('R', -1)):
    ua, la, hd = BM['UpperArm_' + s], BM['LowerArm_' + s], BM['Hand_' + s]
    b.add(sweep([ua['head'] + V((-0.6 * X, 0, 0.2)), ua['tail']], [1.75, 1.42], segs=14, samples=3), 'skin',
          ['Chest', 'UpperArm_' + s, 'LowerArm_' + s], uv='param', group=LIMB_G, name='uarm')
    b.add(sweep([la['head'], la['tail']], [1.22, 1.15], segs=14, samples=3), 'skin',
          ['UpperArm_' + s, 'LowerArm_' + s, 'Hand_' + s], uv='param', group=LIMB_G, name='larm')
    hdir = (hd['tail'] - hd['head']).normalized()
    if s == CLAW:
        Rc = rot_to(hdir)
        b.add(ellipsoid(hd['head'] + hdir * 0.4, (1.6, 0.9, 1.6), R=Rc, segs=16, rings=8), 'claw',
              ['LowerArm_' + s, 'Hand_' + s], uv='param', group=LIMB_G, name='cuff')
        body_c = hd['head'] + hdir * 3.2
        b.add(ellipsoid(body_c, (2.7, 3.4, 2.9), R=Rc, segs=22, rings=12), 'claw', ['Hand_' + s], uv='param', group=LIMB_G, name='claw')
        up = V((0, 0, 1))
        fx = V((X * 0.15, 0, 0))
        top = [body_c + hdir * 2.4 + up * 1.1, body_c + hdir * 5.2 + up * 1.6 + fx, body_c + hdir * 7.4 + up * 0.1 + fx]
        bot = [body_c + hdir * 2.2 - up * 1.3, body_c + hdir * 4.8 - up * 2.1 + fx, body_c + hdir * 6.8 - up * 1.1 + fx]
        b.add(sweep(top, [1.65, 1.15, 0.28], segs=14, samples=6, cap=2, sx=0.85), 'claw', ['Hand_' + s], uv='param', group=LIMB_G, name='finger_top')
        b.add(sweep(bot, [1.4, 0.95, 0.25], segs=14, samples=6, cap=2, sx=0.85), 'claw', ['Pincer_' + s], uv='param', group=LIMB_G, name='finger_bot')
        for k in range(3):
            f = 0.3 + 0.22 * k
            pt = top[0].lerp(top[1], f * 1.4) if f < 0.7 else top[1].lerp(top[2], (f - 0.6))
            b.add(ellipsoid(pt - up * 1.0, (0.36, 0.36, 0.36), segs=8, rings=6), 'cream', ['Hand_' + s], group=LIMB_G, name='bump')
            pb = bot[0].lerp(bot[1], f * 1.4) if f < 0.7 else bot[1].lerp(bot[2], (f - 0.6))
            b.add(ellipsoid(pb + up * 0.85, (0.32, 0.32, 0.32), segs=8, rings=6), 'cream', ['Pincer_' + s], group=LIMB_G, name='bump')
    else:
        side = V((X, 0, 0))
        b.add(ellipsoid(hd['head'] + hdir * 0.9, (1.25, 1.4, 0.85), R=rot_to(hdir), segs=16, rings=10), 'skin',
              ['LowerArm_' + s, 'Hand_' + s], uv='param', group=LIMB_G, name='palm')
        for ang in (-35, 0, 35):
            a = math.radians(ang)
            wide = hdir.cross(V((0, 0, 1))).normalized()
            fd = (hdir * math.cos(a) + wide * math.sin(a) - V((0, 0, 0.35))).normalized()
            f0 = hd['head'] + hdir * 1.2 + fd * 0.5
            f1 = f0 + fd * 1.9
            b.add(sweep([f0, f1], [0.45, 0.38], segs=10, samples=2, cap=2), 'skin', ['Hand_' + s], uv='param', group=LIMB_G, name='finger')
            b.add(sweep([f1, f1 + fd * 0.55 - V((0, 0, 0.25))], [0.3, 0.06], segs=8, samples=1, cap=1, capscale=(0.5, 0.4)),
                  'cream', ['Hand_' + s], group=LIMB_G, name='nail')
        th0 = hd['head'] + hdir * 0.6 + V((0, 0, 0.6))
        b.add(sweep([th0, th0 + (hdir + V((0, 0, 0.5))).normalized() * 1.5], [0.42, 0.34], segs=10, samples=2, cap=2), 'skin',
              ['Hand_' + s], uv='param', group=LIMB_G, name='thumb')

    ul, ll, ft = BM['UpperLeg_' + s], BM['LowerLeg_' + s], BM['Foot_' + s]
    b.add(sweep([ul['head'] + V((0, 0.4, 0.6)), ul['tail']], [2.9, 2.1], segs=16, samples=3), 'skin',
          ['Hips', 'UpperLeg_' + s, 'LowerLeg_' + s], uv='param', group=LIMB_G, name='thigh')
    b.add(sweep([ll['head'], ll['tail']], [1.8, 1.45], segs=14, samples=3), 'skin',
          ['UpperLeg_' + s, 'LowerLeg_' + s, 'Foot_' + s], uv='param', group=LIMB_G, name='shin')
    fdir = V((ft['tail'].x - ft['head'].x, ft['tail'].y - ft['head'].y, 0)).normalized()
    b.add(ellipsoid(ft['head'] + fdir * 1.0 + V((0, 0, -0.45)), (1.8, 2.5, 0.85), R=rot_to(fdir), segs=18, rings=10), 'skin',
          ['LowerLeg_' + s, 'Foot_' + s], uv='param', group=LIMB_G, name='foot')
    for ang in (-28, 0, 28):
        a = math.radians(ang)
        wide = fdir.cross(V((0, 0, 1))).normalized()
        td = (fdir * math.cos(a) + wide * math.sin(a)).normalized()
        t0 = ft['head'] + fdir * 2.2 + td * 0.4 + V((0, 0, -0.55))
        t1 = t0 + td * 1.7
        b.add(sweep([t0, t1], [0.62, 0.5], segs=10, samples=2, cap=2), 'skin', ['Foot_' + s], uv='param', group=LIMB_G, name='toe')
        b.add(sweep([t1, t1 + td * 0.7 - V((0, 0, 0.25))], [0.4, 0.08], segs=8, samples=1, cap=1, capscale=(0.5, 0.4)),
              'cream', ['Foot_' + s], group=LIMB_G, name='nail')

# ---------------------------------------------------------------- hard hat (rigid: 100% Head bone)
HC = V((0, -1.6, 26.9))
b.add(ellipsoid(HC, (3.55, 3.95, 2.75), segs=22, rings=8, phi_max=math.pi / 2, dent=((0.8, 0.3, 0.6), 0.07, 0.35)),
      'hat', ['Head'], group=HAT_G, name='dome')
b.add(ellipsoid(HC + V((0, -0.8, -0.05)), (4.1, 5.0, 0.26), segs=24, rings=6), 'hat', ['Head'], group=HAT_G, name='brim')
b.add(sweep([(0, -3.9, 28.95), (0, -1.6, 29.62), (0, 0.7, 28.95)], [0.42, 0.48, 0.42], segs=10, samples=6, cap=2),
      'hat', ['Head'], group=HAT_G, name='ridge')
ln = V((0, -1, 0.42)).normalized()
lc = HC + V((1.1, -3.5, 1.0))   # wider label so the R is not cut by the oval edge
b.add(ellipsoid(lc, (1.35, 0.16, 0.7), R=rot_to(ln), segs=16, rings=8), 'label', ['Head'], uv='planar',
      proj=(lc, rot_to(ln) @ V((-1, 0, 0)), rot_to(ln) @ V((0, 0, -1)), 1.15), group=HAT_G, name='label')  # local Z points down: without the flip REX printed upside down

# ---------------------------------------------------------------- proportions: bigger head (toy look), then fit to 30 studs
HEAD_SCALE = 1.15
PIV = V((0, -1.5, 22.0))
HEADPARTS = {'head', 'snout', 'jaw', 'mouth', 'tongue', 'fork', 'eye', 'lid', 'cheekshield', 'nostril', 'stache', 'tooth',
             'dome', 'brim', 'ridge', 'label'}
for part in b.parts:
    if part['name'] in HEADPARTS:
        part['verts'] = [PIV + (v - PIV) * HEAD_SCALE for v in part['verts']]
        if part['proj']:
            c, au, av, r = part['proj']
            part['proj'] = (PIV + (V(c) - PIV) * HEAD_SCALE, au, av, r * HEAD_SCALE)
for bd in b.bones:
    if bd['name'] in ('Jaw', 'Tongue'):
        bd['head'] = PIV + (bd['head'] - PIV) * HEAD_SCALE
    if bd['name'] in ('Jaw', 'Tongue', 'Head'):
        bd['tail'] = PIV + (bd['tail'] - PIV) * HEAD_SCALE
top_z = max(v.z for p in b.parts for v in p['verts'])
FIT = 30.0 / top_z
for part in b.parts:
    part['verts'] = [v * FIT for v in part['verts']]
    if part['proj']:
        c, au, av, r = part['proj']
        part['proj'] = (V(c) * FIT, au, av, r * FIT)
for bd in b.bones:
    bd['head'] = bd['head'] * FIT; bd['tail'] = bd['tail'] * FIT
print("FIT", FIT)

# ---------------------------------------------------------------- build, check, render, export
tex = os.path.join(lib.UPLOADS, NAME + ".png")
lib.save_png(b.paint(), tex)
arm, meshes = b.build(tex)
stats = b.stats()
print("STATS", json.dumps({k: {kk: vv for kk, vv in v.items() if kk != 'groups'} for k, v in stats.items()}))
cam = lib.setup_render()
lib.frame(cam, meshes)
lib.render(os.path.join(THUMBS, NAME + "_rest.png"))
lib.frame(cam, meshes, direction=(0.0, -1.0, 0.12))
lib.render(os.path.join(THUMBS, NAME + "_front.png"))
lib.frame(cam, meshes, direction=(-0.9, 0.7, 0.35))
lib.render(os.path.join(THUMBS, NAME + "_back.png"))
lib.frame(cam, meshes, direction=(0.45, -1.0, 0.2), pad=0.62)
lib.render(os.path.join(THUMBS, NAME + "_close.png"))
hb = arm.matrix_world @ arm.data.bones['Head'].head_local  # face + hat close-up, aimed at the head bone
hd = V((0.25, -1, 0.35)).normalized(); cam.location = hb + V((0.5, -2.0, 5.0)) + hd * 22
cam.rotation_euler = (-hd).to_track_quat('-Z', 'Y').to_euler()
lib.render(os.path.join(THUMBS, NAME + "_hat.png"))
lib.pose(arm, {'Jaw': (28, 0, 0), 'Tongue': (-8, 0, 0), 'Pincer_' + CLAW: (35, 0, 0), 'UpperArm_' + CLAW: (-55, 0, 0),
               'LowerArm_' + CLAW: (-25, 0, 0), 'Head': (-10, 0, -12), 'Tail3': (0, 0, 15), 'Tail4': (0, 0, 20),
               'Tail5': (0, 0, 25), 'UpperLeg_R': (-30, 0, 0), 'LowerLeg_R': (40, 0, 0), 'Dewlap': (15, 0, 0)})
lib.frame(cam, meshes)
lib.render(os.path.join(THUMBS, NAME + "_pose.png"))
lib.pose(arm, {})

lib.export_fbx(b, os.path.join(lib.UPLOADS, NAME + ".fbx"))
os.makedirs(os.path.join(REPO, "art", "blender"), exist_ok=True)
notes = ("Day-100 boss Iggy Rex (Rex Marlow, story.md): giant green iguana-man standing on two legs, dented orange hard hat "
         "with REX label, torn orange Deepwell vest with reflective stripes, moustache, orange throat flap (Dewlap bone), "
         "goofy yellow eyes, orange crab-shell plates down the back and tail, one big red crab claw on the " +
         ("left" if CLAW == 'L' else "right") + " arm (Pincer_" + CLAW + " opens on its X axis). "
         "Two meshes, both skinned to the same armature: " + BODY_G + " (torso, head, vest, back plates), " + LIMB_G +
         " (arms, claw, legs, tail, and the hard hat, whose vertices are 100% Head so it rides the Head bone rigidly; "
         "it cannot be hidden on its own, so a knocked-off hat in game needs a separate hat part). Weights: distance-to-bone falloff per part, max 4 influences, normalized. "
         "File unit 1 = 1 stud (set Scale Unit to Stud in the 3D Importer if the size is off). Weak-spot parts stay real tagged parts in the game.")
mp = os.path.join(REPO, "art", "blender", NAME + ".json")
lib.manifest(b, mp, None, notes, dict(main=NAME + ".png", size_px=1024), stats)
pts = [m.matrix_world @ v.co for m in meshes for v in m.data.vertices]
size = [round(max(p[i] for p in pts) - min(p[i] for p in pts), 2) for i in range(3)]
d = json.load(open(mp))
d['size_studs'] = dict(width_x=size[0], height_y=size[2], depth_z=size[1])
json.dump(d, open(mp, 'w'), indent=2)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", NAME + ".blend"), compress=True)
print("SIZE", size)
