import bpy, sys
argv = sys.argv[sys.argv.index("--") + 1:]
for path in argv:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    me = meshes[0]
    tris = sum(len(p.vertices) - 2 for p in me.data.polygons)
    imgs = [i.name for i in bpy.data.images]
    dims = tuple(round(d, 2) for d in me.dimensions)
    print("VERIFY", path.split("/")[-1], "arms", len(arms), "bones", len(arms[0].data.bones), "meshes", len(meshes),
          "tris", tris, "groups", len(me.vertex_groups), "uv", len(me.data.uv_layers), "mats", len(me.data.materials),
          "imgs", imgs, "dims", dims, "worlddims", tuple(round(v, 2) for v in (me.matrix_world.to_scale())))
