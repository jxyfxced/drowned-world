# storyboard: the Dock's "SUNNY BAY · WHAT REALLY HAPPENED" board, 4 press-photo stills (A-AI, a/story-board-2,
# 2026-12-13; the boss: "new photos for what happened in sunny bay based on new knowledge"). Headless Blender 5.3,
# Cycles. One scene per run (one render job at a time):
#   blender -b --factory-startup --python art/blender/scripts/real/storyboard.py -- <scene> <out.png> <uploads_dir> [size] [samples]
# scene = rig | flood | mimics | mom. Units are studs (a person ~5 tall, a storey ~11), Z up.
# Reuses the game's Blender models from <uploads_dir>: Palm/Oak (trees.py), Dolphin (dolphin.py), MimicChest (mimic.py).
# The press-photo grade (warm, high contrast, film grain) is done after the render by tools/storyboard_grade.py.
import bpy, math, sys, os, random
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
SCENE, OUT, UP = argv[0], argv[1], argv[2]
SIZE = int(argv[3]) if len(argv) > 3 else 1024
SAMPLES = int(argv[4]) if len(argv) > 4 else 96
TREES = os.path.join(UP, "real6", "v2", "trees")
DOL = os.path.join(UP, "real6", "v2", "dolphin")
MIM = os.path.join(UP, "real2")
rng = random.Random(14)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection


# ---------------------------------------------------------------- materials
def mat(name, col, rough=0.6, metal=0.0, emit=None, estr=0.0, grime=0.0, gscale=0.6, spec=0.5, alpha=None):
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (*col, 1)
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["Metallic"].default_value = metal
    bs.inputs["Specular IOR Level"].default_value = spec
    if emit:
        bs.inputs["Emission Color"].default_value = (*emit, 1)
        bs.inputs["Emission Strength"].default_value = estr
    if grime > 0:  # stains and weathering so nothing is a flat colour
        nz = nt.nodes.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = gscale
        nz.inputs["Detail"].default_value = 8
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = 0.35
        ramp.color_ramp.elements[0].color = (1 - grime, 1 - grime * 1.05, 1 - grime * 1.15, 1)
        ramp.color_ramp.elements[1].position = 0.7
        ramp.color_ramp.elements[1].color = (1, 1, 1, 1)
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1
        mix.inputs[6].default_value = (*col, 1)
        nt.links.new(nz.outputs["Fac"], ramp.inputs["Fac"])
        nt.links.new(ramp.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], bs.inputs["Base Color"])
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.15
        nt.links.new(nz.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bs.inputs["Normal"])
    return m


def tex_mat(name, color_png, normal_png=None, rough=0.6, alpha=False):
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    bs.inputs["Roughness"].default_value = rough
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(color_png, check_existing=True)
    nt.links.new(tx.outputs["Color"], bs.inputs["Base Color"])
    if alpha:
        nt.links.new(tx.outputs["Alpha"], bs.inputs["Alpha"])
    if normal_png and os.path.exists(normal_png):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = bpy.data.images.load(normal_png, check_existing=True)
        tn.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
    return m


def water_mat(name, col, glow=None, glow_at=(0, 0), glow_r=60.0, glow_str=0.0, rough=0.04, murk=None):
    """Sea water: dark, glossy, small ripples by bump; optional Hollow glow around a point (night)."""
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (*col, 1)
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["IOR"].default_value = 1.33
    bs.inputs["Specular IOR Level"].default_value = 0.6
    if murk:
        bs.inputs["Subsurface Weight"].default_value = 0.0
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 3.0
    nz.inputs["Detail"].default_value = 6
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (0.25, 0.25, 0.25)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], nz.inputs["Vector"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.25
    nt.links.new(nz.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bs.inputs["Normal"])
    if glow:
        # distance from glow_at in world XY -> 1 near, 0 far; streaky with noise
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        sub = nt.nodes.new("ShaderNodeVectorMath")
        sub.operation = "SUBTRACT"
        sub.inputs[1].default_value = (glow_at[0], glow_at[1], 0)
        nt.links.new(geo.outputs["Position"], sub.inputs[0])
        ln = nt.nodes.new("ShaderNodeVectorMath")
        ln.operation = "LENGTH"
        nt.links.new(sub.outputs[0], ln.inputs[0])
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = 0
        mr.inputs["From Max"].default_value = glow_r
        mr.inputs["To Min"].default_value = 1
        mr.inputs["To Max"].default_value = 0
        nt.links.new(ln.outputs["Value"], mr.inputs["Value"])
        nz2 = nt.nodes.new("ShaderNodeTexNoise")
        nz2.inputs["Scale"].default_value = 0.12
        nz2.inputs["Detail"].default_value = 6
        nt.links.new(geo.outputs["Position"], nz2.inputs["Vector"])
        pw3 = nt.nodes.new("ShaderNodeMath")  # patchy: only the bright swirls glow
        pw3.operation = "POWER"
        pw3.inputs[1].default_value = 4.0
        nt.links.new(nz2.outputs["Fac"], pw3.inputs[0])
        mul = nt.nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        nt.links.new(mr.outputs["Result"], mul.inputs[0])
        nt.links.new(pw3.outputs[0], mul.inputs[1])
        pw = nt.nodes.new("ShaderNodeMath")
        pw.operation = "MULTIPLY"
        pw.inputs[1].default_value = glow_str
        nt.links.new(mul.outputs[0], pw.inputs[0])
        bs.inputs["Emission Color"].default_value = (*glow, 1)
        nt.links.new(pw.outputs[0], bs.inputs["Emission Strength"])
    return m


# ---------------------------------------------------------------- geometry helpers
def link(o):
    COL.objects.link(o)
    return o


def box(name, loc, size, m, rot=(0, 0, 0), bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.transform(Matrix.Diagonal((size[0], size[1], size[2], 1)))
    o.data.materials.append(m)
    if bevel > 0:
        b = o.modifiers.new("b", "BEVEL")
        b.width = bevel
        b.segments = 2
    return o


def cyl(name, p0, p1, r, m, verts=16, r1=None):
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    if r1 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d.length, location=(p0 + p1) / 2)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r1, depth=d.length, location=(p0 + p1) / 2)
    o = bpy.context.active_object
    o.name = name
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    o.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    return o


def sphere(name, loc, r, m, scale=(1, 1, 1), seg=24):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=seg // 2, radius=r, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    o.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    return o


def text(name, body, loc, rot, size, m, extrude=0.02, align="CENTER"):
    cu = bpy.data.curves.new(name, "FONT")
    cu.body = body
    cu.size = size
    cu.extrude = extrude
    cu.align_x = align
    cu.align_y = "CENTER"
    try:
        cu.font = bpy.data.fonts.load("C:/Windows/Fonts/arialbd.ttf", check_existing=True)
    except Exception:
        pass
    o = link(bpy.data.objects.new(name, cu))
    o.location = loc
    o.rotation_euler = rot
    o.data.materials.append(m)
    return o


