# Shared helpers: build chunky toy characters from clean primitives, skin them to a
# named armature, paint one colour atlas, render checks, export Roblox-ready FBX.
import bpy, bmesh, math, json, os
import numpy as np
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree

UPLOADS = "C:/Users/glory/Documents/SunnyBayUploads"


def rot_to(direction, up=V((0, 0, 1))):
    """3x3 matrix whose local -Y axis points along direction (note: local Z points DOWN, away from up)."""
    f = V(direction).normalized()
    y = -f
    x = up.cross(y)
    if x.length < 1e-6:
        x = V((1, 0, 0))
    x.normalize()
    z = x.cross(y).normalized()
    return Matrix((x, y, z)).transposed()


def euler(rx=0, ry=0, rz=0):
    from mathutils import Euler
    return Euler((math.radians(rx), math.radians(ry), math.radians(rz)), 'XYZ').to_matrix()


# ---------------------------------------------------------------- geometry
def ellipsoid(c, r, R=None, segs=16, rings=10, phi_max=math.pi, dent=None):
    c = V(c); R = R or Matrix.Identity(3)
    full = phi_max >= math.pi - 1e-6
    unit = [V((0, 0, 1))]
    ring_count = rings - 1 if full else rings
    for i in range(1, ring_count + 1):
        phi = phi_max * i / rings
        for j in range(segs):
            th = 2 * math.pi * j / segs
            unit.append(V((math.sin(phi) * math.cos(th), math.sin(phi) * math.sin(th), math.cos(phi))))
    if full:
        unit.append(V((0, 0, -1)))

    def rg(i, j):
        return 1 + (i - 1) * segs + (j % segs)
    faces, params = [], []
    for j in range(segs):
        faces.append((0, rg(1, j), rg(1, j + 1)))
        params.append([((j + .5) / segs, 0), (j / segs, 1 / rings), ((j + 1) / segs, 1 / rings)])
    for i in range(1, ring_count):
        for j in range(segs):
            faces.append((rg(i, j), rg(i + 1, j), rg(i + 1, j + 1), rg(i, j + 1)))
            params.append([(j / segs, i / rings), (j / segs, (i + 1) / rings),
                           ((j + 1) / segs, (i + 1) / rings), ((j + 1) / segs, i / rings)])
    if full:
        b = len(unit) - 1
        for j in range(segs):
            faces.append((rg(ring_count, j), b, rg(ring_count, j + 1)))
            params.append([(j / segs, ring_count / rings), ((j + .5) / segs, 1), ((j + 1) / segs, ring_count / rings)])
    verts = []
    for u in unit:
        p = V((u.x * r[0], u.y * r[1], u.z * r[2]))
        if dent:  # (local dir, strength, width) push in a soft dent
            d, s, w = dent
            k = max(0.0, u.dot(V(d).normalized()) - (1 - w)) / w
            p = p * (1 - s * k * k)
        verts.append(c + R @ p)
    return verts, faces, params


def catmull(P, radii, samples):
    n = len(P)
    path, rad = [], []
    for k in range(samples + 1):
        g = k / samples * (n - 1)
        i = min(int(g), n - 2)
        f = g - i
        p0 = P[max(i - 1, 0)]; p1 = P[i]; p2 = P[i + 1]; p3 = P[min(i + 2, n - 1)]
        pt = 0.5 * ((2 * p1) + (-p0 + p2) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f
                    + (-p0 + 3 * p1 - 3 * p2 + p3) * f * f * f)
        path.append(pt)
        rad.append(radii[i] * (1 - f) + radii[i + 1] * f)
    return path, rad


