# Piece definitions: kit + flooded houses. Front faces -Y (Roblox -Z). 1 unit = 1 stud.
import math
from mathutils import Matrix, Vector
from kitlib import Model, M4, yawT

# ---------------- wall features (local frame: x along wall, z up, -y outward, y=0 wall face) ----------
def trim(M):
    return getattr(M, 'trim', ('trim', 'flat'))

def frame(M, T, w, h, t=0.45, d=0.5):
    c, m = trim(M)
    M.box(c, (w + 2 * t, d, t), (0, -d / 2 + 0.05, h / 2 + t / 2), T=T, mode=m, bevel=0.1)
    M.box(c, (w + 2 * t, d, t), (0, -d / 2 + 0.05, -h / 2 - t / 2), T=T, mode=m, bevel=0.1)
    M.box(c, (t, d, h), (-w / 2 - t / 2, -d / 2 + 0.05, 0), T=T, mode=m, bevel=0.1)
    M.box(c, (t, d, h), (w / 2 + t / 2, -d / 2 + 0.05, 0), T=T, mode=m, bevel=0.1)

def sill(M, T, w, h):
    c, m = trim(M)
    M.box(c, (w + 1.6, 1.0, 0.35), (0, -0.45, -h / 2 - 0.55), T=T, mode=m, bevel=0.1)

def window_glass(M, T, w=4.0, h=5.0, shutters=None, crooked=False):
    frame(M, T, w, h); sill(M, T, w, h)
    M.box('glass', (w + 0.1, 0.12, h + 0.1), (0, -0.1, 0), T=T, mode='planar', bevel=0.0)
    c, m = trim(M)
    M.box(c, (0.22, 0.2, h), (0, -0.25, 0), T=T, mode=m, bevel=0.05)
    M.box(c, (w, 0.2, 0.22), (0, -0.25, 0.25), T=T, mode=m, bevel=0.05)
    if shutters:
        sw = w * 0.55
        for s in (-1, 1):
            rot = (0, 0, 0)
            loc = (s * (w / 2 + 0.45 + sw / 2 + 0.05), -0.2, 0)
            if crooked and s == 1:
                rot = (0, -14, 0); loc = (loc[0] + 0.3, -0.35, -0.5)
            M.box(shutters, (sw, 0.22, h + 0.6), loc, rot, T=T, bevel=0.06)
            for k in range(4):
                z = -h / 2 + (k + 0.7) * (h + 0.4) / 4.4
                M.box(shutters, (sw * 0.8, 0.1, 0.18), (loc[0], loc[1] - 0.14, z + (loc[2])), rot, T=T, bevel=0.0)

def window_broken(M, T, w=4.0, h=5.0):
    frame(M, T, w, h); sill(M, T, w, h)
    M.box('interior', (w + 0.1, 0.12, h + 0.1), (0, -0.04, 0), T=T, bevel=0.0)
    hw, hh = w / 2, h / 2
    shards = [[(-hw, hh), (-hw + 1.7, hh), (-hw + 0.5, hh - 0.9), (-hw, hh - 2.4)],
              [(hw, -hh), (hw, -hh + 1.4), (hw - 1.0, -hh + 0.3), (hw - 2.2, -hh)],
              [(hw, hh), (hw - 0.7, hh), (hw, hh - 0.8)]]
    for pts in shards:
        M.prism('shard', pts, 0.08, (0, -0.16, 0), T=T)
    c, m = trim(M)
    M.box(c, (0.22, 0.2, h * 0.55), (-0.4, -0.3, -h * 0.2), (0, -38, 0), T=T, mode=m, bevel=0.05)
    M.box(c, (w * 0.45, 0.2, 0.22), (hw * 0.55, -0.3, 0.25), (0, 0, 0), T=T, mode=m, bevel=0.05)

def window_boarded(M, T, w=4.0, h=5.0):
    frame(M, T, w, h); sill(M, T, w, h)
    M.box('interior', (w + 0.1, 0.12, h + 0.1), (0, -0.04, 0), T=T, bevel=0.0)
    rng = M.rng
    zs = [h * 0.3, -h * 0.02, -h * 0.33]
    for k, z in enumerate(zs):
        cell = 'grain' if k % 2 == 0 else 'grain_light'
        rot = (0, rng.uniform(-9, 9) if k != 1 else rng.choice((-24, 24)), 0)
        M.box(cell, (w + 1.6, 0.3, 1.05), (rng.uniform(-0.2, 0.2), -0.62 - 0.05 * k, z), rot, T=T, mode='planar', bevel=0.08)

def door(M, T, w=4.0, h=7.5, cell='door_teal_p', knob='yellow'):
    # origin: centre bottom of opening at z=0
    t = 0.45
    c, m = trim(M)
    M.box(c, (w + 2 * t, 0.5, t), (0, -0.2, h + t / 2), T=T, mode=m, bevel=0.1)
    M.box(c, (t, 0.5, h), (-w / 2 - t / 2, -0.2, h / 2), T=T, mode=m, bevel=0.1)
    M.box(c, (t, 0.5, h), (w / 2 + t / 2, -0.2, h / 2), T=T, mode=m, bevel=0.1)
    M.box(cell, (w + 0.05, 0.25, h), (0, -0.1, h / 2), T=T, mode='planar', bevel=0.05)
    M.cyl(knob, 0.2, 0.3, (w / 2 - 0.55, -0.35, h * 0.47), (90, 0, 0), T=T, n=8)
    M.box(c, (w + 2.0, 1.4, 0.4), (0, -0.6, -0.2), T=T, mode=m, bevel=0.1)

