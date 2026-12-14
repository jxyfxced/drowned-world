# surfpbr: real PBR maps for models that only had a flat colour-swatch texture (toy-look step 5, A-AI 2026-12-14).
# The Saucer and the Crate Mimic were made with a 512 palette atlas: every face squashed into one colour square, so no
# normal/roughness detail could live on them. This keeps each mesh, its origin and (crate) its bones exactly, gives the
# textured pieces a real UV unwrap, and bakes per pixel: colour = old swatch colour x surface recipe x AO, normal from the
# recipe bump, roughness, metalness. Pieces that stay glowing / glass (saucer lights, beacon, dome) keep the old UV and
# the old texture (Config.BLENDER_MODELS.Saucer.NoSurface).
#   blender -b --factory-startup --python art/blender/scripts/real/surfpbr.py -- <Saucer|CrateMimic|BldKit> <out_dir>
import sys, os, json
import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rlib  # noqa: E402
import rdetail as rd  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
NAME, OUT = args[0], args[1]
os.makedirs(OUT, exist_ok=True)
UP = os.path.expanduser("~/Documents/SunnyBayUploads")
REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", ".."))
BAKE, TEX = 2048, 1024


def painted(g, p):
    """painted metal: orange-peel, small dents, fine scratches that show bare grey metal"""
    co = g.co()
    peel = g.noise(co, p.get("peel", 14.0), detail=3.0, rough=0.5)
    dd, dc = g.vor(co, p.get("dents", 1.6), "F1", 1.0)
    dent = g.mul(g.ss(dd, 0.35, 0.0), g.ss(g.noise(co, 2.0, detail=1.0), 0.5, 0.62))
    s1 = g.ss(g.noise(g.v("MULTIPLY", co, (1.0, 1.0, 9.0)), 6.0, detail=4.0, rough=0.7, dist=1.5), 0.69, 0.72)
    s2 = g.ss(g.noise(g.v("MULTIPLY", co, (9.0, 1.0, 1.0)), 6.0, detail=4.0, rough=0.7, dist=1.5), 0.70, 0.73)
    scr = g.mul(g.add(s1, s2), g.ss(g.noise(co, 1.3, detail=1.0), 0.42, 0.58))
    grime = g.ss(g.noise(co, 3.0, detail=5.0, rough=0.65), 0.55, 0.75)
    h = g.m("SUBTRACT", g.mul(peel, 0.25), g.add(g.mul(dent, 0.6), g.mul(scr, 0.35)))
    m = g.mul(g.lerp(0.97, 1.03, peel), g.lerp(1.0, 0.86, grime))
    return dict(m=m, tint=(0.42, 0.43, 0.45), t=g.mul(scr, 0.8), h=h,
                r=g.add(g.mul(scr, -0.12), g.mul(grime, 0.18), g.mul(peel, 0.05)), bump=1.0, dist=0.06,
                metal=g.mul(scr, 0.9))


