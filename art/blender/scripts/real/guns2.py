# Guns 2 looks (a/guns-2, A-AI 2026-12-14; boss: pistol, pump shotgun, scoped rifle at the Sunny Bay Outdoors gun
# counter, and the living Alien Blaster from the saucer crash sites). Headless, one Blender job at a time:
#   blender -b --factory-startup --python art/blender/scripts/real/guns2.py -- <out_dir> [preview.jpg]
# Each gun: plain hard-surface parts authored in ROBLOX studs (R(x, y, z) -> Blender), painted per part (a "Col"
# attribute with a little grain), a high poly (bevels + small detail parts: serrations, screws, stipple, checkering,
# suction cups) and a low poly (decimated copy of the base parts, smart UV). Cycles bakes Color (with AO) and a tangent
# Normal map at 1024 from high to low. Grip = the origin (the fist holds it), barrel along Roblox -Z, up +Y; the
# muzzle sits where GunLook puts it. The shotgun's pump is NOT in the mesh (GunLook keeps its "Pump" part, it slides).
#   Pistol.fbx 1500-4000 tris   PumpShotgun.fbx   ScopedRifle.fbx   AlienBlaster.fbx 4000-8000 tris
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


def colour(o, rgb, grain=0.05):
    me = o.data
    n = len(me.vertices)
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
    rot = (D(90), 0, 0) if axis == "z" else (0, D(90), 0)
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
    a = rlib.img_np(ao)[:, :, :1]
    rlib.save_np(rlib.img_np(c)[:, :, :3] * (0.6 + 0.4 * np.clip(a, 0, 1)), out + "_Color.png", 1024, "sRGB")
    rlib.save_np(rlib.img_np(n)[:, :, :3], out + "_Normal.png", 1024, "Non-Color")
    for k in ("_Normal_full.png", "_AO_full.png", "_Col_full.png"):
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

# ================================================================== Alien Blaster (muzzle 0, 0.6, -1.8; face 0, 0.72, 0.3)
LIME = (130, 235, 90)
LIME2 = (100, 205, 70)
PURPLE = (150, 90, 220)
PINK = (255, 120, 200)
GLOW = (90, 255, 170)
ball(0.5, (0, 0.62, -0.55), LIME, scale=(1.0, 0.95, 1.65), seg=(32, 20))               # squishy body
ball(0.4, (0, 0.36, -0.6), PURPLE, scale=(1.0, 0.6, 1.6), seg=(28, 16))                 # belly
ball(0.33, (0, 0.74, 0.12), (175, 250, 140), scale=(1.15, 0.9, 0.45), seg=(24, 14))     # face pad (lighter)
cylz(0.22, 0.55, (0, 0.6, -1.42), LIME, verts=24, r2=0.17)                              # snout
torusz(0.17, 0.05, (0, 0.6, -1.7), GLOW, seg=(24, 10))                                  # glowing lips
cylz(0.13, 0.04, (0, 0.6, -1.72), (20, 60, 40), verts=20)                               # mouth hole
tube([(0, 0.2, -0.2), (0, -0.05, -0.05), (0, -0.3, 0.05), (0, -0.42, 0.18), (0, -0.38, 0.3)],
     [0.17, 0.16, 0.15, 0.12, 0.07], LIME2, sides=14)                                    # tail curled down = the grip
for s in (-1, 1):
    tube([(s * 0.18, 1.0, -0.35), (s * 0.24, 1.25, -0.3), (s * 0.34, 1.45, -0.22)], [0.05, 0.04, 0.03], LIME, sides=8)  # antennae
    ball(0.09, (s * 0.36, 1.5, -0.2), PINK, seg=(14, 10))                               # bulb tips
    tube([(s * 0.42, 0.5, -0.75), (s * 0.55, 0.32, -0.85), (s * 0.5, 0.18, -1.0)], [0.08, 0.07, 0.05], LIME2, sides=10)  # stubby arms
    ball(0.07, (s * 0.5, 0.17, -1.03), LIME2, seg=(12, 8))
    for k in range(3):                                                                  # purple spots
        ball(0.08 - k * 0.015, (s * (0.46 - k * 0.04), 0.75 + k * 0.08, -0.7 - k * 0.25), PURPLE, scale=(0.4, 1, 1), seg=(12, 8))
for i in range(8):                                                                      # belly suction cups (high)
    for s in (-1, 1):
        torusz(0.04, 0.012, (s * 0.15, 0.13, -0.15 - i * 0.16), (190, 140, 240), seg=(10, 5), axis="z", detail=True)
for i in range(30):                                                                     # skin bumps (high)
    a = random.uniform(0, math.tau)
    zz = random.uniform(-1.2, 0.0)
    ball(random.uniform(0.02, 0.04), (math.cos(a) * 0.47, 0.62 + math.sin(a) * 0.45, zz), LIME, seg=(8, 5), detail=True)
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
            img[(yy > 36) & (yy < 124) & (((xx - ex) / (rx + 5)) ** 2 + ((yy - 80) / (ry + 5)) ** 2 <= 1)] = (130 / 255, 235 / 255, 90 / 255, 1)
            bar(ex, 86, 50, 6, 0, INK)
        else:
            pr = 9 if big else 17
            ellipse(ex + (0 if state != "Idle" else 4), 86, pr, pr, INK)
            ellipse(ex - pr * 0.35, 80, pr * 0.35, pr * 0.35, (255, 255, 255))
            lid = {"Mad": 0.42, "Yawn": 0.6, "Idle": 0.08}.get(state, 0)
            if lid:
                cut = 80 - ry + lid * ry * 2
                m = (yy < cut) & (((xx - ex) / (rx + 5)) ** 2 + ((yy - 80) / (ry + 5)) ** 2 <= 1)
                img[m] = (130 / 255, 235 / 255, 90 / 255, 1)
        tilt = {"Mad": 0.45, "Panic": -0.4}.get(state, 0.0) * side
        bar(ex, 22 if state != "Mad" else 34, 56, 10, tilt, INK)
    if state == "Mad":  # gritted teeth
        bar(128, 160, 100, 30, 0, INK)
        bar(128, 160, 90, 20, 0, (255, 255, 255))
        for k in (-30, -10, 10, 30):
            bar(128 + k, 160, 3, 20, 0, INK)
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
    spots = {"Pistol": (-6.9, 0, 0.2), "PumpShotgun": (-2.2, 0, 0.0), "ScopedRifle": (4.0, 0, 0.0), "AlienBlaster": (7.6, 0, 0.1)}
    for lo in LOWS:
        lo.location = spots[lo.name]
        lo.rotation_euler = (0, 0, D(-90) if lo.name != "AlienBlaster" else D(-140))  # side-on (blaster shows its face)
    # the Idle face picture on a plane behind the blaster (in game it is a SurfaceGui on the Face plate)
    bl = [o for o in LOWS if o.name == "AlienBlaster"][0]
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
    fp = bpy.context.active_object
    fp.scale = (0.8, 0.6, 1)
    fp.rotation_euler = (D(90), 0, 0)
    bpy.ops.object.transform_apply(rotation=True, scale=True)
    fp.location = R(0, 0.72, 0.33)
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
