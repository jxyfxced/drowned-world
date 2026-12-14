# Boats, real PBR looks (a/pbr-boats, A-AI 2026-12-14). Step 2 of the game-wide "toy look" pass (boss: things looked
# like "just a color drawn on a 3D model"; "not cheap still needs to look good", realistic). Same bake as heldpbr.py
# (imports its surface recipes, geometry helpers and finish()), new hull shapes and boat surfaces.
#   blender -b --factory-startup --python art/blender/scripts/real/boatpbr.py -- <out_dir> [Dinghy,JetSki,Airboat]
# Built straight in BoatService's boat space (studs, Roblox axes): bow = -Z, the Hull part's centre = origin, the sea
# sits at y = -0.35 (BoatService HULL_Y = sea + 0.35). The collision parts stay where they are, so each boat's floor
# matches them: Dinghy floor 0.67, Airboat deck 0.57, Jet Ski deck ~0.5. Seats: the Dinghy and Jet Ski keep today's
# seat spots (benches / saddle built to them); the Airboat gets a real high driver chair in front of the engine
# (Config.BOAT_PBR.Airboat.Seats, written by tools/boatpbr-wire.py from boatpbr.json "seats").
# Roblox (x, y, z) -> Blender (-x, z, y) via R(); every helper from heldpbr takes Blender coords.
import sys, os, json, math
import bpy, bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import heldpbr as hp  # noqa: E402  (its argv: <out_dir> [only])
import rlib  # noqa: E402

hp.JSON = "boatpbr.json"
C = hp.C
D = math.radians
WL = -0.35  # waterline, Roblox y in boat space


def R(x, y, z):
    return (-x, z, y)


# ================================================================== boat surfaces
def r_gelcoat(g, s, E):
    """Gelcoat / painted hull: glossy with faint orange peel, chalky fade up top, dirt streaks running down from the
    rail, a scum line at the waterline, antifouling paint (or algae) under it, scuffs on edges and scratches."""
    co = g.co()
    z = g.sep(co, 2)
    peel = g.noise(co, 90.0, detail=1.0)
    blot = g.noise(co, 1.6, detail=4.0)
    streak = g.ss(g.noise(g.v("MULTIPLY", co, (5.0, 5.0, 0.35)), 3.0, detail=4.0, rough=0.6), 0.55, 0.75)
    sheer = s.get("sheer", 1.0)
    streak = g.mul(streak, g.mul(g.ss(z, WL + 0.1, WL + 0.6), g.ss(z, sheer + 0.2, sheer - 0.6)))
    scr = scratches(g, co, 0.7, 9.0)
    base = g.v("SCALE", C(s["rgb"]), scale=g.lerp(0.9, 1.03, blot))
    base = g.vlerp(base, C(s.get("streakc", (120, 104, 82))), g.mul(streak, s.get("streaks", 0.35)))
    base = g.vlerp(base, C(s.get("scuff", (150, 150, 146))), g.add(g.mul(E, s.get("ew", 0.35)), g.mul(scr, 0.35)))
    rough = g.add(s.get("rough", 0.2), g.mul(blot, 0.12), g.mul(streak, 0.25), g.mul(scr, 0.2))
    if s.get("water", True):
        under = g.ss(z, WL + 0.05, WL - 0.03)  # 1 below the waterline
        band = g.mul(g.ss(z, WL - 0.12, WL + 0.02), g.ss(z, WL + 0.2, WL + 0.04))
        band = g.mul(band, g.lerp(0.5, 1.0, g.noise(co, 6.0, detail=3.0)))
        bottom = C(s.get("bottom", (36, 60, 92)))
        base = g.vlerp(base, g.v("SCALE", bottom, scale=g.lerp(0.75, 1.1, blot)), under)
        base = g.vlerp(base, C((86, 90, 52)), g.mul(band, 0.75))
        rough = g.add(rough, g.mul(under, 0.45), g.mul(band, 0.3))
    h = g.add(g.mul(peel, 0.25), g.mul(scr, -0.5))
    return dict(col=base, rough=rough, metal=0.0, h=h, bump=0.35, dist=0.004)


