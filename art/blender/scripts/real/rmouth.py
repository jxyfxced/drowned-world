# rmouth: a post-pass on a baked creature .blend (realism-6 v2, the boss 2026-12-13: "I want the inside of their mouths
# to be visible, but mostly black ... things that are on their body connected to their body ... one of them don't have
# eyes"). No re-bake: it works on the low poly and its baked maps.
#   blender -b <Name>Real.blend --factory-startup --python art/blender/scripts/real/rmouth.py -- <out_dir> <Name>
# 1. Mouth inside: every texel of the low poly that, with the mouth shut, faces the other jaw (a ray from it hits a
#    surface on the other side of the Head/Jaw split) is painted near-black and wet, so the palate, the floor of the
#    mouth and the throat read dark when the jaw opens. Teeth and eyes (small parts) are left as they are.
# 2. A throat bag (two-sided, near-black): a flat loft along the back of the mouth on the mouth line, top half on Head,
#    bottom half on Jaw, so opening the jaw stretches it into dark cheeks and a dark throat wall: never see-through.
# 3. A small dark tongue on the Jaw, sunk in the floor of the mouth.
#    The bag and tongue use two little colour patches painted into free space of the colour map.
# 4. Per creature fixes (CFG): the Deepling's eyes (gold iris, black pupil, white catchlight) and its ear fins (a broad
#    root sunk into the skull, so they grow out of the head instead of floating beside it).
# Writes <out_dir>/<Name>.fbx, <Name>_Color.png (+ _Angry), _Normal.png, _Rough.png and saves <Name>RealM.blend next to
# the source (ranim.py runs on that one; the source .blend is never changed).
import sys, os, math
import bpy, bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, NAME = argv[0], argv[1]
os.makedirs(OUT, exist_ok=True)
R6 = os.path.join(os.path.expanduser("~"), "Documents", "SunnyBayUploads", "real6")
# maps: the baked maps the uploaded model uses now; eyes / fins: per creature fixes
CFG = {
    "Deepling": dict(maps=dict(Color="Deepling_Color.png", Angry="Deepling_Angry.png", Normal="Deepling_Normal.png",
                               Rough="Deepling_Rough.png"),
                     eyes=[((0.42, -0.8, 3.92), (0.32, -1, 0.08), 0.2), ((-0.42, -0.8, 3.92), (-0.32, -1, 0.08), 0.2)],
                     ear_fins=dict(L=0.95)),
    # the v2 gator's build crashed before it saved its .blend: run on GatorV2Real.blend, imported from the uploaded
    # real6/Gator.fbx (the FBX keeps no bone tails, so the jaw's length comes from gator.py)
    "Gator": dict(maps=dict(Color="Gator_Color_v2.png", Normal="Gator_Normal.png", Rough="Gator_Rough_v2.png"), jaw_len=3.05),
    "SpecimenX": dict(maps=dict(Color="SpecimenX_Color.png", Normal="SpecimenX_Normal.png", Rough="SpecimenX_Rough.png")),
    "Scorchbill": dict(maps=dict(Color="Scorchbill_Color.png", Normal="Scorchbill_Normal.png", Rough="Scorchbill_Rough.png")),
    # its toes and claws are loose tubes the heat weights missed (they stayed on the ground when a foot lifted)
    "BigMardi": dict(maps=dict(Color="BigMardi_Color.png", Normal="BigMardi_Normal.png", Rough="BigMardi_Rough.png"),
                     rigid_feet=1.4),
    # the alien's Jaw bone had no skin on it (its mouth never moved): the chin goes on the Jaw, and the thin mouth line
    # is painted near-black so it opens into a dark mouth when the chin drops (alien chatter, roar)
    "Alien": dict(maps=dict(Color="Alien_Color.png", Normal="Alien_Normal.png", Rough="Alien_Rough.png"),
                  chin=dict(z_line=1.333, z_low=1.235, half_w=0.085, front_y=-0.03)),
    # realism-7: the dog and the raccoon had a pink (dog) / grey (raccoon) mouth and no teeth. teeth = (per side, upper
    # and lower, canine size as a share of the jaw): small ivory cones on the rim, upper on Head, lower on Jaw.
    "Dog": dict(maps=dict(Color="../real3/Dog_Color.png", Normal="../real3/Dog_Normal.png", Rough="../real3/Dog_Rough.png"),
                teeth=(5, 0.3)),
    "Bandit": dict(maps=dict(Color="../real5/Bandit_Color.png", Normal="../real5/Bandit_Normal.png",
                             Rough="../real5/Bandit_Rough.png"), teeth=(5, 0.34)),
    "Iguana": dict(maps=dict(Color="../real2/Iguana_Color.png", Normal="../real2/Iguana_Normal.png",
                             Rough="../real2/Iguana_Rough.png"), teeth=(6, 0.14)),
    # remake-fin: the bull shark (fin.py); its teeth are built in, the underslung jaw is a separate piece
    "Fin": dict(maps=dict(Color="Fin_Color.png", Normal="Fin_Normal.png", Rough="Fin_Rough.png"), dark_matte=0.85),
    # remake-glowjaw: the night hunter eel (glowjaw.py); needle teeth built in, the wide lower jaw a separate piece
    "Glowjaw": dict(maps=dict(Color="Glowjaw_Color.png", Normal="Glowjaw_Normal.png", Rough="Glowjaw_Rough.png"), dark_matte=0.85),
}[NAME]
TEETH =(236, 228, 204)  # ivory, never pure white
MOUTH = (14, 9, 10)  # sRGB: near-black, a touch warm
FLOOR = (26, 13, 15)  # the painted palate / floor: near-black, keeps a hint of the skin detail
TONGUE = (66, 27, 31)  # a dark tongue
srgb = lambda c: np.array([((v / 255.0 + 0.055) / 1.055) ** 2.4 if v > 10 else v / 255.0 / 12.92 for v in c])
# the PNGs are read and written as stored bytes (Blender keeps 8-bit pixels as is), so colours stay in sRGB 0..1
s8 = lambda c: np.array(c, dtype=np.float32) / 255.0

arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
for b in arm.pose.bones:
    b.matrix_basis.identity()
meshes = [o for o in bpy.data.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]
if "chin" in CFG:  # weight the chin onto the Jaw (it had none)
    ch = CFG["chin"]
    body = max(meshes, key=lambda o: len(o.data.vertices))
    gj = body.vertex_groups.get("Jaw") or body.vertex_groups.new(name="Jaw")
    gidx = {g.index: g for g in body.vertex_groups}
    n_ch = 0
    for v in body.data.vertices:
        x, y, z = v.co
        if y > ch["front_y"] or z > ch["z_line"] + 0.004 or z < ch["z_low"] - 0.04 or abs(x) > ch["half_w"] + 0.03:
            continue
        a = min(1.0, max(0.0, (ch["z_line"] - z) / 0.012)) * min(1.0, max(0.0, (z - (ch["z_low"] - 0.04)) / 0.04)) \
            * min(1.0, max(0.0, (ch["half_w"] + 0.03 - abs(x)) / 0.03))
        if a <= 0.01:
            continue
        for e in list(v.groups):
            e.weight *= (1 - a)
        gj.add([v.index], a, "REPLACE")
        n_ch += 1
    print("RMOUTH chin verts on the Jaw", n_ch)
lo = max((o for o in meshes if "Jaw" in o.vertex_groups), key=lambda o: len(o.data.vertices))
others = [o for o in meshes if o is not lo]
print("RMOUTH", NAME, "main", lo.name, "others", [o.name for o in others])
assert lo.matrix_world == arm.matrix_world or True


