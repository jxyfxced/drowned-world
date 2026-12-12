# Usage: blender --background --factory-startup --python main.py -- <thumb_dir> <upload_dir> <repo art/blender dir> all "*"
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector
import kitlib
from kitlib import build_cell_table, make_atlas, tris_of
import pieces

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = argv[0]            # scratch dir for thumbs
UPL = argv[1]            # upload folder
REPO = argv[2]           # repo art/blender dir
MODE = argv[3] if len(argv) > 3 else 'render'   # render | all
ONLY = argv[4].split(',') if len(argv) > 4 and argv[4] != '*' else None

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
os.makedirs(OUT, exist_ok=True)

build_cell_table()
atlas_path = os.path.join(OUT, 'Bld_Kit.png')
img = make_atlas(atlas_path)

mat = bpy.data.materials.new('Bld_Kit')
nt = mat.node_tree
bsdf = nt.nodes.get('Principled BSDF')
tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = img
nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
nt.links.new(tex.outputs['Alpha'], bsdf.inputs['Alpha'])
bsdf.inputs['Roughness'].default_value = 0.72
bsdf.inputs['Specular IOR Level'].default_value = 0.25
try:
    mat.surface_render_method = 'DITHERED'
except Exception:
    pass

results = []
for fn in pieces.KIT + pieces.HOUSES:
    M, info = fn()
    if ONLY and M.name.replace('Bld_', '') not in ONLY:
        M.bm.free(); continue
    ob = M.finish()
    ob.data.materials.append(mat)
    col = bpy.data.collections.new(M.name)
    sc.collection.children.link(col); col.objects.link(ob)
    info['tris'] = tris_of(ob)
    results.append((ob, info, 'kit' if fn in pieces.KIT else 'house'))
    print('BUILT', ob.name, info['tris'], tuple(round(d, 2) for d in ob.dimensions))

# ---------- render setup ----------
sc.render.engine = 'BLENDER_EEVEE'
sc.render.resolution_x = sc.render.resolution_y = 512
sc.render.film_transparent = False
try:
    sc.eevee.taa_render_samples = 24
except Exception:
    pass
sc.view_settings.view_transform = 'Standard'
world = bpy.data.worlds.new('Sky'); sc.world = world
bg = world.node_tree.nodes.get('Background')
bg.inputs['Color'].default_value = (0.27, 0.65, 1.0, 1)   # sky blue (linear) for lighting
bg.inputs['Strength'].default_value = 0.55
wn = world.node_tree
bg2 = wn.nodes.new('ShaderNodeBackground'); bg2.inputs['Color'].default_value = (0.27, 0.65, 1.0, 1); bg2.inputs['Strength'].default_value = 1.0
lp = wn.nodes.new('ShaderNodeLightPath'); mx = wn.nodes.new('ShaderNodeMixShader')
wn.links.new(lp.outputs['Is Camera Ray'], mx.inputs[0])
wn.links.new(bg.outputs[0], mx.inputs[1]); wn.links.new(bg2.outputs[0], mx.inputs[2])
wn.links.new(mx.outputs[0], wn.nodes['World Output'].inputs['Surface'])
sun_d = bpy.data.lights.new('Sun', 'SUN'); sun_d.energy = 2.6; sun_d.angle = math.radians(8)
sun = bpy.data.objects.new('Sun', sun_d); sc.collection.objects.link(sun)
sun.rotation_euler = (math.radians(50), 0, math.radians(35))
cam_d = bpy.data.cameras.new('Cam'); cam_d.lens = 50
cam = bpy.data.objects.new('Cam', cam_d); sc.collection.objects.link(cam); sc.camera = cam

def frame_and_render(ob, path, view=(0.85, -1.25, 0.75)):
    for o, _, _ in results:
        o.hide_render = (o is not ob)
    bb = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
    ctr = sum(bb, Vector()) / 8
    rad = max((c - ctr).length for c in bb)
    d = Vector(view).normalized()
    fov = 2 * math.atan(18 / cam_d.lens)
    cam.location = ctr + d * (rad / math.sin(fov / 2) * 1.02)
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    cam_d.clip_end = 2000
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)