def sweep(pts, radii, segs=12, samples=None, cap=3, capscale=(1.0, 1.0), sx=1.0, sy=1.0, ref=(0, 0, 1)):
    """Tube along a smooth curve through pts with per-point radii and rounded caps."""
    P = [V(p) for p in pts]
    if samples is None:
        samples = max(1, (len(P) - 1) * 3)
    path, rad = catmull(P, radii, samples) if len(P) > 2 else (
        [P[0].lerp(P[1], k / samples) for k in range(samples + 1)],
        [radii[0] + (radii[1] - radii[0]) * k / samples for k in range(samples + 1)])
    m = len(path)
    T = []
    for k in range(m):
        a = path[max(k - 1, 0)]; b = path[min(k + 1, m - 1)]
        T.append((b - a).normalized())
    refv = V(ref)
    N0 = refv - T[0] * refv.dot(T[0])
    if N0.length < 1e-4:
        N0 = V((1, 0, 0)) - T[0] * T[0].x
    N = [N0.normalized()]
    for k in range(1, m):
        n = N[-1] - T[k] * N[-1].dot(T[k])
        N.append(n.normalized())
    rings = []  # (center, normal, binormal, radius)
    for a in range(cap, 0, -1):  # start cap, outermost first after pole
        al = (math.pi / 2) * a / (cap + 1)
        rings.append((path[0] - T[0] * rad[0] * math.sin(al) * capscale[0], N[0], T[0].cross(N[0]), rad[0] * math.cos(al)))
    for k in range(m):
        rings.append((path[k], N[k], T[k].cross(N[k]), rad[k]))
    for a in range(1, cap + 1):
        al = (math.pi / 2) * a / (cap + 1)
        rings.append((path[-1] + T[-1] * rad[-1] * math.sin(al) * capscale[1], N[-1], T[-1].cross(N[-1]), rad[-1] * math.cos(al)))
    verts = [path[0] - T[0] * rad[0] * capscale[0]]
    for (cc, n, b, r) in rings:
        for j in range(segs):
            th = 2 * math.pi * j / segs
            verts.append(cc + (n * math.cos(th) * sx + b * math.sin(th) * sy) * r)
    verts.append(path[-1] + T[-1] * rad[-1] * capscale[1])
    nr = len(rings); tot = nr + 1

    def rg(i, j):
        return 1 + i * segs + (j % segs)
    faces, params = [], []
    for j in range(segs):
        faces.append((0, rg(0, j + 1), rg(0, j)))
        params.append([((j + .5) / segs, 0), ((j + 1) / segs, 1 / tot), (j / segs, 1 / tot)])
    for i in range(nr - 1):
        for j in range(segs):
            faces.append((rg(i, j), rg(i, j + 1), rg(i + 1, j + 1), rg(i + 1, j)))
            params.append([(j / segs, (i + 1) / tot), ((j + 1) / segs, (i + 1) / tot),
                           ((j + 1) / segs, (i + 2) / tot), (j / segs, (i + 2) / tot)])
    e = len(verts) - 1
    for j in range(segs):
        faces.append((rg(nr - 1, j), rg(nr - 1, j + 1), e))
        params.append([(j / segs, nr / tot), ((j + 1) / segs, nr / tot), ((j + .5) / segs, 1)])
    return verts, faces, params


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (p - (a + ab * t)).length


