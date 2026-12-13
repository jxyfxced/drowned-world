# Post-pass for Big Yellow (a/big-yellow): the mouth (Maw) sits half inside the crab face, so the bake's rays picked up
# the orange face over it. Paint a near-black matte patch into free space of the maps, point the Maw island's UVs at
# it, and re-export the FBX (same settings as rlib.export_fbx). Same idea as iggy_fix.py.
#   blender -b art/blender/BigYellowReal.blend --factory-startup --python art/blender/scripts/real/bigyellow_fix.py -- <out_dir>
import sys, os
import bpy, bmesh
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
NAME = "BigYellow"
HOOD_Y = -15.2
lo = bpy.data.objects[NAME]
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
me = lo.data
uvl = me.uv_layers.active.data
bm = bmesh.new()
bm.from_mesh(me)
bm.verts.ensure_lookup_table()
seen, best = set(), None
want_c = np.array([0, HOOD_Y - 0.62, 1.78])
want_s = np.array([1.9, 0.84, 1.2])
for v0 in bm.verts:
    if v0.index in seen:
        continue
    stack, isl = [v0], []
    seen.add(v0.index)
    while stack:
        v = stack.pop()
        isl.append(v.index)
        for e in v.link_edges:
            o = e.other_vert(v)
            if o.index not in seen:
                seen.add(o.index)
                stack.append(o)
    P = np.array([tuple(bm.verts[i].co) for i in isl])
    err = np.abs((P.max(0) - P.min(0)) - want_s).sum() + np.abs((P.max(0) + P.min(0)) / 2 - want_c).sum()
    if best is None or err < best[0]:
        best = (err, isl)
bm.free()
print("FIX maw island err", round(best[0], 3), len(best[1]))
assert best[0] < 0.3, "maw island not found"
maw_v = set(best[1])
paths = {k: os.path.join(OUT, "%s_%s.png" % (NAME, k)) for k in ("Color", "Normal", "Rough")}
imgs = {k: bpy.data.images.load(p) for k, p in paths.items()}
w, h = imgs["Color"].size
used = np.zeros((h, w), bool)
for poly in me.polygons:
    for li in poly.loop_indices:
        u, v = uvl[li].uv
        x, y = int(u * (w - 1)), int(v * (h - 1))
        if 0 <= x < w and 0 <= y < h:
            used[max(0, y - 3):y + 4, max(0, x - 3):x + 4] = True
S = 14
spot = None
for y in range(4, h - S - 4, 6):
    for x in range(4, w - S - 4, 6):
        if not used[y - 3:y + S + 3, x - 3:x + S + 3].any():
            spot = (x, y)
            break
    if spot:
        break
assert spot, "no free space"
x, y = spot
for k, img in imgs.items():
    px = np.array(img.pixels[:]).reshape(h, w, 4)
    if k == "Color":
        px[y:y + S, x:x + S, :3] = (13 / 255.0, 8 / 255.0, 8 / 255.0)
    elif k == "Rough":
        px[y:y + S, x:x + S, :3] = 0.92
    else:
        px[y:y + S, x:x + S, :3] = (0.5, 0.5, 1.0)
    img.pixels[:] = px.ravel()
    img.filepath_raw = paths[k]
    img.file_format = "PNG"
    img.save()
c = ((x + S / 2) / w, (y + S / 2) / h)
n = 0
for poly in me.polygons:
    if set(poly.vertices) <= maw_v:
        for li in poly.loop_indices:
            uvl[li].uv = c
        n += 1
print("FIX maw faces", n, "spot", spot)
bpy.ops.object.select_all(action="DESELECT")
lo.select_set(True)
arm.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, NAME + ".fbx"), use_selection=True, object_types={"ARMATURE", "MESH"},
                         global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
                         axis_forward="Z", axis_up="Y", bake_anim=False, add_leaf_bones=False,
                         primary_bone_axis="Y", secondary_bone_axis="X", use_armature_deform_only=False,
                         mesh_smooth_type="OFF", use_tspace=True, use_triangles=True, use_mesh_modifiers=False,
                         path_mode="COPY", embed_textures=True)
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath, compress=True)
print("FIX done")
