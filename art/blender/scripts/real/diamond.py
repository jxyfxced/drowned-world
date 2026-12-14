# Sunny Bay's own Diamond (a/daily-diamonds, A-AI 2026-12-13): the lobby currency from the daily monster chest.
#   blender -b --factory-startup --python art/blender/scripts/real/diamond.py -- <out_dir> <repo_root>
# Shape: a classic round brilliant seen from the side (flat octagon table, star / kite / upper-girdle facets on the
# crown, a thin girdle, pavilion mains down to a point), chunky toy proportions, small bevels on every edge so each
# facet catches a bright rim. Look: light blue, darker alternate pavilion facets, glossy white streaks on the upper
# left crown, two little sparkles, and a cute face on the front: two big dark-blue eyes with white catchlights, a
# small open smile with a pink tongue, teal blush. Style reference only (boss's two pictures), our own design.
# Maps are rasterised straight into UV space with numpy (exact per-texel colour + roughness, no Cycles bake needed);
# the facets stay flat-shaded in the mesh, so the normal map is flat. One mesh "Diamond", ~1-2k tris.
# Outputs: Diamond.fbx, Diamond_Color.png, Diamond_Normal.png, Diamond_Rough.png, diamond_render.png (transparent,
# for the HUD icon), diamond_34.png (preview).
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
NAME = "Diamond"
TEX = 1024
os.makedirs(OUT, exist_ok=True)
reset()

# ------------------------------------------------------------------ shape (Blender: Z up, front = -Y)
TABLE_R, TABLE_Z = 0.56, 0.44
STAR_R, STAR_Z = 0.80, 0.27
GIRDLE_TOP, GIRDLE_BOT = 0.06, 0.0
PAV_R, PAV_Z = 0.52, -0.50
CULET_Z = -0.95


def ring(r, z, n, off):
    return [(r * math.cos(off + i * 2 * math.pi / n), r * math.sin(off + i * 2 * math.pi / n), z) for i in range(n)]


bm = bmesh.new()
OFF = -math.pi / 2  # vertex 0 of each ring points to the front (-Y)
T = [bm.verts.new(p) for p in ring(TABLE_R, TABLE_Z, 8, OFF)]
S = [bm.verts.new(p) for p in ring(STAR_R, STAR_Z, 8, OFF + math.pi / 8)]
G = [bm.verts.new(p) for p in ring(1.0, GIRDLE_TOP, 16, OFF)]
B = [bm.verts.new(p) for p in ring(1.0, GIRDLE_BOT, 16, OFF)]
P = [bm.verts.new(p) for p in ring(PAV_R, PAV_Z, 8, OFF + math.pi / 8)]
K = bm.verts.new((0, 0, CULET_Z))
bm.faces.new(T)  # table
for i in range(8):
    j = (i + 1) % 8
    bm.faces.new((T[i], T[j], S[i]))  # star
    bm.faces.new((T[j], S[j], G[2 * j], S[i]))  # kite (bezel), under T[j]
    bm.faces.new((S[i], G[2 * i + 1], G[2 * i]))  # upper girdle halves
    bm.faces.new((S[i], G[(2 * i + 2) % 16], G[2 * i + 1]))
for k in range(16):
    m = (k + 1) % 16
    bm.faces.new((G[k], G[m], B[m], B[k]))  # girdle band
for i in range(8):
    j = (i + 1) % 8
    bm.faces.new((B[2 * i], B[2 * i + 1], P[i]))  # lower girdle halves
    bm.faces.new((B[2 * i + 1], B[(2 * i + 2) % 16], P[i]))
    bm.faces.new((B[2 * j], P[j], K, P[i]))  # pavilion main
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
tag = bm.faces.layers.int.new("bevel")
res = bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.012, offset_type="OFFSET", segments=2, profile=0.5,
                      affect="EDGES", clamp_overlap=True)
for f in res["faces"]:
    f[tag] = 1
bmesh.ops.triangulate(bm, faces=bm.faces)
me = bpy.data.meshes.new(NAME)
bm.to_mesh(me)
bm.free()
lo = bpy.data.objects.new(NAME, me)
bpy.context.scene.collection.objects.link(lo)
for p in me.polygons:
    p.use_smooth = False
smart_uv(lo, margin=0.006, angle=40)
tick("mesh %d tris" % tris_of(lo))

