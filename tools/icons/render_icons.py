# Renders the game's UI icons (A-AI 2026-12-09; brother A: "you still have plain UI with emoji ... look at other games
# and see the correct method"). Hits use rendered 3D item pictures with a dark outline and soft light, not emoji.
# Run:  blender -b -P tools/icons/render_icons.py -- <out_dir>
# Each icon: simple stylized-real model (bevelled primitives), inverted-hull dark outline, 3-point light, EEVEE,
# 256x256 transparent PNG.
# WARNING (2026-12-09): Roblox auto-moderation reads round pink/skin-coloured blobs as body parts. The heart (two pink
# spheres) got a "sexual content" strike on the account. Look at every render before uploading; no round pink shapes. Upload with Studio MCP upload_image, ids go in src/shared/Icons.luau.
import bpy, math, sys, os
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.join(os.path.dirname(__file__), "out")
os.makedirs(OUT, exist_ok=True)
ONLY = sys.argv[sys.argv.index("--") + 2:] if "--" in sys.argv else []

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = sc.render.resolution_y = 256
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.render.use_freestyle = True  # the dark outline every hit icon has
    sc.render.line_thickness_mode = "ABSOLUTE"; sc.render.line_thickness = 2.6
    ls = sc.view_layers[0].freestyle_settings.linesets
    if len(ls) == 0: ls.new("Lines")
    if ls[0].linestyle is None: ls[0].linestyle = bpy.data.linestyles.new("Ink")
    ls[0].linestyle.color = (0.05, 0.04, 0.06)
    ls[0].select_by_visibility = True; ls[0].select_silhouette = True; ls[0].select_border = True; ls[0].select_crease = False
    world = bpy.data.worlds.new("W"); sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]; bg.inputs[0].default_value = (0.55, 0.6, 0.68, 1); bg.inputs[1].default_value = 0.35
    cam = bpy.data.cameras.new("C"); cam.type = "ORTHO"; cam.ortho_scale = 2.6
    co = bpy.data.objects.new("Cam", cam); sc.collection.objects.link(co); sc.camera = co
    co.location = (2.2, -2.6, 2.0); look(co, (0, 0, 0))
    for name, loc, energy, size in (("Key", (3, -2, 4), 260, 2), ("Fill", (-3, -2, 1.5), 70, 3), ("Rim", (0, 3, 3), 200, 1.5)):
        l = bpy.data.lights.new(name, "AREA"); l.energy = energy; l.size = size
        o = bpy.data.objects.new(name, l); sc.collection.objects.link(o); o.location = loc; look(o, (0, 0, 0))

def look(obj, target):
    d = Vector(target) - obj.location
    obj.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()

MATS = {}
def mat(name, rgb, rough=0.55, metal=0.0, emit=None):
    key = (name, rgb, rough, metal)
    if key in MATS: return MATS[key]
    m = bpy.data.materials.new(name); m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*[c / 255 for c in rgb], 1)
    p.inputs["Roughness"].default_value = rough; p.inputs["Metallic"].default_value = metal
    if emit:
        p.inputs["Emission Color"].default_value = (*[c / 255 for c in emit], 1); p.inputs["Emission Strength"].default_value = 1.5
    MATS[key] = m; return m

def outline_mat():
    m = bpy.data.materials.new("Outline"); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission")
    em.inputs[0].default_value = (0.06, 0.05, 0.07, 1); nt.links.new(em.outputs[0], out.inputs[0])
    m.use_backface_culling = True
    return m

def finish(obj, m, bevel=0.04, outline=0.035, smooth=True):
    obj.data.materials.append(m)
    if bevel:
        b = obj.modifiers.new("Bevel", "BEVEL"); b.width = bevel; b.segments = 3
    if smooth:
        for poly in obj.data.polygons: poly.use_smooth = True
    return obj  # outline = Freestyle (reset())