def ocean(name, m, size=300, z=0.0, scale=1.0, wave=1.0, chop=1.2, wind=12.0, res=14, seed=3, loc=(0, 0)):
    bpy.ops.mesh.primitive_plane_add(size=2, location=(loc[0], loc[1], z))
    o = bpy.context.active_object
    o.name = name
    md = o.modifiers.new("Ocean", "OCEAN")
    md.geometry_mode = "GENERATE"
    md.resolution = res
    md.spatial_size = int(size)
    md.size = scale
    md.wave_scale = wave
    md.choppiness = chop
    md.wind_velocity = wind
    md.random_seed = seed
    md.use_normals = True
    o.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    return o


def far_sea(m, z=-0.05):
    bpy.ops.mesh.primitive_plane_add(size=60000, location=(0, 0, z))
    o = bpy.context.active_object
    o.name = "FarSea"
    o.data.materials.append(m)
    return o


def point(name, loc, power, col=(1, 0.8, 0.55), radius=0.3):
    ld = bpy.data.lights.new(name, "POINT")
    ld.energy = power
    ld.color = col
    ld.shadow_soft_size = radius
    o = link(bpy.data.objects.new(name, ld))
    o.location = loc
    return o


def spot(name, loc, aim, power, col=(1, 0.85, 0.6), angle=50, radius=0.2):
    ld = bpy.data.lights.new(name, "SPOT")
    ld.energy = power
    ld.color = col
    ld.spot_size = math.radians(angle)
    ld.spot_blend = 0.4
    ld.shadow_soft_size = radius
    o = link(bpy.data.objects.new(name, ld))
    o.location = loc
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, -1)).rotation_difference((Vector(aim) - Vector(loc)).normalized())
    return o


def sun(name, elev, azim, power, col=(1, 0.95, 0.85), angle=1.0):
    ld = bpy.data.lights.new(name, "SUN")
    ld.energy = power
    ld.color = col
    ld.angle = math.radians(angle)
    o = link(bpy.data.objects.new(name, ld))
    o.rotation_euler = (math.radians(90 - elev), 0, math.radians(azim))
    return o


def world_sky(elev, azim, strength=1.0, dust=1.0, air=1.0, tint=None):
    w = bpy.data.worlds.new("W")
    sc.world = w
    nt = w.node_tree
    bg = nt.nodes["Background"]
    sky = nt.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = "NISHITA"
    except Exception:
        pass
    sky.sun_elevation = math.radians(elev)
    sky.sun_rotation = math.radians(azim)
    try:
        sky.air_density = air
        sky.dust_density = dust
    except Exception:
        pass
    if tint:
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1
        mix.inputs[7].default_value = (*tint, 1)
        nt.links.new(sky.outputs["Color"], mix.inputs[6])
        nt.links.new(mix.outputs[2], bg.inputs["Color"])
    else:
        nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = strength
    return w


def world_grad(top, horizon, strength=1.0, stars=0.0, clouds=None):
    """A simple vertical gradient sky (overcast day or night), with optional stars."""
    w = bpy.data.worlds.new("W")
    sc.world = w
    nt = w.node_tree
    bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.5
    ramp.color_ramp.elements[0].color = (*horizon, 1)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (*top, 1)
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    out = ramp.outputs["Color"]
    if clouds:  # (colour, amount): soft storm clouds, stretched flat like real cloud banks
        cm = nt.nodes.new("ShaderNodeMapping")
        cm.inputs["Scale"].default_value = (3.0, 3.0, 12.0)
        nt.links.new(tc.outputs["Generated"], cm.inputs["Vector"])
        cn = nt.nodes.new("ShaderNodeTexNoise")
        cn.inputs["Scale"].default_value = 2.5
        cn.inputs["Detail"].default_value = 12
        cn.inputs["Roughness"].default_value = 0.6
        nt.links.new(cm.outputs["Vector"], cn.inputs["Vector"])
        cr = nt.nodes.new("ShaderNodeValToRGB")
        cr.color_ramp.elements[0].position = 0.4
        cr.color_ramp.elements[1].position = 0.75
        nt.links.new(cn.outputs["Fac"], cr.inputs["Fac"])
        cmix = nt.nodes.new("ShaderNodeMix")
        cmix.data_type = "RGBA"
        cmul = nt.nodes.new("ShaderNodeMath")
        cmul.operation = "MULTIPLY"
        cmul.inputs[1].default_value = clouds[1]
        nt.links.new(cr.outputs["Color"], cmul.inputs[0])
        nt.links.new(cmul.outputs[0], cmix.inputs["Factor"])
        nt.links.new(out, cmix.inputs[6])
        cmix.inputs[7].default_value = (*clouds[0], 1)
        out = cmix.outputs[2]
    if stars > 0:
        vor = nt.nodes.new("ShaderNodeTexVoronoi")
        vor.inputs["Scale"].default_value = 400
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = 0.0
        mr.inputs["From Max"].default_value = 0.03
        mr.inputs["To Min"].default_value = stars
        mr.inputs["To Max"].default_value = 0
        nt.links.new(tc.outputs["Generated"], vor.inputs["Vector"])
        nt.links.new(vor.outputs["Distance"], mr.inputs["Value"])
        add = nt.nodes.new("ShaderNodeMix")
        add.data_type = "RGBA"
        add.blend_type = "ADD"
        add.inputs["Factor"].default_value = 1
        nt.links.new(out, add.inputs[6])
        nt.links.new(mr.outputs["Result"], add.inputs[7])
        out = add.outputs[2]
    nt.links.new(out, bg.inputs["Color"])
    bg.inputs["Strength"].default_value = strength
    return w


def mist(density, col=(0.5, 0.55, 0.6), anis=0.0, size=1600.0, center=(0, 0, 0)):
    """Air haze so far things fade like in a real photo: a big bounded volume box (a world volume would swallow the
    sky light, rays to the sky never leave it)."""
    m = bpy.data.materials.new("Mist")
    nt = m.node_tree
    nt.nodes.remove(nt.nodes["Principled BSDF"])
    vs = nt.nodes.new("ShaderNodeVolumePrincipled")
    vs.inputs["Color"].default_value = (*col, 1)
    vs.inputs["Density"].default_value = density
    vs.inputs["Anisotropy"].default_value = anis
    nt.links.new(vs.outputs[0], nt.nodes["Material Output"].inputs["Volume"])
    o = box("Mist", (center[0], center[1], center[2] + size / 4), (size, size, size / 2), m)
    o.visible_shadow = False
    return o


