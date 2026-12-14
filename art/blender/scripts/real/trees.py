# Sunny Bay's trees with real leaves (a/leafy-trees, A-AI 2026-12-13; boss: "can all trees kinda have leaves but not
# fps killing", then "not cheap still needs to look good"). Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/trees.py -- <out_dir> <repo_root>
# Two kinds, each ONE shared model reused by every copy in the game (TreeLook.luau clones it):
#   Palm.fbx - a storm-beaten Gulf coconut palm: leaning ringed trunk with a flared foot, a green crownshaft, a cluster
#              of coconuts, 10 green fronds (V-keeled strips, leaflets cut out by alpha), 2 yellowing low fronds and
#              2 dead brown ones hanging against the trunk (storm-beaten). ~24 studs tall as built.
#   Oak.fbx  - a Southern live oak (the Gulf-coast street / yard tree): short thick trunk splitting into low sinuous
#              limbs, a wide flat-topped crown of leaf clumps (dark opaque inner shell + cut-out outer leaf shell +
#              leaf sprays sticking out of the silhouette) and Spanish moss hanging from the limbs. ~19 tall, ~28 wide.
# Each model = two meshes: <Kind>Trunk (opaque: bark, crownshaft, coconuts, the inner leaf shells: writes depth) and
# <Kind>Leaves (alpha cut-out cards, CastShadow off in game). One 1024 RGBA colour atlas + one normal atlas per kind,
# drawn straight in numpy (no Cycles bake). Reference (shape only): Florida coconut palms after a hurricane (bent
# trunks, a few fronds snapped and hanging), Gulf-coast live oaks (crown wider than tall, limbs near the ground,
# Spanish moss). Outputs: Palm.fbx, Palm_Color.png, Palm_Normal.png, Oak.fbx, Oak_Color.png, Oak_Normal.png,
# palm_34.png, oak_34.png (previews), trees.json (native sizes and tris).
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
import numpy as np
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
os.makedirs(OUT, exist_ok=True)
reset()
S = 1024
info = {}


def export_static(objs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, global_scale=1.0,
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", axis_forward="Z", axis_up="Y",
                             bake_anim=False, mesh_smooth_type="FACE", use_tspace=True, use_triangles=True,
                             path_mode="COPY", embed_textures=True)


