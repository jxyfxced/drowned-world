# Guns 2 looks, v2 (a/guns-2, A-AI 2026-12-14; boss: "brand new ones", the face first). Headless, one Blender job:
#   blender -b --factory-startup --python art/blender/scripts/real/guns2.py -- <out_dir> [preview.jpg] [face.jpg]
# Real guns: side PROFILES extruded and bevelled (real silhouettes: slide, frame, raked grip, trigger guard, magazine,
# pump forend, one-piece stocks, scope with bells and lenses) + high-poly-only detail (serrations, stipple, checkering,
# grooves, screws). Materials per part ("Mat" attribute): metal gets edge wear from the baked normals, wood gets grain,
# polymer gets stipple, all in the 1024 colour map; Rough map per material.
# Blorp Blaster (item "AlienBlaster", our own animated-film creature): a body mesh (fleshy tapered neck = the handle with
# a wrist-like bend, barrel body, big marbled iridescent back shell with glowing vents, antennae, little arms, nozzle)
# and FIVE head meshes, one per mood (Idle, Mad, Panic, Blink, Yawn): the face is sculpted into the head (eye sockets,
# brow ridge, cheek mass, muzzle, lips, open mouth with gums / teeth / tongue) with big wet eyes (iris, pupil,
# highlight) and real eyelids. The game shows one head at a time (AlienBlasterFace.client).
# Authored in ROBLOX studs (R(x, y, z) -> Blender): grip = origin, barrel -Z, up +Y, the holder at +Z.
# Outputs: <Name>.fbx + <Name>_Color/_Normal/_Rough.png (1024); AlienBlaster_Head_<Mood>.fbx (+ maps);
# AlienBlaster_Face_<Mood>.png (small face pictures for the parts look); guns2.json (tris, box centres = MeshOffset).
import sys, os, json, math, random
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rlib  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
PREVIEW = argv[1] if len(argv) > 1 else None
FACE_PREVIEW = argv[2] if len(argv) > 2 else None
os.makedirs(OUT, exist_ok=True)
random.seed(11)
rng = np.random.default_rng(11)
D = math.radians
rlib.reset()

SKIN, METAL, WOOD, POLY, RUBBER, GLASS, PAINT, EYE = range(8)
MAT_ROUGH = {SKIN: 0.55, METAL: 0.5, WOOD: 0.6, POLY: 0.7, RUBBER: 0.85, GLASS: 0.08, PAINT: 0.45, EYE: 0.05}
GUN_MATS = {METAL, WOOD, POLY, RUBBER, GLASS}  # (the blaster's SKIN / PAINT / EYE keep their old colour path)
BASE, DETAIL = [], []
INFO, OBJS = {}, {}


def R(x, y, z):
    return (-x, z, y)


def RS(sx, sy, sz):
    return (sx, sz, sy)


def attrs(o, rgb, mat, grain=0.03, rough=None):
    me = o.data
    n = len(me.vertices)
    c = np.ones((n, 4), np.float32)
    k = 1 + rng.normal(0, grain, (n, 1)).astype(np.float32)
    c[:, :3] = np.clip(np.array(rgb, np.float32) / 255.0 * k, 0, 1)
    if mat in GUN_MATS:  # the bake writes linear -> sRGB, so real-gun colours go in as linear (true gunmetal / wood)
        c[:, :3] = c[:, :3] ** 2.2
    for name in ("Col", "Rough", "Mat"):
        if name in me.color_attributes:
            me.color_attributes.remove(me.color_attributes[name])
    me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", c.ravel())
    r = np.ones((n, 4), np.float32) * (MAT_ROUGH[mat] if rough is None else rough)
    me.color_attributes.new("Rough", "FLOAT_COLOR", "POINT").data.foreach_set("color", r.ravel())
    m = np.ones((n, 4), np.float32) * (mat / 8.0 + 0.0625)
    me.color_attributes.new("Mat", "FLOAT_COLOR", "POINT").data.foreach_set("color", m.ravel())


def done(o, rgb, mat, bevel=0.0, seg=3, smooth=False, detail=False, grain=0.03, rough=None):
    rlib.select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if bevel > 0:
        m = o.modifiers.new("b", "BEVEL")
        m.width, m.segments, m.limit_method = bevel, seg, "ANGLE"
        m.angle_limit = D(40)
        try:
            m.harden_normals = False
        except Exception:
            pass
        bpy.ops.object.modifier_apply(modifier="b")
    for p in o.data.polygons:
        p.use_smooth = smooth
    attrs(o, rgb, mat, grain, rough)
    (DETAIL if detail else BASE).append(o)
    return o


def box(size, at, rgb, mat, rot=(0, 0, 0), bevel=0.02, detail=False):
    bpy.ops.mesh.primitive_cube_add(size=1, location=R(*at), rotation=rot)
    o = bpy.context.active_object
    o.scale = RS(*size)
    return done(o, rgb, mat, bevel, 3, False, detail)


def cylz(r, length, at, rgb, mat, verts=24, r2=None, detail=False, bevel=0.0):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=length, location=R(*at), rotation=(D(90), 0, 0), vertices=verts)
    else:
        bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=length, location=R(*at), rotation=(D(90), 0, 0), vertices=verts)
    return done(bpy.context.active_object, rgb, mat, bevel, 2, True, detail)


def cylx(r, length, at, rgb, mat, verts=16, detail=False):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=length, location=R(*at), rotation=(0, D(90), 0), vertices=verts)
    return done(bpy.context.active_object, rgb, mat, 0, 1, True, detail)


def ball(r, at, rgb, mat, scale=(1, 1, 1), seg=(24, 16), detail=False, grain=0.02, rough=None):
    o = rlib.uv_sphere("b", R(*at), r, seg, RS(*scale))
    return done(o, rgb, mat, 0, 1, True, detail, grain, rough)


def torus(Rr, r, at, rgb, mat, axis="x", seg=(24, 8), scale=(1, 1, 1), detail=False):
    rot = {"x": (0, D(90), 0), "y": (0, 0, 0), "z": (D(90), 0, 0)}[axis]
    bpy.ops.mesh.primitive_torus_add(major_radius=Rr, minor_radius=r, location=R(*at), rotation=rot,
                                     major_segments=seg[0], minor_segments=seg[1])
    o = bpy.context.active_object
    o.scale = RS(*scale)
    return done(o, rgb, mat, 0, 1, True, detail)


