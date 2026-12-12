# Building kit library: atlas painter, mesh builder, render + export helpers.
import bpy, bmesh, math, random
import numpy as np
from mathutils import Matrix, Vector, Euler

CELLS = 8          # 8x8 cells
CPX = 128          # px per cell
ATLAS = CELLS * CPX
PAD = 8 / CPX
VW = 0.455         # waterline position inside gradient cells

def hx(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], dtype=np.float32)

FLAT = {
    'trim': 'FFF6E8', 'wood': 'B9773F', 'wood_dark': '7A4A26', 'wood_light': 'D9B48A',
    'drift': 'D8C3A0', 'rope': 'E8C07A', 'metal': 'C9D3DC', 'metal_dark': '5C6B7A',
    'black': '2E2E36', 'rust': 'B5562B', 'roof_red': 'D9534A',
    'roof_teal': '3FA7A0', 'roof_orange': 'E9884A', 'red': 'FF5A4E', 'yellow': 'FFD23F',
    'interior': '2B3A55', 'sign_blue': '2F7DE1', 'green': '6CC24A', 'orange': 'FF9F40', 'tank_blue': '7FB8E0', 'shard': 'BFEAFF',
    'roof_flat': 'D8CCB4', 'grime': '5E7F68', 'blue': '4A86E8', 'shutter_blue': '4F8FD9', 'shutter_green': '58B368',
}
GRAD = {'w_coral': 'F2A7A0', 'w_mint': '9FD8CB', 'w_butter': 'F6E3A1', 'w_sky': 'A7C4F2',
        'w_white': 'F4F1EA', 'w_lilac': 'CDB9EC'}

_cells = {}
_paint = []