def camera(loc, look, lens=35, dof=None, fstop=4.0):
    cd = bpy.data.cameras.new("Cam")
    cd.lens = lens
    cd.sensor_width = 36
    cd.clip_end = 20000
    o = link(bpy.data.objects.new("Cam", cd))
    o.location = loc
    o.rotation_mode = "QUATERNION"
    d = (Vector(look) - Vector(loc)).normalized()
    o.rotation_quaternion = d.to_track_quat("-Z", "Y")
    if dof:
        cd.dof.use_dof = True
        cd.dof.focus_distance = dof
        cd.dof.aperture_fstop = fstop
    sc.camera = o
    return o


def import_fbx(path, color_png, normal_png=None, alpha=False, rough=0.6):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    m = tex_mat(os.path.basename(path), color_png, normal_png, rough=rough, alpha=alpha)
    meshes = []
    for o in new:
        if o.type == "MESH":
            o.data.materials.clear()
            o.data.materials.append(m)
            meshes.append(o)
    roots = [o for o in new if o.parent is None]
    return roots, meshes


_cache = {}


def tree(kind, loc, rot_z=0.0, scale=1.0, lean=(0, 0)):
    """A copy of the game's Blender palm / live oak (trees.py). Copies share the mesh data."""
    if kind not in _cache:
        roots, meshes = import_fbx(os.path.join(TREES, kind + ".fbx"), os.path.join(TREES, kind + "_Color.png"),
                                   os.path.join(TREES, kind + "_Normal.png"), alpha=True, rough=0.7)
        bpy.context.view_layer.update()
        _cache[kind] = [(o.data, o.matrix_world.copy()) for o in meshes]
        for o in meshes:
            o.hide_render = True
            o.hide_viewport = True
    holder = link(bpy.data.objects.new(kind + "Holder", None))
    holder.location = loc
    holder.rotation_euler = (lean[0], lean[1], rot_z)
    holder.scale = (scale, scale, scale)
    for data, mw in _cache[kind]:
        c = link(bpy.data.objects.new(kind, data))
        c.parent = holder
        c.matrix_parent_inverse.identity()
        c.matrix_basis = mw
    return holder


def lamp_post(x, y, ground, h=16, arm=(0, 2.5), m_pole=None, lit=False):
    m_pole = m_pole or mat("Pole", (0.32, 0.33, 0.33), rough=0.45, metal=0.6, grime=0.3)
    cyl("Pole", (x, y, ground), (x, y, ground + h), 0.22, m_pole, r1=0.15)
    ax, ay = arm
    cyl("Arm", (x, y, ground + h - 0.3), (x + ax, y + ay, ground + h + 0.4), 0.1, m_pole)
    hm = mat("LampHead", (0.25, 0.25, 0.25), rough=0.4, metal=0.5,
             emit=(1, 0.75, 0.45) if lit else None, estr=6 if lit else 0)
    box("Head", (x + ax, y + ay, ground + h + 0.25), (0.6, 1.6, 0.35), hm, bevel=0.08)


# ---------------------------------------------------------------- render setup
def render(out):
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    sc.cycles.max_bounces = 6
    sc.cycles.transparent_max_bounces = 16
    sc.render.resolution_x = SIZE
    sc.render.resolution_y = SIZE
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    try:
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)
    print("[storyboard] wrote", out, flush=True)


