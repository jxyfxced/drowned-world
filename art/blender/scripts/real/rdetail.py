# rdetail: per-PIXEL surface detail for the realism bakes (A-AI, a/realism-2, "push the detail harder").
# Vertex paint on a voxel high poly can't hold a hair strand, a scale edge or a wood fibre. So each high-poly piece can
# carry a procedural recipe (shader nodes in object space) that rlib.bake evaluates per pixel:
#   colour bake  = painted Col attribute x recipe multiplier (+ a tint in creases / rot / pits)
#   rough bake   = painted Rough attribute + recipe roughness offset
#   normal + AO  = a Bump from the recipe height on the high poly's shading normal
# Usage (in a creature script, on the HIGH poly, before bake_set):
#   set_detail(obj, "fur", alt="leather", alt_mask="Bare", scale=110)  # alt replaces the main recipe where mask = 1
# Per-vertex inputs: HairDir (fur flow, vector), ScaleMix (scales: 0 big .. 1 fine), FeatherUV (feathers: x along the
# span, y along the chord), Wet (wood, 0..1), plus any alt_mask. Write them with attr_float / attr_vec.
import bpy, json
import numpy as np


def attr_float(o, name, arr):
    me = o.data
    if name in me.attributes:
        me.attributes.remove(me.attributes[name])
    a = me.attributes.new(name, "FLOAT", "POINT")
    a.data.foreach_set("value", np.asarray(arr, dtype=np.float32).ravel())


def attr_vec(o, name, arr):
    me = o.data
    if name in me.attributes:
        me.attributes.remove(me.attributes[name])
    a = me.attributes.new(name, "FLOAT_VECTOR", "POINT")
    a.data.foreach_set("vector", np.asarray(arr, dtype=np.float32).ravel())


def set_detail(o, kind, alt=None, alt_mask=None, alt_p=None, **params):
    o["detail"] = json.dumps(dict(kind=kind, alt=alt, alt_mask=alt_mask, alt_p=alt_p or {}, p=params))


class _G:
    """Tiny shader-node builder: numbers or sockets everywhere."""

    def __init__(s, nt):
        s.nt = nt

    def node(s, t, **props):
        n = s.nt.nodes.new(t)
        for k, v in props.items():
            setattr(n, k, v)
        return n

    def put(s, sock, v):
        if isinstance(v, bpy.types.NodeSocket):
            s.nt.links.new(v, sock)
            return
        dv = sock.default_value
        n = len(dv) if hasattr(dv, "__len__") else 0
        if isinstance(v, (tuple, list)):
            v = tuple(v)
            sock.default_value = (v + (1.0,))[:n] if n else v[0]
        else:
            sock.default_value = ((v, v, v, 1.0)[:n]) if n else v

    def m(s, op, a, b=0.0, clamp=False):
        n = s.node("ShaderNodeMath", operation=op, use_clamp=clamp)
        s.put(n.inputs[0], a)
        s.put(n.inputs[1], b)
        return n.outputs[0]

    def v(s, op, a, b=None, scale=None):
        n = s.node("ShaderNodeVectorMath", operation=op)
        s.put(n.inputs[0], a)
        if b is not None:
            s.put(n.inputs[1], b)
        if scale is not None:
            s.put(n.inputs["Scale"], scale)
        return n.outputs["Value"] if op in ("DOT_PRODUCT", "LENGTH", "DISTANCE") else n.outputs["Vector"]

    def co(s):
        return s.node("ShaderNodeTexCoord").outputs["Object"]

    def attr(s, name, out="Fac"):
        return s.node("ShaderNodeAttribute", attribute_name=name).outputs[out]

    def noise(s, vec, scale, detail=2.0, rough=0.5, dist=0.0):
        n = s.node("ShaderNodeTexNoise")
        s.put(n.inputs["Vector"], vec)
        s.put(n.inputs["Scale"], scale)
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        n.inputs["Distortion"].default_value = dist
        return n.outputs["Fac"]

    def vor(s, vec, scale, feature="F1", rand=1.0):
        n = s.node("ShaderNodeTexVoronoi", feature=feature)
        s.put(n.inputs["Vector"], vec)
        s.put(n.inputs["Scale"], scale)
        n.inputs["Randomness"].default_value = rand
        col = n.outputs["Color"] if "Color" in n.outputs else n.outputs[0]
        return n.outputs["Distance"], col

    def wave(s, vec, scale, dist=0.0, kind="RINGS", detail=2.0):
        n = s.node("ShaderNodeTexWave", wave_type=kind)
        s.put(n.inputs["Vector"], vec)
        n.inputs["Scale"].default_value = scale
        n.inputs["Distortion"].default_value = dist
        n.inputs["Detail"].default_value = detail
        return n.outputs["Fac"]

    def ss(s, x, e0, e1):
        """smoothstep from e0 to e1 (either order), clamped 0..1"""
        if e0 > e1:
            return s.m("SUBTRACT", 1.0, s.ss(x, e1, e0))
        n = s.node("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP", clamp=True)
        s.put(n.inputs["Value"], x)
        n.inputs["From Min"].default_value = e0
        n.inputs["From Max"].default_value = e1
        return n.outputs["Result"]

    def lerp(s, a, b, t):
        return s.m("ADD", a, s.m("MULTIPLY", s.m("SUBTRACT", b, a), t))

    def vlerp(s, a, b, t):
        return s.v("ADD", a, s.v("SCALE", s.v("SUBTRACT", b, a), scale=t))

    def sep(s, vec, i):
        n = s.node("ShaderNodeSeparateXYZ")
        s.put(n.inputs[0], vec)
        return n.outputs[i]

    def add(s, *xs):
        out = xs[0]
        for x in xs[1:]:
            out = s.m("ADD", out, x)
        return out

    def mul(s, a, b):
        return s.m("MULTIPLY", a, b)