# ---------------------------------------------------------------- builder
class Builder:
    def __init__(self, name, atlas_px=512, grid=8, unit=1.0):
        self.name = name; self.px = atlas_px; self.grid = grid; self.unit = unit
        self.tiles = {}; self.tile_defs = []
        self.parts = []; self.bones = []

    # palette / painted tiles -------------------------------------------------
    def tile(self, name, color, painter=None):
        if name not in self.tiles:
            self.tiles[name] = len(self.tile_defs)
            self.tile_defs.append((name, color, painter))

    def tile_uv(self, name, s, t, margin=0.1):
        idx = self.tiles[name]; g = self.grid
        c, r = idx % g, idx // g
        k = 1.0 / g
        return (c * k + (margin + s * (1 - 2 * margin)) * k, r * k + (margin + t * (1 - 2 * margin)) * k)

    def paint(self, overrides=None):
        overrides = overrides or {}
        T = self.px // self.grid
        img = np.zeros((self.px, self.px, 4), dtype=np.float32); img[..., 3] = 1
        vv, uu = np.mgrid[0:T, 0:T]
        u = (uu + 0.5) / T; v = (vv + 0.5) / T
        for idx, (name, color, painter) in enumerate(self.tile_defs):
            color, painter = overrides.get(name, (color, painter))
            c, r = idx % self.grid, idx // self.grid
            tile = np.zeros((T, T, 3), dtype=np.float32)
            tile[:] = srgb_to_lin(color)
            if painter:
                painter(tile, u, v)
            img[r * T:(r + 1) * T, c * T:(c + 1) * T, :3] = tile
        return img

    # bones ----------------------------------------------------------------------
    def bone(self, name, parent, head, tail, role, deform=True):
        self.bones.append(dict(name=name, parent=parent, head=V(head), tail=V(tail), role=role, deform=deform))

    def bmap(self):
        return {b['name']: b for b in self.bones}

    # parts ----------------------------------------------------------------------
    def add(self, geo, tile, bones, uv='flat', group=None, name='', proj=None, power=4.0):
        verts, faces, params = geo
        self.parts.append(dict(verts=verts, faces=faces, params=params, tile=tile, bones=bones,
                               uv=uv, group=group or self.name, name=name, proj=proj, power=power))
        return self.parts[-1]

    def mirror(self, x):  # helper for L/R
        return x

    def part_uvs(self, part):
        out = []
        tile = part['tile']
        mode = part['uv']
        if mode == 'flat':
            for fp in part['params']:
                out.append([self.tile_uv(tile, 0.35 + 0.3 * s, 0.35 + 0.3 * (1 - t)) for (s, t) in fp])
        elif mode == 'param':
            for fp in part['params']:
                out.append([self.tile_uv(tile, s, 1 - t) for (s, t) in fp])
        elif mode == 'param_t':  # bands along length: u = along, v = around
            for fp in part['params']:
                out.append([self.tile_uv(tile, t, s) for (s, t) in fp])
        elif mode == 'planar':
            c, ax_u, ax_v, rad = part['proj']
            for f in part['faces']:
                lp = []
                for vi in f:
                    d = part['verts'][vi] - V(c)
                    s = 0.5 + d.dot(V(ax_u)) / (2 * rad)
                    t = 0.5 + d.dot(V(ax_v)) / (2 * rad)
                    lp.append(self.tile_uv(tile, min(max(s, 0), 1), min(max(t, 0), 1), margin=0.08))
                out.append(lp)
        return out

    def weights_for(self, p, bones, power):
        bm = self.bmap()
        ws = []
        eps = 0.06 * self.unit
        for name in bones:
            b = bm[name]
            d = seg_dist(p, b['head'], b['tail'])
            ws.append((name, 1.0 / (d + eps) ** power))
        ws.sort(key=lambda x: -x[1])
        ws = ws[:4]
        s = sum(w for _, w in ws)
        ws = [(n, w / s) for n, w in ws if w / s > 0.01]
        s = sum(w for _, w in ws)
        return [(n, w / s) for n, w in ws]

    def bvh(self, pred):
        verts, faces = [], []
        for part in self.parts:
            if pred(part):
                o = len(verts)
                verts += part['verts']
                faces += [tuple(i + o for i in f) for f in part['faces']]
        return BVHTree.FromPolygons(verts, faces)

    # build blender objects --------------------------------------------------------
    def build(self, tex_path):
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o)
        coll = bpy.context.scene.collection
        arm_data = bpy.data.armatures.new(self.name + "_Rig")
        arm = bpy.data.objects.new(self.name + "_Rig", arm_data)
        coll.objects.link(arm)
        arm_data.display_type = 'STICK'
        bpy.context.view_layer.objects.active = arm
        arm.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT')
        ebs = {}
        for b in self.bones:
            eb = arm_data.edit_bones.new(b['name'])
            eb.head = b['head']; eb.tail = b['tail']; eb.roll = 0
            eb.use_deform = b['deform']
            if b['parent']:
                eb.parent = ebs[b['parent']]
                eb.use_connect = False
            ebs[b['name']] = eb
        bpy.ops.object.mode_set(mode='OBJECT')
        arm.select_set(False)

        img = bpy.data.images.load(tex_path)
        mat = bpy.data.materials.new(self.name + "_Mat")
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img; tn.interpolation = 'Closest' if False else 'Linear'
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.55
        try:
            bsdf.inputs["Specular IOR Level"].default_value = 0.35
        except Exception:
            pass

        groups = []
        for part in self.parts:
            if part['group'] not in groups:
                groups.append(part['group'])
        bone_names = [b['name'] for b in self.bones if b['deform']]
        meshes = []
        for gname in groups:
            bm = bmesh.new()
            uvl = bm.loops.layers.uv.new("UVMap")
            dl = bm.verts.layers.deform.verify()
            for part in self.parts:
                if part['group'] != gname:
                    continue
                bv = []
                for p in part['verts']:
                    v = bm.verts.new(p)
                    for n, w in self.weights_for(p, part['bones'], part['power']):
                        v[dl][bone_names.index(n)] = w
                    bv.append(v)
                uvs = self.part_uvs(part)
                for f, fuv in zip(part['faces'], uvs):
                    vs = [bv[i] for i in f]
                    if len(set(vs)) < 3:
                        continue
                    try:
                        face = bm.faces.new(vs)
                    except ValueError:
                        continue
                    for loop, uv in zip(face.loops, fuv):
                        loop[uvl].uv = uv
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            me = bpy.data.meshes.new(gname)
            bm.to_mesh(me); bm.free()
            for poly in me.polygons:
                poly.use_smooth = True
            try:
                me.set_sharp_from_angle(angle=math.radians(50))
            except Exception:
                pass
            ob = bpy.data.objects.new(gname, me)
            coll.objects.link(ob)
            for n in bone_names:
                ob.vertex_groups.new(name=n)
            # drop empty groups
            used = set()
            for v in me.vertices:
                for g in v.groups:
                    used.add(g.group)
            drop = [vg.name for vg in ob.vertex_groups if vg.index not in used]
            for nm in drop:
                ob.vertex_groups.remove(ob.vertex_groups[nm])
            me.materials.append(mat)
            ob.parent = arm
            mod = ob.modifiers.new("Armature", 'ARMATURE'); mod.object = arm
            meshes.append(ob)
        self.arm = arm; self.meshes = meshes; self.mat = mat; self.img = img
        return arm, meshes

    def stats(self):
        out = {}
        for ob in self.meshes:
            me = ob.data
            tris = sum(len(p.vertices) - 2 for p in me.polygons)
            bad = 0; maxinf = 0; unweighted = 0
            for v in me.vertices:
                gs = [g for g in v.groups if g.weight > 0]
                maxinf = max(maxinf, len(gs))
                if not gs:
                    unweighted += 1
                elif abs(sum(g.weight for g in gs) - 1) > 0.01:
                    bad += 1
            out[ob.name] = dict(tris=tris, verts=len(me.vertices), max_influences=maxinf,
                                unweighted=unweighted, not_normalized=bad,
                                groups=[g.name for g in ob.vertex_groups])
        return out