def hull(g, p):
    """riveted hull plating over the painted metal (the Hull piece's origin is the saucer centre): rings of plates
    round the middle, split into n radial panels; dark sunken seams, a rivet row beside each ring seam, every plate a
    slightly different shade (refitted / sun-faded), grime gathering in the seams"""
    base = painted(g, p)
    co = g.co()
    TAU = 6.283185
    x, y = g.sep(co, 0), g.sep(co, 1)
    rad = g.v("LENGTH", g.v("MULTIPLY", co, (1.0, 1.0, 0.0)))
    rw, n = p.get("ring", 2.3), p.get("n", 16)
    ring_i = g.m("FLOOR", g.m("DIVIDE", rad, rw))
    rf = g.m("FRACT", g.m("DIVIDE", rad, rw))
    dr = g.mul(g.m("MINIMUM", rf, g.m("SUBTRACT", 1.0, rf)), rw)  # studs to the nearest ring seam
    ang = g.m("ARCTAN2", y, x)
    # stagger the radial seams ring by ring, like real plating
    aa = g.add(g.mul(ang, n / TAU), g.mul(ring_i, 0.5))
    af = g.m("FRACT", aa)
    da = g.mul(g.m("MINIMUM", af, g.m("SUBTRACT", 1.0, af)), g.mul(rad, TAU / n))
    inner = g.ss(rad, 1.6, 2.1)  # no seams on the small cap in the middle
    seam = g.mul(g.m("MAXIMUM", g.ss(dr, 0.07, 0.02), g.ss(da, 0.07, 0.02)), inner)
    arc = g.mul(ang, rad)
    sp = 0.5
    rf2 = g.m("FRACT", g.m("DIVIDE", arc, sp))
    dal = g.mul(g.m("MINIMUM", rf2, g.m("SUBTRACT", 1.0, rf2)), sp)
    dac = g.m("ABSOLUTE", g.m("SUBTRACT", dr, 0.2))
    rivet = g.mul(g.ss(g.m("SQRT", g.add(g.mul(dal, dal), g.mul(dac, dac))), 0.075, 0.045), inner)
    panel = g.white(ring_i, g.m("FLOOR", aa))
    grime = g.mul(g.ss(dr, 0.35, 0.05), g.ss(g.noise(co, 2.5, detail=3.0), 0.4, 0.65))
    m = g.mul(base["m"], g.lerp(0.92, 1.06, panel))
    m = g.mul(m, g.lerp(1.0, 0.4, seam))
    m = g.mul(m, g.lerp(1.0, 0.8, grime))
    m = g.mul(m, g.lerp(1.0, 1.12, rivet))
    h = g.add(base["h"], g.mul(seam, -1.0), g.mul(rivet, 0.8))
    return dict(m=m, tint=base["tint"], t=base["t"], h=h, r=g.add(base["r"], g.mul(seam, 0.25), g.mul(grime, 0.15),
                g.mul(rivet, -0.1)), bump=1.0, dist=0.07, metal=g.m("MAXIMUM", base["metal"], g.mul(rivet, 0.6)))


def smooth(g, p):
    co = g.co()
    n = g.noise(co, 30.0, detail=2.0)
    return dict(m=g.lerp(0.98, 1.02, n), tint=None, t=0.0, h=g.mul(n, 0.05), r=0.0, bump=0.2, dist=0.004)


REC = dict(rd.RECIPES, painted=painted, hull=hull, smooth=smooth)

# per model: which pieces get the new UV + maps, and which surface each colour gets.
# Regions = (recipe, params, base roughness, base metal, mask) picked in order from the OLD swatch colour (sRGB HSV);
# the first region whose mask is 1 wins, the last one takes the rest.
if NAME == "Saucer":
    SRC = os.path.join(UP, "real6", "v2", "maps", "Saucer2.fbx")
    KEEP = ("Light", "Beacon", "Dome")
    PIECE_REGIONS = {
        "Pilot": [("skin", dict(pores=120.0, wrinkle=30.0, wk=0.25, tint=(0.08, 0.14, 0.05)), 0.45, 0.0, None)],
        "Leg": [("iron", dict(pits=40.0), 0.42, 0.85, None)],
        "Hull": [("hull", {}, 0.3, 0.0, None)],
    }
    DEFAULT = [("painted", {}, 0.3, 0.0, None)]
elif NAME == "BldKit":
    # town dressing kit (Config.BUILDING_DRESS.Meshes, BuildingDressKit.client): the 5 kit FBX that share Bld_Kit.png.
    # All 5 get one shared unwrap, so one set of 4 maps serves them all; each re-exports to its own FBX.
    KIT = dict(AC="Bld_ACUnit", Tank="Bld_WaterTank", Dish="Bld_SatelliteDish", Boarded="Bld_WindowBoarded",
               Laundry="Bld_LaundryLine")
    SRC = UP
    KEEP = ()
    WOOD = ("wood", dict(along=0, grain=6.0, bump=1.0, dist=0.01), 0.75, 0.0, ("hue", 0.02, 0.13, 0.2))
    PIECE_REGIONS = {
        "Boarded": [WOOD, ("iron", dict(pits=40.0), 0.5, 0.7, None)],
        "Laundry": [WOOD, ("cloth", dict(weave=60.0, bump=0.6, dist=0.004), 0.8, 0.0, None)],
        "Tank": [("painted", dict(peel=10.0), 0.4, 0.0, None)],
    }
    DEFAULT = [("painted", {}, 0.35, 0.0, None)]
