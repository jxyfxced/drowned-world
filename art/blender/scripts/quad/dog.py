import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import qlib
from qlib import *

argv = sys.argv[sys.argv.index("--") + 1:]
UP, REPO, THUMBS = argv[0], argv[1], argv[2]
NAME = "Dog"
reset()

A = Atlas(1024)
TAN = (0.86, 0.56, 0.27)
A.add("fur", TAN, "fur")
A.add("cream", (0.99, 0.93, 0.8), "fur")
A.add("brown", (0.5, 0.29, 0.14), "fur")
A.add("nose", (0.1, 0.08, 0.08))
A.add("eye", (1, 1, 1), "eye", iris=(0.45, 0.27, 0.1))
A.add("tongue", (0.98, 0.45, 0.55))
A.add("mouth", (0.45, 0.1, 0.14), "mouth")
A.add("bandana", (0.88, 0.16, 0.16), "dots")
A.add("brow", (0.38, 0.2, 0.09))
A.add("pad", (0.3, 0.2, 0.18))
cr = Creature(NAME, A)

# ---------------- skeleton (Blender coords, faces -Y)
cr.bone("Root", None, (0, 0, 0), (0, 0, 0.5), "root")
cr.bone("Hips", "Root", (0, 0.62, 1.45), (0, 0.05, 1.47), "hips")
cr.bone("Spine", "Hips", (0, 0.05, 1.47), (0, -0.6, 1.52), "spine")
cr.bone("Chest", "Spine", (0, -0.6, 1.52), (0, -1.0, 1.7), "chest")
cr.bone("Neck", "Chest", (0, -1.0, 1.7), (0, -1.38, 2.2), "neck")
cr.bone("Head", "Neck", (0, -1.42, 2.3), (0, -1.42, 2.95), "head")
cr.bone("Jaw", "Head", (0, -1.66, 2.2), (0, -2.2, 2.1), "jaw")
for s, x in (("L", 1), ("R", -1)):
    cr.bone("Ear_" + s, "Head", (0.36 * x, -1.38, 2.82), (0.58 * x, -1.42, 2.3), "ear")
    # front leg
    cr.bone("Leg_F%s_Upper" % s, "Chest", (0.36 * x, -0.78, 1.38), (0.36 * x, -0.82, 0.76), "leg_front_upper")
    cr.bone("Leg_F%s_Lower" % s, "Leg_F%s_Upper" % s, (0.36 * x, -0.82, 0.76), (0.36 * x, -0.8, 0.2), "leg_front_lower")
    cr.bone("Leg_F%s_Foot" % s, "Leg_F%s_Lower" % s, (0.36 * x, -0.8, 0.2), (0.36 * x, -1.08, 0.1), "foot")
    # hind leg
    cr.bone("Leg_B%s_Upper" % s, "Hips", (0.38 * x, 0.72, 1.36), (0.38 * x, 0.52, 0.8), "leg_back_upper")
    cr.bone("Leg_B%s_Lower" % s, "Leg_B%s_Upper" % s, (0.38 * x, 0.52, 0.8), (0.38 * x, 0.86, 0.36), "leg_back_lower")
    cr.bone("Leg_B%s_Foot" % s, "Leg_B%s_Lower" % s, (0.38 * x, 0.86, 0.36), (0.38 * x, 0.72, 0.1), "foot")
