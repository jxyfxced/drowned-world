# Believable herring gull, in flight (Sunny Bay realism pass 1, A-AI, a/realism-1). Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/gull.py -- <out_dir> <repo_root> [preview]
# Reference (photos of herring / laughing gulls over Gulf beaches): body ~0.6 m, wingspan ~1.4 m (here 4.5 studs,
# the size the sky birds already fly at); long narrow wings with a bend at the wrist, the hand swept back; pale grey
# back and upper wings ("mantle"), white head, body, tail and underwings; black wingtips with small white "mirror"
# spots; a white trailing edge; yellow hooked bill with a red spot on the lower tip; pale eye with an orange ring;
# pink feet tucked under the tail in flight.
# Bones keep the names of the old Creator Store bird (shared/BirdRig flaps them by name): Root, Body,
# Left/RightArm1_LoResClavical / UpperArm / LowerArm / Hand, Left/RightLeg1_LoResUpperLeg / LowerLeg / Foot, Neck,
# Head, Tail. Weights are set by hand (thin wings do not take heat weights well).
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
from rdetail import set_detail, attr_float, attr_vec  # pass 2: per-pixel feathers
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
NAME = "Gull"
os.makedirs(OUT, exist_ok=True)
reset()
TEX = 1024  # pass 2: baked + saved at 1024; the GAME uses the _512 set (small, mostly overhead: decisions.md)
X0, SPAN = 0.18, 2.07  # wing root x, root -> tip length


# ------------------------------------------------------------------ wing planform (u = 0 root .. 1 tip, v = 0 front .. 1 back)
def y_le(u):
    return -0.22 + 0.9 * max(0.0, u - 0.45) ** 2


def chord(u):
    return 0.67 - 0.25 * u if u < 0.6 else 0.05 + 0.47 * ((1 - u) / 0.4) ** 0.9


def zmid(u):
    return 0.06 + 0.26 * u - 0.32 * u * u  # up from the shoulder, the hand drooping: the gull "M"


def half_t(u, v):
    return 0.038 * (1 - 0.75 * u) * math.sin(math.pi * v) ** 0.6 * (1 - 0.55 * v)


def wing(side, nu=14, nv=6, name="Wing"):
    bm = bmesh.new()
    top, bot = [], []
    for i in range(nu + 1):
        u = i / nu
        rt, rb = [], []
        for j in range(nv + 1):
            v = j / nv
            x = (X0 + u * SPAN) * side
            # pass 2: the hand's trailing edge is notched, so the primaries separate into "fingers" at the tip
            notch = 0.22 * (i % 2) * max(0.0, (u - 0.66) / 0.34) if j == nv and i < nu else 0.0
            y = y_le(u) + v * chord(u) * (1 - notch)
            h = half_t(u, v) if i < nu else 0.0
            vt = bm.verts.new((x, y, zmid(u) + h))
            if h == 0.0:
                vb = vt
            else:
                vb = bm.verts.new((x, y, zmid(u) - 0.45 * h))
            rt.append(vt)
            rb.append(vb)
        top.append(rt)
        bot.append(rb)
    for i in range(nu):
        for j in range(nv):
            q = [top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1]]
            r = [bot[i][j + 1], bot[i + 1][j + 1], bot[i + 1][j], bot[i][j]]
            for f in (q, r):
                vs = []
                for vv in f:
                    if vv not in vs:
                        vs.append(vv)
                if len(vs) >= 3:
                    try:
                        bm.faces.new(vs)
                    except ValueError:
                        pass
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for p in me.polygons:
        p.use_smooth = True
    return o


def wing_uv(P):
    """(u, v) on the wing for points P (any side)."""
    u = np.clip((np.abs(P[:, 0]) - X0) / SPAN, 0, 1)
    yl = np.array([y_le(a) for a in u])
    c = np.array([chord(a) for a in u])
    v = np.clip((P[:, 1] - yl) / c, 0, 1)
    return u, v