def srgb_to_lin(c):
    c = np.array(c[:3], dtype=np.float32)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def hexc(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def save_png(img_arr, path):
    h, w = img_arr.shape[:2]
    name = os.path.basename(path)
    im = bpy.data.images.new(name, w, h, alpha=False)
    # images.new holds linear float values for float buffers; byte images expect sRGB-encoded values
    a = img_arr.copy()
    lin = a[..., :3]
    a[..., :3] = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * np.power(np.clip(lin, 0, None), 1 / 2.4) - 0.055)
    im.pixels.foreach_set(a.ravel())
    im.filepath_raw = path
    im.file_format = 'PNG'
    im.save()
    bpy.data.images.remove(im)


# painters (tile arrays are linear RGB) ---------------------------------------------
def disc(tile, u, v, cx, cy, r, col, soft=0.02):
    d = np.sqrt((u - cx) ** 2 + (v - cy) ** 2)
    a = np.clip((r - d) / soft + 0.5, 0, 1)[..., None]
    tile[:] = tile * (1 - a) + srgb_to_lin(col) * a


def eye_painter(iris, pupil=(0.05, 0.05, 0.12), iris_r=0.36, pupil_r=0.2, ring=None, slit=False):
    def f(tile, u, v):
        if ring:
            disc(tile, u, v, 0.5, 0.5, iris_r + 0.03, ring)
        disc(tile, u, v, 0.5, 0.5, iris_r, iris)
        # darker iris rim gradient
        d = np.sqrt((u - .5) ** 2 + (v - .5) ** 2)
        k = np.clip((d - iris_r * 0.6) / (iris_r * 0.4), 0, 1)[..., None] * (d < iris_r)[..., None]
        tile[:] = tile * (1 - 0.35 * k)
        if slit:
            e = ((u - .5) / (pupil_r * 0.45)) ** 2 + ((v - .5) / pupil_r) ** 2
            a = np.clip((1 - e) * 8, 0, 1)[..., None]
            tile[:] = tile * (1 - a) + srgb_to_lin(pupil) * a
        else:
            disc(tile, u, v, 0.5, 0.5, pupil_r, pupil)
        disc(tile, u, v, 0.40, 0.62, 0.085, (1, 1, 1))
        disc(tile, u, v, 0.60, 0.40, 0.04, (1, 1, 1))
    return f


