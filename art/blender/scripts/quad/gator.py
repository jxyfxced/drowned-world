import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qlib import *

argv = sys.argv[sys.argv.index("--") + 1:]
UP, REPO, THUMBS = argv[0], argv[1], argv[2]
NAME = "Gator"
reset()

A = Atlas(1024)
A.add("green", (0.38, 0.7, 0.28), "scales")
A.add("dark", (0.2, 0.47, 0.2), "scales")
A.add("belly", (0.97, 0.88, 0.58), "belly")
A.add("mouth", (0.96, 0.5, 0.56), "mouth")
A.add("tongue", (0.9, 0.36, 0.45))
A.add("tooth", (0.99, 0.98, 0.92))
A.add("eye", (1, 1, 1), "eye", iris=(0.98, 0.82, 0.18), iris_r=0.36, pupil_r=0.16, sclera=(0.99, 0.97, 0.85))
A.add("nostril", (0.1, 0.16, 0.08))
A.add("claw", (0.95, 0.9, 0.75))
A.add("barnacle", (0.6, 0.62, 0.55), "barnacle")
A.add("shell", (0.92, 0.9, 0.82))
cr = Creature(NAME, A)

# ---------------- skeleton
cr.bone("Root", None, (0, 0, 0), (0, 0, 1.0), "root")
cr.bone("Hips", "Root", (0, 1.6, 1.5), (0, 0.0, 1.6), "hips")
cr.bone("Spine", "Hips", (0, 0.0, 1.6), (0, -1.6, 1.6), "spine")
cr.bone("Chest", "Spine", (0, -1.6, 1.6), (0, -2.8, 1.6), "chest")
cr.bone("Neck", "Chest", (0, -2.8, 1.6), (0, -3.6, 1.65), "neck")
cr.bone("Head", "Neck", (0, -3.6, 1.65), (0, -5.6, 1.6), "head")
cr.bone("Jaw", "Head", (0, -3.75, 1.25), (0, -6.8, 1.0), "jaw")
for s, x in (("L", 1), ("R", -1)):
    cr.bone("Leg_F%s_Upper" % s, "Chest", (1.25 * x, -2.2, 1.35), (2.1 * x, -2.3, 0.9), "leg_front_upper")
    cr.bone("Leg_F%s_Lower" % s, "Leg_F%s_Upper" % s, (2.1 * x, -2.3, 0.9), (2.2 * x, -2.4, 0.28), "leg_front_lower")
    cr.bone("Leg_F%s_Foot" % s, "Leg_F%s_Lower" % s, (2.2 * x, -2.4, 0.28), (2.3 * x, -3.1, 0.1), "foot")
    cr.bone("Leg_B%s_Upper" % s, "Hips", (1.3 * x, 1.8, 1.35), (2.3 * x, 1.6, 0.95), "leg_back_upper")
    cr.bone("Leg_B%s_Lower" % s, "Leg_B%s_Upper" % s, (2.3 * x, 1.6, 0.95), (2.4 * x, 1.9, 0.28), "leg_back_lower")
    cr.bone("Leg_B%s_Foot" % s, "Leg_B%s_Lower" % s, (2.4 * x, 1.9, 0.28), (2.5 * x, 1.2, 0.1), "foot")