def r_tread(g, s, E):
    """Aluminium tread plate: raised lozenges in a diagonal grid over brushed metal, dirt in the low parts."""
    co = g.co()
    rot = g.node("ShaderNodeVectorRotate", rotation_type="Z_AXIS")
    g.put(rot.inputs["Vector"], co)
    rot.inputs["Angle"].default_value = D(45)
    v = rot.outputs["Vector"]
    wa = g.node("ShaderNodeTexWave", wave_type="BANDS", bands_direction="X")
    g.put(wa.inputs["Vector"], v)
    wa.inputs["Scale"].default_value = s.get("tile", 3.0)
    wb = g.node("ShaderNodeTexWave", wave_type="BANDS", bands_direction="Y")
    g.put(wb.inputs["Vector"], v)
    wb.inputs["Scale"].default_value = s.get("tile", 3.0)
    lump = g.mul(g.ss(wa.outputs["Fac"], 0.7, 0.92), g.ss(wb.outputs["Fac"], 0.35, 0.6))
    st = g.noise(g.v("MULTIPLY", co, (1.0, 40.0, 1.0)), 5.0, detail=3.0)
    dirt = g.mul(g.ss(g.noise(co, 1.5, detail=4.0), 0.45, 0.7), g.m("SUBTRACT", 1.0, lump))
    scr = scratches(g, co, 0.8, 12.0)
    base = g.v("SCALE", C(s["rgb"]), scale=g.lerp(0.88, 1.05, st))
    base = g.vlerp(base, C((236, 238, 240)), g.mul(lump, 0.35))
    base = g.vlerp(base, C((70, 66, 58)), g.mul(dirt, 0.6))
    base = g.vlerp(base, C((240, 240, 242)), g.mul(scr, 0.3))
    rough = g.add(0.38, g.mul(lump, -0.12), g.mul(dirt, 0.35))
    metal = g.m("SUBTRACT", 1.0, g.mul(dirt, 0.7))
    return dict(col=base, rough=rough, metal=metal, h=g.add(g.mul(lump, 1.0), g.mul(scr, -0.3)), bump=0.9, dist=0.03)


scratches = hp.scratches
hp.RECIPE.update(gel=r_gelcoat, tread=r_tread)
hp.SURF.update({
    # dinghy
    "dhull": dict(r="gel", rgb=(244, 243, 236), sheer=2.0, bottom=(150, 40, 36), bevel=0.03),
    "dinside": dict(r="gel", rgb=(226, 224, 214), water=False, streaks=0.5, rough=0.35, bevel=0.03),
    "dstripe": dict(r="gel", rgb=(214, 52, 44), sheer=2.0, rough=0.18, bevel=0.03),
    "rubrail": dict(r="rubber", rgb=(40, 40, 42), rough=0.55, ew=0.2),
    "thwart": dict(r="wood", rgb=(170, 112, 62), along=1, rough=0.4, dark=(76, 42, 18), grain=3.0, bevel=0.02),
    "slat": dict(r="wood", rgb=(160, 112, 70), along=1, rough=0.6, dark=(70, 44, 24), grain=3.0, ew=0.8),
    "oar": dict(r="wood", rgb=(200, 160, 110), along=1, rough=0.45, grain=4.0),
    "cowl": dict(r="plastic", rgb=(30, 32, 36), rough=0.22, ew=0.15, grime=0.15, tex=120.0, bevel=0.04),
    "cowlred": dict(r="paint", rgb=(214, 50, 40), rust=0.0, chip=0.75, under=(220, 220, 220), rough=0.25, bevel=0.04),
    "leg": dict(r="paint", rgb=(52, 56, 62), rust=0.3, chip=0.62, under=(170, 174, 180), rough=0.35),
    "fuelred": dict(r="plastic", rgb=(214, 40, 32), rough=0.45, grime=0.4, ew=0.2),
    "decal": dict(r="plastic", rgb=(24, 26, 30), rough=0.35, ew=0.1, grime=0.1, tex=60.0),
    "cleat": dict(r="steel", rgb=(196, 200, 206), brush=None, rough=0.25, scr=0.4, rust=0.15, shine=0.6),
    "mooring": dict(r="rope", rgb=(232, 222, 196), twist=60.0, rough=0.75),
    # jet ski
    "jyellow": dict(r="gel", rgb=(255, 200, 30), sheer=0.9, bottom=(40, 44, 50), rough=0.16, bevel=0.03),
    "jblue": dict(r="gel", rgb=(22, 104, 210), sheer=0.9, rough=0.16, bevel=0.03),
    "jtop": dict(r="gel", rgb=(255, 200, 30), water=False, streaks=0.15, rough=0.16, bevel=0.03),
    "vinylblue": dict(r="leather", rgb=(24, 70, 150), rough=0.45, light=(90, 140, 210)),
    "vinylblack": dict(r="leather", rgb=(30, 32, 36), rough=0.5, light=(80, 82, 88)),
    "jmat": dict(r="rubber", rgb=(44, 46, 50), knurl=40.0, rough=0.9),
    "screen": dict(r="plastic", tex=400.0, ew=0.0, rgb=(16, 18, 22), rough=0.08),
    "nozzle": dict(r="steel", rgb=(176, 180, 186), brush=1, rough=0.3, rust=0.2, scr=0.6),
    # airboat
    "ahull": dict(r="paint", rgb=(30, 166, 158), rust=0.0, chip=0.7, cs=1.6, under=(186, 190, 196), rough=0.32,
                  bevel=0.03),
    "aorange": dict(r="paint", rgb=(250, 130, 30), rust=0.0, chip=0.68, cs=1.6, under=(186, 190, 196), rough=0.3),
    "abottom": dict(r="gel", rgb=(30, 166, 158), sheer=1.2, bottom=(56, 60, 62), rough=0.32),
    "tread": dict(r="tread", rgb=(178, 182, 188), tile=3.2),
    "galv": dict(r="steel", rgb=(170, 176, 180), brush=None, rough=0.42, rust=0.25, dark=0.15, sd=10.0),
    "engine": dict(r="paint", rgb=(46, 50, 58), rust=0.4, chip=0.64, cs=3.0, under=(120, 124, 130), rough=0.4),
    "valve": dict(r="steel", rgb=(206, 210, 216), brush=1, rough=0.2, scr=0.5, shine=0.6),
    "header": dict(r="steel", rgb=(150, 120, 96), brush=None, rough=0.5, rust=0.5, dark=0.6),
    "radiator": dict(r="steel", rgb=(70, 72, 76), brush=2, rough=0.5, dark=0.4, rust=0.2),
    "seatvinyl": dict(r="leather", rgb=(236, 232, 220), rough=0.4, light=(250, 248, 240)),
})


