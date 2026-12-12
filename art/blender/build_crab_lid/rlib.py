"""Shared helpers: build stylized toy models from primitives, one colour atlas, armature, rigid/gradient
weights, thumbnail render, Roblox-ready FBX export. 1 Blender unit = 1 stud. Front = Blender -Y."""
import bpy, bmesh, math, json, os
import numpy as np
from mathutils import Vector, Matrix

S = 1.0  # global scale multiplier (design units -> studs)


def hex2rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = 'METRIC'
    sc.unit_settings.scale_length = 0.01  # Roblox: unit scale 0.01 + FBX Units Scale -> 1 Blender unit = 1 stud


# ---------------------------------------------------------------- atlas
class Atlas:
    def __init__(self, res=512, cells=8):
        self.res, self.cells, self.cp = res, cells, res // cells
        self.px = np.ones((res, res, 4), np.float32)
        self.map, self.n = {}, 0
        yy, xx = np.mgrid[0:self.cp, 0:self.cp]
        self.u = (xx + 0.5) / self.cp
        self.v = (yy + 0.5) / self.cp

    def add(self, name, base, paint=None):
        i = self.n
        self.n += 1
        cx, cy = i % self.cells, i // self.cells
        cell = np.ones((self.cp, self.cp, 4), np.float32)
        cell[..., :3] = hex2rgb(base)
        if paint:
            paint(cell, self.u, self.v)
        y0, x0 = cy * self.cp, cx * self.cp
        self.px[y0:y0 + self.cp, x0:x0 + self.cp] = cell
        self.map[name] = (cx, cy)

    def rect(self, name, inset):
        cx, cy = self.map[name]
        s = 1 / self.cells
        return (cx * s + inset * s, cy * s + inset * s, (cx + 1) * s - inset * s, (cy + 1) * s - inset * s)

    def save(self, path):
        img = bpy.data.images.new(os.path.basename(path), self.res, self.res, alpha=False)
        img.pixels.foreach_set(self.px.ravel())
        img.filepath_raw = path
        img.file_format = 'PNG'
        img.save()
        img.filepath = path
        return img


def blend(cell, mask, col, a=1.0):
    c = np.array(hex2rgb(col), np.float32)
    m = np.clip(mask * a, 0, 1)[..., None]
    cell[..., :3] = cell[..., :3] * (1 - m) + c * m


def disc(u, v, cx, cy, r, soft=0.015):
    d = np.sqrt((u - cx) ** 2 + (v - cy) ** 2)
    return np.clip((r - d) / soft + 0.5, 0, 1)


def p_spots(col, n=7, seed=1, rmin=0.05, rmax=0.11):
    def f(cell, u, v):
        rng = np.random.default_rng(seed)
        for _ in range(n):
            blend(cell, disc(u, v, rng.uniform(.1, .9), rng.uniform(.1, .9), rng.uniform(rmin, rmax)), col)
    return f


def p_wood(dark, seam):
    def f(cell, u, v):
        grain = 0.5 + 0.5 * np.sin(v * 60 + np.sin(u * 9) * 1.6)
        blend(cell, (grain > 0.82).astype(np.float32), dark, 0.35)
        for k in (1 / 3, 2 / 3):
            blend(cell, (np.abs(v - k) < 0.012).astype(np.float32), seam)
        blend(cell, (np.abs(v - 0.0) < 0.012).astype(np.float32) + (np.abs(v - 1.0) < 0.012), seam)
    return f


def p_barnacle(ring, hole):
    def f(cell, u, v):
        blend(cell, disc(u, v, .5, .5, .34) - disc(u, v, .5, .5, .26), ring, 0.6)
        blend(cell, disc(u, v, .5, .5, .16), hole)
    return f


def p_rust(col, seed=3):
    def f(cell, u, v):
        rng = np.random.default_rng(seed)
        for _ in range(9):
            blend(cell, disc(u, v, rng.uniform(0, 1), rng.uniform(0, 1), rng.uniform(.04, .1), .05), col, .7)
    return f


def p_glow(center):
    def f(cell, u, v):
        d = np.sqrt((u - .5) ** 2 + (v - .5) ** 2)
        blend(cell, np.clip(1 - d * 2.2, 0, 1), center)
    return f


