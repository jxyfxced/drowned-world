# Saucer v2 (a/blender-2, 2026-12-12). Boss: "the UFOs look very bad". A clean, rounded toy UFO: pearl hull, purple
# belly, spinning teal rim with 12 round lights, gold trim, glass dome with a little friendly green pilot inside, a
# beacon on top and a round hatch underneath (the server's glowing Core hangs just below it).
# Rigid meshes, no bones; one 512 px colour atlas; every mesh's origin is its pivot.
#   Hull, Rim (spins), Light01..12 (spin with the rim, made Neon in code), Dome (glass), Pilot, Beacon (Neon),
#   Hatch (origin = hinge on its back edge; turn on X to open).
# Run: blender --background --factory-startup --python saucer2.py -- <upload dir> <repo art/blender> <thumb dir>
import sys, os, math, json
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "quad"))
import bpy
from mathutils import Vector
from qlib import Atlas, reset

argv = sys.argv[sys.argv.index("--") + 1:]
UP, REPO, THUMBS = argv[0], argv[1], argv[2]
NAME = "Saucer2"
reset()

A = Atlas(512)
A.add("hull", (0.9, 0.92, 1.0))
A.add("under", (0.48, 0.32, 0.88))
A.add("rim", (0.12, 0.82, 0.9))
A.add("trim", (1.0, 0.8, 0.22))
A.add("glass", (0.6, 0.95, 1.0))
A.add("port", (0.12, 0.2, 0.42))
A.add("portrim", (0.55, 0.6, 0.75))
A.add("glow", (0.35, 1.0, 1.0))
A.add("alien", (0.5, 0.92, 0.38))
A.add("alienbelly", (0.75, 0.98, 0.6))
A.add("black", (0.05, 0.05, 0.08))
A.add("white", (1, 1, 1))
A.add("light", (1.0, 0.95, 0.5))
A.add("hatch", (0.35, 0.25, 0.7))
A.add("suit", (0.95, 0.45, 0.2))
img = A.save(os.path.join(UP, NAME + ".png"), NAME)

mat = bpy.data.materials.new(NAME)
mat.use_nodes = True
bsdf = mat.node_tree.nodes["Principled BSDF"]
tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = img
mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.35


def paint(obj, cell):
    u0, v0, u1, v1 = A.rect(cell)
    u, v = (u0 + u1) / 2, (v0 + v1) / 2
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    for d in me.uv_layers.active.data:
        d.uv = (u, v)


def finish(obj, cell, smooth=True):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    paint(obj, cell)
    for p in obj.data.polygons:
        p.use_smooth = smooth
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    obj.select_set(False)
    return obj


def sphere(loc, scale, cell, seg=(32, 16), top_only=False, bottom_only=False):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg[0], ring_count=seg[1], radius=1, location=loc)
    o = bpy.context.active_object
    o.scale = scale
    if top_only or bottom_only:
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if (v.co.z < -1e-4 if top_only else v.co.z > 1e-4)], context="VERTS")
        bm.to_mesh(o.data)
        bm.free()
    return finish(o, cell)


def torus(loc, major, minor, cell, seg=(64, 12)):
    bpy.ops.mesh.primitive_torus_add(major_segments=seg[0], minor_segments=seg[1], major_radius=major,
                                     minor_radius=minor, location=loc)
    return finish(bpy.context.active_object, cell)


def cyl(loc, r, depth, cell, rot=(0, 0, 0), seg=32, bevel=True):
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=depth, location=loc,
                                        rotation=tuple(math.radians(a) for a in rot))
    o = bpy.context.active_object
    if bevel:
        bev = o.modifiers.new("b", "BEVEL")
        bev.width = min(r, depth) * 0.25
        bev.segments = 2
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier="b")
    return finish(o, cell)


def join(objs, name, origin):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    o.data.name = name
    bpy.context.scene.cursor.location = origin
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    o.select_set(False)
    return o


