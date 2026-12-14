# Guns 2 looks (a/guns-2, A-AI 2026-12-14; boss: pistol, pump shotgun, scoped rifle at the Sunny Bay Outdoors gun
# counter, and the living Alien Blaster from the saucer crash sites). Headless, one Blender job at a time:
#   blender -b --factory-startup --python art/blender/scripts/real/guns2.py -- <out_dir> [preview.jpg]
# Each gun: plain hard-surface parts authored in ROBLOX studs (R(x, y, z) -> Blender), painted per part (a "Col"
# attribute with a little grain), a high poly (bevels + small detail parts: serrations, screws, stipple, checkering,
# suction cups) and a low poly (decimated copy of the base parts, smart UV). Cycles bakes Color (with AO) and a tangent
# Normal map at 1024 from high to low. Grip = the origin (the fist holds it), barrel along Roblox -Z, up +Y; the
# muzzle sits where GunLook puts it. The shotgun's pump is NOT in the mesh (GunLook keeps its "Pump" part, it slides).
#   Pistol.fbx 1500-4000 tris   PumpShotgun.fbx   ScopedRifle.fbx   AlienBlaster.fbx (the Blorp Blaster) 4000-8000 tris
#   <Name>_Color.png / <Name>_Normal.png (1024; SurfaceAppearance ColorMap / NormalMap; Color also the TextureID)
#   AlienBlaster_Face_<Idle|Mad|Panic|Blink|Yawn>.png: transparent face pictures for the Face plate (FaceImages)
#   guns2.json: tris, size and box centre in Roblox axes (MeshOffset = the centre, Roblox centres imported meshes)
import sys, os, json, math, random
import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rlib  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
PREVIEW = argv[1] if len(argv) > 1 else None
os.makedirs(OUT, exist_ok=True)
random.seed(11)
rng = np.random.default_rng(11)
D = math.radians

rlib.reset()
BASE, DETAIL = [], []  # this gun's parts: base parts are in both polys, detail parts only in the high poly


def R(x, y, z):
    """Roblox studs -> Blender (Roblox X = -Blender X, Y = Blender Z, Z = Blender Y)."""
    return (-x, z, y)


def RS(sx, sy, sz):
    return (sx, sz, sy)


ROUGH = [0.55]  # roughness painted on the next parts (Rough attribute -> _Rough.png)


def colour(o, rgb, grain=0.05):
    me = o.data
    n = len(me.vertices)
    r = np.ones((n, 4), np.float32) * ROUGH[0]
    ra = me.color_attributes.new("Rough", "FLOAT_COLOR", "POINT")
    ra.data.foreach_set("color", r.ravel())
    c = np.ones((n, 4), np.float32)
    base = np.array(rgb, np.float32) / 255.0
    k = 1 + rng.normal(0, grain, (n, 1)).astype(np.float32)
    c[:, :3] = np.clip(base * k, 0, 1)
    a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", c.ravel())


def done(o, rgb, bevel=0.0, seg=2, smooth=False, detail=False, grain=0.05):
    rlib.select_only(o)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        m = o.modifiers.new("b", "BEVEL")
        m.width, m.segments, m.limit_method = bevel, seg, "ANGLE"
        bpy.ops.object.modifier_apply(modifier="b")
    for p in o.data.polygons:
        p.use_smooth = smooth
    colour(o, rgb, grain)
    (DETAIL if detail else BASE).append(o)
    return o


def box(size, at, rgb, rot=(0, 0, 0), bevel=0.025, seg=2, detail=False, grain=0.05):
    bpy.ops.mesh.primitive_cube_add(size=1, location=R(*at), rotation=rot)
    o = bpy.context.active_object
    o.scale = RS(*size)
    return done(o, rgb, bevel, seg, False, detail, grain)


