# Game thumbnails + icon for "100 Days in Sunny Bay" (A-AI, a/thumbs-2, 2026-12-14). Headless Blender 5.3, Cycles.
#   blender -b --factory-startup --python art/blender/scripts/thumbs/thumbs.py -- <out_dir> <shots> <quality>
#   shots: comma list of 1,2,3,icon (kids = test line-up only)   quality: preview | final
#   THUMB_CROP=x0,x1,y0,y1 (env, 0..1) renders just that part at full size, to check small details.
# Each shot: build the scene from the real boss/prop FBX exports (SunnyBayUploads), render the full image with its title
# text -> <name>-before.png, then a last Blender pass on that finished image (compositor: bloom glow, colour grade,
# lens dispersion, sharpen, vignette) -> <name>.png. The Blender pass is always the delivered image (boss 2026-12-14).
import bpy, math, os, sys, random
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
SHOTS = argv[1].split(",")
Q = argv[2] if len(argv) > 2 else "preview"
UP = "C:/Users/glory/Documents/SunnyBayUploads/"
V2 = UP + "real6/v2/"
FONT = "C:/Windows/Fonts/ariblk.ttf"
os.makedirs(OUT, exist_ok=True)
R = random.Random(7)


def reset():
    global WOOD
    WOOD = None
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setp(node, name, val):
    """5.x moved many node options to input sockets: try the socket, then the property."""
    try:
        if name in node.inputs:
            node.inputs[name].default_value = val
            return
        setattr(node, name.lower().replace(" ", "_"), val)
    except Exception as e:
        print("[thumbs] setp miss", node.bl_idname, name, [i.name for i in node.inputs], e)


# ---------------------------------------------------------------- materials
def mat(name, col, rough=0.5, metal=0.0, emit=None, strength=0.0, noise=0.0, noise_col=None, scale=6.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (*col, 1)
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["Metallic"].default_value = metal
    if noise > 0:
        tx = nt.nodes.new("ShaderNodeTexNoise")
        tx.inputs["Scale"].default_value = scale
        tx.inputs["Detail"].default_value = 6
        mx = nt.nodes.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        mx.inputs["Factor"].default_value = noise
        mx.inputs[6].default_value = (*col, 1)
        mx.inputs[7].default_value = (*(noise_col or [c * 0.6 for c in col]), 1)
        rp = nt.nodes.new("ShaderNodeMapRange")
        nt.links.new(tx.outputs["Fac"], rp.inputs[0])
        rp.inputs[1].default_value = 0.4
        rp.inputs[2].default_value = 0.65
        mm = nt.nodes.new("ShaderNodeMath")
        mm.operation = "MULTIPLY"
        nt.links.new(rp.outputs[0], mm.inputs[0])
        mm.inputs[1].default_value = noise
        nt.links.new(mm.outputs[0], mx.inputs["Factor"])
        nt.links.new(mx.outputs[2], bs.inputs["Base Color"])
    if emit:
        bs.inputs["Emission Color"].default_value = (*emit, 1)
        bs.inputs["Emission Strength"].default_value = strength
    return m


def emis(name, col, strength):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.remove(nt.nodes["Principled BSDF"])
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs[0].default_value = (*col, 1)
    e.inputs[1].default_value = strength
    nt.links.new(e.outputs[0], nt.nodes["Material Output"].inputs[0])
    return m


def pbr(base, rough=None, normal=True, alpha=False):
    m = bpy.data.materials.new(os.path.basename(base))
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    t1 = nt.nodes.new("ShaderNodeTexImage")
    t1.image = bpy.data.images.load(base + "_Color.png")
    nt.links.new(t1.outputs["Color"], bs.inputs["Base Color"])
    if alpha:
        nt.links.new(t1.outputs["Alpha"], bs.inputs["Alpha"])
    if normal and os.path.exists(base + "_Normal.png"):
        t2 = nt.nodes.new("ShaderNodeTexImage")
        t2.image = bpy.data.images.load(base + "_Normal.png")
        t2.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(t2.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
    if os.path.exists(base + "_Rough.png") and rough is None:
        t3 = nt.nodes.new("ShaderNodeTexImage")
        t3.image = bpy.data.images.load(base + "_Rough.png")
        t3.image.colorspace_settings.name = "Non-Color"
        nt.links.new(t3.outputs["Color"], bs.inputs["Roughness"])
    else:
        bs.inputs["Roughness"].default_value = rough if rough is not None else 0.6
    return m


# ---------------------------------------------------------------- objects
def link(o):
    bpy.context.scene.collection.objects.link(o)
    return o


def prim(kind, loc, scale=(1, 1, 1), rot=(0, 0, 0), m=None, **kw):
    getattr(bpy.ops.mesh, "primitive_" + kind + "_add")(location=loc, rotation=rot, **kw)
    o = bpy.context.active_object
    o.scale = scale
    if m:
        o.data.materials.append(m)
    return o


def cyl_between(a, b, r, m):
    """A limb or stick from point a to point b (so a held thing sits in the fist and follows the arm)."""
    a, b = Vector(a), Vector(b)
    o = prim("cylinder", (a + b) / 2, (r, r, (b - a).length / 2), m=m, vertices=10)
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(b - a)
    return o


def smooth(o):
    for p in o.data.polygons:
        p.use_smooth = True


def bbox(objs):
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in objs if o.type == "MESH" for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def fbx(path, material, size, loc, rot=(0, 0, 0), by="z", jaw=0.0, base_z=None):
    """Import an FBX, give its meshes one material, scale so its height (by='z') or longest side (by='max') = size,
    rotate (degrees), centre on loc.xy with its lowest point at loc.z (or base_z)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    if material:
        for o in meshes:
            o.data.materials.clear()
            o.data.materials.append(material)
    for o in meshes:
        smooth(o) if len(o.data.polygons) < 200000 else None
    roots = [o for o in new if o.parent is None]
    piv = bpy.data.objects.new("Pivot", None)
    link(piv)
    for r in roots:
        r.parent = piv
    lo, hi = bbox(meshes)
    d = hi - lo
    s = size / (d.z if by == "z" else max(d))
    piv.scale = (s, s, s)
    piv.rotation_euler = tuple(math.radians(a) for a in rot)
    lo, hi = bbox(meshes)
    c = (lo + hi) / 2
    piv.location += Vector((loc[0] - c.x, loc[1] - c.y, (base_z if base_z is not None else loc[2]) - lo.z))
    if jaw:
        for a in [o for o in new if o.type == "ARMATURE"]:
            for pb in a.pose.bones:
                if pb.name.lower().startswith("jaw"):
                    pb.rotation_mode = "XYZ"
                    pb.rotation_euler.x = jaw
    bpy.context.view_layer.update()
    return piv, meshes


def world_grad(stops, strength=1.0):
    w = bpy.data.worlds.new("Sky")
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sp = nt.nodes.new("ShaderNodeSeparateXYZ")
    cr = nt.nodes.new("ShaderNodeValToRGB")
    mr = nt.nodes.new("ShaderNodeMapRange")  # view direction z -1..1 -> 0..1 (0.5 = horizon)
    mr.inputs[1].default_value = -1.0
    nt.links.new(tc.outputs["Generated"], sp.inputs[0])
    nt.links.new(sp.outputs["Z"], mr.inputs[0])
    nt.links.new(mr.outputs[0], cr.inputs[0])
    els = cr.color_ramp.elements
    for i, (pos, col) in enumerate(stops):
        e = els[i] if i < len(els) else els.new(pos)
        e.position = pos
        e.color = (*col, 1)
    nt.links.new(cr.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = strength
    bpy.context.scene.world = w


def sun(rot, energy, col, angle=2.0):
    ld = bpy.data.lights.new("Sun", "SUN")
    ld.energy = energy
    ld.color = col
    ld.angle = math.radians(angle)
    o = link(bpy.data.objects.new("Sun", ld))
    o.rotation_euler = tuple(math.radians(a) for a in rot)
    return o


def point(loc, energy, col, radius=0.2):
    ld = bpy.data.lights.new("Pt", "POINT")
    ld.energy = energy
    ld.color = col
    ld.shadow_soft_size = radius
    o = link(bpy.data.objects.new("Pt", ld))
    o.location = loc
    return o


def ocean(col, size=60, height=1.0, rough=0.06, seed=3):
    bpy.ops.mesh.primitive_plane_add(size=2)
    o = bpy.context.active_object
    o.name = "Ocean"
    md = o.modifiers.new("Ocean", "OCEAN")
    md.geometry_mode = "GENERATE"
    md.spatial_size = size
    md.repeat_x = md.repeat_y = 5
    md.resolution = 14 if Q == "final" else 8
    md.wave_scale = height
    md.choppiness = 1.0
    md.wind_velocity = 9
    md.random_seed = seed
    o.location = (-size * 2.5, -size * 1.5, 0)
    m = bpy.data.materials.new("Water")
    m.use_nodes = True
    bs = m.node_tree.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (*col, 1)
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["IOR"].default_value = 1.33
    bs.inputs["Specular IOR Level"].default_value = 0.6
    o.data.materials.append(m)
    smooth(o)
    return o


def text(body, loc, size, cam, col=(1.0, 0.82, 0.12), col2=(1.0, 0.45, 0.05), align="CENTER", rot=0.0):
    """Big chunky title: extruded Arial Black, warm emission gradient face, thick dark outline; parented to the camera."""
    out = []
    for layer, (off, ext, z) in enumerate([(0.055, 0.02, -0.03), (0.0, 0.03, 0.0)]):
        cu = bpy.data.curves.new("T", "FONT")
        cu.body = body
        cu.font = bpy.data.fonts.load(FONT, check_existing=True)
        cu.size = size
        cu.align_x = align
        cu.align_y = "CENTER"
        cu.offset = off
        cu.extrude = ext
        cu.bevel_depth = 0.006 if layer else 0.0
        o = link(bpy.data.objects.new("Title", cu))
        o.parent = cam
        o.location = (loc[0], loc[1], -3.0 + z)
        o.rotation_euler = (0, 0, math.radians(rot))
        if layer == 0:
            o.data.materials.append(emis("Outline", (0.02, 0.03, 0.08), 1.0))
        else:
            m = bpy.data.materials.new("TitleFace")
            m.use_nodes = True
            nt = m.node_tree
            nt.nodes.remove(nt.nodes["Principled BSDF"])
            tc = nt.nodes.new("ShaderNodeTexCoord")
            sp = nt.nodes.new("ShaderNodeSeparateXYZ")
            cr = nt.nodes.new("ShaderNodeValToRGB")
            nt.links.new(tc.outputs["Generated"], sp.inputs[0])
            nt.links.new(sp.outputs["Y"], cr.inputs[0])
            cr.color_ramp.elements[0].color = (*col2, 1)
            cr.color_ramp.elements[1].color = (*col, 1)
            cr.color_ramp.elements[0].position = 0.15
            cr.color_ramp.elements[1].position = 0.75
            e = nt.nodes.new("ShaderNodeEmission")
            e.inputs[1].default_value = 1.6
            nt.links.new(cr.outputs[0], e.inputs[0])
            nt.links.new(e.outputs[0], nt.nodes["Material Output"].inputs[0])
            o.data.materials.append(m)
        out.append(o)
    return out


def camera(loc, target, lens):
    cd = bpy.data.cameras.new("Cam")
    cd.lens = lens
    cd.clip_end = 2000
    cam = link(bpy.data.objects.new("Cam", cd))
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


# ---------------------------------------------------------------- props
WOOD = None


def wood():
    global WOOD
    if WOOD is None:
        WOOD = mat("Wood", (0.42, 0.25, 0.12), 0.7, noise=0.8, noise_col=(0.25, 0.14, 0.06), scale=3)
    return WOOD


def raft(loc, rot=0.0, night=False):
    """The crew's raft: lashed planks on barrel floats, a mast with a patched sail, a crate and a lantern."""
    piv = link(bpy.data.objects.new("Raft", None))
    parts = []
    for i in range(7):
        p = prim("cube", (-2.4 + i * 0.8, 0, 0.45), (0.37, 2.4 + R.uniform(-0.15, 0.2), 0.09),
                 (0, R.uniform(-0.03, 0.03), R.uniform(-0.02, 0.02)), wood())
        parts.append(p)
    for y in (-1.7, 1.7):
        parts.append(prim("cube", (0, y, 0.6), (2.9, 0.12, 0.08), m=wood()))
    bm = mat("BarrelBlue", (0.08, 0.3, 0.7), 0.35)
    for x in (-2.2, 2.2):
        for y in (-1.6, 1.6):
            b = prim("cylinder", (x, y, 0.25), (0.45, 0.45, 0.6), (math.radians(90), 0, 0), bm, vertices=20)
            smooth(b)
            parts.append(b)
    parts.append(prim("cylinder", (-0.6, 0.4, 3.2), (0.09, 0.09, 2.7), m=wood(), vertices=10))
    parts.append(prim("cylinder", (-0.6, 0.4, 2.2), (0.06, 0.06, 1.5), (0, math.radians(90), 0), wood(), vertices=8))
    # sail: a bent grid
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=10, y_subdivisions=10, size=1, location=(0, 0, 0))
    s = bpy.context.active_object
    for v in s.data.vertices:
        u, w = v.co.x + 0.5, v.co.y + 0.5
        v.co = Vector((-0.6 + (u - 0.5) * 2.6 * (1 - w * 0.3), 0.4 + math.sin(u * math.pi) * 0.5, 2.35 + w * 3.2))
    s.data.materials.append(mat("Sail", (0.95, 0.88, 0.7), 0.8, noise=0.5, noise_col=(0.8, 0.45, 0.3), scale=2))
    sm = s.modifiers.new("S", "SOLIDIFY")
    sm.thickness = 0.02
    smooth(s)
    parts.append(s)
    parts.append(prim("cube", (1.5, 0.9, 0.85), (0.4, 0.4, 0.35), (0, 0, 0.3), wood()))
    lam = prim("uv_sphere", (-0.35, 0.4, 2.0), (0.14, 0.14, 0.18), m=emis("Lantern", (1.0, 0.6, 0.2), 25 if night else 6))
    parts.append(lam)
    parts.append(cyl_between((-0.6, 0.4, 2.32), (-0.3, 0.4, 2.32), 0.025, wood()))  # hook arm on the mast
    parts.append(cyl_between((-0.33, 0.4, 2.32), (-0.35, 0.4, 2.17), 0.01, mat("Cord", (0.2, 0.15, 0.1), 0.8)))
    for p in parts:
        p.parent = piv
    piv.location = loc
    piv.rotation_euler.z = math.radians(rot)
    return piv


# ---------------------------------------------------------------- crew kids (a/thumbs-kids, 2026-12-14)
# Stylized Roblox-style kids with real proportions: skin-modifier limbs (shoulder-elbow-wrist, hip-knee-ankle) solved
# to the hands' grip points, so a held item sits in the fists; a big head with eyes, brows, nose, open mouth and ears;
# hair as a shell with tufts (depth); a T-shirt, life vest with straps, shorts with fold bumps, sneakers.
def skin_obj(verts, edges, radii, m, sub=2, name="Skin"):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], edges, [])
    o = link(bpy.data.objects.new(name, me))
    sk = o.modifiers.new("Skin", "SKIN")
    sk.use_smooth_shade = True
    sv = me.skin_vertices[0].data
    for i, r in enumerate(radii):
        sv[i].radius = r if isinstance(r, tuple) else (r, r)
    sv[0].use_root = True
    s = o.modifiers.new("Sub", "SUBSURF")
    s.levels = s.render_levels = sub
    o.data.materials.append(m)
    return o