else:
    SRC = os.path.join(REPO, "art", "blender", "CrateMimic.blend")
    KEEP = ()
    PIECE_REGIONS = {}
    # palette: woods (hue .06-.12), purple legs / gap (.7-.85), pink tongue (.9+), blue-grey corners, cream teeth, eyes
    DEFAULT = [
        ("wood", dict(along=0, grain=6.0), 0.72, 0.0, ("hue", 0.02, 0.128, 0.25)),
        ("leather", dict(scale=60.0), 0.5, 0.0, ("hue", 0.66, 0.88, 0.3)),
        ("flesh", dict(scale=70.0), 0.32, 0.0, ("hue", 0.88, 1.0, 0.3)),
        ("iron", dict(pits=50.0), 0.45, 0.75, ("hue", 0.5, 0.66, 0.12)),
        ("smooth", {}, 0.28, 0.0, None),
    ]


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if NAME == "BldKit":  # buildingkit_src/main.py export axes; each piece named by its Config kind
        for kind, f in KIT.items():
            bpy.ops.import_scene.fbx(filepath=os.path.join(UP, f + ".fbx"), axis_forward="-Z", axis_up="Y")
            new = [o for o in bpy.context.selected_objects if o.type == "MESH"]
            for i, o in enumerate(new):
                o.name = kind if i == 0 else "%s_%d" % (kind, i)
        meshes = [o for o in bpy.data.objects if o.type == "MESH"]
        return meshes, bpy.data.images.load(os.path.join(UP, "Bld_Kit.png"))
    if SRC.endswith(".blend"):
        bpy.ops.wm.open_mainfile(filepath=SRC)
    else:  # same axes as saucer2.py's export, so the re-export lands exactly where the uploaded one was
        bpy.ops.import_scene.fbx(filepath=SRC, axis_forward="Z", axis_up="Y")
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    img = None
    for o in meshes:
        for mat in o.data.materials:
            for n in (mat.node_tree.nodes if mat and mat.use_nodes else []):
                if n.type == "TEX_IMAGE" and n.image:
                    img = img or n.image
    if img is None or img.size[0] == 0:
        img = bpy.data.images.load(os.path.join(UP, "real6", "v2", "maps", "Saucer2.png" if NAME == "Saucer" else "CrateMimic.png"))
    return meshes, img


def regions_for(o):
    for k, v in PIECE_REGIONS.items():
        if o.name.startswith(k):
            return v
    return DEFAULT