def cylz(r, length, at, rgb, verts=16, r2=None, detail=False, bevel=0.0):
    """A cylinder along Roblox Z (the barrel direction)."""
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=length, location=R(*at), rotation=(D(90), 0, 0), vertices=verts)
    else:
        bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=length, location=R(*at), rotation=(D(90), 0, 0), vertices=verts)
    return done(bpy.context.active_object, rgb, bevel, 1, True, detail)


def cylx(r, length, at, rgb, verts=12, detail=False):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=length, location=R(*at), rotation=(0, D(90), 0), vertices=verts)
    return done(bpy.context.active_object, rgb, 0, 1, True, detail)


def ball(r, at, rgb, scale=(1, 1, 1), seg=(16, 10), detail=False, grain=0.04):
    o = rlib.uv_sphere("b", R(*at), r, seg, RS(*scale))
    rlib.select_only(o)
    return done(o, rgb, 0, 1, True, detail, grain)


def torusz(Rr, r, at, rgb, seg=(20, 8), axis="z", detail=False):
    rot = (D(90), 0, 0) if axis == "z" else ((0, 0, 0) if axis == "y" else (0, D(90), 0))
    bpy.ops.mesh.primitive_torus_add(major_radius=Rr, minor_radius=r, location=R(*at), rotation=rot,
                                     major_segments=seg[0], minor_segments=seg[1])
    return done(bpy.context.active_object, rgb, 0, 1, True, detail)


def tube(pts, radii, rgb, sides=10, detail=False):
    o = rlib.tube("t", [R(*p) for p in pts], radii, sides)
    rlib.select_only(o)
    return done(o, rgb, 0, 1, True, detail)


INFO = {}
LOWS = []


def finish(name, tris):
    """Base parts -> low poly (decimated, UV); base + detail -> high poly; bake; export FBX."""
    base = [o for o in BASE]
    detail = [o for o in DETAIL]
    BASE.clear()
    DETAIL.clear()
    lo_src = [rlib.duplicate(o, o.name + "_lo") for o in base]
    lo = rlib.join(lo_src, name)
    rlib.decimate(lo, tris)
    hi = rlib.join(base + detail, name + "_Hi")
    for o in (lo, hi):  # origin = the world origin = the grip (join keeps the first part's origin)
        rlib.select_only(o)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    rlib.select_only(lo)
    bpy.ops.object.shade_smooth()
    try:
        bpy.ops.object.shade_auto_smooth(angle=D(40))
    except Exception:
        pass
    rlib.smart_uv(lo, margin=0.006, angle=55)
    out = os.path.join(OUT, name)
    n = rlib.bake(lo, [hi], "NORMAL", 1024, out + "_Normal_full.png", samples=4, extrusion=0.03, ray=0.06)
    ao = rlib.bake(lo, [hi], "AO", 1024, out + "_AO_full.png", samples=16, extrusion=0.03, ray=0.06)
    c = rlib.bake(lo, [hi], "EMIT", 1024, out + "_Col_full.png", attr="Col", samples=2, extrusion=0.03, ray=0.06,
                  colorspace="sRGB")
    rr = rlib.bake(lo, [hi], "EMIT", 1024, out + "_Rough_full.png", attr="Rough", samples=2, extrusion=0.03, ray=0.06)
    rlib.save_np(np.repeat(rlib.img_np(rr)[:, :, :1], 3, 2), out + "_Rough.png", 1024, "Non-Color")
    a = rlib.img_np(ao)[:, :, :1]
    rlib.save_np(rlib.img_np(c)[:, :, :3] * (0.6 + 0.4 * np.clip(a, 0, 1)), out + "_Color.png", 1024, "sRGB")
    rlib.save_np(rlib.img_np(n)[:, :, :3], out + "_Normal.png", 1024, "Non-Color")
    for k in ("_Normal_full.png", "_AO_full.png", "_Col_full.png", "_Rough_full.png"):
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
    LOWS.append(lo)
    return lo