def ell(loc, sc, m, rot=(0, 0, 0), sub=0):
    o = prim("uv_sphere", loc, sc, rot, m, segments=24, ring_count=12)
    smooth(o)
    if sub:
        s = o.modifiers.new("Sub", "SUBSURF")
        s.levels = s.render_levels = sub
    return o


def cone_between(a, b, r, m, r2=0.0):
    a, b = Vector(a), Vector(b)
    o = prim("cone", (a + b) / 2, m=m, vertices=10, radius1=r, radius2=r2, depth=(b - a).length)
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(b - a)
    smooth(o)
    s = o.modifiers.new("Sub", "SUBSURF")
    s.levels = s.render_levels = 1
    return o


def bumpy(m, scale, strength, wave=True, dist=0.02):
    """Fabric folds / hair strands as a bump on the material's normal."""
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    if wave:
        tx = nt.nodes.new("ShaderNodeTexWave")
        setp(tx, "Scale", scale)
        setp(tx, "Distortion", 6.0)
        setp(tx, "Detail", 3.0)
    else:
        tx = nt.nodes.new("ShaderNodeTexNoise")
        setp(tx, "Scale", scale)
        setp(tx, "Detail", 4.0)
    bp = nt.nodes.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = strength
    bp.inputs["Distance"].default_value = dist
    nt.links.new(tx.outputs["Fac"], bp.inputs["Height"])
    nt.links.new(bp.outputs["Normal"], bs.inputs["Normal"])
    return m


def cloth(name, col, folds=0.35, scale=7.0, sheen=0.4):
    m = bumpy(mat(name, col, 0.78), scale, folds)
    bs = m.node_tree.nodes["Principled BSDF"]
    try:
        bs.inputs["Sheen Weight"].default_value = sheen
    except Exception:
        pass
    return m


