# Wet dressing for the Soggies (Sunny Bay realism pass 5, A-AI, a/realism-5). Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/soggy_bits.py -- <out_dir> <repo_root>
# Replaces the cartoon Studio AI seaweed and barnacle crust (Config.MUTANTS.SeaweedMesh / BarnacleMesh) with:
#   Sargassum.fbx  - a clump of Gulf sargassum weed (gold-brown branching fronds, little leaves, round air bladders)
#                    as alpha cards: a matted cap that hangs down in strands; 1.05 x 1.25 x 1.05 studs (the old box)
#   Barnacles.fbx  - a crust of acorn barnacles (ridged chalky cones, dark craters) and two small mussels on a thin
#                    film of slime; 1 x 0.56 x 0.99 studs (the old box), the crust's up = Roblox +Y
# Both static (no bones), each with its own 512 PBR maps for a SurfaceAppearance (Shared.Looks.Sargassum / Barnacles).
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
from rdetail import set_detail
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
os.makedirs(OUT, exist_ok=True)
reset()
rng = np.random.default_rng(21)


def export_static(objs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, global_scale=1.0,
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", axis_forward="Z", axis_up="Y",
                             bake_anim=False, mesh_smooth_type="OFF", use_tspace=True, use_triangles=True,
                             path_mode="COPY", embed_textures=True)


# ================================================================== sargassum texture (drawn, RGBA)
S = 512
col = np.zeros((S, S, 3))
alpha = np.zeros((S, S))
yy, xx = np.mgrid[0:S, 0:S] + 0.5
GOLD = srgb((150, 108, 38))  # v3: golden like real sargassum; realism-6: darker, it is soaked
DARK = srgb((84, 58, 22))
BLAD = srgb((156, 110, 40))


def stamp_line(p0, p1, w, c):
    d = np.array(p1) - np.array(p0)
    L = np.linalg.norm(d) + 1e-6
    t = np.clip(((xx - p0[0]) * d[0] + (yy - p0[1]) * d[1]) / L ** 2, 0, 1)
    px, py = p0[0] + t * d[0], p0[1] + t * d[1]
    dist = np.hypot(xx - px, yy - py)
    a = np.clip(w - dist + 0.5, 0, 1)
    m = a > alpha * 0.999
    col[m] = c * (0.85 + 0.15 * a[m, None])
    np.maximum(alpha, a, out=alpha)


def stamp_leaf(c0, ang, L, W, c):
    ca, sa = math.cos(ang), math.sin(ang)
    u = (xx - c0[0]) * ca + (yy - c0[1]) * sa
    v = -(xx - c0[0]) * sa + (yy - c0[1]) * ca
    t = np.clip(u / L, 0, 1)
    half = W * np.sin(np.pi * t) * (1 + 0.15 * np.sin(u * 0.9))  # serrated edge
    inside = (u > 0) & (u < L) & (np.abs(v) < half)
    a = inside.astype(float)
    shade = 0.8 + 0.35 * (1 - np.abs(v) / np.maximum(half, 1e-3)) - 0.25 * (np.abs(v) < 0.8)  # midrib
    m = inside & (a > alpha * 0.999)
    col[m] = c * shade[m, None]
    np.maximum(alpha, a, out=alpha)


def stamp_bladder(c0, r, c):
    d = np.hypot(xx - c0[0], yy - c0[1])
    a = np.clip(r - d + 0.5, 0, 1)
    hl = np.clip(1 - np.hypot(xx - c0[0] + r * 0.35, yy - c0[1] + r * 0.35) / (r * 0.5), 0, 1)
    m = a > 0.01
    col[m] = (c * (0.7 + 0.3 * (1 - d[m] / r))[:, None]) + hl[m, None] * 0.35
    np.maximum(alpha, a, out=alpha)


# four fronds side by side, each a quarter of the texture wide, hanging from the top (v = 0) to the bottom
for f in range(4):
    x0 = S * (f + 0.5) / 4
    pts = [(x0 + rng.uniform(-6, 6), 0)]
    for k in range(1, 9):
        pts.append((x0 + 14 * math.sin(k * 0.9 + f) + rng.uniform(-4, 4), S * k / 8.3))
    for a, b in zip(pts[:-1], pts[1:]):
        stamp_line(a, b, 3.2, DARK * 1.4)
    for k in range(1, len(pts) - 1):
        for side in (-1, 1, -1, 1):
            base = pts[k]
            ang = math.radians(90 + side * rng.uniform(35, 60))
            br = (base[0] + side * rng.uniform(14, 34), base[1] + rng.uniform(4, 30))
            stamp_line(base, br, 2.2, DARK * 1.4)
            stamp_leaf(br, math.atan2(br[1] - base[1], br[0] - base[0]), rng.uniform(34, 52), rng.uniform(7, 10), GOLD * rng.uniform(0.9, 1.15))
            for q in range(rng.integers(2, 5)):
                stamp_bladder((base[0] + side * rng.uniform(4, 26), base[1] + rng.uniform(-8, 20)), rng.uniform(5, 7.5), BLAD)
