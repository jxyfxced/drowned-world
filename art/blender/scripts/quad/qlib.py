# Shared builder for Sunny Bay quadruped creatures (headless). A-AI, blender-quad.
# Coordinates: Blender units = studs, Z up, the animal faces -Y, ground at z = 0.
import bpy, bmesh, math, json, os
from mathutils import Vector, Matrix, Euler
import numpy as np

GRID = 8


# ---------------------------------------------------------------- texture atlas
class Atlas:
    def __init__(self, size=512):
        self.size = size
        self.cell = size // GRID
        self.img = np.zeros((size, size, 4), dtype=np.float32)
        self.img[:, :, 3] = 1.0
        self.cells = {}
        self.next = 0

    def add(self, name, rgb, pattern="solid", **kw):
        i, j = self.next % GRID, self.next // GRID
        self.next += 1
        self.cells[name] = (i, j)
        c = self.cell
        x0, y0 = i * c, j * c
        u = (np.arange(c) + 0.5) / c
        U, Vv = np.meshgrid(u, u)
        base = np.array(rgb, dtype=np.float32)
        col = np.ones((c, c, 3), dtype=np.float32) * base
        rnd = np.random.default_rng(sum(ord(ch) for ch in name) * 7919)
        if pattern == "fur":
            s = 0.022 * np.sin(U * 9 * math.pi + np.sin(Vv * 5) * 1.5) + 0.015 * np.sin(Vv * 4 * math.pi)
            col *= (1 + s)[..., None]
        elif pattern == "scales":
            gx = (U * 5) % 1 - 0.5
            gy = (Vv * 5 + np.floor(U * 5) * 0.5) % 1 - 0.5
            d = np.sqrt(gx * gx + gy * gy)
            col *= (1.05 - 0.12 * np.clip(d * 1.6, 0, 1))[..., None]
        elif pattern == "belly":
            band = (np.abs(((Vv * 6) % 1) - 0.5) < 0.05)
            col = np.where(band[..., None], base * 0.88, col)
        elif pattern == "eye":
            iris = np.array(kw.get("iris", (0.35, 0.22, 0.1)), dtype=np.float32)
            dx, dy = U - 0.5, Vv - 0.5
            r = np.sqrt(dx * dx + dy * dy)
            col[:] = kw.get("sclera", (0.98, 0.98, 0.96))
            ir = kw.get("iris_r", 0.32)
            col[r < ir] = iris
            col[(r < ir) & (r > ir - 0.035)] = iris * 0.6
            col[r < kw.get("pupil_r", 0.2)] = (0.04, 0.04, 0.06)
            h1 = np.sqrt((U - 0.4) ** 2 + (Vv - 0.6) ** 2) < 0.085
            h2 = np.sqrt((U - 0.6) ** 2 + (Vv - 0.42) ** 2) < 0.04
            col[h1 | h2] = (1, 1, 1)
        elif pattern == "dots":
            gx = (U * 4) % 1 - 0.5
            gy = (Vv * 4 + np.floor(U * 4) * 0.5) % 1 - 0.5
            col[np.sqrt(gx * gx + gy * gy) < 0.16] = kw.get("dot", (1, 1, 1))
        elif pattern == "rust":
            for _ in range(7):
                cx, cy, rr = rnd.random(), rnd.random(), 0.06 + rnd.random() * 0.1
                m = (U - cx) ** 2 + (Vv - cy) ** 2 < rr * rr
                col[m] = col[m] * 0.4 + np.array((0.72, 0.38, 0.16)) * 0.6
            band = np.abs(((Vv * 5) % 1) - 0.5) < 0.0
            col[band] *= 0.85
        elif pattern == "barnacle":
            for _ in range(9):
                cx, cy, rr = 0.15 + rnd.random() * 0.7, 0.15 + rnd.random() * 0.7, 0.05 + rnd.random() * 0.06
                d = np.sqrt((U - cx) ** 2 + (Vv - cy) ** 2)
                col[d < rr] = (0.93, 0.92, 0.86)
                col[d < rr * 0.45] = (0.45, 0.42, 0.38)
        elif pattern == "border":
            edge = np.minimum(np.minimum(U, 1 - U), np.minimum(Vv, 1 - Vv))
            col[edge < kw.get("width", 0.12)] = kw.get("rim", (1, 1, 1))
        elif pattern == "tread":
            band = ((U * 8) % 1) < 0.35
            col[band] *= 0.55
        elif pattern == "mouth":
            col *= (0.75 + 0.25 * Vv)[..., None]
        self.img[y0:y0 + c, x0:x0 + c, :3] = np.clip(col, 0, 1)

    def rect(self, name, inset=6):
        i, j = self.cells[name]
        c, s = self.cell, self.size
        return ((i * c + inset) / s, (j * c + inset) / s, ((i + 1) * c - inset) / s, ((j + 1) * c - inset) / s)

    def save(self, path, name):
        img = bpy.data.images.new(name, self.size, self.size, alpha=False)
        img.pixels.foreach_set(self.img.ravel())
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        img.pack()
        return img


