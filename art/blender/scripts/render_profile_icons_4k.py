import os
import sys
import bpy

argv = sys.argv[sys.argv.index("--") + 1:]
DARK_IN = argv[0]
SUNNY_IN = argv[1]
OUT_DIR = argv[2]
os.makedirs(OUT_DIR, exist_ok=True)

def render_icon(img_path: str, out_path: str, is_dark: bool):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 2160
    scene.render.resolution_y = 2160
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "AgX" if "AgX" in [i.identifier for i in scene.view_settings.bl_rna.properties["view_transform"].enum_items] else "Filmic"
    scene.view_settings.look = "Medium High Contrast" if is_dark else "Medium Contrast"

    # Camera (orthographic 1:1 studio frame)
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 2.0
    cam_obj = bpy.data.objects.new("Cam", cam_data)
    cam_obj.location = (0, 0, 5.0)
    cam_obj.rotation_euler = (0, 0, 0)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    # 3D slightly curved backdrop plane for subtle specular/rim depth
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=24, y_subdivisions=24, size=2.0, location=(0, 0, 0))
    plane = bpy.context.active_object
    plane.name = "IconPlate"
    for v in plane.data.vertices:
        r2 = v.co.x * v.co.x + v.co.y * v.co.y
        v.co.z = -0.06 * r2

    mat = bpy.data.materials.new("IconMat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.72
    bsdf.inputs["Specular IOR Level"].default_value = 0.15

    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(os.path.abspath(img_path))
    tex.extension = "EXTEND"

    emit_mix = nt.nodes.new("ShaderNodeMix")
    emit_mix.data_type = "RGBA"

    bsdf.inputs["Emission Strength"].default_value = 0.96 if is_dark else 0.98
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    plane.data.materials.append(mat)

    # 3D Studio Rim + Key Lights
    key_data = bpy.data.lights.new("Key", type="AREA")
    key_data.energy = 24 if is_dark else 32
    key_data.color = (0.72, 0.88, 1.0) if is_dark else (1.0, 0.96, 0.88)
    key_data.size = 2.6
    key_obj = bpy.data.objects.new("Key", key_data)
    key_obj.location = (-1.1, 1.1, 2.8)
    key_obj.rotation_euler = (0.35, -0.35, 0)
    scene.collection.objects.link(key_obj)

    rim_data = bpy.data.lights.new("Rim", type="AREA")
    rim_data.energy = 34 if is_dark else 26
    rim_data.color = (0.35, 0.82, 1.0) if is_dark else (1.0, 0.86, 0.55)
    rim_data.size = 2.0
    rim_obj = bpy.data.objects.new("Rim", rim_data)
    rim_obj.location = (1.2, -1.0, 2.2)
    rim_obj.rotation_euler = (-0.35, 0.35, 0)
    scene.collection.objects.link(rim_obj)

    scene.render.filepath = os.path.abspath(out_path)
    bpy.ops.render.render(write_still=True)

render_icon(DARK_IN, os.path.join(OUT_DIR, "ProfileIcon_Dark_4K.png"), True)
render_icon(SUNNY_IN, os.path.join(OUT_DIR, "ProfileIcon_Sunny_4K.png"), False)
print("ICONS_DONE")