def tube(pts, radii, rgb, mat, sides=16, subsurf=0, detail=False):
    o = rlib.tube("t", [R(*p) for p in pts], radii, sides)
    if subsurf:
        rlib.select_only(o)
        m = o.modifiers.new("s", "SUBSURF")
        m.levels = subsurf
        bpy.ops.object.modifier_apply(modifier="s")
    return done(o, rgb, mat, 0, 1, True, detail)


def profile(pts, width, rgb, mat, x=0.0, bevel=0.03, seg=3, detail=False):
    """A side outline (Roblox (y, z) points, in order) extruded `width` across X: real gun silhouettes."""
    import bmesh
    bm = bmesh.new()
    vs = [bm.verts.new(Vector(R(x + width / 2, y, z))) for y, z in pts]
    f = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    nv = [v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=nv, vec=Vector((width, 0, 0)))  # Roblox -X = Blender +X
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("p")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("p", me)
    bpy.context.scene.collection.objects.link(o)
    return done(o, rgb, mat, bevel, seg, True, detail)


# ------------------------------------------------------------------ 2D material passes on the baked maps
def blur(a, n=3):
    for _ in range(n):
        a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5
    return a


def boxblur(a, k):
    for ax in (0, 1):
        c = np.cumsum(np.pad(a, [(k, k) if i == ax else (0, 0) for i in range(2)], mode="wrap"), axis=ax)
        a = (np.take(c, range(2 * k, c.shape[ax]), axis=ax) - np.take(c, range(0, c.shape[ax] - 2 * k), axis=ax)) / (2 * k)
    return a