# ================================================================== drawing helpers (pixel space, y down)
class Canvas:
    def __init__(self, seed):
        self.col = np.zeros((S, S, 3))
        self.alpha = np.zeros((S, S))
        self.h = np.zeros((S, S))  # height for the normal map
        self.rng = np.random.default_rng(seed)

    def leaf(self, c0, ang, L, W, c, shape=1.0, rib=0.25, tipdark=0.0, clip=None):
        """a lanceolate leaf from c0 along ang, length L, half-width W; drawn only inside bbox; clip=(x0,y0,x1,y1)."""
        ca, sa = math.cos(ang), math.sin(ang)
        ex, ey = c0[0] + ca * L, c0[1] + sa * L
        x0 = int(max(math.floor(min(c0[0], ex) - W - 2), 0 if clip is None else clip[0]))
        x1 = int(min(math.ceil(max(c0[0], ex) + W + 2), S if clip is None else clip[2]))
        y0 = int(max(math.floor(min(c0[1], ey) - W - 2), 0 if clip is None else clip[1]))
        y1 = int(min(math.ceil(max(c0[1], ey) + W + 2), S if clip is None else clip[3]))
        if x1 <= x0 or y1 <= y0:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1] + 0.5
        u = (xx - c0[0]) * ca + (yy - c0[1]) * sa
        v = -(xx - c0[0]) * sa + (yy - c0[1]) * ca
        t = np.clip(u / L, 0, 1)
        half = W * np.sin(np.pi * np.clip(t, 0, 1)) ** shape
        a = np.clip(half - np.abs(v) + 0.6, 0, 1) * ((u > 0) & (u < L))
        across = np.abs(v) / np.maximum(half, 1e-3)
        shade = 0.88 + 0.22 * (1 - across) - rib * (np.abs(v) < 0.7) * -1.0  # midrib lighter
        shade = shade * (1 - tipdark * smooth(0.7, 1.0, t))
        sub = self.alpha[y0:y1, x0:x1]
        m = a > 0.02
        cc = np.asarray(c)[None, None, :] * shade[:, :, None]
        blend = a[:, :, None]
        self.col[y0:y1, x0:x1] = np.where(m[:, :, None], self.col[y0:y1, x0:x1] * (1 - blend) + cc * blend, self.col[y0:y1, x0:x1])
        np.maximum(sub, a, out=sub)
        hh = self.h[y0:y1, x0:x1]
        np.maximum(hh, a * (0.6 + 0.4 * (1 - across)), out=hh)

    def line(self, p0, p1, w, c):
        x0 = int(max(min(p0[0], p1[0]) - w - 2, 0)); x1 = int(min(max(p0[0], p1[0]) + w + 2, S))
        y0 = int(max(min(p0[1], p1[1]) - w - 2, 0)); y1 = int(min(max(p0[1], p1[1]) + w + 2, S))
        if x1 <= x0 or y1 <= y0:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1] + 0.5
        d = np.array(p1, float) - np.array(p0, float)
        L2 = max(float(d @ d), 1e-6)
        t = np.clip(((xx - p0[0]) * d[0] + (yy - p0[1]) * d[1]) / L2, 0, 1)
        dist = np.hypot(xx - (p0[0] + t * d[0]), yy - (p0[1] + t * d[1]))
        a = np.clip(w - dist + 0.5, 0, 1)
        m = a > 0.02
        cc = np.asarray(c)[None, None, :] * (0.85 + 0.15 * a[:, :, None])
        self.col[y0:y1, x0:x1] = np.where(m[:, :, None], self.col[y0:y1, x0:x1] * (1 - a[:, :, None]) + cc * a[:, :, None], self.col[y0:y1, x0:x1])
        sub = self.alpha[y0:y1, x0:x1]
        np.maximum(sub, a, out=sub)

    def save(self, base):
        # bleed colour into empty texels (no dark fringes when mips blend), keep alpha
        col, al = self.col.copy(), self.alpha
        known = al > 0.05
        for _ in range(10):
            acc = np.zeros_like(col); cnt = np.zeros(al.shape)
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                acc += np.roll(np.roll(col * known[:, :, None], dy, 0), dx, 1)
                cnt += np.roll(np.roll(known.astype(float), dy, 0), dx, 1)
            grow = (~known) & (cnt > 0)
            col[grow] = acc[grow] / cnt[grow, None]
            known = known | grow
        save_np(np.flipud(np.concatenate([np.clip(col, 0, 1), np.clip(al, 0, 1)[:, :, None]], 2)), base + "_Color.png", S, "sRGB")
        # normal from height (OpenGL, green up); strength k
        h = self.h
        k = 2.2
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
        gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
        n = np.stack([-gx, gy, np.ones_like(h)], 2)  # y down in pixel space -> flip for v up
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        save_np(np.flipud(n * 0.5 + 0.5), base + "_Normal.png", S, "Non-Color")


def px_uv(x, y):
    """pixel (y down) -> UV (v up)."""
    return (x / S, 1 - y / S)