R = 10.4  # hull radius
# ---------------- Hull: pearl lens top, purple belly, gold deck ring, portholes, glowing engine ring under
hull = [sphere((0, 0, 0.2), (R, R, 2.5), "hull", seg=(48, 14), top_only=True),
        sphere((0, 0, 0.2), (R * 0.99, R * 0.99, 2.9), "under", seg=(48, 12), bottom_only=True),
        torus((0, 0, 1.95), 5.35, 0.32, "trim")]
for i in range(10):
    a = i / 10 * math.tau + math.pi / 10
    r = 7.6
    z = 0.2 + 2.5 * math.sqrt(max(0.0, 1 - (r / R) ** 2))
    n = Vector((math.cos(a) * 2.5 / R, math.sin(a) * 2.5 / R, math.sqrt(max(0.0, 1 - (r / R) ** 2)))).normalized()
    rot = Vector((0, 0, 1)).rotation_difference(n).to_euler()
    for (rad, dep, cell, lift) in ((0.62, 0.18, "portrim", 0.02), (0.46, 0.2, "port", 0.06)):
        p = Vector((math.cos(a) * r, math.sin(a) * r, z)) + n * lift
        o = cyl(tuple(p), rad, dep, cell, rot=tuple(math.degrees(v) for v in rot), seg=16, bevel=False)
        hull.append(o)
hull.append(torus((0, 0, -2.45), 3.3, 0.32, "glow", seg=(48, 10)))
hull.append(torus((0, 0, -1.6), 6.3, 0.26, "trim", seg=(48, 10)))
join(hull, "Hull", (0, 0, 0))
# ---------------- Rim: thick teal ring round the edge (spins), with little studs between the lights
rim = [torus((0, 0, 0.2), R + 0.15, 0.75, "rim", seg=(72, 14))]
for i in range(12):
    a = (i + 0.5) / 12 * math.tau
    rim.append(sphere((math.cos(a) * (R + 0.85), math.sin(a) * (R + 0.85), 0.2), (0.22, 0.22, 0.22), "trim", seg=(10, 6)))
join(rim, "Rim", (0, 0, 0))
lights = []
for i in range(12):
    a = i / 12 * math.tau
    p = (math.cos(a) * (R + 0.8), math.sin(a) * (R + 0.8), 0.2)
    o = sphere(p, (0.58, 0.58, 0.58), "light", seg=(16, 10))
    lights.append(join([o], "Light%02d" % (i + 1), p))
# ---------------- Dome (glass) with the pilot inside, beacon on top
dome = sphere((0, 0, 1.9), (4.5, 4.5, 4.2), "glass", seg=(40, 14), top_only=True)
join([dome], "Dome", (0, 0, 2.0))
pilot = [sphere((0, 0.3, 3.4), (1.05, 0.95, 1.1), "suit", seg=(20, 12)),
         sphere((0, 0.3, 5.0), (1.45, 1.3, 1.2), "alien", seg=(24, 14))]
for x in (-0.55, 0.55):
    pilot.append(sphere((x, -0.75, 5.15), (0.42, 0.25, 0.55), "black", seg=(16, 10)))
    pilot.append(sphere((x - 0.12, -0.95, 5.35), (0.12, 0.08, 0.12), "white", seg=(8, 6)))
    pilot.append(cyl((x * 0.9, 0.3, 6.5), 0.07, 0.9, "alien", rot=(0, x * 20, 0), seg=8))
    pilot.append(sphere((x * 1.3, 0.3, 7.0), (0.2, 0.2, 0.2), "light", seg=(10, 6)))
pilot.append(sphere((0, -0.85, 4.55), (0.35, 0.12, 0.1), "black", seg=(12, 6)))  # little smile
for x in (-1.0, 1.0):
    pilot.append(sphere((x * 1.15, -0.2, 3.6), (0.28, 0.28, 0.6), "alien", seg=(12, 8)))  # waving arms
