# Post-pass for Iggy Rex (a/remake-iggy): the mouth bag and the tongue sit inside the head and jaw, so the bake's rays
# picked up the skin around them (an orange tongue, streaky bag). Paint two flat patches into free space of the maps
# (near-black matte for the bag, dark plum for the tongue) and point those meshes' UVs at them; re-export the FBX.
#   blender -b art/blender/IggyRexReal.blend --factory-startup --python art/blender/scripts/real/iggy_fix.py -- <out_dir>
import sys, os
import bpy, bmesh
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
NAME = "IggyRex"
lo = bpy.data.objects[NAME]
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
me = lo.data
uvl = me.uv_layers.active.data
# which faces are the bag / tongue: by their weights (bag = Head+Jaw split near the mouth line, tongue = Tongue bones)
gi = {g.name: g.index for g in lo.vertex_groups}
tongue_v, bag_v = set(), set()
for v in me.vertices:
    names = {lo.vertex_groups[g.group].name for g in v.groups if g.weight > 0.01}
    if names & {"Tongue1", "Tongue2", "Tongue3"}:
        tongue_v.add(v.index)
# the bag = the mesh island whose box matches the bag ellipsoid (centre (0, -0.92, 3.42), size 0.34 x 0.72 x 0.26)
bm = bmesh.new()
bm.from_mesh(me)
bm.verts.ensure_lookup_table()
seen = set()
best = None
tongue_isl = set()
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
    if tongue_v.intersection(isl):
        tongue_isl = set(isl)
    P = np.array([tuple(bm.verts[i].co) for i in isl])
    size = P.max(0) - P.min(0)
    cen = (P.max(0) + P.min(0)) / 2
    err = np.abs(size - np.array([0.34, 0.72, 0.26])).sum() + np.abs(cen - np.array([0, -0.92, 3.42])).sum()
    if best is None or err < best[0]:
        best = (err, isl)
bm.free()
print("FIX bag island err", round(best[0], 3), len(best[1]))
bag_v = set(best[1]) if best[0] < 0.15 else set()
tongue_v = tongue_isl
# a bag vertex must belong to the bag mesh island: keep only faces whose verts are all inside the bag ellipsoid
W = 1024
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
spots = []
for y in range(4, h - S - 4, 6):
    for x in range(4, w - S - 4, 6):
        if not used[y - 3:y + S + 3, x - 3:x + S + 3].any():
            spots.append((x, y))
            used[y - 4:y + S + 4, x - 4:x + S + 4] = True
            if len(spots) == 2:
                break
    if len(spots) == 2:
        break
assert len(spots) == 2, "no free space"
srgb = lambda c: [cc / 255.0 for cc in c]
patch = {0: (srgb((13, 8, 9)), 0.95), 1: (srgb((70, 28, 34)), 0.6)}
for k, img in imgs.items():
    px = np.array(img.pixels[:]).reshape(h, w, 4)
    for i, (x, y) in enumerate(spots):
        col, r = patch[i]
        if k == "Color":
            px[y:y + S, x:x + S, :3] = col
        elif k == "Rough":
            px[y:y + S, x:x + S, :3] = r
        else:
            px[y:y + S, x:x + S, :3] = (0.5, 0.5, 1.0)
    img.pixels[:] = px.ravel()
    img.filepath_raw = paths[k]
    img.file_format = "PNG"
    img.save()
centre = [((x + S / 2) / w, (y + S / 2) / h) for x, y in spots]
nb = nt = 0
for poly in me.polygons:
    vs = set(poly.vertices)
    if vs <= tongue_v:
        c = centre[1]
        nt += 1
    elif vs <= bag_v:
        c = centre[0]
        nb += 1
    else:
        continue
    for li in poly.loop_indices:
        uvl[li].uv = c
print("FIX bag faces", nb, "tongue faces", nt, "spots", spots)
# skin of the throat flap's top edge inside the closed jaw got Head weight (head mask), so it stayed up as a spike
# when the jaw dropped: those few verts ride the Jaw
gj = lo.vertex_groups["Jaw"]
nj = 0
for v in me.vertices:
    p = v.co
    if v.index in bag_v or v.index in tongue_v or not v.groups:
        continue
    if abs(p.x) < 0.08 and -1.15 < p.y < -0.66 and 3.0 < p.z < 3.36:
        top = max(v.groups, key=lambda g: g.weight)
        if lo.vertex_groups[top.group].name in ("Head", "Dewlap", "Neck"):
            for g in v.groups:
                g.weight = 0.0
            gj.add([v.index], 1.0, "REPLACE")
            nj += 1
print("FIX flap verts on Jaw", nj)
# and any skin left inside the mouth line (the flap's top, hidden while the jaw is shut) is painted mouth-dark
inner = set()
for v in me.vertices:
    p = v.co
    if v.index not in tongue_v and abs(p.x) < 0.1 and -1.2 < p.y < -0.6 and 3.0 < p.z < 3.4:
        inner.add(v.index)
ni = 0
for poly in me.polygons:
    if set(poly.vertices) <= inner and not set(poly.vertices) <= bag_v:
        for li in poly.loop_indices:
            uvl[li].uv = centre[0]
        ni += 1
print("FIX inner skin faces darkened", ni)
# re-export (same settings as rlib.export_fbx)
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