# ================================================================== Pistol (muzzle 0, 0.5, -1.15)
GUN = (52, 55, 64)
TEAL = (40, 180, 190)
ORANGE = (255, 130, 30)
YEL = (255, 225, 60)
BLACK = (30, 31, 35)
box((0.3, 0.3, 1.25), (0, 0.5, -0.45), GUN, bevel=0.035, seg=3)                        # slide
box((0.28, 0.22, 1.0), (0, 0.28, -0.35), TEAL, bevel=0.03, seg=3)                      # frame
box((0.27, 0.78, 0.42), (0, -0.04, 0.08), BLACK, rot=(D(14), 0, 0), bevel=0.06, seg=3)  # grip (raked back)
box((0.29, 0.06, 0.44), (0, -0.44, 0.17), TEAL, rot=(D(14), 0, 0), bevel=0.02)         # magazine base plate
box((0.31, 0.31, 0.1), (0, 0.5, -1.1), ORANGE, bevel=0.03)                             # orange tip
cylz(0.065, 0.06, (0, 0.5, -1.16), BLACK, verts=12)                                     # bore
torusz(0.16, 0.025, (0, 0.13, -0.33), GUN, axis="x")                                    # trigger guard
box((0.06, 0.2, 0.07), (0, 0.2, -0.26), (200, 205, 215), rot=(D(-15), 0, 0), bevel=0.015)  # trigger
box((0.06, 0.07, 0.08), (0, 0.69, -1.0), YEL, bevel=0.01)                              # front sight
box((0.24, 0.07, 0.08), (0, 0.69, 0.1), GUN, bevel=0.01)                                # rear sight
box((0.12, 0.08, 0.14), (0, 0.48, 0.24), GUN, bevel=0.02)                               # hammer
for i in range(7):                                                                      # slide serrations (high only)
    for s in (-1, 1):
        box((0.02, 0.2, 0.025), (s * 0.15, 0.5, 0.0 + i * 0.03), BLACK, bevel=0, detail=True)
for i in range(6):                                                                      # grip stipple dots (high only)
    for j in range(4):
        for s in (-1, 1):
            ball(0.018, (s * 0.135, 0.18 - i * 0.1, -0.03 + j * 0.08 + (0.18 - i * 0.1) * -0.25), BLACK, seg=(6, 4), detail=True)
for z in (-0.6, -0.1):                                                                  # frame pins
    for s in (-1, 1):
        cylx(0.025, 0.3, (0, 0.3, z), (180, 185, 190), verts=8, detail=True)
finish("Pistol", 2600)

# ================================================================== Pump Shotgun (muzzle 0, 0.56, -3.4)
WOOD = (176, 112, 62)
RED = (210, 60, 50)
STEEL = (150, 158, 170)
box((0.34, 0.42, 1.0), (0, 0.42, -0.3), GUN, bevel=0.03, seg=3)                        # receiver
cylz(0.1, 2.6, (0, 0.56, -2.1), STEEL, verts=18)                                        # barrel
cylz(0.09, 2.2, (0, 0.33, -1.9), GUN, verts=14)                                         # magazine tube
cylz(0.105, 0.08, (0, 0.56, -3.37), GUN, verts=18)                                      # muzzle band
cylz(0.06, 0.05, (0, 0.56, -3.42), BLACK, verts=12)                                     # bore
box((0.06, 0.06, 0.06), (0, 0.69, -3.3), YEL, bevel=0.01)                               # bead
box((0.3, 0.5, 1.3), (0, 0.3, 0.85), RED, rot=(D(-10), 0, 0), bevel=0.06, seg=3)       # stock
box((0.32, 0.62, 0.12), (0, 0.2, 1.52), BLACK, rot=(D(-10), 0, 0), bevel=0.03)        # recoil pad
box((0.26, 0.62, 0.36), (0, 0.0, 0.18), RED, rot=(D(14), 0, 0), bevel=0.06, seg=3)    # pistol grip
torusz(0.17, 0.025, (0, 0.12, -0.3), GUN, axis="x")                                     # trigger guard
box((0.06, 0.2, 0.07), (0, 0.2, -0.24), (200, 205, 215), rot=(D(-15), 0, 0), bevel=0.015)
box((0.36, 0.14, 0.4), (0, 0.4, -0.1), (60, 64, 74), bevel=0.02)                       # ejection port block
for i in range(4):                                                                      # side saddle shells
    cylx(0.055, 0.08, (0.19, 0.38 - 0.0, -0.55 + i * 0.13), (220, 40, 40), verts=10)
    cylx(0.057, 0.02, (0.23, 0.38, -0.55 + i * 0.13), (230, 180, 60), verts=10)