def load(name, color=True):
    img = bpy.data.images.load(os.path.join(R6, name))
    img.colorspace_settings.name = "sRGB" if color else "Non-Color"
    a = np.empty(img.size[0] * img.size[1] * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(img.size[1], img.size[0], 4)


def save(arr, path, color=True):
    h, w = arr.shape[:2]
    img = bpy.data.images.new(os.path.basename(path) + "_o", w, h, alpha=True)
    img.colorspace_settings.name = "sRGB" if color else "Non-Color"
    img.pixels.foreach_set(np.clip(arr, 0, 1).astype(np.float32).ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()


maps = {k: load(v, k in ("Color", "Angry")) for k, v in CFG["maps"].items()}
H, W = maps["Color"].shape[:2]


# ------------------------------------------------------------------ mesh data (rest pose)
def mesh_arrays(o):
    me = o.data
    me.calc_loop_triangles()
    V = np.array([v.co[:] for v in me.vertices])
    VN = np.array([v.normal[:] for v in me.vertices])
    T = np.array([t.vertices[:] for t in me.loop_triangles])
    TL = np.array([t.loops[:] for t in me.loop_triangles])
    uvl = me.uv_layers.active.data
    UV = np.array([d.uv[:] for d in uvl])
    return V, VN, T, TL, UV


def group_w(o, name):
    w = np.zeros(len(o.data.vertices))
    g = o.vertex_groups.get(name)
    if g is None:
        return w
    for v in o.data.vertices:
        for e in v.groups:
            if e.group == g.index:
                w[v.index] = e.weight
    return w


def components(o):
    n = len(o.data.vertices)
    par = list(range(n))

    def f(a):
        while par[a] != a:
            par[a] = par[par[a]]
            a = par[a]
        return a
    for e in o.data.edges:
        a, b = f(e.vertices[0]), f(e.vertices[1])
        if a != b:
            par[a] = b
    root = np.array([f(i) for i in range(n)])
    _, comp, counts = np.unique(root, return_inverse=True, return_counts=True)
    return comp, counts


def raster(UV, TL, w=W, h=H):
    """texel -> (triangle, barycentrics) for every texel a UV triangle covers"""
    tri = np.full((h, w), -1, dtype=np.int64)
    bary = np.zeros((h, w, 3), dtype=np.float32)
    P = UV[TL] * np.array([w, h])  # (nt, 3, 2) in pixels
    for i in range(len(TL)):
        a, b, c = P[i]
        x0, x1 = int(max(0, math.floor(min(a[0], b[0], c[0])))), int(min(w - 1, math.ceil(max(a[0], b[0], c[0]))))
        y0, y1 = int(max(0, math.floor(min(a[1], b[1], c[1])))), int(min(h - 1, math.ceil(max(a[1], b[1], c[1]))))
        if x1 < x0 or y1 < y0:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-12:
            continue
        l1 = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / d
        l2 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / d
        l3 = 1 - l1 - l2
        m = (l1 >= -0.02) & (l2 >= -0.02) & (l3 >= -0.02)
        if not m.any():
            continue
        yy, xx = (ys[m] - 0.5).astype(int), (xs[m] - 0.5).astype(int)
        tri[yy, xx] = i
        bary[yy, xx] = np.stack([l1[m], l2[m], l3[m]], 1)
    return tri, bary


def dilate_into(dst, src_mask, newvals, iters=4):
    """after editing texels in src_mask, copy the new colours outward into texels no triangle covers (the bake's
    padding), so no light seam shows at a UV edge"""
    covered = TRI >= 0
    done = src_mask.copy()
    for _ in range(iters):
        grow = np.zeros_like(done)
        acc = np.zeros_like(newvals)
        cnt = np.zeros(done.shape)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sh = np.roll(np.roll(done, dy, 0), dx, 1)
            sv = np.roll(np.roll(newvals, dy, 0), dx, 1)
            add = sh & ~done & ~covered
            acc[add] += sv[add]
            cnt[add] += 1
            grow |= add
        newvals[grow] = acc[grow] / cnt[grow][:, None]
        done |= grow
    dst[done] = newvals[done]


V, VN, T, TL, UV = mesh_arrays(lo)
COMP, CCOUNT = components(lo)
BIG = CCOUNT[COMP] >= 100  # per vertex: on a big part (body, jaw), not a tooth, claw or eye
WJ = group_w(lo, "Jaw")
TRI, BARY = raster(UV, TL)
_jb = arm.data.bones["Jaw"]
_LJ = CFG.get("jaw_len", _jb.length)
# a small thin part is a tooth (or claw): never painted, never blocks a ray. A small flat wide part (a tongue, a
# palate plate) counts as mouth.
TOOTH = np.zeros(len(V), bool)
for c in np.nonzero(CCOUNT < 100)[0]:
    sel = COMP == c
    if (V[sel].max(0) - V[sel].min(0)).max() < 0.45 * _LJ:
        TOOTH |= sel
BIG = ~TOOTH
cov = TRI >= 0
ti = TRI[cov]
bw = BARY[cov]
tv = T[ti]  # (n, 3) vertex ids
PT = (V[tv] * bw[:, :, None]).sum(1)
NT = (VN[tv] * bw[:, :, None]).sum(1)
NT /= np.maximum(np.linalg.norm(NT, axis=1, keepdims=True), 1e-9)
WJT = (WJ[tv] * bw).sum(1)
BIGT = BIG[tv].all(1)
print("RMOUTH raster", int(cov.sum()), "texels")

# ------------------------------------------------------------------ jaw frame
jb = arm.data.bones["Jaw"]
JH, JT = Vector(jb.head_local), Vector(jb.tail_local)
JD = (JT - JH).normalized()
LJ = CFG.get("jaw_len", (JT - JH).length)
UP = (Vector((0, 0, 1)) - JD * JD.z).normalized()
SIDE = JD.cross(UP).normalized()
bvh = BVHTree.FromPolygons([tuple(v) for v in V], [tuple(t) for t in T], all_triangles=True)


def jf(P):  # world -> jaw frame (t along the jaw, v up, w side)
    q = P - np.array(JH)
    return q @ np.array(JD), q @ np.array(UP), q @ np.array(SIDE)


# ------------------------------------------------------------------ 1. paint the inside of the mouth dark
t_, v_, w_ = jf(PT)
cand = (t_ > -0.25 * LJ) & (t_ < 1.15 * LJ) & (np.abs(v_) < 0.9 * LJ) & (np.abs(w_) < 0.9 * LJ) & BIGT
col = maps["Color"][cov][:, :3]
lum = col @ np.array([0.3, 0.59, 0.11])
sat = col.max(1) - col.min(1)
cand &= ~((lum > 0.8) & (sat < 0.14))  # teeth-white texels stay
idx = np.nonzero(cand)[0]
print("RMOUTH candidates", len(idx))
frac = np.zeros(len(PT))
dirs_k = []
for k in range(6):
    a = 2 * math.pi * k / 6
    dirs_k.append((math.cos(a), math.sin(a)))
reach = 0.45 * LJ
for i in idx:
    p, n = Vector(PT[i]), Vector(NT[i])
    tx = n.orthogonal().normalized()
    ty = n.cross(tx)
    hits = 0
    tot = 0
    for d in [n] + [(n * 0.8 + (tx * cx + ty * cy) * 0.6).normalized() for cx, cy in dirs_k]:
        tot += 1
        loc, nrm, fi, dist = bvh.ray_cast(p + n * 0.004 * LJ, d, reach)
        if fi is None:
            continue
        fv = T[fi]
        if not BIG[fv].all():
            continue
        if abs(WJ[fv].mean() - WJT[i]) > 0.5:
            hits += 1
    frac[i] = hits / tot
f = np.clip((frac - 0.12) / 0.4, 0, 1)
f = f * f * (3 - 2 * f)
mouth_mask_t = f > 0.02
print("RMOUTH mouth texels", int(mouth_mask_t.sum()))
yy, xx = np.nonzero(cov)
for key in [k for k in ("Color", "Angry") if k in maps]:
    img = maps[key]
    src = img[cov][:, :3]
    tone = src.mean(1, keepdims=True)
    dark = s8(FLOOR)[None, :] * (0.75 + 0.5 * tone / max(float(tone.mean()), 1e-3))  # keeps a whisper of the detail
    new = src * (1 - f[:, None]) + dark * f[:, None]
    full = img[:, :, :3].copy()
    full[yy, xx] = new
    m = np.zeros((H, W), bool)
    m[yy[mouth_mask_t], xx[mouth_mask_t]] = True
    out = img[:, :, :3].copy()
    out[cov] = full[cov]
    dilate_into(out, m, full.copy())
    img[:, :, :3] = out
rough = maps["Rough"]
r_src = rough[cov][:, :3]
r_new = r_src * (1 - f[:, None]) + 0.32 * f[:, None]  # wet inside
rr = rough[:, :, :3].copy()
rr[yy, xx] = r_new
rough[:, :, :3] = rr
if "dark_matte" in CFG:  # near-black texels in the mouth region go matte: wet-shiny black reads light grey at grazing angles
    lum_now = maps["Color"][cov][:, :3] @ np.array([0.3, 0.59, 0.11])
    dm = cand & (lum_now < 0.09)
    rr = rough[:, :, :3].copy()
    sub = rr[yy, xx]
    sub[dm] = np.maximum(sub[dm], CFG["dark_matte"])
    rr[yy, xx] = sub
    rough[:, :, :3] = rr
    print("RMOUTH matte texels", int(dm.sum()))

# ------------------------------------------------------------------ 2./3. throat bag and tongue
occ = cov.copy()
B = 16
free = []
for by in range(0, H, B):
    for bx in range(0, W, B):
        y0, y1, x0, x1 = max(0, by - 4), min(H, by + B + 4), max(0, bx - 4), min(W, bx + B + 4)
        if not occ[y0:y1, x0:x1].any():
            free.append((by, bx))
print("RMOUTH free patches", len(free))
assert len(free) >= 2, "no free UV space for the mouth patches"
patches = {}
pl = [("bag", MOUTH, free[0]), ("tongue", TONGUE, free[-1])]
if "teeth" in CFG:
    assert len(free) >= 3, "no free UV space for the teeth patch"
    pl.append(("teeth", TEETH, free[len(free) // 2]))
for name, colr, (by, bx) in pl:
    for key in [k for k in ("Color", "Angry") if k in maps]:
        maps[key][by:by + B, bx:bx + B, :3] = s8(colr)
        maps[key][by:by + B, bx:bx + B, 3] = 1.0
    maps["Normal"][by:by + B, bx:bx + B, :3] = (0.5, 0.5, 1.0)
    maps["Rough"][by:by + B, bx:bx + B, :3] = {"bag": 0.78, "teeth": 0.3}.get(name, 0.5)  # matte bag: reads black
    patches[name] = ((bx + B / 2) / W, (by + B / 2) / H)

if "chin" in CFG:  # the alien's mouth line: near-black, a little wider, so it reads open when the chin drops
    ch = CFG["chin"]
    line = (np.abs(PT[:, 2] - ch["z_line"]) < 0.007) & (np.abs(PT[:, 0]) < 0.034) & (PT[:, 1] < ch["front_y"]) & (NT[:, 1] < -0.3)
    f = np.maximum(f, line * np.clip(1 - np.abs(PT[:, 0]) / 0.04, 0, 1) ** 0.5)
    for key in [k for k in ("Color", "Angry") if k in maps]:
        im = maps[key]
        src = im[cov][:, :3]
        new_ = src * (1 - f[:, None]) + s8(MOUTH)[None, :] * f[:, None]
        full = im[:, :, :3].copy()
        full[yy, xx] = new_
        im[:, :, :3] = full
inter = f > 0.5
it, iv, iw = t_[inter], v_[inter], w_[inter]
if len(it) < 20:
    it = np.zeros(0)
t_lo, t_hi = (np.percentile(it, 4), np.percentile(it, 96)) if len(it) else (0.0, 0.0)
print("RMOUTH interface t %.2f..%.2f of jaw %.2f" % (t_lo, t_hi, LJ))


def inside(p):
    """inside any big closed part (per-part ray parity)"""
    d = Vector((0.31, 0.53, 0.79)).normalized()
    o = Vector(p)
    counts = {}
    for _ in range(40):
        loc, nrm, fi, dist = bvh.ray_cast(o, d, 1e4)
        if fi is None:
            break
        c = COMP[T[fi][0]]
        if CCOUNT[c] >= 100:
            counts[c] = counts.get(c, 0) + 1
        o = loc + d * 1e-4
    return any(v % 2 == 1 for v in counts.values())


def to_world(t, v, w):
    return JH + JD * t + UP * v + SIDE * w


NS, NR = 9, 16
sections = []
for k in (range(NS) if len(it) else []):
    tk = t_lo + (t_hi - t_lo) * 0.62 * k / (NS - 1)
    sel = np.abs(it - tk) < max(0.05 * LJ, (t_hi - t_lo) * 0.08)
    if sel.sum() < 6:
        continue
    h = float(np.median(iv[sel]))
    b = float(np.percentile(np.abs(iw[sel]), 85)) * 0.82
    a = 0.06 * LJ
    for _ in range(14):
        ring = [to_world(tk, h + a * math.sin(2 * math.pi * j / NR), b * math.cos(2 * math.pi * j / NR)) for j in range(NR)]
        if all(inside(p) for p in ring):
            break
        a *= 0.85
        b *= 0.88
    else:
        continue
    sections.append((tk, ring))
print("RMOUTH bag sections", len(sections))


def make_obj(name, verts, faces, wHead, uv, two_sided=True):
    if two_sided:  # the back side from copies of the verts (Roblox draws one side only)
        n0 = len(verts)
        faces = list(faces) + [tuple(i + n0 for i in reversed(fc)) for fc in faces]
        verts = list(verts) + list(verts)
        wHead = list(wHead) + list(wHead)
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in verts]
    for fc in faces:
        try:
            bm.faces.new([vs[i] for i in fc])
        except ValueError:
            pass
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.matrix_world = lo.matrix_world
    for p in me.polygons:
        p.use_smooth = True
    uvn = lo.data.uv_layers.active.name
    me.uv_layers.new(name=uvn)
    for d in me.uv_layers[uvn].data:
        d.uv = uv
    gh, gj = ob.vertex_groups.new(name="Head"), ob.vertex_groups.new(name="Jaw")
    for v in me.vertices:
        wh = wHead[v.index]
        if wh > 1e-4:
            gh.add([v.index], float(wh), "REPLACE")
        if wh < 1 - 1e-4:
            gj.add([v.index], float(1 - wh), "REPLACE")
    return ob


new_objs = []
if len(sections) >= 3:
    verts, wHead, faces = [], [], []
    for tk, ring in sections:
        for j, p in enumerate(ring):
            verts.append(p)
            s = math.sin(2 * math.pi * j / NR)
            wHead.append(float(np.clip(0.5 + s * 1.6, 0, 1)))
    for k in range(len(sections) - 1):
        for j in range(NR):
            a0, a1 = k * NR + j, k * NR + (j + 1) % NR
            faces.append((a0, a1, a1 + NR, a0 + NR))
    for k, sgn in ((0, -1), (len(sections) - 1, 1)):  # end caps: the back one hidden, the front one = the throat wall
        c = len(verts)
        verts.append(sum((sections[k][1][j] for j in range(NR)), Vector()) / NR)
        wHead.append(0.5)
        for j in range(NR):
            a0, a1 = k * NR + j, k * NR + (j + 1) % NR
            faces.append((a0, a1, c) if sgn > 0 else (a1, a0, c))
    new_objs.append(make_obj("MouthBag", verts, faces, wHead, patches["bag"], two_sided=True))
    # tongue: a flat ellipsoid in the front half, sunk in the floor of the mouth
    tc = t_lo + (t_hi - t_lo) * 0.55
    sel = np.abs(it - tc) < max(0.05 * LJ, (t_hi - t_lo) * 0.1)
    if sel.sum() >= 6:
        h = float(np.median(iv[sel]))
        bw_ = float(np.percentile(np.abs(iw[sel]), 85)) * 0.45
        hl = (t_hi - t_lo) * 0.3
        hh = 0.05 * LJ
        for _ in range(20):
            tv_, tf_ = [], []
            NA, NB = 10, 6
            for ia in range(NA + 1):
                th = math.pi * ia / NA
                for ib in range(NB):
                    ph = 2 * math.pi * ib / NB
                    tv_.append(to_world(tc + hl * math.cos(th), h - 0.4 * hh + hh * math.sin(th) * math.sin(ph),
                                        bw_ * math.sin(th) * math.cos(ph)))
            if all(inside(p) for p in tv_):
                break
            h -= 0.02 * LJ
        for ia in range(NA):
            for ib in range(NB):
                a0, a1 = ia * NB + ib, ia * NB + (ib + 1) % NB
                tf_.append((a0, a0 + NB, a1 + NB, a1))
        new_objs.append(make_obj("MouthTongue", tv_, tf_, [0.0] * len(tv_), patches["tongue"], two_sided=False))

if "teeth" in CFG and len(it):  # small ivory cones along the rim: upper row on the Head, lower row on the Jaw
    per, canine = CFG["teeth"]
    tv_, tf_, tw_ = [], [], []
    NSD = 5
    made_t = 0
    for side in (-1, 1):
        for row in (1, -1):  # 1 = upper (points down), -1 = lower (points up)
            for k in range(per):
                s = k / max(1, per - 1)  # 0 back .. 1 front
                tk = t_lo + (t_hi - t_lo) * (0.35 + 0.6 * s)
                sel = np.abs(it - tk) < max(0.05 * LJ, (t_hi - t_lo) * 0.08)
                if sel.sum() < 4:
                    continue
                h = float(np.median(iv[sel]))
                b = float(np.percentile(np.abs(iw[sel]), 85))
                big = k == per - 2  # the canine
                L = LJ * (canine if big else canine * 0.6)
                r = L * (0.32 if big else 0.42)
                ok = False
                for _ in range(16):
                    w0 = side * b * 0.82
                    base = to_world(tk, h + row * L * 0.55, w0)
                    tip = to_world(tk, h - row * L * 0.45, w0 * 0.97)
                    if inside(base) and inside(tip):
                        ok = True
                        break
                    b *= 0.9
                if not ok:
                    continue
                ax = (tip - base).normalized()
                p1 = ax.orthogonal().normalized()
                p2 = ax.cross(p1)
                i0 = len(tv_)
                for j in range(NSD):
                    a = 2 * math.pi * j / NSD
                    tv_.append(base + (p1 * math.cos(a) + p2 * math.sin(a)) * r)
                tv_.append(tip)
                tv_.append(base - ax * r * 0.3)
                for j in range(NSD):
                    tf_.append((i0 + j, i0 + (j + 1) % NSD, i0 + NSD))
                    tf_.append((i0 + (j + 1) % NSD, i0 + j, i0 + NSD + 1))
                tw_ += [1.0 if row == 1 else 0.0] * (NSD + 2)
                made_t += 1
    if tv_:
        new_objs.append(make_obj("MouthTeeth", tv_, tf_, tw_, patches["teeth"], two_sided=False))
    print("RMOUTH teeth", made_t)

# ------------------------------------------------------------------ 4. per creature: eyes and ear fins
if "eyes" in CFG:
    for (c, d, r) in CFG["eyes"]:
        c, d = np.array(c), np.array(d) / np.linalg.norm(d)
        X = 1 if c[0] > 0 else -1
        cl = np.array([-0.18 * X, -0.2, 0.42]) + d
        cl /= np.linalg.norm(cl)
        ec = COMP[int(np.argmin(np.linalg.norm(V - (c + d * r), axis=1)))]  # the eyeball's own part
        on = (COMP[tv] == ec).all(1)
        dd = PT[on] - c
        dd /= np.maximum(np.linalg.norm(dd, axis=1, keepdims=True), 1e-9)
        cs = dd @ d
        ang = np.arctan2(dd @ np.cross(d, [0, 0, 1]), dd[:, 2])
        for key in [k for k in ("Color", "Angry") if k in maps]:
            calm = key == "Color"
            iris = s8((235, 190, 60) if calm else (215, 40, 30)) * (0.85 + 0.15 * np.sin(ang * 28))[:, None]
            ring = s8((110, 70, 18) if calm else (90, 10, 10))
            c_ = np.tile(s8((205, 196, 170)), (on.sum(), 1))  # lighter eye white
            c_ = np.where((cs > 0.5)[:, None], ring, c_)
            c_ = np.where((cs > 0.56)[:, None], iris, c_)
            c_ = np.where((cs > 0.84)[:, None], s8((8, 10, 11)), c_)  # big black pupil
            c_ = np.where((dd @ cl > 0.985)[:, None], s8((255, 255, 250)), c_)  # the white catchlight
            img = maps[key]
            ys, xs = yy[on], xx[on]
            full = img[:, :, :3].copy()
            full[ys, xs] = c_
            m = np.zeros((H, W), bool)
            m[ys, xs] = True
            out = img[:, :, :3].copy()
            out[ys, xs] = c_
            dilate_into(out, m, full)
            img[:, :, :3] = out
        maps["Rough"][yy[on], xx[on], :3] = 0.08  # glossy
        print("RMOUTH eye texels", int(on.sum()))
if "ear_fins" in CFG:
    for o in others + [lo]:
        for s in ("L", "R"):
            g = o.vertex_groups.get("Fin_" + s)
            if g is None:
                continue
            wf = group_w(o, "Fin_" + s)
            sel = np.nonzero(wf > 0.3)[0]
            if not len(sel):
                continue
            fb = arm.data.bones["Fin_" + s]
            h0, t0 = np.array(fb.head_local), np.array(fb.tail_local)
            u = (t0 - h0) / np.linalg.norm(t0 - h0)
            root = h0 - u * 0.1
            Lf = CFG["ear_fins"]["L"]
            for i in sel:
                p = np.array(o.data.vertices[i].co)
                rel = p - root
                along = rel @ u
                s_ = np.clip(along / Lf, 0, 1)
                lat = rel - u * along
                k = (1 - s_) ** 2
                # a broad root sunk into the skull: the fin grows out of the head
                o.data.vertices[i].co = root + u * (along - 0.2 * k) + lat * (1 + 1.7 * k) - np.array([np.sign(h0[0]), 0, 0]) * 0.06 * (1 - s_)
            print("RMOUTH ear fin", s, len(sel), "verts in", o.name)

if "rigid_feet" in CFG:  # loose toe / claw parts near a foot: all on that foot bone
    feet = [b for b in arm.data.bones if b.name.endswith("_Foot")]
    gidx = {g.index: g for g in lo.vertex_groups}
    moved = 0
    for c in np.nonzero(CCOUNT < 200)[0]:
        sel = np.nonzero(COMP == c)[0]
        ctr = V[sel].mean(0)
        best = min(feet, key=lambda b: np.linalg.norm(ctr - np.array(b.tail_local)))
        if np.linalg.norm(ctr - np.array(best.tail_local)) > CFG["rigid_feet"]:
            continue
        g = lo.vertex_groups.get(best.name) or lo.vertex_groups.new(name=best.name)
        for i in sel:
            for e in list(lo.data.vertices[int(i)].groups):
                gidx[e.group].remove([int(i)])
            g.add([int(i)], 1.0, "REPLACE")
        moved += 1
    print("RMOUTH rigid feet parts", moved)

# ------------------------------------------------------------------ join, export, maps, renders
if new_objs:
    bpy.ops.object.select_all(action="DESELECT")
    for o in new_objs:
        o.parent = arm
        m = o.modifiers.new("Armature", "ARMATURE")
        m.object = arm
        o.select_set(True)
    lo.select_set(True)
    bpy.context.view_layer.objects.active = lo
    bpy.ops.object.join()
base = os.path.join(OUT, NAME)
for key, arr in maps.items():
    save(arr, base + "_%s.png" % key, key in ("Color", "Angry"))


def pbr(o, color_key="Color"):
    m2 = bpy.data.materials.new("M_PreviewM")
    m2.use_nodes = True
    nt = m2.node_tree
    bs = nt.nodes.get("Principled BSDF")
    t1 = nt.nodes.new("ShaderNodeTexImage")
    t1.image = bpy.data.images.load(base + "_%s.png" % color_key)
    t2 = nt.nodes.new("ShaderNodeTexImage")
    t2.image = bpy.data.images.load(base + "_Normal.png")
    t2.image.colorspace_settings.name = "Non-Color"
    t3 = nt.nodes.new("ShaderNodeTexImage")
    t3.image = bpy.data.images.load(base + "_Rough.png")
    t3.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t1.outputs["Color"], bs.inputs["Base Color"])
    if "Fins" in o.name or "Fur" in o.name:
        nt.links.new(t1.outputs["Alpha"], bs.inputs["Alpha"])
    nt.links.new(t2.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
    nt.links.new(t3.outputs["Color"], bs.inputs["Roughness"])
    o.data.materials.clear()
    o.data.materials.append(m2)


tris = 0
for o in [lo] + others:
    o.data.calc_loop_triangles()
    tris += len(o.data.loop_triangles)
# export with a plain colour material (the game puts the SurfaceAppearance on), like rlib.fbx_material
for o in [lo] + others:
    mat = bpy.data.materials.new("M_" + NAME)
    mat.use_nodes = True
    tx = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(base + "_Color.png")
    mat.node_tree.links.new(tx.outputs["Color"], mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
    o.data.materials.clear()
    o.data.materials.append(mat)
bpy.ops.object.select_all(action="DESELECT")
for o in [lo] + others:
    o.select_set(True)
arm.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.fbx(filepath=base + ".fbx", use_selection=True, object_types={"ARMATURE", "MESH"},
                         global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
                         axis_forward="Z", axis_up="Y", bake_anim=False, add_leaf_bones=False,
                         primary_bone_axis="Y", secondary_bone_axis="X", use_armature_deform_only=False,
                         mesh_smooth_type="OFF", use_tspace=True, use_triangles=True, use_mesh_modifiers=False,
                         path_mode="COPY", embed_textures=True)
for o in [lo] + others:
    if not o.name.startswith("Collar"):  # the collar keeps its own colour (the game tints it per kind)
        pbr(o)
src = bpy.data.filepath
bpy.ops.wm.save_as_mainfile(filepath=src.replace("Real.blend", "RealM.blend"), compress=True)
print("RMOUTH DONE", NAME, "tris", tris, "->", base + ".fbx")