def p_shine(col):
    def f(cell, u, v):
        blend(cell, np.clip(1 - np.abs(v - 0.7) * 6, 0, 1), col, 0.6)
    return f


# ---------------------------------------------------------------- parts
PARTS = []  # (object, mesh_group)
ATLAS = None


def _uv(bm, name, mode, inset=None):
    lay = bm.loops.layers.uv.verify()
    if mode == 'flat':
        x0, y0, x1, y1 = ATLAS.rect(name, 0.5 - 1e-3)
        c = ((x0 + x1) / 2, (y0 + y1) / 2)
        for f in bm.faces:
            for l in f.loops:
                l[lay].uv = c
        return
    x0, y0, x1, y1 = ATLAS.rect(name, 0.07 if inset is None else inset)
    cos = [v.co for v in bm.verts]
    mn = Vector((min(c.x for c in cos), min(c.y for c in cos), min(c.z for c in cos)))
    mx = Vector((max(c.x for c in cos), max(c.y for c in cos), max(c.z for c in cos)))
    ext = mx - mn
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i])) if mode == 'box' else {'x': 0, 'y': 1, 'z': 2}[mode]
        a, b = [i for i in range(3) if i != ax]
        size = max(ext[a], ext[b], 1e-6)
        for l in f.loops:
            co = l.vert.co
            pu = (co[a] - mn[a] - (ext[a] - size) / 2) / size
            pv = (co[b] - mn[b] - (ext[b] - size) / 2) / size
            l[lay].uv = (x0 + (x1 - x0) * pu, y0 + (y1 - y0) * pv)


def part(kind, cell, bone, loc=(0, 0, 0), size=(1, 1, 1), rot=(0, 0, 0), seg=16, rings=8, r2=None,
         bevel=0.0, uv='flat', group='main', weights=None, matrix=None, inset=None, clip_below=None):
    """kind: sphere (size=radii), cyl/cone (size=(rx,ry,depth); cone top radius ratio r2), box (size=full dims).
    Coordinates in design units, multiplied by S."""
    bm = bmesh.new()
    if kind == 'sphere':
        bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    elif kind in ('cyl', 'cone'):
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=1.0,
                              radius2=(1.0 if kind == 'cyl' else (r2 if r2 is not None else 0.0)), depth=1.0)
    elif kind == 'box':
        bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges) + list(bm.verts), offset=bevel, offset_type='OFFSET', segments=2,
                        profile=0.5, affect='EDGES', clamp_overlap=True)
    m = matrix if matrix is not None else Matrix.Translation(Vector(loc)) @ \
        __import__('mathutils').Euler([math.radians(a) for a in rot], 'XYZ').to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Scale(S, 4) @ m, verts=bm.verts)
    if clip_below is not None:  # cut away everything below this height (design units)
        geom = list(bm.verts) + list(bm.edges) + list(bm.faces)
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, clip_below * S), plane_no=(0, 0, 1),
                               clear_inner=True, dist=1e-5)
    bm.normal_update()
    _uv(bm, cell, uv, inset)
    me = bpy.data.meshes.new("p")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("p", me)
    bpy.context.collection.objects.link(ob)
    if weights is None:
        vg = ob.vertex_groups.new(name=bone)
        vg.add(range(len(me.vertices)), 1.0, 'REPLACE')
    else:  # weights(co) -> {bone: w}
        groups = {}
        for v in me.vertices:
            for bn, w in weights(v.co / S).items():
                if w <= 1e-4:
                    continue
                if bn not in groups:
                    groups[bn] = ob.vertex_groups.new(name=bn)
                groups[bn].add([v.index], w, 'REPLACE')
    PARTS.append((ob, group))
    return ob