join(pilot, "Pilot", (0, 0, 2.0))
beacon = [cyl((0, 0, 6.6), 0.12, 0.8, "trim", seg=10), sphere((0, 0, 7.15), (0.42, 0.42, 0.42), "light", seg=(14, 8))]
join(beacon, "Beacon", (0, 0, 6.3))
# ---------------- Hatch (hinge on the back edge, +Y)
hatch = [cyl((0, 0, -3.0), 2.4, 0.35, "hatch", seg=36), torus((0, 0, -3.05), 2.4, 0.16, "trim", seg=(36, 8))]
join(hatch, "Hatch", (0, 2.4, -3.0))
# ---------------- Landing legs (realism-7): three struts hinged under the belly, modelled let down (65 degrees below
# the flat, out from the middle); SaucerLook folds them up flat against the belly (the hinge is Config.SAUCER_LOOK.Legs)
LEG_R, LEG_Z, LEG_L, LEG_OUT = 5.6, -2.3, 5.5, math.radians(65)
for i, a in enumerate((math.radians(90), math.radians(210), math.radians(330))):
    d = Vector((math.cos(a), math.sin(a), 0))
    hinge = d * LEG_R + Vector((0, 0, LEG_Z))
    ax = (d * math.cos(LEG_OUT) - Vector((0, 0, 1)) * math.sin(LEG_OUT)).normalized()
    foot = hinge + ax * LEG_L
    rot = tuple(math.degrees(v) for v in Vector((0, 0, 1)).rotation_difference(ax).to_euler())
    leg = [cyl(tuple(hinge + ax * LEG_L * 0.5), 0.32, LEG_L, "portrim", rot=rot, seg=12),
           sphere(tuple(hinge), (0.55, 0.55, 0.55), "trim", seg=(12, 8)),
           sphere(tuple(hinge + ax * LEG_L * 0.55), (0.42, 0.42, 0.42), "trim", seg=(12, 8)),
           cyl(tuple(foot + Vector((0, 0, -0.1))), 0.85, 0.3, "under", seg=20)]
    join(leg, "Leg%d" % (i + 1), tuple(hinge))

# ---------------- export
objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, NAME + ".blend"), compress=True)
bpy.ops.export_scene.fbx(filepath=os.path.join(UP, NAME + ".fbx"), use_selection=True, object_types={"MESH"},
                         global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
                         axis_forward="Z", axis_up="Y", bake_anim=False, mesh_smooth_type="OFF",
                         use_triangles=True, path_mode="COPY", embed_textures=True)
tris = {}
for o in objs:
    o.data.calc_loop_triangles()
    tris[o.name] = len(o.data.loop_triangles)
man = dict(name=NAME, source="Blender 5.3 (A-AI), headless script art/blender/scripts/saucer2.py",
           size_studs="about 23 wide (light to light), ~10.5 tall (hatch to beacon)",
           meshes=tris, tris=sum(tris.values()),
           notes=["Rigid meshes, no bones. Origins are pivots: Hull/Rim/Lights spin round the saucer centre, Hatch "
                  "origin = hinge on its back edge, Dome/Pilot origin = dome base.",
                  "Code: Light* and Beacon Neon; Dome glass (Transparency ~0.45); Rim + Light* spin."])
with open(os.path.join(REPO, NAME + ".json"), "w") as f:
    json.dump(man, f, indent=2)
print("STATS", man["tris"], tris)

# ---------------- thumbnail
sc = bpy.context.scene
sc.render.engine = "BLENDER_EEVEE"
sc.view_settings.view_transform = "Standard"
sc.render.resolution_x = sc.render.resolution_y = 512
w = bpy.data.worlds.new("Sky")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.72, 1.0, 1)
sc.world = w
ld = bpy.data.lights.new("S", "SUN")
ld.energy = 3
lo = bpy.data.objects.new("S", ld)
lo.rotation_euler = (0.8, 0, -0.6)
sc.collection.objects.link(lo)
cd = bpy.data.cameras.new("C")
cam = bpy.data.objects.new("C", cd)
sc.collection.objects.link(cam)
sc.camera = cam
for (fn, d) in ((NAME + ".png", Vector((-0.6, -0.8, 0.35))), (NAME + "_low.png", Vector((-0.5, -0.8, -0.3)))):
    ctr = Vector((0, 0, 1.5))
    cam.location = ctr + d.normalized() * 42
    cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.data.objects["Dome"].hide_render = fn.endswith("_low.png")
    sc.render.filepath = os.path.join(THUMBS, fn)
    bpy.ops.render.render(write_still=True)