class Builder:
    """a bmesh with per-loop UVs; faces kept in the order added (Roblox draws a cut-out mesh in that order)."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.cache = {}

    def vert(self, p, share):
        if not share:
            return self.bm.verts.new(p)
        k = (round(p[0], 4), round(p[1], 4), round(p[2], 4))
        v = self.cache.get(k)
        if v is None:
            v = self.cache[k] = self.bm.verts.new(p)
        return v

    def face(self, pts, uvs, flip=False, share=False):
        vs = [self.vert(p, share) for p in pts]
        if flip:
            vs, uvs = vs[::-1], uvs[::-1]
        f = self.bm.faces.new(vs)
        for lp, uv in zip(f.loops, uvs):
            lp[self.uv].uv = uv
        f.smooth = True
        return f

    def grid(self, rows, uvrows, double=False):
        """rows: list of lists of points (same length); uvrows: same shape of UVs. Quads between rows."""
        nr, nc = len(rows), len(rows[0])
        for flip in ((False, True) if double else (False,)):
            V = [[self.bm.verts.new(p) for p in r] for r in rows]
            for i in range(nr - 1):
                for j in range(nc - 1):
                    q = [V[i][j], V[i][j + 1], V[i + 1][j + 1], V[i + 1][j]]
                    u = [uvrows[i][j], uvrows[i][j + 1], uvrows[i + 1][j + 1], uvrows[i + 1][j]]
                    if flip:
                        q, u = q[::-1], u[::-1]
                    f = self.bm.faces.new(q)
                    for lp, uv in zip(f.loops, u):
                        lp[self.uv].uv = uv
                    f.smooth = True

    def finish(self, merge=False):
        if merge:
            bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        return o


def tube(b, spine, radii, sides, u0, u1, v0, v1, cap=False, twist=0.0):
    """a tube along spine points with radius per point, mapped to atlas rect u0..u1 (around) x v0..v1 (along)."""
    n = len(spine)
    rows, uvs = [], []
    prev_side = None
    for i, p in enumerate(spine):
        p = Vector(p)
        t = (Vector(spine[min(i + 1, n - 1)]) - Vector(spine[max(i - 1, 0)])).normalized()
        ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        side = t.cross(ref).normalized() if prev_side is None else (prev_side - t * prev_side.dot(t)).normalized()
        prev_side = side
        up = side.cross(t).normalized()
        r = radii[i]
        row, uvr = [], []
        for k in range(sides + 1):
            a = 2 * math.pi * k / sides + twist * i
            row.append(p + (side * math.cos(a) + up * math.sin(a)) * r)
            uvr.append((u0 + (u1 - u0) * k / sides, v0 + (v1 - v0) * i / (n - 1)))
        rows.append(row)
        uvs.append(uvr)
    b.grid(rows, uvs)
    if cap:
        c = Vector(spine[-1])
        uc = ((u0 + u1) / 2, v1)
        for k in range(sides):
            b.face([rows[-1][k], rows[-1][k + 1], c], [uvs[-1][k], uvs[-1][k + 1], uc])


def pick_rect(rng, rect, size):
    """a random size x size patch (pixels) inside rect=(x0,y0,x1,y1) -> its pixel origin."""
    x0, y0, x1, y1 = rect
    return rng.uniform(x0 + 2, x1 - size - 2), rng.uniform(y0 + 2, y1 - size - 2)


# ======================================================================================================== PALM
pc = Canvas(7)
rng = pc.rng
G1 = srgb((68, 150, 50)); G2 = srgb((106, 178, 58)); G3 = srgb((150, 198, 70))
YEL = srgb((178, 160, 70)); DEAD = srgb((150, 112, 66)); DEAD2 = srgb((118, 86, 52))
RACHIS = srgb((176, 168, 92))
COLW = 136
COLS = 6  # 0-3 green, 4 yellowing, 5 dead
for ci in range(COLS):
    x0 = ci * COLW
    clip = (x0, 0, x0 + COLW, S)
    pc.line((x0 + 2, 4), (x0 + 2, S - 4), 3.0, RACHIS if ci < 5 else DEAD2)
    y = 18.0
    while y < S - 30:
        t = y / S
        prof = math.sin(math.pi * (0.1 + 0.85 * t)) ** 0.7  # leaflets short at the base and tip
        L = (40 + 112 * prof) * rng.uniform(0.9, 1.05)
        ang = math.radians(rng.uniform(52, 64))  # slanting toward the tip (down the column)
        torn = (ci == 4 and rng.random() < 0.18) or (ci == 5 and rng.random() < 0.3) or (ci < 4 and rng.random() < 0.04)
        if torn:
            L *= rng.uniform(0.25, 0.6)  # storm-torn leaflet
        if ci < 4:
            base = G1 * (1 - ci * 0.04) + (G2 - G1) * rng.uniform(0, 1)
            c = mix(base, G3, rng.uniform(0.0, 0.35) * t + 0.1 * (ci == 3))
            tipdark = 0.0
        elif ci == 4:
            c = mix(G2, YEL, rng.uniform(0.45, 1.0))
            tipdark = 0.25
        else:
            c = mix(DEAD, DEAD2, rng.uniform(0, 1))
            tipdark = 0.3
        c = np.clip(c * rng.uniform(0.9, 1.1), 0, 1)
        pc.leaf((x0 + 3, y), ang, L, rng.uniform(4.2, 5.6), c, shape=0.6, rib=-0.12, tipdark=tipdark, clip=clip)
        if ci < 4 and rng.random() < 0.25:  # a yellow-brown tip here and there (salt burn)
            pc.leaf((x0 + 3 + math.cos(ang) * L * 0.8, y + math.sin(ang) * L * 0.8), ang, L * 0.2, 3.2, YEL * 0.9, shape=0.5, rib=0, clip=clip)
        y += rng.uniform(8.5, 11.0)
# bark column: x 840..1024 (around), full height (along the trunk, base at the bottom)
BX0, BX1 = 840, 1024
yy, xx = np.mgrid[0:S, BX0:BX1] + 0.5
u = (xx - BX0) / (BX1 - BX0)
noise = rng.random((S, BX1 - BX0))
fib = np.sin(u * 2 * math.pi * 9 + np.sin(yy * 0.05) * 1.3) * 0.5 + 0.5
ringp = (yy + 6 * np.sin(u * 2 * math.pi * 2 + yy * 0.01)) / 38.0
ring = np.abs((ringp % 1.0) - 0.5) * 2  # 0 at the ring groove
groove = smooth(0.0, 0.22, ring)
BARK = srgb((150, 128, 100)); BARKL = srgb((188, 174, 150)); BARKD = srgb((92, 76, 60))
bc = mix(BARK[None, None, :] * np.ones((S, BX1 - BX0, 1)), BARKL, 0.35 * fib * smooth(0.3, 1.0, ring))
bc = mix(bc, BARKD, (1 - groove) * 0.75)
bc *= (0.92 + 0.16 * noise)[:, :, None]
foot = smooth(820, 1024, yy)  # wet dark foot (bottom of the trunk = bottom rows)
bc = mix(bc, srgb((78, 72, 62)), foot * 0.55)
pc.col[:, BX0:BX1] = bc
pc.alpha[:, BX0:BX1] = 1
pc.h[:, BX0:BX1] = 0.55 * groove + 0.15 * fib
# crownshaft / coconut swatch: x 816..840 (green-brown gradient, top rows green crownshaft, lower rows coconut)
cx0, cx1 = 816, 840
pc.col[:512, cx0:cx1] = srgb((122, 150, 70)) * (0.9 + 0.1 * rng.random((512, cx1 - cx0, 1)))
pc.col[512:, cx0:cx1] = mix(srgb((160, 130, 50)), srgb((96, 120, 46)), np.linspace(0, 1, 512))[:, None, :] * (0.92 + 0.12 * rng.random((512, cx1 - cx0, 1)))
pc.alpha[:, cx0:cx1] = 1
pc.alpha[:2] = 0
pc.save(os.path.join(OUT, "Palm"))
tick("palm atlas")

# ---- palm geometry (Blender Z up; the trunk leans toward +X like a storm bent it)
TH = 21.0
trunk_pts, trunk_r = [], []
for i in range(19):
    t = i / 18
    x = 2.6 * t ** 1.7 - 0.25 * math.sin(t * math.pi)
    trunk_pts.append((x, 0.12 * math.sin(t * 5), TH * t))
    trunk_r.append(0.58 * (1 - 0.36 * t) + 0.32 * math.exp(-t * 14))
top = Vector(trunk_pts[-1])
bt = Builder("PalmTrunk")
tube(bt, trunk_pts, trunk_r, 10, BX0 / S, BX1 / S, 0.0, 0.98)
# crownshaft: a smooth green column on top
cs = [top + Vector((0.05 * k, 0, 0.45 * k)) for k in range(4)]
tube(bt, [tuple(p) for p in cs], [0.40, 0.44, 0.38, 0.22], 10, cx0 / S, cx1 / S, 0.55, 0.98, cap=True)
crown = top + Vector((0.1, 0, 1.25))
# coconuts: a cluster under the crown
for k in range(7):
    a = k * 2.4 + 0.3
    p = top + Vector((math.cos(a) * 0.62, math.sin(a) * 0.62, 0.55 - 0.32 * (k % 3)))
    r = 0.36 + 0.04 * (k % 2)
    bm2 = bmesh.new()
    bmesh.ops.create_uvsphere(bm2, u_segments=8, v_segments=6, radius=r)
    for v in bm2.verts:
        v.co = p + Vector((v.co.x, v.co.y, v.co.z * 1.12))
    for f in bm2.faces:
        pts = [v.co.copy() for v in f.verts]
        uvs = [(((cx0 + cx1) / 2 + (v.co.z - p.z) * 4) / S, 1 - (560 + 380 * (0.5 + 0.5 * (v.co.z - p.z) / r)) / S) for v in f.verts]
        bt.face(pts, uvs)
    bm2.free()
trunk = bt.finish()

bl = Builder("PalmLeaves")
fronds = []
for k in range(14):  # green fronds: up, out and arching down
    a = 2 * math.pi * k / 14 + rng.uniform(-0.15, 0.15)
    a = a + 0.35 * math.sin(a)  # storm-swept: fronds crowd a little toward +X (downwind)
    e = math.radians(rng.uniform(18, 52) if k % 2 == 0 else rng.uniform(-2, 26))
    fronds.append(dict(a=a, e=e, L=rng.uniform(8.2, 10.0), droop=rng.uniform(0.55, 0.85), col=k % 4, W=rng.uniform(1.55, 1.85), twist=rng.uniform(-0.25, 0.25)))
for k in range(2):  # old yellowing fronds, low
    a = math.pi * k + rng.uniform(0.6, 1.2)
    fronds.append(dict(a=a, e=math.radians(-20), L=rng.uniform(7.5, 8.5), droop=0.9, col=4, W=1.5, twist=0.3))
for k in range(2):  # dead, snapped, hanging against the trunk
    a = math.pi * k + rng.uniform(2.0, 2.6)
    fronds.append(dict(a=a, e=math.radians(-72), L=rng.uniform(5.5, 6.5), droop=0.15, col=5, W=1.1, twist=0.0))
fronds.sort(key=lambda f: -f["e"])  # top fronds first (cut-out draw order: far / top before near / low)
N_ST = 12
for f in fronds:
    hdir = Vector((math.cos(f["a"]), math.sin(f["a"]), 0))
    up = Vector((0, 0, 1))
    pts = []
    for i in range(N_ST):
        s = i / (N_ST - 1)
        d = f["L"] * s
        p = crown + hdir * (d * math.cos(f["e"]) + 0.3) + up * (d * math.sin(f["e"]) - f["droop"] * f["L"] * s * s * 0.55)
        pts.append(p)
    u0 = f["col"] * COLW / S
    u1 = (f["col"] * COLW + COLW - 2) / S
    um = (u0 + u1) / 2
    for side in (-1, 1):
        rows, uvr = [], []
        for i, p in enumerate(pts):
            s = i / (N_ST - 1)
            t = (pts[min(i + 1, N_ST - 1)] - pts[max(i - 1, 0)]).normalized()
            sd = t.cross(up).normalized() * side
            n = sd.cross(t).normalized() * side  # roughly up
            w = f["W"] * math.sin(math.pi * (0.06 + 0.9 * s)) ** 0.55
            tw = f["twist"] * s * side
            keel1 = math.radians(18 + 10 * s) + tw  # inner half of the leaflets slopes down from the rachis
            keel2 = math.radians(40 + 25 * s) + tw  # outer half droops more (heavy leaflet tips)
            m1 = p + (sd * math.cos(keel1) - n * math.sin(keel1)) * (w * 0.5)
            m2 = m1 + (sd * math.cos(keel2) - n * math.sin(keel2)) * (w * 0.5)
            v = 1 - (8 + (S - 30) * s) / S
            rows.append([p, m1, m2])
            uvr.append([(u0, v), (um, v), (u1, v)])
        bl.grid(rows, uvr, double=True)
leaves = bl.finish()
info["Palm"] = dict(trunkTris=tris_of(trunk), leafTris=tris_of(leaves))
tick("palm mesh trunk %d leaves %d" % (tris_of(trunk), tris_of(leaves)))

for o in (trunk, leaves):
    fbx_material(o, os.path.join(OUT, "Palm"), o.name)
export_static([trunk, leaves], os.path.join(OUT, "Palm.fbx"))


def preview_mat(o, base, cut):
    mat = bpy.data.materials.new("P_" + o.name)
    mat.use_nodes = True
    nt = mat.node_tree
    bs = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(base + "_Color.png", check_existing=True)
    nt.links.new(tx.outputs["Color"], bs.inputs["Base Color"])
    if cut:
        nt.links.new(tx.outputs["Alpha"], bs.inputs["Alpha"])
        try:
            mat.surface_render_method = "DITHERED"
        except Exception:
            pass
    bs.inputs["Roughness"].default_value = 0.6
    o.data.materials.clear()
    o.data.materials.append(mat)


preview_mat(trunk, os.path.join(OUT, "Palm"), False)
preview_mat(leaves, os.path.join(OUT, "Palm"), True)
preview(os.path.join(OUT, "palm_34.png"), (1.5, 0, 13), 40, size=720)
preview(os.path.join(OUT, "palm_up.png"), (2.5, 0, 21), 13, direction=(-0.7, -0.5, -0.2), size=720)
pdims = [max(o.bound_box[i][j] for o in (trunk, leaves) for i in range(8)) - min(o.bound_box[i][j] for o in (trunk, leaves) for i in range(8)) for j in range(3)]
info["Palm"]["dims"] = pdims
for o in (trunk, leaves):
    o.hide_render = True
tick("palm done")

# ========================================================================================================= OAK
oc = Canvas(11)
rng = oc.rng
OG1 = srgb((56, 122, 44)); OG2 = srgb((84, 152, 52)); OG3 = srgb((134, 184, 66)); ODK = srgb((34, 76, 32))
# A: outer leaf shell (0..512, 0..512): dense small glossy leaves, ~70 % cover
for _ in range(2600):
    p = (rng.uniform(4, 508), rng.uniform(4, 508))
    lit = 0.5 + 0.5 * math.sin(p[0] * 0.031) * math.cos(p[1] * 0.027)  # sunlit and shaded leaf clusters
    c = mix(OG1, OG3, np.clip(rng.uniform(0, 0.7) + 0.45 * lit - 0.15, 0, 1)) * rng.uniform(0.88, 1.12)
    oc.leaf(p, rng.uniform(0, 2 * math.pi), rng.uniform(22, 32), rng.uniform(7, 9.5), np.clip(c, 0, 1), shape=0.8, rib=-0.1, clip=(0, 0, 512, 512))
holes = rng.random((512, 512))
# B: inner shell (512..1024, 0..512): dark, fully covered
oc.col[0:512, 512:1024] = ODK
oc.alpha[0:512, 512:1024] = 1
for _ in range(2400):
    c = mix(ODK, OG1, rng.uniform(0, 1)) * rng.uniform(0.8, 1.1)
    oc.leaf((rng.uniform(516, 1020), rng.uniform(4, 508)), rng.uniform(0, 2 * math.pi), rng.uniform(22, 30), rng.uniform(7, 9), np.clip(c, 0, 1), shape=0.8, rib=-0.08, clip=(512, 0, 1024, 512))
oc.alpha[0:512, 512:1024] = 1
# C: leaf sprays (0..512, 512..768): 4 sprites 128 x 256, twig up the middle from the bottom
BRN = srgb((92, 70, 50))
for sp in range(4):
    x0 = sp * 128
    clip = (x0, 512, x0 + 128, 768)
    stem = [(x0 + 64 + rng.uniform(-6, 6), 762)]
    for k in range(1, 7):
        stem.append((x0 + 64 + rng.uniform(-14, 14), 762 - k * 38))
    for p0, p1 in zip(stem[:-1], stem[1:]):
        oc.line(p0, p1, 2.0, BRN)
    for k in range(60):
        j = rng.integers(0, len(stem) - 1)
        t = rng.uniform(0, 1)
        p = (stem[j][0] * (1 - t) + stem[j + 1][0] * t, stem[j][1] * (1 - t) + stem[j + 1][1] * t)
        ang = math.radians(rng.uniform(-170, -10))
        c = np.clip(mix(OG1, OG3, rng.uniform(0, 1)) * rng.uniform(0.85, 1.12), 0, 1)
        oc.leaf(p, ang, rng.uniform(20, 30), rng.uniform(7, 9), c, shape=0.8, rib=-0.1, clip=clip)
# D: bark (512..768, 512..1024): deep furrowed dark grey-brown
BX0, BX1, BY0, BY1 = 512, 768, 512, 1024
yy, xx = np.mgrid[BY0:BY1, BX0:BX1] + 0.5
nz = rng.random((BY1 - BY0, BX1 - BX0))
fur = np.sin((xx - BX0) / (BX1 - BX0) * 2 * math.pi * 7 + np.sin(yy * 0.045) * 1.8 + np.sin(yy * 0.013) * 2.5)
plate = smooth(-0.25, 0.55, fur)
oc.col[BY0:BY1, BX0:BX1] = mix(srgb((70, 58, 48))[None, None, :] * np.ones((BY1 - BY0, BX1 - BX0, 1)), srgb((128, 112, 96)), plate * 0.85) * (0.9 + 0.2 * nz)[:, :, None]
oc.alpha[BY0:BY1, BX0:BX1] = 1
oc.h[BY0:BY1, BX0:BX1] = plate * 0.9
# E: Spanish moss (768..1024, 512..1024): 2 sprites 128 x 512, grey-green strands hanging from the top
MOSS = srgb((150, 160, 128)); MOSSD = srgb((112, 124, 98))
for sp in range(2):
    x0 = 768 + sp * 128
    for k in range(46):
        x = x0 + rng.uniform(10, 118)
        L = rng.uniform(160, 500) * (1 - abs(x - (x0 + 64)) / 90)
        y = 516.0
        px = x
        c = mix(MOSSD, MOSS, rng.uniform(0, 1))
        while y < 516 + L and y < 1020:
            nx = px + rng.uniform(-3, 3)
            ny = y + rng.uniform(10, 16)
            oc.line((px, y), (nx, ny), rng.uniform(1.0, 1.7), c)
            if rng.random() < 0.35:
                oc.line((px, y), (px + rng.uniform(-9, 9), y + rng.uniform(6, 14)), 0.9, c)
            px, y = nx, ny
oc.save(os.path.join(OUT, "Oak"))
tick("oak atlas")

# ---- oak geometry
bt = Builder("OakTrunk")
bark = (BX0 / S, BX1 / S, 1 - BY1 / S, 1 - BY0 / S)
tube(bt, [(0, 0, -0.6), (0.1, 0.05, 1.5), (0.15, 0.0, 3.4), (0.2, -0.1, 4.6)], [1.75, 1.35, 1.2, 1.15], 10, *bark)
limbs = []
clumps = []
for k in range(5):
    a = 2 * math.pi * k / 5 + rng.uniform(-0.3, 0.3)
    hd = Vector((math.cos(a), math.sin(a), 0))
    sd = Vector((-hd.y, hd.x, 0))
    reach = rng.uniform(9.5, 12.5)
    rise = rng.uniform(7.5, 10.5)
    pts = []
    for i in range(7):
        t = i / 6
        p = Vector((0.2, -0.1, 4.0)) + hd * (reach * t) + Vector((0, 0, rise * (t ** 0.75) * (1 - 0.15 * t))) + sd * (1.4 * math.sin(t * 3.4 + k))
        pts.append(p)
    radii = [0.85 * (1 - 0.7 * i / 6) + 0.12 for i in range(7)]
    tube(bt, [tuple(p) for p in pts], radii, 8, *bark)
    limbs.append(pts)
    clumps.append((pts[-1] + Vector((0, 0, 0.6)), rng.uniform(3.6, 4.4)))
    clumps.append((pts[3] + Vector((0, 0, 2.6)), rng.uniform(3.0, 3.6)))
    for b_ in range(2):  # two sub-branches
        j = 2 + 2 * b_
        sa = a + (0.9 if b_ else -0.9)
        sh = Vector((math.cos(sa), math.sin(sa), 0))
        s0 = pts[j]
        sp = [s0 + sh * (3.8 * t) + Vector((0, 0, 3.0 * t ** 0.8)) for t in (0, 0.33, 0.66, 1.0)]
        tube(bt, [tuple(p) for p in sp], [radii[j] * 0.65, 0.35, 0.25, 0.14], 6, *bark)
        clumps.append((sp[-1] + Vector((0, 0, 0.5)), rng.uniform(2.8, 3.4)))
clumps.append((Vector((0.3, 0, 13.2)), 4.6))  # the crown top
clumps.append((Vector((-1.5, 2.0, 12.0)), 3.8))


def ico(center, r, sub, flat, seed):
    bm2 = bmesh.new()
    bmesh.ops.create_icosphere(bm2, subdivisions=sub, radius=1.0)
    out = []
    lr = np.random.default_rng(seed)
    for v in bm2.verts:
        d = v.co.normalized()
        nrm = 1 + 0.18 * math.sin(d.x * 5.1 + seed) * math.cos(d.y * 4.3 - seed) + lr.uniform(-0.06, 0.06)
        v.co = center + Vector((d.x * r * nrm, d.y * r * nrm, d.z * r * nrm * flat))
    for f in bm2.faces:
        out.append([v.co.copy() for v in f.verts])
    bm2.free()
    return out


# inner shells (opaque, in the trunk mesh: dark leafy core that writes depth)
for ci, (c, r) in enumerate(clumps):
    for tri in ico(c, r * 0.82, 2, 0.68, ci):
        ox, oy = pick_rect(rng, (512, 0, 1024, 512), 150)
        uvs = [px_uv(ox + 10, oy + 140), px_uv(ox + 140, oy + 140), px_uv(ox + 75, oy + 10)]
        bt.face(tri, uvs, share=True)
trunk = bt.finish()

bl = Builder("OakLeaves")
order = sorted(range(len(clumps)), key=lambda i: -clumps[i][0].z)  # top clumps first
for ci in order:
    c, r = clumps[ci]
    for tri in ico(c, r, 2, 0.72, ci + 50):
        ox, oy = pick_rect(rng, (0, 0, 512, 512), 190)
        uvs = [px_uv(ox + 10, oy + 180), px_uv(ox + 180, oy + 180), px_uv(ox + 95, oy + 10)]
        bl.face(tri, uvs, share=True)
# leaf sprays sticking out of each clump's silhouette (double-sided)
for ci in order:
    c, r = clumps[ci]
    for k in range(8):
        th = rng.uniform(0, 2 * math.pi)
        ph = rng.uniform(-0.45, 1.1)
        d = Vector((math.cos(th) * math.cos(ph), math.sin(th) * math.cos(ph), math.sin(ph))).normalized()
        sd = d.cross(Vector((0, 0, 1)))
        if sd.length < 0.1:
            sd = Vector((1, 0, 0))
        sd.normalize()
        tv = sd.cross(d).normalized()  # up along the surface: the card faces outward (normal ~ d)
        if tv.z < 0:
            tv = -tv
        tv = (tv + d * 0.45).normalized()  # leaning out of the clump a little
        L, W = r * 1.0, r * 0.75
        base = c + Vector((d.x * r * 0.62, d.y * r * 0.62, d.z * r * 0.48)) - tv * L * 0.25
        tip = base + tv * L
        sp = rng.integers(0, 4)
        x0 = sp * 128
        q = [base - sd * W / 2, base + sd * W / 2, tip + sd * W / 2, tip - sd * W / 2]
        uv = [px_uv(x0 + 2, 766), px_uv(x0 + 126, 766), px_uv(x0 + 126, 514), px_uv(x0 + 2, 514)]
        bl.face(q, uv)
        bl.face(q, uv, flip=True)
# Spanish moss hanging from the limbs (double-sided, 3 rows so it sways in the curve)
for li, pts in enumerate(limbs):
    for j in (2, 4, 5):
        p = pts[j] + Vector((0, 0, -0.3))
        a = rng.uniform(0, math.pi)
        sd = Vector((math.cos(a), math.sin(a), 0))
        L = rng.uniform(2.6, 4.2)
        W = rng.uniform(1.0, 1.5)
        sp = rng.integers(0, 2)
        x0 = 768 + sp * 128
        rows, uvr = [], []
        for i in range(4):
            t = i / 3
            cc = p + Vector((0, 0, -L * t)) + Vector((-sd.y, sd.x, 0)) * (0.25 * t * t)
            rows.append([cc - sd * W / 2, cc + sd * W / 2])
            v = 516 + (L / 4.2) * 500 * t
            uvr.append([px_uv(x0 + 2, v), px_uv(x0 + 126, v)])
        bl.grid(rows, uvr, double=True)
leaves = bl.finish()
info["Oak"] = dict(trunkTris=tris_of(trunk), leafTris=tris_of(leaves), clumps=len(clumps))
tick("oak mesh trunk %d leaves %d" % (tris_of(trunk), tris_of(leaves)))
for o in (trunk, leaves):
    fbx_material(o, os.path.join(OUT, "Oak"), o.name)
export_static([trunk, leaves], os.path.join(OUT, "Oak.fbx"))
preview_mat(trunk, os.path.join(OUT, "Oak"), False)
preview_mat(leaves, os.path.join(OUT, "Oak"), True)
preview(os.path.join(OUT, "oak_34.png"), (0, 0, 8), 48, size=720)
preview(os.path.join(OUT, "oak_up.png"), (4, 0, 10), 12, direction=(-0.7, -0.5, -0.35), size=720)
info["Oak"]["dims"] = [max(o.bound_box[i][j] for o in (trunk, leaves) for i in range(8)) - min(o.bound_box[i][j] for o in (trunk, leaves) for i in range(8)) for j in range(3)]
with open(os.path.join(OUT, "trees.json"), "w") as fh:
    json.dump(info, fh, indent=1)
print("TREES", json.dumps(info))