# ================================================================== hull loft
def side_pt(bw, cy, tw, sy, f):
    return (bw + (tw - bw) * f, cy + (sy - cy) * f)


def ring_open(st, t=0.09, f1=0.55, f2=0.72):
    """One cross-section of an open boat (15 points, Roblox x/y): outside from the left rail over the keel to the right
    rail, then the inside back (the floor, or a flat deck when st has deck)."""
    tw, bw, ky, cy, sy = st["tw"], st["bw"], st["ky"], st["cy"], st["sy"]
    it = max(tw - t, 0.012)
    if st.get("deck"):
        fy, ifl = sy, it * 0.55
    else:
        fy, ifl = st["fy"], min(max(bw - 1.6 * t, 0.01), it * 0.97)
    a1 = side_pt(bw, cy, tw, sy, f1)
    a2 = side_pt(bw, cy, tw, sy, f2)
    bm = (bw * 0.5, ky + (cy - ky) * 0.38)
    return [(-tw, sy), (-a2[0], a2[1]), (-a1[0], a1[1]), (-bw, cy), (-bm[0], bm[1]), (0.0, ky), (bm[0], bm[1]),
            (bw, cy), a1, a2, (tw, sy), (it, sy), (ifl, fy), (-ifl, fy), (-it, sy)]


def ring_closed(st, f1=0.45, f2=0.7):
    """A closed hull with a crowned top deck (Jet Ski): 13 points."""
    tw, bw, ky, cy, sy, cr = st["tw"], st["bw"], st["ky"], st["cy"], st["sy"], st.get("crown", 0.1)
    a1 = side_pt(bw, cy, tw, sy, f1)
    a2 = side_pt(bw, cy, tw, sy, f2)
    bm = (bw * 0.5, ky + (cy - ky) * 0.38)
    return [(-tw, sy), (-a2[0], a2[1]), (-a1[0], a1[1]), (-bw, cy), (-bm[0], bm[1]), (0.0, ky), (bm[0], bm[1]),
            (bw, cy), a1, a2, (tw, sy), (tw * 0.55, sy + cr), (-tw * 0.55, sy + cr)]


def loft(stations, ring_fn, seg_surf, cap_surf, bevel=0.03):
    """Loft the cross-sections (stations sorted stern -> bow, each with z) into one closed hull. seg_surf[k] = the
    surface for the strip between ring points k and k+1; the end caps get cap_surf."""
    rings = [ring_fn(st) for st in stations]
    n = len(rings[0])
    names = []
    for sn in list(seg_surf) + [cap_surf]:
        if sn not in names:
            names.append(sn)
    bm = bmesh.new()
    vr = []
    for st, ring in zip(stations, rings):
        vr.append([bm.verts.new(Vector(R(x, y, st["z"]))) for x, y in ring])
    for i in range(len(vr) - 1):
        for k in range(n):
            f = bm.faces.new((vr[i][k], vr[i][(k + 1) % n], vr[i + 1][(k + 1) % n], vr[i + 1][k]))
            f.material_index = names.index(seg_surf[k])
    for ring in (vr[0], vr[-1]):
        f = bm.faces.new(ring)
        f.material_index = names.index(cap_surf)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    me = bpy.data.meshes.new("hull")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("hull", me)
    bpy.context.scene.collection.objects.link(o)
    rlib.select_only(o)
    if bevel > 0:
        m = o.modifiers.new("b", "BEVEL")
        m.width, m.segments, m.limit_method, m.angle_limit = bevel, 2, "ANGLE", D(35)
        m.harden_normals = False
        bpy.ops.object.modifier_apply(modifier="b")
    o.data.materials.clear()
    for sn in names:
        o.data.materials.append(hp.material(sn))
    hp.PARTS.append(o)
    return o