def skin_mat(col):
    m = mat("Skin", col, 0.45)
    bs = m.node_tree.nodes["Principled BSDF"]
    try:
        bs.inputs["Subsurface Weight"].default_value = 0.25
        bs.inputs["Subsurface Radius"].default_value = (1.0, 0.45, 0.3)
        bs.inputs["Subsurface Scale"].default_value = 0.03
    except Exception as e:
        print("[thumbs] sss", e)
    return m


def arm_ik(S, G, a, b, pole):
    """Two-bone arm/leg: shoulder S, grip G, bone lengths a, b, bend toward pole. Returns elbow, wrist."""
    S, G = Vector(S), Vector(G)
    d = G - S
    L = min(d.length, a + b - 0.002)
    n = d.normalized()
    x = (a * a - b * b + L * L) / (2 * L)
    h = math.sqrt(max(a * a - x * x, 0.0))
    p = Vector(pole)
    p = (p - n * p.dot(n)).normalized()
    E = S + n * x + p * h
    W = E + (S + n * L - E).normalized() * b
    return E, W


def hand(W, d, m, kind="fist", up=(0, 0, 1)):
    """A hand at wrist W pointing along d: fist (grips), point (index out), open (wave)."""
    d = Vector(d).normalized()
    side = d.cross(Vector(up))
    if side.length < 0.1:
        side = d.cross(Vector((1, 0, 0)))
    side.normalize()
    upv = side.cross(d).normalized()
    q = Matrix((side, upv, d)).transposed().to_quaternion()
    parts = []
    c = W + d * 0.05
    if kind == "open":
        o = ell(c, (0.045, 0.018, 0.05), m)
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = q
        parts.append(o)
        for i, sp in enumerate((-0.03, -0.01, 0.01, 0.03)):
            base = c + d * 0.04 + side * sp
            parts.append(cyl_between(base, base + (d + side * sp * 6).normalized() * (0.05 + (0.01 if i in (1, 2) else 0)),
                                     0.011, m))
        parts.append(cyl_between(c - side * 0.035, c - side * 0.075 + d * 0.02 + upv * 0.01, 0.012, m))
    else:
        o = ell(c, (0.05, 0.042, 0.052), m)
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = q
        parts.append(o)
        parts.append(cyl_between(c + upv * 0.03 - side * 0.03, c + upv * 0.035 + d * 0.035, 0.013, m))  # thumb over
        if kind == "point":
            parts.append(cyl_between(c + d * 0.03 + side * 0.02, c + d * 0.1 + side * 0.02, 0.012, m))
    for p in parts:
        smooth(p)
    return parts


HAIR_STYLES = ("spiky", "cap", "pony", "curly")


def head_parts(sk, hair, style, mood, rng, eye=(0.2, 0.12, 0.05)):
    """The head in head-local space (neck at the origin, face toward -y)."""
    c = Vector((0, 0, 0.21))
    rad = Vector((0.19, 0.175, 0.2))
    P = []
    P.append(ell(c, rad, sk, sub=1))
    P.append(ell(c + Vector((0, -0.025, -0.08)), (0.15, 0.14, 0.12), sk, sub=1))  # jaw / cheeks
    for sx in (-1, 1):
        P.append(ell((sx * 0.185, 0.01, 0.19), (0.03, 0.022, 0.048), sk))  # ears
    white = mat("EyeWhite", (0.97, 0.97, 0.97), 0.2)
    iris = mat("Iris", eye, 0.15)
    black = mat("Pupil", (0.01, 0.01, 0.01), 0.1)
    shine = emis("EyeShine", (1, 1, 1), 4)
    gx, gz = {"shout": (0.0, 0.008), "scared": (0.0, 0.0), "grin": (0.006, 0.0), "focus": (0.008, -0.004)}.get(mood, (0, 0))
    for sx in (-1, 1):
        x = sx * 0.068
        P.append(ell((x, -0.152, 0.222), (0.044, 0.03, 0.054 if mood != "scared" else 0.06), white, (0, 0, sx * -0.2)))
        P.append(ell((x + gx, -0.176, 0.218 + gz), (0.027, 0.014, 0.033), iris, (0, 0, sx * -0.2)))
        P.append(ell((x + gx, -0.185, 0.218 + gz), (0.014, 0.008, 0.018), black, (0, 0, sx * -0.2)))
        P.append(ell((x + gx + 0.01, -0.19, 0.236 + gz), (0.008, 0.005, 0.008), shine))
        # brows: tilt tells the mood (shout/focus: inner end down; scared: inner end up)
        tilt = {"shout": -0.022, "focus": -0.02, "scared": 0.02, "grin": 0.008}.get(mood, 0.0)
        bz = 0.292 + (0.012 if mood == "scared" else 0)
        inner = Vector((sx * 0.03, -0.17, bz + tilt))
        outer = Vector((sx * 0.105, -0.152, bz + 0.004))
        b = cyl_between(inner, outer, 0.011, mat("Brow", tuple(v * 0.8 for v in hair), 0.6))
        smooth(b)
        P.append(b)
        P.append(ell((sx * 0.112, -0.147, 0.135), (0.026, 0.01, 0.016), mat("Blush", (0.95, 0.5, 0.45), 0.5)))
    P.append(ell((0, -0.184, 0.165), (0.022, 0.02, 0.019), sk))  # nose
    mouth = mat("Mouth", (0.35, 0.04, 0.06), 0.4)
    teeth = mat("Teeth", (0.98, 0.97, 0.94), 0.25)
    if mood in ("shout", "scared"):
        w, h = (0.05, 0.045) if mood == "shout" else (0.032, 0.04)
        P.append(ell((0, -0.158, 0.085), (w, 0.02, h), mouth))
        P.append(ell((0, -0.168, 0.118 if mood == "shout" else 0.112), (w * 0.8, 0.012, 0.012), teeth))
        P.append(ell((0, -0.16, 0.058), (w * 0.6, 0.016, 0.016), mat("Tongue", (0.95, 0.35, 0.4), 0.4)))
    else:  # grin / focus: a wide open smile, flat on top
        w = 0.058 if mood == "grin" else 0.04
        P.append(ell((0, -0.158, 0.098), (w, 0.02, 0.03 if mood == "grin" else 0.016), mouth, (0, 0, 0)))
        P.append(ell((0, -0.168, 0.112), (w * 0.85, 0.012, 0.011), teeth))
    # hair: a shell over the top and back (face cut out), then tufts for depth
    hm = bumpy(mat("Hair", hair, 0.38), 40.0, 0.5, dist=0.01)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.0)
    cap = bpy.context.active_object
    cap.data.materials.append(hm)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(cap.data)
    kill = []
    for v in bm.verts:
        d = v.co.normalized()
        keep = d.z > 0.42 or (d.y > 0.05 and d.z > -0.45) or (abs(d.x) > 0.75 and d.z > 0.05 and d.y > -0.35)
        if style == "pony" and d.y > 0 and d.z > -0.55:
            keep = True
        if not keep:
            kill.append(v)
        v.co = c + Vector((d.x * rad.x * 1.07, d.y * rad.y * 1.08 + 0.006, d.z * rad.z * 1.06 + 0.012))
    bmesh.ops.delete(bm, geom=kill, context="VERTS")
    bm.to_mesh(cap.data)
    bm.free()
    smooth(cap)
    so = cap.modifiers.new("Solid", "SOLIDIFY")
    so.thickness = 0.022
    s = cap.modifiers.new("Sub", "SUBSURF")
    s.levels = s.render_levels = 2
    P.append(cap)

    def surf(th, ph, k=1.08):  # a point on the hair surface (th from the top, ph around; ph=0 is the face)
        d = Vector((math.sin(th) * math.sin(ph), -math.sin(th) * math.cos(ph), math.cos(th)))
        return c + Vector((d.x * rad.x * k, d.y * rad.y * k, d.z * rad.z * k)), d
    if style in ("spiky", "pony", "cap"):
        n = 7 if style != "cap" else 0
        for i in range(n):  # fringe over the forehead, swept to one side
            ph = math.radians(-50 + i * 100 / max(n - 1, 1))
            b, d = surf(math.radians(52), ph)
            tip = b + d * 0.02 + Vector((0.05, -0.04, -0.09))
            P.append(cone_between(b, tip, 0.045, hm))
    if style == "spiky":
        for i in range(16):
            th = math.radians(rng.uniform(5, 95))
            ph = math.radians(rng.uniform(-80, 260))
            if th > math.radians(60) and abs(((math.degrees(ph) + 180) % 360) - 180) < 70:
                continue
            b, d = surf(th, ph, 1.0)
            P.append(cone_between(b, b + (d + Vector((0, 0.25, 0.35))).normalized() * rng.uniform(0.1, 0.15), 0.05, hm))
    elif style == "curly":
        for i in range(44):
            th = math.radians(rng.uniform(0, 105))
            ph = math.radians(rng.uniform(-180, 180))
            if th > math.radians(48) and abs(math.degrees(ph)) < 65:
                continue
            b, d = surf(th, ph, 1.1)
            r = rng.uniform(0.04, 0.06)
            P.append(ell(b, (r, r, r), hm))
    elif style == "pony":
        root = c + Vector((0, 0.17, 0.12))
        P.append(skin_obj([root, root + Vector((0, 0.1, -0.06)), root + Vector((0, 0.13, -0.2)),
                           root + Vector((0, 0.1, -0.34))], [(0, 1), (1, 2), (2, 3)],
                          [0.055, 0.07, 0.06, 0.025], hm, name="Pony"))
        P.append(prim("torus", root + Vector((0, 0.03, -0.01)), (1, 1, 1), (math.radians(70), 0, 0),
                      mat("HairTie", (1.0, 0.3, 0.6), 0.4), major_radius=0.045, minor_radius=0.016))
    elif style == "cap":  # a baseball cap, worn a little back
        cm = cloth("Cap", (0.95, 0.2, 0.15), 0.15)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.0)
        dome = bpy.context.active_object
        dome.data.materials.append(cm)
        bm = bmesh.new()
        bm.from_mesh(dome.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < 0.12], context="VERTS")
        for v in bm.verts:
            v.co = c + Vector((v.co.x * 0.205, v.co.y * 0.195, v.co.z * 0.2 + 0.035))
        bm.to_mesh(dome.data)
        bm.free()
        smooth(dome)
        so = dome.modifiers.new("Solid", "SOLIDIFY")
        so.thickness = 0.015
        s = dome.modifiers.new("Sub", "SUBSURF")
        s.levels = s.render_levels = 2
        P.append(dome)
        bill = ell(c + Vector((0, -0.2, 0.09)), (0.13, 0.11, 0.012), cm, (math.radians(-10), 0, 0), sub=1)
        P.append(bill)
        P.append(ell(c + Vector((0, 0, 0.235)), (0.02, 0.02, 0.012), cm))
        for i in range(5):  # hair poking out at the sides and back
            ph = math.radians(70 + i * 55)
            b, d = surf(math.radians(85), ph, 1.02)
            P.append(cone_between(b, b + (d * 0.6 + Vector((0, 0, -0.8))).normalized() * 0.08, 0.04, hm))
    return P