def noise2(size, cell):
    """Smooth value noise (no blocks): white noise, box-blurred three times at the cell size."""
    a = rng.normal(0, 1, (size, size)).astype(np.float32)
    for _ in range(3):
        a = boxblur(a, max(1, cell // 2))[:size, :size]
    return (a - a.mean()) / max(a.std(), 1e-6)


def material_pass(col, nrm, rough, mat):
    S = col.shape[0]
    mid = np.clip(np.round((mat - 0.0625) * 8), 0, 7).astype(int)
    edge = np.clip((1 - nrm[:, :, 2]) * 4.0, 0, 1)  # bevels / edges bend the baked normal away from flat
    fine = rng.normal(0, 1, (S, S)).astype(np.float32)
    n8, n32 = noise2(S, 8), noise2(S, 32)
    vv = np.mgrid[0:S, 0:S][1].astype(np.float32)
    out = col.copy()
    r = rough.copy()
    m = mid == METAL  # edge wear only on sharp bevels (curvature of the baked normal), dark gunmetal elsewhere
    curv = np.clip(np.abs(nrm - np.stack([blur(nrm[:, :, i], 2) for i in range(3)], 2)).sum(2) * 10, 0, 1)
    wear = np.clip(curv * (0.6 + 0.4 * n8) - 0.3, 0, 1)
    out[m] = out[m] * (1 - 0.3 * wear[m][:, None]) + np.array([0.2, 0.21, 0.23]) * 0.3 * wear[m][:, None]
    out[m] *= (1 + 0.04 * n32[m])[:, None]
    r[m] = np.clip(r[m] - 0.15 * wear[m] + 0.05 * n8[m], 0, 1)
    w = mid == WOOD  # grain streaks along the UV and darker rings
    grain = np.sin(vv * 0.09 + n32 * 3.0 + n8 * 0.6) * 0.5 + 0.5
    out[w] *= (0.8 + 0.22 * grain[w] + 0.03 * fine[w])[:, None]
    out[w] = out[w] * (1 - 0.15 * edge[w][:, None])
    p = mid == POLY  # stipple
    out[p] *= (1 + 0.05 * fine[p] + 0.03 * n8[p])[:, None]
    s = mid == SKIN  # soft mottling, warmer in creases is in the AO colour
    out[s] *= (1 + 0.035 * n32[s] + 0.02 * n8[s])[:, None]
    r[s] = np.clip(r[s] + 0.06 * n8[s], 0, 1)
    return np.clip(out, 0, 1), np.clip(r, 0, 1)


def finish(name, tris, uv_angle=55):
    base, detail = list(BASE), list(DETAIL)
    BASE.clear()
    DETAIL.clear()
    for o in OBJS.values():  # earlier finished meshes (heads at the same spot) must not shade this bake's AO
        o.hide_render = True
    lo = rlib.join([rlib.duplicate(o, o.name + "_lo") for o in base], name)
    rlib.decimate(lo, tris)
    hi = rlib.join(base + detail, name + "_Hi")
    for o in (lo, hi):
        rlib.select_only(o)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    rlib.select_only(lo)
    bpy.ops.object.shade_smooth()
    rlib.smart_uv(lo, margin=0.006, angle=uv_angle)
    out = os.path.join(OUT, name)
    kw = dict(extrusion=0.03, ray=0.06)
    n = rlib.bake(lo, [hi], "NORMAL", 1024, out + "_n.png", samples=4, **kw)
    ao = rlib.bake(lo, [hi], "AO", 1024, out + "_ao.png", samples=16, **kw)
    c = rlib.bake(lo, [hi], "EMIT", 1024, out + "_c.png", attr="Col", samples=2, colorspace="sRGB", **kw)
    rr = rlib.bake(lo, [hi], "EMIT", 1024, out + "_r.png", attr="Rough", samples=2, **kw)
    mm = rlib.bake(lo, [hi], "EMIT", 1024, out + "_m.png", attr="Mat", samples=2, **kw)
    a = np.clip(rlib.img_np(ao)[:, :, 0], 0, 1)
    nrm = rlib.img_np(n)[:, :, :3]
    warm = np.array([1.0, 0.82, 0.8])  # occlusion goes a little warm (soft flesh / painted shading)
    col = rlib.img_np(c)[:, :, :3] * ((0.55 + 0.45 * a)[:, :, None] * (warm + (1 - warm) * a[:, :, None]))
    col, rough = material_pass(col, nrm, rlib.img_np(rr)[:, :, 0], rlib.img_np(mm)[:, :, 0])
    rlib.save_np(col, out + "_Color.png", None, "sRGB")
    rlib.save_np(nrm, out + "_Normal.png", None, "Non-Color")
    rlib.save_np(np.repeat(rough[:, :, None], 3, 2), out + "_Rough.png", None, "Non-Color")
    for k in ("_n.png", "_ao.png", "_c.png", "_r.png", "_m.png"):
        try:
            os.remove(out + k)
        except OSError:
            pass
    hi.hide_render = True
    hi.hide_set(True)
    rlib.fbx_material(lo, out, name)
    rlib.select_only(lo)
    bpy.ops.export_scene.fbx(filepath=out + ".fbx", use_selection=True, object_types={"MESH"}, global_scale=1.0,
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", axis_forward="Z",
                             axis_up="Y", bake_anim=False, mesh_smooth_type="OFF", use_tspace=True, use_triangles=True,
                             path_mode="STRIP")
    co = rlib.verts_np(lo)
    mid = (co.min(0) + co.max(0)) / 2
    dims = co.max(0) - co.min(0)
    INFO[name] = {"tris": rlib.tris_of(lo), "size_roblox_xyz": [round(float(dims[0]), 2), round(float(dims[2]), 2), round(float(dims[1]), 2)],
                  "centre_roblox_xyz": [round(float(-mid[0]), 3), round(float(mid[2]), 3), round(float(mid[1]), 3)]}
    rlib.tick(name)
    OBJS[name] = lo
    return lo


# ================================================================== Pistol (muzzle 0, 0.5, -1.15)
STEEL_DK = (48, 50, 56)
STEEL = (88, 92, 102)
TAN = (196, 162, 112)
BLK = (34, 35, 38)
YEL = (255, 220, 60)
profile([(0.36, 0.24), (0.6, 0.24), (0.66, 0.18), (0.66, -1.0), (0.6, -1.15), (0.36, -1.15)], 0.3, STEEL_DK, METAL, bevel=0.035)  # slide
profile([(0.37, 0.2), (0.37, -1.02), (0.3, -1.06), (0.22, -1.0), (0.22, -0.56), (0.29, -0.48), (0.29, -0.12),
         (0.36, -0.1), (0.38, 0.22)], 0.28, TAN, POLY, bevel=0.03)                                                 # frame + rail
profile([(0.38, -0.1), (0.4, 0.26), (0.46, 0.4), (0.4, 0.42), (0.34, 0.36), (-0.44, 0.42), (-0.5, 0.37), (-0.5, 0.0),
         (-0.44, -0.05), (-0.2, -0.06), (-0.1, -0.1), (0.0, -0.06), (0.1, -0.1), (0.2, -0.12)], 0.29, TAN, POLY, bevel=0.04)  # raked grip
box((0.3, 0.06, 0.46), (0, -0.53, 0.19), STEEL_DK, METAL, bevel=0.02)                     # magazine base plate
torus(0.15, 0.028, (0, 0.13, -0.34), TAN, POLY, axis="x", scale=(1, 0.75, 1.25))           # trigger guard
profile([(0.3, -0.22), (0.28, -0.3), (0.14, -0.3), (0.12, -0.26), (0.26, -0.24)], 0.06, BLK, POLY, bevel=0.01)  # trigger
cylz(0.06, 0.04, (0, 0.5, -1.16), (12, 12, 14), METAL, verts=16)                           # bore
box((0.31, 0.07, 0.36), (0, 0.67, -0.32), STEEL, METAL, bevel=0.01)                          # barrel hood (gunmetal) in the port
box((0.06, 0.08, 0.08), (0, 0.71, -1.04), YEL, PAINT, bevel=0.012)                          # front sight dot
box((0.24, 0.08, 0.08), (0, 0.71, 0.14), STEEL_DK, METAL, bevel=0.012)                      # rear sight
box((0.32, 0.05, 0.05), (0, 0.3, -0.7), STEEL_DK, METAL, bevel=0.01)                        # takedown lever
for i in range(8):                                                                         # slide serrations (high)
    for s in (-1, 1):
        box((0.02, 0.24, 0.022), (s * 0.15, 0.5, 0.02 + i * 0.026), (40, 41, 46), METAL, bevel=0, detail=True)
for i in range(12):                                                                        # grip stipple (high)
    for j in range(6):
        for s in (-1, 1):
            y = 0.25 - i * 0.06
            ball(0.012, (s * 0.145, y, -0.02 + j * 0.05 + (0.25 - y) * 0.15), TAN, POLY, seg=(6, 4), detail=True)
for z in (-0.62, -0.08):                                                                   # pins (high)
    cylx(0.022, 0.3, (0, 0.3, z), STEEL, METAL, verts=10, detail=True)
finish("Pistol", 3000)

# ================================================================== Pump Shotgun (muzzle 0, 0.56, -3.4)
WOODC = (168, 104, 58)
profile([(0.24, 0.26), (0.62, 0.26), (0.68, 0.18), (0.68, -0.72), (0.6, -0.78), (0.24, -0.78)], 0.34, STEEL_DK, METAL, bevel=0.035)  # receiver
cylz(0.1, 2.66, (0, 0.56, -2.08), STEEL_DK, METAL, verts=28)                                   # barrel
box((0.06, 0.04, 2.5), (0, 0.68, -2.1), STEEL_DK, METAL, bevel=0.01)                         # vent rib
cylz(0.085, 2.2, (0, 0.33, -1.9), STEEL_DK, METAL, verts=24)                                # magazine tube
cylz(0.095, 0.1, (0, 0.33, -3.0), STEEL_DK, METAL, verts=24, bevel=0.01)                    # tube cap
cylz(0.05, 0.04, (0, 0.56, -3.41), (12, 12, 14), METAL, verts=16)                           # bore
ball(0.03, (0, 0.72, -3.32), (255, 230, 120), PAINT, seg=(10, 8))                           # bead
cylz(0.15, 0.95, (0, 0.36, -1.58), WOODC, WOOD, verts=28, bevel=0.02)                       # pump forend
profile([(0.62, 0.25), (0.66, 0.42), (0.56, 1.56), (0.52, 1.62), (-0.06, 1.62), (0.02, 1.3), (0.1, 0.72),
         (0.02, 0.58), (0.06, 0.42), (0.26, 0.26)], 0.32, WOODC, WOOD, bevel=0.05)                      # stock
box((0.34, 0.66, 0.1), (0, 0.27, 1.66), BLK, RUBBER, rot=(D(-6), 0, 0), bevel=0.03)          # recoil pad
torus(0.16, 0.028, (0, 0.12, -0.32), STEEL_DK, METAL, axis="x", scale=(1, 0.75, 1.3))       # trigger guard
profile([(0.26, -0.2), (0.24, -0.28), (0.1, -0.28), (0.08, -0.24), (0.22, -0.22)], 0.06, STEEL, METAL, bevel=0.01)
for i in range(4):                                                                          # side-saddle shells
    cylx(0.055, 0.1, (-0.21, 0.4, -0.58 + i * 0.13), (210, 40, 40), PAINT, verts=14)
    cylx(0.058, 0.03, (-0.27, 0.4, -0.58 + i * 0.13), (220, 175, 70), METAL, verts=14)
for i in range(9):                                                                          # forend grooves (high)
    torus(0.152, 0.012, (0, 0.36, -1.2 - i * 0.085), (110, 66, 36), WOOD, axis="z", seg=(28, 6), detail=True)
for i in range(4):                                                                          # receiver screws (high)
    cylx(0.022, 0.36, (0, 0.5, -0.65 + i * 0.2), STEEL, METAL, verts=10, detail=True)
finish("PumpShotgun", 3800)

# ================================================================== Scoped Rifle (muzzle 0, 0.55, -4.1)
WOOD2 = (150, 92, 50)
profile([(0.5, -1.55), (0.52, -0.25), (0.6, 0.28), (0.62, 0.5), (0.68, 0.85), (0.62, 1.58), (0.56, 1.64), (-0.05, 1.64),
         (0.04, 1.2), (0.14, 0.66), (0.0, 0.46), (-0.04, 0.3), (0.16, 0.08), (0.3, -0.3), (0.34, -1.45), (0.42, -1.56)],
        0.3, WOOD2, WOOD, bevel=0.045)                                                             # one-piece stock
box((0.33, 0.62, 0.1), (0, 0.29, 1.68), BLK, RUBBER, rot=(D(-4), 0, 0), bevel=0.03)              # butt pad
cylz(0.1, 0.95, (0, 0.6, -0.35), STEEL_DK, METAL, verts=28, bevel=0.01)                          # action
cylz(0.075, 2.9, (0, 0.6, -2.3), STEEL_DK, METAL, verts=24, r2=0.058)                            # barrel (tapers)
cylz(0.075, 0.28, (0, 0.6, -3.9), STEEL_DK, METAL, verts=24, bevel=0.01)                         # muzzle brake
cylz(0.035, 0.05, (0, 0.6, -4.06), (12, 12, 14), METAL, verts=12)
cylx(0.024, 0.32, (-0.18, 0.64, -0.02), STEEL, METAL, verts=10)                                  # bolt handle
ball(0.055, (-0.34, 0.62, -0.02), BLK, POLY, seg=(14, 10))                                       # bolt knob
cylz(0.13, 1.15, (0, 0.98, -0.62), BLK, METAL, verts=32)                                         # scope tube
cylz(0.2, 0.36, (0, 0.98, -1.37), BLK, METAL, verts=32, r2=0.13)                                 # objective bell
cylz(0.17, 0.26, (0, 0.98, 0.07), BLK, METAL, verts=32, r2=0.12)                                 # eyepiece
cylz(0.185, 0.02, (0, 0.98, -1.56), (70, 150, 220), GLASS, verts=32)                             # lenses
cylz(0.155, 0.02, (0, 0.98, 0.21), (70, 150, 220), GLASS, verts=32)
cylx(0.06, 0.34, (0, 0.98, -0.62), BLK, METAL, verts=16)                                          # windage turret
cylz(0.065, 0.14, (0, 1.14, -0.62), BLK, METAL, verts=16)
for z in (-0.95, -0.3):                                                                           # rings + bases
    torus(0.14, 0.03, (0, 0.98, z), STEEL_DK, METAL, axis="z", seg=(28, 8))
    box((0.12, 0.26, 0.12), (0, 0.8, z), STEEL_DK, METAL, bevel=0.015)
torus(0.15, 0.026, (0, 0.14, -0.3), STEEL_DK, METAL, axis="x", scale=(1, 0.75, 1.3))              # trigger guard
box((0.24, 0.05, 0.5), (0, 0.29, -0.55), STEEL_DK, METAL, bevel=0.015)                            # floorplate
for z, y in ((-1.25, 0.31), (1.2, 0.06)):                                                         # sling swivels
    torus(0.04, 0.012, (0, y - 0.05, z), STEEL, METAL, axis="x")
for i in range(10):                                                                               # grip checkering (high)
    for j in range(4):
        for s in (-1, 1):
            box((0.018, 0.045, 0.045), (s * 0.15, 0.28 - i * 0.03, 0.1 + j * 0.06 + i * 0.025), (110, 66, 34), WOOD,
                rot=(D(45), 0, 0), bevel=0, detail=True)
for i in range(4):                                                                                # brake ports (high)
    box((0.16, 0.04, 0.04), (0, 0.6, -3.82 - i * 0.05), (20, 20, 22), METAL, bevel=0, detail=True)
for i in range(12):                                                                               # turret knurls (high)
    a = i / 12 * math.tau
    box((0.016, 0.14, 0.016), (math.cos(a) * 0.066, 1.14, -0.62 + math.sin(a) * 0.066), BLK, METAL, bevel=0, detail=True)
finish("ScopedRifle", 4000)

# ================================================================== Blorp Blaster body (no head)
AQUA = (38, 200, 196)
AQUA_DK = (24, 150, 150)
CREAM = (255, 236, 196)
VENT = (150, 255, 100)
ORANGE = (255, 150, 60)
HEADC = (0.0, 0.9, 0.18)       # head centre (Roblox), radii below; the face looks at +Z (the holder)
HEADR = (0.56, 0.5, 0.46)


# Swap-in textures (Google Flow / Nano Banana): put square TILEABLE pictures in <out>/flow/ and rerun.
#   Skin.png  -> every skin part (neck, body, arms, antennae, heads); Shell.png -> the back shell.
# They are projected triplanar in stud space (TILE studs per repeat) onto the high-poly mesh and baked into the same
# _Color map, so no UV work is needed. Absent files = the procedural look below (kept for a side-by-side).
FLOW = os.path.join(OUT, "flow")
TILE = {"Skin": 0.8, "Shell": 1.2}
_FLOW = {}


def flow_tex(kind):
    if kind not in _FLOW:
        f = os.path.join(FLOW, kind + ".png")
        _FLOW[kind] = rlib.img_np(bpy.data.images.load(f))[:, :, :3].copy() if os.path.exists(f) else None
    return _FLOW[kind]


def flow_paint(o, kind, keep=None):
    """Triplanar-sample a Flow texture into Col (shading from painted() is kept by multiplying the old value's
    brightness). keep: per-vertex 0..1 where 1 keeps the old colour (eyes area, mouth inside)."""
    tex = flow_tex(kind)
    if tex is None:
        return False
    H, W = tex.shape[:2]
    co = rlib.verts_np(o) / TILE[kind]
    nr = np.abs(rlib.normals_np(o)) ** 4
    nr /= nr.sum(1, keepdims=True)
    out = np.zeros((len(co), 3))
    for ax, (a, b) in enumerate(((1, 2), (0, 2), (0, 1))):
        u = (co[:, a] % 1.0) * (W - 1)
        v = (co[:, b] % 1.0) * (H - 1)
        out += tex[v.astype(int), u.astype(int)] * nr[:, ax:ax + 1]
    c = np.empty(len(co) * 4, np.float32)
    o.data.color_attributes["Col"].data.foreach_get("color", c)
    c = c.reshape(-1, 4)
    new = out
    if keep is not None:
        new = new * (1 - keep[:, None]) + c[:, :3] * keep[:, None]
    c[:, :3] = np.clip(new, 0, 1)
    o.data.color_attributes["Col"].data.foreach_set("color", c.ravel())
    return True


def painted(o):
    co = rlib.verts_np(o)
    nr = rlib.normals_np(o)
    c = np.empty(len(co) * 4, np.float32)
    o.data.color_attributes["Col"].data.foreach_get("color", c)
    c = c.reshape(-1, 4)
    if o.get("flow_skip") is None and flow_tex("Skin") is not None:
        o["flow_skip"] = 1
        flow_paint(o, "Skin")
        o.data.color_attributes["Col"].data.foreach_get("color", c.ravel())
    up = np.clip(nr[:, 2], -1, 1)[:, None]
    under = np.clip(-up, 0, 1)
    c[:, :3] = np.clip(c[:, :3] * (0.88 + 0.2 * up) * (1 - 0.18 * under) + np.array([0.9, 0.35, 0.4]) * 0.16 * under, 0, 1)
    o.data.color_attributes["Col"].data.foreach_set("color", c.ravel())
    return o


def marble(o):
    if flow_paint(o, "Shell"):
        return
    co = rlib.verts_np(o)
    n = rlib.noise3(co, 3.0, 2)
    t = np.sin(co[:, 1] * 22 + co[:, 0] * 14 + n * 9) * 0.5 + 0.5
    u = np.sin(co[:, 2] * 26 - co[:, 1] * 11 + n * 8) * 0.5 + 0.5
    t, u = rlib.smooth(0.3, 0.7, t), rlib.smooth(0.35, 0.75, u)
    nr = rlib.normals_np(o)
    irid = np.clip(np.abs(nr[:, 0]), 0, 1)  # a faint colour shift with the angle
    pink, purple, orange = np.array((1.0, 0.33, 0.7)), np.array((0.55, 0.26, 0.95)), np.array((1.0, 0.58, 0.18))
    col = pink * (1 - t)[:, None] + purple * t[:, None]
    col = col * (1 - u * 0.65)[:, None] + orange * (u * 0.65)[:, None]
    col = col * (1 - 0.2 * irid[:, None]) + np.array((0.4, 0.9, 1.0)) * 0.2 * irid[:, None]
    c = np.ones((len(co), 4), np.float32)
    c[:, :3] = col
    o.data.color_attributes["Col"].data.foreach_set("color", c.ravel())
    o.data.color_attributes["Rough"].data.foreach_set("color", np.full(len(co) * 4, 0.3, np.float32))


# neck = handle: fleshy, tapered, with a wrist-like bend forward into the body under the head
neck = tube([(0, -0.46, 0.26), (0, -0.36, 0.2), (0, -0.18, 0.13), (0, 0.0, 0.1), (0, 0.16, 0.08), (0, 0.32, 0.03),
             (0, 0.46, -0.06), (0, 0.58, -0.1)], [0.11, 0.17, 0.19, 0.18, 0.18, 0.21, 0.25, 0.27], AQUA_DK, SKIN,
            sides=20, subsurf=2)
painted(neck)
painted(ball(0.5, (0, 0.62, -0.66), AQUA, SKIN, scale=(0.72, 0.56, 1.5), seg=(40, 26)))           # barrel body
ball(0.5, (0, 0.44, -0.66), CREAM, SKIN, scale=(0.5, 0.3, 1.25), seg=(32, 16))                    # belly
shell = ball(0.5, (0, 0.95, -0.7), (255, 90, 180), PAINT, scale=(0.84, 0.56, 1.7), seg=(96, 64))   # big marbled shell
marble(shell)
for k in range(4):                                                                                # glowing vents
    for x in (-0.36, 0.36):
        ball(0.06, (x, 0.82, -0.3 - k * 0.32), VENT, PAINT, seg=(14, 10), rough=0.2)
        torus(0.07, 0.014, (x * 1.02, 0.82, -0.3 - k * 0.32), (120, 50, 130), PAINT, axis="x", seg=(16, 5))
painted(cylz(0.17, 0.3, (0, 0.58, -1.45), AQUA, SKIN, verts=32, r2=0.15))                         # snout
torus(0.15, 0.045, (0, 0.58, -1.6), VENT, PAINT, axis="z", seg=(32, 10))                          # glowing nozzle lips
cylz(0.11, 0.04, (0, 0.58, -1.62), (40, 20, 30), SKIN, verts=24)
for x in (-1, 1):
    painted(tube([(x * 0.22, 1.3, 0.12), (x * 0.3, 1.5, 0.16), (x * 0.42, 1.66, 0.12)], [0.075, 0.06, 0.035], AQUA, SKIN, sides=12, subsurf=1))
    ball(0.085, (x * 0.44, 1.69, 0.11), ORANGE, SKIN, seg=(18, 12), rough=0.4)                    # antenna tips
    painted(tube([(x * 0.3, 0.48, -0.28), (x * 0.4, 0.34, -0.42), (x * 0.33, 0.24, -0.58)], [0.075, 0.06, 0.045], AQUA_DK, SKIN, sides=12, subsurf=1))
for k in range(5):                                                                                # flesh folds at the wrist (high)
    torus(0.19 - k * 0.004, 0.012, (0, 0.3 + k * 0.05, 0.04 - k * 0.02), AQUA_DK, SKIN, axis="y", seg=(28, 6), detail=True)
for k in range(5):                                                                                # shell plate grooves (high)
    torus(0.36, 0.012, (0, 0.95, -0.1 - k * 0.3), (150, 50, 130), PAINT, axis="z", seg=(40, 5), scale=(1.15, 0.78, 1), detail=True)
for i in range(70):                                                                               # skin bumps (high)
    a = random.uniform(0, math.tau)
    zz = random.uniform(-1.2, 0.0)
    ball(random.uniform(0.012, 0.028), (math.cos(a) * 0.36, 0.62 + math.sin(a) * 0.28, zz), AQUA, SKIN, seg=(8, 5), detail=True)
finish("AlienBlaster", 4200)

# ================================================================== Blorp Blaster heads (the face, sculpted)
MOODS = {
    #           brow tilt, brow y, mouth (kind, rx, ry, cy),       upper lid keep, lid tilt, lower lid keep, pupil cos
    "Idle":  dict(brow=0.0, by=0.52, mouth=("smile", 0.26, 0.0, -0.34), up=0.42, tilt=0, low=None, pupil=0.86, look=(0, 0)),
    "Mad":   dict(brow=0.7, by=0.42, mouth=("open", 0.34, 0.2, -0.34), up=0.05, tilt=22, low=0.45, pupil=0.84, look=(0, -0.05)),
    "Panic": dict(brow=-0.6, by=0.6, mouth=("open", 0.13, 0.17, -0.36), up=0.82, tilt=-12, low=None, pupil=0.95, look=(0.08, 0.04)),
    "Blink": dict(brow=0.0, by=0.5, mouth=("smile", 0.24, 0.0, -0.34), up=-0.35, tilt=0, low=0.3, pupil=0.86, look=(0, 0)),
    "Yawn":  dict(brow=-0.2, by=0.56, mouth=("open", 0.2, 0.28, -0.36), up=0.0, tilt=-8, low=0.62, pupil=0.86, look=(0, 0.1)),
}
EYES = [(-0.34, 0.16), (0.34, 0.16)]


def g(d, s):
    return np.exp(-(d / s) ** 2)


def head(mood):
    M = MOODS[mood]
    C = np.array(HEADC)
    RAD = np.array(HEADR)
    o = rlib.uv_sphere("head", R(*HEADC), 1.0, (112, 72), RS(*HEADR))
    rlib.select_only(o)
    co = rlib.verts_np(o)
    rob = np.stack([-co[:, 0], co[:, 2], co[:, 1]], 1)  # Roblox space
    q = (rob - C) / RAD                                   # unit sphere coords
    x, y, z = q[:, 0], q[:, 1], q[:, 2]
    front = rlib.smooth(-0.05, 0.35, z)
    disp = np.zeros(len(q))
    col = np.tile(np.array(AQUA, np.float64) / 255, (len(q), 1))
    # eye sockets and the lids' bed
    for ex, ey in EYES:
        d = np.hypot(x - ex, y - ey)
        disp -= 0.13 * g(d, 0.2)
        col = rlib.mix(col, np.array(AQUA_DK) / 255, 0.35 * g(d, 0.24) * front)
    # brow ridge (tilted per mood: + = inner ends down = mad)
    ax = np.abs(x)
    yb = M["by"] - M["brow"] * (0.34 - ax) * 0.55
    disp += 0.07 * g(y - yb, 0.07) * g(ax - 0.34, 0.24)
    col = rlib.mix(col, np.array(AQUA_DK) / 255, 0.4 * g(y - yb - 0.02, 0.05) * g(ax - 0.34, 0.2) * front)
    # cheek mass + blush, muzzle
    cy = -0.12 + (0.06 if mood == "Mad" else 0.0)
    for s in (-1, 1):
        dc = np.hypot(x - s * 0.44, y - cy)
        disp += (0.1 if mood == "Mad" else 0.075) * g(dc, 0.2)
        col = rlib.mix(col, np.array((255, 140, 165)) / 255, 0.4 * g(dc, 0.15) * front)
    disp += 0.06 * g(np.hypot(x, y + 0.28), 0.3)
    # mouth
    kind, rx, ry, my = M["mouth"]
    inside = np.zeros(len(q))
    if kind == "smile":
        ym = my + 1.1 * x ** 2
        w = rlib.smooth(rx + 0.04, rx - 0.04, ax)
        disp -= 0.06 * g(y - ym, 0.025) * w
        disp += 0.025 * (g(y - ym - 0.05, 0.025) + g(y - ym + 0.05, 0.025)) * w      # lips
        col = rlib.mix(col, np.array((30, 60, 70)) / 255, g(y - ym, 0.018) * w * front)
        for s in (-1, 1):                                                         # dimpled corners
            disp -= 0.03 * g(np.hypot(x - s * rx, y - (my + 1.1 * rx ** 2)), 0.04)
    else:
        wob = 1.0 + (0.08 * np.sin(x * 40) if mood == "Panic" else 0)
        e = np.sqrt(((x) / rx) ** 2 + ((y - my) / (ry * wob)) ** 2)
        inside = np.clip(1 - e, 0, 1)
        disp -= 0.28 * np.sqrt(inside) * front
        disp += 0.045 * g(e - 1.0, 0.16) * front                                     # soft lips round it
        lip = g(e - 1.0, 0.1) * front
        col = rlib.mix(col, np.array((70, 170, 180)) / 255, 0.5 * lip)
        mouth_c = np.array((110, 25, 45)) / 255
        col = rlib.mix(col, mouth_c, (e < 0.98) * front)
        tongue = (e < 0.95) & (y < my - ry * 0.25)
        col = rlib.mix(col, np.array((240, 100, 130)) / 255, tongue * front)
        if mood == "Mad":                                                        # gums + a row of top teeth
            gum = (e < 0.97) & (y > my + ry * 0.55)
            col = rlib.mix(col, np.array((235, 110, 140)) / 255, gum * front)
            teeth = (e < 0.9) & (y > my + ry * 0.25) & (y <= my + ry * 0.6) & (np.sin(x * 55) > -0.85)
            col = rlib.mix(col, np.array((250, 250, 240)) / 255, teeth * front)
            disp += 0.05 * teeth * front
    disp *= front
    newq = q * (1 + disp)[:, None]
    newrob = C + newq * RAD
    rlib.set_verts(o, np.stack([-newrob[:, 0], newrob[:, 2], newrob[:, 1]], 1))
    painted_c = col
    done(o, AQUA, SKIN, 0, 1, True, False, 0.0)
    cc = np.ones((len(q), 4), np.float32)
    cc[:, :3] = painted_c
    o.data.color_attributes["Col"].data.foreach_set("color", cc.ravel())
    keep = np.clip(np.abs(painted_c - np.array(AQUA) / 255).sum(1) * 4, 0, 1)  # the painted face stays on top
    flow_paint(o, "Skin", keep)
    o["flow_skip"] = 1
    painted(o)
    rr = np.full((len(q), 4), MAT_ROUGH[SKIN], np.float32)
    rr[:, 0] = np.where(inside > 0, 0.3, MAT_ROUGH[SKIN])  # a wet inner mouth
    o.data.color_attributes["Rough"].data.foreach_set("color", np.repeat(rr[:, :1], 4, 1).ravel())
    # pores on the head (high only)
    for i in range(140):
        a, b = random.uniform(-1.4, 1.4), random.uniform(-1.2, 1.2)
        p = np.array((math.sin(a) * math.cos(b), math.sin(b), math.cos(a) * math.cos(b)))
        if p[2] > 0.5 and abs(p[1] + 0.3) < 0.25:
            continue
        ball(random.uniform(0.006, 0.013), tuple(C + p * RAD * 1.0), AQUA, SKIN, seg=(6, 4), detail=True)
    # eyes: big wet eyeballs in the sockets, with lids
    for ex, ey in EYES:
        p = np.array((ex, ey, math.sqrt(1 - ex * ex - ey * ey)))
        ec = C + p * RAD * 0.84
        fwd = p * RAD + np.array((0, 0, 0.55))
        fwd = fwd / np.linalg.norm(fwd)
        look = np.array((M["look"][0] * (1 if ex < 0 else 1), M["look"][1], 0))
        fl = fwd + look
        fl = fl / np.linalg.norm(fl)
        er = 0.16
        eb = rlib.uv_sphere("eye", R(*ec), er, (72, 52))
        rlib.select_only(eb)
        done(eb, (250, 250, 245), EYE, 0, 1, True, False, 0.0)
        rlib.eye_paint(eb, R(*ec), R(*fl), (255, 170, 40), (150, 80, 20), pupil=(12, 10, 14), sclera=(252, 252, 246),
                       iris_cos=0.72, pupil_cos=M["pupil"])
        mat = np.full(len(eb.data.vertices) * 4, EYE / 8 + 0.0625, np.float32)
        eb.data.color_attributes["Mat"].data.foreach_set("color", mat)
        fb = Vector(R(*fwd))
        for which, keep in (("up", M["up"]), ("low", M["low"])):
            if keep is None:
                continue
            lid = rlib.lid_cap("lid", (0, 0, 0), er * 1.1, keep, (40, 24))
            tilt = D(M["tilt"]) * (1 if ex < 0 else -1)
            rot = Matrix.Rotation(tilt + (math.pi if which == "low" else 0), 4, fb)
            lid.matrix_world = Matrix.Translation(Vector(R(*ec))) @ rot
            painted(done(lid, (28, 160, 158), SKIN, 0, 1, True, False, 0.02))
    return finish("AlienBlaster_Head_" + mood, 2600, uv_angle=50)


for mood in MOODS:
    head(mood)


# ================================================================== small face pictures (parts look), 256 x 192
def face_png(state):
    Hh, Ww = 192, 256
    img = np.zeros((Hh, Ww, 4), np.float32)
    yy, xx = np.mgrid[0:Hh, 0:Ww].astype(np.float32)

    def ell(cx, cy, rx, ry, rgb, mask=None):
        m = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 <= 1
        if mask is not None:
            m &= mask
        img[m, :3] = np.array(rgb, np.float32) / 255
        img[m, 3] = 1
        return m

    INK, LIDC = (20, 40, 45), (24, 150, 150)
    M = MOODS[state]
    for side, ex in ((-1, 72), (1, 184)):
        rx, ry = (40, 46) if state == "Panic" else (36, 42)
        ell(ex, 84, rx + 5, ry + 5, INK)
        eye = ell(ex, 84, rx, ry, (252, 252, 246))
        if state != "Blink":
            px = ex + M["look"][0] * 60
            ell(px, 90, 20, 22, (255, 170, 40), eye)
            pr = 7 if state == "Panic" else 12
            ell(px, 90, pr, pr, (12, 10, 14), eye)
            ell(px - 7, 82, 6, 6, (255, 255, 255), eye)
            ell(px + 6, 97, 3, 3, (255, 255, 255), eye)
        up = M["up"]
        cut = 84 - ry + (1 - up) * ry  # upper lid line (keep 1 = open)
        tilt = math.tan(D(M["tilt"])) * (-side)
        ell(ex, 84, rx + 5, ry + 5, LIDC, (yy < cut + (xx - ex) * tilt) & ~(((xx - ex) / (rx + 5)) ** 2 + ((yy - 84) / (ry + 5)) ** 2 > 1))
        if M["low"] is not None:
            lcut = 84 + ry - (1 - M["low"]) * ry
            ell(ex, 84, rx + 5, ry + 5, LIDC, yy > lcut)
        by = 30 + (0.52 - M["by"]) * 60
        for k in range(14):  # a thick soft brow
            t = (k - 6.5) / 6.5
            cy = by + M["brow"] * 14 * (t * side) * -1
            ell(ex + t * 26, cy, 6, 7, INK)
    kind, rx, ry, my = M["mouth"]
    if kind == "smile":
        m = ((xx - 128) ** 2 + (yy - 138) ** 2 <= 36 ** 2) & ((xx - 128) ** 2 + (yy - 138) ** 2 >= 28 ** 2) & (yy > 150)
        img[m] = (20 / 255, 40 / 255, 45 / 255, 1)
    else:
        W, Hm = rx * 190, max(ry, 0.12) * 120
        ell(128, 160, W + 5, Hm + 5, INK)
        ell(128, 160, W, Hm, (110, 25, 45))
        ell(128, 160 + Hm * 0.55, W * 0.65, Hm * 0.5, (240, 100, 130))
        if state == "Mad":
            ell(128, 160 - Hm * 0.75, W * 0.8, Hm * 0.32, (235, 110, 140))
            for k in range(-3, 4):
                ell(128 + k * W * 0.22, 160 - Hm * 0.5, W * 0.09, Hm * 0.22, (250, 250, 240))
    if state == "Panic":
        ell(16, 60, 9, 14, (120, 210, 255))
        ell(240, 96, 9, 14, (120, 210, 255))
    rlib.save_np(img[::-1].copy(), os.path.join(OUT, "AlienBlaster_Face_%s.png" % state), None, "sRGB")


for st in MOODS:
    face_png(st)

with open(os.path.join(OUT, "guns2.json"), "w") as f:
    json.dump(INFO, f, indent=1)
print("GUNS2", json.dumps(INFO))


# ================================================================== previews (studio light, compositor final pass)
def mat_preview(lo):
    m2 = bpy.data.materials.new("P_" + lo.name)
    m2.use_nodes = True
    nt = m2.node_tree
    bs = nt.nodes.get("Principled BSDF")
    base = os.path.join(OUT, lo.name)
    t1 = nt.nodes.new("ShaderNodeTexImage")
    t1.image = bpy.data.images.load(base + "_Color.png")
    t2 = nt.nodes.new("ShaderNodeTexImage")
    t2.image = bpy.data.images.load(base + "_Normal.png")
    t2.image.colorspace_settings.name = "Non-Color"
    t3 = nt.nodes.new("ShaderNodeTexImage")
    t3.image = bpy.data.images.load(base + "_Rough.png")
    t3.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t1.outputs["Color"], bs.inputs["Base Color"])
    nt.links.new(t2.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
    nt.links.new(t3.outputs["Color"], bs.inputs["Roughness"])
    if lo.name.startswith("AlienBlaster"):  # soft subsurface flesh
        try:
            bs.inputs["Subsurface Weight"].default_value = 0.12
            bs.inputs["Subsurface Radius"].default_value = (0.3, 0.12, 0.08)
            bs.inputs["Subsurface Scale"].default_value = 0.05
        except Exception:
            pass
    lo.data.materials.clear()
    lo.data.materials.append(m2)


def studio():
    sc = bpy.context.scene
    w = bpy.data.worlds.new("Studio")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.68, 0.76, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.55
    sc.world = w
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -3))  # neutral backdrop floor
    bd = bpy.context.active_object
    bm = bpy.data.materials.new("Backdrop")
    bm.use_nodes = True
    bm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.5, 0.55, 0.62, 1)
    bm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
    bd.data.materials.append(bm)
    lights = []
    for name, energy, size, loc, col in (("Key", 500, 5, (-6, -7, 7), (1.0, 0.96, 0.9)), ("Fill", 180, 10, (8, -6, 2), (0.85, 0.9, 1.0)),
                                         ("Rim", 350, 4, (2, 8, 6), (1.0, 1.0, 1.0))):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.size, ld.color = energy, size, col
        lo = bpy.data.objects.new(name, ld)
        sc.collection.objects.link(lo)
        lights.append(lo)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            pass
    try:
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    compositor_ok = False
    try:  # compositor final pass: a little glow on the bright bits + a soft vignette-free colour lift
        tree = bpy.data.node_groups.new("Final", "CompositorNodeTree")
        sc.compositing_node_group = tree
        rl = tree.nodes.new("CompositorNodeRLayers")
        gl = tree.nodes.new("CompositorNodeGlare")
        try:
            gl.glare_type = "FOG_GLOW"
        except Exception:
            pass
        for key, val in (("Threshold", 3.0), ("Strength", 0.25), ("Mix", -0.7)):
            try:
                gl.inputs[key].default_value = val
            except Exception:
                try:
                    setattr(gl, key.lower(), val)
                except Exception:
                    pass
        out = tree.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        go = tree.nodes.new("NodeGroupOutput")
        tree.links.new(rl.outputs["Image"], gl.inputs[0])
        tree.links.new(gl.outputs[0], go.inputs[0])
        compositor_ok = out is not None
    except Exception as e:
        print("compositor skipped:", e)
    return cam, lights, compositor_ok


