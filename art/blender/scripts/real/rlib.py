# rlib: the "believable, not toy" creature pipeline (A-AI, a/realism-1, 2026-12-12). Headless Blender 5.3.
# Follows docs/research/blender-realism.md and the "Realism rules" in docs/art-style.md:
#   1. shape: metaball blockout from real proportions (smooth muscle-like joins, no pile-of-balls look)
#   2. high poly: voxel remesh + scripted surface detail (fur flow, scales, grain) by numpy displacement
#   3. low poly: decimate to the phone budget, smart UV
#   4. bake in Cycles: tangent normal (OpenGL, what Roblox wants), AO, and colour / roughness / metal from per-vertex
#      attributes painted on the high poly by code (countershading, patches, wet, wear)
#   5. rig: bones + automatic (heat) weights, max 4 influences, root unweighted
#   6. export FBX (tangent space, -Z forward / Y up, 1 unit = 1 stud) + 4 PNG maps for a SurfaceAppearance
# Units: Blender units = studs, Z up, the creature faces -Y, ground at z = 0.
import bpy, bmesh, math, os, json, time
import numpy as np
from mathutils import Vector, Matrix, Quaternion, noise

K = 1.0 / 0.575  # metaball radius for a surface radius of 1 (isolated, stiffness 2, threshold 0.6)
T0 = time.time()
TIMES = {}


