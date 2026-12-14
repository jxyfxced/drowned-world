# Held items, real PBR looks (a/pbr-held, A-AI 2026-12-14; boss: items looked like "just a color drawn on a 3D model",
# "not cheap still needs to look good", nothing slop, realistic). Step 1 of the game-wide "toy look" pass.
# Headless, one Blender job at a time on this PC:
#   blender -b --factory-startup --python art/blender/scripts/real/heldpbr.py -- <out_dir> [Item,Item,...]
# Every item: one mesh, real UVs (smart project + pack, even texel density) and 4 baked maps for a SurfaceAppearance:
#   <Name>_Color.png (sRGB, light AO multiply), _Normal.png (OpenGL tangent), _Rough.png, _Metal.png; 1024 px,
#   plus _512 copies of each for small items / phones.
# How the detail is made: each surface (cork, hickory, painted steel, canvas...) is a Cycles node recipe in object
# space (studs): grain, pores, weave, rust pits, chips, scratches, brushed streaks. The NORMAL bake uses the recipe's
# height through a Bump node fed by a Bevel node (rounded, catch-the-light edges on a low-poly mesh), the colour /
# roughness / metal bakes route the same recipe through an Emission shader. Edge wear = where the Bevel normal bends
# away from the face normal (paint chipped off at edges, worn-bright steel, scuffed rubber).
# Conventions (same as tools2.py / guns2.py): units = studs, Roblox axes X = -X, Y = Z, Z = Y, front = Blender -Y.
#   Hand weapons (GEAR_WEAPONS, Axe): long side = Blender +Z (Roblox +Y), business end UP (+Z), blade / hook / claw
#     facing front (-Y). GearService scales them to Length along Y and the fist holds Grip (share from the centre).
#   FishingRod / BigSack / LifeJacket / BarnacleArmor: the tools2.py shapes and origins (Config.TOOL_MODELS Offset).
#   HarpoonGun / NailGun: grip at the origin, barrel toward -Y, up +Z (GunLook layout; no bolt on the harpoon mesh:
#     the Bolt* parts stay and hide while the bolt is out).
#   Net: the held bundle, hangs from the fist (top of the mesh = the fist).
# Outputs <Name>.fbx + maps + heldpbr.json (tris, size, box centre in Roblox axes = Offset / MeshOffset).
import sys, os, json, math, random
import bpy, bmesh
import numpy as np
from mathutils import Vector, Euler, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rlib  # noqa: E402
from rdetail import _G, RECIPES as RD  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
ONLY = set(argv[1].split(",")) if len(argv) > 1 and argv[1] else None
os.makedirs(OUT, exist_ok=True)
random.seed(5)
rng = np.random.default_rng(5)
H = math.pi / 2
D = math.radians
TEX = 1024


def C(rgb):
    return tuple(float(v) for v in rlib.srgb(rgb))


# ================================================================== surface recipes (Cycles nodes, object space)
# Each returns dict(col = linear rgb socket/tuple, rough, metal, h = height 0..1, bump, dist)
def scratch(g, co, dens, stretch, width, seed):
    c = g.v("MULTIPLY", g.v("ADD", co, (seed, seed * 1.7, seed * 2.3)), stretch)
    n = g.noise(c, dens, detail=1.0, rough=0.5)
    line = g.ss(g.m("ABSOLUTE", g.m("SUBTRACT", n, 0.5)), width, 0.0)
    mask = g.ss(g.noise(g.v("ADD", co, (seed * 3.1, 0, 0)), 2.5, detail=2.0), 0.48, 0.62)
    return g.mul(line, mask)


def scratches(g, co, k=1.0, dens=28.0):
    a = scratch(g, co, dens, (1.0, 1.0, 7.0), 0.012, 1.3)
    b = scratch(g, co, dens * 0.8, (7.0, 1.0, 1.0), 0.012, 4.7)
    c = scratch(g, co, dens * 1.3, (1.0, 7.0, 1.0), 0.01, 8.2)
    return g.mul(g.m("MAXIMUM", g.m("MAXIMUM", a, b), c), k)


def axis_scale(ax, along, across):
    v = [across] * 3
    v[ax] = along
    return tuple(v)


def r_paint(g, s, E):
    """Painted steel / cast iron / sign metal: orange-peel paint, chips at the edges and on knocks down to bare steel
    (rusty where it's been wet), scratches through the paint, rust bleed round the chips."""
    co = g.co()
    th = s.get("chip", 0.66)
    n1 = g.noise(co, s.get("cs", 5.0), detail=8.0, rough=0.68)
    chipv = g.add(n1, g.mul(E, s.get("ew", 0.45)))
    chip = g.ss(chipv, th, th + 0.015)
    peel = g.noise(co, 160.0, detail=1.0)
    fade = g.noise(co, 9.0, detail=3.0)
    rustn = g.noise(co, 24.0, detail=5.0, rough=0.7)
    rust = s.get("rust", 0.4)
    rustm = g.mul(g.ss(rustn, 0.42, 0.6), rust)
    halo = g.mul(g.m("SUBTRACT", g.ss(chipv, th - 0.07, th), chip), rust * 0.7)
    paint = g.v("SCALE", C(s["rgb"]), scale=g.lerp(0.86, 1.06, fade))
    paint = g.vlerp(paint, C((122, 66, 34)), g.mul(halo, 0.6))
    under = g.vlerp(C(s.get("under", (118, 122, 128))), C((110, 56, 26)), rustm)
    scr = scratches(g, co, 0.8)
    col = g.vlerp(paint, under, chip)
    col = g.vlerp(col, C(s.get("under", (118, 122, 128))), g.mul(scr, g.m("SUBTRACT", 1.0, chip)))
    metal = g.m("MAXIMUM", g.mul(chip, g.m("SUBTRACT", 1.0, rustm)), g.mul(scr, 0.8))
    rough = g.lerp(g.add(s.get("rough", 0.42), g.mul(peel, 0.06)), g.lerp(0.4, 0.92, rustm), chip)
    h = g.add(g.m("SUBTRACT", 1.0, g.mul(chip, 0.7)), g.mul(peel, 0.08), g.mul(scr, -0.25), g.mul(rustm, g.mul(chip, -0.25)))
    return dict(col=col, rough=rough, metal=metal, h=h, bump=0.7, dist=0.004)


def r_steel(g, s, E):
    """Bare steel: stainless, chrome, forged, ground edges. brush = axis of the brushed streaks (None = none),
    dark = forge scale amount, rust = pitting, shine = edge polish."""
    co = g.co()
    ax = s.get("brush")
    if ax is None:
        st = g.noise(co, 40.0, detail=2.0)
    else:
        st = g.noise(g.v("MULTIPLY", co, axis_scale(ax, 1.0, 40.0)), 6.0, detail=3.0)
    scr = scratches(g, co, s.get("scr", 1.0), s.get("sd", 30.0))
    scale = g.ss(g.noise(co, 7.0, detail=5.0, rough=0.7), 0.4, 0.62)
    dark = g.mul(scale, s.get("dark", 0.0))
    rustn = g.noise(co, 30.0, detail=5.0, rough=0.7)
    pd, _ = g.vor(co, 110.0, "F1", 1.0)
    pit = g.mul(g.mul(g.ss(pd, 0.35, 0.1), g.ss(rustn, 0.4, 0.6)), s.get("rust", 0.0))
    rustm = g.mul(g.ss(rustn, 0.5, 0.66), s.get("rust", 0.0))
    base = g.v("SCALE", C(s["rgb"]), scale=g.lerp(0.9, 1.07, st))
    base = g.vlerp(base, C((48, 50, 54)), dark)
    base = g.vlerp(base, C((236, 238, 240)), g.mul(E, s.get("shine", 0.5)))
    base = g.vlerp(base, C((116, 58, 26)), g.m("MAXIMUM", rustm, pit))
    base = g.vlerp(base, C((250, 250, 252)), g.mul(scr, 0.35))
    rough = g.add(s.get("rough", 0.28), g.mul(st, 0.08), g.mul(dark, 0.25), g.mul(rustm, 0.5), g.mul(scr, -0.08),
                  g.mul(E, -0.08))
    metal = g.m("SUBTRACT", 1.0, g.mul(rustm, 0.9))
    h = g.add(g.mul(st, 0.15), g.mul(scr, -0.5), g.mul(pit, -0.9), g.mul(dark, 0.08))
    return dict(col=base, rough=rough, metal=metal, h=h, bump=0.6, dist=0.003)