thumbs = []
if MODE in ('render', 'all'):
    for ob, info, kind in results:
        p = os.path.join(OUT, 'thumb_' + ob.name + '.png')
        frame_and_render(ob, p)
        thumbs.append(p)
        if kind == 'house' and len(argv) > 5 and argv[5] == 'back':
            p2 = os.path.join(OUT, 'thumbback_' + ob.name + '.png')
            frame_and_render(ob, p2, view=(-0.9, 1.2, 0.6)); thumbs.append(p2)
    # montage
    n = len(thumbs); cols = min(4, n); rows = (n + cols - 1) // cols
    S = 384
    mont = np.ones((rows * S, cols * S, 4), np.float32)
    for i, p in enumerate(thumbs):
        im = bpy.data.images.load(p)
        a = np.array(im.pixels[:], np.float32).reshape(512, 512, 4)
        idx = (np.arange(S) * 512 // S)
        a = a[idx][:, idx]
        r, c = i // cols, i % cols
        mont[(rows - 1 - r) * S:(rows - r) * S, c * S:(c + 1) * S] = a
    mi = bpy.data.images.new('mont', cols * S, rows * S, alpha=True)
    mi.pixels.foreach_set(mont.ravel())
    mi.filepath_raw = os.path.join(OUT, 'montage.png'); mi.file_format = 'PNG'; mi.save()
    print('MONTAGE', os.path.join(OUT, 'montage.png'))

if MODE == 'all':
    import shutil
    os.makedirs(UPL, exist_ok=True); os.makedirs(REPO, exist_ok=True)
    shutil.copy(atlas_path, os.path.join(UPL, 'Bld_Kit.png'))
    shutil.copy(atlas_path, os.path.join(REPO, 'BuildingKit.png'))
    img.filepath = os.path.join(UPL, 'Bld_Kit.png')
    sun.hide_render = False
    entries = []
    for ob, info, kind in results:
        bpy.ops.object.select_all(action='DESELECT')
        for o in sc.objects: o.select_set(False)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        fbx = os.path.join(UPL, ob.name + '.fbx')
        bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, object_types={'MESH'},
                                 apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS', global_scale=1.0,
                                 axis_forward='-Z', axis_up='Y', bake_anim=False, add_leaf_bones=False,
                                 primary_bone_axis='Y', secondary_bone_axis='X', path_mode='STRIP',
                                 mesh_smooth_type='OFF', use_triangles=True, use_mesh_modifiers=True,
                                 colors_type='NONE', embed_textures=False)
        dx, dy, dz = ob.dimensions
        e = dict(id=ob.name.replace('Bld_', ''), name=ob.name, kind=kind,
                 fbx='C:/Users/glory/Documents/SunnyBayUploads/' + ob.name + '.fbx',
                 texture='C:/Users/glory/Documents/SunnyBayUploads/Bld_Kit.png',
                 size_studs=dict(x=round(dx, 2), y=round(dz, 2), z=round(dy, 2)),
                 attach=info['attach'], pivot=info['pivot'], front='-Z',
                 meshes=1, tris=info['tris'], bones=[])
        if 'waterline_y' in info:
            zmin = min((ob.matrix_world @ v.co).z for v in ob.data.vertices)
            e['waterline_y'] = round(info['waterline_y'] - zmin, 2)
            e['waterline_note'] = 'studs above the bottom of the bounding box where the sea line should sit'
        e['notes'] = info['notes']
        entries.append(e)
        print('EXPORTED', fbx)
    img.filepath = '//BuildingKit.png'
    # remove render-only helpers before saving the source .blend
    bpy.data.objects.remove(sun); bpy.data.objects.remove(cam)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, 'BuildingKit.blend'), compress=True, relative_remap=False)
    man = dict(name='BuildingKit', made_by='Blender (A-AI), not uploaded yet', blender='5.3',
               units='1 Blender unit = 1 stud; size_studs uses Roblox axes (y = up, front faces -Z)',
               import_check='FBX header says metres (UnitScaleFactor 100) with object scale 1, so 1 Blender unit = 1 file unit. After import, the MeshPart size must match size_studs; if it is about 3.57x too big (metres read as real metres), set the importer Scale Unit to Stud. Front was modelled at Blender -Y and exported forward -Z / up Y (team convention): if the front faces +Z, rotate 180 degrees about Y.',
               texture=dict(file='Bld_Kit.png', repo_copy='art/blender/BuildingKit.png', size=1024,
                            note='one shared 1024 colour atlas (8x8 cells, 128 px) for every piece; PNG alpha only used by FloodStain'),
               source='art/blender/BuildingKit.blend (one collection per piece; built by art/blender/buildingkit_src/*.py)',
               attach_rules=dict(wall='back face of the bounding box touches the wall, front faces out (-Z)',
                                 roof='bottom of the bounding box sits on a roof or flat top',
                                 edge='top back edge goes under a roof eave, runs along X',
                                 ground='bottom of the bounding box on the ground / sea floor; for houses sink until the sea is at waterline_y',
                                 float='floats: put waterline_y at the sea line'),
               pieces=entries)
    with open(os.path.join(REPO, 'buildings.json'), 'w') as f:
        json.dump(man, f, indent=1)
    print('MANIFEST written')