def lerp_station(stations, z):
    """Hull numbers at any z (linear between stations)."""
    ss = sorted(stations, key=lambda s: s["z"])
    if z <= ss[0]["z"]:
        return ss[0]
    for a, b in zip(ss, ss[1:]):
        if a["z"] <= z <= b["z"]:
            k = (z - a["z"]) / max(b["z"] - a["z"], 1e-6)
            return {key: a[key] + (b[key] - a[key]) * k for key in ("tw", "bw", "ky", "cy", "sy")}
    return ss[-1]


def hull_x(stations, z, y):
    s = lerp_station(stations, z)
    f = (y - s["cy"]) / max(s["sy"] - s["cy"], 1e-6)
    return s["bw"] + (s["tw"] - s["bw"]) * f


def rail(stations, surf, r, dy=0.0, out=0.0, sides=10):
    """A rub rail all round the sheer: left side stern -> bow -> right side stern."""
    ss = sorted(stations, key=lambda s: -s["z"])  # stern first
    pts = [R(-(s["tw"] + out), s["sy"] + dy, s["z"]) for s in ss]
    pts += [R(s["tw"] + out, s["sy"] + dy, s["z"]) for s in reversed(ss[:-1])]
    return hp.tube(pts, [r] * len(pts), surf, sides=sides)


def lettering(text, stations, z0, y, size, surf, side, step=0.62):
    """Registration numbers, one raised vinyl letter at a time, sat on the hull side (follows its curve and flare).
    Both sides cover z0 .. toward the bow and read left to right from outside."""
    adv = [size * step * (0.9 if ch == " " else 1.0) for ch in text]
    total = sum(adv)
    z = z0 if side > 0 else z0 - total  # +x side reads toward the bow, -x side toward the stern
    for ch, a in zip(text, adv):
        zc = z - a / 2 if side > 0 else z + a / 2
        z = z - a if side > 0 else z + a
        if ch == " ":
            continue
        bpy.ops.object.text_add()
        ob = bpy.context.active_object
        ob.data.body = ch
        ob.data.size = size
        ob.data.extrude = 0.008
        ob.data.resolution_u = 2
        ob.data.align_x, ob.data.align_y = "CENTER", "CENTER"
        bpy.ops.object.convert(target="MESH")
        ob = bpy.context.active_object
        st = lerp_station(stations, zc)
        x = hull_x(stations, zc, y)
        dxdz = (hull_x(stations, zc + 0.15, y) - hull_x(stations, zc - 0.15, y)) / 0.3
        k = (st["tw"] - st["bw"]) / max(st["sy"] - st["cy"], 1e-6)
        t_len = Vector((-side * dxdz, 1.0, 0.0)).normalized()   # along the hull (Blender +Y = stern)
        t_up = Vector((-side * k, 0.0, 1.0)).normalized()       # up the flared side
        n = t_len.cross(t_up).normalized()
        if n.x * -side < 0:
            n = -n
        r = -t_len if side > 0 else t_len
        u = n.cross(r).normalized()
        M = Matrix((r, u, n)).transposed().to_4x4()
        ob.matrix_world = Matrix.Translation(Vector(R(side * x, y, zc)) + n * 0.012) @ M
        hp.put(ob, surf, 0, smooth=False)


