# rpost: the last Blender pass on a finished render (A-AI 2026-12-14; the boss: "using blender after the full image
# generation as the image because it highly improved"). Blender compositor: soft glow on the highlights, a light depth
# haze toward the top of the frame (the far side), a warm colour grade with a bit more contrast and saturation, a
# gentle vignette and a sharpen. Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/rpost.py -- <in.png> <out.jpg> [<in2.png> <out2.jpg> ...]
import sys
import bpy

argv = sys.argv[sys.argv.index("--") + 1:]
pairs = list(zip(argv[0::2], argv[1::2]))


def tree(scene):
    ng = bpy.data.node_groups.new("Post", "CompositorNodeTree")
    if hasattr(scene, "compositing_node_group"):
        scene.compositing_node_group = ng
    else:
        scene.use_nodes = True
        ng = scene.node_tree
        ng.nodes.clear()
    return ng


def sock(node, *names):
    for n in names:
        if n in node.inputs:
            return node.inputs[n]
    return node.inputs[0]


def out(node, *names):
    for n in names:
        if n in node.outputs:
            return node.outputs[n]
    return node.outputs[0]


def setv(node, name, value):
    for i in node.inputs:  # Blender 5 can have two sockets with one name (a float and a colour): use the one that fits
        if i.name == name and hasattr(i, "default_value"):
            try:
                i.default_value = value
                return True
            except (TypeError, ValueError):
                pass
    try:
        setattr(node, name.lower().replace(" ", "_"), value)
        return True
    except Exception:
        return False


def menu(node, name, options):  # Blender 5 menus are sockets; older ones are node properties
    for o in options:
        if setv(node, name, o):
            return o
    return None


def mixer(N, L, blend, fac, a, b):
    """A colour mix: a, b are output sockets or RGBA tuples; returns the result socket."""
    try:
        m = N.new("CompositorNodeMixRGB")
        m.blend_type = blend
        fi, ai, bi, out_s = m.inputs[0], m.inputs[1], m.inputs[2], m.outputs[0]
    except RuntimeError:
        m = N.new("ShaderNodeMix")
        m.data_type = "RGBA"
        m.blend_type = blend
        fi = m.inputs[0]
        cols = [i for i in m.inputs if i.type == "RGBA"]
        ai, bi = cols[0], cols[1]
        out_s = [o for o in m.outputs if o.type == "RGBA"][0]
    if isinstance(fac, float):
        fi.default_value = fac
    else:
        L.new(fac, fi)
    for sock_in, v in ((ai, a), (bi, b)):
        if isinstance(v, tuple):
            sock_in.default_value = v
        else:
            L.new(v, sock_in)
    return out_s


for src, dst in pairs:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    img = bpy.data.images.load(src)
    w, h = img.size
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "Standard"
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.film_transparent = False
    ng = tree(sc)
    N, L = ng.nodes, ng.links
    im = N.new("CompositorNodeImage")
    im.image = img
    # glow on the highlights (wet skin, metal, eyes)
    gl = N.new("CompositorNodeGlare")
    print("glare", menu(gl, "Type", ("Bloom", "Fog Glow", "BLOOM", "FOG_GLOW")) or menu(gl, "glare_type", ("BLOOM", "FOG_GLOW")))
    menu(gl, "Quality", ("High", "HIGH")) or menu(gl, "quality", ("HIGH",))
    for k, v in (("Threshold", 0.75), ("Strength", 0.35), ("Size", 0.4), ("Mix", -0.75)):
        setv(gl, k, v)
    L.new(out(im, "Image"), sock(gl, "Image"))
    # depth haze: a soft sky-blue wash that grows toward the top (the far side of a 3/4 shot)
    haze_src = out(gl, "Image")
    try:
        ic = N.new("CompositorNodeImageCoordinates")
        L.new(out(im, "Image"), ic.inputs[0])
        sep = N.new("CompositorNodeSeparateXYZ") if hasattr(bpy.types, "CompositorNodeSeparateXYZ") else N.new("ShaderNodeSeparateXYZ")
        L.new(out(ic, "Normalized"), sep.inputs[0])
        ramp = N.new("ShaderNodeMapRange")
        L.new(sep.outputs[1], ramp.inputs[0])
        ramp.inputs[1].default_value, ramp.inputs[2].default_value = 0.4, 1.0
        ramp.inputs[3].default_value, ramp.inputs[4].default_value = 0.0, 0.16
        haze_src = mixer(N, L, "MIX", ramp.outputs[0], haze_src, (0.78, 0.86, 0.95, 1))
        print("haze on")
    except Exception as e:
        print("haze off", e)
    # colour grade: warm highlights, cool shadows, more contrast and colour
    cb = N.new("CompositorNodeColorBalance")
    menu(cb, "Type", ("Lift/Gamma/Gain", "Lift Gamma Gain", "LIFT_GAMMA_GAIN"))
    try:
        cb.correction_method = "LIFT_GAMMA_GAIN"
        cb.lift = (1.0, 1.0, 1.01)
        cb.gamma = (1.0, 1.0, 0.98)
        cb.gain = (1.1, 1.05, 0.95)
    except Exception:
        for k, v in (("Lift", (1.0, 1.0, 1.01, 1)), ("Gamma", (1.0, 1.0, 0.98, 1)), ("Gain", (1.1, 1.05, 0.95, 1))):
            setv(cb, k, v)
    L.new(haze_src, sock(cb, "Image"))
    hsv = N.new("CompositorNodeHueSat")
    setv(hsv, "Saturation", 1.15)
    setv(hsv, "Value", 1.0)
    L.new(out(cb, "Image"), sock(hsv, "Image"))
    bc = N.new("CompositorNodeBrightContrast")
    setv(bc, "Contrast", 5.0)
    L.new(out(hsv, "Image"), sock(bc, "Image"))
    # sharpen
    sh = N.new("CompositorNodeFilter")
    print("sharpen", menu(sh, "Type", ("Diamond Sharpen", "Sharpen Diamond", "SHARPEN_DIAMOND", "Sharpen", "SHARPEN")) or menu(sh, "filter_type", ("SHARPEN_DIAMOND", "SHARPEN")))
    setv(sh, "Fac", 0.15)
    L.new(out(bc, "Image"), sock(sh, "Image"))
    # vignette
    el = N.new("CompositorNodeEllipseMask")
    setv(el, "Width", 1.3)
    setv(el, "Height", 1.2)
    try:
        el.width, el.height = 1.3, 1.2
    except Exception:
        pass
    bl = N.new("CompositorNodeBlur")
    try:
        bl.size_x, bl.size_y = int(w * 0.15), int(h * 0.15)
    except Exception:
        setv(bl, "Size", (int(w * 0.15), int(h * 0.15)))
    L.new(out(el, "Mask"), sock(bl, "Image"))
    final = mixer(N, L, "MULTIPLY", 0.22, out(sh, "Image"), out(bl, "Image"))
    if hasattr(sc, "compositing_node_group"):
        go = N.new("NodeGroupOutput")
        ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        L.new(final, go.inputs[0])
    else:
        co = N.new("CompositorNodeComposite")
        L.new(final, co.inputs[0])
    sc.render.image_settings.file_format = "JPEG"
    sc.render.image_settings.quality = 90
    sc.render.filepath = dst
    bpy.ops.render.render(write_still=True)
    print("POST", dst)