def tick(label):
    TIMES[label] = round(time.time() - T0, 1)
    print("[rlib] %-18s %6.1fs" % (label, TIMES[label]), flush=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0


# ---------------------------------------------------------------- metaball blockout
class Meta:
    """One metaball family = one smooth-joined skin. Sizes are SURFACE radii in studs."""

    def __init__(self, name, res=0.03):
        self.mb = bpy.data.metaballs.new(name)
        self.mb.resolution = res
        self.mb.render_resolution = res
        self.mb.threshold = 0.6
        self.obj = bpy.data.objects.new(name, self.mb)
        bpy.context.scene.collection.objects.link(self.obj)

    def _el(self, kind, co, r, stiff=2.0, neg=False):
        e = self.mb.elements.new()
        e.type = kind
        e.co = Vector(co)
        e.radius = r * K
        e.stiffness = stiff
        e.use_negative = neg
        return e

    def ball(self, co, r, **kw):
        return self._el("BALL", co, r, **kw)

    def ell(self, co, radii, rot=(0, 0, 0), **kw):
        # radii = surface semi-axes; element radius = smallest, sizes scale the rest
        r = min(radii)
        e = self._el("ELLIPSOID", co, r, **kw)
        e.size_x, e.size_y, e.size_z = radii[0] / r, radii[1] / r, radii[2] / r
        e.rotation = _euler_q(rot)
        return e

    def caps(self, a, b, r, **kw):
        a, b = Vector(a), Vector(b)
        e = self._el("CAPSULE", (a + b) / 2, r, **kw)
        e.size_x = max((b - a).length / 2, 1e-3)
        e.rotation = Vector((1, 0, 0)).rotation_difference((b - a).normalized())
        return e

    def limb(self, pts, radii, step=0.06, **kw):
        """A tapering limb through pts with surface radius radii[i] at each point: a chain of small balls."""
        for i in range(len(pts) - 1):
            a, b = Vector(pts[i]), Vector(pts[i + 1])
            n = max(1, int((b - a).length / step))
            for k in range(n + (1 if i == len(pts) - 2 else 0)):
                t = k / n
                self.ball(a.lerp(b, t), radii[i] + (radii[i + 1] - radii[i]) * t, **kw)

    def to_mesh(self, name=None):
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(self.obj.evaluated_get(dg))
        me.name = name or self.obj.name
        o = bpy.data.objects.new(me.name, me)
        bpy.context.scene.collection.objects.link(o)
        bpy.data.objects.remove(self.obj)
        return o


def _euler_q(rot):
    from mathutils import Euler
    return Euler(tuple(math.radians(a) for a in rot), "XYZ").to_quaternion()


def select_only(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def remesh(o, voxel, smooth_iters=0, smooth_factor=0.5):
    select_only(o)
    o.data.remesh_voxel_size = voxel
    o.data.use_remesh_fix_poles = True
    bpy.ops.object.voxel_remesh()
    if smooth_iters:
        m = o.modifiers.new("Smooth", "SMOOTH")
        m.factor, m.iterations = smooth_factor, smooth_iters
        bpy.ops.object.modifier_apply(modifier=m.name)
    return o


def verts_np(o):
    me = o.data
    co = np.empty(len(me.vertices) * 3, dtype=np.float64)
    me.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


def normals_np(o):
    me = o.data
    n = np.empty(len(me.vertices) * 3, dtype=np.float64)
    me.vertices.foreach_get("normal", n)
    return n.reshape(-1, 3)


def set_verts(o, co):
    o.data.vertices.foreach_set("co", co.astype(np.float64).ravel())
    o.data.update()


def noise3(p, scale=1.0, octaves=1, basis="PERLIN_ORIGINAL"):
    """Perlin-ish noise per row of p (N,3), -1..1. Python loop: keep N to a few hundred thousand."""
    out = np.empty(len(p))
    nb = basis
    f = noise.noise
    for i, (x, y, z) in enumerate(p * scale):
        v, a, s = 0.0, 1.0, 1.0
        for _ in range(octaves):
            v += a * f(Vector((x * s, y * s, z * s)), noise_basis=nb)
            a *= 0.5
            s *= 2.03
        out[i] = v
    return out


def displace(o, amount):
    co = verts_np(o)
    nr = normals_np(o)
    set_verts(o, co + nr * amount[:, None])


def join(objs, name):
    select_only(objs[0])
    for x in objs[1:]:
        x.select_set(True)
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    o.data.name = name
    return o


def duplicate(o, name):
    c = o.copy()
    c.data = o.data.copy()
    c.name = name
    c.data.name = name
    bpy.context.scene.collection.objects.link(c)
    return c


def decimate(o, tris):
    select_only(o)
    cur = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if cur > tris:
        m = o.modifiers.new("Dec", "DECIMATE")
        m.decimate_type = "COLLAPSE"
        m.ratio = tris / cur
        m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.shade_smooth()
    return o


def tris_of(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def smart_uv(o, margin=0.004, angle=62):
    select_only(o)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=margin, area_weight=0.0,
                             correct_aspect=True, scale_to_bounds=False)
    try:
        bpy.ops.uv.pack_islands(margin=margin, rotate=True, shape_method="CONCAVE")
    except Exception:
        bpy.ops.uv.pack_islands(margin=margin)
    bpy.ops.object.mode_set(mode="OBJECT")


# ---------------------------------------------------------------- per-vertex paint (high poly)
def paint(o, name, rgb):
    """rgb: (N,3) or (N,4) 0..1 -> a FLOAT_COLOR point attribute."""
    me = o.data
    if name in me.color_attributes:
        me.color_attributes.remove(me.color_attributes[name])
    a = me.color_attributes.new(name, "FLOAT_COLOR", "POINT")
    c = np.ones((len(me.vertices), 4), dtype=np.float32)
    c[:, :rgb.shape[1]] = rgb[:, :4]
    a.data.foreach_set("color", c.ravel())


def emit_material(o, attr):
    """High-poly material that emits one colour attribute (for EMIT bakes). Shared node layout, swapped attr."""
    mat = bpy.data.materials.get("HiEmit") or bpy.data.materials.new("HiEmit")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    at = nt.nodes.new("ShaderNodeAttribute")
    at.attribute_name = attr
    em = nt.nodes.new("ShaderNodeEmission")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(at.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    o.data.materials.clear()
    o.data.materials.append(mat)


# ---------------------------------------------------------------- bake (Cycles, CPU)
def _target_mat(lo, img):
    mat = bpy.data.materials.get("LoBake") or bpy.data.materials.new("LoBake")
    mat.use_nodes = True
    nt = mat.node_tree
    tex = nt.nodes.get("BakeTarget") or nt.nodes.new("ShaderNodeTexImage")
    tex.name = "BakeTarget"
    tex.image = img
    for n in nt.nodes:
        n.select = False
    tex.select = True
    nt.nodes.active = tex
    if not lo.data.materials or lo.data.materials[0] != mat:
        lo.data.materials.clear()
        lo.data.materials.append(mat)


def bake(lo, his, kind, size, path, attr=None, samples=4, extrusion=0.04, ray=0.08, colorspace="Non-Color"):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = extrusion
    sc.render.bake.max_ray_distance = ray
    sc.render.bake.margin = 6
    sc.render.bake.margin_type = "EXTEND"
    img = bpy.data.images.new(os.path.basename(path), size, size, alpha=False, float_buffer=False)
    img.colorspace_settings.name = colorspace
    _target_mat(lo, img)
    from rdetail import detail_material  # pass 2: per-pixel procedural detail on the high poly (rdetail.py)
    for h in his:
        if attr:
            if not detail_material(h, "emit", attr):
                emit_material(h, attr)
        elif not detail_material(h, "normal"):
            h.data.materials.clear()
    bpy.ops.object.select_all(action="DESELECT")
    for h in his:
        h.select_set(True)
    lo.select_set(True)
    bpy.context.view_layer.objects.active = lo
    if kind == "NORMAL":
        bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", normal_r="POS_X", normal_g="POS_Y", normal_b="POS_Z")
    elif kind == "AO":
        bpy.ops.object.bake(type="AO")
    else:
        bpy.ops.object.bake(type="EMIT")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    tick("bake " + os.path.basename(path))
    return img


def img_np(img):
    a = np.empty(img.size[0] * img.size[1] * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(img.size[1], img.size[0], 4)


def save_np(arr, path, size=None, colorspace="sRGB"):
    h, w = arr.shape[:2]
    img = bpy.data.images.new(os.path.basename(path) + "_out", w, h, alpha=arr.shape[2] == 4)
    img.colorspace_settings.name = colorspace
    a = np.ones((h, w, 4), dtype=np.float32)
    a[:, :, :arr.shape[2]] = arr[:, :, :4] if arr.shape[2] >= 3 else np.repeat(arr, 3, axis=2)
    img.pixels.foreach_set(a.ravel())
    if size and size != w:
        img.scale(size, size)
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    return img


# ---------------------------------------------------------------- rig
def armature(name, bones):
    """bones: list of (name, parent, head, tail). Returns the armature object (rest pose = these positions)."""
    ad = bpy.data.armatures.new(name + "_Armature")
    arm = bpy.data.objects.new(name + "_Armature", ad)
    bpy.context.scene.collection.objects.link(arm)
    select_only(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    ebs = {}
    for n, p, h, t in bones:
        eb = ad.edit_bones.new(n)
        eb.head, eb.tail, eb.roll = Vector(h), Vector(t), 0.0
        ebs[n] = eb
    for n, p, h, t in bones:
        if p:
            ebs[n].parent = ebs[p]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def skin_auto(o, arm, exclude=("Root",)):
    """Heat weights from every deform bone except `exclude` (Root stays unweighted, as Roblox asks)."""
    for b in arm.data.bones:
        b.use_deform = b.name not in exclude
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    for b in arm.data.bones:
        b.use_deform = True
    if not o.vertex_groups:
        raise RuntimeError("heat weighting failed for " + o.name)


def skin_rigid(o, arm, bone):
    o.vertex_groups.clear()
    g = o.vertex_groups.new(name=bone)
    g.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    o.parent = arm
    m = o.modifiers.new("Armature", "ARMATURE")
    m.object = arm


def skin_mask(o, groups):
    """Override weights on a vertex subset: groups = {bone: weights (N,)}; others scaled down to fit."""
    n = len(o.data.vertices)
    for bone, w in groups.items():
        g = o.vertex_groups.get(bone) or o.vertex_groups.new(name=bone)
        idx = np.nonzero(w > 1e-4)[0]
        for i in idx:
            g.add([int(i)], float(w[i]), "REPLACE")


def limit_weights(o, maxn=4, root="Root"):
    names = {g.index: g.name for g in o.vertex_groups}
    bad = 0
    for v in o.data.vertices:
        gs = [(g.weight, g.group) for g in v.groups if g.weight > 1e-4 and names[g.group] != root]
        gs.sort(reverse=True)
        keep = gs[:maxn]
        tot = sum(w for w, _ in keep)
        if tot <= 0:
            bad += 1
            continue
        keepset = {g for _, g in keep}
        for g in list(v.groups):
            if g.group not in keepset:
                o.vertex_groups[g.group].remove([v.index])
        for w, gi in keep:
            o.vertex_groups[gi].add([v.index], w / tot, "REPLACE")
    if root in o.vertex_groups:
        o.vertex_groups.remove(o.vertex_groups[root])
    return bad


def max_influences(o):
    return max((sum(1 for g in v.groups if g.weight > 1e-4) for v in o.data.vertices), default=0)


# ---------------------------------------------------------------- export
def export_fbx(objs, arm, path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"ARMATURE", "MESH"},
                             global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
                             axis_forward="Z", axis_up="Y", bake_anim=False, add_leaf_bones=False,
                             primary_bone_axis="Y", secondary_bone_axis="X", use_armature_deform_only=False,
                             mesh_smooth_type="OFF", use_tspace=True, use_triangles=True, use_mesh_modifiers=False,
                             path_mode="COPY", embed_textures=True)
    tick("export " + os.path.basename(path))


def fbxspace(v):
    return [round(-v[0], 3) + 0.0, round(v[2], 3) + 0.0, round(v[1], 3) + 0.0]


# ---------------------------------------------------------------- preview renders (EEVEE)
def preview(path, target, dist, direction=(-0.62, -0.78, 0.32), size=640, lens=50, sun=(48, 0, -35), sky=(0.5, 0.75, 1.0)):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    if os.environ.get("RLIB_CYCLES"):  # realism-6: EEVEE can't get a GPU context while other Blenders bake
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.samples = 24
        sc.cycles.use_denoising = False
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.view_settings.view_transform = "Standard"
    if "PSun" not in bpy.data.objects:
        w = bpy.data.worlds.new("Sky")
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (*sky, 1)
        w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
        sc.world = w
        bpy.ops.mesh.primitive_plane_add(size=80, location=(0, 0, 0))
        g = bpy.context.active_object
        g.name = "PGround"
        gm = bpy.data.materials.new("PGround")
        gm.use_nodes = True
        gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.62, 0.5, 0.34, 1)
        g.data.materials.append(gm)
        ld = bpy.data.lights.new("PSun", "SUN")
        ld.energy = 3.2
        ld.angle = math.radians(6)
        lo = bpy.data.objects.new("PSun", ld)
        lo.rotation_euler = tuple(math.radians(a) for a in sun)
        sc.collection.objects.link(lo)
        cd = bpy.data.cameras.new("PCam")
        cam = bpy.data.objects.new("PCam", cd)
        sc.collection.objects.link(cam)
        sc.camera = cam
    cam = bpy.data.objects["PCam"]
    cam.data.lens = lens
    t = Vector(target)
    cam.location = t + Vector(direction).normalized() * dist
    cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------- shared small helpers (every creature script)
def srgb(c):
    c = np.asarray(c, dtype=np.float64) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t, dtype=np.float64)
    if t.ndim:
        t = t[..., None]
    return a * (1 - t) + b * t


def uv_sphere(name, loc, r, seg=(16, 10), scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg[0], v_segments=seg[1], radius=r)
    for v in bm.verts:
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2])) + Vector(loc)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for p in me.polygons:
        p.use_smooth = True
    return o


