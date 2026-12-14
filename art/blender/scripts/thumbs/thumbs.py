# Game thumbnails + icon for "100 Days in Sunny Bay" (A-AI, a/thumbs-2, 2026-12-14). Headless Blender 5.3, Cycles.
#   blender -b --factory-startup --python art/blender/scripts/thumbs/thumbs.py -- <out_dir> <shots> <quality>
#   shots: comma list of 1,2,3,icon   quality: preview | final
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


def person(loc, rot, vest, skin=(0.75, 0.5, 0.35), h=1.6, torch=False, arm=0.0, hair=(0.12, 0.07, 0.04)):
    """A simple crew kid: life vest, shorts, round head; torch=True holds a burning torch up high."""
    piv = link(bpy.data.objects.new("Kid", None))
    s = h / 1.6
    sk = mat("Skin", skin, 0.5)
    parts = [prim("cylinder", (x, 0, 0.35), (0.08, 0.08, 0.35), m=sk, vertices=10) for x in (-0.1, 0.1)]
    parts.append(prim("cylinder", (0, 0, 0.75), (0.2, 0.15, 0.12), m=mat("Shorts", (0.15, 0.25, 0.5), 0.8), vertices=14))
    t = prim("uv_sphere", (0, 0, 1.0), (0.22, 0.17, 0.27), m=mat("Vest", vest, 0.45))
    parts.append(t)
    parts.append(prim("uv_sphere", (0, 0, 1.42), (0.16, 0.16, 0.17), m=sk))
    parts.append(prim("uv_sphere", (0, 0.03, 1.5), (0.17, 0.17, 0.11), m=mat("Hair", hair, 0.7)))
    parts.append(prim("cylinder", (-0.27, 0, 0.98), (0.055, 0.055, 0.28), (0, math.radians(-8), 0), sk, vertices=8))
    S = Vector((0.27, 0, 1.22))  # right shoulder
    if torch:
        H = Vector((0.46, -0.1, 1.66))  # fist raised up and out
    elif arm:
        H = S + Vector((math.sin(math.radians(arm)) * 0.5, 0, -math.cos(math.radians(arm)) * 0.5))
    else:
        H = Vector((0.3, 0, 0.72))
    parts.append(cyl_between(S, H, 0.055, sk))
    parts.append(prim("uv_sphere", H, (0.075, 0.075, 0.075), m=sk))  # the fist
    if torch:
        d = Vector((0.28, -0.08, 1.0)).normalized()  # the stick follows the raised forearm, leaning out
        parts.append(cyl_between(H - d * 0.16, H + d * 0.42, 0.035, wood()))
        f = prim("ico_sphere", H + d * 0.52, (0.12, 0.12, 0.22), m=emis("Flame", (1.0, 0.45, 0.08), 40), subdivisions=2)
        parts.append(f)
        parts.append(point(H + d * 0.6 + Vector((0, -0.2, 0)), 180, (1.0, 0.55, 0.2), 0.15))
    for p in parts:
        smooth(p) if p.type == "MESH" else None
        p.parent = piv
    piv.scale = (s, s, s)
    piv.location = loc
    piv.rotation_euler.z = math.radians(rot)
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
    fm = mat("Foam", (0.95, 0.98, 1.0), 0.3, emit=(0.9, 0.95, 1.0), strength=0.25)
    for i in range(n):
        a = R.uniform(0, math.tau)
        rr = r * R.uniform(0.8, 1.25)
        hz = R.uniform(0, 1) ** 1.6
        p = Vector((c[0] + math.cos(a) * rr * (1 + hz * 0.6), c[1] + math.sin(a) * rr * (1 + hz * 0.6), c[2] + hz * r * 1.4))
        s = R.uniform(0.07, 0.3) * (1 - hz * 0.6)
        o = prim("ico_sphere", p, (s, s, s * 2.6), m=fm, subdivisions=2)
        smooth(o)
    for k in range(1):
        prim("torus", (c[0], c[1], c[2] + 0.05), (1, 1, 0.35), m=fm, major_radius=r * (1.1 + k * 0.4),
             minor_radius=0.35 - k * 0.12)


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
    for x, y, r, v, arm in [(-4.6, -2.6, 15, (1.0, 0.45, 0.05), 0), (-3.2, -1.0, 25, (0.95, 0.15, 0.15), 120),
                            (-1.4, -2.8, 5, (0.1, 0.55, 0.95), 0), (-2.2, -0.2, 40, (0.2, 0.75, 0.3), 110)]:
        person((x, y, 0.42), r + 180, v, arm=arm)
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
    prim("uv_sphere", bp, (0.32, 0.32, 0.36), m=emis("Lure", (1.0, 0.82, 0.35), 60))
    point(bp + Vector((0, -0.4, 0)), 900, (1.0, 0.78, 0.35), 0.3)
    raft((-1.5, 0.5, -0.15), -8, night=True)
    person((0.5, 1.1, 0.42), 135, (1.0, 0.45, 0.05), torch=True, arm=150)
    person((-2.4, 0.2, 0.42), 150, (0.1, 0.55, 0.95))
    point((-1.0, -2, 3), 60, (0.5, 0.65, 1.0), 2.0)
    point((6, 12, 6), 1500, (0.45, 0.65, 1.0), 3.0)  # cold moon rim on Glowjaw
    point((4.0, 3.0, 4.0), 800, (1.0, 0.6, 0.3), 1.0)  # torch fill on its face
    print("[thumbs] lure at", tuple(bp))
    cam = camera((-3.5, -9.5, 3.4), (1.2, 6, 2.2), 26)
    text("SURVIVE THE NIGHT", (0.0, -0.92), 0.32, cam, col=(0.75, 0.95, 1.0), col2=(0.3, 0.7, 1.0))
    return "thumb-2", dict(glow=0.8, sat=1.08, warm=(0.96, 1.0, 1.06))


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


SH = {"1": shot1, "2": shot2, "3": shot3, "icon": shot_icon}
for k in SHOTS:
    name, kw = SH[k]()
    sfx = "" if Q == "final" else "-preview"
    before = os.path.join(OUT, name + "-before" + sfx + ".png")
    render(before)
    post(before, os.path.join(OUT, name + sfx + ".png"), **kw)
    print("[thumbs] done", name, flush=True)