def awning(M, T, w=10.0, depth=4.0, drop=1.6, cell='stripes_red', c1='red', c2='trim'):
    # origin: centre of the top back edge, on the wall
    ang = math.degrees(math.atan2(drop, depth))
    L = math.hypot(depth, drop)
    M.box(cell, (w, L, 0.22), (0, -depth / 2, -drop / 2), (ang, 0, 0), T=T, mode='planar', bevel=0.05)
    n = 6
    sw = w / n
    for k in range(n):
        x = -w / 2 + sw * (k + 0.5)
        pts = [(-sw / 2, 0), (sw / 2, 0), (sw / 2, -0.35), (sw * 0.3, -0.75), (0, -0.85), (-sw * 0.3, -0.75), (-sw / 2, -0.35)]
        M.prism(c1 if k % 2 == 0 else c2, pts, 0.12, (x, -depth - 0.02, -drop + 0.05), T=T)
    for s in (-1, 1):
        a = Vector((s * (w / 2 - 0.3), -0.05, -drop - 1.2)); b = Vector((s * (w / 2 - 0.3), -depth + 0.2, -drop + 0.05))
        M.tube('metal_dark', [a, b], 0.08, n=5, T=T)
    M.box('metal_dark', (w, 0.25, 0.3), (0, -0.1, 0.0), T=T, bevel=0.05)

def gutter(M, T, L=8.0, droop=False):
    # origin: back top edge centre (fixes under the roof edge); runs along x
    if droop:
        T = T @ M4((-L / 2, 0, 0), (0, 12, 0)) @ M4((L / 2, 0, 0))
    M.box('rust_white', (L, 0.9, 0.12), (0, -0.55, -0.66), T=T, mode='planar', bevel=0.03)
    M.box('rust_white', (L, 0.12, 0.7), (0, -0.98, -0.36), T=T, mode='planar', bevel=0.03)
    M.box('rust_white', (L, 0.12, 0.7), (0, -0.12, -0.36), T=T, mode='planar', bevel=0.03)
    M.box('trim', (L + 0.1, 0.22, 0.14), (0, -1.0, -0.02), T=T, bevel=0.04)
    for s in (-1, 1):
        M.box('trim', (0.12, 1.0, 0.75), (s * L / 2, -0.55, -0.36), T=T, bevel=0.03)
    k = max(2, int(L / 2.6))
    for i in range(k):
        x = -L / 2 + L * (i + 0.5) / k
        M.box('metal_dark', (0.18, 1.1, 0.1), (x, -0.55, -0.76), T=T, bevel=0.02)
        M.box('metal_dark', (0.18, 0.1, 0.9), (x, -1.06, -0.36), T=T, bevel=0.02)

def wall_barnacles(M, T, length, zw, count, zspan=(-1.6, 0.5)):
    rng = M.rng
    placed = 0
    while placed < count:
        cu = rng.uniform(-length / 2 + 0.6, length / 2 - 0.6)
        cz = zw + rng.uniform(*zspan)
        for _ in range(rng.randint(2, 4)):
            u = cu + rng.uniform(-0.6, 0.6); z = cz + rng.uniform(-0.4, 0.4)
            if abs(u) > length / 2 - 0.3: continue
            s = rng.uniform(0.5, 0.95)
            M.barnacle(T @ M4((u, 0.04, z), (90, 0, rng.uniform(0, 60))), s * 1.3)
            placed += 1

# ---------------- house helpers ----------------
class Walls:
    """Axis-aligned box house body: cx, cy centre, W (x), D (y), z0..z1."""
    def __init__(self, cx, cy, W, D, z0, z1):
        self.cx, self.cy, self.W, self.D, self.z0, self.z1 = cx, cy, W, D, z0, z1

    def T(self, face, u, z, out=0.0):
        cx, cy, W, D = self.cx, self.cy, self.W, self.D
        if face == 'front': return yawT((cx + u, cy - D / 2 - out, z), 0)
        if face == 'back': return yawT((cx - u, cy + D / 2 + out, z), 180)
        if face == 'right': return yawT((cx + W / 2 + out, cy + u, z), 90)
        if face == 'left': return yawT((cx - W / 2 - out, cy - u, z), -90)

    def length(self, face):
        return self.W if face in ('front', 'back') else self.D

def gable_roof(M, cx, cy, W, D, ztop, P, ov, cell, n=5, gcell='w_coral', gmode='zgrad', skip=(), ridge=True, vent=True):
    """Ridge along X. Gable triangle walls fill the attic; shingle rows on both slopes."""
    a = math.atan2(P, D / 2)
    ad = math.degrees(a)
    M.prism(gcell, [(-D / 2, 0), (D / 2, 0), (0, P)], W, (cx, cy, ztop), (0, 0, 90), mode=gmode, bevel=0.06)
    slope = math.hypot(D / 2, P) + ov
    rl = slope / n
    for s in (-1, 1):
        down = Vector((0, s * math.cos(a), -math.sin(a)))
        nrm = Vector((0, s * math.sin(a), math.cos(a)))
        ridge_pt = Vector((cx, cy, ztop + P))
        for i in range(n):
            if (s, i) in skip: continue
            d = (i + 0.5) * rl
            c = ridge_pt + down * d + nrm * (0.2 + (n - 1 - i) * 0.05)
            M.box(cell, (W + 2 * ov, rl * 1.25, 0.32), tuple(c), (-s * ad - s * 3, 0, 0), mode='planar', bevel=0.07)
        # fascia at the eave and barge boards
        e = ridge_pt + down * slope + nrm * 0.05
        M.box('trim', (W + 2 * ov + 0.4, 0.35, 0.6), tuple(e + Vector((0, 0, -0.1))), (-s * ad, 0, 0), bevel=0.08)
        for sx in (-1, 1):
            b = ridge_pt + down * (slope / 2) + nrm * 0.12
            M.box('trim', (0.35, slope + 0.2, 0.7), (cx + sx * (W / 2 + ov + 0.05), b.y, b.z), (-s * ad, 0, 0), bevel=0.08)
    if ridge:
        M.box(cell.replace('sh_', 'roof_'), (W + 2 * ov + 0.3, 0.95, 0.95), (cx, cy, ztop + P + 0.42), (45, 0, 0), bevel=0.12)
    if vent:
        for sx in (-1, 1):
            T = yawT((cx + sx * W / 2, cy, ztop + P * 0.42), 90 * sx)
            M.cyl('trim', 0.75, 0.3, (0, -0.1, 0), (90, 0, 0), T=T, n=10)
            for k in (-0.3, 0.0, 0.3):
                M.box('interior', (0.95, 0.12, 0.12), (0, -0.27, k), T=T, bevel=0.0)
    return a, slope