def r_wood(g, s, E):
    """Varnished hardwood (hickory, ash, teak): long grain along `along`, flecks, pores, darker oily hand zone
    (gz = (z0, z1) object-space), varnish worn off at edges."""
    co = g.co()
    ax = s.get("along", 2)
    grain = g.noise(g.v("MULTIPLY", co, axis_scale(ax, 0.35, 7.0)), s.get("grain", 6.0), detail=8.0, rough=0.6, dist=0.8)
    rings = g.wave(g.v("MULTIPLY", co, axis_scale(ax, 0.06, 1.0)), 9.0, dist=5.0, kind="RINGS", detail=3.0)
    pores = g.ss(g.noise(g.v("MULTIPLY", co, axis_scale(ax, 3.0, 90.0)), 14.0, detail=1.0), 0.62, 0.72)
    fleck = g.ss(g.noise(g.v("MULTIPLY", co, axis_scale(ax, 1.0, 12.0)), 30.0, detail=2.0), 0.66, 0.74)
    base = g.v("SCALE", C(s["rgb"]), scale=g.mul(g.lerp(0.78, 1.12, grain), g.lerp(1.06, 0.82, rings)))
    base = g.vlerp(base, C(s.get("dark", (70, 40, 20))), g.mul(pores, 0.55))
    base = g.vlerp(base, C(s.get("light", (226, 190, 140))), g.mul(fleck, 0.25))
    hand = 0.0
    if s.get("gz"):
        z = g.sep(co, ax)
        hand = g.mul(g.ss(z, s["gz"][0] - 0.1, s["gz"][0] + 0.1), g.ss(z, s["gz"][1] + 0.1, s["gz"][1] - 0.1))
        hand = g.mul(hand, g.lerp(0.5, 1.0, g.noise(co, 5.0)))
        base = g.vlerp(base, g.v("SCALE", base, scale=0.68), g.mul(hand, 0.6))
    wear = g.mul(E, s.get("ew", 0.6))
    base = g.vlerp(base, g.v("SCALE", base, scale=1.25), wear)
    rough = g.add(s.get("rough", 0.45), g.mul(pores, 0.2), g.mul(wear, 0.25), g.mul(hand, -0.15))
    h = g.add(g.mul(grain, 0.45), g.mul(rings, 0.2), g.mul(pores, -0.6))
    return dict(col=base, rough=rough, metal=0.0, h=h, bump=0.7, dist=0.003)


def r_cork(g, s, E):
    co = g.co()
    pd, _ = g.vor(co, 70.0, "F1", 1.0)
    pore = g.ss(pd, 0.28, 0.06)
    pd2, _ = g.vor(co, 22.0, "F1", 1.0)
    bigpore = g.mul(g.ss(pd2, 0.16, 0.03), g.ss(g.noise(co, 9.0), 0.5, 0.6))
    gran = g.noise(co, 140.0, detail=2.0)
    blot = g.noise(co, 8.0, detail=3.0)
    base = g.v("SCALE", C(s["rgb"]), scale=g.mul(g.lerp(0.82, 1.12, gran), g.lerp(0.88, 1.08, blot)))
    base = g.vlerp(base, C((96, 62, 34)), g.m("MAXIMUM", g.mul(pore, 0.7), bigpore))
    grime = g.mul(g.ss(blot, 0.45, 0.7), s.get("grime", 0.35))
    base = g.vlerp(base, g.v("SCALE", base, scale=0.7), grime)
    rough = g.add(0.82, g.mul(grime, -0.15))
    h = g.add(g.mul(gran, 0.3), g.mul(pore, -0.7), g.mul(bigpore, -0.8))
    return dict(col=base, rough=rough, metal=0.0, h=h, bump=0.8, dist=0.003)


def r_rubber(g, s, E):
    co = g.co()
    fine = g.noise(co, 220.0, detail=1.0)
    blot = g.noise(co, 6.0, detail=3.0)
    base = g.v("SCALE", C(s["rgb"]), scale=g.lerp(0.9, 1.1, blot))
    base = g.vlerp(base, C((120, 118, 112)), g.mul(E, s.get("ew", 0.35)))  # dusty scuffed edges
    knurl = 0.0
    if s.get("knurl"):
        a = g.wave(co, s["knurl"], kind="BANDS", detail=0.0)
        b = g.wave(g.v("MULTIPLY", co, (-1.0, 1.0, 1.0)), s["knurl"], kind="BANDS", detail=0.0)
        knurl = g.mul(g.ss(a, 0.3, 0.7), g.ss(b, 0.3, 0.7))
    rough = g.add(s.get("rough", 0.85), g.mul(fine, 0.06), g.mul(E, 0.05))
    h = g.add(g.mul(fine, 0.25), g.mul(knurl, 0.8))
    return dict(col=base, rough=rough, metal=0.0, h=h, bump=0.5, dist=0.003)


def r_plastic(g, s, E):
    co = g.co()
    tex = g.noise(co, s.get("tex", 300.0), detail=1.0)
    blot = g.noise(co, 5.0, detail=3.0)
    scr = scratches(g, co, 0.6, 34.0)
    base = g.v("SCALE", C(s["rgb"]), scale=g.lerp(0.93, 1.05, blot))
    base = g.vlerp(base, C(s.get("scuff", (235, 230, 220))), g.add(g.mul(E, s.get("ew", 0.25)), g.mul(scr, 0.25)))
    grime = g.mul(g.ss(blot, 0.5, 0.75), s.get("grime", 0.2))
    base = g.vlerp(base, g.v("SCALE", base, scale=0.65), grime)
    rough = g.add(s.get("rough", 0.42), g.mul(tex, 0.08), g.mul(scr, 0.15), g.mul(grime, 0.2))
    h = g.add(g.mul(tex, 0.2), g.mul(scr, -0.4))
    return dict(col=base, rough=rough, metal=0.0, h=h, bump=0.4, dist=0.002)


def r_gloss(g, s, E):
    """Clear-coated paint (rod blank): faint carbon weave under a glossy coat, tiny scratches."""
    co = g.co()
    a = g.wave(g.v("MULTIPLY", co, (1.0, 1.0, 0.3)), 140.0, kind="BANDS", detail=0.0)
    b = g.wave(g.v("MULTIPLY", co, (1.0, -1.0, 0.3)), 140.0, kind="BANDS", detail=0.0)
    weave = g.mul(g.ss(a, 0.3, 0.7), g.ss(b, 0.3, 0.7))
    scr = scratches(g, co, 0.5, 40.0)
    base = g.v("SCALE", C(s["rgb"]), scale=g.lerp(0.88, 1.06, weave))
    base = g.vlerp(base, C((240, 240, 245)), g.mul(scr, 0.3))
    rough = g.add(s.get("rough", 0.12), g.mul(scr, 0.2))
    return dict(col=base, rough=rough, metal=s.get("metal", 0.0), h=g.mul(scr, -0.3), bump=0.3, dist=0.002)


def r_anod(g, s, E):
    """Anodised aluminium: coloured metal, fine brushed streaks, worn to bright silver at the edges."""
    co = g.co()
    ax = s.get("brush", 2)
    st = g.noise(g.v("MULTIPLY", co, axis_scale(ax, 1.0, 50.0)), 5.0, detail=3.0)
    scr = scratches(g, co, 0.9, 30.0)
    base = g.v("SCALE", C(s["rgb"]), scale=g.lerp(0.9, 1.06, st))
    wear = g.m("MAXIMUM", g.mul(E, s.get("ew", 0.7)), scr)
    base = g.vlerp(base, C((214, 218, 224)), wear)
    rough = g.add(s.get("rough", 0.32), g.mul(st, 0.06), g.mul(wear, -0.08))
    h = g.add(g.mul(st, 0.12), g.mul(scr, -0.5))
    return dict(col=base, rough=rough, metal=1.0, h=h, bump=0.5, dist=0.002)


def r_brass(g, s, E):
    co = g.co()
    tarn = g.ss(g.noise(co, 6.0, detail=4.0), 0.4, 0.7)
    scr = scratches(g, co, 0.8, 30.0)
    base = g.v("SCALE", C(s["rgb"]), scale=g.lerp(1.04, 0.6, tarn))
    base = g.vlerp(base, C(s.get("patina", (70, 120, 96))), g.mul(g.ss(g.noise(co, 14.0, detail=4.0), 0.62, 0.75), s.get("verd", 0.25)))
    base = g.vlerp(base, C((250, 220, 150)), g.m("MAXIMUM", g.mul(E, 0.6), g.mul(scr, 0.5)))
    rough = g.add(s.get("rough", 0.3), g.mul(tarn, 0.25), g.mul(E, -0.1))
    return dict(col=base, rough=rough, metal=1.0, h=g.add(g.mul(tarn, 0.1), g.mul(scr, -0.4)), bump=0.5, dist=0.002)


def r_fabric(g, s, E):
    """Woven cloth: kind 'canvas' (plain weave), 'ripstop' (fine weave + grid), 'webbing' (twill strap), 'twine'."""
    co = g.co()
    S = s.get("weave", 260.0)
    ws = []
    for d in ("X", "Y", "Z"):
        n = g.node("ShaderNodeTexWave", wave_type="BANDS", bands_direction=d)
        g.put(n.inputs["Vector"], co)
        n.inputs["Scale"].default_value = S
        n.inputs["Distortion"].default_value = s.get("wd", 1.5)
        n.inputs["Detail"].default_value = 1.0
        ws.append(g.ss(n.outputs["Fac"], 0.25, 0.75))
    weave = g.mul(g.add(g.mul(ws[0], ws[1]), g.mul(ws[1], ws[2]), g.mul(ws[0], ws[2])), 0.6)
    if s.get("kind") == "webbing":
        n = g.node("ShaderNodeTexWave", wave_type="BANDS", bands_direction="DIAGONAL")
        g.put(n.inputs["Vector"], co)
        n.inputs["Scale"].default_value = S * 0.7
        weave = g.add(g.mul(weave, 0.4), g.mul(g.ss(n.outputs["Fac"], 0.3, 0.8), 0.6))
    grid = 0.0
    if s.get("kind") == "ripstop":
        gs = []
        for d in ("X", "Y", "Z"):
            n = g.node("ShaderNodeTexWave", wave_type="BANDS", bands_direction=d)
            g.put(n.inputs["Vector"], co)
            n.inputs["Scale"].default_value = S / 10.0
            gs.append(g.ss(n.outputs["Fac"], 0.9, 0.98))
        grid = g.m("MAXIMUM", g.m("MAXIMUM", gs[0], gs[1]), gs[2])
    fuzz = g.noise(co, S * 0.5, detail=3.0, rough=0.7)
    blot = g.noise(co, 4.0, detail=4.0)
    dirt = g.mul(g.ss(blot, 0.45, 0.7), s.get("dirt", 0.35))
    salt = g.mul(g.ss(g.noise(co, 11.0, detail=3.0), 0.66, 0.74), s.get("salt", 0.0))
    base = g.v("SCALE", C(s["rgb"]), scale=g.mul(g.lerp(0.86, 1.08, weave), g.lerp(0.92, 1.06, fuzz)))
    base = g.v("SCALE", base, scale=g.lerp(1.0, 0.8, grid))
    base = g.vlerp(base, C(s.get("dirtc", (92, 74, 50))), g.mul(dirt, 0.5))
    base = g.vlerp(base, C((236, 232, 220)), g.mul(salt, 0.5))
    base = g.vlerp(base, g.v("SCALE", base, scale=1.15), g.mul(E, s.get("ew", 0.3)))  # fraying lighter edges
    rough = g.add(s.get("rough", 0.8), g.mul(fuzz, 0.06), g.mul(dirt, 0.05))
    h = g.add(g.mul(weave, 0.6), g.mul(fuzz, 0.25), g.mul(grid, 0.4))
    return dict(col=base, rough=rough, metal=0.0, h=h, bump=s.get("bump", 0.55), dist=0.002)