alpha[:3] = 0
alpha[-3:] = 0
col = np.clip(col * (1 + 0.1 * (rng.random((S, S, 1)) - 0.5)), 0, 1)
base = os.path.join(OUT, "Sargassum")
save_np(np.flipud(np.concatenate([col, alpha[:, :, None]], 2)), base + "_Color.png", S, "sRGB")  # rows drawn top-down
save_np(np.tile(np.array([0.5, 0.5, 1.0]), (S, S, 1)), base + "_Normal.png", S, "Non-Color")
save_np(np.full((S, S, 3), 0.16), base + "_Rough.png", S, "Non-Color")  # soaked: very shiny

# cards: a matted cap (crossing cards over the top) and hanging strands round the sides, gently curved
bm = bmesh.new()
uvl = bm.loops.layers.uv.new("UVMap")


def card(top, down, side, L, W, f, bend):
    """a curved strip from top, hanging along down, W wide along side; mapped to frond column f (0..3)."""
    n = 5
    rows = []
    for i in range(n + 1):
        t = i / n
        c = top + down * (L * t) + bend * (t * t)
        rows.append((c - side * W / 2, c + side * W / 2, t))
    u0, u1 = f / 4 + 0.01, (f + 1) / 4 - 0.01
    for flip in (False, True):
        vs = [(bm.verts.new(a), bm.verts.new(b2), t) for a, b2, t in rows]
        for i in range(n):
            a0, b0, t0 = vs[i]
            a1, b1, t1 = vs[i + 1]
            quad = [a0, b0, b1, a1] if not flip else [b0, a0, a1, b1]
            fc = bm.faces.new(quad)
            uvs = {a0: (u0, 1 - t0), b0: (u1, 1 - t0), b1: (u1, 1 - t1), a1: (u0, 1 - t1)}
            for lp in fc.loops:
                lp[uvl].uv = uvs[lp.vert]


# realism-6 (v2): the weed lies FLAT and wet, plastered over the head like soaked hair and hanging straight down
# (v1's flared strands and crossing cap read as brown spiky hair). Each strand follows a dome (radius R) from near the
# crown down past the sides, then drops; strands are wide and overlap so it reads as one wet mat.
H = 0.62
R = 0.5


def drape(a, w, f, reach):
    n = 8
    rows = []
    for i in range(n + 1):
        t = i / n
        pol = math.radians(8 + t * reach)  # polar angle from the crown
        r = R + 0.012 * i  # each row a hair further out, so overlapping strands don't fight
        if pol <= math.radians(95):
            c = Vector((math.sin(pol) * math.cos(a) * r, math.sin(pol) * math.sin(a) * r, H - R + math.cos(pol) * r))
            tang = Vector((math.cos(pol) * math.cos(a), math.cos(pol) * math.sin(a), -math.sin(pol)))
        else:  # past the side: hangs straight down, a touch inward (wet weight)
            c0 = Vector((math.cos(a) * r, math.sin(a) * r, H - R))
            extra = (pol - math.radians(95)) * R
            c = c0 + Vector((0, 0, -extra)) - Vector((math.cos(a), math.sin(a), 0)) * extra * 0.08
            tang = Vector((0, 0, -1))
        side = tang.cross(Vector((math.cos(a), math.sin(a), 0))).normalized() if pol > 0.05 else Vector((-math.sin(a), math.cos(a), 0))
        if side.length < 0.5:
            side = Vector((-math.sin(a), math.cos(a), 0))
        ww = w * (1.0 - 0.35 * t)  # strands narrow toward the tip
        rows.append((c - side * ww / 2, c + side * ww / 2, t))
    u0, u1 = f / 4 + 0.01, (f + 1) / 4 - 0.01
    for flip in (False, True):
        vs = [(bm.verts.new(a0), bm.verts.new(b0), t) for a0, b0, t in rows]
        for i in range(n):
            a0, b0, t0 = vs[i]
            a1, b1, t1 = vs[i + 1]
            quad = [a0, b0, b1, a1] if not flip else [b0, a0, a1, b1]
            fc = bm.faces.new(quad)
            uvs = {a0: (u0, 1 - t0), b0: (u1, 1 - t0), b1: (u1, 1 - t1), a1: (u0, 1 - t1)}
            for lp in fc.loops:
                lp[uvl].uv = uvs[lp.vert]


for k in range(16):
    a = 2 * math.pi * k / 16 + rng.uniform(-0.1, 0.1)
    drape(a, rng.uniform(0.34, 0.44), k % 4, rng.uniform(120, 170))
me = bpy.data.meshes.new("SargassumFur")
bm.to_mesh(me)
bm.free()
sarg = bpy.data.objects.new("SargassumFur", me)  # "Fur" in the name: BlenderModels / loaders cut it out by alpha
bpy.context.scene.collection.objects.link(sarg)
fbx_material(sarg, base, "Sargassum")
export_static([sarg], os.path.join(OUT, "Sargassum.fbx"))
print("SARGASSUM tris", tris_of(sarg), "dims", [round(v, 2) for v in sarg.dimensions])
tick("sargassum")