def spots_painter(col, n=9, seed=1, rmin=0.04, rmax=0.08):
    rng = np.random.default_rng(seed)
    pts = [(rng.random(), rng.random(), rmin + (rmax - rmin) * rng.random()) for _ in range(n)]

    def f(tile, u, v):
        for (x, y, r) in pts:
            for dx in (-1, 0, 1):
                disc(tile, u, v, x + dx, y, r, col)
    return f


def bands_painter(col, count=6, width=0.35, axis='u'):
    def f(tile, u, v):
        w = u if axis == 'u' else v
        ph = (w * count) % 1.0
        a = np.clip((width / 2 - np.abs(ph - 0.5)) * 40, 0, 1)[..., None]
        tile[:] = tile * (1 - a) + srgb_to_lin(col) * a
    return f


def stripes_painter(cols_pos):  # horizontal stripes [(col, v0, v1)]
    def f(tile, u, v):
        for col, a0, a1 in cols_pos:
            a = ((v >= a0) & (v <= a1))[..., None].astype(np.float32)
            tile[:] = tile * (1 - a) + srgb_to_lin(col) * a
    return f


GLYPHS = {
    # 4x5 block letters (the old 3x5 R read as "V"/"B" on the curved hat label)
    'R': ["1110", "1001", "1110", "1010", "1001"],
    'E': ["1111", "1000", "1110", "1000", "1111"],
    'X': ["1001", "1001", "0110", "1001", "1001"],
}


def text_painter(text, col, x0=0.12, y0=0.32, h=0.36):
    def f(tile, u, v):
        cw = h / 5
        x = x0
        for ch in text:
            g = GLYPHS[ch]
            for ry, row in enumerate(g):
                for rx, bit in enumerate(row):
                    if bit == '1':
                        ux0 = x + rx * cw; vy1 = y0 + h - ry * cw
                        a = ((u >= ux0) & (u < ux0 + cw) & (v < vy1) & (v >= vy1 - cw))[..., None].astype(np.float32)
                        tile[:] = tile * (1 - a) + srgb_to_lin(col) * a
            x += cw * (len(g[0]) + 1)
    return f