def railing(M, p0, p1, h=3.0, cell='trim', mode='flat', spacing=0.9):
    p0, p1 = Vector(p0), Vector(p1)
    L = (p1 - p0).length
    d = (p1 - p0).normalized()
    yaw = math.degrees(math.atan2(d.y, d.x))
    mid = (p0 + p1) / 2
    M.box(cell, (L + 0.3, 0.4, 0.3), (mid.x, mid.y, mid.z + h), (0, 0, yaw), mode=mode, bevel=0.08)
    M.box(cell, (L, 0.25, 0.22), (mid.x, mid.y, mid.z + 0.6), (0, 0, yaw), mode=mode, bevel=0.05)
    k = max(1, int(L / spacing))
    for i in range(k + 1):
        p = p0 + d * (L * i / k)
        big = (i == 0 or i == k)
        s = 0.42 if big else 0.18
        M.box(cell, (s, s, h + (0.3 if big else 0)), (p.x, p.y, p.z + h / 2), (0, 0, yaw), mode=mode, bevel=0.04 if not big else 0.08)

def pile_barnacles(M, x, y, r, zw, count):
    rng = M.rng
    for _ in range(count):
        ang = rng.uniform(0, 360); z = zw + rng.uniform(-1.6, 0.3)
        T = yawT((x, y, z), ang) @ M4((0, -r + 0.06, 0), (90, 0, 0))
        M.barnacle(T, rng.uniform(0.45, 0.8))

# =============================== KIT ===============================
def kit_window_frame():
    M = Model('Bld_WindowFrame')
    window_glass(M, M4((0, 0, 3.4)), 4.0, 5.0, shutters='shutter_blue')
    return M, dict(attach='wall', pivot='back face centre (wall side, +Z in Roblox); opening centre 3.4 above the bottom',
                   notes='Glass window with white frame, cross bars, sill and two blue shutters with slats.')

def kit_window_boarded():
    M = Model('Bld_WindowBoarded')
    window_boarded(M, M4((0, 0, 3.4)), 4.0, 5.0)
    return M, dict(attach='wall', pivot='back face centre (wall side)', notes='Window boarded up with three nailed planks over a dark opening.')

def kit_awning():
    M = Model('Bld_Awning')
    awning(M, Matrix(), 10.0, 4.0, 1.6)
    return M, dict(attach='wall', pivot='top back edge (on the wall, above a door or shop window)',
                   notes='Red and white striped shop awning with scalloped valance and two support arms.')

def ac_unit(M, T, s=1.0):
    M.box('roof_flat', (3.8 * s, 3.8 * s, 0.4 * s), (0, 0, 0.2 * s), T=T, bevel=0.08)
    M.box('vent', (3.2 * s, 3.2 * s, 2.6 * s), (0, 0, 1.7 * s), T=T, mode='planar', bevel=0.18 * s)
    M.box('rust_white', (3.3 * s, 3.3 * s, 0.25 * s), (0, 0, 3.05 * s), T=T, mode='planar', bevel=0.08)
    M.cyl('fan', 1.3 * s, 0.14 * s, (0, 0, 3.22 * s), T=T, n=14, mode='planar')
    M.tube('roof_orange', [(1.0 * s, 1.6 * s, 1.2 * s), (1.0 * s, 2.4 * s, 1.2 * s), (1.0 * s, 2.6 * s, 0.4 * s)], 0.12 * s, n=6, T=T)
    M.tube('metal_dark', [(0.4 * s, 1.6 * s, 1.0 * s), (0.4 * s, 2.4 * s, 1.0 * s), (0.4 * s, 2.6 * s, 0.4 * s)], 0.1 * s, n=6, T=T)
    M.box('metal_dark', (0.9 * s, 0.2 * s, 0.9 * s), (1.0 * s, -1.65 * s, 2.2 * s), T=T, bevel=0.05)

def kit_ac():
    M = Model('Bld_ACUnit')
    ac_unit(M, Matrix())
    return M, dict(attach='roof', pivot='bottom centre (stands on a flat roof or the ground beside a wall)',
                   notes='Outdoor AC condenser: slatted sides, fan grille on top, copper pipes out the back, a bit of rust.')

def kit_tank():
    M = Model('Bld_WaterTank')
    water_tank(M, Matrix())
    return M, dict(attach='roof', pivot='bottom centre (feet on a flat roof)',
                   notes='Rooftop water tank on a rusty stand with ladder, bands and a cone lid.')

def water_tank(M, T):
    for sx in (-1, 1):
        for sy in (-1, 1):
            M.box('rustmetal', (0.4, 0.4, 3.6), (sx * 1.6, sy * 1.6, 1.8), mode='planar', bevel=0.06, T=T)
    for sy in (-1, 1):
        M.box('metal_dark', (3.4, 0.18, 0.25), (0, sy * 1.6, 1.2), bevel=0.04, T=T)
    for sx in (-1, 1):
        M.box('metal_dark', (0.18, 3.4, 0.25), (sx * 1.6, 0, 1.2), bevel=0.04, T=T)
    M.box('metal_dark', (4.2, 4.2, 0.35), (0, 0, 3.75), bevel=0.08, T=T)
    M.cyl('tank_blue', 2.0, 4.2, (0, 0, 6.05), n=16, T=T)
    for z in (4.9, 7.2):
        M.cyl('blue', 2.08, 0.35, (0, 0, z), n=16, T=T)
    M.lathe('tank_blue', [(2.05, 8.15), (1.2, 8.9), (0.35, 9.2), (0.0, 9.25)], n=16, mode='flat', T=T)
    M.cyl('blue', 0.4, 0.3, (0, 0, 9.3), n=8, T=T)
    for sx in (-0.5, 0.5):
        M.box('metal', (0.14, 0.14, 5.0), (sx, -2.15, 6.1), bevel=0.03, T=T)
    for k in range(7):
        M.box('metal', (1.0, 0.12, 0.12), (0, -2.15, 3.9 + k * 0.72), bevel=0.0, T=T)
    M.tube('metal_dark', [T @ Vector(v) for v in ((1.2, -1.4, 4.3), (1.2, -1.4, 3.9), (1.2, -2.4, 3.9))], 0.15, n=6)