# Each recipe returns dict(m = colour multiplier, tint = linear rgb or None, t = tint amount, h = height 0..1,
#                         r = roughness offset, bump = strength, dist = bump distance in studs)
def _fur(g, p):
    co = g.co()
    d = g.attr("HairDir", "Vector")
    S = p.get("scale", 110.0)
    along = g.v("DOT_PRODUCT", co, d)
    # squeeze the coordinate along the hair: noise turns into strands that follow the flow
    q = g.v("ADD", g.v("SUBTRACT", co, g.v("SCALE", d, scale=along)),
            g.v("SCALE", d, scale=g.mul(along, p.get("along", 0.12))))
    cl_d, cl_c = g.vor(co, p.get("clump", 16.0), "F1", 1.0)
    q = g.v("ADD", q, g.v("SCALE", cl_c, scale=0.03))  # a clump's strands shift together (combed, wet look)
    st = g.ss(g.noise(q, S, detail=2.0, rough=0.5), 0.38, 0.64)
    fine = g.ss(g.noise(q, S * 2.2, detail=1.0), 0.35, 0.7)
    clump = g.ss(cl_d, 0.6, 0.05)  # clump middles high, partings low
    h = g.add(g.mul(g.add(g.mul(st, 0.65), g.mul(fine, 0.35)), 0.6), g.mul(clump, 0.4))
    m = g.lerp(p.get("root", 0.55), p.get("tip", 1.22), h)  # dark roots, light tips
    r = g.lerp(0.06, -0.05, h)
    return dict(m=m, tint=None, t=0.0, h=h, r=r, bump=p.get("bump", 0.8), dist=p.get("dist", 0.006))


def _leather(g, p):  # nose leather, paw pads, lips: cobbled cells, smoother and wetter than fur
    co = g.co()
    e, c = g.vor(co, p.get("scale", 150.0), "DISTANCE_TO_EDGE", 0.9)
    h = g.ss(e, 0.0, 0.14)
    return dict(m=g.lerp(0.65, 1.05, h), tint=None, t=0.0, h=h, r=g.lerp(0.1, -0.1, h), bump=0.7, dist=0.004)


def _scales(g, p):
    co = g.co()
    mixm = g.attr("ScaleMix")  # 0: big scales (head, back), 1: fine (belly, inner legs)
    eb, cb = g.vor(co, p.get("big", 26.0), "DISTANCE_TO_EDGE", 0.85)
    ef, cf = g.vor(co, p.get("fine", 70.0), "DISTANCE_TO_EDGE", 0.85)
    e = g.lerp(eb, ef, mixm)
    crease = g.ss(e, 0.07, 0.0)
    dome = g.ss(e, 0.0, 0.22)
    rnd = g.lerp(g.sep(cb, 0), g.sep(cf, 1), mixm)
    h = g.mul(dome, g.lerp(0.75, 1.0, rnd))
    m = g.mul(g.lerp(1.0, p.get("crease_dark", 0.45), crease), g.lerp(0.88, 1.12, rnd))
    r = g.add(g.mul(crease, 0.2), g.mul(dome, -p.get("sheen", 0.15)))
    return dict(m=m, tint=p.get("grime"), t=g.mul(crease, 0.5), h=h, r=r, bump=p.get("bump", 0.9),
                dist=p.get("dist", 0.01))