def r_rope(g, s, E):
    co = g.co()
    n = g.node("ShaderNodeTexWave", wave_type="BANDS", bands_direction="DIAGONAL")
    g.put(n.inputs["Vector"], co)
    n.inputs["Scale"].default_value = s.get("twist", 90.0)
    n.inputs["Distortion"].default_value = 0.5
    strand = g.ss(n.outputs["Fac"], 0.15, 0.85)
    fib = g.noise(g.v("MULTIPLY", co, (1.0, 1.0, 1.0)), 300.0, detail=2.0)
    base = g.v("SCALE", C(s["rgb"]), scale=g.mul(g.lerp(0.72, 1.1, strand), g.lerp(0.9, 1.06, fib)))
    rough = g.add(s.get("rough", 0.85), g.mul(fib, 0.05))
    return dict(col=base, rough=rough, metal=0.0, h=g.add(g.mul(strand, 0.7), g.mul(fib, 0.25)), bump=0.7, dist=0.003)


def r_leather(g, s, E):
    co = g.co()
    pd, _ = g.vor(co, 90.0, "DISTANCE_TO_EDGE", 1.0)
    pebble = g.ss(pd, 0.0, 0.12)
    crease = g.ss(g.m("ABSOLUTE", g.m("SUBTRACT", g.noise(g.v("MULTIPLY", co, (1.0, 1.0, 4.0)), 9.0, detail=3.0), 0.5)), 0.02, 0.0)
    blot = g.noise(co, 5.0, detail=4.0)
    base = g.v("SCALE", C(s["rgb"]), scale=g.mul(g.lerp(0.82, 1.06, pebble), g.lerp(0.85, 1.1, blot)))
    base = g.vlerp(base, C(s.get("light", (186, 140, 96))), g.mul(E, 0.5))
    base = g.vlerp(base, g.v("SCALE", base, scale=0.6), g.mul(crease, 0.6))
    rough = g.add(s.get("rough", 0.6), g.mul(blot, 0.1), g.mul(E, -0.12))
    h = g.add(g.mul(pebble, 0.5), g.mul(crease, -0.6))
    return dict(col=base, rough=rough, metal=0.0, h=h, bump=0.6, dist=0.003)


def r_shell(g, s, E):
    R = RD["shell"](g, {})
    base = g.v("SCALE", C(s["rgb"]), scale=R["m"])
    if R["tint"] is not None:
        base = g.vlerp(base, tuple(R["tint"]), R["t"])
    return dict(col=base, rough=g.add(s.get("rough", 0.7), R["r"]), metal=0.0, h=R["h"], bump=R["bump"], dist=R["dist"])


def r_tape(g, s, E):
    """Reflective tape: glass-bead dots, a little sheen, dirty edges."""
    co = g.co()
    pd, _ = g.vor(co, 400.0, "F1", 1.0)
    bead = g.ss(pd, 0.4, 0.1)
    base = g.v("SCALE", C(s["rgb"]), scale=g.lerp(0.88, 1.06, bead))
    base = g.vlerp(base, C((120, 110, 90)), g.mul(E, 0.4))
    return dict(col=base, rough=g.add(0.28, g.mul(bead, -0.1)), metal=0.15, h=g.mul(bead, 0.5), bump=0.3, dist=0.001)


def r_net(g, s, E):
    """Folded twine netting: knotted diamond mesh over dark gaps (the inside of the bundle)."""
    co = g.co()
    S = s.get("mesh", 7.0)
    u = g.v("DOT_PRODUCT", co, (0.7, 0.25, 0.7))
    v = g.v("DOT_PRODUCT", co, (-0.7, 0.3, 0.7))
    lines = []
    for t in (u, v):
        fr = g.m("FRACT", g.m("MULTIPLY", g.add(t, g.mul(g.noise(co, 3.0), 0.12)), S))
        lines.append(g.ss(g.m("ABSOLUTE", g.m("SUBTRACT", fr, 0.5)), 0.38, 0.46))
    twine = g.m("MAXIMUM", lines[0], lines[1])
    knot = g.mul(lines[0], lines[1])
    fib = g.noise(co, 260.0, detail=2.0)
    under = g.noise(co, 2.0, detail=3.0)
    deep = g.vlerp(C((52, 40, 26)), C((110, 88, 56)), g.ss(under, 0.35, 0.7))  # more netting showing through
    tw = g.v("SCALE", C(s["rgb"]), scale=g.mul(g.lerp(0.85, 1.08, fib), g.lerp(1.0, 0.82, knot)))
    base = g.vlerp(deep, tw, twine)
    rough = g.lerp(0.95, 0.82, twine)
    h = g.add(g.mul(twine, 0.8), g.mul(knot, 0.4), g.mul(fib, 0.1))
    return dict(col=base, rough=rough, metal=0.0, h=h, bump=1.0, dist=0.006)


def r_plain(g, s, E):
    return dict(col=C(s["rgb"]), rough=s.get("rough", 0.5), metal=s.get("metal", 0.0), h=0.0, bump=0.0, dist=0.001)


RECIPE = dict(paint=r_paint, steel=r_steel, wood=r_wood, cork=r_cork, rubber=r_rubber, plastic=r_plastic,
              gloss=r_gloss, anod=r_anod, brass=r_brass, fabric=r_fabric, rope=r_rope, leather=r_leather,
              shell=r_shell, tape=r_tape, net=r_net, plain=r_plain)