def aim(cam, lights, target, direction, dist, lens):
    t = Vector(target)
    cam.data.lens = lens
    cam.location = t + Vector(direction).normalized() * dist
    cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
    for l in lights:  # lights look at the subject
        l.rotation_euler = (t - l.location).to_track_quat("-Z", "Y").to_euler()


def render_panel(path, show, target, direction, dist, lens, w, h):
    for o in OBJS.values():
        o.hide_render = o.name not in show
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = path
    aim(CAM, LIGHTS, target, direction, dist, lens)
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(path)
    a = rlib.img_np(im)[:, :, :3].copy()
    os.remove(path)
    return a


def grid(panels, cols, path):
    h, w = panels[0].shape[:2]
    rows = (len(panels) + cols - 1) // cols
    sheet = np.ones((rows * h + (rows + 1) * 8, cols * w + (cols + 1) * 8, 3), np.float32) * 0.2
    for i, p in enumerate(panels):
        r, c = i // cols, i % cols
        y0 = sheet.shape[0] - (r + 1) * (h + 8)  # Blender images are bottom-up
        x0 = 8 + c * (w + 8)
        sheet[y0:y0 + h, x0:x0 + w] = p
    img = bpy.data.images.new("sheet", sheet.shape[1], sheet.shape[0])
    a = np.ones((sheet.shape[0], sheet.shape[1], 4), np.float32)
    a[:, :, :3] = sheet
    img.pixels.foreach_set(a.ravel())
    img.filepath_raw = path
    img.file_format = "JPEG"
    img.save()
    print("PREVIEW", path)