def _feathers(g, p):
    uv = g.attr("FeatherUV", "Vector")  # x along the span, y along the chord
    u, vv = g.sep(uv, 0), g.sep(uv, 1)
    N = p.get("count", 22.0)
    fu = g.m("FRACT", g.mul(u, N))  # sawtooth across the span: each feather overlaps the next (a lit step)
    wob = g.mul(g.m("SINE", g.mul(u, N * 6.2832)), 0.18)
    fv = g.m("FRACT", g.add(g.mul(vv, p.get("rows", 4.0)), wob))  # covert rows with rounded ends
    eu = g.ss(fu, 0.0, 0.85)
    ev = g.ss(fv, 0.0, 0.9)
    co = g.co()
    barbs = g.ss(g.noise(g.v("MULTIPLY", co, p.get("barb_axis", (1.0, 12.0, 1.0))), p.get("barb", 60.0), detail=1.0),
                 0.35, 0.7)
    shaft = g.mul(g.ss(g.m("ABSOLUTE", g.m("SUBTRACT", fu, 0.5)), 0.035, 0.0), g.attr("Flight"))
    # flight feathers (primaries, secondaries: Flight = 1) overlap spanwise; coverts lie in scalloped rows
    cov = g.mul(ev, g.lerp(0.6, 1.0, g.ss(g.m("FRACT", g.mul(u, N * 2.0)), 0.0, 0.8)))
    lay = g.lerp(cov, eu, g.attr("Flight"))
    h = g.add(g.mul(lay, 0.75), g.mul(barbs, 0.25))
    m = g.mul(g.lerp(0.7, 1.06, lay), g.lerp(1.0, 1.1, shaft))
    return dict(m=m, tint=None, t=0.0, h=h, r=g.mul(barbs, 0.05), bump=p.get("bump", 0.75), dist=p.get("dist", 0.006))


def _softfeathers(g, p):  # body plumage: small overlapping scallops, soft
    co = g.co()
    e, c = g.vor(g.v("MULTIPLY", co, (1.0, 0.6, 1.0)), p.get("scale", 45.0), "F1", 0.7)
    fl = g.ss(g.noise(co, 180.0, detail=1.0), 0.3, 0.7)
    h = g.add(g.mul(g.ss(e, 0.6, 0.0), 0.7), g.mul(fl, 0.3))
    return dict(m=g.lerp(0.88, 1.04, h), tint=None, t=0.0, h=h, r=0.0, bump=p.get("bump", 0.4), dist=0.004)


def _wood(g, p):
    co = g.co()
    wet = g.attr("Wet")
    ax = p.get("along", 0)  # the axis the planks run along

    def st(k_along, k_across):
        v = [k_across] * 3
        v[ax] = k_along
        return tuple(v)

    grain = g.noise(g.v("MULTIPLY", co, st(0.6, 9.0)), p.get("grain", 9.0), detail=8.0, rough=0.62, dist=0.6)
    fib = g.ss(g.noise(g.v("MULTIPLY", co, st(2.4, 36.0)), 30.0, detail=2.0), 0.35, 0.75)
    rings = g.wave(g.v("MULTIPLY", co, st(0.15, 1.0)), 5.0, dist=7.0, kind="RINGS", detail=3.0)
    ce, cc = g.vor(g.v("MULTIPLY", co, st(1.2, 22.0)), 1.0, "DISTANCE_TO_EDGE", 1.0)
    cmask = g.ss(g.noise(co, 3.5, detail=2.0), 0.5, 0.6)
    crack = g.mul(g.ss(ce, 0.04, 0.0), cmask)
    rotn = g.noise(co, 4.0, detail=4.0, rough=0.6)
    rot = g.ss(rotn, g.lerp(0.68, 0.42, wet), g.lerp(0.78, 0.58, wet)) if False else \
        g.ss(g.add(rotn, g.mul(wet, 0.22)), 0.62, 0.76)
    h = g.m("SUBTRACT", g.add(g.mul(grain, 0.45), g.mul(rings, 0.15), g.mul(fib, 0.2)),
            g.add(g.mul(crack, 0.9), g.mul(rot, 0.3)))
    m = g.mul(g.mul(g.lerp(0.74, 1.14, grain), g.lerp(1.0, 0.84, rings)),
              g.mul(g.lerp(1.0, 0.28, crack), g.lerp(1.0, 0.55, rot)))
    m = g.mul(m, g.lerp(0.94, 1.04, fib))
    r = g.add(g.mul(rot, -0.4), g.mul(crack, 0.1))
    return dict(m=m, tint=p.get("rot_tint", (0.03, 0.045, 0.02)), t=g.mul(rot, 0.45), h=h, r=r,
                bump=p.get("bump", 0.85), dist=p.get("dist", 0.006))