# ================================================================== surfaces (name -> recipe + numbers)
SURF = {
    # rod
    "cork": dict(r="cork", rgb=(200, 152, 98)),
    "rubber": dict(r="rubber", rgb=(34, 34, 36)),
    "eva": dict(r="rubber", rgb=(30, 30, 32), knurl=70.0, rough=0.9),
    "chrome": dict(r="steel", rgb=(214, 218, 224), rough=0.12, scr=0.5, shine=0.3),
    "blank": dict(r="gloss", rgb=(24, 96, 214), rough=0.12),
    "wrap": dict(r="rope", rgb=(206, 28, 38), twist=500.0, rough=0.35),
    "reel": dict(r="anod", rgb=(36, 150, 84), rough=0.3),
    "reeldark": dict(r="anod", rgb=(22, 70, 44), rough=0.35),
    "line": dict(r="plain", rgb=(246, 246, 226), rough=0.25),
    "gold": dict(r="brass", rgb=(226, 172, 60), verd=0.0, rough=0.22),
    "ceramic": dict(r="plain", rgb=(40, 40, 44), rough=0.15),
    # sack
    "canvas": dict(r="fabric", rgb=(214, 186, 132), weave=220.0, dirt=0.5, salt=0.6),
    "canvasdark": dict(r="fabric", rgb=(170, 132, 86), weave=220.0, dirt=0.5),
    "cord": dict(r="rope", rgb=(152, 106, 62), twist=110.0),
    "patch": dict(r="fabric", rgb=(58, 112, 190), weave=240.0, dirt=0.3),
    "stitch": dict(r="rope", rgb=(240, 234, 218), twist=600.0),
    "web": dict(r="fabric", kind="webbing", rgb=(32, 34, 38), weave=300.0, rough=0.7, dirt=0.2, dirtc=(70, 66, 58)),
    "steelclip": dict(r="steel", rgb=(176, 180, 186), rough=0.3, rust=0.15),
    # jacket
    "foam": dict(r="fabric", kind="ripstop", rgb=(255, 112, 16), weave=420.0, rough=0.55, dirt=0.25, salt=0.5,
                 dirtc=(120, 70, 30), bump=0.35),
    "foamdark": dict(r="fabric", kind="ripstop", rgb=(210, 80, 10), weave=420.0, rough=0.6, dirt=0.3, bump=0.35),
    "clip": dict(r="plastic", rgb=(52, 54, 58), rough=0.45, ew=0.3),
    "tape": dict(r="tape", rgb=(212, 216, 220)),
    "zip": dict(r="plastic", rgb=(36, 36, 40), rough=0.4, tex=800.0),
    # armor
    "steel": dict(r="steel", rgb=(140, 146, 152), rough=0.45, rust=0.55, dark=0.4, brush=None),
    "rust": dict(r="steel", rgb=(150, 98, 60), rough=0.7, rust=1.0, dark=0.3, brush=None),
    "teal": dict(r="paint", rgb=(36, 166, 166), rust=0.7, chip=0.6),
    "yellow": dict(r="paint", rgb=(246, 196, 36), rust=0.7, chip=0.6),
    "leather": dict(r="leather", rgb=(118, 70, 38)),
    "barnacle": dict(r="shell", rgb=(232, 224, 204), rough=0.75),
    "barnhole": dict(r="plain", rgb=(50, 42, 36), rough=0.9),
    "brassbuckle": dict(r="brass", rgb=(206, 156, 60), verd=0.5),
    "rivet": dict(r="steel", rgb=(160, 164, 170), rough=0.4, rust=0.4, shine=0.8),
    # axe
    "hickory": dict(r="wood", rgb=(208, 160, 104), gz=(-1.75, -0.6), rough=0.4),
    "axered": dict(r="paint", rgb=(206, 34, 30), rust=0.25, chip=0.7, under=(90, 92, 98), rough=0.35),
    "ground": dict(r="steel", rgb=(206, 210, 216), brush=1, rough=0.22, scr=1.2, shine=0.7),
    "forged": dict(r="steel", rgb=(96, 98, 104), dark=0.8, rough=0.5, rust=0.2),
    # spear
    "ash": dict(r="wood", rgb=(222, 186, 132), gz=(-1.6, -0.3), rough=0.45, grain=8.0),
    "sling": dict(r="rubber", rgb=(200, 40, 36), rough=0.45, ew=0.1),
    "stainless": dict(r="steel", rgb=(198, 202, 208), brush=2, rough=0.22, scr=1.0),
    "whip": dict(r="rope", rgb=(40, 40, 44), twist=520.0, rough=0.7),
    # crowbar
    "barred": dict(r="paint", rgb=(196, 30, 28), rust=0.6, chip=0.62, cs=6.0, under=(70, 72, 78), rough=0.4),
    # knife
    "knifesteel": dict(r="steel", rgb=(212, 216, 222), brush=2, rough=0.16, scr=1.4, shine=0.4),
    "walnut": dict(r="wood", rgb=(122, 76, 44), along=2, rough=0.35, dark=(50, 28, 14), light=(180, 128, 80)),
    # boat hook
    "alu": dict(r="anod", rgb=(176, 182, 190), rough=0.3, ew=0.3),
    "bronze": dict(r="brass", rgb=(176, 118, 58), verd=0.6, rough=0.35),
    "gripgrey": dict(r="rubber", rgb=(62, 66, 72), knurl=55.0),
    # machete
    "blackblade": dict(r="paint", rgb=(30, 32, 34), rust=0.3, chip=0.7, under=(170, 174, 180), rough=0.55),
    "machwood": dict(r="wood", rgb=(140, 84, 46), rough=0.4, dark=(60, 30, 14)),
    # wrench
    "wrenchred": dict(r="paint", rgb=(212, 38, 30), rust=0.5, chip=0.64, under=(64, 66, 72), rough=0.38),
    "jaw": dict(r="steel", rgb=(150, 154, 160), brush=None, rough=0.35, dark=0.5, rust=0.25),
    # net
    "netbundle": dict(r="net", rgb=(214, 194, 150)),
    "float": dict(r="plastic", rgb=(240, 92, 50), rough=0.5, grime=0.35, ew=0.15),
    "lead": dict(r="steel", rgb=(92, 96, 104), rough=0.7, dark=0.3, rust=0.0),
    "twine": dict(r="rope", rgb=(206, 186, 140), twist=160.0),
    # harpoon
    "teak": dict(r="wood", rgb=(176, 110, 58), along=1, rough=0.38, gz=None, dark=(80, 44, 20)),
    "black": dict(r="plastic", rgb=(38, 40, 44), rough=0.45, ew=0.3, scuff=(150, 150, 150)),
    "band": dict(r="rubber", rgb=(214, 46, 40), rough=0.45, ew=0.05),
    "yellowreel": dict(r="plastic", rgb=(250, 196, 40), rough=0.35, ew=0.2),
    "dyneema": dict(r="rope", rgb=(238, 226, 190), twist=300.0, rough=0.7),
    # nail gun
    "orange": dict(r="plastic", rgb=(246, 120, 20), rough=0.4, ew=0.3, grime=0.3),
    "overmold": dict(r="rubber", rgb=(36, 36, 40), knurl=90.0, rough=0.8),
    "alumag": dict(r="anod", rgb=(150, 156, 164), rough=0.3, ew=0.4, brush=1),
    "nails": dict(r="steel", rgb=(190, 192, 196), brush=None, rough=0.3, scr=0.3),
    "battery": dict(r="plastic", rgb=(40, 42, 46), rough=0.5, ew=0.35),
}
MATS = {}
PASS_SOCKS = {}


def material(sname):
    if sname in MATS:
        return MATS[sname]
    s = SURF[sname]
    mat = bpy.data.materials.new("S_" + sname)
    try:
        mat.use_nodes = True
    except Exception:
        pass
    nt = mat.node_tree
    nt.nodes.clear()
    g = _G(nt)
    bev = g.node("ShaderNodeBevel")
    bev.samples = 8
    bev.inputs["Radius"].default_value = s.get("bevel", 0.012)
    geo = g.node("ShaderNodeNewGeometry")
    dot = g.v("DOT_PRODUCT", bev.outputs["Normal"], geo.outputs["Normal"])
    E = g.ss(dot, 0.995, 0.9)  # 1 on rounded edges
    R = RECIPE[s["r"]](g, s, E)
    bump = g.node("ShaderNodeBump")
    bump.inputs["Strength"].default_value = R["bump"]
    bump.inputs["Distance"].default_value = R["dist"]
    g.put(bump.inputs["Height"], R["h"])
    nt.links.new(bev.outputs["Normal"], bump.inputs["Normal"])
    bsdf = g.node("ShaderNodeBsdfDiffuse")
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    em = g.node("ShaderNodeEmission")
    tex = g.node("ShaderNodeTexImage")
    tex.name = "BakeTarget"
    out = g.node("ShaderNodeOutputMaterial")
    rough = g.m("ADD", R["rough"], 0.0, clamp=True)
    metal = g.m("ADD", R["metal"], 0.0, clamp=True)
    PASS_SOCKS[mat.name] = dict(col=R["col"], rough=rough, metal=metal, bsdf=bsdf.outputs[0], em=em, out=out, g=g)
    MATS[sname] = mat
    return mat


def set_pass(mat, which, img):
    ps = PASS_SOCKS[mat.name]
    nt = mat.node_tree
    for l in list(ps["out"].inputs["Surface"].links):
        nt.links.remove(l)
    for l in list(ps["em"].inputs["Color"].links):
        nt.links.remove(l)
    if which == "normal":
        nt.links.new(ps["bsdf"], ps["out"].inputs["Surface"])
    else:
        ps["g"].put(ps["em"].inputs["Color"], ps[which])
        nt.links.new(ps["em"].outputs[0], ps["out"].inputs["Surface"])
    tex = nt.nodes["BakeTarget"]
    tex.image = img
    for n in nt.nodes:
        n.select = False
    tex.select = True
    nt.nodes.active = tex


# ================================================================== geometry helpers (Blender coords, studs)
PARTS = []


def put(o, sname, bevel=0.0, seg=3, smooth=None):
    rlib.select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if bevel > 0:
        m = o.modifiers.new("b", "BEVEL")
        m.width, m.segments, m.limit_method = bevel, seg, "ANGLE"
        m.angle_limit = D(40)
        bpy.ops.object.modifier_apply(modifier="b")
    if smooth is not None:
        for p in o.data.polygons:
            p.use_smooth = smooth
    o.data.materials.clear()
    o.data.materials.append(material(sname))
    PARTS.append(o)
    return o


def box(size, at, s, rot=(0, 0, 0), bevel=0.02, seg=3):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    return put(o, s, bevel, seg, smooth=True)


def cyl(r, depth, at, s, rot=(0, 0, 0), verts=16, r2=None, bevel=0.0):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, location=at, rotation=rot, vertices=verts)
    else:
        bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=depth, location=at, rotation=rot, vertices=verts)
    return put(bpy.context.active_object, s, bevel, 2, smooth=True)