tail = [(0, 2.6, 1.55), (0, 3.7, 1.38), (0, 4.75, 1.15), (0, 5.7, 0.9), (0, 6.5, 0.68), (0, 7.2, 0.5)]
for i in range(5):
    cr.bone("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, tail[i], tail[i + 1], "tail")

BODY = ["Hips", "Spine", "Chest"]


def flat_bottom(k=0.35, cut=-0.15):
    def f(p):
        if p.z < cut * 1.0:
            p.z = cut + (p.z - cut) * k
        return p
    return f


def flat_top(k=0.4, cut=0.05):
    def f(p):
        if p.z > cut:
            p.z = cut + (p.z - cut) * k
        return p
    return f


# ---------------- body
cr.ellipsoid((0, -0.2, 1.5), (1.65, 2.9, 0.95), "green", BODY, seg=(22, 12), shape=flat_bottom(0.5, -0.3))
cr.ellipsoid((0, -0.3, 1.02), (1.42, 2.6, 0.5), "belly", BODY, seg=(16, 8))
cr.ellipsoid((0, -2.4, 1.5), (1.35, 1.25, 0.85), "green", ["Spine", "Chest", "Neck"], seg=(16, 10))
cr.ellipsoid((0, -2.5, 1.05), (1.1, 1.0, 0.45), "belly", ["Spine", "Chest", "Neck"], seg=(14, 8))
cr.ellipsoid((0, -3.25, 1.58), (1.12, 1.0, 0.74), "green", ["Chest", "Neck", "Head"], seg=(16, 10))
# ---------------- head
cr.ellipsoid((0, -4.05, 1.7), (1.12, 1.1, 0.72), "green", "Head", seg=(18, 10))
cr.ellipsoid((0, -5.5, 1.52), (0.9, 1.78, 0.42), "green", "Head", seg=(20, 10), shape=flat_bottom(0.25, -0.12))
cr.ellipsoid((0, -5.25, 1.4), (0.8, 1.7, 0.08), "mouth", "Head", seg=(16, 6))
def snout_x(y, half):
    t = (y + 5.5) / 1.78
    return half * math.sqrt(max(0.0, 1 - t * t))
for s, x in (("L", 1), ("R", -1)):
    for i in range(7):
        y = -4.35 - i * 0.37
        tx = snout_x(y, 0.84) * 0.93
        cr.cone((tx * x, y, 1.28), 0.085, 0.0, 0.24, "tooth", "Head", rot=(180, 0, 0), seg=5)
# lower jaw (opens on Jaw)
cr.ellipsoid((0, -5.3, 1.05), (0.86, 1.86, 0.3), "green", "Jaw", seg=(18, 8), shape=flat_top(0.3, 0.08))
cr.ellipsoid((0, -5.2, 0.93), (0.68, 1.6, 0.17), "belly", "Jaw", seg=(14, 6))
cr.ellipsoid((0, -5.15, 1.15), (0.72, 1.62, 0.06), "mouth", "Jaw", seg=(14, 6))
cr.ellipsoid((0, -4.9, 1.2), (0.38, 0.9, 0.07), "tongue", "Jaw", seg=(12, 6))
for s, x in (("L", 1), ("R", -1)):
    for i in range(6):
        y = -4.55 - i * 0.37
        t = (y + 5.3) / 1.86
        tx = 0.86 * math.sqrt(max(0.0, 1 - t * t)) * 0.86
        cr.cone((tx * x, y, 1.2), 0.075, 0.0, 0.2, "tooth", "Jaw", seg=5)
    # nostril bumps, eye bumps, eyes with a heavy lid (the classic gator look)
    cr.ellipsoid((0.22 * x, -6.75, 1.72), (0.2, 0.2, 0.13), "green", "Head", seg=(10, 6))
    cr.ellipsoid((0.22 * x, -6.82, 1.83), (0.08, 0.06, 0.035), "nostril", "Head", seg=(8, 4))
    cr.ellipsoid((0.55 * x, -3.8, 2.2), (0.44, 0.46, 0.36), "green", "Head", seg=(12, 6))
    cr.ellipsoid((0.6 * x, -3.98, 2.4), (0.33, 0.33, 0.33), "eye", "Head", seg=(16, 10), uv="front",
                 uvdir=(0.35 * x, -1, 0.25))
    cr.ellipsoid((0.6 * x, -3.9, 2.6), (0.4, 0.4, 0.2), "dark", "Head", rot=(-18, 0, 0), seg=(12, 6))
# ---------------- back ridge (scutes) + a barnacle patch from the flood
def body_top(x, y):
    t = 1 - (x / 1.65) ** 2 - ((y + 0.2) / 2.9) ** 2
    return 1.5 + 0.95 * math.sqrt(max(t, 0.0))
for x in (-0.5, 0.5):
    for i in range(9):
        y = -2.6 + i * 0.62
        cr.ellipsoid((x, y, body_top(x, y) - 0.04), (0.2, 0.26, 0.16), "dark", BODY, seg=(6, 4))
for x in (-1.05, 1.05):
    for i in range(6):
        y = -1.8 + i * 0.62
        cr.ellipsoid((x, y, body_top(x, y) - 0.06), (0.16, 0.22, 0.12), "dark", BODY, seg=(6, 4))
cr.ellipsoid((-0.85, 0.9, body_top(-0.85, 0.9) - 0.12), (0.55, 0.6, 0.14), "barnacle", BODY, rot=(8, 14, 0), seg=(12, 6))
for (bx, by) in ((-0.65, 0.6), (-1.05, 1.15), (-0.75, 1.3)):
    cr.cone((bx, by, body_top(bx, by) + 0.02), 0.11, 0.05, 0.14, "shell", BODY, seg=6)
# ---------------- legs
for s, x in (("L", 1), ("R", -1)):
    F = "Leg_F%s_" % s
    cr.capsule((1.1 * x, -2.2, 1.35), (2.1 * x, -2.3, 0.9), 0.5, 0.4, "green", ["Chest", F + "Upper", F + "Lower"], seg=(12, 8))
    cr.capsule((2.1 * x, -2.3, 0.9), (2.2 * x, -2.4, 0.3), 0.4, 0.34, "green", [F + "Upper", F + "Lower", F + "Foot"], seg=(12, 8))
    cr.ellipsoid((2.22 * x, -2.62, 0.17), (0.46, 0.55, 0.17), "green", F + "Foot", seg=(12, 6))
    for t in (-1, 0, 1):
        tx, ty = 2.22 * x + 0.27 * t, -3.05 - 0.06 * (1 - abs(t))
        cr.ellipsoid((tx, ty, 0.13), (0.13, 0.22, 0.11), "green", F + "Foot", seg=(6, 4))
        cr.cone((tx, ty - 0.24, 0.1), 0.06, 0.0, 0.16, "claw", F + "Foot", rot=(90, 0, 0), seg=5)
    B = "Leg_B%s_" % s
    cr.capsule((1.15 * x, 1.8, 1.35), (2.3 * x, 1.6, 0.95), 0.62, 0.48, "green", ["Hips", B + "Upper", B + "Lower"], seg=(12, 8))
    cr.capsule((2.3 * x, 1.6, 0.95), (2.4 * x, 1.9, 0.3), 0.46, 0.36, "green", [B + "Upper", B + "Lower", B + "Foot"], seg=(12, 8))
    cr.ellipsoid((2.42 * x, 1.55, 0.17), (0.5, 0.6, 0.17), "green", B + "Foot", seg=(12, 6))
    for t in (-1, 0, 1):
        tx, ty = 2.42 * x + 0.3 * t, 1.08 - 0.06 * (1 - abs(t))
        cr.ellipsoid((tx, ty, 0.13), (0.14, 0.24, 0.11), "green", B + "Foot", seg=(6, 4))
        cr.cone((tx, ty - 0.25, 0.1), 0.065, 0.0, 0.17, "claw", B + "Foot", rot=(90, 0, 0), seg=5)
# ---------------- tail: tapered segments + single top ridge
T = ["Hips", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5"]
n = 7
tl = sum((Vector(tail[i + 1]) - Vector(tail[i])).length for i in range(5))
for i in range(n):
    f = (i + 0.5) / n
    si = min(int(f * 5), 4)
    a, b = Vector(tail[si]), Vector(tail[si + 1])
    p = a.lerp(b, f * 5 - si)
    r = 1.05 * (1 - f) + 0.22 * f
    rot = Vector((0, 0, 1)).rotation_difference((b - a).normalized()).to_euler()
    cr.ellipsoid(tuple(p), (r * 0.78, r, tl / n * 0.8), "green", T, rot=tuple(math.degrees(v) for v in rot), seg=(12, 8))
    if i < n - 1:
        cr.ellipsoid(tuple(p - Vector((0, 0, r * 0.62))), (r * 0.6, r * 0.6, tl / n * 0.7), "belly", T,
                     rot=tuple(math.degrees(v) for v in rot), seg=(10, 6))
for i in range(10):
    f = (i + 0.5) / 10
    si = min(int(f * 5), 4)
    a, b = Vector(tail[si]), Vector(tail[si + 1])
    p = a.lerp(b, f * 5 - si)
    r = 1.05 * (1 - f) + 0.22 * f
    h = 0.3 * (1 - f) + 0.1
    cr.cone(tuple(p + Vector((0, 0, r * 0.92))), h * 0.7, 0.0, h * 1.1, "dark", T, seg=4)

cr.image = A.save(os.path.join(UP, NAME + ".png"), NAME)
cr.build()
st = export(cr, UP, os.path.join(REPO, NAME + ".blend"), os.path.join(REPO, NAME + ".json"),
            {"length": 14.4, "height": 2.7, "note": "snout to tail tip ~14.4 studs, back ~2.5 studs high, ~5.5 wide at the feet"},
            ["Gator: chunky bright-green swamp gator from the flood. Wide flat snout, heavy-lidded yellow eyes, rows of "
             "white teeth on both jaws, pink mouth and tongue, cream belly, dark back ridge, a barnacle patch with three "
             "shells on its left side.",
             "Jaw bone (hinge behind the eyes) carries the whole lower jaw, its teeth and tongue: open it ~35-45 degrees "
             "for the bite. Head teeth stay on Head.",
             "Tail has 5 bones (Tail1..Tail5) for a slow S-sway; legs sprawl to the sides like a real gator.",
             "Weights: distance-based per body part, each part limited to its own bones, max 3 influences, normalized.",
             "Suggested BoneRig personality: Energy 0.5 (lazy), TailWag 0.6 (slow sway), habits Yawn (big jaw gape), "
             "LookBack, Huff."])
print("STATS", st)
render(cr, os.path.join(THUMBS, NAME + ".png"))


def pose(arm):
    rotate(arm, "Jaw", x=40)
    rotate(arm, "Head", z=8)
    rotate(arm, "Leg_FL_Upper", x=-25)
    for i in range(1, 6):
        rotate(arm, "Tail%d" % i, z=12)


render(cr, os.path.join(THUMBS, NAME + "_posed.png"), pose)
def jaw(arm):
    rotate(arm, "Jaw", x=40)
render(cr, os.path.join(THUMBS, NAME + "_jaw.png"), jaw, closeup=((0, -5.0, 1.6), 6.5, (-0.7, -1, 0.35)))