# ------------------------------------------------------------------ body (metaballs)
b = Meta("GullBody", res=0.012)
b.ell((0, -0.05, 0.0), (0.17, 0.42, 0.16))          # torso, spindle-shaped
b.ell((0, -0.22, -0.02), (0.18, 0.24, 0.17))        # chest (flight muscle)
b.caps((0, -0.4, 0.04), (0, -0.58, 0.12), 0.1)      # neck
b.ell((0, -0.66, 0.15), (0.1, 0.13, 0.105))         # head: round, high forehead
b.ell((0, 0.42, 0.03), (0.1, 0.2, 0.05))            # tail root
b.ell((0, 0.62, 0.04), (0.16, 0.2, 0.018))          # tail fan, square-ended
body = b.to_mesh("GullBodyMB")
tick("metaballs")
beak = tube("Beak", [(0, -0.74, 0.12), (0, -0.86, 0.11), (0, -0.95, 0.1), (0, -0.985, 0.075)], [0.036, 0.028, 0.02, 0.008], sides=7)
P = verts_np(beak)
P[:, 0] *= 0.62  # flattened side to side, like a real gull bill
set_verts(beak, P)
EYE_R = 0.026
EYES = [((0.072 * x, -0.69, 0.18), x) for x in (1, -1)]
eyes = [uv_sphere("Eye%d" % i, c, EYE_R, (12, 8)) for i, (c, x) in enumerate(EYES)]
feet = [tube("Foot%d" % i, [(0.05 * x, 0.22, -0.1), (0.055 * x, 0.38, -0.11), (0.05 * x, 0.52, -0.08)],
             [0.022, 0.018, 0.03], sides=5) for i, x in enumerate((1, -1))]
wl = wing(1, nu=24, name="WingL")
wr = duplicate(wl, "WingR")  # exact mirror of the left wing (normals reversed with it)
Pm = verts_np(wr)
Pm[:, 0] *= -1
set_verts(wr, Pm)
_bm = bmesh.new()
_bm.from_mesh(wr.data)
bmesh.ops.reverse_faces(_bm, faces=_bm.faces)
_bm.to_mesh(wr.data)
_bm.free()
wr.data.update()
tick("parts")

if MODE == "preview":
    select_only(body)
    bpy.ops.object.shade_smooth()
    preview(os.path.join(OUT, "gull_shape_top.png"), (0, 0, 0.6), 8, direction=(-0.4, 0.5, 1))
    bpy.data.objects["PGround"].location.z = -1.5
    preview(os.path.join(OUT, "gull_shape_top.png"), (0, 0, 0.6), 8, direction=(-0.4, 0.5, 1))
    preview(os.path.join(OUT, "gull_shape_34.png"), (0, -0.3, 0.6), 5, direction=(-0.7, -0.8, 0.25))
    sys.exit(0)

# ------------------------------------------------------------------ high / low poly
body_lo = duplicate(body, NAME)
remesh(body, 0.008)
remesh(body_lo, 0.03, smooth_iters=1, smooth_factor=0.4)
Pb = verts_np(body)
cells = noise3(Pb, 40.0, octaves=1, basis="VORONOI_F2F1")
displace(body, 0.0025 * np.clip(cells * 2.5, 0, 1))  # small scalloped contour feathers
wl_hi, wr_hi = hi_copy(wl, 3), hi_copy(wr, 3)
for h in (wl_hi, wr_hi):
    Ph = verts_np(h)
    u, v = wing_uv(Ph)
    # realism-4: no regular sine ridges (they read as a printed zig-zag); the per-pixel feather recipe (rdetail
    # _feathers) draws feathers of different widths and lengths; here only a slow uneven ripple
    wob = noise3(Ph, 9.0, octaves=2)
    prim = smooth(0.5, 0.62, u) * np.clip(wob, 0, 1)
    sec = smooth(0.62, 0.5, u) * smooth(0.45, 0.7, v) * np.clip(wob, 0, 1)
    cov = smooth(0.55, 0.3, v) * np.clip(noise3(Ph, 30.0, basis="VORONOI_F2F1") * 2, 0, 1)  # coverts
    displace(h, 0.004 * prim + 0.003 * sec + 0.002 * cov)
tick("detail")

WHITE = srgb((240, 240, 236))
MANTLE = srgb((156, 166, 180))
TIP = srgb((30, 30, 34))
BILL = srgb((246, 196, 60))
SPOT = srgb((214, 60, 40))
FOOT = srgb((226, 158, 150))


def paint_body(o):
    P = verts_np(o)
    N = normals_np(o)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n = noise3(P, 12.0, octaves=2)
    back = smooth(0.08, 0.14, z) * smooth(-0.45, -0.25, y) * smooth(0.45, 0.3, y) * smooth(0.0, 0.6, N[:, 2])
    c = mix(np.tile(WHITE, (len(P), 1)), MANTLE, back)
    streak = smooth(-0.55, -0.6, y) * smooth(0.12, 0.2, z) * np.clip(noise3(P, 45.0) * 2, 0, 1) * 0.15  # faint head streaks
    c = mix(c, srgb((190, 186, 180)), streak)
    c = c * (1 + 0.04 * n[:, None])
    paint(o, "Col", np.clip(c, 0, 1))
    paint(o, "Rough", np.repeat((0.78 + 0.05 * n)[:, None], 3, 1))