for i in range(5):                                                                      # receiver screws + stock lines (high)
    cylx(0.02, 0.36, (0, 0.5, -0.7 + i * 0.18), (190, 195, 200), verts=8, detail=True)
for i in range(6):
    box((0.31, 0.015, 0.9), (0, 0.18 + i * 0.05, 0.85), (150, 45, 40), rot=(D(-10), 0, 0), bevel=0, detail=True)
finish("PumpShotgun", 3600)

# ================================================================== Scoped Rifle (muzzle 0, 0.55, -4.1)
WOOD2 = (150, 96, 52)
DARK = (40, 44, 52)
box((0.3, 0.36, 1.6), (0, 0.42, -0.5), WOOD2, bevel=0.05, seg=3)                       # fore stock
box((0.3, 0.55, 1.4), (0, 0.3, 0.9), WOOD2, rot=(D(-8), 0, 0), bevel=0.07, seg=3)     # butt stock
box((0.26, 0.2, 0.6), (0, 0.66, 0.85), WOOD2, rot=(D(-8), 0, 0), bevel=0.06, seg=3)   # cheek rest
box((0.32, 0.6, 0.12), (0, 0.22, 1.58), BLACK, rot=(D(-8), 0, 0), bevel=0.03)        # pad
box((0.24, 0.55, 0.34), (0, 0.02, 0.15), WOOD2, rot=(D(16), 0, 0), bevel=0.06, seg=3) # wrist grip
box((0.26, 0.22, 0.9), (0, 0.58, -0.45), DARK, bevel=0.03)                             # action
cylz(0.075, 3.0, (0, 0.55, -2.6), STEEL, verts=16, r2=0.06)                             # barrel (tapers)
cylz(0.075, 0.12, (0, 0.55, -4.05), DARK, verts=16)                                     # muzzle crown
cylz(0.035, 0.05, (0, 0.55, -4.12), BLACK, verts=10)
cylz(0.14, 1.1, (0, 0.92, -0.7), DARK, verts=20)                                        # scope tube
cylz(0.2, 0.32, (0, 0.92, -1.35), DARK, verts=20, r2=0.14)                              # objective bell
cylz(0.17, 0.25, (0, 0.92, -0.05), DARK, verts=20, r2=0.13)                             # eyepiece
cylz(0.19, 0.03, (0, 0.92, -1.52), (90, 200, 255), verts=20)                            # front lens
cylz(0.14, 0.03, (0, 0.92, 0.08), (90, 200, 255), verts=20)                             # back lens
cylx(0.06, 0.36, (0, 0.92, -0.7), DARK, verts=12)                                       # windage turret
box((0.08, 0.16, 0.08), (0, 1.08, -0.7), DARK, bevel=0.02)                              # elevation turret
for z in (-1.0, -0.4):                                                                  # rings
    torusz(0.15, 0.03, (0, 0.92, z), GUN)
    box((0.1, 0.22, 0.1), (0, 0.76, z), GUN, bevel=0.015)
