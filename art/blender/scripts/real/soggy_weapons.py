# What a Soggy carries (Sunny Bay realism pass 5, A-AI, a/realism-5). Headless:
#   blender -b --factory-startup --python art/blender/scripts/real/soggy_weapons.py -- <out_dir> <repo_root>
# Replaces the toy Studio AI weapons (Config.MUTANTS.Weapons) with things the flood really leaves lying about:
#   Oar.fbx    - a weathered wooden rowing oar, faded red paint on the blade tip, worn grip
#   Pipe.fbx   - a rusty steel water pipe with a threaded collar and an elbow fitting at the end
#   Anchor.fbx - a small rusty boat anchor (ring, stock, curved arms with flukes), algae-stained
# Each stands along +Z (Roblox +Y); MutantService.holdWeapon scales it to Length and holds the -Y end (Flip: +Y end).
# Static meshes, each with its own 512 PBR maps (Shared.Looks.Oar / Pipe / Anchor).
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import rlib
importlib.reload(rlib)
from rlib import *
from rdetail import set_detail, attr_float
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, REPO = argv[0], argv[1]
os.makedirs(OUT, exist_ok=True)
reset()
rng = np.random.default_rng(9)


def export_static(objs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, global_scale=1.0,
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", axis_forward="Z", axis_up="Y",
                             bake_anim=False, mesh_smooth_type="OFF", use_tspace=True, use_triangles=True,
                             path_mode="COPY", embed_textures=True)


def squash(o, sx=1.0, sy=1.0, sz=1.0, about=(0, 0, 0)):
    P = verts_np(o) - np.array(about)
    set_verts(o, P * np.array([sx, sy, sz]) + np.array(about))
    return o


def finish(name, parts, painter, kind, kparams):
    his = []
    for o in parts:
        hh = hi_copy(o, 2)
        c, r = painter(hh)
        paint(hh, "Col", np.clip(c, 0, 1))
        paint(hh, "Rough", np.repeat(np.clip(r, 0.05, 1)[:, None], 3, 1))
        attr_float(hh, "Wet", np.full(len(hh.data.vertices), 0.8))
        set_detail(hh, kind, **kparams)
        his.append(hh)
    lo = join(parts, name)
    smart_uv(lo, margin=0.01)
    base = os.path.join(OUT, name)
    bake_set(lo, his, base, 512, 1024, ext=0.02, ray=0.05)
    fbx_material(lo, base, name)
    export_static([lo], os.path.join(OUT, name + ".fbx"))
    print("WEAPON", name, "tris", tris_of(lo), "dims", [round(v, 2) for v in lo.dimensions])
    for h in his:
        h.hide_render = True
    pbr_preview_material(lo, base)
    return lo


# ------------------------------------------------------------------ oar
shaft = tube("OarShaft", [(0, 0, -1.3), (0, 0, -1.22), (0, 0, -1.0), (0, 0, 0.2), (0, 0, 0.45)],
             [0.06, 0.07, 0.055, 0.05, 0.045], sides=10)
blade = uv_sphere("OarBlade", (0, 0, 0.88), 1.0, (14, 12), scale=(0.17, 0.028, 0.5))
P = verts_np(blade)
t = np.clip((P[:, 2] - 0.38) / 1.0, 0, 1)
P[:, 0] *= 0.55 + 0.6 * smooth(0.0, 0.45, t)  # narrow neck, wide spoon
set_verts(blade, P)


def oar_paint(h):
    P = verts_np(h)
    z = P[:, 2]
    n = noise3(P, 6.0, octaves=3)
    wood = mix(np.tile(srgb((128, 96, 62)), (len(P), 1)), srgb((84, 62, 42)), np.clip(n + 0.4, 0, 1) * 0.6)
    grip = smooth(-1.0, -1.1, z)
    wood = mix(wood, srgb((70, 54, 40)), grip * 0.7)  # dark, worn by hands
    red = smooth(1.0, 1.08, z) * smooth(0.25, 0.0, np.abs(n) - 0.15)  # faded red paint, peeling
    c = mix(wood, srgb((150, 52, 40)), red * 0.85)
    c = mix(c, srgb((80, 96, 60)), smooth(0.2, 0.6, noise3(P + 3, 9.0)) * smooth(0.6, 0.3, z) * 0.25)  # green water stain
    return c, 0.55 - 0.2 * grip - 0.1 * red


oar = finish("Oar", [shaft, blade], oar_paint, "wood", dict(along=2, grain=9.0))
oar.hide_render = True