# ---------------------------------------------------------------- creature builder
class Creature:
    def __init__(self, name, atlas):
        self.name = name
        self.atlas = atlas
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.verify()
        self.dl = self.bm.verts.layers.deform.verify()
        self.bones = []
        self.bone_index = {}

    def bone(self, name, parent, head, tail, role):
        self.bone_index[name] = len(self.bones)
        self.bones.append(dict(name=name, parent=parent, head=Vector(head), tail=Vector(tail), role=role))

    def bone_seg(self, name):
        b = self.bones[self.bone_index[name]]
        return b["head"], b["tail"]

    def _sphere(self, u, v):
        return bmesh.ops.create_uvsphere(self.bm, u_segments=u, v_segments=v, radius=1.0)["verts"]

    def ellipsoid(self, loc, scale, cell, bones, rot=(0, 0, 0), seg=(16, 10), shape=None, uv="box", uvdir=None):
        vs = self._sphere(*seg)
        for vt in vs:
            p = Vector((vt.co.x * scale[0], vt.co.y * scale[1], vt.co.z * scale[2]))
            if shape:
                p = shape(p)
            vt.co = p
        m = Matrix.Translation(Vector(loc)) @ _rot(rot)
        for vt in vs:
            vt.co = m @ vt.co
        return self._finish(vs, cell, bones, uv, uvdir, center=Vector(loc))

    def capsule(self, p0, p1, r0, r1, cell, bones, seg=(12, 8), squash=(1, 1)):
        p0, p1 = Vector(p0), Vector(p1)
        L = (p1 - p0).length
        vs = self._sphere(*seg)
        for vt in vs:
            x, y, z = vt.co
            if z > 1e-4:
                vt.co = Vector((x * r1 * squash[0], y * r1 * squash[1], z * r1 + L))
            else:
                vt.co = Vector((x * r0 * squash[0], y * r0 * squash[1], z * r0))
        q = Vector((0, 0, 1)).rotation_difference((p1 - p0).normalized())
        m = Matrix.Translation(p0) @ q.to_matrix().to_4x4()
        for vt in vs:
            vt.co = m @ vt.co
        return self._finish(vs, cell, bones, "box", None, center=(p0 + p1) / 2)

    def cone(self, loc, r1, r2, depth, cell, bones, rot=(0, 0, 0), seg=8, crisp=True):
        vs = bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r1, radius2=r2, depth=depth)["verts"]
        m = Matrix.Translation(Vector(loc)) @ _rot(rot)
        for vt in vs:
            vt.co = m @ vt.co
        return self._finish(vs, cell, bones, "box", None, center=Vector(loc), crisp=crisp)

    def box(self, loc, size, cell, bones, rot=(0, 0, 0), bevel=0.05, uv="box"):
        vs = list(bmesh.ops.create_cube(self.bm, size=1.0)["verts"])
        for vt in vs:
            vt.co = Vector((vt.co.x * size[0], vt.co.y * size[1], vt.co.z * size[2]))
        if bevel > 0:
            edges = list({e for v in vs for e in v.link_edges})
            res = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=2, affect="EDGES", profile=0.5)
            vs = _island([v for v in vs if v.is_valid] + [v for f in res["faces"] for v in f.verts])
        m = Matrix.Translation(Vector(loc)) @ _rot(rot)
        for vt in vs:
            vt.co = m @ vt.co
        return self._finish(vs, cell, bones, uv, None, center=Vector(loc), crisp=True, local_m=m)

    def prism(self, loc, radius, depth, sides, cell, bones, rot=(0, 0, 0), bevel=0.03, spin=0.0):
        """Flat polygon plate, axis along local Z, UV planar so a painted border sits on the rim."""
        vs = list(bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=sides, radius1=radius,
                                        radius2=radius, depth=depth)["verts"])
        if spin:
            for vt in vs:
                vt.co = Matrix.Rotation(math.radians(spin), 3, "Z") @ vt.co
        if bevel > 0:
            edges = list({e for v in vs for e in v.link_edges})
            res = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=1, affect="EDGES", profile=0.5)
            vs = _island([v for v in vs if v.is_valid] + [v for f in res["faces"] for v in f.verts])
        m = Matrix.Translation(Vector(loc)) @ _rot(rot)
        for vt in vs:
            vt.co = m @ vt.co
        return self._finish(vs, cell, bones, "planar", None, center=Vector(loc), crisp=True, local_m=m)

    def _finish(self, vs, cell, bones, uv, uvdir, center, crisp=False, local_m=None):
        vs = [v for v in vs if v.is_valid]
        faces = list({f for v in vs for f in v.link_faces})
        for f in faces:
            f.smooth = True
        if crisp:
            for e in {e for f in faces for e in f.edges}:
                if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(38):
                    e.smooth = False
        u0, v0, u1, v1 = self.atlas.rect(cell)
        if uv == "front":
            d = Vector(uvdir).normalized()
            up = Vector((0, 0, 1)) if abs(d.z) < 0.95 else Vector((0, 1, 0))
            ax = d.cross(up).normalized()
            ay = ax.cross(d).normalized()
            rad = max((v.co - center).length for v in vs)
            for f in faces:
                for lp in f.loops:
                    p = lp.vert.co - center
                    a, b = p.dot(ax) / rad, p.dot(ay) / rad
                    lp[self.uv].uv = (u0 + (u1 - u0) * (0.5 + 0.5 * a), v0 + (v1 - v0) * (0.5 + 0.5 * b))
        elif uv == "planar" and local_m is not None:
            inv = local_m.inverted()
            mx = max(max(abs((inv @ v.co).x), abs((inv @ v.co).y)) for v in vs)
            for f in faces:
                for lp in f.loops:
                    p = inv @ lp.vert.co
                    lp[self.uv].uv = (u0 + (u1 - u0) * (0.5 + 0.5 * p.x / mx), v0 + (v1 - v0) * (0.5 + 0.5 * p.y / mx))
        else:
            mn = Vector((min(v.co.x for v in vs), min(v.co.y for v in vs), min(v.co.z for v in vs)))
            mxv = Vector((max(v.co.x for v in vs), max(v.co.y for v in vs), max(v.co.z for v in vs)))
            ext = mxv - mn
            ext = Vector((max(ext.x, 1e-4), max(ext.y, 1e-4), max(ext.z, 1e-4)))
            for f in faces:
                for lp in f.loops:
                    p = lp.vert.co
                    a = (p.y - mn.y) / ext.y
                    b = ((p.z - mn.z) / ext.z) * 0.6 + ((p.x - mn.x) / ext.x) * 0.4
                    lp[self.uv].uv = (u0 + (u1 - u0) * a, v0 + (v1 - v0) * b)
        self._weights(vs, bones)
        return vs

    def _weights(self, vs, bones):
        if isinstance(bones, str):
            bones = [bones]
        segs = [(self.bone_index[b],) + self.bone_seg(b) for b in bones]
        for v in vs:
            if len(segs) == 1:
                v[self.dl][segs[0][0]] = 1.0
                continue
            ws = []
            for gi, a, b in segs:
                d = _seg_dist(v.co, a, b)
                ws.append((1.0 / (d * d + 0.004) ** 3, gi))
            ws.sort(reverse=True)
            ws = ws[:3]
            tot = sum(w for w, _ in ws)
            ws = [(w / tot, g) for w, g in ws if w / tot > 0.04]
            tot = sum(w for w, _ in ws)
            for w, g in ws:
                v[self.dl][g] = w / tot

    def build(self):
        bm = self.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        obj = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(obj)
        for b in self.bones:
            obj.vertex_groups.new(name=b["name"])
        arm_d = bpy.data.armatures.new(self.name + "_Armature")
        arm = bpy.data.objects.new(self.name + "_Armature", arm_d)
        bpy.context.scene.collection.objects.link(arm)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.mode_set(mode="EDIT")
        ebs = {}
        for b in self.bones:
            eb = arm_d.edit_bones.new(b["name"])
            eb.head, eb.tail, eb.roll = b["head"], b["tail"], 0.0
            eb.use_deform = True
            ebs[b["name"]] = eb
        for b in self.bones:
            if b["parent"]:
                ebs[b["name"]].parent = ebs[b["parent"]]
        bpy.ops.object.mode_set(mode="OBJECT")
        obj.parent = arm
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = arm
        mat = bpy.data.materials.new("M_" + self.name)
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = self.image
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.62
        me.materials.append(mat)
        self.obj, self.arm = obj, arm
        return obj, arm

    def stats(self):
        me = self.obj.data
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        maxinf, bad = 0, 0
        for v in me.vertices:
            gs = [g for g in v.groups if g.weight > 0]
            maxinf = max(maxinf, len(gs))
            if not gs or abs(sum(g.weight for g in gs) - 1) > 0.01:
                bad += 1
        co = [v.co for v in me.vertices]
        mn = Vector((min(c.x for c in co), min(c.y for c in co), min(c.z for c in co)))
        mx = Vector((max(c.x for c in co), max(c.y for c in co), max(c.z for c in co)))
        return dict(tris=tris, verts=len(me.vertices), max_influences=maxinf, bad_weight_verts=bad,
                    size_blender=[round(x, 2) for x in (mx - mn)])