def kid(loc, rot, vest, pose="idle", skin=(0.75, 0.5, 0.35), hair=(0.12, 0.07, 0.04), style="spiky", mood="grin",
        h=1.6, look=(0.0, 0.0), shirt=(0.97, 0.97, 0.95), shorts=(0.15, 0.25, 0.5), shoes=(0.2, 0.45, 0.95),
        aim=None, seed=1, eye=(0.2, 0.12, 0.05), lean=0.0):
    """A crew kid (front is -y before rot). pose: idle, point, wave, paddle, rod, torch, harpoon, binocs.
    look=(yaw, pitch) of the head in degrees; aim = a world point the pose points/holds toward."""
    rng = random.Random(seed)
    piv = link(bpy.data.objects.new("Kid", None))
    s = h / 1.68
    sk = skin_mat(skin)
    P = []
    # aim direction in body space
    if aim is not None:
        wd = Vector(aim) - Vector(loc)
        ad = (Matrix.Rotation(-math.radians(rot), 3, "Z") @ wd)
        ad = Vector((ad.x, ad.y, ad.z / s)).normalized()
    else:
        ad = Vector((0.2, -1, 0.5)).normalized()
    # legs + sneakers
    wide = 0.16 if pose in ("harpoon", "paddle", "rod") else 0.11
    sm = cloth("Shoe", shoes, 0.05)
    sole = mat("Sole", (0.96, 0.96, 0.94), 0.6)
    for sx in (-1, 1):
        hip = Vector((sx * 0.095, 0, 0.62))
        ank = Vector((sx * wide, -0.01 + (0.06 if (sx > 0 and pose == "harpoon") else 0), 0.1))
        kn, an = arm_ik(hip, ank, 0.28, 0.26, (0, -1, 0))
        P.append(skin_obj([hip, kn, an], [(0, 1), (1, 2)], [0.08, 0.064, 0.05], sk, name="Leg"))
        P.append(ell(an + Vector((0, -0.045, -0.035)), (0.066, 0.12, 0.058), sm, sub=1))
        P.append(ell(an + Vector((0, -0.045, -0.078)), (0.071, 0.126, 0.02), sole))
        P.append(ell(an + Vector((0, 0.0, 0.0)), (0.05, 0.05, 0.03), mat("Sock", (0.97, 0.97, 0.97), 0.8)))
    # shorts
    shm = cloth("Shorts", shorts, 0.45, 6.0)
    P.append(skin_obj([(0, 0, 0.74), (-0.095, 0, 0.62), (-0.1, -0.012, 0.46), (0.095, 0, 0.62), (0.1, -0.012, 0.46)],
                      [(0, 1), (1, 2), (0, 3), (3, 4)], [(0.17, 0.12), 0.102, 0.095, 0.102, 0.095], shm, name="Shorts"))
    # arms: grip points per pose (body space), then IK
    S = {sx: Vector((sx * 0.215, 0.0, 1.06)) for sx in (-1, 1)}
    G, kind, pole = {}, {-1: "fist", 1: "fist"}, {-1: (-0.6, 0.6, -0.4), 1: (0.6, 0.6, -0.4)}
    item = None
    rest = {sx: Vector((sx * 0.28, -0.02, 0.58)) for sx in (-1, 1)}
    if pose == "point":
        G[1] = S[1] + ad * 0.56
        kind[1] = "point"
        G[-1] = Vector((-0.26, -0.15, 0.78))
        pole[1] = (0.3, 0.2, -1)
    elif pose == "wave":
        G[1] = S[1] + Vector((0.18, -0.08, 0.42))
        kind[1] = "open"
        pole[1] = (1, 0.3, -0.2)
        G[-1] = rest[-1]
    elif pose == "torch":
        G[1] = Vector((0.36, -0.12, 1.55))
        pole[1] = (1, 0.4, -0.3)
        G[-1] = Vector((-0.4, -0.12, 0.88))
        kind[-1] = "open"
        item = "torch"
    elif pose == "paddle":  # paddle held across the body, blade down in the water on the right
        a0 = Vector((-0.12, -0.25, 1.08))
        a1 = Vector((0.22, -0.3, 0.62))
        G[-1], G[1] = a0, a1
        pole[-1] = (-1, 0.3, -0.3)
        item = ("paddle", a0, a1)
    elif pose == "rod":
        a0 = Vector((0.02, -0.27, 0.78))
        d = (ad + Vector((0, 0, 0.6))).normalized()
        G[1], G[-1] = a0, a0 + d * 0.2
        item = ("rod", a0, d)
    elif pose == "harpoon":
        d = ad
        a0 = Vector((0.14, -0.1, 0.84))
        G[1], G[-1] = a0, a0 + d * 0.32
        pole[-1] = (-1, 0, -0.5)
        item = ("harpoon", a0, d)
    elif pose == "binocs":
        G[1] = Vector((0.085, -0.29, 1.41))
        G[-1] = Vector((-0.085, -0.29, 1.41))
        pole = {-1: (-1, 0, -0.6), 1: (1, 0, -0.6)}
        item = "binocs"
    else:
        G = rest
    shirtm = cloth("Shirt", shirt, 0.3, 8.0)
    sleeve = {}
    for sx in (-1, 1):
        g = G.get(sx, rest[sx])
        E, W = arm_ik(S[sx], g - (g - S[sx]).normalized() * 0.05, 0.23, 0.21, pole[sx])
        P.append(skin_obj([S[sx], E, W], [(0, 1), (1, 2)], [0.058, 0.05, 0.042], sk, name="Arm"))
        P += hand(W, (g - E).normalized() if kind[sx] != "open" else (W - E).normalized(), sk, kind[sx])
        sleeve[sx] = S[sx] + (E - S[sx]).normalized() * 0.12
    # shirt (torso + short sleeves) and the life vest over it
    P.append(skin_obj([(0, 0, 0.72), (0, 0, 0.94), (0, 0, 1.08), S[-1], sleeve[-1], S[1], sleeve[1]],
                      [(0, 1), (1, 2), (2, 3), (3, 4), (2, 5), (5, 6)],
                      [(0.16, 0.115), (0.18, 0.125), (0.155, 0.11), 0.074, 0.068, 0.074, 0.068], shirtm, name="Shirt"))
    vm = cloth("Vest", vest, 0.25, 4.0, 0.1)
    vb = vm.node_tree.nodes["Principled BSDF"]
    vb.inputs["Roughness"].default_value = 0.5
    P.append(skin_obj([(0, 0, 0.76), (0, 0, 0.86), (0, 0, 0.96), (0, 0, 1.06)], [(0, 1), (1, 2), (2, 3)],
                      [(0.188, 0.142), (0.194, 0.147), (0.197, 0.149), (0.158, 0.122)], vm, name="Vest"))
    strap = mat("Strap", (0.06, 0.06, 0.08), 0.6)
    for z in (0.82, 0.92):
        t = prim("torus", (0, 0, z), (1, 0.78, 1.0), m=strap, major_radius=0.198, minor_radius=0.012,
                 major_segments=32, minor_segments=8)
        smooth(t)
        P.append(t)
        P.append(prim("cube", (0, -0.157, z), (0.028, 0.01, 0.018), m=mat("Buckle", (0.15, 0.15, 0.17), 0.3, 0.6)))
    P.append(cyl_between((0, -0.152, 0.77), (0, -0.14, 1.03), 0.006, strap))
    col = prim("torus", (0, 0.0, 1.08), (1, 0.85, 1), m=vm, major_radius=0.11, minor_radius=0.034, major_segments=24)
    smooth(col)
    P.append(col)
    # items
    if item == "torch":
        g = G[1]
        d = Vector((0.18, -0.08, 1.0)).normalized()
        P.append(cyl_between(g - d * 0.16, g + d * 0.42, 0.03, wood()))
        P.append(cyl_between(g + d * 0.34, g + d * 0.45, 0.045, mat("Rag", (0.3, 0.22, 0.15), 0.9)))
        P.append(prim("ico_sphere", g + d * 0.56, (0.1, 0.1, 0.19), m=emis("Flame", (1.0, 0.45, 0.08), 12), subdivisions=3))
        P.append(prim("ico_sphere", g + d * 0.53, (0.06, 0.06, 0.1), m=emis("FlameCore", (1.0, 0.85, 0.4), 18),
                      subdivisions=2))
        P.append(point(g + d * 0.62 + Vector((0, -0.2, 0)), 160, (1.0, 0.55, 0.2), 0.15))
    elif item == "binocs":
        bm_ = mat("Binocs", (0.08, 0.08, 0.1), 0.35)
        for sx in (-1, 1):
            P.append(cyl_between((sx * 0.05, -0.21, 1.44), (sx * 0.05, -0.34, 1.44), 0.038, bm_))
            P.append(cyl_between((sx * 0.05, -0.335, 1.44), (sx * 0.05, -0.343, 1.44), 0.031,
                                 mat("Lens", (0.3, 0.6, 0.9), 0.05, 0.5)))
        P.append(prim("cube", (0, -0.27, 1.44), (0.03, 0.04, 0.02), m=bm_))
    elif isinstance(item, tuple):
        kind_, a, b = item
        if kind_ == "paddle":
            d = (b - a).normalized()
            P.append(cyl_between(a - d * 0.14, b + d * 0.42, 0.022, wood()))
            P.append(ell(a - d * 0.16, (0.03, 0.03, 0.03), wood()))
            bl = ell(b + d * 0.62, (0.075, 0.016, 0.2), wood(), sub=1)
            bl.rotation_mode = "QUATERNION"
            bl.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d)
            P.append(bl)
        elif kind_ == "rod":
            d = b
            tip = a + d * 1.5
            P.append(cyl_between(a - d * 0.15, a + d * 0.3, 0.018, mat("Grip", (0.1, 0.1, 0.1), 0.7)))
            P.append(cone_between(a + d * 0.3, tip, 0.014, mat("Rod", (0.95, 0.85, 0.2), 0.3), 0.004))
            P.append(cyl_between(a + d * 0.05 + Vector((0, 0, -0.04)), a + d * 0.05 + Vector((0.05, 0, -0.04)), 0.035,
                                 mat("Reel", (0.7, 0.7, 0.75), 0.25, 0.8)))
            P.append(cyl_between(tip, Vector((tip.x + 0.3, tip.y - 0.4, -0.55 / s)), 0.0025, emis("Line", (0.9, 0.95, 1), 0.6)))
        elif kind_ == "harpoon":
            d = b
            P.append(cyl_between(a - d * 0.45, a + d * 1.2, 0.03, wood()))
            P.append(cone_between(a + d * 1.2, a + d * 1.48, 0.06, mat("Steel", (0.75, 0.78, 0.82), 0.2, 1.0)))
            P.append(prim("torus", a - d * 0.3, (1, 1, 1), m=mat("Rope", (0.8, 0.68, 0.45), 0.9),
                          major_radius=0.05, minor_radius=0.015))
    # neck + head (head turns on its own to look)
    P.append(skin_obj([(0, 0, 1.05), (0, 0, 1.22)], [(0, 1)], [0.054, 0.05], sk, name="Neck"))
    hp = link(bpy.data.objects.new("Head", None))
    for p in head_parts(sk, hair, style, mood, rng, eye):
        p.parent = hp
    hp.location = (0, 0, 1.19)
    hp.scale = (1.12, 1.12, 1.12)
    hp.rotation_euler = (math.radians(look[1]), 0, math.radians(look[0]))
    hp.parent = piv
    for p in P:
        p.parent = piv
    piv.scale = (s, s, s)
    piv.location = loc
    piv.rotation_euler = (math.radians(lean), 0, math.radians(rot))
    return piv