# ================================================================ scenes
def scene_rig():
    """1. Night, far out at sea: the Deepwell rig drilling, floodlights on, a faint blue-green glow in the water."""
    world_grad((0.004, 0.007, 0.018), (0.06, 0.075, 0.11), strength=1.0, stars=0.3, clouds=((0.012, 0.016, 0.026), 0.7))
    sun("Moon", 22, 160, 0.25, col=(0.7, 0.8, 1.0), angle=0.6)
    wm = water_mat("Sea", (0.004, 0.008, 0.012), glow=(0.05, 1.0, 0.75), glow_at=(0, -6), glow_r=48, glow_str=8.0)
    oc = ocean("Ocean", wm, size=500, scale=1.0, wave=1.6, chop=1.4, wind=16, res=16, loc=(0, -60))
    bpy.context.view_layer.update()
    ev = oc.evaluated_get(bpy.context.evaluated_depsgraph_get())
    print("[storyboard] ocean bounds", [tuple(round(c, 1) for c in ev.matrix_world @ Vector(b)) for b in (ev.bound_box[0], ev.bound_box[6])])
    far_sea(wm, z=-0.6)
    steel = mat("Steel", (0.42, 0.40, 0.36), rough=0.5, metal=0.7, grime=0.5, gscale=0.4)
    yel = mat("Yellow", (0.6, 0.4, 0.06), rough=0.6, metal=0.3, grime=0.7, gscale=0.9)
    red = mat("Red", (0.55, 0.08, 0.05), rough=0.55, grime=0.4)
    white = mat("White", (0.55, 0.55, 0.52), rough=0.5, grime=0.65, gscale=1.2)
    bulb = mat("Bulb", (1, 0.9, 0.7), emit=(1, 0.82, 0.55), estr=60)
    # legs and deck
    for lx in (-22, 22):
        for ly in (-16, 16):
            cyl("Leg", (lx, ly, -8), (lx * 0.92, ly * 0.92, 26), 2.6, yel, verts=24)
            for k in range(3):  # cross bracing
                z0 = 2 + k * 8
                cyl("Brace", (lx, ly, z0), (lx * 0.95, -ly, z0 + 7), 0.45, yel)
    box("Deck", (0, 0, 28), (52, 40, 3), steel, bevel=0.2)
    box("Deck2", (0, 0, 34), (46, 34, 1.2), steel, bevel=0.2)
    # modules (living quarters, pump houses)
    box("Quarters", (-14, -8, 40), (18, 16, 11), white, bevel=0.2)
    for i in range(4):
        for j in range(3):
            box("Win", (-14 + (i - 1.5) * 3.8, -16.05, 36.5 + j * 3.2), (1.8, 0.1, 1.1),
                mat("WinLit%d%d" % (i, j), (0.1, 0.1, 0.1), emit=(1, 0.8, 0.5), estr=rng.choice([0, 4, 6, 8])))
    box("Pumps", (14, 10, 38), (16, 12, 7), red, bevel=0.2)
    box("Helipad", (-16, 6, 46.2), (14, 14, 0.6), steel, bevel=0.1)
    # derrick: a tapering lattice tower
    base, top, h = 9.0, 2.2, 52.0
    z0 = 35
    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for cx, cy in corners:
        cyl("DLeg", (cx * base, cy * base + 4, z0), (cx * top, cy * top + 4, z0 + h), 0.35, yel)
    for k in range(9):
        t0, t1 = k / 9, (k + 1) / 9
        w0, w1 = base + (top - base) * t0, base + (top - base) * t1
        za, zb = z0 + h * t0, z0 + h * t1
        for a in range(4):
            c0, c1 = corners[a], corners[(a + 1) % 4]
            cyl("DRing", (c0[0] * w0, c0[1] * w0 + 4, za), (c1[0] * w0, c1[1] * w0 + 4, za), 0.18, yel, verts=8)
            cyl("DX", (c0[0] * w0, c0[1] * w0 + 4, za), (c1[0] * w1, c1[1] * w1 + 4, zb), 0.14, yel, verts=8)
    box("Crown", (0, 4, z0 + h + 1), (6, 6, 2.5), yel, bevel=0.1)
    cyl("DrillPipe", (0, 4, -10), (0, 4, z0 + h), 0.5, steel)
    # crane
    cyl("CraneMast", (18, -10, 34), (18, -10, 48), 1.0, yel)
    cyl("Boom", (18, -10, 47), (36, -26, 62), 0.6, yel)
    # flare boom with a flame
    cyl("FlareBoom", (24, 14, 34), (52, 30, 44), 0.6, steel)
    flm = mat("Flame", (1, 0.5, 0.1), emit=(1, 0.38, 0.05), estr=12)
    for k in range(5):
        sphere("Flame", (53 + k * 0.5, 31 + k * 0.3, 45.5 + k * 1.3), 1.6 - k * 0.25, flm, scale=(1, 1, 1.6))
    point("FlameL", (53, 31, 47), 60000, col=(1, 0.5, 0.15), radius=3)
    # floodlights: bulbs + lights aimed at the deck and down at the sea
    for p in [(-24, -18, 33), (24, -18, 33), (-24, 18, 33), (24, 18, 33), (0, -20, 47), (-6, 4, 70), (6, 4, 70)]:
        sphere("Flood", p, 0.6, bulb)
        spot("FloodS", (p[0] * 1.6, p[1] * 1.6 - 14, p[2] + 6), (p[0] * 0.3, p[1] * 0.3, p[2] + 6), 70000, angle=60, radius=1.0)
    for k in range(10):  # little deck lamps
        point("DeckL", (rng.uniform(-24, 24), rng.uniform(-18, 18), 31), 3000, radius=0.4)
        sphere("DeckB", (rng.uniform(-24, 24), -20.1, rng.uniform(29, 33)), 0.25, bulb)
    for k in range(6):
        sphere("Beacon", (0, 4, z0 + 8 + k * 8), 0.3, mat("RedB%d" % k, (1, 0, 0), emit=(1, 0.05, 0.02), estr=50))
    # the Hollow glow comes up round the drill pipe
    point("DerrickL", (0, -8, 64), 40000, col=(1, 0.85, 0.6), radius=2)
    point("DeckFill", (-10, -30, 38), 40000, col=(1, 0.8, 0.55), radius=4)
    sun("Rim", 10, 20, 0.35, col=(0.55, 0.7, 1.0), angle=2)  # cold moon rim from behind
    # details: railings, containers, lifeboats, pipes, antennas
    rail = mat("Rail", (0.75, 0.6, 0.15), rough=0.6, metal=0.4, grime=0.4)
    for y in (-20, 20):
        cyl("RailT", (-26, y, 31.2), (26, y, 31.2), 0.1, rail, verts=6)
        cyl("RailM", (-26, y, 30.4), (26, y, 30.4), 0.08, rail, verts=6)
        for k in range(27):
            cyl("RailP", (-26 + k * 2, y, 29.5), (-26 + k * 2, y, 31.2), 0.07, rail, verts=6)
    ccols = [(0.12, 0.25, 0.45), (0.5, 0.12, 0.06), (0.15, 0.32, 0.18), (0.6, 0.45, 0.1), (0.4, 0.4, 0.42)]
    for k in range(7):
        box("Container", (4 + (k % 4) * 5.2, -14 + (k // 4) * 3.4, 30.8 + (k // 4) * 0) , (4.8, 3.0, 2.6),
            mat("Cont%d" % k, ccols[k % 5], rough=0.6, metal=0.3, grime=0.6, gscale=1.5), bevel=0.05)
    lb = mat("Lifeboat", (0.95, 0.35, 0.05), rough=0.45, grime=0.3)
    for k in range(2):
        sphere("Lifeboat", (-6 + k * 9, -21.5, 33), 1.6, lb, scale=(2.6, 0.9, 0.9))
    pipe = mat("Pipe", (0.3, 0.3, 0.28), rough=0.5, metal=0.8, grime=0.5)
    for k in range(5):
        cyl("Pipe", (-24, -19 + k * 0.8, 29.6 + k * 0.3), (24, -19 + k * 0.8, 29.6 + k * 0.3), 0.3, pipe, verts=10)
    for k in range(3):
        cyl("Riser", (-20 + k * 4, -17.5, -6), (-20 + k * 4, -17.5, 29), 0.5, pipe, verts=10)
    cyl("Antenna", (-20, -12, 46), (-20, -12, 60), 0.15, steel, verts=6)
    cyl("Antenna2", (-8, -12, 46), (-8, -12, 54), 0.12, steel, verts=6)
    for k in range(9):  # extra bracing on the derrick, the other diagonal
        t0, t1 = k / 9, (k + 1) / 9
        w0, w1 = base + (top - base) * t0, base + (top - base) * t1
        za, zb = z0 + h * t0, z0 + h * t1
        for a in range(4):
            c0, c1 = corners[a], corners[(a + 1) % 4]
            cyl("DX2", (c1[0] * w0, c1[1] * w0 + 4, za), (c0[0] * w1, c0[1] * w1 + 4, zb), 0.12, yel, verts=8)
    mist(0.0004, col=(0.5, 0.55, 0.65), size=900)
    camera((-80, -200, 10), (5, 0, 34), lens=58)


def scene_flood():
    """2. March 14: grey storm sky, the sea up to the first floor of a Sunny Bay street, palms, live oaks, lamps."""
    world_grad((0.2, 0.22, 0.25), (0.6, 0.6, 0.6), strength=1.1, clouds=((0.12, 0.13, 0.15), 0.85))
    sun("Sun", 30, 140, 1.4, col=(1, 0.93, 0.82), angle=15)
    wm = water_mat("Flood", (0.07, 0.06, 0.04), rough=0.08)
    ocean("Ocean", wm, size=240, scale=1.0, wave=0.45, chop=1.4, wind=9, res=15, loc=(0, 60), z=0)
    far_sea(wm, z=-0.1)
    G = -8.0  # the old street level under the water
    rnd = random.Random(5)
    walls = [(0.85, 0.72, 0.55), (0.66, 0.8, 0.78), (0.9, 0.82, 0.62), (0.88, 0.62, 0.55), (0.82, 0.84, 0.82),
             (0.72, 0.78, 0.9)]
    roofm = [mat("RoofTile", (0.45, 0.2, 0.12), rough=0.8, grime=0.5, gscale=2.0),
             mat("RoofShingle", (0.25, 0.24, 0.23), rough=0.85, grime=0.4, gscale=2.0),
             mat("RoofMetal", (0.55, 0.56, 0.55), rough=0.4, metal=0.6, grime=0.4)]
    glass = mat("Glass", (0.03, 0.035, 0.04), rough=0.05, spec=0.8)
    trim = mat("Trim", (0.92, 0.9, 0.85), rough=0.5, grime=0.35)
    stain = mat("Stain", (0.32, 0.27, 0.2), rough=0.9, grime=0.5)
    for side in (-1, 1):
        y = 0.0
        k = 0
        while y < 330:
            w = rnd.uniform(26, 34)
            d = rnd.uniform(24, 30)
            floors = rnd.choice([1, 2, 2])
            hgt = 11 * floors
            x = side * (30 + d / 2 + rnd.uniform(0, 4))
            cy = y + w / 2
            wall = mat("Wall%d%d" % (side, k), walls[rnd.randrange(len(walls))], rough=0.85, grime=0.35, gscale=0.3)
            box("House", (x, cy, G + hgt / 2), (d, w, hgt), wall, bevel=0.15)
            # the flood line: a dirty band just above the water
            box("Stain", (x - side * (d / 2 + 0.02), cy, 0.6), (0.06, w * 0.98, 1.4), stain)
            # roof: a hip-ish block + overhang
            rm = roofm[rnd.randrange(3)]
            box("Eave", (x, cy, G + hgt + 0.3), (d + 2.4, w + 2.4, 0.6), trim, bevel=0.1)
            bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=1, radius2=0.25, depth=1,
                                            location=(x, cy, G + hgt + 0.6 + 3.2), rotation=(0, 0, math.radians(45)))
            r = bpy.context.active_object
            r.data.transform(Matrix.Diagonal((d / 1.35 + 1.4, w / 1.35 + 1.4, 6.4, 1)))
            r.rotation_euler = (0, 0, 0)
            r.data.materials.append(rm)
            # windows on the street side (upper floor above water, lower ones half under)
            for f in range(floors):
                zc = G + 5.8 + f * 11
                n = max(2, int(w // 9))
                for i in range(n):
                    yy = cy - w / 2 + (i + 0.5) * w / n
                    fx = x - side * (d / 2 + 0.05)
                    box("Win", (fx, yy, zc), (0.2, 4.0, 5.0), glass)
                    box("WinTrim", (fx - side * 0.05, yy, zc), (0.1, 4.8, 5.8), trim)
                    if rnd.random() < 0.35:  # storm shutters
                        box("Shutter", (fx - side * 0.25, yy - 2.6, zc), (0.12, 1.2, 5.4),
                            mat("Sh", (0.2, 0.35, 0.4), rough=0.7, grime=0.4))
            # a porch roof on posts on some
            if rnd.random() < 0.5:
                px = x - side * (d / 2 + 4)
                box("Porch", (px, cy, G + 10.5), (8.5, w * 0.7, 0.5), trim, bevel=0.05)
                for pp in (-1, 1):
                    cyl("Post", (px - side * 3.6, cy + pp * w * 0.3, G), (px - side * 3.6, cy + pp * w * 0.3, G + 10.5), 0.35, trim)
            # yard tree
            if rnd.random() < 0.55:
                tree("Palm", (side * 24, cy + rnd.uniform(-6, 6), G), rot_z=rnd.uniform(0, 6.28), scale=rnd.uniform(1.05, 1.3),
                     lean=(rnd.uniform(-0.08, 0.08), rnd.uniform(-0.08, 0.08)))
            elif rnd.random() < 0.6:
                tree("Oak", (side * 26, cy, G), rot_z=rnd.uniform(0, 6.28), scale=0.9)
            y += w + rnd.uniform(4, 12)
            k += 1
    # street lamps down both sides
    for i in range(7):
        for side in (-1, 1):
            lamp_post(side * 19, 18 + i * 44 + (side * 11), G, h=21, arm=(-side * 3.0, 0))
    # stop sign and a street sign sticking out of the water
    sp = mat("SignPole", (0.5, 0.5, 0.5), rough=0.4, metal=0.7, grime=0.3)
    cyl("StopPole", (14, 26, G), (14, 26, 6.5), 0.12, sp)
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=1.5, depth=0.1, location=(14, 25.95, 5.6),
                                        rotation=(math.radians(90), 0, math.radians(22.5)))
    so = bpy.context.active_object
    so.data.materials.append(mat("Stop", (0.6, 0.04, 0.03), rough=0.45, grime=0.25))
    text("StopT", "STOP", (14, 25.75, 5.6), (math.radians(90), 0, 0), 0.75, mat("StopW", (0.9, 0.9, 0.9), rough=0.5))
    cyl("StreetPole", (-15, 60, G), (-15, 60, 9), 0.12, sp)
    box("StreetSign", (-15, 60, 8.6), (6.5, 0.1, 1.2), mat("Green", (0.03, 0.25, 0.1), rough=0.5))
    text("PalmSt", "PALM ST", (-15, 59.93, 8.6), (math.radians(90), 0, 0), 0.8, mat("SignW", (0.95, 0.95, 0.95), rough=0.5),
         extrude=0.01)
    # a car roof and floating junk
    carm = mat("Car", (0.55, 0.06, 0.05), rough=0.25, metal=0.6)
    box("CarRoof", (7, 48, -0.2), (6.4, 9.0, 1.2), carm, bevel=0.9)
    box("CarGlass", (7, 44.2, -0.4), (6.0, 1.8, 0.9), glass, bevel=0.3)
    wood = mat("Plank", (0.42, 0.3, 0.18), rough=0.8, grime=0.5, gscale=3)
    for i in range(14):
        box("Plank", (rnd.uniform(-14, 14), rnd.uniform(8, 120), 0.1), (rnd.uniform(0.6, 1.2), rnd.uniform(4, 9), 0.35), wood,
            rot=(0, rnd.uniform(-0.1, 0.1), rnd.uniform(0, 3.14)))
    box("Cooler", (-6, 20, 0.4), (2.6, 1.6, 1.6), mat("Cooler", (0.1, 0.35, 0.7), rough=0.4), rot=(0.2, 0.1, 0.7), bevel=0.2)
    sphere("Ball", (4, 30, 0.3), 0.9, mat("Ball", (0.95, 0.85, 0.2), rough=0.4))
    mist(0.0014, col=(0.7, 0.72, 0.74), size=700)
    # near debris and a picket fence top along the right-hand yards
    fence = mat("Fence", (0.85, 0.84, 0.8), rough=0.6, grime=0.5, gscale=2)
    for k in range(40):
        box("Picket", (24.5, -10 + k * 1.4, 0.2), (0.25, 0.8, 1.6 + rng.uniform(-0.2, 0.2)), fence)
    box("FenceRail", (24.5, 18, 0.5), (0.2, 56, 0.35), fence)
    for i in range(8):
        box("NearPlank", (rnd.uniform(-6, 18), rnd.uniform(-4, 30), 0.12), (rnd.uniform(0.5, 1.0), rnd.uniform(3, 6), 0.3), wood,
            rot=(0, rnd.uniform(-0.1, 0.1), rnd.uniform(0, 3.14)))
    for i in range(3):  # a floating palm frond and a tyre near us
        box("Branch", (rnd.uniform(-2, 10), rnd.uniform(4, 16), 0.1), (0.3, rnd.uniform(5, 8), 0.2), wood, rot=(0, 0, rnd.uniform(0, 3.14)))
    bpy.ops.mesh.primitive_torus_add(major_radius=1.3, minor_radius=0.5, location=(4, 9, 0.15), rotation=(0.15, 0.1, 0))
    bpy.context.active_object.data.materials.append(mat("Tyre", (0.03, 0.03, 0.03), rough=0.7))
    camera((9, -12, 4.4), (-4, 80, 7.5), lens=27, dof=30, fstop=8)


def scene_mimics():
    """3. Night beside the raft: Hollow water glows blue-green; a floating crate opens its eyes, a chest bares teeth."""
    world_grad((0.006, 0.01, 0.02), (0.03, 0.045, 0.06), strength=1.0, stars=0.2)
    sun("Moon", 14, 30, 0.12, col=(0.7, 0.82, 1.0), angle=0.6)
    wm = water_mat("Sea", (0.004, 0.012, 0.012), glow=(0.05, 1.0, 0.72), glow_at=(0, 12), glow_r=36, glow_str=1.5)
    ocean("Ocean", wm, size=120, scale=1.0, wave=0.35, chop=1.2, wind=8, res=14, loc=(0, 30))
    far_sea(wm, z=-0.15)
    # the raft edge in the foreground with a lantern (mimics come to the light)
    wood = mat("RaftWood", (0.36, 0.25, 0.15), rough=0.75, grime=0.5, gscale=3)
    for i in range(6):
        cyl("Log", (-5 + i * 1.3, -8, 0.2), (-5 + i * 1.3 + rng.uniform(-0.2, 0.2), -0.6 + rng.uniform(-0.4, 0.4), 0.2), 0.6, wood, verts=14)
    rope = mat("Rope", (0.55, 0.45, 0.3), rough=0.9)
    cyl("RopeA", (-6, -1.2, 0.72), (3, -1.2, 0.72), 0.1, rope)
    lant = mat("LanternGlass", (1, 0.8, 0.5), emit=(1, 0.65, 0.3), estr=6)
    iron = mat("Iron", (0.08, 0.08, 0.08), rough=0.5, metal=0.8)
    cyl("Lantern", (2.2, -1.8, 0.75), (2.2, -1.8, 1.6), 0.28, lant)
    cyl("LanternBase", (2.2, -1.8, 0.7), (2.2, -1.8, 0.85), 0.36, iron)
    cyl("LanternTop", (2.2, -1.8, 1.6), (2.2, -1.8, 1.95), 0.36, iron, r1=0.08)
    point("LanternL", (2.2, -1.8, 1.2), 250, col=(1, 0.62, 0.3), radius=0.25)
    # a floating crate with eyes, low in the water (the classic mimic: "driftwood that moves")
    crate = mat("Crate", (0.5, 0.36, 0.2), rough=0.8, grime=0.6, gscale=2.5)
    plank = mat("CratePlank", (0.38, 0.26, 0.14), rough=0.8, grime=0.6, gscale=3)
    cx, cy, cz, S = 1.2, 8.5, 0.45, 3.2
    root = link(bpy.data.objects.new("Crate", None))
    root.location = (cx, cy, cz)
    root.rotation_euler = (0.1, -0.07, 0.55)
    parts = [box("CrateBox", (0, 0, 0), (S * 0.96, S * 0.96, S * 0.96), crate)]
    for ax in range(3):  # 12 edge planks
        for u in (-1, 1):
            for v in (-1, 1):
                size = [0.42, 0.42, 0.42]
                size[ax] = S
                pos = [0, 0, 0]
                o_ = [i for i in range(3) if i != ax]
                pos[o_[0]] = u * (S / 2 - 0.15)
                pos[o_[1]] = v * (S / 2 - 0.15)
                parts.append(box("Edge", pos, size, plank, bevel=0.04))
    for f in (-1, 1):  # a diagonal brace on two faces
        parts.append(box("Brace", (0, f * (S / 2 + 0.05), 0), (S * 1.25, 0.18, 0.38), plank, rot=(0, math.radians(45), 0)))
    # the lid lifts a crack; two slit-pupil eyes glow in the dark gap
    parts.append(box("Lid", (0, -0.25, S / 2 + 0.6), (S * 1.02, S * 1.02, 0.4), plank, rot=(math.radians(-14), 0, 0), bevel=0.04))
    gap = box("Gap", (0, -S / 2 + 0.05, S / 2 + 0.2), (S * 0.9, 0.05, 0.75), mat("Dark", (0.0, 0.0, 0.0), rough=1))
    parts.append(gap)
    eye = mat("Eye", (0.85, 1, 0.4), emit=(0.7, 1, 0.25), estr=14)
    pupil = mat("Pupil", (0, 0, 0), rough=0.3)
    for ex in (-0.6, 0.6):
        parts.append(sphere("Eye", (ex, -S / 2 - 0.02, S / 2 + 0.22), 0.26, eye, scale=(1.25, 0.5, 0.8)))
        parts.append(sphere("Pupil", (ex, -S / 2 - 0.13, S / 2 + 0.22), 0.1, pupil, scale=(0.45, 0.4, 2.2)))
    for o in parts:
        o.parent = root
    point("EyeGlow", (cx - 0.4, cy - 2.4, cz + 2.0), 15, col=(0.6, 1, 0.3), radius=0.3)
    spot("LanternOnCrate", (2.2, -1.8, 1.6), (cx, cy, cz + 1), 2600, col=(1, 0.62, 0.3), angle=40, radius=0.3)
    # a plank with eyes on the left, half under
    pl = box("PlankMimic", (-5.5, 12, 0.15), (1.2, 6.5, 0.45), plank, rot=(0, 0.05, 0.4), bevel=0.05)
    for ex in (-0.3, 0.3):
        sphere("PEye", (-5.5 + 1.25 * math.sin(-0.4) + ex, 12 - 3.0 * math.cos(0.4) + 0.2, 0.45), 0.18, eye, scale=(1.2, 0.6, 0.8))
    # more eyes far off in the dark water (more of them coming)
    for i in range(5):
        ex, ey = rng.uniform(-30, 30), rng.uniform(35, 70)
        sphere("FarEye", (ex, ey, 0.6), 0.35, eye)
        sphere("FarEye", (ex + 0.9, ey, 0.6), 0.35, eye)
        box("FarPlank", (ex + 0.45, ey + 0.8, 0.1), (3.5, 1.2, 0.5), crate, rot=(0, 0, rng.uniform(-0.3, 0.3)))
    # drowned town behind: roofs and a palm in silhouette
    roof = mat("DarkRoof", (0.06, 0.06, 0.065), rough=0.8, grime=0.3)
    for i in range(6):  # roofs of drowned houses, only the tops stick out
        x = -70 + i * 26 + rng.uniform(-4, 4)
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=1, radius2=0.2, depth=1, location=(x, 110 + rng.uniform(-10, 10), 2.2),
                                        rotation=(0, 0, math.radians(45) + rng.uniform(-0.2, 0.2)))
        r_ = bpy.context.active_object
        r_.data.transform(Matrix.Diagonal((12, 10, 6, 1)))
        r_.data.materials.append(roof)
    tree("Palm", (-26, 95, -6), rot_z=1.2, scale=1.2)
    tree("Palm", (40, 120, -6), rot_z=2.2, scale=1.1)
    mist(0.0015, col=(0.4, 0.5, 0.55), size=400)
    camera((-1.2, -5.5, 3.2), (0.5, 14, 1.2), lens=32, dof=15, fstop=5.6)


def scene_mom():
    """4. Dawn: the lifeguards' orange rescue boat takes Mom and your brother east, past the water tower."""
    world_sky(4, 0, strength=0.14, dust=2.0, air=1.4)  # sun low in the east (looking -Y ... see camera)
    sun("Sun", 4, 180, 3.5, col=(1, 0.72, 0.45), angle=1.2)  # from ahead: the people are backlit
    wm = water_mat("Sea", (0.02, 0.035, 0.04), rough=0.05)
    ocean("Ocean", wm, size=300, scale=1.0, wave=0.6, chop=1.2, wind=10, res=15, loc=(0, 0))
    far_sea(wm, z=-0.2)
    # rescue boat (RIB): orange tubes, grey deck, console
    orange = mat("RescueOrange", (0.95, 0.32, 0.05), rough=0.45, grime=0.25)
    grey = mat("Deck", (0.3, 0.3, 0.3), rough=0.7, grime=0.3)
    bx, by = 0, 60  # the boat; it sails away (+Y, toward the sun)
    for s in (-1, 1):
        cyl("Tube", (bx + s * 2.6, by - 6, 0.9), (bx + s * 2.6, by + 6, 0.9), 1.0, orange, verts=24)
        sphere("TubeEnd", (bx + s * 2.6, by - 6, 0.9), 1.0, orange)
    sphere("Bow", (bx, by + 6.5, 1.0), 2.6, orange, scale=(1.4, 1.2, 0.45))
    box("Hull", (bx, by, 0.6), (5.2, 12.5, 1.2), grey, bevel=0.2)
    box("Console", (bx, by + 1.5, 2.4), (2.4, 1.8, 2.0), mat("Console", (0.85, 0.85, 0.82), rough=0.5), bevel=0.15)
    cyl("Arch1", (bx - 2.2, by - 3.5, 1.2), (bx - 1.8, by - 4.2, 6.2), 0.12, mat("Alu", (0.8, 0.8, 0.8), rough=0.3, metal=1))
    cyl("Arch2", (bx + 2.2, by - 3.5, 1.2), (bx + 1.8, by - 4.2, 6.2), 0.12, mat("Alu2", (0.8, 0.8, 0.8), rough=0.3, metal=1))
    cyl("ArchTop", (bx - 1.8, by - 4.2, 6.2), (bx + 1.8, by - 4.2, 6.2), 0.12, mat("Alu3", (0.8, 0.8, 0.8), rough=0.3, metal=1))
    text("Rescue", "RESCUE", (bx - 3.62, by - 1.0, 1.1), (math.radians(90), 0, math.radians(-90)), 1.1,
         mat("RescueW", (0.95, 0.95, 0.95), rough=0.5), extrude=0.02)
    # people seen from behind: a lifeguard driving, Mom holding your little brother
    def person(px, py, h, shirt, hair, sit=False, arm_on=None):
        legs = mat("Pants%d" % px, (0.08, 0.09, 0.12), rough=0.8)
        skin = mat("Skin%d" % px, (0.55, 0.38, 0.28), rough=0.6)
        z0 = 1.2
        hip = z0 + h * 0.45
        cyl("Legs", (px, py, z0), (px, py, hip), h * 0.09, legs)
        cyl("Torso", (px, py, hip - 0.1), (px, py, z0 + h * 0.8), h * 0.12, shirt, r1=h * 0.13)
        sphere("Head", (px, py, z0 + h * 0.9), h * 0.075, skin, scale=(1, 1, 1.15))
        sphere("Hair", (px, py + 0.05, z0 + h * 0.92), h * 0.08, hair, scale=(1.05, 1.05, 1.05))
        for s in (-1, 1):
            cyl("Arm", (px + s * h * 0.13, py, z0 + h * 0.78), (px + s * h * 0.17, py + 0.2, z0 + h * 0.5), h * 0.04, shirt)
    person(bx + 0.4, by + 0.2, 6.2, mat("LifeguardRed", (0.7, 0.06, 0.05), rough=0.7), mat("HairD", (0.05, 0.04, 0.03), rough=0.6))
    person(bx - 1.3, by - 2.4, 5.6, mat("MomTop", (0.2, 0.45, 0.6), rough=0.75), mat("HairM", (0.25, 0.14, 0.07), rough=0.55))
    person(bx - 0.2, by - 2.9, 3.6, mat("KidTop", (0.85, 0.75, 0.2), rough=0.75), mat("HairK", (0.2, 0.12, 0.06), rough=0.6))
    # wake behind the boat: a V of foam on the water (noise-cut white, no hard edges)
    fm = bpy.data.materials.new("Foam")
    nt = fm.node_tree
    bs = nt.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (0.9, 0.92, 0.9, 1)
    bs.inputs["Roughness"].default_value = 0.6
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 1.4
    nz.inputs["Detail"].default_value = 10
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.5
    ramp.color_ramp.elements[1].position = 0.62
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["UV"], sep.inputs[0])
    edge = nt.nodes.new("ShaderNodeMapRange")  # fade at the strip's sides and its far end
    edge.inputs["From Min"].default_value = 0.0
    edge.inputs["From Max"].default_value = 0.5
    nt.links.new(sep.outputs["X"], edge.inputs["Value"])
    m1 = nt.nodes.new("ShaderNodeMath")
    m1.operation = "MULTIPLY"
    nt.links.new(nz.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], m1.inputs[0])
    tri = nt.nodes.new("ShaderNodeMath")
    tri.operation = "PINGPONG"
    tri.inputs[1].default_value = 0.5
    nt.links.new(sep.outputs["X"], tri.inputs[0])
    tri2 = nt.nodes.new("ShaderNodeMath")
    tri2.operation = "MULTIPLY"
    tri2.inputs[1].default_value = 2.0
    nt.links.new(tri.outputs[0], tri2.inputs[0])
    nt.links.new(tri2.outputs[0], m1.inputs[1])
    m2 = nt.nodes.new("ShaderNodeMath")
    m2.operation = "MULTIPLY"
    nt.links.new(m1.outputs[0], m2.inputs[0])
    nt.links.new(sep.outputs["Y"], m2.inputs[1])
    nt.links.new(m2.outputs[0], bs.inputs["Alpha"])
    def strip(p0, p1, w0, w1):
        p0, p1 = Vector(p0), Vector(p1)
        d = (p1 - p0).normalized()
        n = Vector((-d.y, d.x, 0))
        me = bpy.data.meshes.new("Wake")
        verts = [p0 - n * w0 / 2, p0 + n * w0 / 2, p1 + n * w1 / 2, p1 - n * w1 / 2]
        me.from_pydata(verts, [], [(0, 1, 2, 3)])
        uv = me.uv_layers.new()
        for li, (u, v) in enumerate([(0, 1), (1, 1), (1, 0), (0, 0)]):
            uv.data[li].uv = (u, v)
        o = link(bpy.data.objects.new("Wake", me))
        o.data.materials.append(fm)
        sd = o.modifiers.new("s", "SUBSURF")
        return o
    for sgn in (-1, 1):
        strip((bx + sgn * 2.6, by - 5, 0.7), (bx + sgn * 12, by - 40, 0.5), 2.5, 7)
    strip((bx, by - 6, 0.75), (bx, by - 38, 0.5), 4.5, 9)
    # the water tower to the left, legs in the water, "SUNNY BAY" tank
    tw = mat("TowerWhite", (0.78, 0.8, 0.8), rough=0.5, metal=0.3, grime=0.55, gscale=0.8)
    tx, ty = -70, 150
    for a in range(4):
        ang = a * math.pi / 2 + math.pi / 4
        cyl("TLeg", (tx + math.cos(ang) * 14, ty + math.sin(ang) * 14, -10), (tx + math.cos(ang) * 8, ty + math.sin(ang) * 8, 50), 0.9, tw)
    for k in range(3):
        z = 8 + k * 14
        for a in range(4):
            a0, a1 = a * math.pi / 2 + math.pi / 4, (a + 1) * math.pi / 2 + math.pi / 4
            r0 = 14 - (z + 10) / 60 * 6
            cyl("TBrace", (tx + math.cos(a0) * r0, ty + math.sin(a0) * r0, z), (tx + math.cos(a1) * r0, ty + math.sin(a1) * r0, z), 0.3, tw)
    cyl("Tank", (tx, ty, 50), (tx, ty, 66), 13, tw, verts=48)
    cyl("TankRoof", (tx, ty, 66), (tx, ty, 72), 13.4, tw, verts=48, r1=1.0)
    cyl("TankBottom", (tx, ty, 46), (tx, ty, 50), 4, tw, verts=32, r1=13)
    ang = math.atan2(-ty, -tx)  # face the camera side
    text("TowerSign", "SUNNY BAY", (tx + math.cos(ang) * 13.15, ty + math.sin(ang) * 13.15, 58),
         (math.radians(90), 0, ang + math.pi / 2), 3.6, mat("TowerBlue", (0.05, 0.25, 0.55), rough=0.5), extrude=0.05)
    # drowned palms and a roof poking out
    tree("Palm", (-34, 110, -8), rot_z=0.5, scale=1.25, lean=(0.08, 0.0))
    tree("Palm", (-48, 96, -8), rot_z=2.0, scale=1.1)
    tree("Palm", (58, 170, -8), rot_z=1.0, scale=1.3)
    # dolphins leaping beside the boat (the bay's pod goes with them)
    if os.path.exists(os.path.join(DOL, "Dolphin.fbx")):
        roots, meshes = import_fbx(os.path.join(DOL, "Dolphin.fbx"), os.path.join(DOL, "Dolphin_Color.png"),
                                   os.path.join(DOL, "Dolphin_Normal.png"), rough=0.35)
        bpy.context.view_layer.update()
        for o in roots + meshes:
            bb = [o.matrix_world @ Vector(b) for b in o.bound_box]
            print("[storyboard] dolphin", o.name, o.type, tuple(round(a, 2) for a in o.rotation_euler), tuple(round(a, 3) for a in o.scale),
                  [round(min(b[i] for b in bb), 2) for i in range(3)], [round(max(b[i] for b in bb), 2) for i in range(3)])
        piv = link(bpy.data.objects.new("DolphinPivot", None))
        for r in roots:
            r.parent = piv
        # nose up, leaping across and away from us beside the boat (the model faces -Y)
        piv.matrix_world = (Matrix.Translation((9, 58, -0.6)) @ Matrix.Rotation(math.radians(125), 4, "Z")
                            @ Matrix.Rotation(math.radians(-32), 4, "X") @ Matrix.Scale(1.15, 4))
    # far away under the sun: the Last City's towers and seawall, faint in the haze
    city = mat("City", (0.32, 0.27, 0.25), rough=0.7)
    xs = [-260, -215, -190, -150, -95, -70, -20, 40, 75, 130, 170, 230]
    for k, x in enumerate(xs):  # a skyline, not a fence: towers of mixed width and height in two rows
        hgt = [140, 90, 210, 120, 260, 160, 100, 190, 300, 130, 170, 110][k]
        wdt = [40, 30, 50, 34, 46, 60, 36, 44, 52, 38, 48, 30][k]
        box("Tower", (x * 1.3 - 60, 2300 + (k % 2) * 120, hgt * 0.3 - 1), (wdt, 40, hgt * 0.6), city)
    box("Seawall", (0, 2200, 6), (900, 10, 14), city)
    mist(0.0005, col=(1.0, 0.85, 0.7), anis=0.0, size=5200)
    camera((7, 12, 6.5), (-10, 120, 12), lens=40)


SCENES = {"rig": scene_rig, "flood": scene_flood, "mimics": scene_mimics, "mom": scene_mom}
SCENES[SCENE]()
bpy.context.view_layer.update()
cam = sc.camera.matrix_world.translation
for o in sc.objects:
    if o.type == "MESH" and not o.hide_render:
        bb = [o.matrix_world @ Vector(b) for b in o.bound_box]
        lo = Vector((min(b.x for b in bb), min(b.y for b in bb), min(b.z for b in bb)))
        hi = Vector((max(b.x for b in bb), max(b.y for b in bb), max(b.z for b in bb)))
        if all(lo[i] <= cam[i] <= hi[i] for i in range(3)):
            print("[storyboard] camera inside bounds of", o.name, tuple(lo), tuple(hi))
if os.environ.get("NOMIST"):
    sc.world.node_tree.links.clear() if False else None
    for l in list(sc.world.node_tree.links):
        if l.to_socket.name == "Volume":
            sc.world.node_tree.links.remove(l)
render(OUT)