def _rot(r):
    return Euler(tuple(math.radians(a) for a in r), "XYZ").to_matrix().to_4x4()


def _seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.dot(ab), 1e-9)))
    return (p - (a + ab * t)).length


def _island(vs):
    seen = set(vs)
    stack = list(vs)
    while stack:
        v = stack.pop()
        for e in v.link_edges:
            o = e.other_vert(v)
            if o not in seen:
                seen.add(o)
                stack.append(o)
    return list(seen)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0


def export(cr, upload_dir, blend_path, json_path, size_note, notes, extra=None):
    obj, arm = cr.obj, cr.arm
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.wm.save_as_mainfile(filepath=blend_path, compress=True)
    fbx = os.path.join(upload_dir, cr.name + ".fbx")
    bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, object_types={"ARMATURE", "MESH"},
                             global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
                             axis_forward="Z", axis_up="Y", bake_anim=False, add_leaf_bones=False,
                             primary_bone_axis="Y", secondary_bone_axis="X", use_armature_deform_only=True,
                             mesh_smooth_type="OFF", use_triangles=True, use_mesh_modifiers=False,
                             path_mode="COPY", embed_textures=True)
    st = cr.stats()

    def fbxspace(v):
        # Roblox/FBX space after axis_forward Z / axis_up Y: x right = -Blender x, y up = Blender z, z = Blender y
        return [round(-v.x, 3) + 0.0, round(v.z, 3) + 0.0, round(v.y, 3) + 0.0]

    man = dict(
        name=cr.name,
        size_studs=size_note,
        source="Blender 5.3 (A-AI), headless script; not uploaded yet",
        files=dict(fbx=cr.name + ".fbx", png=cr.name + ".png", blend="art/blender/%s.blend" % cr.name,
                   upload_folder="C:/Users/glory/Documents/SunnyBayUploads"),
        front=("Blender -Y. Exported with axis_forward Z / axis_up Y and Apply Scalings = FBX Unit Scale (the settings "
               "in Roblox's Blender export guide), so the nose points along -Z = Roblox front. 'head' values are in "
               "Roblox/FBX space (x right, y up, -z forward), studs. BoneRig finds the front from the Hips->Head "
               "bones, so posing works either way."),
        import_tip=("Roblox 3D Importer: skinned MeshPart with Bones (no Humanoid). File Transform: World Forward = "
                    "Front, World Up = Top. File Geometry: Scale Unit = Stud, so it comes in at size_studs (the FBX "
                    "states 1 unit = 1 m with raw values in studs). The texture is embedded in the FBX and also "
                    "given as the PNG."),
        export_settings=dict(axis_forward="Z", axis_up="Y", apply_scale_options="FBX_SCALE_UNITS", global_scale=1.0,
                             add_leaf_bones=False, bake_anim=False, primary_bone_axis="Y", secondary_bone_axis="X"),
        bones=[dict(name=b["name"], parent=b["parent"], head=fbxspace(b["head"]),
                    head_blender=[round(b["head"].x, 3), round(b["head"].y, 3), round(b["head"].z, 3)],
                    role=b["role"]) for b in cr.bones],
        meshes=[dict(name=cr.name, skinned=True, tris=st["tris"], verts=st["verts"],
                     max_influences=st["max_influences"])],
        tris=st["tris"],
        texture=dict(file=cr.name + ".png", size=cr.atlas.size, kind="palette atlas, 8x8 cells, painted eyes/details"),
        bbox_studs_blender_xyz=st["size_blender"],
        notes=notes,
    )
    if extra:
        man.update(extra)
    with open(json_path, "w", encoding="utf-8") as f:
        json.dump(man, f, indent=2)
    return st