# ------------------------------------------------------------------ colour + roughness per point (numpy)
L = np.array([-0.5, -0.6, 0.65])
L /= np.linalg.norm(L)


def S_(c):
    return srgb(np.array(c, dtype=np.float64))


def ell(fx, fz, cx, cz, rx, rz, aa=0.012):
    d = np.sqrt(((fx - cx) / rx) ** 2 + ((fz - cz) / rz) ** 2)
    return smooth(1.0 + aa / min(rx, rz), 1.0 - aa / min(rx, rz), d)


def colour(Pt, N, bevel):
    """Pt (M,3) points on one facet, N its normal (3,), bevel bool -> (M,3) linear colour, (M,) roughness."""
    M = len(Pt)
    x, y, z = Pt[:, 0], Pt[:, 1], Pt[:, 2]
    if bevel:
        base = S_((228, 247, 255)) if N[2] > -0.3 else S_((170, 225, 255))
        rough = 0.05
    elif N[2] > 0.95:
        base = S_((178, 230, 255))
        rough = 0.08
    elif N[2] > 0.3:
        base = S_((150, 214, 250))
        rough = 0.08
    elif N[2] > -0.3:
        base = S_((118, 194, 242))
        rough = 0.1
    else:
        a = math.atan2(N[1], N[0])
        k = int(round(a / (math.pi / 8))) % 2
        base = S_((110, 205, 255)) if k == 0 else S_((80, 178, 250))
        rough = 0.1
    shade = 0.74 + 0.42 * float(np.dot(N, L))
    if N[1] < -0.12 and N[2] < -0.3:
        shade = max(shade, 0.95)  # the face side stays bright
    col = np.tile(np.clip(base * shade, 0, 1), (M, 1))
    r = np.full(M, rough)
    white = np.array([1.0, 1.0, 1.0])
    if not bevel and N[2] > 0.3:
        # glossy streaks on the upper-left crown
        d = x * 0.8 + z * 0.25 + y * 0.15
        st = (smooth(0.07, 0.04, np.abs(d + 0.42)) + smooth(0.035, 0.018, np.abs(d + 0.22))) * smooth(0.15, -0.05, x)
        col = mix(col, white, np.clip(st, 0, 1) * 0.9)
        r = np.minimum(r, 0.04 + 0.1 * (1 - np.clip(st, 0, 1)))
    if N[1] < -0.12 and not bevel:
        fx, fz = x, z
        # sparkles (four-point stars) upper right
        for cx, cz, rr in ((0.56, 0.3, 0.1), (0.74, 0.16, 0.055)):
            dx, dz = np.abs(fx - cx), np.abs(fz - cz)
            star = np.minimum(dx * 7 + dz, dz * 7 + dx)
            col = mix(col, white, smooth(rr, rr * 0.7, star))
        # blush
        for sx in (-1, 1):
            col = mix(col, S_((255, 150, 190)), ell(fx, fz, sx * 0.52, -0.42, 0.1, 0.055) * 0.8)
        # eyes (v2, boss 2026-12-14: "the eyes ... should be a bit like the color in it", "the face ... popping more"):
        # a crisp dark-navy rim, then the diamond's own blue inside (deep at the top, bright diamond-blue glow at
        # the bottom), two pale-blue catchlights. Hard edges (small aa) so the face reads sharp at 60 px.
        for sx in (-1, 1):
            cx, cz = sx * 0.29, -0.2
            rim = ell(fx, fz, cx, cz, 0.17, 0.21, aa=0.006)
            col = mix(col, S_((10, 22, 70)), rim)
            e = ell(fx, fz, cx, cz, 0.136, 0.174, aa=0.006)
            t = np.clip((fz - (cz - 0.15)) / 0.3, 0, 1)  # 0 at the bottom of the eye, 1 at the top
            iris = mix(np.tile(S_((70, 170, 245)), (M, 1)), np.tile(S_((22, 70, 170)), (M, 1)), t ** 0.8)
            col = col * (1 - e[:, None]) + iris * e[:, None]
            r = r * (1 - rim) + 0.04 * rim
            col = mix(col, S_((235, 250, 255)), ell(fx, fz, cx - 0.045, cz + 0.07, 0.058, 0.058, aa=0.005) * rim)
            col = mix(col, S_((200, 238, 255)), ell(fx, fz, cx + 0.055, cz - 0.08, 0.028, 0.028, aa=0.005) * rim)
        # small open smile: a D (flat top) with a pink tongue
        mo = ell(fx, fz, 0.0, -0.43, 0.13, 0.115, aa=0.006) * smooth(-0.425, -0.432, fz)
        col = mix(col, S_((16, 20, 66)), mo)
        tg = ell(fx, fz, 0.0, -0.535, 0.075, 0.055) * mo
        col = mix(col, S_((255, 128, 162)), tg)
        r = r * (1 - mo) + 0.3 * mo
    return col, r


