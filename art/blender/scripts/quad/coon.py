import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qlib import *

argv = sys.argv[sys.argv.index("--") + 1:]
UP, REPO, THUMBS, VARIANT = argv[0], argv[1], argv[2], argv[3]
BRUTE = VARIANT == "brute"
NAME = "BruteCoon" if BRUTE else "Bandit"
K = 1.7 if BRUTE else 1.0      # overall scale
WX = 1.18 if BRUTE else 1.0    # extra bulk sideways
reset()


def P(x, y, z):
    return (x * K * WX, y * K, z * K)


def S(x, y, z):
    return (x * K * WX, y * K, z * K)


def R(r):
    return r * K


A = Atlas(1024)
A.add("fur", (0.6, 0.6, 0.65) if not BRUTE else (0.47, 0.49, 0.56), "fur")
A.add("light", (0.9, 0.9, 0.92), "fur")
A.add("mask", (0.13, 0.13, 0.17))
A.add("dark", (0.25, 0.25, 0.3), "fur")
A.add("ring", (0.2, 0.2, 0.25), "fur")
A.add("nose", (0.08, 0.07, 0.08))
A.add("eye", (1, 1, 1), "eye", iris=(0.95, 0.62, 0.12) if not BRUTE else (0.95, 0.38, 0.1), iris_r=0.34, pupil_r=0.19)
A.add("mouth", (0.45, 0.1, 0.14), "mouth")
A.add("ear_in", (0.95, 0.62, 0.66))
A.add("tooth", (0.98, 0.97, 0.9))
if BRUTE:
    A.add("pail", (0.68, 0.76, 0.82), "rust")
    A.add("stop", (0.86, 0.12, 0.12), "border", rim=(1, 1, 1), width=0.1)
    A.add("tire", (0.17, 0.17, 0.19), "tread")
    A.add("strap", (0.55, 0.34, 0.16))
    A.add("bolt", (0.82, 0.82, 0.78))
cr = Creature(NAME, A)

# ---------------- skeleton
cr.bone("Root", None, (0, 0, 0), P(0, 0, 0.4), "root")
cr.bone("Hips", "Root", P(0, 0.5, 1.0), P(0, 0.05, 1.05), "hips")
cr.bone("Spine", "Hips", P(0, 0.05, 1.05), P(0, -0.45, 1.0), "spine")
cr.bone("Chest", "Spine", P(0, -0.45, 1.0), P(0, -0.75, 1.05), "chest")
cr.bone("Neck", "Chest", P(0, -0.75, 1.05), P(0, -1.0, 1.3), "neck")
cr.bone("Head", "Neck", P(0, -1.05, 1.35), P(0, -1.05, 1.85), "head")
cr.bone("Jaw", "Head", P(0, -1.2, 1.22), P(0, -1.58, 1.15), "jaw")
for s, x in (("L", 1), ("R", -1)):
    cr.bone("Ear_" + s, "Head", P(0.28 * x, -1.0, 1.68), P(0.36 * x, -1.0, 1.98), "ear")
    cr.bone("Leg_F%s_Upper" % s, "Chest", P(0.3 * x, -0.6, 0.95), P(0.3 * x, -0.62, 0.52), "leg_front_upper")
    cr.bone("Leg_F%s_Lower" % s, "Leg_F%s_Upper" % s, P(0.3 * x, -0.62, 0.52), P(0.3 * x, -0.6, 0.14), "leg_front_lower")
    cr.bone("Leg_F%s_Foot" % s, "Leg_F%s_Lower" % s, P(0.3 * x, -0.6, 0.14), P(0.3 * x, -0.82, 0.06), "foot")
    cr.bone("Leg_B%s_Upper" % s, "Hips", P(0.33 * x, 0.5, 0.95), P(0.33 * x, 0.36, 0.55), "leg_back_upper")
    cr.bone("Leg_B%s_Lower" % s, "Leg_B%s_Upper" % s, P(0.33 * x, 0.36, 0.55), P(0.33 * x, 0.6, 0.25), "leg_back_lower")
    cr.bone("Leg_B%s_Foot" % s, "Leg_B%s_Lower" % s, P(0.33 * x, 0.6, 0.25), P(0.33 * x, 0.42, 0.06), "foot")
