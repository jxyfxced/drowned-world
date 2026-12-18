# rdeep: the "3D textures" kit for the update bosses (A-AI 2026-12-14; first made in gulp.py). The boss: "textures seem
# smooth from blender so i still need like 3d textures". A dense voxel copy (0.012-0.02 studs) of each high-poly piece
# gets REAL displacement (plates, scales, feathers, suckers, rust pits, barnacles, folds, wood grain, wire mesh) by
# numpy, then it is baked onto the game mesh: normal + colour (with cavity dirt) + roughness + metal, 1024 maps
# (512 metal) plus 512 copies of all for phones.
import os
import numpy as np
from rlib import *  # noqa: F401,F403  (bpy, bake, img_np, save_np, tick, noise3, smooth, mix, ...)
import rlib


def hash3(c, seed=0.0):
    d = [c @ np.array(v) + seed for v in ([127.1, 311.7, 74.7], [269.5, 183.3, 246.1], [113.5, 271.9, 124.6])]
    return np.stack([np.modf(np.abs(np.sin(x)) * 43758.5453)[0] for x in d], 1)


def worley(P, scale, rand=0.85, seed=0.0):
    """F1, F2 (cell units) and the nearest cell's random id 0..1. Vectorised, 27 neighbour cells."""
    Q = P * scale
    base = np.floor(Q)
    f1 = np.full(len(P), 9.0)
    f2 = np.full(len(P), 9.0)
    idh = np.zeros(len(P))
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                cc = base + np.array([dx, dy, dz])
                hv = hash3(cc, seed)
                d = np.linalg.norm(Q - (cc + 0.5 + (hv - 0.5) * rand), axis=1)
                nearer = d < f1
                f2 = np.where(nearer, f1, np.minimum(f2, d))
                idh = np.where(nearer, hv[:, 0], idh)
                f1 = np.where(nearer, d, f1)
    return f1, f2, idh


def barnacles(P, N, mask, scale=15.0, h=0.07, seed=21.0):
    """Ringed cones with a crater, only where mask; returns (height, crust mask)."""
    b1, _, bid = worley(P, scale, rand=0.7, seed=seed)
    live = (bid > 0.35) * mask
    cone = smooth(0.42, 0.08, b1)
    return live * (h * cone - h * 0.8 * smooth(0.16, 0.0, b1)), live * cone


def pebbles(P, scale, h=0.03, seed=11.0):
    """Domed scales/tubercles; returns (height, crease)."""
    f1, f2, pid = worley(P, scale, rand=0.9, seed=seed)
    e = f2 - f1
    return h * smooth(0.0, 0.3, e) * (0.7 + 0.5 * pid) - h * 0.33 * smooth(0.08, 0.0, e), smooth(0.08, 0.0, e)


def rust(P, scale=6.0):
    """0..1 rust patches + pit depth for metal."""
    r = smooth(0.1, 0.45, noise3(P, scale, octaves=3) + 0.25 * noise3(P, scale * 4.5))
    pit = np.clip(noise3(P, scale * 10), 0, 1) * r
    return r, pit


def deep_copy(o, vox, name=None):
    h = duplicate(o, name or (o.name + "_Deep"))
    remesh(h, vox)
    return h