# ================================================================== the boats
def dinghy():
    # 9-stud fibreglass skiff (bow -5.35 .. transom 3.6) + 15 hp outboard on the transom. Seats as today:
    # driver on the stern bench (top 1.7, z 2.5), rider on the front thwart (top 2.05, z -2.2). Floor = 0.67.
    S = [
        dict(z=3.6, tw=2.0, bw=1.55, ky=-0.6, cy=-0.46, sy=1.9, fy=0.6),
        dict(z=2.0, tw=2.18, bw=1.62, ky=-0.6, cy=-0.44, sy=1.9, fy=0.6),
        dict(z=0.0, tw=2.2, bw=1.6, ky=-0.6, cy=-0.42, sy=1.95, fy=0.6),
        dict(z=-2.0, tw=2.05, bw=1.32, ky=-0.55, cy=-0.3, sy=2.05, fy=0.6),
        dict(z=-3.4, tw=1.6, bw=0.88, ky=-0.38, cy=-0.08, sy=2.2, fy=0.6),
        dict(z=-3.46, tw=1.57, bw=0.85, ky=-0.36, cy=-0.06, sy=2.21, deck=True),
        dict(z=-4.4, tw=1.0, bw=0.42, ky=0.02, cy=0.3, sy=2.35, deck=True),
        dict(z=-5.05, tw=0.38, bw=0.1, ky=0.62, cy=0.8, sy=2.45, deck=True),
        dict(z=-5.35, tw=0.07, bw=0.03, ky=1.12, cy=1.2, sy=2.5, deck=True),
    ]
    O, ST, IN = "dhull", "dstripe", "dinside"
    seg = [O, ST, O, O, O, O, O, O, O, ST, O, IN, IN, IN, IN]
    seg[10] = seg[14] = "thwart"  # varnished gunwale cap
    loft(S, ring_open, seg, O)
    rail(S, "rubrail", 0.075, dy=-0.02, out=0.02)
    # benches: stern seat (driver) and front thwart (rider), with a centre post each
    w = 2 * (hull_x(S, 2.5, 1.65) - 0.1)
    hp.box((w, 1.5, 0.14), R(0, 1.63, 2.6), "thwart", bevel=0.03)
    hp.box((0.16, 1.2, 0.93), R(0, 1.1, 2.6), "dinside", bevel=0.03)
    w = 2 * (hull_x(S, -2.2, 2.0) - 0.1)
    hp.box((w, 0.95, 0.14), R(0, 1.98, -2.2), "thwart", bevel=0.03)
    hp.box((0.16, 0.7, 1.3), R(0, 1.3, -2.2), "dinside", bevel=0.03)
    # floorboards: teak slats on two battens
    for x in (-1.15, -0.58, 0.0, 0.58, 1.15):
        hp.box((0.44, 6.2, 0.06), R(x, 0.69, -0.1), "slat", bevel=0.012)
    for z in (-2.4, 2.2):
        hp.box((2.9, 0.2, 0.05), R(0, 0.635, z), "slat", bevel=0.01)
    # oars along the left side, oarlocks on the rails
    for side in (-1, 1):
        hp.cyl(0.05, 0.22, R(side * 2.12, 2.03, 0.3), "cleat", verts=8)
        hp.torus(0.1, 0.025, R(side * 2.12, 2.18, 0.3), "cleat", rot=(D(90), 0, D(90)), seg=(12, 6))
    # (inside the floor slats: at x -1.55 the blades poked out through the narrowing bow, seen in Studio)
    hp.tube([R(-1.0, 0.82, 1.8), R(-1.0, 0.84, -1.6)], [0.065, 0.065], "oar", sides=8)
    hp.box((0.34, 1.1, 0.06), R(-1.0, 0.8, -2.2), "oar", bevel=0.02)
    hp.tube([R(-0.62, 0.82, 1.9), R(-0.62, 0.84, -1.5)], [0.065, 0.065], "oar", sides=8)
    hp.box((0.34, 1.1, 0.06), R(-0.62, 0.8, -2.1), "oar", bevel=0.02)
    # bow: cleat, coiled bow line, bow eye
    hp.box((0.08, 0.5, 0.08), R(0, 2.42, -4.55), "cleat", bevel=0.03)
    hp.box((0.08, 0.1, 0.12), R(0, 2.36, -4.55), "cleat", bevel=0.02)
    hp.torus(0.34, 0.055, R(0.0, 2.43, -3.85), "mooring", seg=(24, 6), scale=(1, 1.15, 1))
    hp.torus(0.27, 0.055, R(0.0, 2.5, -3.85), "mooring", seg=(24, 6), scale=(1, 1.15, 1))
    hp.torus(0.09, 0.025, R(0, 1.0, -5.22), "cleat", rot=(0, D(90), 0), seg=(12, 6))
    # fuel tank beside the driver's feet
    hp.box((0.62, 0.95, 0.55), R(1.35, 0.98, 1.0), "fuelred", bevel=0.1)
    hp.cyl(0.09, 0.08, R(1.35, 1.29, 0.7), "cowl", verts=12)
    hp.tube([R(1.35, 1.2, 1.45), R(1.0, 0.9, 2.4), R(0.3, 1.9, 3.6)], [0.03] * 3, "cowl", sides=6)
    # the outboard: clamp bracket on the transom, lower and upper cowling, leg, cavitation plate, gearcase, skeg
    hp.box((0.62, 0.3, 0.5), R(0, 1.75, 3.72), "leg", bevel=0.04)
    hp.box((0.6, 0.62, 0.7), R(0, 1.9, 4.05), "leg", bevel=0.06)
    hp.box((0.95, 1.15, 0.55), R(0, 2.45, 4.12), "cowl", bevel=0.14)
    hp.box((0.92, 1.12, 0.5), R(0, 2.95, 4.12), "cowlred", bevel=0.2)
    hp.box((0.28, 0.44, 2.0), R(0, 0.65, 4.15), "leg", bevel=0.08)
    hp.box((0.78, 0.82, 0.05), R(0, 0.0, 4.25), "leg", bevel=0.02)
    hp.tube([R(0, -0.35, 3.92), R(0, -0.35, 4.32)], [0.15, 0.17], "leg", sides=12)
    hp.box((0.06, 0.42, 0.36), R(0, -0.62, 4.12), "leg", bevel=0.015)
    # tiller arm to the driver's right hand, twist grip
    hp.tube([R(0.25, 2.3, 3.75), R(0.7, 2.15, 3.15), R(0.95, 2.05, 2.75)], [0.07, 0.065, 0.06], "cowl", sides=8)
    hp.tube([R(0.95, 2.05, 2.75), R(1.05, 2.02, 2.45)], [0.075, 0.075], "rubber", sides=10)
    # Florida registration on both bows
    for side in (-1, 1):
        lettering("FL 4471 SB", S, -1.55, 1.55, 0.3, "decal", side)
    hp.finish("Dinghy", {"seats": {}, "prop_at": [0, -0.35, 4.42]})