# ------------------------------------------------------------------ rasterise into UV space
me = lo.data
uvl = me.uv_layers.active.data
co = np.array([v.co[:] for v in me.vertices])
btag = me.attributes["bevel"].data if "bevel" in me.attributes else None
colr = np.zeros((TEX, TEX, 3))
roug = np.zeros((TEX, TEX))
mask = np.zeros((TEX, TEX), dtype=bool)
for poly in me.polygons:
    li = list(poly.loop_indices)
    uv = np.array([uvl[i].uv[:] for i in li]) * TEX - 0.5
    V3 = co[[me.loops[i].vertex_index for i in li]]
    N = np.array(poly.normal[:])
    bev = bool(btag[poly.index].value) if btag else False
    x0, y0 = np.floor(uv.min(0)).astype(int) - 1
    x1, y1 = np.ceil(uv.max(0)).astype(int) + 1
    x0, y0 = max(x0, 0), max(y0, 0)
    x1, y1 = min(x1, TEX - 1), min(y1, TEX - 1)
    if x1 < x0 or y1 < y0:
        continue
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
    px = np.stack([gx.ravel(), gy.ravel()], 1).astype(np.float64)
    a, b, c = uv
    v0, v1 = b - a, c - a
    den = v0[0] * v1[1] - v1[0] * v0[1]
    if abs(den) < 1e-12:
        continue
    d = px - a
    w1 = (d[:, 0] * v1[1] - v1[0] * d[:, 1]) / den
    w2 = (v0[0] * d[:, 1] - d[:, 0] * v0[1]) / den
    w0 = 1 - w1 - w2
    eps = 0.9 / max(1.0, math.sqrt(abs(den)))  # about a pixel of slack: no seams
    inside = (w0 >= -eps) & (w1 >= -eps) & (w2 >= -eps)
    if not inside.any():
        continue
    W = np.stack([w0, w1, w2], 1)[inside]
    Pt = W @ V3
    cc, rr = colour(Pt, N, bev)
    ix, iy = px[inside, 0].astype(int), px[inside, 1].astype(int)
    colr[iy, ix] = cc
    roug[iy, ix] = rr
    mask[iy, ix] = True
# dilate 8 px so mip levels don't bleed background
for _ in range(8):
    m = mask.astype(np.float64)
    acc_c = np.zeros_like(colr)
    acc_r = np.zeros_like(roug)
    cnt = np.zeros_like(m)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        sm = np.roll(np.roll(m, dy, 0), dx, 1)
        acc_c += np.roll(np.roll(colr * m[..., None], dy, 0), dx, 1)
        acc_r += np.roll(np.roll(roug * m, dy, 0), dx, 1)
        cnt += sm
    grow = (~mask) & (cnt > 0)
    colr[grow] = acc_c[grow] / cnt[grow][:, None]
    roug[grow] = acc_r[grow] / cnt[grow]
    mask |= grow
base = os.path.join(OUT, NAME)
save_np(colr, base + "_Color.png", None, "sRGB")
save_np(np.repeat(roug[..., None], 3, 2), base + "_Rough.png", None, "Non-Color")
save_np(np.tile(np.array([0.5, 0.5, 1.0]), (TEX, TEX, 1)), base + "_Normal.png", None, "Non-Color")
tick("maps")

# ------------------------------------------------------------------ export
fbx_material(lo, base, NAME)
select_only(lo)
bpy.ops.export_scene.fbx(filepath=base + ".fbx", use_selection=True, object_types={"MESH"},
                         global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
                         axis_forward="Z", axis_up="Y", bake_anim=False, mesh_smooth_type="OFF", use_tspace=True,
                         use_triangles=True, path_mode="COPY", embed_textures=True)
tick("export")
man = dict(name=NAME, version="daily-diamonds-1", tris_total=tris_of(lo), size_blender=[2.0, 2.0, TABLE_Z - CULET_Z],
           front="Blender -Y -> Roblox -Z", script="art/blender/scripts/real/diamond.py (+ rlib.py)", times_s=TIMES)