def bake_deep(lo, his, base, tex=1024, size=1536, ext=0.1, ray=0.2, ao_samples=16, metal=True):
    """Normal + AO + colour + roughness (+ metal) -> <base>_Color/_Normal/_Rough(/_Metal).png and _512 copies."""
    nimg = bake(lo, his, "NORMAL", size, base + "_Normal_full.png", samples=4, extrusion=ext, ray=ray)
    aoimg = bake(lo, his, "AO", size // 2, base + "_AO_full.png", samples=ao_samples, extrusion=ext, ray=ray)
    cimg = bake(lo, his, "EMIT", size, base + "_Col_full.png", attr="Col", samples=2, extrusion=ext, ray=ray, colorspace="sRGB")
    rimg = bake(lo, his, "EMIT", size, base + "_Rough_full.png", attr="Rough", samples=2, extrusion=ext, ray=ray)
    ao = img_np(aoimg)[:, :, :1]
    if ao.shape[0] != size:
        ao = np.repeat(np.repeat(ao, size // ao.shape[0], 0), size // ao.shape[1], 1)
    save_np(img_np(cimg)[:, :, :3] * (0.55 + 0.45 * np.clip(ao, 0, 1)), base + "_Color.png", tex, "sRGB")
    save_np(img_np(nimg)[:, :, :3], base + "_Normal.png", tex, "Non-Color")
    save_np(np.repeat(img_np(rimg)[:, :, :1], 3, 2), base + "_Rough.png", tex, "Non-Color")
    if metal:
        mimg = bake(lo, his, "EMIT", size // 2, base + "_Metal_full.png", attr="Metal", samples=2, extrusion=ext, ray=ray)
        save_np(np.repeat(img_np(mimg)[:, :, :1], 3, 2), base + "_Metal.png", 512, "Non-Color")
    save_512(base)
    for k in ("Normal_full", "AO_full", "Col_full", "Rough_full", "Metal_full"):
        p = base + "_" + k + ".png"
        if os.path.exists(p):
            os.remove(p)
    tick("deep maps")


def look_material(lo, base, metal=True):
    m2 = bpy.data.materials.new("M_" + os.path.basename(base))
    m2.use_nodes = True
    nt = m2.node_tree
    bs = nt.nodes.get("Principled BSDF")

    def tex(p, nc=True):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(p)
        if nc:
            t.image.colorspace_settings.name = "Non-Color"
        return t
    nt.links.new(tex(base + "_Color.png", False).outputs["Color"], bs.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex(base + "_Normal.png").outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
    nt.links.new(tex(base + "_Rough.png").outputs["Color"], bs.inputs["Roughness"])
    if metal and os.path.exists(base + "_Metal.png"):
        nt.links.new(tex(base + "_Metal.png").outputs["Color"], bs.inputs["Metallic"])
    lo.data.materials.clear()
    lo.data.materials.append(m2)


def paint_all(o, col, rough, metal=None):
    paint(o, "Col", np.clip(col, 0, 1))
    paint(o, "Rough", np.repeat(np.clip(rough, 0.05, 1)[:, None], 3, 1))
    if metal is not None:
        paint(o, "Metal", np.repeat(np.clip(metal, 0, 1)[:, None], 3, 1))


def finish(NAME, OUT, REPO, parts, BONES, deep_vox=0.016, lo_vox=0.06, tex=1024, close=None, full=None):
    """parts: dicts {obj, fn(P, N) -> (h, col(N,3), rough(N), metal(N) or None), tris, bone (None = auto weights)}.
    Builds the game mesh (remesh + decimate per part), the deep high poly (remesh at deep_vox + fn's displacement and
    paint), rigs, UVs, bakes the deep maps, exports <OUT>/<NAME>.fbx + maps, the manifest and two preview renders."""
    los, his = [], []
    for d in parts:
        o = d["obj"]
        small = min(o.dimensions) < 0.5
        lo = duplicate(o, o.name + "_Lo")
        if not small:
            remesh(lo, lo_vox, smooth_iters=1, smooth_factor=0.4)
        decimate(lo, d["tris"])
        hi = deep_copy(o, deep_vox * (0.6 if small else 1.0))
        o.hide_render = True  # the source shape stays in the scene: keep it out of the bake and the preview renders
        P, N = verts_np(hi), normals_np(hi)
        h, col, rough, metal = d["fn"](P, N)
        displace(hi, h)
        paint_all(hi, col, rough, metal if metal is not None else np.zeros(len(P)))
        his.append(hi)
        los.append((lo, d.get("bone")))
        tick("deep " + o.name)
    arm = armature(NAME, BONES)
    auto = [lo for lo, b in los if b is None]
    body = join(auto, NAME) if len(auto) > 1 else auto[0]
    skin_auto(body, arm, exclude=("Root",))
    # Guarantee 0 unweighted vertices on disconnected hard-surface / compound parts (e.g. Cartzilla carts/goo)
    deform_bones = [b for b in arm.data.bones if b.name != "Root" and b.use_deform]
    if deform_bones:
        fallback_bone = next((b.name for b in deform_bones if b.name in ("Body", "Hips", "Spine")), deform_bones[0].name)
        fg = body.vertex_groups.get(fallback_bone) or body.vertex_groups.new(name=fallback_bone)
        for v in body.data.vertices:
            if not v.groups or sum(g.weight for g in v.groups) < 0.01:
                fg.add([v.index], 1.0, "REPLACE")
    rest = []
    for lo, b in los:
        if b is not None:
            skin_rigid(lo, arm, b)
            rest.append(lo)
    lo = join([body] + rest, NAME) if rest else body
    select_only(lo)
    bpy.ops.object.shade_smooth()
    bad = limit_weights(lo, 4)
    smart_uv(lo, margin=0.004)
    tick("rig+uv")
    for hh in his:
        hh.hide_render = False
    base = os.path.join(OUT, NAME + "_3d")
    bake_deep(lo, his, base, tex)
    for hh in his:
        hh.hide_render = True
    fbx_material(lo, base, NAME)
    export_fbx([lo], arm, os.path.join(OUT, NAME + ".fbx"))
    write_manifest(os.path.join(REPO, "art", "blender", NAME + "Real.json"), NAME, [lo], BONES,
                   dict(version="update-bosses (3d textures)", unweighted_verts=bad, texture=tex,
                        size_studs=[round(v, 2) for v in lo.dimensions]))
    look_material(lo, base)
    dims = lo.dimensions
    mid = sum((Vector(c) for c in lo.bound_box), Vector()) / 8
    ctr = lo.matrix_world @ mid
    preview(os.path.join(OUT, NAME.lower() + "_full_3d.png"), tuple(ctr), max(dims) * 1.6, size=900)
    if close:
        preview(os.path.join(OUT, NAME.lower() + "_close_3d.png"), close[0], close[1], direction=close[2], size=1100)
    tick("done")
    return lo, arm