cylx(0.025, 0.3, (-0.18, 0.62, -0.15), STEEL, verts=8)                                  # bolt handle (right side)
ball(0.05, (-0.33, 0.6, -0.15), (60, 60, 66), seg=(10, 6))
torusz(0.16, 0.025, (0, 0.14, -0.3), GUN, axis="x")                                     # trigger guard
box((0.06, 0.2, 0.07), (0, 0.22, -0.24), (200, 205, 215), rot=(D(-15), 0, 0), bevel=0.015)
box((0.05, 0.08, 0.05), (0, 0.22, -1.2), STEEL, bevel=0.01)                             # sling swivels
box((0.05, 0.08, 0.05), (0, 0.06, 1.25), STEEL, bevel=0.01)
for i in range(6):                                                                      # grip checkering (high)
    for j in range(3):
        for s in (-1, 1):
            box((0.02, 0.05, 0.05), (s * 0.12, 0.2 - i * 0.07, 0.06 + j * 0.08 + i * 0.02), (120, 76, 40),
                rot=(D(45), 0, 0), bevel=0, detail=True)
for i in range(10):                                                                     # turret knurls (high)
    a = i / 10 * math.tau
    box((0.02, 0.15, 0.02), (math.cos(a) * 0.08, 1.08, -0.7 + math.sin(a) * 0.08), (70, 74, 82), bevel=0, detail=True)
finish("ScopedRifle", 3800)

# ================================================================== Blorp Blaster ("AlienBlaster"; our own creature,
# boss style notes 2026-12-14): the gun IS a rubbery aqua alien. Neck = the handle (origin), big round head on top of
# the hand with its face pad looking BACK (+Z, the face picture goes on it, Face plate 0, 0.86, 0.6), floppy leaf
# antennae, the body runs forward as the barrel under a magenta / yellow banded shell with glowing vents, nozzle
# at (0, 0.55, -1.6).
ROUGH[0] = 0.5  # animated-film creature skin: soft flesh, not a plastic shine (boss 2026-12-14 "no toy")


def painted(o, warm=(1.0, 0.55, 0.5)):
    """Painted cartoon shading on the skin: lighter on top, darker and warmer (soft subsurface feel) underneath."""
    co = rlib.verts_np(o) + np.array(o.location)
    nr = rlib.normals_np(o)
    c = np.empty(len(co) * 4, np.float32)
    o.data.color_attributes["Col"].data.foreach_get("color", c)
    c = c.reshape(-1, 4)
    up = np.clip(nr[:, 2], -1, 1)[:, None]
    light = 0.86 + 0.24 * up
    under = np.clip(-up, 0, 1)
    c[:, :3] = np.clip(c[:, :3] * light * (1 - 0.25 * under) + np.array(warm) * 0.25 * under * c[:, :3], 0, 1)
    o.data.color_attributes["Col"].data.foreach_set("color", c.ravel())


def marble(o):
    """Psychedelic marbled / tie-dye swirl (pinks, purples, oranges) painted per vertex on the shell."""
    co = rlib.verts_np(o) + np.array(o.location)
    n = rlib.noise3(co, 3.0, 2)
    t = np.sin(co[:, 1] * 9 + co[:, 0] * 5 + n * 5) * 0.5 + 0.5
    u = np.sin(co[:, 2] * 11 - co[:, 1] * 4 + n * 4) * 0.5 + 0.5
    pink, purple, orange = np.array((1.0, 0.35, 0.72)), np.array((0.6, 0.28, 0.95)), np.array((1.0, 0.6, 0.2))
    col = pink * (1 - t)[:, None] + purple * t[:, None]
    col = col * (1 - u * 0.7)[:, None] + orange * (u * 0.7)[:, None]
    c = np.ones((len(co), 4), np.float32)
    c[:, :3] = col
    o.data.color_attributes["Col"].data.foreach_set("color", c.ravel())
    r = np.ones((len(co), 4), np.float32) * 0.25  # a pearly, slightly iridescent shell
    o.data.color_attributes["Rough"].data.foreach_set("color", r.ravel())


def tip_light(o, axis_pt, rgb_lo, rgb_hi):
    """Lighter where thin (antenna tips): blend toward rgb_hi with distance from axis_pt."""
    co = rlib.verts_np(o) + np.array(o.location)
    d = np.linalg.norm(co - np.array(axis_pt), axis=1)
    k = np.clip(d / max(d.max(), 1e-5), 0, 1)[:, None]
    c = np.ones((len(co), 4), np.float32)
    c[:, :3] = (np.array(rgb_lo) / 255) * (1 - k) + (np.array(rgb_hi) / 255) * k
    o.data.color_attributes["Col"].data.foreach_set("color", c.ravel())