def build(o, img, mode, target):
    """mode: col / rough / metal (emission) or normal (bump on a diffuse)"""
    mat = bpy.data.materials.new("S_%s_%s" % (o.name, mode))
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    g = rd._G(nt)
    uv = g.node("ShaderNodeUVMap", uv_map="UVMap")
    tc = g.node("ShaderNodeTexImage", image=img, interpolation="Closest")
    nt.links.new(uv.outputs[0], tc.inputs[0])
    # classify on sRGB values: a second read of the same pixels, without the sRGB -> linear step
    raw = bpy.data.images.get("_raw") or img.copy()
    raw.name = "_raw"
    raw.colorspace_settings.name = "Non-Color"
    tr = g.node("ShaderNodeTexImage", image=raw, interpolation="Closest")
    nt.links.new(uv.outputs[0], tr.inputs[0])
    hsv = g.node("ShaderNodeSeparateColor", mode="HSV")
    nt.links.new(tr.outputs[0], hsv.inputs[0])
    hue, sat = hsv.outputs[0], hsv.outputs[1]
    left, acc = 1.0, None
    for kind, p, r0, m0, mask in regions_for(o):
        R = REC[kind](g, p)
        if mask is None:
            w = left
        else:
            _, lo, hi, smin = mask
            k = g.mul(g.mul(g.ss(hue, lo - 0.01, lo + 0.01), g.ss(hue, hi + 0.01, hi - 0.01)), g.ss(sat, smin - 0.05, smin + 0.05))
            w = g.mul(k, left)
            left = g.m("SUBTRACT", left, w) if not isinstance(left, float) else g.m("SUBTRACT", 1.0, w)
        tint = R["tint"] or (0.0, 0.0, 0.0)
        t = R["t"] if R["tint"] else 0.0
        part = dict(m=R["m"], h=R["h"], r=g.m("ADD", r0, R["r"]), metal=g.m("ADD", m0, R.get("metal", 0.0)), tint=tint, t=t,
                    bump=R["bump"], dist=R["dist"])
        if acc is None:
            acc = {key: (g.mul(val, w) if key in ("m", "h", "r", "metal", "t") else val) for key, val in part.items()}
            acc["tint_w"] = [g.mul(c, g.mul(t, w)) for c in tint]
        else:
            for key in ("m", "h", "r", "metal", "t"):
                acc[key] = g.add(acc[key], g.mul(part[key], w))
            acc["tint_w"] = [g.add(a, g.mul(c, g.mul(t, w))) for a, c in zip(acc["tint_w"], tint)]
            acc["dist"] = max(acc["dist"], part["dist"])
    out = g.node("ShaderNodeOutputMaterial")
    if mode == "normal":
        b = g.node("ShaderNodeBump")
        b.inputs["Strength"].default_value = acc["bump"]
        b.inputs["Distance"].default_value = acc["dist"]
        g.put(b.inputs["Height"], acc["h"])
        bev = g.node("ShaderNodeBevel")  # rounded edges that catch the light on the low-poly pieces
        bev.samples = 8
        bev.inputs["Radius"].default_value = 0.05
        nt.links.new(bev.outputs["Normal"], b.inputs["Normal"])
        bs = g.node("ShaderNodeBsdfDiffuse")
        nt.links.new(b.outputs["Normal"], bs.inputs["Normal"])
        nt.links.new(bs.outputs[0], out.inputs["Surface"])
    else:
        em = g.node("ShaderNodeEmission")
        if mode == "col":
            c = g.v("SCALE", tc.outputs[0], scale=acc["m"])
            # tint toward the weighted tint colour by t (scratches show bare metal, rot greys the wood)
            tw = g.node("ShaderNodeCombineXYZ")
            for i in range(3):
                g.put(tw.inputs[i], g.m("DIVIDE", acc["tint_w"][i], g.m("MAXIMUM", acc["t"], 0.0001)))
            c = g.vlerp(c, tw.outputs[0], g.m("MINIMUM", acc["t"], 1.0))
        elif mode == "rough":
            c = g.m("ADD", acc["r"], 0.0, clamp=True)
        else:
            c = g.m("ADD", acc["metal"], 0.0, clamp=True)
        g.put(em.inputs["Color"], c)
        nt.links.new(em.outputs[0], out.inputs["Surface"])
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = target
    nt.nodes.active = tn
    tn.select = True
    o.data.materials.clear()
    o.data.materials.append(mat)