# ------------------------------------------------------------------ pipe
pipe = tube("Pipe", [(0, 0, -1.3), (0, 0, -1.2), (0, 0, 0.6), (0, 0, 0.75)], [0.075, 0.075, 0.075, 0.075], sides=12)
collar = tube("Collar", [(0, 0, 0.72), (0, 0, 0.78), (0, 0, 0.95)], [0.098, 0.1, 0.098], sides=12)
elbow_pts = [Vector((0, 0, 0.9))]
for k in range(1, 7):
    a = (math.pi / 2) * k / 6
    elbow_pts.append(Vector((0, 0.16 - 0.16 * math.cos(a), 0.9 + 0.16 * math.sin(a))))
elbow_pts.append(elbow_pts[-1] + Vector((0, 0.18, 0)))
elbow = tube("Elbow", elbow_pts, [0.095] * len(elbow_pts), sides=12)
ring = tube("Thread", [(0, 0, -1.3), (0, 0, -1.22)], [0.082, 0.082], sides=12)


def pipe_paint(h):
    P = verts_np(h)
    n = noise3(P, 7.0, octaves=3)
    steel = np.tile(srgb((112, 108, 100)), (len(P), 1))
    rust = smooth(-0.1, 0.35, n + 0.25 * noise3(P + 7, 22.0))
    c = mix(steel, srgb((128, 62, 26)), rust)
    c = mix(c, srgb((70, 34, 16)), smooth(0.4, 0.8, n) * 0.6)  # deep rust
    c = mix(c, srgb((96, 110, 70)), smooth(0.45, 0.8, noise3(P + 2, 4.0)) * 0.3)  # algae film
    return c, 0.45 + 0.35 * rust


pipe_o = finish("Pipe", [pipe, collar, elbow, ring], pipe_paint, "iron", dict(pits=110.0))
pipe_o.hide_render = True

# ------------------------------------------------------------------ anchor
shank = tube("Shank", [(0, 0, -1.05), (0, 0, 0.0), (0, 0, 1.0)], [0.07, 0.062, 0.055], sides=10)
stock = tube("Stock", [(-0.55, 0, 0.78), (0, 0, 0.78), (0.55, 0, 0.78)], [0.045, 0.05, 0.045], sides=8)
knob = [uv_sphere("Knob", (s * 0.57, 0, 0.78), 0.06, (8, 6)) for s in (-1, 1)]
ring_pts = [Vector((0, 0.17 * math.sin(2 * math.pi * k / 14), 1.17 - 0.17 * math.cos(2 * math.pi * k / 14))) for k in range(15)]
ringo = tube("Ring", ring_pts, [0.032] * len(ring_pts), sides=6)
arms = []
for s in (-1, 1):
    pts = []
    for k in range(9):
        a = math.radians(-90 + 70 * k / 8)
        pts.append(Vector((s * 0.55 * (1 + math.sin(a)) , 0, -0.6 + 0.55 * (math.cos(a) - 0) - 0.45)))
    arms.append(tube("Arm", pts, [0.065 - 0.003 * k for k in range(9)], sides=8))
    tip = pts[-1]
    fl = uv_sphere("Fluke", tip + Vector((-s * 0.06, 0, -0.08)), 1.0, (10, 6), scale=(0.16, 0.03, 0.2))
    P = verts_np(fl) - np.array(tip)
    ang = s * math.radians(-28)
    P = np.stack([P[:, 0] * math.cos(ang) - P[:, 2] * math.sin(ang), P[:, 1], P[:, 0] * math.sin(ang) + P[:, 2] * math.cos(ang)], 1)
    set_verts(fl, P + np.array(tip))
    arms.append(fl)
crown = uv_sphere("Crown", (0, 0, -1.05), 0.1, (10, 8))


def anchor_paint(h):
    P = verts_np(h)
    n = noise3(P, 6.0, octaves=3)
    c = mix(np.tile(srgb((92, 46, 22)), (len(P), 1)), srgb((150, 78, 32)), np.clip(n + 0.5, 0, 1))
    c = mix(c, srgb((48, 30, 20)), smooth(0.35, 0.7, noise3(P + 4, 14.0)) * 0.6)
    c = mix(c, srgb((90, 104, 64)), smooth(0.3, 0.7, noise3(P + 1, 3.0)) * 0.3)
    return c, 0.7 + 0.15 * n


anc_parts = [shank, stock, ringo, crown] + knob + arms
anchor = finish("Anchor", anc_parts, anchor_paint, "iron", dict(pits=80.0))
anchor.hide_render = True

for o, nm in ((oar, "oar"), (pipe_o, "pipe"), (anchor, "anchor")):
    o.hide_render = False
    preview(os.path.join(OUT, "weapon_%s.png" % nm), (0, 0, 0), 4.0, direction=(-0.8, -0.5, 0.2))
    o.hide_render = True
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "art", "blender", "SoggyWeapons.blend"), compress=True)
tick("done")