def _reg(name, fn):
    i = len(_cells)
    _cells[name] = (i % CELLS, i // CELLS)
    _paint.append((name, fn))

def cell_uv(name):
    cx, cy = _cells[name]
    return cx / CELLS, cy / CELLS

# ---------- painters (cell arrays are [v, u, rgba], v from bottom) ----------
def grid():
    v, u = np.mgrid[0:CPX, 0:CPX].astype(np.float32)
    return (u + 0.5) / CPX, (v + 0.5) / CPX

def solid(c, a=1.0):
    arr = np.zeros((CPX, CPX, 4), np.float32)
    arr[..., :3] = c; arr[..., 3] = a
    return arr

def mix(a, b, t):
    return a * (1 - t) + b * t

def disc(arr, u, v, cu, cv, r, col, a=1.0, sx=1.0):
    d = np.sqrt(((u - cu) * sx) ** 2 + (v - cv) ** 2)
    m = np.clip((r - d) * CPX, 0, 1)[..., None] * a
    arr[..., :3] = arr[..., :3] * (1 - m) + col * m

def box2(arr, u, v, u0, u1, v0, v1, col, a=1.0):
    m = ((u >= u0) & (u <= u1) & (v >= v0) & (v <= v1)).astype(np.float32)[..., None] * a
    arr[..., :3] = arr[..., :3] * (1 - m) + col * m

def p_grad(base):
    def f():
        u, v = grid(); c = hx(base)
        arr = solid(c)
        deep, moss, line = hx('3E5A52'), hx('6E8F74'), hx('46544F')
        tide = mix(c, hx('D9D2BF'), 0.55)
        for i in range(CPX):
            t = v[i, 0]
            if t < VW - 0.015:
                col = mix(deep, moss, min(1, t / (VW - 0.05)))
            elif t < VW + 0.015:
                col = line
            elif t < 0.6:
                col = mix(tide, c, (t - VW) / (0.6 - VW) * 0.35)
            elif t < 0.615:
                col = c * 0.9
            else:
                col = c * (0.97 + 0.05 * (t - 0.615) / 0.385)
            arr[i, :, :3] = col
        return arr
    return f

def p_stain():
    u, v = grid(); arr = solid(hx('FFFFFF'), 0.0)
    for i in range(CPX):
        t = v[i, 0]
        if t < VW - 0.02:
            arr[i, :, :3] = mix(hx('3E5A52'), hx('5E7F68'), t / VW); arr[i, :, 3] = 0.75 - 0.2 * t / VW
        elif t < VW + 0.02:
            arr[i, :, :3] = hx('3F4F4A'); arr[i, :, 3] = 0.85
        elif t < 0.62:
            arr[i, :, :3] = hx('E2DCCB'); arr[i, :, 3] = 0.45 * (1 - (t - VW - 0.02) / (0.62 - VW - 0.02) * 0.6)
        else:
            arr[i, :, 3] = 0.0
    return arr

def p_pile():
    u, v = grid(); arr = solid(hx('B9773F'))
    for k in range(6):
        box2(arr, u, v, k / 6 + 0.02, k / 6 + 0.035, 0, 1, hx('9A6232'))
    rng = np.random.default_rng(3)
    lower = v < VW
    arr[lower, :3] = mix(hx('4E6E5C'), hx('7C9580'), (v[lower] / VW)[..., None])
    box2(arr, u, v, 0, 1, VW - 0.015, VW + 0.015, hx('46544F'))
    for _ in range(26):
        disc(arr, u, v, rng.uniform(0, 1), rng.uniform(0.12, VW - 0.04), rng.uniform(0.025, 0.045), hx('EFE6CF'))
    return arr

def p_barnacle():
    u, v = grid(); arr = solid(hx('EFE6CF'))
    for i in range(CPX):
        t = v[i, 0]
        if t > 0.62: arr[i, :, :3] = hx('6B6259')
        elif t > 0.5: arr[i, :, :3] = hx('CFC3A8')
        elif t < 0.12: arr[i, :, :3] = hx('C9BFA6')
    return arr

def p_stripes(c1, c2, n=6):
    def f():
        u, v = grid(); arr = solid(hx(c1))
        m = (np.floor(u * n) % 2 == 1)
        arr[m, :3] = hx(c2)
        arr[..., :3] *= (0.9 + 0.1 * v)[..., None]
        return arr
    return f

def p_glass():
    u, v = grid(); arr = solid(hx('7CCBF2'))
    arr[..., :3] = mix(hx('4FA6E0'), hx('A8E2FA'), v[..., None])
    for off, w in ((0.0, 0.09), (0.22, 0.04)):
        d = (u + v) - (0.75 + off)
        m = (np.abs(d) < w)
        arr[m, :3] = mix(arr[m, :3], hx('FFFFFF'), 0.7)
    return arr

def p_solar():
    u, v = grid(); arr = solid(hx('6E8FD6'))
    for i in range(6):
        for j in range(4):
            box2(arr, u, v, i / 6 + 0.012, (i + 1) / 6 - 0.012, j / 4 + 0.018, (j + 1) / 4 - 0.018, hx('23459A'))
    d = (u - v)
    arr[np.abs(d - 0.2) < 0.06, :3] = mix(arr[np.abs(d - 0.2) < 0.06, :3], hx('9FC0FF'), 0.5)
    return arr

def p_rustmetal(base):
    def f():
        u, v = grid(); arr = solid(hx(base))
        rng = np.random.default_rng(7)
        for _ in range(5):
            cu, cv, r = rng.uniform(0.1, 0.9), rng.uniform(0.05, 0.5), rng.uniform(0.06, 0.12)
            disc(arr, u, v, cu, cv, r, hx('C9773F'), 0.85)
            disc(arr, u, v, cu, cv, r * 0.55, hx('A0482A'), 0.9)
        for _ in range(6):
            cu = rng.uniform(0.05, 0.95); v1 = rng.uniform(0.4, 0.9)
            m = (np.abs(u - cu) < 0.012) & (v < v1) & (v > v1 - 0.35)
            arr[m, :3] = mix(arr[m, :3], hx('B5562B'), 0.6)
        return arr
    return f

def p_grain(base, dark, nails=True):
    def f():
        u, v = grid(); arr = solid(hx(base))
        for k, vv in enumerate((0.18, 0.37, 0.6, 0.82)):
            m = np.abs(v - vv - 0.03 * np.sin(u * 9 + k)) < 0.012
            arr[m, :3] = hx(dark)
        arr[..., :3] *= (0.92 + 0.08 * v)[..., None]
        if nails:
            for cu in (0.06, 0.94):
                disc(arr, u, v, cu, 0.5, 0.035, hx('4A4A50'))
        return arr
    return f

def p_grain_v(base, dark):
    def f():
        u, v = grid(); arr = solid(hx(base))
        for k, uu in enumerate((0.08, 0.27, 0.41, 0.63, 0.79, 0.93)):
            m = np.abs(u - uu - 0.02 * np.sin(v * 7 + k * 2)) < 0.011
            arr[m, :3] = hx(dark)
        return arr
    return f

def p_shingle(base):
    def f():
        u, v = grid(); c = hx(base); arr = solid(c)
        arr[..., :3] = mix(c * 0.78, c * 1.04, np.clip(v * 1.6, 0, 1)[..., None])
        for k in range(1, 10):
            m = (np.abs(u - k / 10) < 0.008) & (v < 0.55)
            arr[m, :3] = c * 0.62
        box2(arr, u, v, 0, 1, 0, 0.04, c * 0.6)
        return np.clip(arr, 0, 1)
    return f

def p_vent():
    u, v = grid(); arr = solid(hx('EEF2F0'))
    for k in range(9):
        box2(arr, u, v, 0.1, 0.9, 0.12 + k * 0.085, 0.12 + k * 0.085 + 0.04, hx('7B8794'))
    m = (np.abs(u - 0.8) < 0.02) & (v < 0.5)
    arr[m, :3] = mix(arr[m, :3], hx('B5562B'), 0.7)
    return arr

def p_fan():
    u, v = grid(); arr = solid(hx('EEF2F0'))
    disc(arr, u, v, 0.5, 0.5, 0.46, hx('3A3F4A'))
    for a in range(3):
        ang = a * 2 * math.pi / 3
        disc(arr, u, v, 0.5 + 0.2 * math.cos(ang), 0.5 + 0.2 * math.sin(ang), 0.13, hx('9AA6B2'))
    disc(arr, u, v, 0.5, 0.5, 0.08, hx('EEF2F0'))
    for r in (0.25, 0.38):
        d = np.sqrt((u - 0.5) ** 2 + (v - 0.5) ** 2)
        arr[np.abs(d - r) < 0.008, :3] = hx('C9D3DC')
    return arr

def p_door(base):
    def f():
        u, v = grid(); c = hx(base); arr = solid(c)
        for (u0, u1, v0, v1) in ((0.14, 0.46, 0.08, 0.42), (0.54, 0.86, 0.08, 0.42),
                                 (0.14, 0.46, 0.5, 0.9), (0.54, 0.86, 0.5, 0.9)):
            box2(arr, u, v, u0, u1, v0, v1, c * 0.78)
            box2(arr, u, v, u0 + 0.03, u1 - 0.03, v0 + 0.02, v1 - 0.02, c * 0.95)
        return arr
    return f

def p_shirt():
    u, v = grid(); arr = solid(hx('FFFFFF'))
    arr[(np.floor(v * 8) % 2) == 0, :3] = hx('3F7FE0')
    return arr

def p_dots():
    u, v = grid(); arr = solid(hx('FF8FB8'))
    for i in range(4):
        for j in range(4):
            disc(arr, u, v, (i + 0.5 + 0.5 * (j % 2)) / 4 % 1, (j + 0.5) / 4, 0.06, hx('FFFFFF'))
    return arr

def p_towel():
    u, v = grid(); arr = solid(hx('FFD23F'))
    for vv in (0.12, 0.2, 0.8, 0.88):
        box2(arr, u, v, 0, 1, vv - 0.025, vv + 0.025, hx('FF7A3D'))
    return arr

def p_tread():
    u, v = grid(); arr = solid(hx('2E2E36'))
    for k in range(16):
        c = (k + 0.5) / 16
        m = (np.abs((u - c) - 0.25 * np.abs(v - 0.5)) < 0.018) & (np.abs(v - 0.5) < 0.22)
        arr[m, :3] = hx('4B4B55')
    box2(arr, u, v, 0, 1, 0.0, 0.08, hx('3A3A44'))
    return arr

def p_lifering():
    u, v = grid(); arr = solid(hx('FF4B3E'))
    arr[(np.floor(u * 8) % 2) == 1, :3] = hx('FFFFFF')
    return arr

def p_icon_fish():
    u, v = grid(); arr = solid(hx('2F7DE1'))
    disc(arr, u, v, 0.45, 0.5, 0.26, hx('FFFFFF'), sx=0.75)
    m = (u > 0.66) & (u < 0.9) & (np.abs(v - 0.5) < (u - 0.62) * 0.9)
    arr[m, :3] = hx('FFFFFF')
    disc(arr, u, v, 0.33, 0.55, 0.045, hx('2F7DE1'))
    return arr

def p_icon_ice():
    u, v = grid(); arr = solid(hx('2F7DE1'))
    m = (v < 0.55) & (v > 0.1) & (np.abs(u - 0.5) < (v - 0.1) * 0.42)
    arr[m, :3] = hx('E9B36A')
    disc(arr, u, v, 0.5, 0.66, 0.2, hx('FF8FB8'))
    disc(arr, u, v, 0.5, 0.82, 0.05, hx('FF4B3E'))
    return arr

def p_mural():
    # 2:1 panel, so circles are drawn half as wide in u
    u, v = grid(); arr = solid(hx('8FD3FF'))
    arr[..., :3] = mix(hx('FFE9C7'), hx('8FD3FF'), np.clip((v - 0.35) / 0.6, 0, 1)[..., None])
    disc(arr, u, v, 0.72, 0.68, 0.17, hx('FFD23F'), sx=2.0)
    for k, (vv, col) in enumerate(((0.42, '2FA39A'), (0.3, '2F7DE1'), (0.16, '1F5FBF'))):
        m = v < vv + 0.05 * np.sin(u * 2 * math.pi * 3 + k)
        arr[m, :3] = hx(col)
    disc(arr, u, v, 0.25, 0.55, 0.06, hx('FFFFFF'), sx=2.0)
    return arr

def build_cell_table():
    for n, h in FLAT.items():
        _reg(n, (lambda h=h: solid(hx(h))))
    for n, h in GRAD.items():
        _reg(n, p_grad(h))
    _reg('pile', p_pile); _reg('stain', p_stain); _reg('barnacle', p_barnacle)
    _reg('stripes_red', p_stripes('E2483D', 'FFF6E8')); _reg('stripes_teal', p_stripes('2FA39A', 'FFF6E8'))
    _reg('glass', p_glass); _reg('solar', p_solar)
    _reg('rustmetal', p_rustmetal('C9D3DC')); _reg('rust_white', p_rustmetal('EEF2F0'))
    _reg('grain', p_grain('B9773F', '93592C')); _reg('grain_light', p_grain('D9B48A', 'B48A5C'))
    _reg('grain_drift', p_grain_v('D9C29C', 'A88A64'))
    _reg('sh_red', p_shingle('D9534A')); _reg('sh_teal', p_shingle('3FA7A0')); _reg('sh_orange', p_shingle('E9884A'))
    _reg('vent', p_vent); _reg('fan', p_fan)
    _reg('door_teal_p', p_door('2FA39A')); _reg('door_red_p', p_door('D2493F')); _reg('door_yellow_p', p_door('F2C14E'))
    _reg('shirt', p_shirt); _reg('dots', p_dots); _reg('towel', p_towel); _reg('tread', p_tread)
    _reg('lifering', p_lifering); _reg('icon_fish', p_icon_fish); _reg('icon_ice', p_icon_ice); _reg('mural', p_mural)
    assert len(_cells) <= CELLS * CELLS, len(_cells)

def make_atlas(path):
    img = np.zeros((ATLAS, ATLAS, 4), np.float32)
    for name, fn in _paint:
        cx, cy = _cells[name]
        img[cy * CPX:(cy + 1) * CPX, cx * CPX:(cx + 1) * CPX] = np.clip(fn(), 0, 1)
    im = bpy.data.images.new('BuildingKitAtlas', ATLAS, ATLAS, alpha=True)
    im.pixels.foreach_set(img.ravel())
    im.filepath_raw = path; im.file_format = 'PNG'
    im.alpha_mode = 'STRAIGHT'
    im.save()
    return im

# ---------- geometry ----------
def M4(loc=(0, 0, 0), rot=(0, 0, 0)):
    return Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot], 'XYZ').to_matrix().to_4x4()