def cube(size, loc, m, rot=(0, 0, 0), **k):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.object; o.scale = size; bpy.ops.object.transform_apply(scale=True)
    return finish(o, m, **k)

def cyl(r, depth, loc, m, rot=(0, 0, 0), verts=32, **k):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, location=loc, rotation=rot, vertices=verts)
    return finish(bpy.context.object, m, **k)

def sphere(r, loc, m, scale=(1, 1, 1), **k):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=32, ring_count=16)
    o = bpy.context.object; o.scale = scale; bpy.ops.object.transform_apply(scale=True)
    k.setdefault("bevel", 0)
    return finish(o, m, **k)

def torus(R, r, loc, m, rot=(0, 0, 0), **k):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot, major_segments=48, minor_segments=16)
    k.setdefault("bevel", 0)
    return finish(bpy.context.object, m, **k)

def cone(r1, r2, depth, loc, m, rot=(0, 0, 0), **k):
    bpy.ops.mesh.primitive_cone_add(radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot, vertices=32)
    return finish(bpy.context.object, m, **k)

WOOD = (150, 98, 58); WOOD_D = (110, 70, 40); ROPE = (196, 160, 104); STEEL = (150, 156, 164)
R = math.radians

def plank():
    for i, y in enumerate((-0.38, 0, 0.38)):
        cube((2.0, 0.34, 0.12), (0, y, 0.0 + i * 0.13), mat("Wood" + str(i), (158 - i * 12, 104 - i * 8, 62)), rot=(0, 0, R(8 * (i - 1))))
def rope():
    for i in range(4):
        torus(0.62, 0.11, (0, 0, -0.3 + i * 0.2), mat("Rope", ROPE, 0.8))
def scrap():
    g = cyl(0.75, 0.25, (0, 0, 0), mat("Steel", STEEL, 0.35, 0.9))
    for i in range(8):
        a = i * math.pi / 4
        cube((0.3, 0.26, 0.25), (math.cos(a) * 0.85, math.sin(a) * 0.85, 0), mat("Steel", STEEL, 0.35, 0.9), rot=(0, 0, a))
    cyl(0.28, 0.3, (0, 0, 0.02), mat("Hole", (60, 64, 70), 0.6, 0.6))
def plastic():
    cyl(0.42, 1.3, (0, 0, -0.1), mat("Bottle", (90, 170, 220), 0.15), bevel=0.15)
    cone(0.42, 0.16, 0.45, (0, 0, 0.77), mat("Bottle", (90, 170, 220), 0.15))
    cyl(0.18, 0.2, (0, 0, 1.05), mat("Cap", (230, 70, 60), 0.4))
    cyl(0.43, 0.45, (0, 0, -0.1), mat("Label", (240, 240, 235), 0.6), bevel=0.0, outline=0)
def fish():
    sphere(0.75, (0.25, 0, 0), mat("Fish", (232, 132, 52), 0.35), scale=(1.3, 0.45, 0.75))
    cone(0.5, 0.0, 0.6, (-0.95, 0, 0), mat("Fin", (205, 100, 35), 0.4), rot=(0, R(-90), 0), bevel=0)
    cone(0.25, 0.0, 0.35, (0.2, 0, 0.62), mat("Fin", (205, 100, 35), 0.4), bevel=0)
    sphere(0.13, (0.95, -0.28, 0.15), mat("Eye", (250, 250, 250), 0.2))
    sphere(0.07, (1.0, -0.36, 0.16), mat("Pupil", (20, 20, 20), 0.2))
def backpack():
    cube((1.2, 0.7, 1.5), (0, 0, 0), mat("Pack", (200, 90, 60), 0.7), bevel=0.2)
    cube((0.95, 0.25, 0.7), (0, -0.45, -0.25), mat("Pocket", (175, 75, 50), 0.7), bevel=0.12)
    torus(0.28, 0.06, (0, 0, 0.85), mat("Strap", (70, 50, 40), 0.7), rot=(R(90), 0, 0))