def water_tower(loc, legs=11.0, r=3.2, th=4.5):
    paint = mat("TowerPaint", (0.55, 0.82, 0.88), 0.45, noise=0.55, noise_col=(0.6, 0.32, 0.15), scale=2.5)
    steel = mat("TowerSteel", (0.5, 0.52, 0.55), 0.5, 0.6, noise=0.6, noise_col=(0.45, 0.22, 0.1))
    x, y, z = loc
    for a in range(4):
        ang = math.radians(45 + a * 90)
        dx, dy = math.cos(ang) * r * 0.8, math.sin(ang) * r * 0.8
        prim("cylinder", (x + dx * 1.15, y + dy * 1.15, z + legs / 2 - 1), (0.18, 0.18, legs / 2 + 1),
             (-dy * 0.03, dx * 0.03, 0), steel, vertices=10)
    for hz in (legs * 0.35, legs * 0.7):
        prim("torus", (x, y, z + hz), (r * 0.95, r * 0.95, 1), m=steel, major_radius=1, minor_radius=0.05)
    t = prim("cylinder", (x, y, z + legs + th / 2), (r, r, th / 2), m=paint, vertices=40)
    smooth(t)
    c = prim("cone", (x, y, z + legs + th + 0.9), (r * 1.05, r * 1.05, 0.9), m=paint, vertices=40)
    smooth(c)
    prim("torus", (x, y, z + legs + 0.15), (r + 0.5, r + 0.5, 1), m=steel, major_radius=1, minor_radius=0.07)
    return z + legs + th + 1.8