AQUA = (40, 210, 200)
AQUA2 = (30, 175, 170)
MAG = (230, 60, 160)
YELL = (255, 210, 50)
CREAM = (255, 240, 200)
VENT = (150, 255, 90)
ORANGE2 = (255, 140, 40)
tube([(0, -0.38, 0.2), (0, -0.2, 0.14), (0, 0.05, 0.1), (0, 0.3, 0.12), (0, 0.55, 0.15)],
     [0.15, 0.17, 0.17, 0.18, 0.22], AQUA2, sides=16)                                    # neck = handle
painted(BASE[-1])
painted(ball(0.55, (0, 0.88, 0.15), AQUA, scale=(1.0, 0.85, 0.75), seg=(32, 20)))       # big round head (cartoon-big)
ball(0.4, (0, 0.88, 0.33), (110, 235, 225), scale=(1.0, 0.8, 0.55), seg=(28, 16))        # face pad (lighter)
painted(ball(0.5, (0, 0.6, -0.65), AQUA, scale=(0.7, 0.55, 1.5), seg=(28, 18)))         # barrel body
ball(0.5, (0, 0.42, -0.65), CREAM, scale=(0.5, 0.3, 1.2), seg=(24, 12))                 # belly
shell = ball(0.5, (0, 0.8, -0.72), MAG, scale=(0.66, 0.4, 1.3), seg=(48, 28))            # marbled back shell
marble(shell)
for k in range(3):                                                                      # glowing vents
    for x in (-0.33, 0.33):
        ball(0.05, (x, 0.62, -0.35 - k * 0.35), VENT, seg=(10, 6))
cylz(0.17, 0.3, (0, 0.55, -1.42), AQUA, verts=24, r2=0.15)                              # snout
torusz(0.15, 0.04, (0, 0.55, -1.58), VENT, seg=(24, 10))                                # glowing nozzle lips
cylz(0.11, 0.04, (0, 0.55, -1.6), (20, 60, 40), verts=20)
for x in (-1, 1):                                                                       # floppy leaf antennae
    ant = tube([(x * 0.2, 1.15, 0.1), (x * 0.32, 1.35, 0.12), (x * 0.45, 1.5, 0.1)], [0.08, 0.07, 0.04], AQUA, sides=10)
    tip_light(ant, R(x * 0.2, 1.15, 0.1), AQUA, (170, 255, 245))
    ball(0.09, (x * 0.47, 1.52, 0.1), ORANGE2, seg=(14, 10))
for x in (-1, 1):                                                                       # little arms holding on
    tube([(x * 0.3, 0.45, -0.2), (x * 0.38, 0.3, -0.35), (x * 0.3, 0.22, -0.5)], [0.07, 0.06, 0.045], AQUA2, sides=10)
for k in range(5):                                                                      # faint wrinkles at the neck joint (high)
    torusz(0.2 - k * 0.005, 0.012, (0, 0.42 + k * 0.05, 0.13), AQUA2, seg=(20, 5), axis="y", detail=True)
for i in range(90):                                                                     # pores and dents on the head (high)
    a = random.uniform(0, math.tau)
    b = random.uniform(-1.2, 1.2)
    ball(random.uniform(0.008, 0.018), (math.cos(a) * math.cos(b) * 0.55, 0.88 + math.sin(b) * 0.46, 0.15 + math.sin(a) * math.cos(b) * 0.41),
         AQUA, seg=(6, 4), detail=True)
for i in range(40):                                                                     # skin bumps (high)
    a = random.uniform(0, math.tau)
    zz = random.uniform(-1.1, 0.0)
    ball(random.uniform(0.015, 0.035), (math.cos(a) * 0.34, 0.6 + math.sin(a) * 0.26, zz), AQUA, seg=(8, 5), detail=True)