def hammer():
    cyl(0.1, 1.9, (0, 0, -0.2), mat("Handle", WOOD, 0.6), bevel=0.02)
    cube((1.0, 0.35, 0.35), (0, 0, 0.8), mat("Steel", STEEL, 0.3, 0.9), bevel=0.06)
def book():
    cube((1.3, 1.6, 0.35), (0, 0, 0), mat("Cover", (40, 110, 170), 0.6), bevel=0.06)
    cube((1.18, 1.5, 0.28), (0.06, 0, 0), mat("Pages", (245, 236, 210), 0.8), bevel=0.02, outline=0)
    cube((0.12, 1.62, 0.37), (-0.62, 0, 0), mat("Spine", (30, 85, 135), 0.6), bevel=0.03)
def bottle():
    cyl(0.4, 1.2, (0, 0, -0.1), mat("Glass", (120, 190, 150), 0.1), bevel=0.15)
    cone(0.4, 0.15, 0.4, (0, 0, 0.7), mat("Glass", (120, 190, 150), 0.1))
    cyl(0.16, 0.25, (0, 0, 1.0), mat("Cork", (180, 130, 80), 0.8))
    cyl(0.22, 0.75, (0, 0, -0.1), mat("Paper", (245, 230, 190), 0.8), rot=(0, 0, 0), bevel=0, outline=0)
def crew():
    for x, col in ((-0.45, (240, 180, 70)), (0.45, (90, 170, 230))):
        sphere(0.38, (x, 0, 0.55), mat("Head" + str(x), (240, 200, 160), 0.5))
        cyl(0.42, 0.75, (x, 0, -0.25), mat("Body" + str(x), col, 0.6), bevel=0.2)
def anchor():
    st = mat("Iron", (110, 116, 126), 0.35, 0.9)
    cyl(0.1, 1.7, (0, 0, 0.05), st)
    cube((0.9, 0.16, 0.16), (0, 0, 0.6), st)
    torus(0.2, 0.06, (0, 0, 1.05), st, rot=(R(90), 0, 0))
    torus(0.7, 0.09, (0, 0, -0.25), st, rot=(R(90), 0, 0))
    for x in (-0.7, 0.7):
        cone(0.18, 0, 0.35, (x, 0, -0.1), st)
def rod():
    cyl(0.08, 2.6, (0, 0, 0), mat("Rod", (70, 70, 82), 0.4), rot=(0, R(35), 0), bevel=0.02)
    cyl(0.15, 0.7, (-0.55, 0, -0.8), mat("Grip", (150, 60, 40), 0.7), rot=(0, R(35), 0))
    cyl(0.3, 0.2, (-0.3, -0.18, -0.45), mat("Reel", (225, 195, 60), 0.35, 0.7), rot=(R(90), 0, 0))
    torus(0.18, 0.03, (0.95, 0, 0.75), mat("Line", (230, 230, 230), 0.3), rot=(R(90), 0, 0))
def sword():  # fight: a crowbar-ish machete
    cube((0.45, 0.1, 1.7), (0.2, 0, 0.35), mat("Blade", (196, 202, 210), 0.25, 0.9), rot=(0, R(-35), 0), bevel=0.05)
    cyl(0.13, 0.7, (-0.45, 0, -0.65), mat("Grip", (150, 60, 40), 0.7), rot=(0, R(-35), 0))
    cube((0.7, 0.2, 0.14), (-0.27, 0, -0.38), mat("Guard", (70, 70, 76), 0.4, 0.7), rot=(0, R(-35), 0))
def heart():
    m = mat("Heart", (225, 50, 60), 0.35)
    sphere(0.55, (-0.38, 0, 0.25), m); sphere(0.55, (0.38, 0, 0.25), m)
    cone(0.82, 0, 1.15, (0, 0, -0.5), m, rot=(R(180), 0, 0), bevel=0)