def paint_wing(o):
    P = verts_np(o)
    N = normals_np(o)
    u, v = wing_uv(P)
    topside = N[:, 2] > 0
    n = noise3(P, 14.0, octaves=2)
    c = np.where(topside[:, None], MANTLE, WHITE).astype(np.float64)
    c = mix(c, WHITE, smooth(0.8, 0.9, v) * smooth(0.82, 0.7, u) * topside)  # white trailing edge
    tip = smooth(0.78, 0.84, u + 0.06 * (1 - v))
    c = mix(c, TIP, tip * np.where(topside, 1.0, 0.85))
    mirror = smooth(0.06, 0.03, np.hypot(u - 0.955, (v - 0.45) * 0.6))  # white spot near the tip
    c = mix(c, WHITE, mirror)
    # soft grey-to-white: the mantle grey lightens a little toward the trailing edge and the inner wing (no stripes)
    c = mix(c, WHITE, smooth(0.5, 0.85, v) * 0.18 * topside)
    c = c * (1 + 0.04 * n[:, None])
    paint(o, "Col", np.clip(c, 0, 1))
    paint(o, "Rough", np.repeat((0.72 + 0.06 * n)[:, None], 3, 1))


paint_body(body)
paint_wing(wl_hi)
paint_wing(wr_hi)
# pass 2: layered feather edges per pixel: flight feathers overlap spanwise (each edge a lit step, a pale shaft),
# coverts lie in scalloped rows; soft small plumage on the body
for h in (wl_hi, wr_hi):
    u, v = wing_uv(verts_np(h))
    attr_vec(h, "FeatherUV", np.stack([u, v, np.zeros_like(u)], 1))
    attr_float(h, "Flight", np.clip(smooth(0.42, 0.6, v) + smooth(0.55, 0.65, u), 0, 1))
    set_detail(h, "feathers", count=20.0, rows=4.0, barb=70.0, barb_axis=(1.0, 14.0, 1.0), bump=1.0, dist=0.012)
set_detail(body, "softfeathers", scale=55.0)
beak_hi = hi_copy(beak, 2)
Pk = verts_np(beak_hi)
ck = np.tile(BILL, (len(Pk), 1))
ck = mix(ck, SPOT, smooth(-0.9, -0.94, Pk[:, 1]) * smooth(0.1, 0.085, Pk[:, 2]))  # red gonys spot, lower bill
ck = mix(ck, srgb((216, 176, 80)), smooth(-0.78, -0.74, Pk[:, 1]))  # paler base
paint(beak_hi, "Col", ck)
paint(beak_hi, "Rough", np.full((len(Pk), 3), 0.35))
his = [body, wl_hi, wr_hi, beak_hi]
for i, (c, sx) in enumerate(EYES):
    h = hi_copy(eyes[i], 3)
    eye_paint(h, c, (sx, -0.45, 0.1), iris=(238, 226, 170), ring=(200, 170, 90), sclera=(236, 140, 50),
              iris_cos=0.35, pupil_cos=0.82)
    his.append(h)
for o in feet:
    h = hi_copy(o, 1)
    paint_flat(h, (226, 158, 150), 0.5)
    his.append(h)
tick("paint")

# ------------------------------------------------------------------ rig (hand weights)
BONES = [
    ("Root", None, (0, 0, 0), (0, 0, 0.2)),
    ("Body", "Root", (0, 0.3, 0.0), (0, -0.3, 0.02)),
    ("Neck", "Body", (0, -0.36, 0.04), (0, -0.56, 0.12)),
    ("Head", "Neck", (0, -0.56, 0.12), (0, -0.86, 0.13)),
    ("Tail", "Body", (0, 0.36, 0.02), (0, 0.8, 0.04)),
]
JOINTS = [X0 - 0.06, X0 + 0.1, X0 + 0.72, X0 + 1.4, X0 + SPAN]  # clavicle, upper arm, forearm, hand
for s, sx in (("Left", 1), ("Right", -1)):
    pre = s + "Arm1_LoRes"
    names = ["Clavical", "UpperArm", "LowerArm", "Hand"]
    for k in range(4):
        ua, ub = (JOINTS[k] - X0) / SPAN, (JOINTS[k + 1] - X0) / SPAN
        ha = (JOINTS[k] * sx, y_le(max(ua, 0)) + 0.12, zmid(max(ua, 0)))
        hb = (JOINTS[k + 1] * sx, y_le(min(ub, 1)) + 0.12 * (1 - 0.6 * min(ub, 1)), zmid(min(ub, 1)))
        BONES.append((pre + names[k], "Body" if k == 0 else pre + names[k - 1], ha, hb))
    lp = s + "Leg1_LoRes"
    BONES += [(lp + "UpperLeg", "Body", (0.06 * sx, 0.1, -0.06), (0.05 * sx, 0.22, -0.1)),
              (lp + "LowerLeg", lp + "UpperLeg", (0.05 * sx, 0.22, -0.1), (0.055 * sx, 0.38, -0.11)),
              (lp + "Foot", lp + "LowerLeg", (0.055 * sx, 0.38, -0.11), (0.05 * sx, 0.52, -0.08))]