def houses(spots, sink=2.5):
    kit = mat("Kit", (1, 1, 1), 0.6)
    tex = kit.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(UP + "Bld_Kit.png")
    kit.node_tree.links.new(tex.outputs["Color"], kit.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    for name, h, loc, rot in spots:
        fbx(UP + "Bld_" + name + ".fbx", kit, h, loc, (0, 0, rot), base_z=loc[2] - sink)


def palms(spots):
    pm = pbr(V2 + "trees/Palm", rough=0.6, alpha=True)
    for h, loc, rot in spots:
        fbx(V2 + "trees/Palm.fbx", pm, h, loc, (R.uniform(-6, 6), R.uniform(-6, 6), rot), base_z=loc[2] - 1.0)


def bus(loc, rot, tilt, sink):
    """A half-sunk school bus shell (no brand): yellow body, black rub strips, dark window row, rust."""
    piv = link(bpy.data.objects.new("Bus", None))
    y = mat("BusYellow", (0.95, 0.62, 0.05), 0.3, noise=0.5, noise_col=(0.5, 0.25, 0.08), scale=3)
    k = mat("BusBlack", (0.03, 0.03, 0.03), 0.4)
    g = mat("BusGlass", (0.05, 0.09, 0.12), 0.08)
    ps = [prim("cube", (0, 0, 1.4), (1.25, 5.0, 1.3), m=y)]
    bv = ps[0].modifiers.new("B", "BEVEL")
    bv.width, bv.segments = 0.35, 3
    ps.append(prim("cube", (0, -5.6, 0.85), (1.2, 0.8, 0.75), m=y))
    for zz in (1.05, 0.55):
        ps.append(prim("cube", (0, 0, zz), (1.27, 5.02, 0.04), m=k))
    for i in range(8):
        ps.append(prim("cube", (1.24, -4.0 + i * 1.1, 2.0), (0.03, 0.45, 0.38), m=g))
        ps.append(prim("cube", (-1.24, -4.0 + i * 1.1, 2.0), (0.03, 0.45, 0.38), m=g))
    ps.append(prim("cube", (0, -5.02, 2.0), (1.0, 0.03, 0.45), m=g))
    for p in ps:
        p.parent = piv
    piv.rotation_euler = (math.radians(tilt[0]), math.radians(tilt[1]), math.radians(rot))
    piv.location = (loc[0], loc[1], loc[2] - sink)
    return piv


def clouds(spots, col=(1, 1, 1), m=None):
    m = m or mat("Cloud", col, 1.0, emit=col, strength=0.35)
    for (x, y, z, s) in spots:
        for i in range(6):
            o = prim("ico_sphere", (x + R.uniform(-1.4, 1.4) * s, y + R.uniform(-0.3, 0.3) * s, z + R.uniform(0, 0.5) * s),
                     (s * R.uniform(0.7, 1.2), s * 0.7, s * R.uniform(0.45, 0.7)), m=m, subdivisions=3)
            smooth(o)


def splash(c, r, n=70):
    """Sharp spray: jets of small faceted droplets flung up and out on arcs (thinning out), fine mist, and a ring of
    bubbly foam on the water (a/thumbs-kids: was big white pills + a smooth tube)."""
    drop = mat("Drop", (0.85, 0.95, 1.0), 0.03, emit=(0.85, 0.93, 1.0), strength=0.12)
    try:
        bd = drop.node_tree.nodes["Principled BSDF"]
        bd.inputs["Transmission Weight"].default_value = 0.85
        bd.inputs["IOR"].default_value = 1.33
    except Exception as e:
        print("[thumbs] drop", e)
    foam = bumpy(mat("Foam", (0.96, 0.98, 1.0), 0.8, emit=(0.9, 0.95, 1.0), strength=0.18), 30.0, 0.8, wave=False)
    c = Vector(c)
    for k in range(int(n * 1.6)):  # jets
        a = R.uniform(0, math.tau)
        out = Vector((math.cos(a), math.sin(a), 0))
        base = c + out * r * R.uniform(0.8, 1.15)
        up, far = r * R.uniform(0.45, 1.05), r * R.uniform(0.15, 0.55)
        m = R.randint(5, 10)
        for j in range(m):
            t = (j + 1) / m * R.uniform(0.85, 1.0)
            p = base + out * far * t + Vector((0, 0, up * (2.2 * t - 1.5 * t * t)))
            vel = (out * far + Vector((0, 0, up * (2.2 - 3.0 * t)))).normalized()
            sz = 0.085 * (1.0 - 0.65 * t) * R.uniform(0.55, 1.1)
            o = prim("ico_sphere", p + Vector((R.uniform(-0.1, 0.1), R.uniform(-0.1, 0.1), 0)), (sz, sz, sz * 2.4), m=drop,
                     subdivisions=2)
            o.rotation_mode = "QUATERNION"
            o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(vel)
    for i in range(n * 4):  # fine mist
        a = R.uniform(0, math.tau)
        rr = r * R.uniform(0.7, 1.7)
        sz = R.uniform(0.018, 0.045)
        prim("ico_sphere", (c.x + math.cos(a) * rr, c.y + math.sin(a) * rr, c.z + r * R.uniform(0.05, 1.0) ** 1.5 * 1.1),
             (sz, sz, sz), m=drop, subdivisions=1)
    for i in range(int(r * 22)):  # a few foam bubbles on the waterline
        a = R.uniform(0, math.tau)
        rr = r * R.uniform(0.85, 1.35)
        sz = R.uniform(0.05, 0.14)
        o = prim("uv_sphere", (c.x + math.cos(a) * rr, c.y + math.sin(a) * rr, c.z + 0.02), (sz, sz, sz * 0.35), m=foam,
                 segments=12, ring_count=6)
        smooth(o)
    # lacy whitewater: a flat sheet on the water, white only where a sharp noise pattern meets a ring around the splash
    fm = bpy.data.materials.new("FoamSheet")
    fm.use_nodes = True
    nt = fm.node_tree
    out, bs = nt.nodes["Material Output"], nt.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (0.96, 0.98, 1.0, 1)
    bs.inputs["Roughness"].default_value = 0.7
    bs.inputs["Emission Color"].default_value = (0.9, 0.95, 1.0, 1)
    bs.inputs["Emission Strength"].default_value = 0.15
    tc = nt.nodes.new("ShaderNodeTexCoord")
    ln = nt.nodes.new("ShaderNodeVectorMath")
    ln.operation = "LENGTH"
    nt.links.new(tc.outputs["Object"], ln.inputs[0])
    def mr(src, a0, a1, b0, b1):
        m_ = nt.nodes.new("ShaderNodeMapRange")
        nt.links.new(src, m_.inputs[0])
        m_.inputs[1].default_value, m_.inputs[2].default_value = a0, a1
        m_.inputs[3].default_value, m_.inputs[4].default_value = b0, b1
        return m_.outputs[0]
    inner = mr(ln.outputs["Value"], 0.42, 0.55, 0.0, 1.0)
    outer = mr(ln.outputs["Value"], 0.7, 0.98, 1.0, 0.0)
    nz = nt.nodes.new("ShaderNodeTexNoise")
    setp(nz, "Scale", 14.0)
    setp(nz, "Detail", 8.0)
    setp(nz, "Roughness", 0.65)
    def mul(x, y):
        m_ = nt.nodes.new("ShaderNodeMath")
        m_.operation = "MULTIPLY"
        nt.links.new(x, m_.inputs[0])
        nt.links.new(y, m_.inputs[1])
        return m_.outputs[0]
    ring = mul(inner, outer)
    thr = mr(ring, 0.0, 1.0, 0.56, 0.43)  # denser foam near the middle of the ring
    sub = nt.nodes.new("ShaderNodeMath")
    sub.operation = "GREATER_THAN"
    nt.links.new(nz.outputs["Fac"], sub.inputs[0])
    nt.links.new(thr, sub.inputs[1])
    fac = mul(sub.outputs[0], ring)
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    mx = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(fac, mx.inputs[0])
    nt.links.new(tr.outputs[0], mx.inputs[1])
    nt.links.new(bs.outputs[0], mx.inputs[2])
    nt.links.new(mx.outputs[0], out.inputs["Surface"])
    prim("plane", (c.x, c.y, c.z + 0.12), (r * 1.5, r * 1.5, 1), m=fm)


# ---------------------------------------------------------------- render + the last Blender pass
def render_setup(w, h):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 64 if Q == "final" else 12
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 6
    sc.cycles.caustics_reflective = sc.cycles.caustics_refractive = False
    pct = 100 if Q == "final" else 30
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = w, h, pct
    sc.render.film_transparent = False
    try:
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Punchy"
    except Exception:
        try:
            sc.view_settings.look = "Punchy"
        except Exception as e:
            print("[thumbs] look", e)


def render(path):
    sc = bpy.context.scene
    sc.render.filepath = path
    sc.render.image_settings.file_format = "PNG"
    crop = os.environ.get("THUMB_CROP")  # test only: "x0,x1,y0,y1" (0..1) at full size, to check small details
    if crop:
        x0, x1, y0, y1 = (float(v) for v in crop.split(","))
        sc.render.resolution_percentage = 100
        sc.render.use_border = sc.render.use_crop_to_border = True
        sc.render.border_min_x, sc.render.border_max_x, sc.render.border_min_y, sc.render.border_max_y = x0, x1, y0, y1
    bpy.ops.render.render(write_still=True)


def post(src, dst, glow=0.35, sat=1.12, contrast=6.0, warm=(1.0, 1.0, 1.0)):
    """The last Blender pass on the finished image: bloom glow, colour grade, slight lens dispersion, sharpen, vignette."""
    img = bpy.data.images.load(src)
    w, h = img.size
    sc = bpy.data.scenes.new("Post")
    if bpy.context.window:
        bpy.context.window.scene = sc
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = w, h, 100
    sc.view_settings.view_transform = "Standard"
    sc.camera = bpy.data.objects.new("PostCam", bpy.data.cameras.new("PostCam"))
    sc.collection.objects.link(sc.camera)
    tree = bpy.data.node_groups.new("Post", "CompositorNodeTree")
    sc.compositing_node_group = tree
    tree.interface.new_socket(name="Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    N = tree.nodes.new
    L = tree.links.new
    im = N("CompositorNodeImage")
    im.image = img
    gl = N("CompositorNodeGlare")
    setp(gl, "Type", "Bloom")
    setp(gl, "Quality", "High")
    setp(gl, "Threshold", 0.8)
    setp(gl, "Strength", glow)
    setp(gl, "Size", 0.6)
    L(im.outputs["Image"], gl.inputs["Image"])
    hs = N("CompositorNodeHueSat")
    setp(hs, "Saturation", sat)
    L(gl.outputs["Image"], hs.inputs["Image"])
    bc = N("CompositorNodeBrightContrast")
    setp(bc, "Contrast", contrast)
    setp(bc, "Brightness", 1.0)
    L(hs.outputs["Image"], bc.inputs["Image"])
    cb = N("CompositorNodeColorBalance")
    for i in cb.inputs:
        if "gain" in i.name.lower() and i.type == "RGBA":
            i.default_value = (*warm, 1)
    L(bc.outputs["Image"], cb.inputs["Image"])
    ld = N("CompositorNodeLensdist")
    setp(ld, "Distortion", -0.006)
    setp(ld, "Dispersion", 0.012)
    L(cb.outputs["Image"], ld.inputs["Image"])
    fl = N("CompositorNodeFilter")
    setp(fl, "Type", "Box Sharpen")
    setp(fl, "Fac", 0.18)
    setp(fl, "Factor", 0.18)
    L(ld.outputs["Image"], fl.inputs["Image"])
    last = fl.outputs["Image"]
    try:  # vignette: soft ellipse mask multiplied in
        em = N("CompositorNodeEllipseMask")
        setp(em, "Size", (0.95, 0.95))
        bl = N("CompositorNodeBlur")
        setp(bl, "Size", (int(w * 0.18), int(h * 0.18)))
        L(em.outputs["Mask"], bl.inputs["Image"])
        mr = N("ShaderNodeMapRange")
        setp(mr, "From Min", 0.0)
        setp(mr, "From Max", 1.0)
        setp(mr, "To Min", 0.72)
        setp(mr, "To Max", 1.0)
        L(bl.outputs["Image"], mr.inputs[0])
        mx = N("ShaderNodeMix")
        mx.data_type = "RGBA"
        mx.blend_type = "MULTIPLY"
        mx.inputs["Factor"].default_value = 1.0
        L(last, mx.inputs[6])
        L(mr.outputs[0], mx.inputs[7])
        last = mx.outputs[2]
    except Exception as e:
        print("[thumbs] vignette skipped", e)
    go = N("NodeGroupOutput")
    L(last, go.inputs[0])
    sc.render.use_compositing = True
    sc.render.filepath = dst
    sc.render.image_settings.file_format = "PNG"
    bpy.ops.render.render(write_still=True, scene=sc.name)


# ---------------------------------------------------------------- shots
def shot1():
    """Sunset: the crew's raft in the drowned town, Iggy Rex roaring on top of the water tower."""
    reset()
    render_setup(1920, 1080)
    world_grad([(0.0, (1.0, 0.55, 0.28)), (0.52, (1.0, 0.62, 0.32)), (0.6, (0.95, 0.45, 0.45)), (0.85, (0.3, 0.3, 0.7))], 1.1)
    sun((76, 0, -18), 4.0, (1.0, 0.72, 0.45), 1.5)
    prim("uv_sphere", (-80, 330, 34), (26, 26, 26), m=emis("SunDisk", (1.0, 0.75, 0.35), 8))
    ocean((0.03, 0.17, 0.22), 50, 0.6, 0.05)
    top = water_tower((7, 19, -1.0), legs=9.5, r=3.6)
    fbx(V2 + "iggy/IggyRex.fbx", pbr(V2 + "iggy/IggyRex"), 14, (7, 19.3, 0), (0, 0, -28), jaw=0.45, base_z=top - 1.9)
    houses([("TwoStorey", 9, (-16, 30, 0), 20), ("Bungalow", 6, (-5, 40, 0), -10), ("CornerShop", 8, (22, 38, 0), -25),
            ("BeachHouseStilts", 10, (-30, 48, 0), 30), ("TwoStorey", 9, (30, 55, 0), -40), ("Bungalow", 6, (-24, 18, 0), 60)])
    palms([(9, (-9, 20, 0), 10), (11, (-11, 23, 0), 70), (8, (17, 18, 0), 200), (10, (34, 32, 0), 120)])
    raft((-3.0, -2.0, -0.15), 18)
    iggy = (7, 19, 12)
    for (x, y), kw in zip([(-4.6, -2.6), (-3.2, -1.0), (-1.4, -2.8), (-2.2, -0.2)], CREW):
        kid((x, y, 0.42), aim=iggy, **kw)
    cam = camera((-2.5, -16.5, 2.6), (2.0, 16, 9.6), 22)
    text("100 DAYS IN", (-1.92, 0.9), 0.27, cam, align="LEFT")
    text("SUNNY BAY", (-1.92, 0.56), 0.4, cam, align="LEFT")
    return "thumb-1", dict(glow=0.45, sat=1.1, warm=(1.04, 1.0, 0.94))


def shot2():
    """Night: Glowjaw rises beside the raft with its lantern lure; a kid holds up a torch."""
    reset()
    render_setup(1920, 1080)
    world_grad([(0.0, (0.02, 0.04, 0.1)), (0.5, (0.06, 0.12, 0.28)), (0.62, (0.04, 0.07, 0.2)), (0.9, (0.01, 0.02, 0.07))], 0.9)
    sun((70, 0, 150), 0.5, (0.55, 0.7, 1.0), 1.0)
    prim("uv_sphere", (60, 260, 70), (9, 9, 9), m=emis("Moon", (0.85, 0.92, 1.0), 6))
    ocean((0.01, 0.04, 0.08), 40, 0.45, 0.04, seed=11)
    piv, gm = fbx(UP + "real6/Glowjaw.fbx", pbr(UP + "real6/Glowjaw"), 18, (0, 0, 0), (0, 0, 0), by="max", jaw=0.55)

    def lure_tip():  # the bulb: the vertex furthest along "forward and up" from the body centre
        lo_, hi_ = bbox(gm)
        c = (lo_ + hi_) / 2
        best, bp = -1e9, None
        for o in gm:
            mw = o.matrix_world
            for v in o.data.vertices:
                p = mw @ v.co
                sc_ = p.z + (p - c).length * 0.3
                if sc_ > best:
                    best, bp = sc_, p
        return bp, c
    bp, c = lure_tip()
    d = Vector((bp.x - c.x, bp.y - c.y, 0)).normalized()  # its facing, measured (FBX axes vary)
    tgt = Vector((-0.6, -0.8, 0)).normalized()  # toward the raft and the camera
    yaw = math.atan2(tgt.y, tgt.x) - math.atan2(d.y, d.x)
    from mathutils import Quaternion
    q = Quaternion((0, 0, 1), yaw) @ Quaternion(Vector((-d.y, d.x, 0)), math.radians(-14))
    piv.rotation_mode = "QUATERNION"
    piv.rotation_quaternion = q @ piv.rotation_quaternion
    lo_, hi_ = bbox(gm)
    cc = (lo_ + hi_) / 2
    piv.location += Vector((7.5 - cc.x, 9.5 - cc.y, -2.6 - lo_.z))
    bp, c = lure_tip()
    print("[thumbs] glowjaw bbox", tuple(bbox(gm)[0]), tuple(bbox(gm)[1]), "lure", tuple(bp))
    # lure toned down (a/thumbs-kids): the model's own bulb (its small, highest loose part) glows a warm yellow
    # instead of a second, blown-out white ball on top of it
    import bmesh
    best = None
    for o in gm:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.verts.ensure_lookup_table()
        seen = set()
        for v in bm.verts:
            if v.index in seen:
                continue
            stack, comp = [v], []
            seen.add(v.index)
            while stack:
                x = stack.pop()
                comp.append(x)
                for e in x.link_edges:
                    y = e.other_vert(x)
                    if y.index not in seen:
                        seen.add(y.index)
                        stack.append(y)
            if len(comp) < 60:
                continue
            ps = [o.matrix_world @ x.co for x in comp]
            cen = sum(ps, Vector()) / len(ps)
            rad = max((q - cen).length for q in ps)
            if rad < 1.0 and (best is None or cen.z > best[0].z):
                best = (cen, rad, o, {f.index for x in comp for f in x.link_faces})
        bm.free()
    lb, lr, lo_, faces = best
    lm = emis("Lure", (1.0, 0.55, 0.08), 1.0)  # hot yellow centre, deeper orange rim: reads as a glowing bulb
    nt = lm.node_tree
    em = [n for n in nt.nodes if n.bl_idname == "ShaderNodeEmission"][0]
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.45
    mx = nt.nodes.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    mx.inputs[6].default_value = (1.0, 0.78, 0.28, 1)
    mx.inputs[7].default_value = (1.0, 0.45, 0.05, 1)
    nt.links.new(lw.outputs["Facing"], mx.inputs["Factor"])
    nt.links.new(mx.outputs[2], em.inputs[0])
    st = nt.nodes.new("ShaderNodeMapRange")
    nt.links.new(lw.outputs["Facing"], st.inputs[0])
    st.inputs[3].default_value, st.inputs[4].default_value = 2.1, 1.0
    nt.links.new(st.outputs[0], em.inputs[1])
    lo_.data.materials.append(lm)
    for f in faces:
        lo_.data.polygons[f].material_index = len(lo_.data.materials) - 1
    point(lb + Vector((0, -0.6, 0)), 320, (1.0, 0.75, 0.32), 0.4)
    print("[thumbs] lure bulb", tuple(lb), lr, len(faces))
    raft((-1.5, 0.5, -0.15), -8, night=True)
    kid((0.5, 1.1, 0.42), 135, (1.0, 0.45, 0.05), "torch", style="spiky", mood="shout", look=(-35, 8), seed=1)
    kid((-2.4, 0.2, 0.42), 85, (0.1, 0.55, 0.95), "harpoon", style="pony", mood="focus", skin=(0.85, 0.6, 0.45),
        hair=(0.85, 0.55, 0.2), shorts=(0.85, 0.3, 0.5), shirt=(0.6, 0.95, 0.75), aim=(6.5, 8.5, 1.8), look=(35, 5), seed=3)
    point((-1.0, -2, 3), 60, (0.5, 0.65, 1.0), 2.0)
    point((6, 12, 6), 1500, (0.45, 0.65, 1.0), 3.0)  # cold moon rim on Glowjaw
    point((4.0, 3.0, 4.0), 800, (1.0, 0.6, 0.3), 1.0)  # torch fill on its face
    print("[thumbs] lure at", tuple(bp))
    cam = camera((-3.5, -9.5, 3.4), (1.2, 6, 2.2), 26)
    text("SURVIVE THE NIGHT", (0.0, -0.92), 0.32, cam, col=(0.75, 0.95, 1.0), col2=(0.3, 0.7, 1.0))
    return "thumb-2", dict(glow=0.55, sat=1.08, warm=(0.96, 1.0, 1.06))


def shot3():
    """Day: Big Yellow, the school-bus crab, bursts out of the water among half-sunk buses."""
    reset()
    render_setup(1920, 1080)
    world_grad([(0.0, (0.55, 0.78, 0.95)), (0.5, (0.75, 0.9, 1.0)), (0.6, (0.4, 0.68, 1.0)), (0.9, (0.12, 0.38, 0.9))], 1.1)
    sun((50, 0, -40), 4.5, (1.0, 0.95, 0.85), 2.0)
    ocean((0.0, 0.32, 0.38), 50, 0.7, 0.05, seed=5)
    by = UP + "bigyellow/BigYellow"
    fbx(by + ".fbx", pbr(by), 18, (0.5, 11, 0), (-10, 0, -35), by="max", jaw=0.5, base_z=-0.8)
    splash((0.5, 9.5, 0), 5.0, n=45)
    bus((-14, 22, 0), 35, (-12, 18, 0), 1.6)
    bus((15, 24, 0), -60, (8, -22, 0), 1.4)
    bus((-6, 38, 0), 80, (-15, 0, 0), 1.9)
    houses([("CornerShop", 8, (-28, 45, 0), 15), ("TwoStorey", 9, (26, 50, 0), -20), ("Bungalow", 6, (6, 55, 0), 0)])
    palms([(10, (-20, 30, 0), 30), (9, (21, 34, 0), 150), (11, (33, 40, 0), 80)])
    clouds([(-80, 300, 70, 14), (60, 320, 90, 18), (150, 280, 60, 12), (-170, 260, 55, 12)])
    cam = camera((-5.5, -11.5, 1.6), (0.5, 10, 4.6), 25)
    text("THE BUS IS ALIVE!", (0.0, 0.92), 0.32, cam)
    return "thumb-3", dict(glow=0.3, sat=1.12, warm=(1.02, 1.0, 0.97))


def shot_icon():
    """Icon: Iggy Rex's roaring head, big and bold on a bright sky."""
    reset()
    render_setup(512, 512)
    bpy.context.scene.render.resolution_percentage = 100 if Q == "final" else 50
    world_grad([(0.0, (0.3, 0.6, 1.0)), (0.5, (0.45, 0.75, 1.0)), (0.6, (0.2, 0.5, 1.0)), (0.9, (0.05, 0.25, 0.9))], 1.2)
    sun((55, 0, -30), 4.5, (1.0, 0.93, 0.8), 2.0)
    piv, ms = fbx(V2 + "iggy/IggyRex.fbx", pbr(V2 + "iggy/IggyRex"), 10, (0, 0, 0), (0, 0, 0), jaw=0.5)
    lo, hi = bbox(ms)
    t = Vector(((lo.x + hi.x) / 2, lo.y + (hi.y - lo.y) * 0.12, hi.z - (hi.z - lo.z) * 0.13))
    camera(t + Vector((-0.55, -1.0, -0.08)).normalized() * 4.6, t + Vector((-0.45, 0.25, -0.1)), 50)
    point(t + Vector((-2, -3, 1)), 300, (1.0, 0.9, 0.8), 1.5)
    return "icon", dict(glow=0.3, sat=1.12, warm=(1.02, 1.0, 0.97))


def shot_kids():
    """Test only (not delivered): the four crew kids in a row, close up."""
    reset()
    render_setup(1600, 900)
    bpy.context.scene.render.resolution_percentage = 60
    world_grad([(0.0, (0.55, 0.78, 0.95)), (0.5, (0.75, 0.9, 1.0)), (0.6, (0.4, 0.68, 1.0)), (0.9, (0.12, 0.38, 0.9))], 1.1)
    sun((50, 0, -40), 4.5, (1.0, 0.95, 0.85), 2.0)
    prim("plane", (0, 0, 0), (20, 20, 1), m=mat("Floor", (0.42, 0.3, 0.2), 0.7))
    for i, kw in enumerate(KIDS):
        kid((-2.1 + i * 1.4, 0, 0), kw.pop("rot0", 0), **kw)
    camera((0, -6.5, 1.3), (0, 0, 0.95), 40)
    return "kids", dict(glow=0.3, sat=1.1)


# the four crew kids of thumb-1 (rot: 0 faces the camera side; aim: Iggy)
CREW = [dict(rot=40, vest=(1.0, 0.45, 0.05), pose="point", style="spiky", mood="shout", look=(-10, 5), seed=1),
        dict(rot=200, vest=(0.95, 0.15, 0.15), pose="paddle", style="cap", mood="grin", skin=(0.45, 0.28, 0.17),
             hair=(0.05, 0.03, 0.02), seed=2),
        dict(rot=55, vest=(0.1, 0.55, 0.95), pose="rod", style="pony", mood="scared", skin=(0.85, 0.6, 0.45),
             hair=(0.85, 0.55, 0.2), look=(55, 12), seed=3, shorts=(0.85, 0.3, 0.5), shirt=(0.6, 0.95, 0.75)),
        dict(rot=205, vest=(0.2, 0.75, 0.3), pose="binocs", style="curly", mood="focus", skin=(0.62, 0.4, 0.25),
             hair=(0.08, 0.05, 0.03), seed=4, shirt=(1.0, 0.9, 0.3), shoes=(0.95, 0.3, 0.3), look=(0, 10))]

KIDS = [dict(vest=(1.0, 0.45, 0.05), pose="point", style="spiky", mood="shout", rot0=20, aim=(3, 10, 3), seed=1),
        dict(vest=(0.95, 0.15, 0.15), pose="paddle", style="cap", mood="grin", skin=(0.45, 0.28, 0.17), seed=2,
             hair=(0.05, 0.03, 0.02)),
        dict(vest=(0.1, 0.55, 0.95), pose="rod", style="pony", mood="scared", skin=(0.85, 0.6, 0.45), hair=(0.85, 0.55, 0.2),
             aim=(0, -10, 1), seed=3, shorts=(0.85, 0.3, 0.5), shirt=(0.6, 0.95, 0.75)),
        dict(vest=(0.2, 0.75, 0.3), pose="binocs", style="curly", mood="focus", skin=(0.62, 0.4, 0.25), hair=(0.08, 0.05, 0.03),
             seed=4, shirt=(1.0, 0.9, 0.3), shoes=(0.95, 0.3, 0.3))]


SH = {"1": shot1, "2": shot2, "3": shot3, "icon": shot_icon, "kids": shot_kids}
for k in SHOTS:
    name, kw = SH[k]()
    sfx = "" if Q == "final" else "-preview"
    before = os.path.join(OUT, name + "-before" + sfx + ".png")
    render(before)
    post(before, os.path.join(OUT, name + sfx + ".png"), **kw)
    print("[thumbs] done", name, flush=True)