def _iron(g, p):
    co = g.co()
    pd, pc = g.vor(co, p.get("pits", 90.0), "F1", 1.0)
    pmask = g.ss(g.noise(co, 12.0, detail=2.0), 0.38, 0.6)
    pit = g.mul(g.ss(pd, 0.4, 0.12), g.lerp(0.3, 1.0, pmask))
    flake = g.ss(g.noise(co, 35.0, detail=3.0, rough=0.7), 0.5, 0.75)
    h = g.m("SUBTRACT", g.mul(flake, 0.35), g.mul(pit, 0.85))
    m = g.mul(g.lerp(1.0, 0.42, pit), g.lerp(0.9, 1.14, flake))
    return dict(m=m, tint=(0.2, 0.055, 0.015), t=g.mul(pit, 0.45), h=h,
                r=g.add(g.mul(pit, 0.15), g.mul(flake, -0.1)), bump=0.95, dist=0.005)


def _flesh(g, p):  # tongue, gums: papillae and wet sheen streaks
    co = g.co()
    pd, pc = g.vor(co, p.get("scale", 150.0), "F1", 1.0)
    bump = g.ss(pd, 0.45, 0.05)
    sheen = g.ss(g.noise(co, 9.0, detail=2.0), 0.45, 0.65)
    return dict(m=g.lerp(0.88, 1.06, bump), tint=None, t=0.0, h=g.mul(bump, 0.8),
                r=g.add(g.mul(bump, 0.06), g.mul(sheen, -0.08)), bump=0.6, dist=0.004)


RECIPES = dict(fur=_fur, leather=_leather, scales=_scales, feathers=_feathers, softfeathers=_softfeathers,
               wood=_wood, iron=_iron, flesh=_flesh)


def detail_material(o, mode, attr=None):
    """mode 'emit' (attr Col / Rough) or 'normal'. False if the object carries no recipe."""
    spec = o.get("detail")
    if not spec:
        return False
    spec = json.loads(spec)
    mat = bpy.data.materials.new("D_%s_%s%s" % (o.name, mode, attr or ""))
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    g = _G(nt)
    R = RECIPES[spec["kind"]](g, spec["p"])
    if spec.get("alt"):
        A = RECIPES[spec["alt"]](g, spec.get("alt_p") or {})
        k = g.attr(spec["alt_mask"])
        tint = R["tint"] or A["tint"]
        R = dict(m=g.lerp(R["m"], A["m"], k), h=g.lerp(R["h"], A["h"], k), r=g.lerp(R["r"], A["r"], k), tint=tint,
                 t=g.lerp(R["t"] if R["tint"] else 0.0, A["t"] if A["tint"] else 0.0, k), bump=R["bump"],
                 dist=R["dist"])
    out = g.node("ShaderNodeOutputMaterial")
    if mode == "normal":
        b = g.node("ShaderNodeBump")
        b.inputs["Strength"].default_value = R["bump"]
        b.inputs["Distance"].default_value = R["dist"]
        g.put(b.inputs["Height"], R["h"])
        bs = g.node("ShaderNodeBsdfDiffuse")
        nt.links.new(b.outputs["Normal"], bs.inputs["Normal"])
        nt.links.new(bs.outputs[0], out.inputs["Surface"])
    else:
        em = g.node("ShaderNodeEmission")
        if attr == "Rough":
            g.put(em.inputs["Color"], g.m("ADD", g.attr(attr, "Fac"), R["r"], clamp=True))
        else:
            c = g.v("SCALE", g.attr(attr, "Color"), scale=R["m"])
            if R["tint"] is not None:
                c = g.vlerp(c, tuple(R["tint"]), R["t"])
            g.put(em.inputs["Color"], c)
        nt.links.new(em.outputs[0], out.inputs["Surface"])
    o.data.materials.clear()
    o.data.materials.append(mat)
    return True