def render(cr, path, pose=None, size=512, closeup=None):
    sc = bpy.context.scene
    if "QCam" not in bpy.data.objects:
        sc.render.engine = "BLENDER_EEVEE"
        sc.render.resolution_x = sc.render.resolution_y = size
        sc.render.film_transparent = False
        sc.view_settings.view_transform = "Standard"
        try:
            sc.eevee.taa_render_samples = 32
        except Exception:
            pass
        w = bpy.data.worlds.new("Sky")
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.72, 1.0, 1)
        w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
        sc.world = w
        bpy.ops.mesh.primitive_circle_add(vertices=48, radius=60, fill_type="NGON", location=(0, 0, 0))
        g = bpy.context.active_object
        gm = bpy.data.materials.new("Ground")
        gm.use_nodes = True
        gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.8, 0.66, 0.42, 1)
        g.data.materials.append(gm)
        ld = bpy.data.lights.new("QSun", "SUN")
        ld.energy = 2.6
        ld.angle = math.radians(8)
        lo = bpy.data.objects.new("QSun", ld)
        lo.rotation_euler = (math.radians(45), 0, math.radians(-35))
        sc.collection.objects.link(lo)
        cd = bpy.data.cameras.new("QCam")
        cd.lens = 50
        cam = bpy.data.objects.new("QCam", cd)
        sc.collection.objects.link(cam)
        sc.camera = cam
    cam = bpy.data.objects["QCam"]
    me = cr.obj.data
    co = [v.co for v in me.vertices]
    mn = Vector((min(c.x for c in co), min(c.y for c in co), min(c.z for c in co)))
    mx = Vector((max(c.x for c in co), max(c.y for c in co), max(c.z for c in co)))
    ctr = (mn + mx) / 2
    ext = max((mx - mn).x, (mx - mn).y, (mx - mn).z)
    d = ext * 1.75
    dirn = Vector((-0.62, -0.78, 0.42))
    if closeup:
        ctr, d, dirn = Vector(closeup[0]), closeup[1], Vector(closeup[2])
    cam.location = ctr + dirn.normalized() * d
    cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    if pose:
        pose(cr.arm)
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for pb in cr.arm.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0, 0, 0)
        pb.location = (0, 0, 0)


def rotate(arm, name, x=0, y=0, z=0):
    pb = arm.pose.bones.get(name)
    if pb:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (math.radians(x), math.radians(y), math.radians(z))


def move(arm, name, x=0, y=0, z=0):
    pb = arm.pose.bones.get(name)
    if pb:
        pb.location = (x, y, z)