if PREVIEW or FACE_PREVIEW:
    for lo in OBJS.values():
        mat_preview(lo)
        lo.hide_render = True
    CAM, LIGHTS, COMP = studio()
    print("COMPOSITOR", COMP)
    tmp = os.path.join(OUT, "_panel.png")
    full = ["AlienBlaster", "AlienBlaster_Head_Idle"]
    if PREVIEW:
        P = [render_panel(tmp, ["Pistol"], R(0, 0.1, -0.45), (-0.9, -0.55, 0.3), 3.2, 50, 800, 450),
             render_panel(tmp, ["PumpShotgun"], R(0, 0.34, -0.84), (-0.9, -0.45, 0.3), 9.0, 50, 800, 450),
             render_panel(tmp, ["ScopedRifle"], R(0, 0.58, -1.17), (-0.9, -0.45, 0.3), 10.0, 50, 800, 450),
             render_panel(tmp, full, R(0, 0.6, -0.5), (0.75, 0.62, 0.42), 4.6, 50, 800, 450)]
        grid(P, 2, PREVIEW)
    if FACE_PREVIEW:
        F = []
        for mood in MOODS:
            F.append(render_panel(tmp, ["AlienBlaster", "AlienBlaster_Head_" + mood], R(0, 0.95, 0.2), (0.12, 1.0, 0.12), 2.6, 60, 600, 450))
        F.append(render_panel(tmp, full, R(0, 0.7, -0.5), (0.8, 0.5, 0.5), 4.2, 50, 600, 450))
        grid(F, 3, FACE_PREVIEW)