def kit_dish():
    M = Model('Bld_SatelliteDish')
    M.box('metal_dark', (1.4, 1.4, 0.2), (0, 0, 0.1), bevel=0.05)
    M.cyl('metal', 0.14, 2.0, (0, 0, 1.1), n=8)
    T = M4((0, -0.1, 2.2), (-58, 0, 0))
    M.lathe('trim', [(0.25, -0.05), (1.0, 0.12), (1.7, 0.5), (1.62, 0.56), (0.95, 0.24), (0.0, 0.1)], T=T, n=16, mode='flat')
    M.cyl('metal_dark', 0.3, 0.3, (0, 0, -0.1), T=T, n=8)
    M.tube('metal', [T @ Vector((0, -1.55, 0.5)), T @ Vector((0, 0, 1.9))], 0.06, n=5)
    M.box('metal_dark', (0.35, 0.35, 0.5), tuple(T @ Vector((0, 0, 1.95))), (-58, 0, 0), bevel=0.06)
    M.box('red', (0.38, 0.36, 0.12), tuple(T @ Vector((0, 0, 2.2))), (-58, 0, 0), bevel=0.03)
    return M, dict(attach='roof', pivot='bottom centre (base plate on a roof)', notes='Satellite dish pointing up-forward, feed arm with a red LNB cap.')

def kit_solar():
    M = Model('Bld_SolarPanel')
    tilt = 25
    for sx in (-2.2, 2.2):
        M.box('metal', (0.2, 3.8, 0.2), (sx, 0, 0.1), bevel=0.04)
        M.box('metal', (0.18, 0.18, 0.6), (sx, -1.4, 0.4), bevel=0.03)
        M.box('metal', (0.18, 0.18, 2.0), (sx, 1.4, 1.1), bevel=0.03)
    T = M4((0, 0, 1.25), (tilt, 0, 0))
    M.box('metal_dark', (6.0, 3.6, 0.12), (0, 0, -0.12), T=T, bevel=0.03)
    M.box('solar', (5.8, 3.4, 0.14), (0, 0, 0.02), T=T, mode='planar', bevel=0.0)
    for s in (-1, 1):
        M.box('metal', (6.1, 0.15, 0.25), (0, s * 1.75, 0.03), T=T, bevel=0.03)
        M.box('metal', (0.15, 3.6, 0.25), (s * 3.0, 0, 0.03), T=T, bevel=0.03)
    return M, dict(attach='roof', pivot='bottom centre; low edge faces front (-Z)', notes='Tilted solar panel on an aluminium stand.')

def kit_gutter():
    M = Model('Bld_Gutter')
    gutter(M, Matrix(), 8.0)
    return M, dict(attach='edge', pivot='top back edge centre: put it under the roof eave; runs along X, open side up',
                   notes='Straight 8-stud rain gutter segment with brackets, white with rust spots. Repeat along an eave.')

def kit_laundry():
    M = Model('Bld_LaundryLine')
    for sx in (-5, 5):
        M.box('wood', (0.35, 0.35, 6.4), (sx, 0, 3.2), bevel=0.06)
        M.box('wood', (0.3, 2.0, 0.3), (sx, 0, 6.2), bevel=0.06)
    lines = []
    for sy in (-0.8, 0.8):
        pts = []
        for k in range(9):
            t = k / 8
            pts.append((-5 + 10 * t, sy, 6.15 - 0.7 * math.sin(math.pi * t)))
        M.tube('rope', pts, 0.06, n=5, caps=False)
        lines.append(pts)
    def zat(x):
        t = (x + 5) / 10
        return 6.15 - 0.7 * math.sin(math.pi * t)
    y = -0.8
    # shirt
    x = -3.0; z = zat(x)
    M.box('shirt', (1.8, 0.1, 2.0), (x, y, z - 1.05), (0, 3, 0), mode='planar', bevel=0.03)
    for s in (-1, 1):
        M.box('shirt', (0.9, 0.1, 0.6), (x + s * 1.15, y, z - 0.45), (0, s * -30, 0), mode='planar', bevel=0.03)
    # towel
    x = -0.4; z = zat(x)
    M.box('towel', (1.6, 0.08, 2.6), (x, y, z - 1.3), (0, -2, 0), mode='planar', bevel=0.02)
    # shorts
    x = 1.9; z = zat(x)
    M.box('dots', (1.6, 0.12, 0.7), (x, y, z - 0.4), mode='planar', bevel=0.03)
    for s in (-1, 1):
        M.box('dots', (0.72, 0.12, 1.0), (x + s * 0.42, y, z - 1.2), (0, s * 4, 0), mode='planar', bevel=0.03)
    # sock
    x = 3.6; z = zat(x)
    M.box('red', (0.4, 0.12, 1.1), (x, y, z - 0.6), bevel=0.06)
    M.box('red', (0.75, 0.12, 0.38), (x + 0.2, y, z - 1.05), bevel=0.06)
    for px in (-3.8, -2.2, -1.0, 0.2, 1.3, 2.5, 3.6):
        M.box('yellow' if px < 0 else 'blue', (0.14, 0.22, 0.42), (px, y, zat(px) - 0.05), bevel=0.03)
    return M, dict(attach='ground', pivot='bottom centre (on a flat roof, balcony or yard)',
                   notes='Two T-posts with two sagging ropes; striped shirt, yellow towel, polka-dot shorts and a red sock pegged on.')

def kit_tire():
    M = Model('Bld_Tire')
    M.torus('tread', 1.25, 0.52, (0, 0, 0.52), nu=18, nv=8)
    M.cyl('metal_dark', 0.85, 0.3, (0, 0, 0.45), n=12)
    for a in (20, 140, 250):
        T = yawT((0, 0, 0.75), a) @ M4((1.25, 0, 0.3), (0, 0, 0))
        M.barnacle(T, 0.55)
    return M, dict(attach='ground', pivot='bottom centre; floats flat on the water or lies on a roof', notes='Old car tyre lying flat, tread pattern, a few barnacles.')

