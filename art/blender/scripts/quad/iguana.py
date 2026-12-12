import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qlib import *

# Iguana (a/blender-2, 2026-12-12): the everyday roof lizard. Boss: "lizards look like they have no limbs".
# Four clear sprawled legs with toes, a long striped tail on 5 bones, big friendly eyes, orange dewlap and back crest.
# Run: blender --background --factory-startup --python iguana.py -- <upload dir> <repo art/blender> <thumb dir>
argv = sys.argv[sys.argv.index("--") + 1:]
UP, REPO, THUMBS = argv[0], argv[1], argv[2]
NAME = "Iguana"
reset()

A = Atlas(512)
A.add("green", (0.3, 0.6, 0.33), "scales")  # natural iguana green (was lime 0.42,0.8,0.3)
A.add("dark", (0.18, 0.43, 0.27), "scales")
A.add("stripe", (0.11, 0.28, 0.19), "scales")
A.add("belly", (0.74, 0.82, 0.56), "belly")
A.add("dewlap", (1.0, 0.56, 0.18), "belly")
A.add("crest", (1.0, 0.62, 0.2))
A.add("eye", (1, 1, 1), "eye", iris=(0.98, 0.6, 0.12), iris_r=0.38, pupil_r=0.2, sclera=(0.99, 0.98, 0.9))
A.add("cheek", (0.72, 0.9, 0.98))
A.add("mouth", (0.95, 0.5, 0.55), "mouth")
A.add("claw", (0.96, 0.92, 0.78))
A.add("nostril", (0.1, 0.18, 0.1))
cr = Creature(NAME, A)

# ---------------- skeleton (Blender: -Y forward, Z up; about 7 studs nose to tail tip)
cr.bone("Root", None, (0, 0, 0), (0, 0, 0.5), "root")
cr.bone("Hips", "Root", (0, 0.75, 0.78), (0, 0.0, 0.8), "hips")
cr.bone("Spine", "Hips", (0, 0.0, 0.8), (0, -0.7, 0.82), "spine")
cr.bone("Chest", "Spine", (0, -0.7, 0.82), (0, -1.15, 0.86), "chest")
cr.bone("Neck", "Chest", (0, -1.15, 0.86), (0, -1.45, 0.95), "neck")
cr.bone("Head", "Neck", (0, -1.45, 0.95), (0, -2.45, 0.95), "head")
cr.bone("Jaw", "Head", (0, -1.55, 0.8), (0, -2.4, 0.74), "jaw")
for s, x in (("L", 1), ("R", -1)):
    cr.bone("Leg_F%s_Upper" % s, "Chest", (0.42 * x, -0.9, 0.72), (0.88 * x, -0.95, 0.5), "leg_front_upper")
    cr.bone("Leg_F%s_Lower" % s, "Leg_F%s_Upper" % s, (0.88 * x, -0.95, 0.5), (0.95 * x, -1.05, 0.12), "leg_front_lower")
    cr.bone("Leg_F%s_Foot" % s, "Leg_F%s_Lower" % s, (0.95 * x, -1.05, 0.12), (1.0 * x, -1.35, 0.05), "foot")
    cr.bone("Leg_B%s_Upper" % s, "Hips", (0.42 * x, 0.65, 0.72), (0.95 * x, 0.6, 0.52), "leg_back_upper")
    cr.bone("Leg_B%s_Lower" % s, "Leg_B%s_Upper" % s, (0.95 * x, 0.6, 0.52), (1.02 * x, 0.8, 0.12), "leg_back_lower")
    cr.bone("Leg_B%s_Foot" % s, "Leg_B%s_Lower" % s, (1.02 * x, 0.8, 0.12), (1.08 * x, 0.45, 0.05), "foot")