def jetski():
    # 7-stud stand-up-sit-down jet ski (bow -4.0 .. stern 3.0). Seats as today: driver (top 1.2, z 0.7), rider
    # (top 1.6, z 2.0). The handlebars are HelmLook's own (Config.BOAT_HELM, at y 1.6 z -1.3): only the column here.
    S = [
        dict(z=3.0, tw=1.25, bw=0.92, ky=-0.45, cy=-0.3, sy=0.38, crown=0.06),
        dict(z=2.0, tw=1.4, bw=1.0, ky=-0.6, cy=-0.36, sy=0.42, crown=0.08),
        dict(z=0.0, tw=1.4, bw=0.95, ky=-0.6, cy=-0.32, sy=0.46, crown=0.08),
        dict(z=-1.5, tw=1.32, bw=0.8, ky=-0.55, cy=-0.2, sy=0.7, crown=0.16),
        dict(z=-2.6, tw=1.05, bw=0.5, ky=-0.36, cy=0.0, sy=0.88, crown=0.18),
        dict(z=-3.4, tw=0.64, bw=0.22, ky=-0.06, cy=0.25, sy=0.86, crown=0.14),
        dict(z=-3.88, tw=0.22, bw=0.06, ky=0.3, cy=0.44, sy=0.72, crown=0.06),
        dict(z=-4.0, tw=0.05, bw=0.02, ky=0.46, cy=0.5, sy=0.62, crown=0.01),
    ]
    Y, B, T = "jyellow", "jblue", "jtop"
    seg = [Y, B, Y, Y, Y, Y, Y, Y, Y, B, Y, T, T]
    seg[12] = T
    loft(S, ring_closed, seg, Y)
    rail(S, "rubrail", 0.06, dy=-0.03, out=0.01, sides=8)
    # side gunwales round the footwells, rubber foot mats
    for side in (-1, 1):
        hp.tube([R(side * 1.22, 0.5, 2.7), R(side * 1.3, 0.62, 1.2), R(side * 1.28, 0.7, -0.6)], [0.16, 0.18, 0.15],
                T, sides=10, ovals=[(1.0, 0.7)] * 3)
        hp.box((0.62, 2.6, 0.04), R(side * 0.82, 0.52, 0.85), "jmat", bevel=0.01)
    # saddle on its pedestal: top 1.2 at the driver, steps up to 1.6 for the rider
    hp.box((0.9, 3.0, 0.5), R(0, 0.7, 1.1), "cowl", bevel=0.12)
    hp.tube([R(0, 0.84, -0.45), R(0, 0.88, 0.7), R(0, 0.98, 1.45), R(0, 1.27, 2.0), R(0, 1.22, 2.65)],
            [0.3, 0.32, 0.32, 0.33, 0.3], "vinylblue", sides=14,
            ovals=[(1.6, 1.0), (1.85, 1.0), (1.85, 1.0), (1.75, 1.0), (1.6, 1.0)])
    hp.tube([R(0, 1.02, 1.46), R(0, 1.26, 1.86)], [0.2, 0.2], "vinylblack", sides=10, ovals=[(2.6, 1.0)] * 2)
    # hood + console rising to the bars
    hp.tube([R(0, 0.72, -0.5), R(0, 0.98, -1.2), R(0, 0.98, -2.0), R(0, 0.8, -2.8), R(0, 0.68, -3.2)],
            [0.4, 0.5, 0.48, 0.38, 0.22], T, sides=14, ovals=[(1.7, 0.75), (1.7, 0.8), (1.75, 0.8), (1.9, 0.75),
                                                               (2.2, 0.6)])
    hp.box((0.9, 0.5, 0.06), R(0, 1.38, -1.55), "screen", rot=(D(-38), 0, 0), bevel=0.02)  # dash display
    hp.cyl(0.11, 0.42, R(0, 1.4, -1.2), "cowl", rot=(D(-15), 0, 0), verts=12)            # steering column
    for side in (-1, 1):
        hp.tube([R(side * 0.42, 1.25, -1.7), R(side * 0.75, 1.42, -1.85)], [0.025, 0.025], "cowl", sides=6)
        hp.sphere(0.12, R(side * 0.82, 1.45, -1.87), "cowl", scale=(1.3, 0.5, 0.9))
    # stern: jet nozzle, ride plate, grab handle, reboarding step
    hp.tube([R(0, -0.25, 2.75), R(0, -0.25, 3.25)], [0.2, 0.16], "nozzle", sides=14)
    hp.box((1.0, 0.6, 0.05), R(0, -0.47, 2.75), "nozzle", bevel=0.01)
    hp.tube([R(-0.35, 0.45, 2.95), R(-0.32, 0.75, 2.92), R(0.32, 0.75, 2.92), R(0.35, 0.45, 2.95)],
            [0.04] * 4, "cowl", sides=8)
    hp.box((0.6, 0.18, 0.05), R(0, -0.05, 3.12), "cowl", bevel=0.01)
    for side in (-1, 1):
        lettering("FL 2208 JK", S, -1.1, 0.16, 0.2, "decal", side)
    hp.finish("JetSki", {"seats": {}})