# ================================================================== barnacle crust
parts = []
spots = []
for k in range(40):
    if len(spots) >= 8:
        break
    p = np.array([rng.uniform(-0.38, 0.38), rng.uniform(-0.38, 0.38)])
    r = rng.uniform(0.09, 0.19)
    if np.linalg.norm(p) + r > 0.5:
        continue
    if all(np.linalg.norm(p - q) > (r + rq) * 0.85 for q, rq in spots):
        spots.append((p, r))
for p, r in spots:
    h = r * rng.uniform(0.9, 1.3)
    o = tube("Barnacle", [Vector((p[0], p[1], -0.04)), Vector((p[0], p[1], h * 0.55)), Vector((p[0], p[1], h)),
                          Vector((p[0], p[1], h * 0.82))], [r, r * 0.78, r * 0.5, r * 0.22], sides=10)
    P = verts_np(o)
    ang = np.arctan2(P[:, 1] - p[1], P[:, 0] - p[0])
    rad = np.hypot(P[:, 0] - p[0], P[:, 1] - p[1])
    k6 = 1 + 0.08 * np.cos(ang * 6)  # six wall plates: a ridged, star-like outline
    P[:, 0] = p[0] + (P[:, 0] - p[0]) * k6
    P[:, 1] = p[1] + (P[:, 1] - p[1]) * k6
    set_verts(o, P)
    parts.append(o)
mussels = []
for (x, y, a) in ((0.3, -0.3, 0.6), (-0.32, 0.28, 2.2)):
    o = uv_sphere("Mussel", (x, y, 0.04), 1.0, (10, 6), scale=(0.07, 0.16, 0.05))
    P = verts_np(o) - np.array([x, y, 0.04])
    ca, sa = math.cos(a), math.sin(a)
    P = np.stack([P[:, 0] * ca - P[:, 1] * sa, P[:, 0] * sa + P[:, 1] * ca, P[:, 2]], 1) + np.array([x, y, 0.04])
    set_verts(o, P)
    mussels.append(o)
film = uv_sphere("Film", (0, 0, -0.03), 1.0, (16, 6), scale=(0.5, 0.49, 0.05))
his = []
for o in parts:
    hh = hi_copy(o, 2)
    P = verts_np(hh)
    z = P[:, 2]
    top = smooth(0.0, 0.15, z)
    n = noise3(P, 14.0)
    c = mix(np.tile(srgb((206, 200, 184)), (len(P), 1)), srgb((150, 138, 112)), np.clip(n + 0.3, 0, 1) * 0.5)
    crater = smooth(0.7, 0.4, np.hypot(P[:, 0] - P[:, 0].mean(), P[:, 1] - P[:, 1].mean()) / (np.ptp(P[:, 0]) / 2 + 1e-4)) * top
    c = mix(c, srgb((60, 52, 44)), crater * 0.85)
    c = mix(c, srgb((90, 104, 60)), smooth(0.05, -0.02, z) * 0.6)  # green slime at the foot
    paint(hh, "Col", np.clip(c, 0, 1))
    paint(hh, "Rough", np.repeat((0.55 - 0.25 * crater)[:, None], 3, 1))
    set_detail(hh, "crust", scale=90.0)
    his.append(hh)
for o in mussels:
    hh = hi_copy(o, 2)
    paint_flat(hh, (34, 36, 52), 0.25)
    his.append(hh)
hh = hi_copy(film, 1)
paint_flat(hh, (70, 84, 50), 0.2, var=0.3, scale=12.0)
his.append(hh)
sarg.hide_render = True
crust = join(parts + mussels + [film], "Barnacles")
smart_uv(crust, margin=0.01)
bbase = os.path.join(OUT, "Barnacles")
bake_set(crust, his, bbase, 512, 1024, ext=0.02, ray=0.05)
fbx_material(crust, bbase, "Barnacles")
export_static([crust], os.path.join(OUT, "Barnacles.fbx"))
print("BARNACLES tris", tris_of(crust), "dims", [round(v, 2) for v in crust.dimensions])
for h2 in his:
    h2.hide_render = True
pbr_preview_material(crust, bbase)
preview(os.path.join(OUT, "barnacles_34.png"), (0, 0, 0.1), 2.0)
crust.hide_render = True
sarg.hide_render = False
m2 = bpy.data.materials.new("Msarg")
m2.use_nodes = True
nt = m2.node_tree
bs = nt.nodes.get("Principled BSDF")
t1 = nt.nodes.new("ShaderNodeTexImage")
t1.image = bpy.data.images.load(base + "_Color.png")
nt.links.new(t1.outputs["Color"], bs.inputs["Base Color"])
nt.links.new(t1.outputs["Alpha"], bs.inputs["Alpha"])
sarg.data.materials.clear()
sarg.data.materials.append(m2)
preview(os.path.join(OUT, "sargassum_34.png"), (0, 0, 0.1), 3.0)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "SoggyBits.blend"), compress=True)
tick("done")