def unwrap(pieces):
    for ob in bpy.context.view_layer.objects:
        ob.select_set(False)
    for o in pieces:
        uvl = o.data.uv_layers.new(name="PBR")
        o.data.uv_layers.active = uvl
        o.select_set(True)
    bpy.context.view_layer.objects.active = pieces[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004, scale_to_bounds=False)
    try:
        bpy.ops.uv.pack_islands(margin=0.004, rotate=True, shape_method="CONCAVE", scale=True)
    except Exception:
        bpy.ops.uv.pack_islands(margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")


def bake(pieces, img, mode, kind):
    target = bpy.data.images.new("T_" + mode, BAKE, BAKE, alpha=False, float_buffer=True)
    target.colorspace_settings.name = "Non-Color"
    for o in pieces:
        build(o, img, mode, target)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 24 if kind == "AO" else 4
    sc.render.bake.margin = 8
    sc.render.bake.use_selected_to_active = False
    for ob in bpy.context.view_layer.objects:
        ob.select_set(ob in pieces)
    bpy.context.view_layer.objects.active = pieces[0]
    kw = dict(type=kind)
    if kind == "EMIT":
        pass
    elif kind == "NORMAL":
        kw.update(normal_space="TANGENT")
    bpy.ops.object.bake(**kw)
    rlib.tick("bake " + mode)
    return target


def main():
    meshes, img = load()
    for o in meshes:  # a skinned mesh's object scale (fbx) must not shrink the recipe sizes: it's in object space
        o.data.update()
    pieces = [o for o in meshes if not o.name.startswith(KEEP)]
    print("SCALE", [(o.name, tuple(round(v, 3) for v in o.scale)) for o in meshes][:3], flush=True)
    unwrap(pieces)
    home = {o.name: o.location.copy() for o in meshes}
    if NAME == "BldKit":  # spread the kit apart so the AO bake doesn't shade one piece with another
        for i, kind in enumerate(KIT):
            for o in meshes:
                if o.name.split("_")[0] == kind:
                    o.location.x += 30.0 * i
    col = rlib.img_np(bake(pieces, img, "col", "EMIT"))[:, :, :3]
    ao = rlib.img_np(bake(pieces, img, "col", "AO"))[:, :, :1]
    nrm = rlib.img_np(bake(pieces, img, "normal", "NORMAL"))[:, :, :3]
    rough = rlib.img_np(bake(pieces, img, "rough", "EMIT"))[:, :, :1]
    metal = rlib.img_np(bake(pieces, img, "metal", "EMIT"))[:, :, :1]
    col = col * (0.6 + 0.4 * np.clip(ao, 0, 1))
    base = os.path.join(OUT, NAME)
    rlib.save_np(col, base + "_Color.png", TEX, "sRGB")
    rlib.save_np(nrm, base + "_Normal.png", TEX, "Non-Color")
    rlib.save_np(np.repeat(np.clip(rough, 0.05, 1), 3, 2), base + "_Rough.png", TEX, "Non-Color")
    rlib.save_np(np.repeat(np.clip(metal, 0, 1), 3, 2), base + "_Metal.png", TEX, "Non-Color")
    # the new unwrap becomes the mesh's only UV (the export writes UV 0); kept pieces keep the swatch UV + texture
    for o in pieces:
        o.data.uv_layers.remove(o.data.uv_layers["UVMap"])
        o.data.uv_layers["PBR"].name = "UVMap"
        o.data.materials.clear()
    for ob in bpy.context.view_layer.objects:
        ob.select_set(ob.type in ("MESH", "ARMATURE"))
    for o in meshes:
        o.location = home[o.name]
    if NAME == "BldKit":
        for kind in KIT:
            sel = [o for o in meshes if o.name.split("_")[0] == kind]
            for ob in bpy.context.view_layer.objects:
                ob.select_set(ob in sel)
            bpy.context.view_layer.objects.active = sel[0]
            bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, kind + ".fbx"), use_selection=True, object_types={"MESH"},
                                     apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", global_scale=1.0,
                                     axis_forward="-Z", axis_up="Y", bake_anim=False, path_mode="STRIP",
                                     mesh_smooth_type="OFF", use_triangles=True, use_mesh_modifiers=True,
                                     colors_type="NONE", embed_textures=False)
    elif NAME == "Saucer":
        bpy.context.view_layer.objects.active = meshes[0]
        bpy.ops.export_scene.fbx(filepath=base + ".fbx", use_selection=True, object_types={"MESH"},
                                 global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
                                 axis_forward="Z", axis_up="Y", bake_anim=False, mesh_smooth_type="OFF",
                                 use_triangles=True, path_mode="COPY", embed_textures=False)
    else:  # build_crab_lid/rlib.export's settings (the uploaded crate's bones and clips stay valid)
        arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        bpy.context.view_layer.objects.active = arm
        bpy.ops.export_scene.fbx(
            filepath=base + ".fbx", use_selection=True, object_types={"ARMATURE", "MESH"},
            axis_forward="-Z", axis_up="Y", global_scale=1.0, apply_unit_scale=True,
            apply_scale_options="FBX_SCALE_UNITS", bake_space_transform=False,
            bake_anim=False, add_leaf_bones=False, primary_bone_axis="Y", secondary_bone_axis="X",
            use_armature_deform_only=False, mesh_smooth_type="FACE", use_mesh_modifiers=True,
            use_tspace=False, path_mode="COPY", embed_textures=False, use_custom_props=False)
    info = {o.name: dict(loc=[round(v, 4) for v in o.matrix_world.translation], dims=[round(v, 3) for v in o.dimensions],
                         tris=sum(len(p.vertices) - 2 for p in o.data.polygons)) for o in meshes}
    json.dump(dict(name=NAME, src=SRC, pieces=[o.name for o in pieces], keep=[o.name for o in meshes if o not in pieces],
                   meshes=info), open(base + ".json", "w"), indent=1)
    print("RESULT", NAME, len(pieces), "pieces")


main()