def set_groups(o, W):
    o.vertex_groups.clear()
    for bn, w in W.items():
        g = o.vertex_groups.new(name=bn)
        for i in np.nonzero(w > 1e-4)[0]:
            g.add([int(i)], float(w[i]), "REPLACE")


def ramp(t, a, b):
    return np.clip((t - a) / (b - a), 0, 1)


def wing_weights(P, side):
    s = "Left" if side > 0 else "Right"
    ax = np.abs(P[:, 0])
    W = {}
    names = ["Clavical", "UpperArm", "LowerArm", "Hand"]
    blend = 0.1
    prev = np.zeros(len(P))
    ws = []
    for k in range(4):
        up = ramp(ax, JOINTS[k + 1] - blend, JOINTS[k + 1] + blend) if k < 3 else np.zeros(len(P))
        start = ramp(ax, JOINTS[k] - blend, JOINTS[k] + blend) if k > 0 else np.ones(len(P))
        ws.append(start * (1 - up))
    tot = np.maximum(sum(ws), 1e-6)
    for k in range(4):
        W[s + "Arm1_LoRes" + names[k]] = ws[k] / tot
    return W


arm = armature(NAME, BONES)
decimate(body_lo, 1300)
Pb = verts_np(body_lo)
y = Pb[:, 1]
wn = ramp(-y, 0.3, 0.45) * (1 - ramp(-y, 0.55, 0.66))
wh = ramp(-y, 0.55, 0.66)
wt = ramp(y, 0.3, 0.45)
side = np.abs(Pb[:, 0]) > 0.14
wcl = np.where(side & (Pb[:, 2] > -0.02), 0.25 * (1 - wn - wh - wt), 0.0)
wb = np.clip(1 - wn - wh - wt - wcl, 0, 1)
set_groups(body_lo, {"Body": wb, "Neck": wn, "Head": wh, "Tail": wt,
                     "LeftArm1_LoResClavical": np.where(Pb[:, 0] > 0, wcl, 0), "RightArm1_LoResClavical": np.where(Pb[:, 0] < 0, wcl, 0)})
for o, sd in ((wl, 1), (wr, -1)):
    set_groups(o, wing_weights(verts_np(o), sd))
for o, bn in ((beak, "Head"), (eyes[0], "Head"), (eyes[1], "Head"), (feet[0], "LeftLeg1_LoResFoot"), (feet[1], "RightLeg1_LoResFoot")):
    set_groups(o, {bn: np.ones(len(o.data.vertices))})
parts = [body_lo, wl, wr, beak, eyes[0], eyes[1], feet[0], feet[1]]
for o in parts:
    o.parent = arm
    m = o.modifiers.new("Armature", "ARMATURE")
    m.object = arm
    select_only(o)
    bpy.ops.object.shade_smooth()
lo = join(parts, NAME)
bad = limit_weights(lo, 4)
tick("rig")
smart_uv(lo, margin=0.006)
scale_uv_islands(lo, lambda c: c.y < -0.6 and abs(c.x) < 0.12, 1.8)  # head, eyes and bill get more texels
tick("uv")
base = os.path.join(OUT, NAME)
bake_set(lo, his, base, TEX, 1024, ext=0.03, ray=0.06)
save_512(base)
fbx_material(lo, base, NAME)
export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
write_manifest(os.path.join(REPO, "art", "blender", "GullReal.json"), NAME, [lo], BONES,
               dict(script="art/blender/scripts/real/gull.py (+ rlib.py)", unweighted_verts=bad, texture=TEX,
                    size_studs=[round(v, 2) for v in lo.dimensions]))
for h in his + [b for b in bpy.data.objects if b.name.endswith("MB")]:
    h.hide_render = True
pbr_preview_material(lo, base)
preview(os.path.join(OUT, "gull_lo_top.png"), (0, 0, 0.6), 8, direction=(-0.4, 0.5, 1))
bpy.data.objects["PGround"].location.z = -1.5
preview(os.path.join(OUT, "gull_lo_top.png"), (0, 0, 0.6), 8, direction=(-0.4, 0.5, 1))
preview(os.path.join(OUT, "gull_lo_34.png"), (0, -0.3, 0.6), 5, direction=(-0.7, -0.8, 0.25))
preview(os.path.join(OUT, "gull_lo_head.png"), (0, -0.7, 0.75), 1.6, direction=(-0.8, -1, 0.3))
select_only(arm)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "GullReal.blend"), compress=True)
tick("done")