def kit_drift():
    M = Model('Bld_Driftwood')
    pts, rad = [], []
    for k in range(8):
        t = k / 7
        pts.append((-2.6 + 5.6 * t, 0.18 * math.sin(t * 3.0), 0.55 + 0.06 * math.sin(t * 4)))
        rad.append(0.62 - 0.26 * t)
    rad[0] = 0.7
    M.tube('grain_drift', pts, rad, n=9)
    M.cyl('wood_light', 0.62, 0.12, (-2.62, 0, 0.55), (0, 90, 0), n=9)   # sawn/rounded end
    M.cyl('wood_light', 0.34, 0.12, (3.02, 0.1, 0.55), (0, 90, 0), n=9)
    for ang, ln in ((40, 1.5), (160, 1.3), (260, 1.2)):   # root stubs at the thick end
        d = Vector((0, math.cos(math.radians(ang)), math.sin(math.radians(ang)) * 0.6))
        p0 = Vector((-2.2, 0, 0.55)); p1 = p0 + Vector((-0.7, 0, 0)) + d * ln
        M.tube('grain_drift', [p0, p1], [0.34, 0.18], n=6)
    M.tube('grain_drift', [(0.6, 0.15, 0.9), (1.1, -0.2, 1.7), (1.25, -0.3, 2.0)], [0.3, 0.22, 0.14], n=6)
    return M, dict(attach='ground', pivot='bottom centre; floats on the water or lies on a beach', notes='Bleached driftwood log with a root end and one broken branch.')

def kit_stain():
    M = Model('Bld_FloodStain')
    import bmesh
    tb = M._new(); uvl = tb.loops.layers.uv.active
    vs = [tb.verts.new(p) for p in ((-4, -0.03, 0), (4, -0.03, 0), (4, -0.03, 4), (-4, -0.03, 4))]
    f = tb.faces.new(vs)
    for l in f.loops: l[uvl].uv = (0.5, l.vert.co.z / 4)
    bmesh.ops.recalc_face_normals(tb, faces=tb.faces)
    if f.normal.y > 0: f.normal_flip()
    M._merge(tb, Matrix(), 'stain', 'given')
    return M, dict(attach='wall', pivot='bottom centre of the strip, 0.03 in front of the wall; single-sided, faces -Z',
                   notes='Flood waterline decal strip: grime below, dark waterline at 1.8 up (45%), lighter tide band above, see-through top. '
                         'Tiles sideways (only changes with height); stretch X to any wall length. Uses PNG alpha.',
                   waterline_y=1.82)