for i in range(6):                                                                      # belly suction cups (high)
    for x in (-1, 1):
        torusz(0.035, 0.01, (x * 0.12, 0.3, -0.2 - i * 0.17), (230, 215, 180), seg=(10, 5), detail=True)
finish("AlienBlaster", 6500)


# ================================================================== face pictures (transparent PNG, 256 x 192)
def face_png(state):
    Hh, Ww = 192, 256
    img = np.zeros((Hh, Ww, 4), np.float32)
    yy, xx = np.mgrid[0:Hh, 0:Ww].astype(np.float32)

    def ellipse(cx, cy, rx, ry, rgb, a=1.0):
        m = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 <= 1
        img[m, :3] = np.array(rgb, np.float32) / 255
        img[m, 3] = a

    def bar(cx, cy, w, h, ang, rgb):
        c, s = math.cos(ang), math.sin(ang)
        u = (xx - cx) * c + (yy - cy) * s
        v = -(xx - cx) * s + (yy - cy) * c
        m = (np.abs(u) <= w / 2) & (np.abs(v) <= h / 2)
        img[m, :3] = np.array(rgb, np.float32) / 255
        img[m, 3] = 1

    INK = (30, 40, 30)
    for side, ex in ((-1, 77), (1, 179)):
        big = state == "Panic"
        rx, ry = (36, 44) if big else (32, 40)
        ellipse(ex, 80, rx + 4, ry + 4, INK)
        ellipse(ex, 80, rx, ry, (255, 255, 255))
        if state == "Blink":
            img[(yy > 36) & (yy < 124) & (((xx - ex) / (rx + 5)) ** 2 + ((yy - 80) / (ry + 5)) ** 2 <= 1)] = (40 / 255, 210 / 255, 200 / 255, 1)
            bar(ex, 86, 50, 6, 0, INK)
        else:
            pr = 9 if big else 17
            ellipse(ex + (0 if state != "Idle" else 4), 86, pr, pr, INK)
            ellipse(ex - pr * 0.35, 80, pr * 0.35, pr * 0.35, (255, 255, 255))
            lid = {"Mad": 0.42, "Yawn": 0.6, "Idle": 0.08}.get(state, 0)
            if lid:
                cut = 80 - ry + lid * ry * 2
                m = (yy < cut) & (((xx - ex) / (rx + 5)) ** 2 + ((yy - 80) / (ry + 5)) ** 2 <= 1)
                img[m] = (40 / 255, 210 / 255, 200 / 255, 1)
        tilt = {"Mad": 0.45, "Panic": -0.4}.get(state, 0.0) * side
        bar(ex, 22 if state != "Mad" else 34, 56, 10, tilt, INK)
    if state == "Mad":  # yelling: wide open mouth, top teeth, tongue
        ellipse(128, 158, 64, 32, INK)
        ellipse(128, 176, 34, 14, (240, 90, 120))
        bar(128, 134, 96, 12, 0, (255, 255, 255))
        for k in (-30, -10, 10, 30):
            bar(128 + k, 134, 3, 12, 0, INK)
    elif state == "Panic":  # wobbly O + sweat
        ellipse(128, 160, 20, 26, INK)
        ellipse(128, 166, 12, 12, (220, 70, 90))
        ellipse(18, 70, 9, 14, (120, 210, 255))
        ellipse(238, 100, 9, 14, (120, 210, 255))
    elif state == "Yawn":
        ellipse(128, 158, 26, 32, INK)
        ellipse(128, 170, 16, 12, (220, 70, 90))
    else:  # a small smile
        m = ((xx - 128) ** 2 + (yy - 140) ** 2 <= 34 ** 2) & ((xx - 128) ** 2 + (yy - 140) ** 2 >= 27 ** 2) & (yy > 150)
        img[m] = (30 / 255, 40 / 255, 30 / 255, 1)
    rlib.save_np(img[::-1].copy(), os.path.join(OUT, "AlienBlaster_Face_%s.png" % state), None, "sRGB")