def limb(a, b, ra, rb, cell, bone, seg=12, **kw):
    """Tapered cylinder from point a to point b (design units)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    m = Matrix.Translation((a + b) / 2) @ rot
    return part('cone', cell, bone, size=(ra, ra, d.length), r2=rb / ra, seg=seg, matrix=m, **kw)


def ball(c, r, cell, bone, seg=16, rings=8, **kw):
    if not hasattr(r, '__len__'):
        r = (r, r, r)
    return part('sphere', cell, bone, loc=c, size=r, seg=seg, rings=rings, **kw)


def oriented(kind, cell, bone, at, direction, size, up=(0, 0, 1), **kw):
    """Primitive whose local -Y axis points along direction (for eyes/lamps facing forward)."""
    f = Vector(direction).normalized()
    m3 = (-f).to_track_quat('Y', 'Z').to_matrix().to_4x4()
    return part(kind, cell, bone, size=size, matrix=Matrix.Translation(Vector(at)) @ m3, **kw)


# ---------------------------------------------------------------- assemble
def material(name, img):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = 'Closest'
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.55
    return mat


def join_groups(prefix, mat, smooth_angle=38):
    out = {}
    groups = {}
    for ob, g in PARTS:
        groups.setdefault(g, []).append(ob)
    for g, obs in groups.items():
        target = obs[0]
        with bpy.context.temp_override(active_object=target, selected_editable_objects=obs, object=target):
            bpy.ops.object.join()
        target.name = target.data.name = g if g.startswith(prefix) else f"{prefix}{g}"
        me = target.data
        # merge only exactly-coincident verts within each shell is unsafe across parts: skip
        me.materials.clear()
        me.materials.append(mat)
        for p in me.polygons:
            p.use_smooth = True
        bpy.context.view_layer.objects.active = target
        target.select_set(True)
        with bpy.context.temp_override(active_object=target, selected_editable_objects=[target], object=target):
            bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth_angle), keep_sharp_edges=True)
        if me.uv_layers:
            me.uv_layers[0].name = "UVMap"
        out[g] = target
    PARTS.clear()
    return out


def armature(name, bones):
    """bones: list of dicts name,parent,head,tail,role (design units). Bones get roll so local Z is world up-ish."""
    arm = bpy.data.armatures.new(name)
    ob = bpy.data.objects.new(name, arm)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    eb = {}
    for b in bones:
        e = arm.edit_bones.new(b['name'])
        e.head = Vector(b['head']) * S
        e.tail = Vector(b['tail']) * S
        d = (e.tail - e.head).normalized()
        upref = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, -1, 0))
        e.align_roll(upref)
        e.use_deform = True
        eb[b['name']] = e
    for b in bones:
        if b.get('parent'):
            eb[b['name']].parent = eb[b['parent']]
            eb[b['name']].use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')
    return ob


def bind(arm, meshes):
    for me_ob in meshes:
        me_ob.parent = arm
        mod = me_ob.modifiers.new("Armature", 'ARMATURE')
        mod.object = arm
        names = {b.name for b in arm.data.bones}
        bad = [vg.name for vg in me_ob.vertex_groups if vg.name not in names]
        assert not bad, bad
        with bpy.context.temp_override(active_object=me_ob, object=me_ob, selected_editable_objects=[me_ob]):
            bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL', limit=4)
            bpy.ops.object.vertex_group_normalize_all(group_select_mode='ALL', lock_active=False)
        # every vertex weighted?
        un = [v.index for v in me_ob.data.vertices if sum(g.weight for g in v.groups) < 0.99]
        assert not un, f"{me_ob.name}: {len(un)} unweighted verts"


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# ---------------------------------------------------------------- render
def render(path, objs, sky="#8FD3F7", view=(1.0, -1.45, 0.75), fill=1.05, lens=50):
    sc = bpy.context.scene
    for eng in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            continue
    sc.render.resolution_x = sc.render.resolution_y = 512
    sc.render.film_transparent = False
    sc.view_settings.view_transform = 'Standard'
    world = bpy.data.worlds.get("Sky") or bpy.data.worlds.new("Sky")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (*[c ** 2.2 for c in hex2rgb(sky)], 1)
    bg.inputs[1].default_value = 1.0
    sc.world = world
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in objs:
        oe = o.evaluated_get(dg)
        m = oe.to_mesh()
        pts += [oe.matrix_world @ v.co for v in m.vertices]
        oe.to_mesh_clear()
    mn = Vector([min(p[i] for p in pts) for i in range(3)])
    mx = Vector([max(p[i] for p in pts) for i in range(3)])
    c = (mn + mx) / 2
    r = (mx - mn).length / 2
    cam_d = bpy.data.cameras.get("ThumbCam") or bpy.data.cameras.new("ThumbCam")
    cam_d.lens = lens
    cam = bpy.data.objects.get("ThumbCam") or bpy.data.objects.new("ThumbCam", cam_d)
    if cam.name not in sc.collection.objects:
        sc.collection.objects.link(cam)
    fov = 2 * math.atan(18 / lens)
    dist = r / math.sin(fov / 2) * fill
    dirv = Vector(view).normalized()
    cam.location = c + dirv * dist
    cam.rotation_euler = (-dirv).to_track_quat('-Z', 'Y').to_euler()
    cam_d.clip_end = dist * 4
    sc.camera = cam
    sun_d = bpy.data.lights.get("ThumbSun") or bpy.data.lights.new("ThumbSun", 'SUN')
    sun_d.energy = 3.2
    sun_d.angle = math.radians(8)
    sun = bpy.data.objects.get("ThumbSun") or bpy.data.objects.new("ThumbSun", sun_d)
    if sun.name not in sc.collection.objects:
        sc.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(50), math.radians(-15), math.radians(-35))
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def cleanup_render_objects():
    for n in ("ThumbCam", "ThumbSun"):
        o = bpy.data.objects.get(n)
        if o:
            bpy.data.objects.remove(o)
    for n in ("ThumbCam",):
        d = bpy.data.cameras.get(n)
        if d:
            bpy.data.cameras.remove(d)
    d = bpy.data.lights.get("ThumbSun")
    if d:
        bpy.data.lights.remove(d)


def rest_pose(arm):
    for pb in arm.pose.bones:
        pb.rotation_mode = 'XYZ'
        pb.rotation_euler = (0, 0, 0)
        pb.location = (0, 0, 0)
        pb.scale = (1, 1, 1)


# ---------------------------------------------------------------- export
UPLOAD = "C:/Users/glory/Documents/SunnyBayUploads"


def export(name, arm, meshes, extra=(), blend_dir=None):
    os.makedirs(UPLOAD, exist_ok=True)
    rest_pose(arm)
    cleanup_render_objects()
    for o in bpy.context.scene.objects:
        o.select_set(False)
    sel = [arm] + list(meshes) + list(extra)
    for o in sel:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.fbx(
        filepath=f"{UPLOAD}/{name}.fbx", use_selection=True, object_types={'ARMATURE', 'MESH'},
        axis_forward='-Z', axis_up='Y', global_scale=1.0, apply_unit_scale=True,
        apply_scale_options='FBX_SCALE_UNITS', bake_space_transform=False,
        bake_anim=False, add_leaf_bones=False, primary_bone_axis='Y', secondary_bone_axis='X',
        use_armature_deform_only=False, mesh_smooth_type='FACE', use_mesh_modifiers=True,
        use_tspace=False, path_mode='COPY', embed_textures=True, use_custom_props=False)
    if blend_dir:
        bpy.ops.wm.save_as_mainfile(filepath=f"{blend_dir}/{name}.blend", compress=True)


def bone_manifest(arm, roles):
    out = []
    for b in arm.data.bones:
        h = arm.matrix_world @ b.head_local
        t = arm.matrix_world @ b.tail_local
        rb = lambda p: [round(-p.x, 3), round(p.z, 3), round(p.y, 3)]
        out.append({"name": b.name, "parent": b.parent.name if b.parent else None,
                    "head": rb(h), "tail": rb(t), "head_blender": [round(p, 3) for p in h],
                    "role": roles.get(b.name, "")})
    return out


def bbox(objs):
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    mn = Vector([min(p[i] for p in pts) for i in range(3)])
    mx = Vector([max(p[i] for p in pts) for i in range(3)])
    return mn, mx


def normalize(arm, objs, axis, target):
    """Uniformly scale everything about the origin so the mesh extent along axis (0=x,2=z) equals target studs."""
    mn, mx = bbox(objs)
    f = target / (mx[axis] - mn[axis])
    allo = [arm] + list(objs)
    for o in allo:
        o.scale = (f, f, f)
    with bpy.context.temp_override(active_object=arm, object=arm, selected_editable_objects=allo):
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return f