def airboat():
    # 12-stud swamp airboat: flat aluminium hull with an up-swept blunt bow, tread-plate deck (0.57), a high driver
    # chair in front of a car engine and the caged prop (BoatView spins the prop: Config.BOAT_PROPS At 0, 3.8, 4.55),
    # twin rudders, three riders on a low bench up front.
    S = [
        dict(z=5.6, tw=3.2, bw=3.0, ky=-0.5, cy=-0.44, sy=1.2, fy=0.55),
        dict(z=3.0, tw=3.25, bw=3.05, ky=-0.5, cy=-0.44, sy=1.2, fy=0.55),
        dict(z=-3.0, tw=3.25, bw=3.05, ky=-0.5, cy=-0.44, sy=1.2, fy=0.55),
        dict(z=-4.5, tw=3.15, bw=2.9, ky=-0.4, cy=-0.34, sy=1.25, fy=0.55),
        dict(z=-5.35, tw=2.95, bw=2.55, ky=-0.05, cy=0.0, sy=1.33, fy=0.55),
        dict(z=-5.42, tw=2.93, bw=2.52, ky=-0.02, cy=0.03, sy=1.34, deck=True),
        dict(z=-6.0, tw=2.55, bw=2.05, ky=0.45, cy=0.5, sy=1.45, deck=True),
        dict(z=-6.3, tw=2.05, bw=1.45, ky=0.95, cy=1.0, sy=1.5, deck=True),
    ]
    A, OR, BOT, TR = "ahull", "aorange", "abottom", "tread"
    seg = [A, OR, A, BOT, BOT, BOT, BOT, BOT, A, OR, A, A, A, A, A]
    seg[11] = seg[13] = A
    seg[12] = TR
    loft(S, lambda st: ring_open(st, t=0.08, f1=0.62, f2=0.82), seg, A)
    rail(S, "aorange", 0.08, dy=0.0, out=0.03)
    # passenger bench (three seats, top 1.6) on a teal box
    hp.box((5.4, 1.05, 0.78), R(0, 0.95, -2.2), A, bevel=0.05)
    hp.box((5.3, 1.0, 0.26), R(0, 1.47, -2.2), "seatvinyl", bevel=0.1)
    # driver chair on its stand: seat top 3.0 at z 1.3, footrest bar, steering stick on the left
    for x in (-0.6, 0.6):
        for z in (0.75, 1.85):
            hp.tube([R(x, 0.57, z), R(x * 0.92, 2.72, z * 0.95 + 0.06)], [0.055, 0.055], "galv", sides=8)
    hp.box((1.35, 1.2, 0.12), R(0, 2.76, 1.3), "galv", bevel=0.02)
    hp.box((1.4, 1.2, 0.26), R(0, 2.88, 1.3), "seatvinyl", bevel=0.1)
    hp.box((1.4, 0.24, 1.15), R(0, 3.62, 1.92), "seatvinyl", rot=(D(-10), 0, 0), bevel=0.1)
    hp.tube([R(-0.62, 1.55, 0.2), R(0.62, 1.55, 0.2)], [0.045, 0.045], "galv", sides=8)
    for x in (-0.6, 0.6):
        hp.tube([R(x, 0.57, 0.75), R(x, 1.55, 0.2)], [0.045, 0.045], "galv", sides=8)
    hp.tube([R(-0.95, 1.9, 1.05), R(-0.95, 3.2, 0.85)], [0.04, 0.04], "galv", sides=8)
    hp.sphere(0.11, R(-0.95, 3.25, 0.84), "cowl")
    # engine stand, engine (block, valve covers, air cleaner, headers), radiator, drive to the prop
    for x in (-0.75, 0.75):
        for z in (2.55, 3.95):
            hp.tube([R(x, 0.57, z), R(x * 0.9, 3.0, z)], [0.06, 0.06], "galv", sides=8)
        hp.tube([R(x * 0.9, 3.0, 2.55), R(x * 0.9, 3.0, 3.95)], [0.06, 0.06], "galv", sides=8)
    hp.box((1.2, 1.5, 0.95), R(0, 3.5, 3.25), "engine", bevel=0.06)
    for side in (-1, 1):
        hp.box((0.42, 1.35, 0.22), R(side * 0.45, 4.1, 3.25), "valve", rot=(0, side * D(-25), 0), bevel=0.06)
        for i in range(3):
            z = 2.8 + i * 0.45
            hp.tube([R(side * 0.62, 3.6, z), R(side * 0.85, 3.55, z), R(side * 0.95, 3.3, z + 0.25),
                     R(side * 0.95, 2.9, 4.15)], [0.06] * 4, "header", sides=8)
    hp.cyl(0.4, 0.2, R(0, 4.42, 3.2), "valve", verts=20, bevel=0.03)
    hp.box((1.35, 0.18, 1.15), R(0, 3.55, 2.45), "radiator", bevel=0.03)
    hp.tube([R(0, 3.75, 3.95), R(0, 3.8, 4.4)], [0.2, 0.14], "engine", sides=12)
    # prop cage: two rings round the prop, rear grille, struts down to the deck and forward to the stand
    cz, cy, cr = 4.55, 3.8, 2.85
    for z in (4.25, 5.0):
        hp.torus(cr, 0.05, R(0, cy, z), "aorange", rot=(D(90), 0, 0), seg=(48, 6))
    for rr in (0.9, 1.9):
        hp.torus(rr, 0.035, R(0, cy, 5.0), "aorange", rot=(D(90), 0, 0), seg=(32, 6))
    for i in range(8):
        a = i * math.pi / 4
        hp.tube([R(0.2 * math.cos(a), cy + 0.2 * math.sin(a), 5.0), R(cr * math.cos(a), cy + cr * math.sin(a), 5.0)],
                [0.035, 0.035], "aorange", sides=6)
        if i % 2 == 0:
            hp.tube([R(cr * math.cos(a + 0.4), cy + cr * math.sin(a + 0.4), 4.25),
                     R(cr * math.cos(a + 0.4), cy + cr * math.sin(a + 0.4), 5.0)], [0.035, 0.035], "aorange", sides=6)
    for side in (-1, 1):
        a = math.radians(-90 + side * 40)
        bx, by = cr * math.cos(a), cy + cr * math.sin(a)
        hp.tube([R(bx * side * side, by, 4.6), R(side * 2.6, 0.57, 4.3)], [0.06, 0.06], "galv", sides=8)
        hp.tube([R(side * 2.1, cy + 1.9, 4.25), R(side * 0.75, 3.0, 2.55)], [0.05, 0.05], "galv", sides=8)
    hp.box((5.6, 0.3, 0.2), R(0, 0.66, 4.3), "galv", bevel=0.02)
    # twin rudders behind the cage + their link bar
    for x in (-0.95, 0.95):
        hp.box((0.06, 0.7, 4.0), R(x, 3.4, 5.55), A, bevel=0.02)
    hp.tube([R(-0.95, 1.6, 5.3), R(0.95, 1.6, 5.3)], [0.035, 0.035], "galv", sides=6)
    for side in (-1, 1):
        lettering("FL 9031 AB", S, -2.6, 0.72, 0.3, "decal", side)
    seats = {"DriverSeat": [0, 2.8, 1.3], "Seat1": [-1.6, 1.4, -2.2], "Seat2": [0, 1.4, -2.2], "Seat3": [1.6, 1.4, -2.2]}
    hp.finish("Airboat", {"seats": seats, "prop_at": [0, cy, cz]})


BOATS = [("Dinghy", dinghy), ("JetSki", jetski), ("Airboat", airboat)]
jp = os.path.join(hp.OUT, hp.JSON)
if os.path.exists(jp):
    hp.INFO.update(json.load(open(jp)))
for nm, fn in BOATS:
    if hp.want(nm):
        fn()
print("BOATPBR DONE", json.dumps({k: v["tris"] for k, v in hp.INFO.items()}))