# =============================== HOUSES ===============================
def house_bungalow():
    zw = 4.5
    M = Model('Bld_Bungalow', zg=(0.0, zw, 12.0))
    M.trim = ('w_white', 'zgrad')
    W, D = 24.0, 18.0
    M.box('grime', (W + 1.2, D + 1.2, 1.0), (0, 0, 0.5), bevel=0.12)
    M.box('w_coral', (W, D, 10.0), (0, 0, 6.0), mode='zgrad', bevel=0.15)
    wl = Walls(0, 0, W, D, 1.0, 11.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            M.box('w_white', (0.7, 0.7, 10.2), (sx * W / 2, sy * D / 2, 6.0), mode='zgrad', bevel=0.12)
    M.box('w_white', (W + 0.5, D + 0.5, 0.6), (0, 0, 10.8), mode='zgrad', bevel=0.12)
    gable_roof(M, 0, 0, W, D, 11.0, 6.0, 1.2, 'sh_red', n=5, gcell='w_coral')
    # front: door + windows
    door(M, wl.T('front', 0, 1.2), 4.0, 7.4, 'door_teal_p')
    window_boarded(M, wl.T('front', -7.5, 6.6), 4.0, 4.6)
    window_glass(M, wl.T('front', 7.5, 6.6), 4.0, 4.6, shutters='shutter_blue', crooked=True)
    # little porch roof over the door
    Tp = wl.T('front', 0, 9.6)
    M.box('sh_red', (6.4, 3.2, 0.3), (0, -1.5, 0.0), (-16, 0, 0), T=Tp, mode='planar', bevel=0.06)
    M.box('trim', (6.6, 0.3, 0.45), (0, -3.05, -0.45), T=Tp, bevel=0.06)
    for sx in (-2.9, 2.9):
        M.box('w_white', (0.4, 0.4, 8.8), (sx, -2.9, -4.8), T=Tp, mode='zgrad', bevel=0.08)
    # sides and back
    window_glass(M, wl.T('right', 0, 6.6), 4.0, 4.6)
    window_broken(M, wl.T('left', 2.5, 6.6), 4.0, 4.6)
    window_broken(M, wl.T('back', -6, 6.6), 4.0, 4.6)
    window_boarded(M, wl.T('back', 6, 6.6), 4.0, 4.6)
    gutter(M, wl.T('front', 6.0, 11.0, out=1.1), 11.0)
    gutter(M, wl.T('front', -6.0, 11.0, out=1.1), 11.0, droop=True)
    # TV antenna
    M.cyl('metal', 0.1, 4.5, (-7, 0, 18.5), n=6)
    for k, w in enumerate((3.0, 2.3, 1.6)):
        M.box('metal', (w, 0.1, 0.1), (-7, 0, 19.5 + k * 0.9), bevel=0.0)
    for f in ('front', 'back', 'left', 'right'):
        wall_barnacles(M, wl.T(f, 0, 0), wl.length(f), zw, 10)
    return M, dict(attach='ground', pivot='bottom centre (bottom of the foundation)', waterline_y=zw,
                   notes='Pastel coral bungalow, red shingle roof, teal front door with a little porch roof, '
                         'one boarded and one shuttered window at the front, broken windows behind, a drooping gutter and a TV antenna. '
                         'Sink it so the sea is at waterline_y.')

def house_twostorey():
    zw = 6.0
    M = Model('Bld_TwoStorey', zg=(0.0, zw, 22.0))
    M.trim = ('w_white', 'zgrad')
    W, D = 22.0, 18.0
    M.box('grime', (W + 1.2, D + 1.2, 1.0), (0, 0, 0.5), bevel=0.12)
    M.box('w_mint', (W, D, 20.0), (0, 0, 11.0), mode='zgrad', bevel=0.15)
    wl = Walls(0, 0, W, D, 1.0, 21.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            M.box('w_white', (0.7, 0.7, 20.2), (sx * W / 2, sy * D / 2, 11.0), mode='zgrad', bevel=0.12)
    M.box('w_white', (W + 0.5, D + 0.5, 0.6), (0, 0, 11.2), mode='zgrad', bevel=0.12)
    M.box('w_white', (W + 0.5, D + 0.5, 0.6), (0, 0, 20.8), mode='zgrad', bevel=0.12)
    gable_roof(M, 0, 0, W, D, 21.0, 6.5, 1.2, 'sh_teal', n=5, gcell='w_mint')
    # ground floor
    door(M, wl.T('front', 0, 1.2), 4.0, 7.4, 'door_red_p')
    window_boarded(M, wl.T('front', -6.5, 6.4), 4.0, 4.6)
    window_boarded(M, wl.T('front', 6.5, 6.4), 4.0, 4.6)
    # balcony on the 2nd floor
    Tb = wl.T('front', 0, 11.5)
    M.box('wood', (13.0, 4.2, 0.6), (0, -2.1, 0.0), T=Tb, bevel=0.1)
    for sx in (-6.0, 6.0):
        M.box('w_white', (0.6, 0.6, 11.5), (sx, -3.8, -5.75), T=Tb, mode='zgrad', bevel=0.1)
        M.box('w_white', (0.4, 3.0, 0.4), (sx, -2.2, -1.1), (40, 0, 0), T=Tb, mode='zgrad', bevel=0.06)
    p = Tb @ Vector((-6.3, -4.0, 0.3)); q = Tb @ Vector((6.3, -4.0, 0.3))
    railing(M, p, q, 3.0)
    for sx in (-6.3, 6.3):
        railing(M, Tb @ Vector((sx, -0.2, 0.3)), Tb @ Vector((sx, -4.0, 0.3)), 3.0)
    window_glass(M, wl.T('front', 0, 15.5), 3.6, 7.0)          # balcony door (glass)
    window_glass(M, wl.T('front', -7.8, 16.0), 3.4, 4.4, shutters='shutter_green')
    window_glass(M, wl.T('front', 7.8, 16.0), 3.4, 4.4, shutters='shutter_green', crooked=True)
    # a towel hung over the balcony rail
    M.box('towel', (2.4, 0.12, 2.0), (-3.0, -4.15, 2.6), T=Tb, mode='planar', bevel=0.03)
    M.box('towel', (2.4, 0.9, 0.12), (-3.0, -3.75, 3.4), T=Tb, mode='planar', bevel=0.03)
    # plant pot on the balcony
    M.lathe('roof_orange', [(0.5, 0.3), (0.7, 1.2), (0.0, 1.2)], T=Tb @ M4((3.5, -2.0, 0)), n=8, mode='flat')
    M.lathe('green', [(0.6, 1.15), (0.9, 1.8), (0.4, 2.4), (0.0, 2.5)], T=Tb @ M4((3.5, -2.0, 0)), n=8, mode='flat')
    # sides/back
    window_broken(M, wl.T('right', -3, 6.4), 4.0, 4.6)
    window_glass(M, wl.T('right', 3, 16.0), 4.0, 4.6)
    window_glass(M, wl.T('left', 0, 16.0), 4.0, 4.6, shutters='shutter_green')
    window_boarded(M, wl.T('left', 0, 6.4), 4.0, 4.6)
    window_glass(M, wl.T('back', -5, 16.0), 4.0, 4.6)
    window_broken(M, wl.T('back', 5, 16.0), 4.0, 4.6)
    window_boarded(M, wl.T('back', 0, 6.4), 4.0, 4.6)
    gutter(M, wl.T('back', 0, 21.0, out=1.1), 22.0)
    for f in ('front', 'back', 'left', 'right'):
        wall_barnacles(M, wl.T(f, 0, 0), wl.length(f), zw, 9)
    return M, dict(attach='ground', pivot='bottom centre (bottom of the foundation)', waterline_y=zw,
                   notes='Mint two-storey house, teal roof, red door, boarded ground-floor windows, '
                         'first-floor balcony on posts with railing, a towel and a plant pot, shuttered upper windows. '
                         'Sink to waterline_y so the ground floor is half under and the balcony is a stand-on spot.')

def house_stilts():
    zw = 5.0
    M = Model('Bld_BeachHouseStilts', zg=(0.0, zw, 22.0))
    M.trim = ('trim', 'flat')
    # pilings: 4 x 3
    xs = (-10, -3.4, 3.4, 10); ys = (-9, 0, 9)
    for x in xs:
        for y in ys:
            M.cyl('pile', 0.6, 11.6, (x, y, 5.8), n=10, mode='cyl')
            pile_barnacles(M, x, y, 0.6, zw, 3)
    for y in ys:  # X bracing on the rows
        for i in range(3):
            x0, x1 = xs[i], xs[i + 1]
            L = math.hypot(x1 - x0, 6.0)
            ang = math.degrees(math.atan2(6.0, x1 - x0))
            M.box('wood_dark', (L, 0.3, 0.45), ((x0 + x1) / 2, y + 0.65, 8.0), (0, -ang, 0), bevel=0.05)
    M.box('wood_dark', (22.5, 20.5, 0.9), (0, 0, 11.45), bevel=0.12)
    M.box('grain_light', (22.0, 20.0, 0.4), (0, 0, 12.05), mode='planar', bevel=0.06)
    wl = Walls(0, 3.0, 18.0, 14.0, 12.2, 21.2)
    M.box('w_sky', (18.0, 14.0, 9.0), (0, 3.0, 16.7), mode='zgrad', bevel=0.15)
    for sx in (-1, 1):
        for sy in (-1, 1):
            M.box('trim', (0.6, 0.6, 9.2), (sx * 9.0, 3.0 + sy * 7.0, 16.7), bevel=0.1)
    gable_roof(M, 0, 3.0, 18.0, 14.0, 21.2, 5.0, 1.4, 'sh_orange', n=5, gcell='w_sky')
    # porch roof on posts
    a = math.atan2(1.6, 6.0)
    M.box('sh_orange', (19.5, 6.4, 0.3), (0, -7.0, 20.0), (math.degrees(a), 0, 0), mode='planar', bevel=0.06)
    M.box('trim', (19.6, 0.3, 0.5), (0, -10.1, 19.2), bevel=0.06)
    for x in (-9.3, -3.1, 3.1, 9.3):
        M.box('trim', (0.45, 0.45, 7.2), (x, -9.8, 15.9), bevel=0.08)
    railing(M, (-10.8, -9.8, 12.2), (5.5, -9.8, 12.2), 3.0)
    railing(M, (-10.8, -9.8, 12.2), (-10.8, -4.2, 12.2), 3.0)
    railing(M, (10.8, -6.5, 12.2), (10.8, -4.2, 12.2), 3.0)
    # stairs down to the water at the front right
    for k in range(14):
        z = 11.6 - k * 0.83
        M.box('wood', (3.4, 1.1, 0.3), (8.4, -11.0 - k * 0.9, z), bevel=0.05)
    L = math.hypot(13 * 0.9, 13 * 0.83)
    ang = math.degrees(math.atan2(13 * 0.83, 13 * 0.9))
    for sx in (6.6, 10.2):
        M.box('wood_dark', (0.3, L + 1.0, 0.7), (sx, -11.0 - 6.5 * 0.9, 11.6 - 6.5 * 0.83 - 0.3), (ang, 0, 0), bevel=0.05)
        M.box('trim', (0.25, L + 1.0, 0.25), (sx, -11.0 - 6.5 * 0.9, 11.6 - 6.5 * 0.83 + 2.8), (ang, 0, 0), bevel=0.05)
    # life ring on the railing
    M.torus('lifering', 0.95, 0.32, (-7.0, -10.25, 14.0), (90, 0, 0), nu=16, nv=6)
    # front door and windows
    door(M, wl.T('front', -1.0, 12.3), 3.8, 7.2, 'door_yellow_p')
    window_glass(M, wl.T('front', -6.2, 17.0), 3.6, 4.2, shutters='shutter_blue')
    window_broken(M, wl.T('front', 5.2, 17.0), 3.6, 4.2)
    window_boarded(M, wl.T('right', 0, 17.0), 3.6, 4.2)
    window_glass(M, wl.T('left', 0, 17.0), 3.6, 4.2)
    window_glass(M, wl.T('back', -4, 17.0), 3.6, 4.2)
    window_broken(M, wl.T('back', 4, 17.0), 3.6, 4.2)
    return M, dict(attach='ground', pivot='bottom centre (bottom of the pilings)', waterline_y=zw,
                   notes='Sky-blue beach house up on 12 wooden stilts with bracing, orange shingle roof, covered front porch with railing, '
                         'yellow door, life ring, and stairs running down into the water. Floor at 12 studs: stands above the water. '
                         'Grime and barnacles on the stilts at waterline_y.')

def house_cornershop():
    zw = 4.5
    M = Model('Bld_CornerShop', zg=(0.0, zw, 14.5))
    M.trim = ('w_white', 'zgrad')
    W, D, c = 26.0, 20.0, 4.0
    M.box('grime', (W + 1.2, D + 1.2, 1.0), (0, 0, 0.5), bevel=0.12)
    foot = [(-W / 2, -D / 2), (W / 2 - c, -D / 2), (W / 2, -D / 2 + c), (W / 2, D / 2), (-W / 2, D / 2)]
    # footprint prism: build in XZ then stand it up (rotate -90 about X maps z->y)
    M.prism('w_butter', [(x, -y) for x, y in foot], 13.5, (0, 0, 7.75), (-90, 0, 0), mode='zgrad', bevel=0.15)
    M.prism('w_white', [(x * 1.02, -y * 1.03) for x, y in foot], 0.7, (0, 0, 14.15), (-90, 0, 0), mode='zgrad', bevel=0.1)
    M.prism('roof_flat', [(x * 0.95, -y * 0.94) for x, y in foot], 0.4, (0, 0, 14.4), (-90, 0, 0), bevel=0.0)
    wl = Walls(0, 0, W, D, 1.0, 14.5)
    # corner door on the 45 degree face
    Tc = yawT((W / 2 - c / 2, -D / 2 + c / 2, 1.2), 45)
    door(M, Tc, 3.6, 7.4, 'door_red_p')
    # front shop window (3 panes, one broken) + kick panel
    Tf = wl.T('front', -3.5, 6.2)
    window_glass(M, Tf @ M4((-4.6, 0, 0)), 4.3, 5.4)
    window_broken(M, Tf, 4.3, 5.4)
    window_glass(M, Tf @ M4((4.6, 0, 0)), 4.3, 5.4)
    M.box('w_white', (15.0, 0.4, 2.2), (0, -0.15, -4.2), T=Tf, mode='zgrad', bevel=0.1)
    awning(M, wl.T('front', -3.5, 10.4), 16.0, 4.0, 1.6)
    # sign board with two icon plaques (code can add the name with a SurfaceGui)
    Ts = wl.T('front', -3.5, 12.2)
    M.box('sign_blue', (17.0, 0.5, 2.6), (0, -0.25, 0), T=Ts, bevel=0.15)
    M.box('trim', (17.6, 0.3, 0.3), (0, -0.4, 1.35), T=Ts, bevel=0.06)
    M.box('trim', (17.6, 0.3, 0.3), (0, -0.4, -1.35), T=Ts, bevel=0.06)
    M.box('icon_fish', (2.2, 0.3, 2.2), (-6.8, -0.55, 0), T=Ts, mode='planar', bevel=0.05)
    M.box('icon_ice', (2.2, 0.3, 2.2), (6.8, -0.55, 0), T=Ts, mode='planar', bevel=0.05)
    # ice chest out front, half in the water
    M.box('trim', (5.0, 2.6, 5.4), (-10.0, -D / 2 - 1.6, 3.7), bevel=0.2)
    M.box('blue', (5.2, 2.8, 1.1), (-10.0, -D / 2 - 1.6, 5.9), bevel=0.15)
    M.box('tank_blue', (3.0, 0.2, 1.6), (-10.0, -D / 2 - 2.95, 3.8), bevel=0.06)
    # right side: boarded window + side door; left side: mural + broken window
    window_boarded(M, wl.T('right', 2.0, 6.4), 4.0, 4.6)
    door(M, wl.T('right', 7.0, 1.2), 3.6, 7.4, 'door_teal_p')
    M.box('mural', (11.0, 0.25, 5.5), (0, -0.1, 0), T=wl.T('left', -1.0, 10.2), mode='planar', bevel=0.05)
    window_broken(M, wl.T('left', -2.0, 5.6), 4.0, 3.6)
    window_glass(M, wl.T('back', 4, 7.0), 4.0, 4.6)
    door(M, wl.T('back', -6, 1.2), 3.6, 7.4, 'door_teal_p')
    # rooftop: vent box + small AC
    ac_unit(M, M4((-7.0, 5.0, 14.6)), 0.8)
    M.box('metal', (2.2, 2.2, 1.6), (6.0, 6.0, 15.4), bevel=0.15)
    M.box('metal_dark', (2.6, 2.6, 0.3), (6.0, 6.0, 16.3), bevel=0.08)
    M.cyl('metal', 0.35, 2.6, (2.0, 7.5, 15.7), n=8)
    water_tank(M, M4((-1.0, 2.0, 14.6), (0, 0, 15)) @ Matrix.Diagonal((0.75, 0.75, 0.75, 1)))
    for f in ('front', 'back', 'left', 'right'):
        wall_barnacles(M, wl.T(f, -1.5 if f == 'front' else 0, 0), wl.length(f) - 4, zw, 9)
    return M, dict(attach='ground', pivot='bottom centre (bottom of the foundation)', waterline_y=zw,
                   notes='Butter-yellow corner shop with a cut corner door, big 3-pane shop window (one broken), red striped awning, '
                         'blue sign board with fish and ice-cream plaques (add the shop name with a SurfaceGui), ice chest out front, '
                         'beach mural on the west wall, flat roof with parapet, AC and vents.')

def floating_roof():
    zw = 0.9
    M = Model('Bld_FloatingRoof', zg=(-0.6, zw, 5.0))
    root = M4((0, 0, 0), (3.0, -4.0, 0))
    sub = Model.__new__(Model)
    # build directly in M but through the tilt transform: wrap calls with T=root
    W, D, P = 13.0, 10.0, 3.6
    a = math.atan2(P, D / 2); ad = math.degrees(a)
    M.prism('w_coral', [(-D / 2, 0), (D / 2, 0), (0, P)], W, (0, 0, 0.0), (0, 0, 90), T=root, mode='zgrad', bevel=0.06)
    M.prism('grime', [(-D / 2 - 0.2, -0.6), (D / 2 + 0.2, -0.6), (D / 2 + 0.2, 0.05), (-D / 2 - 0.2, 0.05)], W + 0.4, (0, 0, 0), (0, 0, 90), T=root, bevel=0.06)
    slope = math.hypot(D / 2, P) + 1.0
    n = 4; rl = slope / n
    for s in (-1, 1):
        down = Vector((0, s * math.cos(a), -math.sin(a))); nrm = Vector((0, s * math.sin(a), math.cos(a)))
        rp = Vector((0, 0, P))
        for i in range(n):
            if (s, i) == (-1, 2): continue
            c = rp + down * ((i + 0.5) * rl) + nrm * (0.2 + (n - 1 - i) * 0.05)
            M.box('sh_red', (W + 1.4, rl * 1.25, 0.32), tuple(c), (-s * ad - s * 3, 0, 0), T=root, mode='planar', bevel=0.07)
        e = rp + down * slope + nrm * 0.05
        M.box('trim', (W + 1.8, 0.35, 0.6), tuple(e + Vector((0, 0, -0.1))), (-s * ad, 0, 0), T=root, bevel=0.08)
    M.box('roof_red', (W + 1.6, 0.95, 0.95), (0, 0, P + 0.42), (45, 0, 0), T=root, bevel=0.12)
    # loose shingle row lying across the gap
    M.box('sh_red', (4.5, rl * 1.2, 0.3), (-2.5, -3.0, 2.0), (-ad - 10, 0, 18), T=root, mode='planar', bevel=0.07)
    # attic vent on the gable
    Tv = root @ yawT((W / 2, 0, P * 0.45), 90)
    M.cyl('trim', 0.6, 0.3, (0, -0.1, 0), (90, 0, 0), T=Tv, n=10)
    for k in (-0.22, 0.0, 0.22):
        M.box('interior', (0.75, 0.12, 0.1), (0, -0.27, k), T=Tv, bevel=0.0)
    # clutter near the ridge: cooler, tyre, bucket, rope coil, flag
    Tr = root @ M4((0, 0, P + 0.2))
    M.box('red', (2.2, 1.4, 1.3), (-3.6, -0.9, 0.35), (-ad * 0.6, 0, 8), T=Tr, bevel=0.2)
    M.box('trim', (2.3, 1.5, 0.35), (-3.6, -0.95, 1.1), (-ad * 0.6, 0, 8), T=Tr, bevel=0.12)
    M.torus('tread', 0.95, 0.38, (2.2, 2.0, -0.85), (ad + 4, 0, 0), T=Tr, nu=14, nv=6)
    M.lathe('yellow', [(0.45, 0.0), (0.62, 1.0), (0.55, 1.0), (0.0, 0.08)], T=Tr @ M4((0.6, -1.4, -0.75), (-ad, 0, 0)), n=10, mode='flat')
    M.torus('rope', 0.5, 0.16, (4.4, 1.6, -0.6), (ad, 0, 0), T=Tr, nu=12, nv=5)
    M.torus('rope', 0.3, 0.14, (4.4, 1.6, -0.4), (ad, 0, 0), T=Tr, nu=10, nv=5)
    M.cyl('wood_light', 0.09, 4.0, (-5.9, 0, 1.8), T=Tr, n=6)
    M.prism('orange', [(0, 0), (1.8, 0.4), (1.6, 1.2), (0, 1.3)], 0.06, (-5.85, 0, 2.4), (0, 0, 0), T=Tr)
    # barnacles along both eaves
    return M, dict(attach='float', pivot='bottom centre; floats with waterline_y at the sea line, a little tilted',
                   waterline_y=zw,
                   notes='A torn-off red shingle roof floating on the sea: gable wall with grime, a missing shingle row, '
                         'a cooler, a tyre, a yellow bucket, a rope coil and an orange flag on a stick tied to the ridge.')

KIT = [kit_window_frame, kit_window_boarded, kit_awning, kit_ac, kit_tank, kit_dish, kit_solar, kit_gutter,
       kit_laundry, kit_tire, kit_drift, kit_stain]
HOUSES = [house_stilts, house_bungalow, house_cornershop, house_twostorey, floating_roof]