tail = [P(0, 0.85, 1.12), P(0, 1.25, 1.24), P(0, 1.6, 1.42), P(0, 1.9, 1.68), P(0, 2.1, 1.98)]
for i in range(4):
    cr.bone("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, tail[i], tail[i + 1], "tail")

BODY = ["Hips", "Spine", "Chest"]
# ---------------- body (pear shape, humped back)
cr.ellipsoid(P(0, 0.0, 1.0), S(0.54, 0.92, 0.53), "fur", BODY, seg=(20, 12))
cr.ellipsoid(P(0, 0.36, 1.06), S(0.53, 0.5, 0.52), "fur", BODY, seg=(18, 12))
cr.ellipsoid(P(0, -0.45, 0.96), S(0.47, 0.42, 0.46), "fur", BODY, seg=(18, 10))
cr.ellipsoid(P(0, -0.12, 0.7), S(0.38, 0.62, 0.2), "light", BODY, seg=(14, 6))
cr.capsule(P(0, -0.62, 1.0), P(0, -0.98, 1.3), R(0.31), R(0.29), "fur", ["Chest", "Neck", "Head"])
# head
cr.ellipsoid(P(0, -1.1, 1.42), S(0.5, 0.42, 0.42), "fur", "Head", seg=(20, 12))
cr.ellipsoid(P(0, -1.48, 1.32), S(0.21, 0.32, 0.17), "light", "Head", seg=(16, 10))  # snout
cr.ellipsoid(P(0, -1.78, 1.37), S(0.095, 0.075, 0.075), "nose", "Head", seg=(12, 8))
cr.ellipsoid(P(0, -1.44, 1.22), S(0.15, 0.25, 0.05), "mouth", "Head", seg=(12, 6))
cr.ellipsoid(P(0, -1.4, 1.17), S(0.16, 0.27, 0.07), "light", "Jaw", seg=(14, 8))
cr.ellipsoid(P(0, -1.3, 1.52), S(0.47, 0.24, 0.14), "mask", "Head", seg=(20, 10))  # bandit mask
cr.ellipsoid(P(0, -1.36, 1.64), S(0.07, 0.2, 0.09), "dark", "Head", seg=(10, 6))  # nose-bridge stripe
for s, x in (("L", 1), ("R", -1)):
    cr.ellipsoid(P(0.35 * x, -1.15, 1.3), S(0.22, 0.2, 0.18), "light", "Head", rot=(0, 0, 25 * x), seg=(14, 8))
    cr.ellipsoid(P(0.17 * x, -1.47, 1.53), S(0.12, 0.12, 0.12), "eye", "Head", seg=(16, 10), uv="front",
                 uvdir=(0.3 * x, -1, 0.05))
    tilt = -0.05 if BRUTE else 0.03  # brute: angry brows slope down to the middle
    cr.capsule(P(0.07 * x, -1.47, 1.67 + tilt), P(0.28 * x, -1.39, 1.67 - tilt), R(0.035), R(0.03), "light", "Head", seg=(8, 6))
    cr.ellipsoid(P(0.3 * x, -0.98, 1.86), S(0.15, 0.06, 0.16), "light", "Ear_" + s, seg=(14, 8))
    cr.ellipsoid(P(0.3 * x, -1.03, 1.85), S(0.09, 0.03, 0.1), "ear_in", "Ear_" + s, seg=(10, 6))
    if BRUTE:  # two little buck teeth on the snout, a gruff look
        cr.box(P(0.035 * x, -1.7, 1.17), S(0.045, 0.02, 0.07), "tooth", "Head", bevel=0.008)
    # front leg (dark "gloves")
    F = "Leg_F%s_" % s
    cr.capsule(P(0.3 * x, -0.58, 0.98), P(0.3 * x, -0.62, 0.52), R(0.17), R(0.13), "fur", ["Chest", F + "Upper", F + "Lower"])
    cr.capsule(P(0.3 * x, -0.62, 0.52), P(0.3 * x, -0.6, 0.15), R(0.13), R(0.11), "dark", [F + "Upper", F + "Lower", F + "Foot"])
    cr.ellipsoid(P(0.3 * x, -0.68, 0.07), S(0.14, 0.18, 0.08), "mask", F + "Foot", seg=(10, 6))
    for t in (-1, 0, 1):
        cr.ellipsoid(P(0.3 * x + 0.075 * t, -0.84, 0.06), S(0.045, 0.06, 0.045), "mask", F + "Foot", seg=(6, 4))
    B = "Leg_B%s_" % s
    cr.ellipsoid(P(0.31 * x, 0.48, 0.82), S(0.21, 0.33, 0.33), "fur", ["Hips", B + "Upper"], seg=(14, 8))
    cr.capsule(P(0.33 * x, 0.42, 0.66), P(0.33 * x, 0.36, 0.55), R(0.17), R(0.13), "fur", [B + "Upper", B + "Lower"])
    cr.capsule(P(0.33 * x, 0.36, 0.55), P(0.33 * x, 0.6, 0.25), R(0.12), R(0.1), "dark", [B + "Upper", B + "Lower", B + "Foot"])
    cr.capsule(P(0.33 * x, 0.6, 0.25), P(0.33 * x, 0.5, 0.1), R(0.1), R(0.1), "dark", [B + "Lower", B + "Foot"])
    cr.ellipsoid(P(0.33 * x, 0.38, 0.07), S(0.14, 0.2, 0.08), "mask", B + "Foot", seg=(10, 6))
# ringed bushy tail
T = ["Hips", "Tail1", "Tail2", "Tail3", "Tail4"]
n = 7
tl = sum((Vector(tail[i + 1]) - Vector(tail[i])).length for i in range(4))
for i in range(n):
    f = (i + 0.5) / n
    seg_i = min(int(f * 4), 3)
    a, b = Vector(tail[seg_i]), Vector(tail[seg_i + 1])
    p = a.lerp(b, f * 4 - seg_i)
    r = R(0.17 + 0.09 * math.sin(math.pi * min(f * 1.3, 1)))
    d = (b - a).normalized()
    rot = Vector((0, 0, 1)).rotation_difference(d).to_euler()
    cr.ellipsoid(tuple(p), (r, r, tl / n * 0.68), "ring" if i % 2 == 1 or i == n - 1 else "fur", T,
                 rot=tuple(math.degrees(a_) for a_ in rot), seg=(10, 8))

if BRUTE:
    # dented metal pail helmet (rigid to Head) with a strap
    cr.cone(P(0, -1.08, 1.86), R(0.36), R(0.3), R(0.34), "pail", "Head", rot=(-12, 0, 0), seg=14)
    cr.cone(P(0, -1.1, 1.71), R(0.39), R(0.39), R(0.05), "pail", "Head", rot=(-12, 0, 0), seg=14)
    for s, x in (("L", 1), ("R", -1)):
        cr.capsule(P(0.36 * x, -1.1, 1.72), P(0.33 * x, -1.25, 1.33), R(0.025), R(0.025), "strap", "Head", seg=(6, 4))
        # tyre shoulder pads (rigid to the upper front leg so they ride the shoulder)
        cr.cone(P(0.44 * x, -0.58, 1.05), R(0.24), R(0.24), R(0.16), "tire", ["Chest", "Leg_F%s_Upper" % s],
                rot=(0, 90 - 25 * x, 0), seg=14)
        cr.cone(P(0.47 * x, -0.58, 1.06), R(0.12), R(0.12), R(0.17), "bolt", ["Chest", "Leg_F%s_Upper" % s],
                rot=(0, 90 - 25 * x, 0), seg=10)
    # stop-sign chest plate (octagon, white rim painted on the atlas), two bolts
    cr.prism(P(0, -0.93, 0.8), R(0.34), R(0.05), 8, "stop", ["Chest", "Spine"], rot=(84, 0, 0), spin=22.5)
    for x in (-1, 1):
        cr.ellipsoid(P(0.2 * x, -0.97, 0.98), S(0.035, 0.03, 0.035), "bolt", "Chest", seg=(8, 6))
    cr.capsule(P(-0.4, -0.66, 1.25), P(0.4, -0.66, 1.25), R(0.035), R(0.035), "strap", "Chest", seg=(6, 4))

cr.image = A.save(os.path.join(UP, NAME + ".png"), NAME)
cr.build()
if BRUTE:
    notes = ["Brute Coon: the Bandit's big cousin (1.7x, 18% wider). Same bone names as Bandit, so one BoneRig profile "
             "drives both. Armour is part of the one skinned mesh: dented rusty pail helmet + strap (Head), tyre "
             "shoulder pads (Chest/front upper legs), a stop sign worn as a chest plate (Chest/Spine). Angry sloped "
             "brows, orange eyes, two buck teeth.",
             "Weights: distance-based per body part, each part limited to its own bones, max 3 influences, normalized.",
             "Suggested BoneRig personality: Energy 0.7 (heavy), TailWag 0.5, habits Huff (chest puff), LookBack, Scratch."]
    size = {"length": 5.1, "height": 3.6, "note": "nose to rump ~5 studs; with tail ~6.3"}
else:
    notes = ["Bandit: masked raccoon, grey fur, black mask with white brows and cheek fluff, amber eyes, dark gloves, "
             "big ringed tail (4 bones).",
             "Weights: distance-based per body part, each part limited to its own bones, max 3 influences, normalized.",
             "Suggested BoneRig personality: Energy 1.3 (twitchy), TailWag 0.8, habits Sniff, LookBack, Scratch, Wash (paws)."]
    size = {"length": 3.0, "height": 2.0, "note": "nose to rump ~3 studs; with tail ~3.9"}
st = export(cr, UP, os.path.join(REPO, NAME + ".blend"), os.path.join(REPO, NAME + ".json"), size, notes)
print("STATS", st)
render(cr, os.path.join(THUMBS, NAME + ".png"))


def pose(arm):
    rotate(arm, "Jaw", x=30)
    rotate(arm, "Head", z=-20)
    rotate(arm, "Leg_FR_Upper", x=-30)
    rotate(arm, "Leg_FR_Lower", x=50)
    rotate(arm, "Tail1", z=-25)
    rotate(arm, "Tail2", z=-25)
    rotate(arm, "Tail3", x=20)


render(cr, os.path.join(THUMBS, NAME + "_posed.png"), pose)
render(cr, os.path.join(THUMBS, NAME + "_face.png"), None,
       closeup=(P(0, -1.3, 1.45), 2.2 * K, (-0.5, -1, 0.2)))