for st in ("Idle", "Mad", "Panic", "Blink", "Yawn"):
    face_png(st)

with open(os.path.join(OUT, "guns2.json"), "w") as f:
    json.dump(INFO, f, indent=1)
print("GUNS2", json.dumps(INFO))

# ================================================================== preview (final render, not for upload)
if PREVIEW:
    for lo in LOWS:
        m2 = bpy.data.materials.new("P_" + lo.name)
        m2.use_nodes = True
        nt = m2.node_tree
        bs = nt.nodes.get("Principled BSDF")
        t1 = nt.nodes.new("ShaderNodeTexImage")
        t1.image = bpy.data.images.load(os.path.join(OUT, lo.name + "_Color.png"))
        t2 = nt.nodes.new("ShaderNodeTexImage")
        t2.image = bpy.data.images.load(os.path.join(OUT, lo.name + "_Normal.png"))
        t2.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(t1.outputs["Color"], bs.inputs["Base Color"])
        nt.links.new(t2.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
        bs.inputs["Roughness"].default_value = 0.5
        lo.data.materials.clear()
        lo.data.materials.append(m2)
    # the Blorp Blaster big in front, its face to the camera; the three counter guns in a row behind
    spots = {"Pistol": (-5.6, 4.0, 0.6), "PumpShotgun": (-1.4, 4.0, 0.4), "ScopedRifle": (4.6, 4.0, 0.4), "AlienBlaster": (0.6, -4.2, -0.2)}
    for lo in LOWS:
        lo.location = spots[lo.name]
        lo.rotation_euler = (0, 0, D(-90) if lo.name != "AlienBlaster" else D(150))  # side-on; the blaster looks at you
        if lo.name == "AlienBlaster":
            lo.scale = (2.4, 2.4, 2.4)
    # the Idle face picture on a plane behind the blaster (in game it is a SurfaceGui on the Face plate)
    bl = [o for o in LOWS if o.name == "AlienBlaster"][0]
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
    fp = bpy.context.active_object
    fp.scale = (0.9, 0.75, 1)
    fp.rotation_euler = (D(90), 0, 0)
    bpy.ops.object.transform_apply(rotation=True, scale=True)
    fp.location = R(0, 0.88, 0.62)
    fp.parent = bl
    fm = bpy.data.materials.new("Face")
    fm.use_nodes = True
    try:
        fm.blend_method = "BLEND"
    except Exception:
        pass
    ft = fm.node_tree
    fb = ft.nodes.get("Principled BSDF")
    ti = ft.nodes.new("ShaderNodeTexImage")
    ti.image = bpy.data.images.load(os.path.join(OUT, "AlienBlaster_Face_Idle.png"))
    ft.links.new(ti.outputs["Color"], fb.inputs["Base Color"])
    ft.links.new(ti.outputs["Alpha"], fb.inputs["Alpha"])
    fp.data.materials.append(fm)
    scn = bpy.context.scene
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.78, 1.0, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    scn.world = world
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (D(50), 0, D(-30))
    scn.collection.objects.link(sun)
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, -1.2))
    floor = bpy.context.active_object
    flm = bpy.data.materials.new("floor")
    flm.use_nodes = True
    flm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.62, 0.5, 0.32, 1)
    floor.data.materials.append(flm)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 30
    cam.location = (0.2, -13.5, 3.4)
    cam.rotation_euler = (D(78), 0, 0)
    scn.collection.objects.link(cam)
    scn.camera = cam
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scn.render.engine = eng
            break
        except TypeError:
            pass
    scn.render.resolution_x, scn.render.resolution_y = 1600, 900
    scn.render.image_settings.file_format = "JPEG"
    scn.render.image_settings.quality = 88
    scn.render.filepath = PREVIEW
    try:
        scn.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    bpy.ops.render.render(write_still=True)
    print("PREVIEW", PREVIEW)