def lid_cap(name, center, r, keep_above=0.6, seg=(16, 10)):
    """Upper eyelid: the top cap of a sphere a bit bigger than the eye (rotates down on a Lid bone to blink)."""
    o = uv_sphere(name, center, r, seg)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    kill = [v for v in bm.verts if (v.co - Vector(center)).z < r * keep_above]
    bmesh.ops.delete(bm, geom=kill, context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    return o


def tube(name, pts, radii, sides=6):
    """A tapered closed tube through pts (toes, claws, spines, feather shafts)."""
    bm = bmesh.new()
    rings = []
    pts = [Vector(p) for p in pts]
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        q = Vector((0, 0, 1)).rotation_difference(d)
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            ring.append(bm.verts.new(p + q @ Vector((math.cos(a) * radii[i], math.sin(a) * radii[i], 0))))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(sides):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]))
    bm.faces.new(list(reversed(rings[0])))
    tip = bm.verts.new(pts[-1] + (pts[-1] - pts[-2]).normalized() * max(radii[-1], 0.004))
    for k in range(sides):
        bm.faces.new((rings[-1][k], rings[-1][(k + 1) % sides], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for p in me.polygons:
        p.use_smooth = True
    return o


def hi_copy(o, levels=2):
    h = duplicate(o, o.name + "_Hi")
    select_only(h)
    m = h.modifiers.new("Sub", "SUBSURF")
    m.levels = levels
    bpy.ops.object.modifier_apply(modifier=m.name)
    return h


def eye_paint(h, center, fwd, iris, ring, pupil=(10, 8, 8), sclera=(44, 30, 24), iris_cos=0.62, pupil_cos=0.86,
              slit=0.0):
    """Paint an eye (hi poly sphere): sclera, iris, darker iris ring, pupil (round, or a vertical slit), catchlight."""
    P = verts_np(h) - np.array(center)
    d = P / np.linalg.norm(P, axis=1)[:, None]
    f = np.array(fwd, dtype=np.float64)
    f /= np.linalg.norm(f)
    c = d @ f
    col = np.tile(srgb(sclera), (len(P), 1))
    col = mix(col, srgb(iris), smooth(iris_cos, iris_cos + 0.08, c))
    col = mix(col, srgb(ring), smooth(iris_cos + 0.2, iris_cos + 0.1, c) * smooth(iris_cos, iris_cos + 0.1, c))
    if slit > 0:
        side = np.cross(f, np.array([0, 0, 1.0]))
        side /= np.linalg.norm(side)
        s = np.abs(d @ side)
        col = mix(col, srgb(pupil), smooth(slit, slit * 0.6, s) * smooth(pupil_cos - 0.25, pupil_cos - 0.15, c))
    else:
        col = mix(col, srgb(pupil), smooth(pupil_cos, pupil_cos + 0.04, c))
    hl = np.array([f[0] * 0.6, f[1] - 0.2, f[2] + 0.5])
    hl /= np.linalg.norm(hl)
    col = mix(col, np.array([1.0, 1.0, 1.0]), smooth(0.975, 0.99, d @ hl))
    paint(h, "Col", col)
    paint(h, "Rough", np.full((len(P), 3), 0.05))


def paint_flat(h, rgb, rough, var=0.1, scale=25.0):
    n = noise3(verts_np(h), scale)
    paint(h, "Col", np.clip(np.tile(srgb(rgb), (len(n), 1)) * (1 + var * n[:, None]), 0, 1))
    paint(h, "Rough", np.repeat(np.clip(rough + 0.05 * n, 0, 1)[:, None], 3, 1))


def scale_uv_islands(lo, pick, k):
    """Give chosen faces (pick(face_center) -> bool) k x more texels, then pack again."""
    bm = bmesh.new()
    bm.from_mesh(lo.data)
    uvl = bm.loops.layers.uv.active
    for f in bm.faces:
        if pick(f.calc_center_median()):
            for l in f.loops:
                l[uvl].uv *= k
    bm.to_mesh(lo.data)
    bm.free()
    select_only(lo)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    try:
        bpy.ops.uv.pack_islands(margin=0.006, rotate=True, shape_method="CONCAVE", scale=True)
    except Exception:
        bpy.ops.uv.pack_islands(margin=0.006)
    bpy.ops.object.mode_set(mode="OBJECT")


def bake_set(lo, his, out_base, tex=512, size=1024, ext=0.05, ray=0.1, ao_strength=0.45):
    """Normal + AO + colour + roughness bakes -> <out_base>_Color / _Normal / _Rough.png (tex px)."""
    nimg = bake(lo, his, "NORMAL", size, out_base + "_Normal_full.png", samples=4, extrusion=ext, ray=ray)
    aoimg = bake(lo, his, "AO", size, out_base + "_AO_full.png", samples=48, extrusion=ext, ray=ray)
    cimg = bake(lo, his, "EMIT", size, out_base + "_Col_full.png", attr="Col", samples=2, extrusion=ext, ray=ray,
                colorspace="sRGB")
    rimg = bake(lo, his, "EMIT", size, out_base + "_Rough_full.png", attr="Rough", samples=2, extrusion=ext, ray=ray)
    ao = img_np(aoimg)[:, :, :1]
    colr = img_np(cimg)[:, :, :3] * ((1 - ao_strength) + ao_strength * np.clip(ao, 0, 1))
    save_np(colr, out_base + "_Color.png", tex, "sRGB")
    save_np(img_np(nimg)[:, :, :3], out_base + "_Normal.png", tex, "Non-Color")
    save_np(np.repeat(img_np(rimg)[:, :, :1], 3, 2), out_base + "_Rough.png", tex, "Non-Color")
    tick("maps")


def save_512(out_base):
    """Pass 2: a phone-budget 512 copy (<base>_Color_512.png ...) beside the 1024 maps, to pick per creature."""
    for k in ("Color", "Normal", "Rough"):
        im = bpy.data.images.load(out_base + "_" + k + ".png")
        if k != "Color":
            im.colorspace_settings.name = "Non-Color"
        im.scale(512, 512)
        im.filepath_raw = out_base + "_" + k + "_512.png"
        im.file_format = "PNG"
        im.save()


def pbr_preview_material(lo, out_base):
    m2 = bpy.data.materials.new("M_Preview")
    m2.use_nodes = True
    nt = m2.node_tree
    bs = nt.nodes.get("Principled BSDF")
    t1 = nt.nodes.new("ShaderNodeTexImage")
    t1.image = bpy.data.images.load(out_base + "_Color.png")
    t2 = nt.nodes.new("ShaderNodeTexImage")
    t2.image = bpy.data.images.load(out_base + "_Normal.png")
    t2.image.colorspace_settings.name = "Non-Color"
    t3 = nt.nodes.new("ShaderNodeTexImage")
    t3.image = bpy.data.images.load(out_base + "_Rough.png")
    t3.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t1.outputs["Color"], bs.inputs["Base Color"])
    nt.links.new(t2.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
    nt.links.new(t3.outputs["Color"], bs.inputs["Roughness"])
    lo.data.materials.clear()
    lo.data.materials.append(m2)


def fbx_material(lo, out_base, name):
    mat = bpy.data.materials.new("M_" + name)
    mat.use_nodes = True
    nt = mat.node_tree
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(out_base + "_Color.png")
    nt.links.new(tx.outputs["Color"], nt.nodes.get("Principled BSDF").inputs["Base Color"])
    lo.data.materials.clear()
    lo.data.materials.append(mat)


def write_manifest(path, name, lo_list, bones, extra):
    man = dict(name=name, version="realism-1", meshes={o.name: tris_of(o) for o in lo_list},
               tris_total=sum(tris_of(o) for o in lo_list), max_influences=max(max_influences(o) for o in lo_list),
               bones=[dict(name=n, parent=p, head=fbxspace(h)) for n, p, h, t in bones],
               front="Blender -Y -> Roblox -Z (axis_forward Z, axis_up Y, FBX unit scale)", times_s=TIMES)
    man.update(extra)
    with open(path, "w") as f:
        json.dump(man, f, indent=1)
    print("MANIFEST", json.dumps({k: man[k] for k in ("meshes", "tris_total", "max_influences")}))
    return man