def food():
    bone = mat("Bone", (245, 238, 220), 0.6)
    cyl(0.12, 0.8, (0.55, 0, -0.5), bone, rot=(0, R(-45), 0))
    sphere(0.16, (0.85, -0.12, -0.78), bone); sphere(0.16, (0.95, 0.1, -0.7), bone)
    sphere(0.7, (-0.15, 0, 0.2), mat("Meat", (176, 88, 42), 0.5), scale=(1.15, 0.9, 0.85))
def water():
    m = mat("Water", (60, 150, 235), 0.1)
    sphere(0.65, (0, 0, -0.3), m)
    cone(0.62, 0, 1.0, (0, 0, 0.55), m, bevel=0)
def mapicon():
    paper = mat("Paper", (232, 210, 150), 0.8)
    for i, x in enumerate((-0.55, 0, 0.55)):
        cube((0.56, 0.06, 1.4), (x, 0, 0), mat("Paper" + str(i), (232 - i * 10, 210 - i * 10, 150)), rot=(0, 0, R(12 if i % 2 == 0 else -12)), bevel=0.01)
    red = mat("X", (210, 45, 45), 0.5)
    cube((0.5, 0.1, 0.1), (0.3, -0.1, 0.2), red, rot=(0, R(45), 0), bevel=0.01)
    cube((0.5, 0.1, 0.1), (0.3, -0.1, 0.2), red, rot=(0, R(-45), 0), bevel=0.01)
    cube((0.06, 0.1, 0.06), (-0.3, -0.1, -0.3), mat("Path", (120, 80, 50), 0.6), bevel=0)
def crown():
    m = mat("Gold", (240, 190, 60), 0.25, 1.0)
    cyl(0.75, 0.45, (0, 0, -0.3), m, bevel=0.05)
    for i in range(5):
        a = i * 2 * math.pi / 5
        cone(0.3, 0, 0.7, (math.cos(a) * 0.6, math.sin(a) * 0.6, 0.25), m, bevel=0)
    sphere(0.12, (0, -0.76, -0.3), mat("Gem", (220, 40, 60), 0.1), outline=0.02)
def gear():  # settings
    scrap()
def hook():
    st = mat("Iron", (120, 126, 136), 0.3, 0.9)
    cyl(0.07, 1.0, (0, 0, 0.6), st)
    torus(0.5, 0.08, (0, 0, -0.2), st, rot=(R(90), 0, 0))
    torus(0.14, 0.05, (0, 0, 1.15), st, rot=(R(90), 0, 0))
    for i in range(3):
        cone(0.12, 0, 0.3, (0.48 * math.cos(i * 2.1), 0.48 * math.sin(i * 2.1), 0.0), st, bevel=0)

ICONS = {
    "Plank": plank, "Rope": rope, "Scrap": scrap, "Plastic": plastic, "Fish": fish, "Bag": backpack, "Craft": hammer,
    "Book": book, "Bottle": bottle, "Crew": crew, "Anchor": anchor, "Rod": rod, "Fight": sword,  # no "Health": the heart() render was flagged by Roblox moderation (2026-12-09)
    "Food": food, "Water": water, "Map": mapicon, "Crown": crown, "Hook": hook,
}

for name, build in ICONS.items():
    if ONLY and name not in ONLY:
        continue
    reset()
    MATS.clear()
    OUT_MAT = outline_mat()
    build()
    # Frame the item: centre the camera target and fit the ortho size to what was built.
    pts = [o.matrix_world @ Vector(c) for o in bpy.context.scene.objects if o.type == "MESH" for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    mid = (lo + hi) / 2
    cam = bpy.context.scene.camera
    cam.location = mid + Vector((2.2, -2.6, 2.0)); look(cam, mid)
    cam.data.ortho_scale = max((hi - lo).length * 1.0, 1.2)
    bpy.context.scene.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("ICON", name)