def torus(Rr, r, at, s, rot=(0, 0, 0), seg=(20, 8), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(major_radius=Rr, minor_radius=r, location=at, rotation=rot,
                                     major_segments=seg[0], minor_segments=seg[1])
    o = bpy.context.active_object
    o.scale = scale
    return put(o, s, 0, smooth=True)


def sphere(r, at, s, scale=(1, 1, 1), seg=(16, 10), rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=at, segments=seg[0], ring_count=seg[1], rotation=rot)
    o = bpy.context.active_object
    o.scale = scale
    return put(o, s, 0, smooth=True)


def tube(pts, radii, s, sides=12, ovals=None, cap=True):
    """A closed tube through pts with flat caps; ovals[i] = (sx, sy) squashes ring i (parallel-transport frame)."""
    bm = bmesh.new()
    pts = [Vector(p) for p in pts]
    rings = []
    prev_n = None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if prev_n is None:
            ref = Vector((1, 0, 0)) if abs(t.x) < 0.9 else Vector((0, 1, 0))
            n = (ref - t * ref.dot(t)).normalized()
        else:
            n = (prev_n - t * prev_n.dot(t)).normalized()
        prev_n = n
        b = t.cross(n)
        sx, sy = ovals[i] if ovals else (1.0, 1.0)
        ring = [bm.verts.new(p + n * math.cos(2 * math.pi * k / sides) * radii[i] * sx
                             + b * math.sin(2 * math.pi * k / sides) * radii[i] * sy) for k in range(sides)]
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(sides):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("t")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("t", me)
    bpy.context.scene.collection.objects.link(o)
    return put(o, s, 0, smooth=True)


def profile(pts, thick, s, y=0.0, bevel=0.02, seg=3, taper=None):
    """A side outline in the XZ plane (Blender (x, z) points, in order) extruded `thick` along Y, centred on y.
    taper(x, z) -> 0..1 thins it toward an edge (blades)."""
    bm = bmesh.new()
    vs = [bm.verts.new(Vector((x, y - thick / 2, z))) for x, z in pts]
    f = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    nv = [v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=nv, vec=Vector((0, thick, 0)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("p")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("p", me)
    bpy.context.scene.collection.objects.link(o)
    o = put(o, s, bevel, seg, smooth=False)
    if taper:
        co = rlib.verts_np(o)
        for i, (x, yy, z) in enumerate(co):
            k = taper(x, z)
            co[i, 1] = y + (yy - y) * k
        rlib.set_verts(o, co)
    rlib.select_only(o)
    bpy.ops.object.shade_smooth_by_angle(angle=D(35))
    return o


def strip(a, b, w, t, s):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cube_add(size=1, location=(a + b) / 2)
    o = bpy.context.active_object
    o.scale = (w, t, d.length)
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    return put(o, s, 0, smooth=False)


def lumpy(o, amount, scale, seed=0.0):
    co = rlib.verts_np(o)
    nr = rlib.normals_np(o)
    n = rlib.noise3(co + seed, scale, 2)
    rlib.set_verts(o, co + nr * (n * amount)[:, None])


# ================================================================== bake + export one item
INFO = {}
JSON = "heldpbr.json"  # boatpbr.py imports this file and writes its own json


def new_img(name, size):
    img = bpy.data.images.new(name, size, size, alpha=False, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    return img


def lin2srgb(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(a, 1 / 2.4) - 0.055)


def finish(name, hand=None, uv_angle=55):
    objs = list(PARTS)
    PARTS.clear()
    lo = rlib.join(objs, name)
    rlib.select_only(lo)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    # one smoothing rule for the whole mesh: hard creases stay sharp, round things stay round
    bpy.ops.object.shade_smooth_by_angle(angle=D(40), keep_sharp_edges=True)
    rlib.smart_uv(lo, margin=0.004, angle=uv_angle)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.render.bake.use_selected_to_active = False
    sc.render.bake.margin = 8
    sc.render.bake.margin_type = "EXTEND"
    mats = [m for m in lo.data.materials if m]
    base = os.path.join(OUT, name)
    maps = {}
    for which, kind, samples in (("normal", "NORMAL", 16), ("col", "EMIT", 16), ("rough", "EMIT", 8),
                                 ("metal", "EMIT", 8)):
        img = new_img(name + "_" + which, TEX)
        for m in mats:
            set_pass(m, which, img)
        sc.cycles.samples = samples
        rlib.select_only(lo)
        if kind == "NORMAL":
            bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", normal_r="POS_X", normal_g="POS_Y",
                                normal_b="POS_Z")
        else:
            bpy.ops.object.bake(type="EMIT")
        maps[which] = rlib.img_np(img)[:, :, :3].copy()
        rlib.tick(name + " " + which)
    img = new_img(name + "_ao", TEX)
    for m in mats:
        set_pass(m, "col", img)
    sc.cycles.samples = 64
    sc.world = sc.world or bpy.data.worlds.new("W")
    bpy.ops.object.bake(type="AO")
    ao = np.clip(rlib.img_np(img)[:, :, :1], 0, 1)
    rlib.tick(name + " ao")
    col = maps["col"] * (0.58 + 0.42 * ao)  # light AO multiply (blender-realism.md: 30-50%)
    out = {"Color": lin2srgb(col), "Normal": np.clip(maps["normal"], 0, 1),
           "Rough": np.repeat(np.clip(maps["rough"][:, :, :1], 0.04, 1), 3, 2),
           "Metal": np.repeat(np.clip(maps["metal"][:, :, :1], 0, 1), 3, 2)}
    for k, a in out.items():
        save_png(a, base + "_" + k + ".png", TEX)
        save_png(a, base + "_" + k + "_512.png", 512)
    # FBX with a plain colour material (Roblox reads the mesh; the maps go on a SurfaceAppearance)
    pm = bpy.data.materials.new("M_" + name)
    try:
        pm.use_nodes = True
    except Exception:
        pass
    tx = pm.node_tree.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(base + "_Color.png")
    pm.node_tree.links.new(tx.outputs["Color"], pm.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    lo.data.materials.clear()
    lo.data.materials.append(pm)
    rlib.select_only(lo)
    bpy.ops.export_scene.fbx(filepath=base + ".fbx", use_selection=True, object_types={"MESH"}, global_scale=1.0,
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", axis_forward="Z",
                             axis_up="Y", bake_anim=False, mesh_smooth_type="OFF", use_tspace=True,
                             use_triangles=True, path_mode="STRIP")
    co = rlib.verts_np(lo)
    mid = (co.min(0) + co.max(0)) / 2
    dims = co.max(0) - co.min(0)
    INFO[name] = {"tris": rlib.tris_of(lo), "maps_px": TEX,
                  "size_roblox_xyz": [round(float(dims[0]), 3), round(float(dims[2]), 3), round(float(dims[1]), 3)],
                  "centre_roblox_xyz": [round(float(-mid[0]), 3), round(float(mid[2]), 3), round(float(mid[1]), 3)]}
    if hand:
        INFO[name].update(hand)
    with open(os.path.join(OUT, JSON), "w") as f:
        json.dump(INFO, f, indent=1)
    print("ITEM", name, json.dumps(INFO[name]), flush=True)
    bpy.data.objects.remove(lo, do_unlink=True)
    for im in list(bpy.data.images):
        if im.users == 0:
            bpy.data.images.remove(im)


def save_png(a, path, size):
    h, w = a.shape[:2]
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=True)
    img.colorspace_settings.name = "Non-Color"  # raw bytes: the numbers are already the PNG's own values
    px = np.ones((h, w, 4), np.float32)
    px[:, :, :3] = a[:, :, :3]
    img.pixels.foreach_set(px.ravel())
    if size != w:
        img.scale(size, size)
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def want(n):
    return ONLY is None or n in ONLY


# ================================================================== the items
rlib.reset()
sc0 = bpy.context.scene
sc0.world = bpy.data.worlds.new("W")


def fishing_rod():  # tools2.py shape (origin = pole axis), real materials, smoother
    Z0 = -2.75
    cyl(0.075, 0.1, (0, 0, Z0 + 0.05), "rubber", verts=16, bevel=0.02)                 # butt cap
    tube([(0, 0, Z0 + 0.1), (0, 0, Z0 + 0.3), (0, 0, Z0 + 0.6), (0, 0, Z0 + 0.82)],
         [0.066, 0.07, 0.068, 0.062], "cork", sides=16)                                 # rear cork grip (swelled)
    cyl(0.05, 0.36, (0, 0, Z0 + 1.0), "chrome", verts=16)                               # reel seat
    for z in (Z0 + 0.84, Z0 + 1.16):
        cyl(0.062, 0.05, (0, 0, z), "gold", verts=16, bevel=0.008)                     # seat nuts
    tube([(0, 0, Z0 + 1.19), (0, 0, Z0 + 1.36), (0, 0, Z0 + 1.53)], [0.058, 0.054, 0.045], "cork", sides=16)
    cyl(0.045, 0.04, (0, 0, Z0 + 1.55), "chrome", verts=12)                            # winding check
    cyl(0.04, 4.0, (0, 0, Z0 + 3.55), "blank", verts=10, r2=0.012)                     # tapered blank
    box((0.05, 0.16, 0.24), (0, -0.1, Z0 + 1.0), "chrome", bevel=0.01)                 # reel foot
    cyl(0.17, 0.16, (0, -0.3, Z0 + 1.0), "reel", rot=(0, H, 0), verts=24, bevel=0.02)   # reel body
    cyl(0.13, 0.17, (0, -0.3, Z0 + 1.0), "line", rot=(0, H, 0), verts=24)
    for x in (0.085, -0.085):
        torus(0.17, 0.02, (x, -0.3, Z0 + 1.0), "reeldark", rot=(0, H, 0), seg=(24, 6))
    cyl(0.05, 0.06, (0.11, -0.3, Z0 + 1.0), "gold", rot=(0, H, 0), verts=12)
    box((0.03, 0.05, 0.24), (0.14, -0.3, Z0 + 0.9), "chrome", bevel=0.01)              # crank arm
    cyl(0.035, 0.1, (0.19, -0.3, Z0 + 0.8), "rubber", rot=(0, H, 0), verts=12)          # crank knob
    box((0.04, 0.1, 0.06), (0, -0.44, Z0 + 1.08), "chrome", bevel=0.01)                # line roller
    guides = [(Z0 + 2.2, 0.06), (Z0 + 3.1, 0.045), (Z0 + 3.95, 0.035), (Z0 + 4.7, 0.028)]
    line_pts = [(0, -0.46, Z0 + 1.08)]
    for z, gr in guides:
        rr = 0.04 - (z - Z0 - 1.55) / 4.0 * 0.028 + 0.003
        cyl(rr + 0.008, 0.08, (0, 0, z), "wrap", verts=10)
        box((0.012, gr + 0.03, 0.012), (0, -(rr + (gr + 0.03) / 2), z), "chrome", bevel=0)
        torus(gr, 0.009, (0, -(rr + gr + 0.03), z), "chrome", rot=(H, 0, 0), seg=(12, 5))
        torus(gr - 0.008, 0.005, (0, -(rr + gr + 0.03), z), "ceramic", rot=(H, 0, 0), seg=(12, 4))  # guide insert
        line_pts.append((0, -(rr + gr + 0.03), z))
    cyl(0.018, 0.05, (0, 0, Z0 + 5.48), "chrome", verts=8)
    torus(0.02, 0.006, (0, -0.03, Z0 + 5.5), "chrome", rot=(H, 0, 0), seg=(8, 4))
    line_pts.append((0, -0.03, Z0 + 5.5))
    for a, b in zip(line_pts, line_pts[1:]):
        strip(a, b, 0.012, 0.012, "line")
    finish("FishingRod", {"grip_share": -0.36})


def big_sack():
    body = sphere(0.62, (0, 0, -1.05), "canvas", scale=(1.0, 0.78, 1.0), seg=(28, 18))
    co = rlib.verts_np(body)
    c = np.array((0, 0, -1.05))
    for i, (x, y, z) in enumerate(co):
        lx, ly, lz = x - c[0], y - c[1], z - c[2]
        lump = 0.05 * math.sin(lx * 9 + 1) * math.cos(lz * 7) + 0.04 * math.sin(ly * 11 + lz * 5)
        k = 1 + lump
        if lz > 0.25:
            k *= 1 - (lz - 0.25) * 1.1
        nz = -0.45 + (lz + 0.45) * 0.3 if lz < -0.45 else lz
        co[i] = (c[0] + lx * k, c[1] + ly * k, c[2] + nz)
    rlib.set_verts(body, co)
    lumpy(body, 0.02, 6.0)
    cyl(0.2, 0.22, (0, 0, -0.42), "canvas", verts=18, r2=0.13)
    cyl(0.13, 0.18, (0, 0, -0.24), "canvas", verts=18, r2=0.24)
    for i in range(9):
        a = i / 9 * 2 * math.pi
        box((0.05, 0.05, 0.3), (0.19 * math.cos(a), 0.19 * math.sin(a), -0.4), "canvasdark",
            rot=(0.25 * math.sin(a), -0.25 * math.cos(a), a), bevel=0.018)
    torus(0.15, 0.03, (0, 0, -0.33), "cord", seg=(20, 8))
    tube([(0.1, -0.12, -0.33), (0.15, -0.17, -0.45), (0.18, -0.2, -0.62)], [0.02, 0.02, 0.02], "cord", sides=8)
    tube([(0.06, -0.14, -0.33), (0.04, -0.2, -0.5), (0.02, -0.24, -0.66)], [0.02, 0.02, 0.02], "cord", sides=8)
    sphere(0.05, (0.18, -0.2, -0.64), "cord", seg=(10, 6))
    sphere(0.05, (0.02, -0.24, -0.68), "cord", seg=(10, 6))
    box((0.42, 0.04, 0.36), (0.08, -0.5, -1.1), "patch", rot=(0.12, 0, 0.1), bevel=0.02)
    for dx in (-0.12, 0.28):
        strip((dx, -0.53, -0.95), (dx, -0.51, -1.27), 0.015, 0.012, "stitch")
    torus(0.12, 0.035, (0, 0, -0.08), "web", rot=(H, 0, 0), seg=(16, 6))
    box((0.1, 0.06, 0.12), (0, 0, -0.2), "steelclip", bevel=0.015)
    finish("BigSack")


def life_jacket():
    box((2.1, 0.3, 1.78), (0, 0.64, -0.14), "foam", bevel=0.15, seg=4)
    for x in (-0.55, 0.0, 0.55):
        box((0.04, 0.04, 1.6), (x, 0.8, -0.14), "foamdark", bevel=0.01)
    for s in (-1, 1):
        box((0.96, 0.34, 1.62), (s * 0.53, -0.65, -0.22), "foam", bevel=0.15, seg=4)
        box((0.04, 0.04, 1.4), (s * 0.53, -0.83, -0.22), "foamdark", bevel=0.01)
        box((0.55, 1.36, 0.24), (s * 0.66, -0.02, 0.84), "foam", bevel=0.1, seg=3)
        box((0.36, 0.02, 0.12), (s * 0.55, -0.83, 0.45), "tape", bevel=0.004)
        box((0.36, 0.02, 0.12), (s * 0.66, -0.71, 0.86), "tape", rot=(-0.5, 0, 0), bevel=0.004)
        for z in (-0.25, -0.75):
            box((0.08, 1.28, 0.12), (s * 1.08, 0, z), "web", bevel=0.012)
            box((0.1, 0.18, 0.2), (s * 1.1, -0.3, z), "clip", bevel=0.025)
    box((1.0, 0.36, 0.42), (0, 0.5, 0.95), "foam", bevel=0.14, seg=3)
    box((0.05, 0.03, 1.5), (0, -0.82, -0.2), "zip", bevel=0.005)
    for z in (0.3, -0.25, -0.8):
        box((2.08, 0.05, 0.13), (0, -0.84, z), "web", bevel=0.012)
        box((0.32, 0.09, 0.22), (0, -0.88, z), "clip", bevel=0.03)
        box((0.12, 0.1, 0.1), (0, -0.92, z), "web", bevel=0.012)
    finish("LifeJacket")


def barnacle(at, r, tilt):
    h = r * 1.1
    cyl(r, h, at, "barnacle", rot=tilt, verts=7, r2=r * 0.45)
    top = Vector(at) + Euler(tilt).to_matrix() @ Vector((0, 0, h / 2))
    cyl(r * 0.2, 0.02, tuple(top), "barnhole", rot=tilt, verts=6)


def barnacle_armor():
    plates = [((0.95, 0.1, 0.72), (-0.45, -0.6, 0.35), "teal", (0.05, 0.08, 0.06)),
              ((0.95, 0.1, 0.7), (0.47, -0.62, 0.3), "steel", (0.04, -0.06, -0.05)),
              ((1.1, 0.1, 0.62), (-0.3, -0.63, -0.3), "rust", (-0.04, 0.05, -0.08)),
              ((0.9, 0.1, 0.66), (0.5, -0.6, -0.4), "yellow", (0.03, -0.04, 0.07)),
              ((1.0, 0.1, 0.78), (-0.45, 0.6, 0.2), "steel", (0.03, 0.05, 0.04)),
              ((1.0, 0.1, 0.8), (0.48, 0.62, -0.1), "rust", (-0.03, -0.04, -0.06))]
    for size, at, col, rot in plates:
        o = box(size, at, col, rot=rot, bevel=0.03)
        lumpy(o, 0.012, 3.0, seed=at[0] * 7)  # dented scrap, not flat sheets
        sy = -1 if at[1] < 0 else 1
        for cx in (-0.38, 0.38):
            for cz in (0.26, -0.24):
                cyl(0.035, 0.05, (at[0] + cx * size[0] / 0.95, at[1] + sy * 0.07, at[2] + cz), "rivet",
                    rot=(H, 0, 0), verts=8)
    for s in (-1, 1):
        sphere(0.48, (s * 1.02, 0, 0.72), "teal" if s < 0 else "steel", scale=(0.95, 1.0, 0.45), seg=(20, 9),
               rot=(0, s * 0.35, 0))
        cyl(0.12, 0.12, (s * 1.18, 0, 0.84), "rivet", rot=(0, s * 0.35, 0), verts=12)
        box((0.3, 1.34, 0.08), (s * 0.55, 0, 0.84), "leather", bevel=0.025)
        for z in (0.1, -0.55):
            box((0.08, 1.3, 0.16), (s * 1.06, 0, z), "leather", bevel=0.025)
            box((0.1, 0.2, 0.22), (s * 1.1, -0.3, z), "brassbuckle", bevel=0.025)
            box((0.11, 0.08, 0.1), (s * 1.12, -0.3, z), "leather", bevel=0.01)
    for size, at in (((2.1, 0.08, 0.16), (0, -0.62, -0.85)), ((2.1, 0.08, 0.16), (0, 0.62, -0.85)),
                     ((0.08, 1.3, 0.16), (-1.06, 0, -0.85)), ((0.08, 1.3, 0.16), (1.06, 0, -0.85))):
        box(size, at, "leather", bevel=0.025)
    box((0.26, 0.08, 0.22), (0, -0.67, -0.85), "brassbuckle", bevel=0.03)
    random.seed(9)
    for i in range(16):
        side = random.choice([-1, -1, 1])
        cxz = random.choice([(-0.6, 0.5), (0.55, -0.55), (-0.2, -0.45), (0.6, 0.1), (-0.5, 0.0)])
        x = cxz[0] + random.uniform(-0.18, 0.18)
        z = cxz[1] + random.uniform(-0.16, 0.16)
        barnacle((x, side * 0.7, z), random.uniform(0.035, 0.08),
                 (side * -H + random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), 0))
    for i in range(6):
        s = -1 if i < 3 else 1
        a = random.uniform(0, 2 * math.pi)
        barnacle((s * (1.02 + 0.22 * math.cos(a)), 0.25 * math.sin(a), 0.9), random.uniform(0.04, 0.07),
                 (random.uniform(-0.3, 0.3), s * 0.4, 0))
    finish("BarnacleArmor")


def axe():
    # hickory handle, gentle S-curve and a swelled knob, 3.6 long; red-painted head with a ground bit edge (front, -Y)
    zs = np.linspace(-1.8, 1.45, 12)
    pts = [(0, 0.03 * math.sin((z + 1.8) / 3.25 * math.pi * 1.2), z) for z in zs]
    radii = [0.11, 0.1, 0.085, 0.078, 0.076, 0.076, 0.077, 0.078, 0.08, 0.082, 0.085, 0.088]
    tube(pts, radii, "hickory", sides=14, ovals=[(0.78, 1.0)] * 12)
    # head: side profile in the (y, z) plane -> profile() works in (x, z): build along x then turn -90 about Z
    head = profile([(-0.28, 0.16), (0.12, 0.2), (0.36, 0.34), (0.62, 0.42), (0.68, 0.0), (0.62, -0.4),
                    (0.36, -0.26), (0.12, -0.18), (-0.28, -0.14)], 0.24, "axered", bevel=0.02,
                   taper=lambda x, z: 1.0 - 0.82 * min(max((x - 0.1) / 0.58, 0.0), 1.0))
    co = rlib.verts_np(head)
    # turn: profile x -> blender -y (front), shift up to the handle top
    new = np.stack([co[:, 1], -co[:, 0], co[:, 2] + 1.42], 1)
    rlib.set_verts(head, new)
    # the ground bit edge: faces past the paint line get the bright steel
    bit = material("ground")
    head.data.materials.append(bit)
    for p in head.data.polygons:
        if p.center.y < -0.5:
            p.material_index = 1
    box((0.17, 0.26, 0.12), (0, 0.33, 1.42), "forged", bevel=0.03)                     # poll (back)
    cyl(0.07, 0.04, (0, 0, 1.62), "forged", verts=8)                                    # wedge cap
    box((0.13, 0.02, 0.04), (0, 0, 1.64), "steel", bevel=0.005)                         # steel wedge
    finish("Axe")


def spear():
    # pole spear (Fishing Spear, 4.6): ash shaft, red sling loop at the butt, cord whipping, steel ferrule, 3 barbed prongs
    tube([(0, 0, -2.3), (0, 0, 0.0), (0, 0, 1.55)], [0.058, 0.055, 0.05], "ash", sides=12)
    torus(0.2, 0.03, (0, 0, -2.42), "sling", rot=(0, H, 0), seg=(16, 6), scale=(1, 0.6, 1.4))  # sling loop
    cyl(0.07, 0.14, (0, 0, -2.25), "rubber", verts=12, bevel=0.01)                      # butt cap
    cyl(0.062, 0.3, (0, 0, -1.05), "whip", verts=12)                                    # grip whipping
    cyl(0.06, 0.22, (0, 0, 1.4), "whip", verts=12)
    cyl(0.052, 0.3, (0, 0, 1.66), "stainless", verts=12, r2=0.035)                      # ferrule
    for i, a in enumerate((-0.11, 0.0, 0.11)):
        ang = a * 1.3
        base = (math.sin(a) * 0.3, 0, 1.78)
        tip = (math.sin(a) * 0.3 + math.sin(ang) * 0.48, 0, 2.3)
        tube([base, ((base[0] + tip[0]) / 2, 0, 2.05), tip], [0.016, 0.014, 0.004], "stainless", sides=6)
        tube([(tip[0] * 0.98, 0, 2.18), (tip[0] * 0.98 + 0.05 * (1 if a >= 0 else -1), 0, 2.1)], [0.008, 0.002],
             "stainless", sides=5)  # barb
    box((0.28, 0.04, 0.05), (0, 0, 1.79), "stainless", bevel=0.01)                      # prong bridge
    finish("Spear")


def crowbar():
    # hex bar, 3.0 long: gooseneck + split claw at the top (claw toward the front), chisel end at the bottom
    pts = [(0, -0.06, -1.5), (0, 0, -1.35), (0, 0, 0.6), (0, 0, 0.95)]
    for k in range(1, 9):
        a = k / 8 * math.pi * 0.95
        pts.append((0, -0.28 + 0.28 * math.cos(a), 0.95 + 0.28 * math.sin(a)))
    n = len(pts)
    radii = [0.035] + [0.07] * (n - 3) + [0.06, 0.045]
    ovals = [(1.0, 0.35)] + [(1.0, 1.0)] * (n - 3) + [(1.0, 0.7), (1.4, 0.45)]
    tube(pts, radii, "barred", sides=6, ovals=ovals)
    # split claw: two flattened prongs past the end of the gooseneck
    end = Vector(pts[-1])
    for dx in (-0.035, 0.035):
        tube([(dx, end.y, end.z), (dx * 1.3, end.y - 0.04, end.z - 0.12), (dx * 1.5, end.y - 0.03, end.z - 0.2)],
             [0.035, 0.03, 0.012], "barred", sides=6, ovals=[(0.8, 0.6)] * 3)
    finish("Crowbar")


def butter_knife():
    # 2.0 long: rounded stainless blade, bolster, walnut handle with 3 brass rivets
    blade = [(0.0, -0.18), (0.11, -0.12), (0.13, 0.3), (0.13, 0.78), (0.1, 0.92), (0.03, 0.98), (-0.05, 0.94),
             (-0.08, 0.8), (-0.07, 0.3), (-0.05, -0.12)]
    profile(blade, 0.03, "knifesteel", bevel=0.006, seg=2,
            taper=lambda x, z: 1.0 - 0.6 * min(max((x - 0.02) / 0.11, 0.0), 1.0))
    box((0.13, 0.07, 0.08), (0.03, 0, -0.2), "knifesteel", bevel=0.02)                  # bolster
    profile([(-0.06, -0.24), (0.11, -0.24), (0.12, -0.6), (0.1, -0.98), (0.04, -1.02), (-0.05, -0.98),
             (-0.07, -0.6)], 0.1, "walnut", bevel=0.025, seg=3)
    for z in (-0.38, -0.62, -0.86):
        cyl(0.018, 0.105, (0.025, 0, z), "gold", rot=(H, 0, 0), verts=10)
    finish("ButterKnife")


def boat_hook():
    # 3.2 long: anodised alu pole, grey rubber grip and end cap at the bottom; cast bronze head: socket, straight
    # point and a curved hook (front)
    cyl(0.05, 2.7, (0, 0, -0.25), "alu", verts=14)
    cyl(0.062, 0.7, (0, 0, -1.2), "gripgrey", verts=14, bevel=0.02)
    cyl(0.066, 0.08, (0, 0, -1.58), "rubber", verts=14, bevel=0.02)
    cyl(0.068, 0.32, (0, 0, 1.24), "bronze", verts=14, r2=0.058, bevel=0.015)           # socket
    torus(0.068, 0.012, (0, 0, 1.12), "bronze", seg=(14, 5))
    tube([(0, 0, 1.38), (0, 0, 1.5), (0, 0, 1.6)], [0.045, 0.035, 0.006], "bronze", sides=10)    # point
    hook = [(0, 0, 1.34), (0, -0.12, 1.36), (0, -0.24, 1.32), (0, -0.3, 1.22), (0, -0.28, 1.1), (0, -0.22, 1.04)]
    tube(hook, [0.04, 0.038, 0.034, 0.03, 0.022, 0.006], "bronze", sides=10, ovals=[(0.8, 1.0)] * 6)
    cyl(0.012, 0.14, (0, 0, 1.24), "steel", rot=(0, H, 0), verts=8)                     # rivet pin
    finish("BoatHook")


def machete():
    # 2.8 long: latin machete, black coated blade widening to the tip, bright ground edge (front), wood scales,
    # 3 brass rivets, a lanyard hole
    blade = [(0.05, -0.5), (-0.07, -0.5), (-0.08, 0.6), (-0.08, 1.2), (-0.06, 1.42), (0.06, 1.38),
             (0.2, 1.1), (0.23, 0.5), (0.16, -0.3), (0.1, -0.5)]
    o = profile(blade, 0.05, "blackblade", bevel=0.006, seg=2,
                taper=lambda x, z: 1.0 - 0.85 * min(max((x - 0.0) / 0.23, 0.0), 1.0))
    o.data.materials.append(material("ground"))
    for p in o.data.polygons:  # ground edge band along the cutting side
        if p.center.x > 0.12 or (p.center.z > 1.3 and p.center.x > 0.0):
            p.material_index = 1
    for y in (-0.045, 0.045):
        profile([(-0.08, -0.5), (0.12, -0.5), (0.13, -1.1), (0.1, -1.38), (-0.05, -1.4), (-0.09, -1.1)],
                0.045, "machwood", y=y, bevel=0.02)
    profile([(-0.075, -0.52), (0.11, -0.52), (0.12, -1.1), (0.09, -1.36), (-0.04, -1.38), (-0.08, -1.1)],
            0.05, "blackblade", bevel=0.004, seg=1)  # tang between the scales
    for z in (-0.68, -0.92, -1.16):
        cyl(0.025, 0.15, (0.02, 0, z), "gold", rot=(H, 0, 0), verts=10)
    # profile builds across X: turn so the edge faces front (-Y)
    for ob in PARTS:
        co = rlib.verts_np(ob)
        rlib.set_verts(ob, np.stack([co[:, 1], -co[:, 0], co[:, 2]], 1))
    finish("Machete")


def sals_wrench():
    # Big Sal's pipe wrench, 3.4 long: red I-beam handle with a hang hole, steel hook jaw with teeth up top, knurled
    # adjusting nut, heel jaw; jaws open to the front (-Y)
    profile([(-0.13, -1.7), (0.13, -1.7), (0.15, 0.4), (0.2, 0.75), (-0.08, 0.75), (-0.12, 0.4)], 0.22,
            "wrenchred", bevel=0.04)                                                     # handle
    profile([(-0.13, -1.62), (0.13, -1.62), (0.14, 0.35), (-0.11, 0.35)], 0.26, "wrenchred", bevel=0.03,
            y=0.0)  # flanges (I-beam look via the wider slab inside the narrower ribs)
    torus(0.07, 0.025, (0, 0, -1.5), "jaw", rot=(H, 0, 0), seg=(12, 6))                 # hang hole ring
    box((0.3, 0.28, 0.42), (-0.02, 0, 0.92), "jaw", bevel=0.04)                          # heel jaw housing
    box((0.38, 0.2, 0.12), (0.22, 0, 1.06), "jaw", bevel=0.02)                           # heel jaw lip
    tube([(-0.1, 0, 0.75), (-0.1, 0, 1.45)], [0.07, 0.07], "jaw", sides=10)              # hook jaw shank
    box((0.5, 0.24, 0.16), (0.12, 0, 1.52), "jaw", bevel=0.03)                           # hook jaw
    cyl(0.13, 0.2, (-0.1, 0, 1.24), "jaw", verts=18, bevel=0.015)                        # adjusting nut
    for i in range(18):
        a = i / 18 * 2 * math.pi
        box((0.02, 0.02, 0.18), (-0.1 + 0.135 * math.cos(a), 0.135 * math.sin(a), 1.24), "jaw", rot=(0, 0, a), bevel=0)
    for i in range(6):  # teeth
        box((0.04, 0.22, 0.05), (0.04 + i * 0.06, 0, 1.43), "jaw", rot=(0, 0.6, 0), bevel=0.004)
        box((0.04, 0.18, 0.05), (0.06 + i * 0.05, 0, 1.13), "jaw", rot=(0, -0.6, 0), bevel=0.004)
    for ob in PARTS:  # jaws to the front (-Y)
        co = rlib.verts_np(ob)
        rlib.set_verts(ob, np.stack([co[:, 1], -co[:, 0], co[:, 2]], 1))
    finish("SalsWrench")


def net():
    # held throw net: a folded, sagging bundle of twine mesh, a rope loop at the top (in the fist), lead sinkers
    # along the lead line and an orange cork float at the bottom (DebrisService heldNet look, 2 x 1.3 x 0.35)
    b = sphere(0.5, (0, 0, -1.0), "netbundle", scale=(1.25, 0.36, 1.9), seg=(24, 16))
    co = rlib.verts_np(b)
    for i, (x, y, z) in enumerate(co):
        t = (z + 1.0) / 0.95  # -1 bottom .. 1 top
        k = 0.45 + 0.55 * min(1.0, (1 - t) * 0.8) if t > 0 else 1.0  # gathered at the top
        co[i] = (x * k, y * (0.8 + 0.4 * (1 - abs(t))), z)
    rlib.set_verts(b, co)
    lumpy(b, 0.06, 2.6)
    lumpy(b, 0.02, 9.0, seed=3.0)
    for k in range(3):  # loose folds hanging off the bundle
        f = sphere(0.18, (0.38 * (k - 1), -0.02, -1.55 - 0.1 * (k % 2)), "netbundle", scale=(1.0, 0.6, 1.6), seg=(14, 10))
        lumpy(f, 0.03, 5.0, seed=k)
    torus(0.16, 0.035, (0, 0, -0.05), "twine", rot=(H, 0, 0), seg=(16, 6))             # hand loop
    tube([(0, 0, -0.2), (0, 0, -0.42)], [0.05, 0.07], "twine", sides=10)                  # gathered neck wrap
    for i in range(7):  # lead line sinkers peeking out at the bottom
        a = -0.5 + i / 6
        cyl(0.04, 0.12, (a * 0.95, -0.12, -1.86 + 0.08 * math.cos(a * 3)), "lead", rot=(0, H, 0), verts=8, bevel=0.01)
    cyl(0.23, 0.42, (0, 0, -2.0), "float", rot=(0, H, 0), verts=18, bevel=0.05)          # cork float
    cyl(0.05, 0.46, (0, 0, -2.0), "twine", rot=(0, H, 0), verts=8)
    finish("Net")


def harpoon_gun():
    # band speargun (GunLook layout): teak stock + pistol grip at the origin, teak barrel, black muzzle head,
    # two red bands with a steel wishbone, line release, yellow reel on the right side, trigger + guard.
    # Blender: barrel to -Y, up +Z, Roblox +X = Blender -X. No bolt (the Bolt* parts stay in game).
    profile([(-0.1, -0.35), (0.1, -0.35), (0.16, 0.2), (0.14, 0.42), (-0.14, 0.42), (-0.12, 0.2)], 0.3, "teak",
            bevel=0.05)  # pistol grip (in x,z; turned below)
    grip = PARTS[-1]
    co = rlib.verts_np(grip)
    rlib.set_verts(grip, np.stack([co[:, 1], co[:, 0] + 0.05, co[:, 2]], 1))  # thickness across X, raked along Y
    box((0.3, 1.1, 0.34), (0, 0.72, 0.4), "teak", rot=(D(-8), 0, 0), bevel=0.06)            # butt stock
    tube([(0, 0.25, 0.45), (0, -2.65, 0.45)], [0.12, 0.12], "teak", sides=14, ovals=[(1.0, 1.15)] * 2)  # barrel
    box((0.08, 2.9, 0.05), (0, -1.25, 0.585), "black", bevel=0.012)                         # rail
    box((0.07, 0.5, 0.05), (0, 0.3, 0.1), "black", bevel=0.015)                             # guard bottom
    box((0.07, 0.05, 0.32), (0, 0.54, 0.26), "black", bevel=0.015)                          # guard front
    box((0.05, 0.07, 0.22), (0, 0.22, 0.22), "steel", rot=(D(-15), 0, 0), bevel=0.012)      # trigger
    box((0.36, 0.32, 0.36), (0, -2.75, 0.5), "black", bevel=0.06)                           # muzzle head
    for x in (-0.2, 0.2):
        tube([(x, -2.72, 0.56), (x * 1.05, -2.2, 0.57), (x * 1.1, -1.65, 0.6)], [0.05, 0.05, 0.045], "band", sides=10)
    tube([(-0.22, -1.6, 0.6), (0, -1.58, 0.68), (0.22, -1.6, 0.6)], [0.025, 0.025, 0.025], "steel", sides=8)  # wishbone
    cyl(0.27, 0.1, (-0.26, -0.95, 0.2), "yellowreel", rot=(0, H, 0), verts=24, bevel=0.02)   # reel
    cyl(0.2, 0.11, (-0.27, -0.95, 0.2), "dyneema", rot=(0, H, 0), verts=24)
    box((0.06, 0.06, 0.18), (-0.36, -0.95, 0.38), "black", bevel=0.015)                     # reel handle
    cyl(0.03, 0.4, (-0.12, -0.95, 0.2), "steel", rot=(0, H, 0), verts=8)                    # reel axle
    finish("HarpoonGun", {"muzzle_roblox_xyz": [0, 0.64, -3.1], "grip": "origin"})


def nail_gun():
    # cordless brad nailer held like a pistol: orange body over the grip, black overmold, a metal nose pointing
    # forward (-Y) with the safety tip, an aluminium nail magazine under the body, a battery under the grip.
    profile([(-0.3, 0.2), (-0.32, 0.62), (-0.1, 0.82), (0.6, 0.82), (1.2, 0.7), (1.35, 0.48), (1.2, 0.28),
             (0.3, 0.3), (0.12, 0.2)], 0.5, "orange", bevel=0.06)                          # body (x = forward)
    profile([(-0.12, -0.5), (0.12, -0.5), (0.16, 0.22), (-0.16, 0.24)], 0.34, "overmold", bevel=0.05)  # grip
    profile([(-0.28, -0.55), (0.2, -0.55), (0.24, -0.84), (-0.3, -0.84)], 0.56, "battery", bevel=0.04)  # battery
    box((0.5, 0.45, 0.06), (-0.03, 0, -0.56), "orange", bevel=0.02)                          # battery stripe
    profile([(1.28, 0.34), (1.62, 0.3), (1.64, 0.22), (1.28, 0.2)], 0.18, "alumag", bevel=0.02)  # nose
    box((0.06, 0.08, 0.1), (1.66, 0, 0.26), "nails", bevel=0.01)                              # safety tip
    profile([(0.25, 0.08), (1.3, 0.16), (1.3, 0.24), (0.25, 0.2)], 0.12, "alumag", bevel=0.015)  # magazine
    for i in range(14):
        box((0.012, 0.02, 0.1), (0.35 + i * 0.065, 0, 0.12 + i * 0.006), "nails", bevel=0)    # nail heads
    for i in range(5):
        box((0.12, 0.52, 0.025), (0.0 + i * 0.07, 0, 0.62), "overmold", bevel=0.008)          # vents
    profile([(0.12, 0.12), (0.22, 0.1), (0.24, -0.04), (0.16, -0.06)], 0.06, "black", bevel=0.01)  # trigger
    # profiles were drawn with x = forward: turn so forward = -Y
    for ob in PARTS:
        co = rlib.verts_np(ob)
        rlib.set_verts(ob, np.stack([co[:, 1], -co[:, 0], co[:, 2]], 1))
    finish("NailGun", {"muzzle_roblox_xyz": [0, 0.26, -1.68], "grip": "origin"})


ITEMS = [("FishingRod", fishing_rod), ("BigSack", big_sack), ("LifeJacket", life_jacket),
         ("BarnacleArmor", barnacle_armor), ("Axe", axe), ("Spear", spear), ("Crowbar", crowbar),
         ("ButterKnife", butter_knife), ("BoatHook", boat_hook), ("Machete", machete), ("SalsWrench", sals_wrench),
         ("Net", net), ("HarpoonGun", harpoon_gun), ("NailGun", nail_gun)]
if __name__ == "__main__":  # boatpbr.py imports the helpers above without baking the held items
    jp = os.path.join(OUT, JSON)
    if os.path.exists(jp):
        INFO.update(json.load(open(jp)))
    for nm, fn in ITEMS:
        if want(nm):
            fn()
    print("HELDPBR DONE", json.dumps({k: v["tris"] for k, v in INFO.items()}))