with open(os.path.join(REPO, "art", "blender", "DiamondReal.json"), "w") as f:
    json.dump(man, f, indent=1)
print("MANIFEST", json.dumps(man))

# ------------------------------------------------------------------ renders (Cycles CPU: safe beside other Blenders)
mat = bpy.data.materials.new("M_Render")
mat.use_nodes = True
nt = mat.node_tree
bs = nt.nodes.get("Principled BSDF")
t1 = nt.nodes.new("ShaderNodeTexImage")
t1.image = bpy.data.images.load(base + "_Color.png")
t3 = nt.nodes.new("ShaderNodeTexImage")
t3.image = bpy.data.images.load(base + "_Rough.png")
t3.image.colorspace_settings.name = "Non-Color"
nt.links.new(t1.outputs["Color"], bs.inputs["Base Color"])
nt.links.new(t3.outputs["Color"], bs.inputs["Roughness"])
# v2: no emission (it washed the shading flat), a lighter coat, so the facets and the face keep their depth
for key, val in (("Coat Weight", 0.35), ("Coat Roughness", 0.05), ("Emission Strength", 0.0)):
    if key in bs.inputs:
        bs.inputs[key].default_value = val
lo.data.materials.clear()
lo.data.materials.append(mat)

sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 256
sc.cycles.use_denoising = False  # v2: the denoiser softened the face; more samples instead
sc.cycles.filter_width = 1.0  # crisper pixels than the default 1.5
sc.render.film_transparent = True
sc.render.resolution_x = sc.render.resolution_y = 512
sc.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("Sky")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.85, 0.93, 1.0, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
sc.world = w
ld = bpy.data.lights.new("Key", "SUN")
ld.energy = 3.6
ld.angle = math.radians(8)
lk = bpy.data.objects.new("Key", ld)
lk.rotation_euler = (math.radians(40), math.radians(-20), math.radians(-30))
sc.collection.objects.link(lk)
cd = bpy.data.cameras.new("Cam")
cd.type = "ORTHO"
cd.ortho_scale = 2.35
cam = bpy.data.objects.new("Cam", cd)
sc.collection.objects.link(cam)
sc.camera = cam


def shot(path, direction, target=(0, 0, -0.22)):
    t = Vector(target)
    cam.location = t + Vector(direction).normalized() * 8
    cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


# v2 final pass in the Blender compositor: a little more contrast and a light sharpen (no blur, no glow)
def post():
    ng = bpy.data.node_groups.new("Post", "CompositorNodeTree")
    if hasattr(sc, "compositing_node_group"):
        sc.compositing_node_group = ng
    else:
        sc.use_nodes = True
        ng = sc.node_tree
        ng.nodes.clear()
    N_, L_ = ng.nodes, ng.links

    def setv(node, name, value):
        for i in node.inputs:
            if i.name == name and hasattr(i, "default_value"):
                try:
                    i.default_value = value
                    return True
                except (TypeError, ValueError):
                    pass
        try:
            setattr(node, name.lower().replace(" ", "_"), value)
            return True
        except Exception:
            return False

    rl = N_.new("CompositorNodeRLayers")
    bc = N_.new("CompositorNodeBrightContrast")
    setv(bc, "Contrast", 12.0)
    L_.new(rl.outputs["Image"], bc.inputs[0] if "Image" not in bc.inputs else bc.inputs["Image"])
    sh = N_.new("CompositorNodeFilter")
    ok = any(setv(sh, "Type", o) for o in ("Box Sharpen", "Sharpen", "SHARPEN")) or setv(sh, "filter_type", "SHARPEN")
    setv(sh, "Factor", 0.3) or setv(sh, "Fac", 0.3)
    print("post sharpen", ok)
    L_.new(bc.outputs[0], sh.inputs["Image"] if "Image" in sh.inputs else sh.inputs[1])
    if hasattr(sc, "compositing_node_group"):
        go = N_.new("NodeGroupOutput")
        ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        L_.new(sh.outputs[0], go.inputs[0])
    else:
        co = N_.new("CompositorNodeComposite")
        L_.new(sh.outputs[0], co.inputs[0])


post()
shot(os.path.join(OUT, "diamond_render.png"), (0.0, -1, 0.28))
cd.ortho_scale = 2.6
shot(os.path.join(OUT, "diamond_34.png"), (-0.6, -1, 0.5))
tick("done")