# ---------------------------------------------------------------- render / export
def setup_render(world_rgb=(0.42, 0.72, 1.0)):
    sc = bpy.context.scene
    for eng in ('BLENDER_EEVEE', 'BLENDER_EEVEE_NEXT'):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            continue
    sc.render.resolution_x = 512; sc.render.resolution_y = 512
    sc.render.film_transparent = False
    sc.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new("Sky"); sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (*srgb_to_lin(world_rgb), 1)
    bg.inputs[1].default_value = 1.0
    sun_d = bpy.data.lights.new("Sun", 'SUN'); sun_d.energy = 3.2
    try:
        sun_d.angle = math.radians(8)
    except Exception:
        pass
    sun = bpy.data.objects.new("PreviewSun", sun_d)
    sc.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(50), math.radians(-10), math.radians(-35))
    cam_d = bpy.data.cameras.new("Cam"); cam_d.lens = 55
    cam = bpy.data.objects.new("PreviewCam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def frame(cam, objs, direction=(0.75, -1.0, 0.3), pad=1.25):
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in objs:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        pts += [ev.matrix_world @ v.co for v in me.vertices]
        ev.to_mesh_clear()
    mn = V((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = V((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (mn + mx) / 2
    size = (mx - mn).length
    d = V(direction).normalized()
    dist = size * pad / (2 * math.tan(cam.data.angle / 2))
    cam.location = ctr + d * dist
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    cam.data.clip_end = dist * 4
    return mn, mx


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def pose(arm, rots):
    for pb in arm.pose.bones:
        pb.rotation_mode = 'XYZ'
        pb.rotation_euler = (0, 0, 0)
    for n, (x, y, z) in rots.items():
        pb = arm.pose.bones[n]
        pb.rotation_euler = (math.radians(x), math.radians(y), math.radians(z))
    bpy.context.view_layer.update()


def export_fbx(b, path):
    bpy.ops.object.select_all(action='DESELECT')
    b.arm.select_set(True)
    for m in b.meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = b.arm
    bpy.ops.export_scene.fbx(
        filepath=path, use_selection=True, object_types={'ARMATURE', 'MESH'},
        global_scale=0.01, apply_unit_scale=True, apply_scale_options='FBX_SCALE_NONE',  # same as Roblox's own Blender plugin (DEFAULT_EXPORT_SCALE 0.01): raw FBX values = Blender units = studs, UnitScaleFactor 1
        axis_forward='-Z', axis_up='Y', bake_space_transform=False,
        use_mesh_modifiers=False, mesh_smooth_type='FACE', use_triangles=True,
        add_leaf_bones=False, primary_bone_axis='Y', secondary_bone_axis='X',
        use_armature_deform_only=False, armature_nodetype='NULL',
        bake_anim=False, path_mode='COPY', embed_textures=True)  # Roblox docs: Copy + Embed so the importer finds the atlas


def to_roblox(p):
    # Blender (x, y, z) with the character facing -Y  ->  Roblox (X, Y, Z) facing -Z, Y up
    return [round(-p[0], 3), round(p[2], 3), round(p[1], 3)]


def manifest(b, path, size_studs, notes, textures, stats):
    bones = []
    for bd in b.bones:
        bones.append(dict(name=bd['name'], parent=bd['parent'], head=to_roblox(bd['head']),
                          tail=to_roblox(bd['tail']), head_blender=[round(x, 3) for x in bd['head']],
                          deform=bd['deform'], role=bd['role']))
    data = dict(name=b.name, size_studs=size_studs, bones=bones,
                meshes=[dict(name=k, tris=v['tris'], verts=v['verts'], max_influences=v['max_influences'],
                             bones_used=v['groups']) for k, v in stats.items()],
                tris=sum(v['tris'] for v in stats.values()), texture=textures,
                coords="head/tail in studs, Roblox space of the imported rig (root at feet, Y up, front -Z, character's left = -X); head_blender = source file coords (front -Y, Z up, left = +X)",
                notes=notes)
    with open(path, 'w') as f:
        json.dump(data, f, indent=2)
    return data