tail = [(0, 1.05, 0.76), (0, 1.85, 0.66), (0, 2.65, 0.52), (0, 3.4, 0.38), (0, 4.1, 0.26), (0, 4.75, 0.18)]
for i in range(5):
    cr.bone("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, tail[i], tail[i + 1], "tail")

BODY = ["Hips", "Spine", "Chest"]


def flat_bottom(k=0.45, cut=-0.2):
    def f(p):
        if p.z < cut:
            p.z = cut + (p.z - cut) * k
        return p
    return f


# ---------------- body: plump and round (chunky toy look)
cr.ellipsoid((0, -0.05, 0.8), (0.6, 1.2, 0.46), "green", BODY, seg=(22, 12), shape=flat_bottom())
cr.ellipsoid((0, -0.05, 0.58), (0.5, 1.05, 0.26), "belly", BODY, seg=(16, 8))
cr.ellipsoid((0, -1.05, 0.88), (0.48, 0.55, 0.42), "green", ["Spine", "Chest", "Neck"], seg=(16, 10))
# side stripes on the body (darker bands across the back)
for i, y in enumerate((-0.6, 0.0, 0.6)):
    cr.ellipsoid((0, y, 0.96), (0.56, 0.12, 0.34), "dark", BODY, seg=(14, 6))
# ---------------- head: round, big eyes, friendly
cr.ellipsoid((0, -1.7, 1.02), (0.44, 0.5, 0.38), "green", "Head", seg=(18, 10))
cr.ellipsoid((0, -2.15, 0.94), (0.33, 0.42, 0.26), "green", "Head", seg=(16, 8), shape=flat_bottom(0.4, -0.08))
cr.ellipsoid((0, -2.05, 0.82), (0.3, 0.38, 0.05), "mouth", "Head", seg=(14, 6))
cr.ellipsoid((0, -2.02, 0.74), (0.28, 0.4, 0.1), "green", "Jaw", seg=(14, 6))
for s, x in (("L", 1), ("R", -1)):
    cr.ellipsoid((0.36 * x, -1.78, 1.16), (0.2, 0.2, 0.2), "eye", "Head", seg=(16, 10), uv="front",
                 uvdir=(0.45 * x, -1, 0.2))
    cr.ellipsoid((0.36 * x, -1.74, 1.33), (0.22, 0.2, 0.08), "dark", "Head", rot=(-12, 0, 0), seg=(12, 6))
    cr.ellipsoid((0.41 * x, -1.45, 0.92), (0.05, 0.15, 0.15), "cheek", "Head", seg=(10, 8))
    cr.ellipsoid((0.11 * x, -2.52, 1.0), (0.04, 0.03, 0.03), "nostril", "Head", seg=(8, 4))
# dewlap (orange throat fan) and back crest
cr.ellipsoid((0, -1.62, 0.58), (0.06, 0.34, 0.26), "dewlap", ["Head", "Neck"], seg=(12, 8))
for i in range(11):
    y = -1.45 + i * 0.26
    h = 0.4 - abs(i - 3) * 0.025
    z = 0.8 + 0.46 * math.sqrt(max(0.0, 1 - ((y + 0.05) / 1.2) ** 2)) if y > -1.2 else 1.3
    bones = "Neck" if y < -1.1 else BODY
    cr.cone((0, y, z - 0.06), 0.085, 0.0, max(h, 0.14), "crest", bones, rot=(14, 0, 0), seg=4)
# ---------------- legs: clear upper and lower parts, wide feet with 5 clawed toes
for s, x in (("L", 1), ("R", -1)):
    for (P, sh, kn, wr, ft) in (("Leg_F%s_" % s, (0.4, -0.9, 0.72), (0.88, -0.95, 0.5), (0.95, -1.05, 0.14), (0.98, -1.22, 0.06)),
                                ("Leg_B%s_" % s, (0.4, 0.65, 0.72), (0.95, 0.6, 0.52), (1.02, 0.8, 0.14), (1.05, 0.6, 0.06))):
        sh = (sh[0] * x, sh[1], sh[2]); kn = (kn[0] * x, kn[1], kn[2]); wr = (wr[0] * x, wr[1], wr[2])
        par = "Chest" if "F" in P[4] else "Hips"
        cr.capsule(sh, kn, 0.21, 0.16, "green", [par, P + "Upper", P + "Lower"], seg=(12, 8))
        cr.capsule(kn, wr, 0.16, 0.12, "green", [P + "Upper", P + "Lower", P + "Foot"], seg=(12, 8))
        fx, fy = ft[0] * x, ft[1]
        cr.ellipsoid((fx, fy, 0.07), (0.2, 0.22, 0.07), "dark", P + "Foot", seg=(10, 6))
        for t in (-2, -1, 0, 1, 2):
            a = math.radians(t * 22)
            tx, ty = fx + math.sin(a) * 0.26 * x, fy - math.cos(a) * 0.26
            cr.capsule((fx, fy, 0.06), (tx, ty, 0.05), 0.045, 0.035, "dark", P + "Foot", seg=(6, 4))
            cr.cone((tx, ty, 0.05), 0.03, 0.0, 0.09, "claw", P + "Foot", rot=(90, 0, -t * 22 * x), seg=4)
# ---------------- tail: long, tapered, green with dark rings
T = ["Hips", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5"]
n = 12
for i in range(n):
    f = (i + 0.5) / n
    si = min(int(f * 5), 4)
    a, b = Vector(tail[si]), Vector(tail[si + 1])
    p = a.lerp(b, f * 5 - si)
    r = 0.4 * (1 - f) + 0.06 * f
    rot = Vector((0, 0, 1)).rotation_difference((b - a).normalized()).to_euler()
    cell = "stripe" if i % 2 == 1 else "green"
    seglen = 3.75 / n
    cr.ellipsoid(tuple(p), (r * 0.9, r, seglen * 0.62), cell, T, rot=tuple(math.degrees(v) for v in rot), seg=(12, 8))

cr.image = A.save(os.path.join(UP, NAME + ".png"), NAME)
cr.build()
st = export(cr, UP, os.path.join(REPO, NAME + ".blend"), os.path.join(REPO, NAME + ".json"),
            {"length": 7.3, "height": 1.5, "note": "snout to tail tip ~7.3 studs, back ~1.3 high, ~2.3 wide at the feet"},
            ["Iguana: bright lime-green roof lizard with dark back bands, a striped tail, big orange-eyed friendly eyes, "
             "pale-blue cheek scale, orange dewlap and an orange back crest. Four sprawled legs (upper + lower + foot, 5 "
             "clawed toes each) so it clearly walks on legs.",
             "Bones like the Gator (BoneRig quad roles): Hips/Spine/Chest/Neck/Head/Jaw, Leg_F*/B*_Upper/Lower/Foot, Tail1-5.",
             "Weights: distance-based per body part, each part limited to its own bones, max 3 influences, normalized."])
print("STATS", st)
render(cr, os.path.join(THUMBS, NAME + ".png"))


def pose(arm):
    rotate(arm, "Leg_FL_Upper", x=-25)
    rotate(arm, "Leg_BR_Upper", x=-25)
    rotate(arm, "Leg_FR_Upper", x=20)
    rotate(arm, "Leg_BL_Upper", x=20)
    rotate(arm, "Jaw", x=25)
    for i in range(1, 6):
        rotate(arm, "Tail%d" % i, z=10)


render(cr, os.path.join(THUMBS, NAME + "_posed.png"), pose)