def yawT(loc, yaw):
    return Matrix.Translation(Vector(loc)) @ Matrix.Rotation(math.radians(yaw), 4, 'Z')

class Model:
    def __init__(self, name, zg=(0.0, 0.0, 10.0)):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new('UVMap')
        self.zg = zg
        self.rng = random.Random(hash(name) & 0xffff)

    # place uv into cell region
    def _cuv(self, cell, u, v, inner=1.0):
        cu, cv = cell_uv(cell)
        span = (1 - 2 * PAD) * inner
        off = PAD + (1 - 2 * PAD) * (1 - inner) / 2
        return Vector((cu + (off + u * span) / CELLS, cv + (off + v * span) / CELLS))

    def _planar(self, tb, cell, inner):
        uvl = tb.loops.layers.uv.active
        co = [v.co for v in tb.verts]
        mn = Vector((min(c[i] for c in co) for i in range(3)))
        mx = Vector((max(c[i] for c in co) for i in range(3)))
        ext = [max(mx[i] - mn[i], 1e-6) for i in range(3)]
        for f in tb.faces:
            n = f.normal; ax = max(range(3), key=lambda i: abs(n[i]))
            a, b = {0: (1, 2), 1: (0, 2), 2: (0, 1)}[ax]
            for l in f.loops:
                c = l.vert.co
                l[uvl].uv = self._cuv(cell, (c[a] - mn[a]) / ext[a], (c[b] - mn[b]) / ext[b], inner)

    def _merge(self, tb, mat, cell, mode, inner=1.0, zg=None):
        uvl = tb.loops.layers.uv.active
        if mode in ('planar', 'flat'):
            self._planar(tb, cell, 0.4 if mode == 'flat' else inner)
        bmesh.ops.transform(tb, matrix=mat, verts=tb.verts)
        if mode == 'zgrad':
            zlo, zw, zhi = zg or self.zg
            for f in tb.faces:
                for l in f.loops:
                    z = l.vert.co.z
                    if z < zw:
                        t = VW * (z - zlo) / max(zw - zlo, 1e-6)
                    else:
                        t = VW + (1 - VW) * (z - zw) / max(zhi - zw, 1e-6)
                    l[uvl].uv = self._cuv(cell, 0.5, min(max(t, 0.0), 1.0))
        elif mode == 'given':
            for f in tb.faces:
                for l in f.loops:
                    u, v = l[uvl].uv
                    l[uvl].uv = self._cuv(cell, u, v)
        vm = {v: self.bm.verts.new(v.co) for v in tb.verts}
        for f in tb.faces:
            try:
                nf = self.bm.faces.new([vm[v] for v in f.verts])
            except ValueError:
                continue
            for a, b in zip(f.loops, nf.loops):
                b[self.uv].uv = a[uvl].uv
        tb.free()

    def _new(self):
        tb = bmesh.new(); tb.loops.layers.uv.new('UVMap'); return tb

    def box(self, cell, size, loc=(0, 0, 0), rot=(0, 0, 0), T=None, bevel=0.08, mode='flat', zg=None):
        tb = self._new()
        bmesh.ops.create_cube(tb, size=1.0)
        bmesh.ops.scale(tb, vec=Vector(size), verts=tb.verts)
        b = min(bevel, min(size) * 0.4) if min(size) >= 0.28 else 0.0
        if b > 0.005:
            bmesh.ops.bevel(tb, geom=list(tb.edges) + list(tb.verts), offset=b, segments=1,
                            affect='EDGES', profile=0.5, clamp_overlap=True)
        bmesh.ops.recalc_face_normals(tb, faces=tb.faces)
        mat = (T or Matrix()) @ M4(loc, rot)
        self._merge(tb, mat, cell, mode, zg=zg)

    def cyl(self, cell, r, h, loc=(0, 0, 0), rot=(0, 0, 0), T=None, n=8, r2=None, mode='flat', zg=None, cap=True):
        tb = self._new()
        bmesh.ops.create_cone(tb, cap_ends=cap, cap_tris=False, segments=n, radius1=r,
                              radius2=r if r2 is None else r2, depth=h, calc_uvs=False)
        mat = (T or Matrix()) @ M4(loc, rot)
        if mode == 'cyl':
            uvl = tb.loops.layers.uv.active
            for f in tb.faces:
                us = []
                for l in f.loops:
                    c = l.vert.co
                    us.append((math.atan2(c.y, c.x) / (2 * math.pi)) % 1.0)
                if max(us) - min(us) > 0.5:
                    us = [u if u > 0.5 else 1.0 for u in us]
                for l, u in zip(f.loops, us):
                    l[uvl].uv = (u, (l.vert.co.z + h / 2) / h)
            mode = 'given'
        self._merge(tb, mat, cell, mode, zg=zg)

    def prism(self, cell, pts, depth, loc=(0, 0, 0), rot=(0, 0, 0), T=None, mode='flat', zg=None, bevel=0.0):
        """Convex polygon pts (x,z) extruded along Y, centred."""
        tb = self._new()
        f_ = [tb.verts.new((x, -depth / 2, z)) for x, z in pts]
        b_ = [tb.verts.new((x, depth / 2, z)) for x, z in pts]
        tb.faces.new(f_[::-1]); tb.faces.new(b_)
        k = len(pts)
        for i in range(k):
            j = (i + 1) % k
            tb.faces.new([f_[i], f_[j], b_[j], b_[i]])
        bmesh.ops.recalc_face_normals(tb, faces=tb.faces)
        if bevel > 0:
            bmesh.ops.bevel(tb, geom=list(tb.edges) + list(tb.verts), offset=bevel, segments=1,
                            affect='EDGES', profile=0.5, clamp_overlap=True)
        self._merge(tb, (T or Matrix()) @ M4(loc, rot), cell, mode, zg=zg)

    def lathe(self, cell, prof, loc=(0, 0, 0), rot=(0, 0, 0), T=None, n=8, mode='given', zg=None):
        """prof: list of (r, z) from bottom to top; r=0 gives a pole."""
        tb = self._new(); uvl = tb.loops.layers.uv.active
        rings = []
        for r, z in prof:
            if r < 1e-4:
                rings.append([tb.verts.new((0, 0, z))])
            else:
                rings.append([tb.verts.new((r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), z)) for i in range(n)])
        m = len(prof)
        for k in range(m - 1):
            A, B = rings[k], rings[k + 1]
            for i in range(n):
                j = (i + 1) % n
                if len(A) == 1 and len(B) == 1: continue
                if len(A) == 1: vs = [A[0], B[i], B[j]]
                elif len(B) == 1: vs = [A[i], A[j], B[0]]
                else: vs = [A[i], A[j], B[j], B[i]]
                f = tb.faces.new(vs)
                for l in f.loops:
                    # u around, v along profile
                    vv = next(kk for kk in (k, k + 1) if l.vert in rings[kk])
                    idx = rings[vv].index(l.vert) if len(rings[vv]) > 1 else (i + 0.5)
                    uu = idx / n
                    if idx == 0 and (i == n - 1): uu = 1.0
                    l[uvl].uv = (uu, vv / (m - 1))
        bmesh.ops.recalc_face_normals(tb, faces=tb.faces)
        self._merge(tb, (T or Matrix()) @ M4(loc, rot), cell, mode, zg=zg)

    def tube(self, cell, pts, radii, n=6, T=None, mode='given', zg=None, caps=True):
        tb = self._new(); uvl = tb.loops.layers.uv.active
        pts = [Vector(p) for p in pts]
        if not isinstance(radii, (list, tuple)): radii = [radii] * len(pts)
        rings = []
        up = Vector((0, 0, 1))
        for k, p in enumerate(pts):
            d = (pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]).normalized()
            ref = up if abs(d.dot(up)) < 0.9 else Vector((1, 0, 0))
            a = d.cross(ref).normalized(); b = d.cross(a).normalized()
            rings.append([tb.verts.new(p + radii[k] * (math.cos(2 * math.pi * i / n) * a + math.sin(2 * math.pi * i / n) * b)) for i in range(n)])
        for k in range(len(pts) - 1):
            for i in range(n):
                j = (i + 1) % n
                f = tb.faces.new([rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]])
                uv = [(i / n, k / (len(pts) - 1)), ((i + 1) / n, k / (len(pts) - 1)),
                      ((i + 1) / n, (k + 1) / (len(pts) - 1)), (i / n, (k + 1) / (len(pts) - 1))]
                for l, t in zip(f.loops, uv): l[uvl].uv = t
        if caps:
            for rg in (rings[0], rings[-1]):
                f = tb.faces.new(rg)
                for l in f.loops: l[uvl].uv = (0.5, 0.5)
        bmesh.ops.recalc_face_normals(tb, faces=tb.faces)
        self._merge(tb, T or Matrix(), cell, mode, zg=zg)

    def torus(self, cell, R, r, loc=(0, 0, 0), rot=(0, 0, 0), T=None, nu=16, nv=8):
        tb = self._new(); uvl = tb.loops.layers.uv.active
        V = [[tb.verts.new(((R + r * math.cos(2 * math.pi * j / nv)) * math.cos(2 * math.pi * i / nu),
                             (R + r * math.cos(2 * math.pi * j / nv)) * math.sin(2 * math.pi * i / nu),
                             r * math.sin(2 * math.pi * j / nv))) for j in range(nv)] for i in range(nu)]
        for i in range(nu):
            for j in range(nv):
                i2, j2 = (i + 1) % nu, (j + 1) % nv
                f = tb.faces.new([V[i][j], V[i2][j], V[i2][j2], V[i][j2]])
                uv = [(i / nu, j / nv), ((i + 1) / nu, j / nv), ((i + 1) / nu, (j + 1) / nv), (i / nu, (j + 1) / nv)]
                for l, t in zip(f.loops, uv): l[uvl].uv = t
        bmesh.ops.recalc_face_normals(tb, faces=tb.faces)
        self._merge(tb, (T or Matrix()) @ M4(loc, rot), cell, 'given')

    def barnacle(self, T, s=1.0):
        prof = [(0.42 * s, -0.08 * s), (0.24 * s, 0.4 * s), (0.13 * s, 0.34 * s), (0.0, 0.22 * s)]
        self.lathe('barnacle', prof, T=T, n=5)

    def finish(self):
        bm = self.bm

        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces: f.smooth = True
        for e in bm.edges:
            if len(e.link_faces) == 2:
                e.smooth = e.calc_face_angle(math.pi) < math.radians(44)
            else:
                e.smooth = False
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new(self.name, me)
        return ob

def tris_of(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)