tail = [(0, 1.12, 1.62), (0, 1.42, 1.98), (0, 1.56, 2.38), (0, 1.5, 2.76)]
for i in range(3):
    cr.bone("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, tail[i], tail[i + 1], "tail")

BODY = ["Hips", "Spine", "Chest"]
# ---------------- body
cr.ellipsoid((0, 0.0, 1.47), (0.6, 1.05, 0.56), "fur", BODY, seg=(24, 14))
cr.ellipsoid((0, -0.68, 1.55), (0.6, 0.6, 0.62), "fur", BODY, seg=(20, 12))
cr.ellipsoid((0, 0.72, 1.5), (0.58, 0.55, 0.55), "fur", BODY, seg=(20, 12))
cr.ellipsoid((0, -0.95, 1.4), (0.4, 0.32, 0.44), "cream", ["Spine", "Chest"], seg=(16, 10))  # white chest
cr.ellipsoid((0, -0.1, 1.08), (0.42, 0.8, 0.22), "cream", BODY, seg=(16, 8))  # belly
cr.ellipsoid((0.2, 0.35, 1.86), (0.34, 0.42, 0.18), "brown", BODY, seg=(14, 8))  # mutt saddle patch
# neck + bandana
cr.capsule((0, -0.95, 1.68), (0, -1.38, 2.28), 0.38, 0.34, "fur", ["Chest", "Neck", "Head"])
cr.cone((0, -1.18, 1.98), 0.44, 0.42, 0.16, "bandana", ["Neck", "Chest"], rot=(-52, 0, 0), seg=16, crisp=False)
cr.cone((0, -1.4, 1.72), 0.26, 0.0, 0.42, "bandana", ["Neck", "Chest"], rot=(195, 0, 0), seg=4)
# head
cr.ellipsoid((0, -1.52, 2.46), (0.62, 0.56, 0.54), "fur", "Head", seg=(22, 14))
cr.ellipsoid((-0.2, -1.78, 2.62), (0.3, 0.26, 0.26), "brown", "Head", seg=(14, 8))  # eye patch (mutt)
cr.ellipsoid((0, -2.0, 2.33), (0.33, 0.4, 0.24), "cream", "Head", seg=(18, 10))  # muzzle
cr.ellipsoid((0, -2.0, 2.17), (0.27, 0.34, 0.08), "mouth", "Head", seg=(12, 6))  # mouth roof
cr.ellipsoid((0, -2.38, 2.45), (0.14, 0.1, 0.1), "nose", "Head", seg=(12, 8))
cr.ellipsoid((0, -1.93, 2.1), (0.27, 0.36, 0.11), "cream", "Jaw", seg=(16, 8))  # lower jaw
cr.ellipsoid((0, -2.12, 2.17), (0.13, 0.17, 0.05), "tongue", "Jaw", seg=(12, 6))
for s, x in (("L", 1), ("R", -1)):
    cr.ellipsoid((0.25 * x, -1.95, 2.66), (0.17, 0.17, 0.17), "eye", "Head", seg=(16, 10), uv="front", uvdir=(0.35 * x, -1, 0.1))
    cr.capsule((0.14 * x, -2.04, 2.88), (0.36 * x, -1.98, 2.84), 0.045, 0.035, "brow", "Head", seg=(8, 6))
    cr.ellipsoid((0.56 * x, -1.42, 2.5), (0.12, 0.24, 0.36), "brown" if x > 0 else "fur", "Ear_" + s,
                 rot=(0, 18 * x, 0), seg=(12, 8))
    # front leg
    F = "Leg_F%s_" % s
    cr.capsule((0.36 * x, -0.76, 1.4), (0.36 * x, -0.82, 0.76), 0.22, 0.17, "fur", ["Chest", F + "Upper", F + "Lower"])
    cr.capsule((0.36 * x, -0.82, 0.76), (0.36 * x, -0.8, 0.2), 0.17, 0.15, "fur", [F + "Upper", F + "Lower", F + "Foot"])
    cr.ellipsoid((0.36 * x, -0.9, 0.11), (0.19, 0.25, 0.12), "cream", F + "Foot", seg=(14, 8))
    # hind leg
    B = "Leg_B%s_" % s
    cr.ellipsoid((0.36 * x, 0.68, 1.22), (0.24, 0.42, 0.42), "fur", ["Hips", B + "Upper"], seg=(16, 10))
    cr.capsule((0.38 * x, 0.6, 1.0), (0.38 * x, 0.52, 0.8), 0.24, 0.18, "fur", [B + "Upper", B + "Lower"])
    cr.capsule((0.38 * x, 0.52, 0.8), (0.38 * x, 0.86, 0.36), 0.17, 0.14, "fur", [B + "Upper", B + "Lower", B + "Foot"])
    cr.capsule((0.38 * x, 0.86, 0.36), (0.38 * x, 0.76, 0.16), 0.14, 0.13, "fur", [B + "Lower", B + "Foot"])
    cr.ellipsoid((0.38 * x, 0.66, 0.11), (0.19, 0.25, 0.12), "cream" if x < 0 else "fur", B + "Foot", seg=(14, 8))
# tail
T = ["Hips", "Tail1", "Tail2", "Tail3"]
cr.capsule(tail[0], tail[1], 0.15, 0.14, "fur", T)
cr.capsule(tail[1], tail[2], 0.14, 0.12, "fur", T)
cr.capsule(tail[2], tail[3], 0.12, 0.1, "fur", T)
cr.ellipsoid(tail[3], (0.13, 0.13, 0.17), "cream", "Tail3", seg=(12, 8))

cr.image = A.save(os.path.join(UP, NAME + ".png"), NAME)
cr.build()
st = export(cr, UP, os.path.join(REPO, NAME + ".blend"), os.path.join(REPO, NAME + ".json"),
            {"length": 4.0, "height": 3.0, "note": "nose to rump ~4 studs, back ~2 studs high"},
            ["Friendly stray mutt: caramel fur, cream chest/muzzle/socks, brown saddle patch, one brown ear, "
             "brown eye patch, red polka-dot bandana. Big painted eyes with highlights and brows.",
             "Weights: distance-based per body part (each part limited to its own bones, max 3 influences, normalized). "
             "Bone-heat automatic weights bled ears into the head and the jaw into the muzzle on this many-piece mesh.",
             "Jaw bone opens the lower jaw + tongue; mouth roof is dark red so an open mouth reads.",
             "Suggested BoneRig personality: Energy 1.2, TailWag 1.4, habits Sniff, Shake, Scratch, LookBack."])
print("STATS", st)
render(cr, os.path.join(THUMBS, NAME + ".png"))
def pose(arm):
    rotate(arm, "Jaw", x=35)
    rotate(arm, "Head", z=25)
    rotate(arm, "Leg_FL_Upper", x=-35)
    rotate(arm, "Leg_FL_Lower", x=60)
    rotate(arm, "Leg_BR_Upper", x=30)
    rotate(arm, "Tail1", z=30)
    rotate(arm, "Tail2", z=25)
    rotate(arm, "Ear_L", x=30)
render(cr, os.path.join(THUMBS, NAME + "_posed.png"), pose)
def jaw(arm):
    rotate(arm, "Jaw", x=35)
render(cr, os.path.join(THUMBS, NAME + "_jaw.png"), jaw, closeup=((0, -1.9, 2.4), 2.6, (-0.8, -1, 0.25)))
