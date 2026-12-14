# ranim: keyframed animation clips for a rigged boss (realism-6, the boss's rule: "animations made in Blender on the
# rig and uploaded"). Opens a boss's saved .blend, writes Blender actions on its armature by bone role, and exports one
# FBX per clip (rig + mesh + that action, 30 fps) for the Roblox animation importer.
#   blender -b <Boss>Real.blend --factory-startup --python art/blender/scripts/real/ranim.py -- <out_dir> <Name> [preview]
# Clips: Idle (breathing, looks round, tail sway), Walk (gait), Attack (wind-up crouch, head back, then the lunge and
# jaw snap), Sweep (tail / wing sweep with wind-up), Hit (flinch), Phase (rear up, shake), Roar (head up, jaw wide),
# Weak (stunned slump, the weak spot shown), Death (staggers, rolls onto its side). Roles come from bone names:
# Leg_FL/FR/BL/BR_*, Wing_L/R_*, Tail1..N, Neck, Head, Jaw, Spine, Chest, Hips, Root, Shell (Big Mardi's paper head).
import sys, os, math
import bpy
# Root points up (world +Z), roll 0: its local Y = world up, local Z = world -Y (the creature's front, -Y).
from mathutils import Euler, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, NAME = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "full"
FPS = 30
sc = bpy.context.scene
sc.render.fps = FPS
arm = bpy.data.objects.get(NAME + "_Armature") or next(o for o in bpy.data.objects if o.type == "ARMATURE")
mesh = [o for o in bpy.data.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]
pb = arm.pose.bones
names = [b.name for b in pb]
# other rigs' biped names (the Deepling: UpperArm_L, LowerLeg_R, Hand_L, Foot_R) map onto the roles below
import re
ACTUAL = {}
for n in list(names):
    m = re.fullmatch(r"(Upper|Lower)(Arm|Leg)_([LR])", n)
    c = None
    if m:
        c = "%s_%s_%s" % (m.group(2), m.group(3), m.group(1))
    elif re.fullmatch(r"Hand_[LR]", n):
        c = "Arm_%s_Hand" % n[-1]
    elif re.fullmatch(r"Foot_[LR]", n):
        c = "Leg_%s_Foot" % n[-1]
    elif n == "Lid" and "Jaw" not in names:  # the crate mimic: its lid is the mouth, the tongue wags like a tail
        c = "Jaw"
    elif re.fullmatch(r"Tongue\d", n) and not any(x.startswith("Tail") for x in names):
        c = "Tail" + n[-1]
    elif n == "Body" and "Chest" not in names and not any(x.startswith("Claw_") for x in names):
        c = "Chest"
    if c:
        ACTUAL[c] = n
        names.append(c)
for b in pb:
    b.rotation_mode = "XYZ"
TAILS = sorted([n for n in names if n.startswith("Tail")], key=lambda n: int("".join(c for c in n if c.isdigit()) or 0))
LEGS = [n for n in names if n.startswith("Leg_")]
WINGS = [n for n in names if n.startswith("Wing_")]
ARMS = [n for n in names if n.startswith("Arm_")]  # bipeds (the alien crew)
HAS = set(names)
IGGY = "Dewlap" in HAS and "Claw_R_Pincer" in HAS and "Arm_L_Upper" in HAS  # remake-iggy (iggy.py)


def clear():
    for b in pb:
        b.rotation_euler = (0, 0, 0)
        b.location = (0, 0, 0)


def key_all(f):
    for b in pb:
        b.keyframe_insert("rotation_euler", frame=f)
        if b.name == "Root" or ((CHEST or IGGY or TOOT) and b.name == "Tongue1") or b.name == "Belly":
            b.keyframe_insert("location", frame=f)


def rot(n, x=0.0, y=0.0, z=0.0):
    if n == "Jaw" and ARMS and not IGGY:  # a biped's small chin: a third of a beast's jaw swing (talks and gasps, never gapes)
        x, y, z = x * 0.35, y * 0.35, z * 0.35
    if n in HAS:
        b = pb[ACTUAL.get(n, n)]
        e = b.rotation_euler
        b.rotation_euler = (e.x + x, e.y + y, e.z + z)


def leg_phase(n):
    # diagonal pairs move together (FL with BR, FR with BL), like a walking lizard / dog
    return 0.0 if ("FL" in n or "BR" in n or "_L_" in n) else math.pi


CLAWS = [n for n in names if n.startswith("Claw_")]  # the crab (Snapper): claws, eye stalks, 6 legs (Leg_L1_Upper)
STALKS = [n for n in names if n.startswith("EyeStalk_")]
CRAB_H = max((arm.matrix_world @ b.head_local).z for b in arm.data.bones) * 1.6 if CLAWS else 0.0


def crab_pose(clip, u):
    """the crab's own clips: legs in a tripod gait (L1 R2 L3 against R1 L2 R3), claws that wind up and snap."""
    w = 2 * math.pi * u
    L = lambda n: 1 if "_L" in n else -1
    tri = lambda n: 0.0 if n.split("_")[1] in ("L1", "R2", "L3") else math.pi
    for n in STALKS:
        rot(n, x=0.15 * math.sin(w * 2 + L(n)), z=0.1 * math.sin(w + L(n)))
    if clip == "Idle":
        for n in CLAWS:
            if n.endswith("Pincer"):
                rot(n, x=0.25 * max(0, math.sin(w * 2 + L(n))) ** 2)
            else:
                rot(n, x=0.06 * math.sin(w + L(n)))
        rot("Body", z=0.03 * math.sin(w))
    elif clip == "Walk":
        for n in LEGS:
            ph = w * 2 + tri(n)
            rot(n, z=(0.4 if n.endswith("Upper") else 0.25) * math.sin(ph) * L(n), x=-0.2 * max(0, math.sin(ph + 1.2)))
        rot("Body", y=0.05 * math.sin(w * 4))
        for n in CLAWS:
            rot(n, x=0.1 * math.sin(w * 2))
    elif clip in ("Attack", "Sweep"):
        wind = min(1, u / 0.45)
        strike = max(0, min(1, (u - 0.45) / 0.15))
        rec = max(0, (u - 0.6) / 0.4)
        a = (wind - strike * 1.6) * (1 - rec)
        for n in CLAWS:
            if n.endswith("Upper"):
                rot(n, x=0.9 * a)
            else:
                rot(n, x=0.7 * wind * (1 - strike) * (1 - rec))
        rot("Body", x=-0.15 * a)
        if "Root" in HAS:
            pb["Root"].location = (0, 0, 0.3 * strike * (1 - rec))
    elif clip in ("Roar", "Phase"):  # both claws up wide and shaking
        a = min(1, u / 0.3) * (1 - max(0, (u - 0.8) / 0.2))
        for n in CLAWS:
            if n.endswith("Upper"):
                rot(n, x=1.1 * a, z=0.4 * a * L(n) + 0.08 * math.sin(u * 60) * a)
            else:
                rot(n, x=0.6 * a * max(0, math.sin(u * 30)))
        rot("Body", x=-0.2 * a)
    elif clip == "Hit":
        k = math.sin(min(1, u / 0.3) * math.pi) * (1 - u)
        rot("Body", x=0.2 * k, z=0.1 * k)
        for n in CLAWS:
            rot(n, x=-0.4 * k)
    elif clip == "Weak":
        k = min(1, u / 0.15)
        for n in CLAWS:
            rot(n, x=-0.5 * k)
        for n in LEGS:
            rot(n, z=0.3 * k * L(n) + 0.05 * math.sin(u * 40))
    elif clip == "Death":  # flips onto its back, legs wiggling
        fall = max(0, min(1, (u - 0.2) / 0.4))
        if "Root" in HAS:
            pb["Root"].rotation_euler = (0, 0, 3.0 * fall)
            pb["Root"].location = (0, CRAB_H * (fall + 0.8 * math.sin(fall * math.pi)), 0)  # lands on its back, not through the floor
        for n in LEGS:
            rot(n, x=-0.3 * fall + 0.25 * fall * math.sin(u * 30 + tri(n)))
        for n in CLAWS:
            rot(n, x=0.5 * fall)


SHELLBACK = "Mouth_L" in HAS and bool(CLAWS)  # remake-shellback: the scoreboard crab (shellback.py)
SX, SY, SZ = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def s_side(n):
    return 1 if "_L" in n else -1


def s_claw(side, raise_=0.0, inward=0.0, wrist=0.0, open_=0.0):
    """raise_ = the whole claw up (front up), inward = swung in toward the middle, wrist = the hand tipped up,
    open_ = the moving finger (on top) lifted open. Armature-space turns (checked in the previews)."""
    L = 1 if side == "L" else -1
    qrot("Claw_%s_Upper" % side, SX, -raise_)
    qrot("Claw_%s_Upper" % side, SZ, -inward * L)
    qrot("Claw_%s_Hand" % side, SX, -wrist)
    qrot("Claw_%s_Pincer" % side, SX, -open_)


def s_mouth(open_=0.0, chew=0.0):
    """the two mouth plates swing forward like doors (0 = shut, 1 = wide), the mandibles inside chew"""
    qrot("Mouth_L", SZ, 1.2 * open_)
    qrot("Mouth_R", SZ, -1.2 * open_)
    qrot("Mouth", SX, 0.25 * chew)


def s_eyes(turn=0.0, tilt=0.0, cross=0.0, fold=0.0):
    """turn = both stalks look to the crab's left (+), tilt = lean forward (+), cross = each turns in, fold = lie down
    sideways (rest / death)"""
    for side in ("L", "R"):
        L = 1 if side == "L" else -1
        n = "EyeStalk_" + side
        qrot(n, SZ, turn - cross * L)
        qrot(n, SX, tilt)
        qrot(n, SY, fold * L * 1.25)


def s_legs(fn):
    """fn(side, i) -> (lift, fwd, knee): lift = the leg up, fwd = swung forward, knee = the lower leg tucked in"""
    for n in LEGS:
        if not n.endswith("Upper"):
            continue
        k = n.split("_")[1]
        side, i = k[0], int(k[1])
        L = 1 if side == "L" else -1
        lift, fwd, knee = fn(side, i)
        qrot(n, SY, -lift * L)
        qrot(n, SZ, -fwd * L)
        qrot(n.replace("Upper", "Lower"), SY, knee * L)


def s_ant(a=0.0, b=0.0):
    qrot("Antenna_L", SZ, a)
    qrot("Antenna_R", SZ, -a)
    qrot("Antenna_L", SX, b)
    qrot("Antenna_R", SX, b)


def s_root(up=0.0):
    if "Root" in HAS:
        pb["Root"].location = (0, up, 0)


def shellback_pose(clip, u):
    """The scoreboard crab. No body roll or big body pitch: BossSwing already rears and lunges the whole crab. The
    mouth plates fan all the time (real crabs never stop), the eye stalks look round on their own, antennae flick."""
    w = 2 * math.pi * u
    tri = lambda side, i: 0.0 if (side + str(i)) in ("L1", "R2", "L3", "R4") else math.pi
    sm = smooth3
    if clip == "Idle":
        s_root(0.012 * math.sin(2 * w))
        rot("Body", x=0.015 * math.sin(2 * w))
        s_eyes(turn=0.35 * math.sin(w + 0.4), tilt=0.12 * math.sin(2 * w + 1.1), cross=0.12 * math.sin(3 * w))
        s_mouth(open_=0.18 + 0.14 * math.sin(4 * w) ** 2, chew=math.sin(6 * w))
        s_ant(0.25 * math.sin(2 * w + 0.3), 0.15 * math.sin(5 * w))
        for side in ("L", "R"):
            L = 1 if side == "L" else -1
            s_claw(side, raise_=0.06 * math.sin(w + L), inward=0.04 * math.sin(w), open_=0.18 * max(0.0, math.sin(2 * w + L)) ** 2)
        s_legs(lambda sd, i: (0.04 * math.sin(w + i + (0 if sd == "L" else 1.5)), 0.0, 0.0))
    elif clip == "Walk":  # a sideways scuttle on the spot (the tell shuffle) and a crawl
        def lf(sd, i):
            ph = 2 * w + tri(sd, i)
            return 0.28 * max(0.0, math.sin(ph)), 0.22 * math.cos(ph), 0.18 * max(0.0, math.sin(ph))
        s_legs(lf)
        s_root(0.015 * math.sin(4 * w))
        s_eyes(turn=0.1 * math.sin(w), tilt=0.05 * math.sin(4 * w))
        s_mouth(open_=0.2 + 0.1 * math.sin(4 * w), chew=math.sin(8 * w))
        s_ant(0.2 * math.sin(2 * w), 0.1 * math.sin(4 * w))
        for side in ("L", "R"):
            s_claw(side, raise_=0.12 + 0.05 * math.sin(2 * w), open_=0.1)
    elif clip == "Attack":  # the claw slam: the big claw rears up open, then smashes down, the mouth gapes
        wind = sm(u / 0.45)
        strike = sm((u - 0.45) / 0.1)
        rec = sm((u - 0.65) / 0.35)
        up = wind * (1 - strike) * (1 - rec)
        down = strike * (1 - rec)
        s_claw("R", raise_=1.15 * up - 0.35 * down, inward=0.15 * up + 0.25 * down, wrist=0.5 * up - 0.3 * down,
               open_=0.75 * up)
        s_claw("L", raise_=0.4 * up - 0.1 * down, inward=-0.25 * up, open_=0.4 * up)
        s_mouth(open_=0.4 + 0.5 * up + 0.3 * down, chew=0.4 * math.sin(10 * w))
        s_eyes(tilt=0.25 * down - 0.1 * up, cross=0.2 * up)
        s_legs(lambda sd, i: (0.12 * up * (1 if i > 2 else 0.3) - 0.08 * down, 0.0, -0.1 * down))
        s_root(-0.03 * down)
        rot("Body", x=0.04 * up - 0.05 * down)
    elif clip == "Sweep":  # the floodlight stare: stalks lock forward and lean in, claws drawn back, mouth open
        aim = sm(u / 0.5) * (1 - sm((u - 0.8) / 0.2))
        beam = sm((u - 0.5) / 0.08) * (1 - sm((u - 0.85) / 0.15))
        s_eyes(tilt=0.45 * aim + 0.08 * beam * math.sin(40 * u), cross=0.18 * aim)
        for side in ("L", "R"):
            s_claw(side, raise_=0.3 * aim, inward=-0.3 * aim, open_=0.5 * aim + 0.3 * beam * max(0.0, math.sin(30 * u)))
        s_mouth(open_=0.3 + 0.6 * aim, chew=0.5 * math.sin(12 * w))
        s_ant(0.4 * aim, -0.2 * aim)
        s_legs(lambda sd, i: (-0.06 * aim, 0.0, -0.08 * aim))
    elif clip == "Wave":  # the sea slam: both claws high, then down together on the water
        wind = sm(u / 0.45)
        strike = sm((u - 0.45) / 0.1)
        rec = sm((u - 0.68) / 0.32)
        up = wind * (1 - strike) * (1 - rec)
        down = strike * (1 - rec)
        for side in ("L", "R"):
            s_claw(side, raise_=1.0 * up - 0.4 * down, inward=-0.2 * up + 0.15 * down, wrist=0.4 * up, open_=0.3 * up)
        s_mouth(open_=0.5 + 0.4 * up, chew=0.3 * math.sin(10 * w))
        s_eyes(tilt=0.2 * down, fold=0.1 * up)
        s_legs(lambda sd, i: (0.1 * up - 0.1 * down, 0.0, -0.12 * down))
        s_root(0.03 * up - 0.04 * down)
    elif clip == "Taunt":  # claps its claws together three times
        a = sm(u / 0.15) * (1 - sm((u - 0.85) / 0.15))
        clap = max(0.0, math.sin(w * 3)) ** 0.6
        for side in ("L", "R"):
            s_claw(side, raise_=0.6 * a, inward=(0.15 + 0.45 * clap) * a, open_=0.45 * a * (1 - clap))
        s_mouth(open_=0.3 + 0.4 * a * clap, chew=math.sin(9 * w))
        s_eyes(turn=0.2 * math.sin(w * 2), tilt=-0.1 * a, cross=-0.15 * a)
        s_ant(0.3 * math.sin(w * 6), 0.2 * a)
    elif clip in ("Roar", "Phase"):  # Halftime rattle / a new phase: claws up and wide, shaking, mouth wide open
        a = sm(u / 0.25) * (1 - sm((u - 0.8) / 0.2))
        sh = math.sin(u * (70 if clip == "Phase" else 55)) * a
        for side in ("L", "R"):
            L = 1 if side == "L" else -1
            s_claw(side, raise_=0.85 * a + 0.05 * sh, inward=-0.45 * a + 0.04 * sh * L, wrist=0.3 * a,
                   open_=0.7 * a * (0.6 + 0.4 * max(0.0, math.sin(u * 24 + L))))
        s_mouth(open_=0.25 + 0.75 * a, chew=0.6 * math.sin(u * 30))
        s_eyes(tilt=-0.2 * a, fold=-0.12 * a + 0.03 * sh, turn=0.05 * sh)
        s_ant(0.5 * a, 0.3 * a + 0.1 * sh)
        s_legs(lambda sd, i: (0.15 * a * (1 if i < 3 else 0.4) + 0.03 * sh, 0.0, 0.05 * a))
        s_root(0.05 * a)
        rot("Body", x=0.06 * a + 0.01 * sh)
    elif clip == "Hit":  # flinch: claws snap in to guard, eyes duck, mouth shuts then gasps
        k = math.sin(sm(u / 0.3) * math.pi) * (1 - u) + 0.0
        for side in ("L", "R"):
            s_claw(side, raise_=-0.15 * k, inward=0.35 * k, open_=-0.05 * k)
        s_eyes(fold=0.5 * k, tilt=-0.2 * k)
        s_mouth(open_=0.05 + 0.5 * sm((u - 0.3) / 0.3) * (1 - u), chew=0.0)
        s_ant(-0.3 * k, -0.3 * k)
        s_legs(lambda sd, i: (-0.08 * k, 0.0, 0.1 * k))
        s_root(-0.02 * k)
    elif clip == "Weak":  # dazed: claws flat on the deck, legs splayed, eyes droop and wobble, mouth hanging open
        k = sm(u / 0.15) if u < 0.5 else 1.0
        wob = math.sin(w * 3)
        for side in ("L", "R"):
            s_claw(side, raise_=-0.3, inward=-0.2, wrist=-0.2, open_=0.25 + 0.05 * wob)
        s_eyes(fold=0.55 + 0.1 * wob, turn=0.25 * math.sin(w), tilt=0.15)
        s_mouth(open_=0.65 + 0.1 * math.sin(w * 2), chew=0.2 * math.sin(w * 6))
        s_ant(0.1 * wob, 0.4)
        s_legs(lambda sd, i: (-0.12, 0.05 * math.sin(w * 2 + i), -0.15))
        s_root(-0.05)
    elif clip == "Death":  # pulls everything in under its shell and sinks (limbs tucked, eyes laid down)
        st = sm(u / 0.3)
        tuck = sm((u - 0.2) / 0.5)
        for side in ("L", "R"):
            s_claw(side, raise_=-0.2 * st - 0.15 * tuck, inward=0.6 * tuck, wrist=-0.4 * tuck, open_=0.3 * st * (1 - tuck))
        s_eyes(fold=1.05 * tuck + 0.2 * st * math.sin(u * 20) * (1 - tuck))
        s_mouth(open_=0.6 * st * (1 - tuck) + 0.05, chew=0.0)
        s_ant(-0.6 * tuck, -0.8 * tuck)
        s_legs(lambda sd, i: (0.2 * tuck, (0.25 if i < 3 else -0.25) * tuck, 1.3 * tuck))  # folded down under
        s_root(-0.35 * tuck)
    elif clip == "Showcase":  # a living pose: big claw up and open, the other low, eyes turned, mouth open
        s_claw("R", raise_=0.75, inward=0.1, wrist=0.35, open_=0.7)
        s_claw("L", raise_=0.15, inward=-0.15, open_=0.35)
        s_mouth(open_=0.8, chew=0.5)
        s_eyes(turn=0.25, tilt=0.1, cross=0.15)
        s_ant(0.3, 0.2)
        s_legs(lambda sd, i: (0.35, -0.2, 0.25) if (sd, i) == ("L", 1) else (0.0, 0.0, 0.0))
    # follow-through after a strike / hit: antennae and stalks lag and settle
    hit_at = {"Attack": 0.55, "Wave": 0.55, "Sweep": 0.55, "Hit": 0.15, "Phase": 0.5}.get(clip)
    if hit_at is not None and u > hit_at:
        e = u - hit_at
        k = math.exp(-5 * e)
        s_ant(0.3 * k * math.sin(16 * e), 0.2 * k * math.sin(13 * e))
        s_eyes(tilt=0.12 * k * math.sin(14 * e - 0.6), turn=0.08 * k * math.sin(11 * e))


# ---------------------------------------------------------------------------------------------- remake-iggy
# Iggy Rex (iggy.py): a lizard-man with a crab claw. Armature-space turns (qrot): SX+ tips a forward-pointing bone
# down / swings a hanging limb back / leans an upright bone forward; SZ+ turns to his left; SY+ swings a hanging limb
# toward his right (-X). No root roll or big body pitch: BossService moves him and BossSwing rears / rolls him.
def ig_head(turn=0.0, nod=0.0, tilt=0.0):
    qrot("Neck", SZ, 0.4 * turn)
    qrot("Head", SZ, 0.6 * turn)
    qrot("Neck", SX, 0.4 * nod)
    qrot("Head", SX, 0.6 * nod)
    qrot("Head", SY, tilt)


def ig_jaw(o):
    qrot("Jaw", SX, o)


def ig_blink(b):
    qrot("Lid_L", SX, 1.25 * b)
    qrot("Lid_R", SX, 1.25 * b)


def ig_dew(p):
    qrot("Dewlap", SX, -p)


def ig_arm(side, fwd=0.0, out=0.0, bend=0.0, wrist=0.0):
    L = 1 if side == "L" else -1
    qrot("Arm_%s_Upper" % side, SX, -fwd)
    qrot("Arm_%s_Upper" % side, SY, -out * L)
    qrot("Arm_%s_Lower" % side, SX, -bend)
    qrot("Arm_L_Hand" if side == "L" else "Claw_R_Hand", SX, -wrist)


def ig_pincer(o):
    qrot("Claw_R_Pincer", SX, -o)


def ig_leg(side, fwd=0.0, knee=0.0, out=0.0):
    L = 1 if side == "L" else -1
    qrot("Leg_%s_Upper" % side, SX, -fwd)
    qrot("Leg_%s_Upper" % side, SY, -out * L)
    qrot("Leg_%s_Lower" % side, SX, knee)
    qrot("Leg_%s_Foot" % side, SX, -0.6 * knee + 0.5 * fwd)


def ig_tail(fn):
    for i, n in enumerate(TAILS):
        yaw, lift = fn(i)
        qrot(n, SZ, yaw)
        qrot(n, SX, lift)


def ig_body(lean=0.0, turn=0.0):
    qrot("Spine", SX, 0.5 * lean)
    qrot("Chest", SX, 0.5 * lean)
    qrot("Spine", SZ, 0.5 * turn)
    qrot("Chest", SZ, 0.5 * turn)


def ig_tongue(out=0.0, curl=0.0, wag=0.0):
    if "Tongue1" in HAS:
        pb["Tongue1"].location = (0, out, 0)
    for k, n in enumerate(("Tongue1", "Tongue2", "Tongue3")):
        qrot(n, SX, curl * (0.5 + 0.3 * k))
        qrot(n, SZ, wag * (0.4 + 0.3 * k))


def ig_root(up=0.0, fwd=0.0):
    if "Root" in HAS:
        pb["Root"].location = (0, up, fwd)


def iggy_pose(clip, u):
    w = 2 * math.pi * u
    sm = smooth3
    blink = lambda c, d=0.06: max(0.0, 1 - abs(u - c) / d) ** 0.7  # one blink centred at u = c
    if clip == "Idle":
        br = math.sin(2 * w)
        ig_body(lean=0.02 * br)
        ig_head(turn=0.45 * math.sin(w + 1.0), nod=0.06 * math.sin(2 * w + 0.5), tilt=0.16 * math.sin(w * 2 + 0.3))
        ig_jaw(0.06 + 0.05 * max(0.0, br))
        ig_blink(max(blink(0.3), blink(0.78)))
        ig_dew(0.08 * max(0.0, math.sin(w * 2)))
        ig_arm("L", fwd=0.15 + 0.05 * math.sin(w), out=0.12, bend=0.35 + 0.05 * br)
        ig_arm("R", fwd=0.35 + 0.06 * math.sin(w + 1), out=0.15, bend=0.45, wrist=0.1 * math.sin(w))
        ig_pincer(0.12 + 0.25 * max(0.0, math.sin(2 * w + 1)) ** 3)
        for sd in ("L", "R"):
            ig_leg(sd, fwd=0.12, knee=0.25)
        ig_tail(lambda i: (0.12 * (1 + 0.3 * i) * math.sin(w - 0.6 * i), 0.02 * math.sin(2 * w - i)))
        ig_tongue(0.0, 0.0)
    elif clip == "Walk":  # a heavy two-legged stomp, arms swinging against the legs, tail balancing
        for sd, ph in (("L", 0.0), ("R", math.pi)):
            a = 2 * w * 0.5 + ph
            ig_leg(sd, fwd=0.12 + 0.42 * math.sin(a), knee=0.25 + 0.45 * max(0.0, math.sin(a + 1.3)))
        ig_arm("L", fwd=0.15 - 0.3 * math.sin(w), out=0.12, bend=0.4)
        ig_arm("R", fwd=0.4 + 0.2 * math.sin(w), out=0.15, bend=0.45)
        ig_body(lean=0.08, turn=0.08 * math.sin(w))
        ig_head(turn=-0.08 * math.sin(w), nod=0.04 * math.sin(2 * w))
        ig_jaw(0.08)
        ig_blink(blink(0.5))
        ig_tail(lambda i: (-0.14 * (1 + 0.3 * i) * math.sin(w - 0.7 * i), 0.0))
        ig_root(up=0.04 * abs(math.sin(w)))
        ig_pincer(0.12)
    elif clip == "Attack":  # Claw Snap: the claw swings back and up, opens wide, then snaps shut across the deck
        wind = sm(u / 0.45)
        strike = sm((u - 0.45) / 0.1)
        rec = sm((u - 0.65) / 0.35)
        up = wind * (1 - strike) * (1 - rec)
        hit = strike * (1 - rec)
        ig_arm("R", fwd=0.35 + 0.9 * up + 1.0 * hit, out=0.5 * up - 0.25 * hit, bend=0.45 + 0.4 * up - 0.3 * hit,
               wrist=0.35 * up - 0.2 * hit)
        ig_pincer(0.12 + 0.75 * up * (1 - strike) + 0.0)
        ig_arm("L", fwd=0.2 - 0.3 * up, out=0.3 * up, bend=0.4)
        ig_body(lean=-0.06 * up + 0.14 * hit, turn=-0.25 * up + 0.3 * hit)
        ig_head(turn=-0.2 * up + 0.2 * hit, nod=-0.15 * up + 0.12 * hit)
        ig_jaw(0.1 + 0.45 * up + 0.25 * hit)
        ig_blink(0.6 * hit)
        ig_dew(0.2 * up)
        for sd in ("L", "R"):
            ig_leg(sd, fwd=0.12 + 0.1 * up, knee=0.25 + 0.2 * up)
        ig_tail(lambda i: (0.25 * up * (1 + 0.2 * i) - 0.2 * hit, 0.05 * up))
    elif clip == "Sweep":  # Tail Sweep: crouches, coils the tail to one side, then whips it right across
        wind = sm(u / 0.45)
        strike = sm((u - 0.45) / 0.15)
        rec = sm((u - 0.65) / 0.35)
        s = (wind - 2 * strike) * (1 - rec)
        crouch = wind * (1 - rec)
        ig_tail(lambda i: (0.45 * s * (1 + 0.25 * i), -0.08 * crouch))
        ig_body(lean=0.12 * crouch, turn=-0.35 * s)
        ig_head(turn=0.3 * s, nod=0.05 * crouch)
        for sd in ("L", "R"):
            ig_leg(sd, fwd=0.12 + 0.2 * crouch, knee=0.25 + 0.45 * crouch)
        ig_arm("L", fwd=0.15, out=0.35 * crouch, bend=0.4)
        ig_arm("R", fwd=0.35, out=0.35 * crouch, bend=0.45)
        ig_jaw(0.1 + 0.35 * strike * (1 - rec))
        ig_root(up=-0.08 * crouch)
        ig_pincer(0.2)
    elif clip == "Tongue":  # Tongue Grab: head back, mouth wide, the tongue shoots out and reels back
        aim = sm(u / 0.5) * (1 - sm((u - 0.85) / 0.15))
        shot = sm((u - 0.5) / 0.08) * (1 - sm((u - 0.72) / 0.18))
        ig_head(nod=-0.25 * aim + 0.25 * shot, tilt=0.06 * math.sin(u * 30) * aim)
        ig_jaw(0.15 + 0.35 * aim + 0.25 * shot)
        ig_tongue(out=0.55 * shot, curl=-0.25 * shot + 0.15 * aim * (1 - shot), wag=0.15 * math.sin(u * 40) * aim)
        ig_dew(0.3 * aim)
        ig_body(lean=-0.06 * aim + 0.1 * shot)
        ig_arm("L", fwd=0.2, out=0.2 * aim, bend=0.5)
        ig_arm("R", fwd=0.45, out=0.2 * aim, bend=0.5)
        ig_blink(blink(0.52, 0.05))
        for sd in ("L", "R"):
            ig_leg(sd, fwd=0.12, knee=0.25 + 0.1 * aim)
        ig_tail(lambda i: (0.1 * math.sin(w * 2 - i), 0.05 * aim))
    elif clip == "Shake":  # Tower Shake: two stomps, arms up, roaring
        a = sm(u / 0.15) * (1 - sm((u - 0.85) / 0.15))
        st = [max(0.0, math.sin(w * 2 + ph)) for ph in (0.0, math.pi)]
        ig_leg("L", fwd=0.12 + 0.5 * st[0] * a, knee=0.25 + 0.7 * st[0] * a)
        ig_leg("R", fwd=0.12 + 0.5 * st[1] * a, knee=0.25 + 0.7 * st[1] * a)
        ig_arm("L", fwd=0.15 + 1.4 * a, out=0.5 * a, bend=0.3 + 0.3 * a)
        ig_arm("R", fwd=0.35 + 1.2 * a, out=0.5 * a, bend=0.4, wrist=0.3 * a)
        ig_pincer(0.15 + 0.6 * a * max(0.0, math.sin(u * 30)))
        ig_head(nod=-0.3 * a, tilt=0.08 * math.sin(u * 40) * a)
        ig_jaw(0.15 + 0.55 * a)
        ig_dew(0.35 * a)
        ig_tail(lambda i: (0.2 * math.sin(w * 2 - i) * a, 0.1 * a))
    elif clip == "Puff":  # chin on the raft, the orange throat flap puffed out and pulsing: the weak spot
        k = sm(u / 0.2) if u < 0.5 else 1.0
        pulse = 0.5 + 0.5 * math.sin(w * 2)
        ig_dew(0.5 + 0.35 * pulse)
        ig_head(nod=-0.25 * k, turn=0.12 * math.sin(w), tilt=0.1 * math.sin(w + 1))
        ig_jaw(0.2 + 0.1 * pulse)
        ig_tongue(out=0.08, curl=0.2, wag=0.2 * math.sin(w * 2))
        ig_blink(max(blink(0.25), blink(0.7)))
        ig_body(lean=0.05)
        ig_arm("L", fwd=0.3, out=0.25, bend=0.6)
        ig_arm("R", fwd=0.45, out=0.25, bend=0.5)
        ig_pincer(0.15)
        for sd in ("L", "R"):
            ig_leg(sd, fwd=0.12, knee=0.3)
        ig_tail(lambda i: (0.1 * math.sin(w - i * 0.6), 0.0))
    elif clip in ("Roar", "Phase"):  # a new phase: head back, mouth wide, claw up snapping, chest out
        a = sm(u / 0.25) * (1 - sm((u - 0.8) / 0.2))
        sh = math.sin(u * (70 if clip == "Phase" else 55)) * a
        ig_head(nod=-0.5 * a, tilt=0.05 * sh, turn=0.04 * sh)
        ig_jaw(0.1 + 0.62 * a)
        ig_tongue(out=0.06 * a, curl=0.35 * a, wag=0.1 * sh)
        ig_dew(0.4 * a)
        ig_body(lean=-0.18 * a)
        ig_arm("L", fwd=0.2 + 0.6 * a, out=0.7 * a, bend=0.5 * a, wrist=0.2 * a)
        ig_arm("R", fwd=0.35 + 0.9 * a, out=0.6 * a, bend=0.3, wrist=0.3 * a)
        ig_pincer(0.15 + 0.7 * a * (0.6 + 0.4 * max(0.0, math.sin(u * 24))))
        for sd in ("L", "R"):
            ig_leg(sd, fwd=0.12, knee=0.25 + 0.12 * a, out=0.08 * a)
        ig_tail(lambda i: (0.15 * sh * (1 + 0.2 * i), 0.12 * a))
        ig_blink(0.0)
    elif clip == "Taunt":  # fixes his hard hat with the left hand, a little head waggle
        a = sm(u / 0.25) * (1 - sm((u - 0.75) / 0.25))
        ig_arm("L", fwd=0.15 + 1.55 * a, out=0.55 * a, bend=0.35 + 1.3 * a, wrist=0.3 * a)
        ig_head(tilt=-0.2 * a + 0.06 * math.sin(u * 20) * a, nod=-0.05 * a, turn=0.15 * a)
        ig_jaw(0.08 + 0.2 * a * max(0.0, math.sin(u * 14)))
        ig_blink(blink(0.55, 0.07))
        ig_arm("R", fwd=0.35 + 0.2 * a, out=0.2 * a, bend=0.45)
        ig_pincer(0.15 + 0.4 * a * max(0.0, math.sin(u * 18)))
        ig_body(lean=-0.04 * a)
        for sd in ("L", "R"):
            ig_leg(sd, fwd=0.12, knee=0.25)
        ig_tail(lambda i: (0.3 * a * math.sin(u * 12 - i), 0.05))
    elif clip == "Hit":  # flinch: head jerks back, eyes shut, arms in
        k = math.sin(sm(u / 0.3) * math.pi) * (1 - u)
        ig_head(nod=-0.3 * k, turn=0.2 * k, tilt=0.15 * k)
        ig_jaw(0.08 + 0.35 * k)
        ig_blink(min(1.0, 2 * k))
        ig_body(lean=-0.12 * k)
        ig_arm("L", fwd=0.15 + 0.4 * k, out=-0.05, bend=0.4 + 0.6 * k)
        ig_arm("R", fwd=0.35 + 0.3 * k, bend=0.45 + 0.4 * k)
        for sd in ("L", "R"):
            ig_leg(sd, fwd=0.12, knee=0.25 + 0.15 * k)
        ig_tail(lambda i: (0.25 * k * math.sin(i + 1), 0.1 * k))
        ig_pincer(0.1)
    elif clip == "Weak":  # dazed: head lolling, eyes half shut, tongue hanging out, claw dragging
        k = sm(u / 0.15) if u < 0.5 else 1.0
        wob = math.sin(w)
        ig_head(nod=0.3 * k, turn=0.3 * wob, tilt=0.25 * math.sin(w + 1.2))
        ig_jaw(0.35 + 0.08 * math.sin(w * 2))
        ig_tongue(out=0.12, curl=0.45, wag=0.25 * wob)
        ig_blink(0.55 + 0.1 * math.sin(w * 3))
        ig_dew(0.15)
        ig_body(lean=0.15 * k)
        ig_arm("L", fwd=0.05, out=0.1, bend=0.15)
        ig_arm("R", fwd=0.1, out=0.05, bend=0.2, wrist=-0.2)
        ig_pincer(0.3)
        for sd in ("L", "R"):
            ig_leg(sd, fwd=0.2, knee=0.5, out=0.1)
        ig_root(up=-0.1 * k)
        ig_tail(lambda i: (0.08 * math.sin(w - i), -0.05))
    elif clip == "Death":  # beaten: wobbles, sits back on his tail, arms flop, head drops (then he shrinks)
        st = sm(u / 0.35)
        sit = sm((u - 0.25) / 0.45)
        ig_head(nod=0.45 * sit, turn=0.25 * math.sin(u * 14) * st * (1 - sit), tilt=0.2 * sit)
        ig_jaw(0.3 * st + 0.1 * sit)
        ig_tongue(out=0.1 * sit, curl=0.5 * sit)
        ig_blink(0.3 * st + 0.7 * sit)
        ig_body(lean=0.25 * sit)
        ig_arm("L", fwd=0.0, out=0.25 * sit, bend=0.1)
        ig_arm("R", fwd=0.05, out=0.2 * sit, bend=0.15)
        ig_pincer(0.35 * sit)
        for sd in ("L", "R"):
            ig_leg(sd, fwd=0.12 + 0.9 * sit, knee=0.25 + 0.9 * sit, out=0.2 * sit)
        ig_root(up=-0.55 * sit)
        ig_tail(lambda i: (0.15 * sit, -0.15 * sit if i < 2 else 0.0))
    elif clip == "Showcase":  # a living pose: claw up and open, head turned and tilted, mouth open, one foot forward
        ig_arm("R", fwd=0.25, out=0.35, bend=0.75, wrist=0.25)
        ig_pincer(0.7)
        ig_arm("L", fwd=0.35, out=0.3, bend=0.8)
        ig_head(turn=-0.35, tilt=0.15, nod=-0.05)
        ig_jaw(0.45)
        ig_tongue(out=0.05, curl=0.3)
        ig_dew(0.3)
        ig_body(lean=0.04, turn=0.12)
        ig_leg("L", fwd=0.45, knee=0.45)
        ig_leg("R", fwd=0.0, knee=0.2)
        ig_tail(lambda i: (0.2 + 0.06 * i, 0.03))
    # follow-through after a strike / hit / roar: tail, head and the throat flap lag and settle
    hit_at = {"Attack": 0.55, "Sweep": 0.6, "Hit": 0.15, "Phase": 0.5, "Roar": 0.5, "Tongue": 0.58, "Shake": 0.5}.get(clip)
    if hit_at is not None and u > hit_at:
        e = u - hit_at
        k = math.exp(-5 * e)
        ig_tail(lambda i: (0.18 * k * math.sin(16 * e - i * 0.9) * (1 + 0.25 * i), 0.0))
        ig_head(nod=0.08 * k * math.sin(14 * e - 0.8), tilt=0.06 * k * math.sin(11 * e))
        ig_dew(0.2 * k * math.sin(18 * e))


# ---------------------------------------------------------------------------------------------- remake-sal
# Big Sal (bigsal.py): a big tired building super with barnacle forearms, a water tank on his back and a hose nozzle in
# his right hand. Same armature-space turns as Iggy (qrot: SX+ tips a forward bone down / swings a hanging limb back /
# leans an upright bone forward; SZ+ turns to his left; SY+ swings a hanging limb toward his right). No root roll: the
# server turns him to face you and BossLife.client bobs and rolls his root. Clips follow HoodBossService's timing:
# Toss throws at 1.6 s, Spray fires at 1.6 s, Stomp lands at 1.4 s (HOOD_BOSS.Telegraph / StompTell).
SAL = NAME == "BigSal" and "Arm_R_Hand" in HAS


def sl_head(turn=0.0, nod=0.0, tilt=0.0):
    qrot("Neck", SZ, 0.4 * turn)
    qrot("Head", SZ, 0.6 * turn)
    qrot("Neck", SX, 0.4 * nod)
    qrot("Head", SX, 0.6 * nod)
    qrot("Head", SY, tilt)


def sl_jaw(o):
    qrot("Jaw", SX, o)


def sl_blink(b):  # 0 = his usual droopy half-open lids, 1 = shut, negative = eyes wide
    qrot("Lid_L", SX, 1.0 * b)
    qrot("Lid_R", SX, 1.0 * b)


def sl_arm(side, fwd=0.0, out=0.0, bend=0.0, wrist=0.0, twist=0.0):
    L = 1 if side == "L" else -1
    qrot("Arm_%s_Upper" % side, SX, -fwd)
    qrot("Arm_%s_Upper" % side, SY, -out * L)
    qrot("Arm_%s_Upper" % side, SZ, twist * L)
    qrot("Arm_%s_Lower" % side, SX, -bend)
    qrot("Arm_%s_Hand" % side, SX, -wrist)


def sl_leg(side, fwd=0.0, knee=0.0, out=0.0):
    L = 1 if side == "L" else -1
    qrot("Leg_%s_Upper" % side, SX, -fwd)
    qrot("Leg_%s_Upper" % side, SY, -out * L)
    qrot("Leg_%s_Lower" % side, SX, knee)
    qrot("Leg_%s_Foot" % side, SX, -0.6 * knee + 0.6 * fwd)


def sl_body(lean=0.0, turn=0.0, side=0.0):
    qrot("Spine", SX, 0.5 * lean)
    qrot("Chest", SX, 0.5 * lean)
    qrot("Spine", SZ, 0.5 * turn)
    qrot("Chest", SZ, 0.5 * turn)
    qrot("Spine", SY, 0.5 * side)


def sl_tongue(curl=0.0, wag=0.0):
    for k, n in enumerate(("Tongue1", "Tongue2", "Tongue3")):
        qrot(n, SX, curl * (0.5 + 0.3 * k))
        qrot(n, SZ, wag * (0.4 + 0.3 * k))


def sl_root(up=0.0, fwd=0.0):
    if "Root" in HAS:
        pb["Root"].location = (0, up, fwd)


def sl_stand(k=1.0):  # his rest: knees a touch soft, arms hanging a little out round the belly
    for sd in ("L", "R"):
        sl_leg(sd, fwd=0.06 * k, knee=0.12 * k, out=0.03 * k)
        sl_arm(sd, fwd=0.1 * k, out=0.12 * k, bend=0.25 * k)


def sal_pose(clip, u):
    w = 2 * math.pi * u
    sm = smooth3
    blink = lambda c, d=0.05: max(0.0, 1 - abs(u - c) / d) ** 0.7
    if clip == "Idle":  # fight stance: fists up a bit, heavy breathing, looks round at the crew
        br = math.sin(2 * w)
        for sd in ("L", "R"):
            sl_leg(sd, fwd=0.08, knee=0.2, out=0.06)
        sl_arm("L", fwd=0.45 + 0.04 * br, out=0.18, bend=1.15 + 0.05 * br, wrist=0.15)
        sl_arm("R", fwd=0.35 + 0.04 * math.sin(2 * w + 1), out=0.2, bend=1.0, wrist=0.1)
        sl_body(lean=0.06 + 0.025 * br, turn=0.06 * math.sin(w))
        sl_head(turn=0.45 * math.sin(w + 0.8), nod=0.05 * math.sin(2 * w + 0.5), tilt=0.1 * math.sin(w * 2 + 0.3))
        sl_jaw(0.08 + 0.07 * max(0.0, br))
        sl_blink(max(blink(0.3), blink(0.8)))
        sl_root(up=-0.03 + 0.012 * br)
    elif clip == "Busy":  # counts and pats his crates, scratches his belly, hums "la la la"
        pat = max(0.0, math.sin(4 * w)) ** 2
        sl_stand()
        sl_arm("R", fwd=0.75 + 0.1 * math.sin(2 * w), out=0.05, bend=0.75 - 0.35 * pat, wrist=-0.3 + 0.5 * pat)
        sc_ = max(0.0, math.sin(w)) * (0.6 + 0.4 * math.sin(16 * w))
        sl_arm("L", fwd=0.35 + 0.15 * sc_, out=-0.1, bend=1.3 + 0.25 * sc_, wrist=0.3)
        sl_body(lean=0.12, turn=-0.12 + 0.05 * math.sin(2 * w), side=0.05 * math.sin(2 * w))
        sl_head(turn=-0.15 + 0.22 * math.sin(2 * w), nod=0.25, tilt=0.18 * math.sin(2 * w + 0.6))
        sl_jaw(0.05 + 0.18 * max(0.0, math.sin(6 * w)))  # humming
        sl_blink(max(blink(0.2), blink(0.65)) + 0.15)
        sl_root(up=0.015 * math.sin(4 * w))
    elif clip == "Notice":  # jumps, eyes wide, points at you shouting, then fists up
        hop = math.sin(min(1.0, u / 0.3) * math.pi)
        pt = sm((u - 0.15) / 0.15) * (1 - sm((u - 0.7) / 0.2))
        fist = sm((u - 0.7) / 0.2)
        sl_root(up=0.18 * hop)
        for sd in ("L", "R"):
            sl_leg(sd, fwd=0.08 + 0.2 * hop, knee=0.2 + 0.5 * hop, out=0.06)
        sl_arm("R", fwd=0.25 + 1.25 * pt + 0.15 * fist, out=0.1 - 0.15 * pt + 0.1 * fist, bend=0.3 * (1 - pt) + 1.0 * fist,
               wrist=0.1)
        sl_arm("L", fwd=0.2 + 0.4 * hop + 0.3 * fist, out=0.3 * hop + 0.1, bend=0.6 + 0.5 * fist)
        sl_body(lean=-0.1 * hop + 0.08 * pt, turn=-0.15 * pt)
        sl_head(nod=-0.2 * hop + 0.1 * pt, tilt=0.05 * math.sin(u * 40) * pt, turn=0.1 * pt)
        sl_jaw(0.15 + 0.35 * hop + 0.3 * pt * (0.7 + 0.3 * math.sin(u * 50)))
        sl_blink(-0.6 * max(hop, pt))
    elif clip == "Toss":  # reaches up behind his head for a trash can, holds it high, throws it at 1.6 s
        T = 2.2
        th = 1.6 / T
        wind = sm(u / 0.35)
        strike = sm((u - th + 0.05) / 0.1)
        rec = sm((u - th - 0.08) / (1 - th - 0.08))
        up = wind * (1 - strike)
        hit = strike * (1 - rec)
        for sd in ("L", "R"):
            sl_arm(sd, fwd=0.2 + 2.6 * up + 1.2 * hit, out=0.3 * up + 0.1, bend=0.25 + 0.9 * up - 0.2 * hit, wrist=0.3 * up)
        sl_body(lean=-0.22 * up + 0.3 * hit)
        sl_head(nod=-0.25 * up + 0.15 * hit, tilt=0.04 * math.sin(u * 30) * up)
        sl_jaw(0.1 + 0.2 * up + 0.4 * hit)
        sl_leg("L", fwd=0.08 + 0.3 * hit, knee=0.2 + 0.2 * up + 0.2 * hit)
        sl_leg("R", fwd=0.08 - 0.15 * up, knee=0.2 + 0.15 * up)
        sl_blink(0.5 * hit)
        sl_root(up=0.04 * up - 0.06 * hit)
    elif clip == "Spray":  # braces, aims the hose low at you, the jet fires at 1.6 s and shoves him back
        T = 2.2
        th = 1.6 / T
        aim = sm(u / 0.3) * (1 - sm((u - 0.9) / 0.1))
        jet = sm((u - th) / 0.04) * (1 - sm((u - th - 0.18) / 0.12))
        shake = math.sin(u * 90) * jet
        sl_arm("R", fwd=0.95 * aim, out=0.15 * aim, bend=0.35 + 0.2 * aim - 0.15 * jet, wrist=0.3 * aim + 0.05 * shake)
        sl_arm("L", fwd=0.2 + 0.9 * aim, out=-0.2 * aim, bend=0.3 + 0.6 * aim)
        sl_body(lean=0.15 * aim - 0.18 * jet, turn=0.12 * aim, side=0.02 * shake)
        sl_head(nod=0.12 * aim - 0.12 * jet, turn=0.08 * aim, tilt=0.03 * shake)
        sl_jaw(0.08 + 0.2 * aim + 0.25 * jet)
        sl_leg("L", fwd=0.08 + 0.35 * aim, knee=0.2 + 0.25 * aim, out=0.08)
        sl_leg("R", fwd=0.08 - 0.25 * aim, knee=0.2 + 0.1 * aim, out=0.08)
        sl_blink(0.3 * aim + 0.4 * jet)
        sl_root(up=-0.06 * aim, fwd=0.05 * jet)
    elif clip == "Stomp":  # rises up, right knee high, arms up; slams down at 1.4 s
        T = 2.0
        th = 1.4 / T
        rise = sm(u / (th - 0.05))
        land = sm((u - th) / 0.05)
        rec = sm((u - th - 0.1) / (1 - th - 0.1))
        up = rise * (1 - land)
        sq = land * (1 - rec)
        sl_leg("R", fwd=0.08 + 1.1 * up, knee=0.2 + 1.2 * up + 0.3 * sq)
        sl_leg("L", fwd=0.08 + 0.15 * sq, knee=0.2 - 0.1 * up + 0.45 * sq)
        for sd in ("L", "R"):
            sl_arm(sd, fwd=0.2 + 2.2 * up + 0.4 * sq, out=0.25 * up + 0.4 * sq, bend=0.4 + 0.5 * up - 0.2 * sq)
        sl_body(lean=-0.15 * up + 0.3 * sq, side=0.06 * up)
        sl_head(nod=-0.2 * up + 0.25 * sq)
        sl_jaw(0.1 + 0.3 * up + 0.45 * sq)
        sl_blink(0.7 * sq)
        sl_root(up=0.12 * up - 0.2 * sq)
    elif clip == "Taunt":  # shakes his fist at you, grumbling
        a = sm(u / 0.2) * (1 - sm((u - 0.8) / 0.2))
        sh = math.sin(u * 38) * a
        sl_stand()
        sl_arm("R", fwd=0.9 * a, out=0.25 * a, bend=0.25 + 1.4 * a, wrist=0.15 * sh)
        qrot("Arm_R_Upper", SX, -0.12 * sh)
        sl_arm("L", fwd=0.1 * a, out=0.1 * a, bend=0.2 * a)
        sl_body(lean=0.08 * a, turn=0.15 * a)
        sl_head(nod=0.1 * a, tilt=0.06 * sh, turn=0.05 * sh)
        sl_jaw(0.1 + 0.3 * a * (0.5 + 0.5 * math.sin(u * 30)))
        sl_blink(0.2 * a)
    elif clip == "Brow":  # wipes his brow with the left hand, a big tired sigh
        a = sm(u / 0.25) * (1 - sm((u - 0.75) / 0.25))
        wipe = math.sin(u * 14) * a
        sl_stand()
        sl_arm("L", fwd=1.3 * a, out=-0.35 * a, bend=0.25 + 1.75 * a, wrist=0.3 * a, twist=0.2 * wipe)
        sl_head(nod=-0.15 * a, tilt=0.12 * a, turn=0.05 * wipe)
        sl_jaw(0.06 + 0.3 * a * max(0.0, math.sin(u * math.pi * 1.5)))
        sl_blink(0.6 * a)
        sl_body(lean=-0.05 * a)
        sl_root(up=-0.03 * a)
    elif clip == "Roar":  # a new stage: head back, mouth wide, flexes both barnacle arms
        a = sm(u / 0.25) * (1 - sm((u - 0.8) / 0.2))
        sh = math.sin(u * 55) * a
        sl_head(nod=-0.5 * a, tilt=0.04 * sh, turn=0.03 * sh)
        sl_jaw(0.1 + 0.6 * a)
        sl_tongue(curl=0.35 * a, wag=0.1 * sh)
        sl_body(lean=-0.18 * a)
        for sd in ("L", "R"):
            sl_arm(sd, fwd=0.2 + 0.4 * a, out=0.2 + 1.0 * a, bend=0.4 + 1.3 * a, wrist=0.2 * a)
            sl_leg(sd, fwd=0.08, knee=0.2 + 0.15 * a, out=0.06 + 0.08 * a)
        sl_blink(-0.5 * a)
        sl_root(up=-0.05 * a)
    elif clip == "Phase":  # the comeback: drinks from his hose nozzle, shudders, then flexes, angrier
        drink = sm(u / 0.2) * (1 - sm((u - 0.55) / 0.15))
        gulp = math.sin(u * 30) * drink
        shud = math.sin(u * 70) * sm((u - 0.5) / 0.1) * (1 - sm((u - 0.75) / 0.1))
        flex = sm((u - 0.7) / 0.15) * (1 - sm((u - 0.92) / 0.08))
        sl_arm("R", fwd=1.1 * drink + 0.4 * flex, out=-0.25 * drink + 1.0 * flex, bend=0.25 + 1.9 * drink + 1.2 * flex,
               wrist=0.4 * drink)
        sl_arm("L", fwd=0.15 + 0.4 * flex, out=0.12 + 1.0 * flex, bend=0.3 + 1.2 * flex)
        sl_head(nod=-0.35 * drink + 0.04 * gulp - 0.3 * flex, tilt=0.06 * shud, turn=0.05 * shud)
        sl_jaw(0.22 * drink + 0.04 * gulp + 0.6 * flex)
        sl_body(lean=-0.12 * drink - 0.1 * flex, side=0.03 * shud)
        sl_blink(0.8 * drink - 0.6 * flex)
        for sd in ("L", "R"):
            sl_leg(sd, fwd=0.08, knee=0.2 + 0.1 * flex, out=0.06)
    elif clip == "Hit":  # flinch: head jerks back, eyes shut, shoulders up
        k = math.sin(sm(u / 0.3) * math.pi) * (1 - u)
        sl_head(nod=-0.3 * k, turn=0.2 * k, tilt=0.15 * k)
        sl_jaw(0.08 + 0.35 * k)
        sl_blink(min(1.0, 2 * k))
        sl_body(lean=-0.12 * k)
        for sd in ("L", "R"):
            sl_arm(sd, fwd=0.15 + 0.5 * k, out=0.1, bend=0.4 + 0.8 * k)
            sl_leg(sd, fwd=0.08, knee=0.2 + 0.15 * k)
    elif clip == "Weak":  # the valve is open: bent over, hands on his knees, panting hard
        k = sm(u / 0.15) if u < 0.5 else 1.0
        pant = math.sin(4 * w)
        sl_body(lean=0.55 * k + 0.03 * pant)
        for sd in ("L", "R"):
            sl_leg(sd, fwd=0.3 * k, knee=0.5 * k, out=0.08)
            sl_arm(sd, fwd=0.55 * k, out=0.15, bend=0.2, wrist=-0.3 * k)
        sl_head(nod=-0.3 * k + 0.05 * pant, turn=0.2 * math.sin(w), tilt=0.1 * math.sin(w + 1))
        sl_jaw(0.3 + 0.15 * pant)
        sl_tongue(curl=0.2, wag=0.1 * math.sin(w * 2))
        sl_blink(0.5 + 0.1 * math.sin(3 * w))
        sl_root(up=-0.12 * k + 0.01 * pant)
    elif clip == "Death":  # beaten: wobbles, sits down heavy, arms flop, head drops (sad, never hurt)
        st = sm(u / 0.35)
        sit = sm((u - 0.25) / 0.45)
        sl_head(nod=0.45 * sit, turn=0.25 * math.sin(u * 14) * st * (1 - sit), tilt=0.2 * sit)
        sl_jaw(0.25 * st + 0.05 * sit)
        sl_blink(0.3 * st + 0.6 * sit)
        sl_body(lean=0.3 * sit)
        for sd in ("L", "R"):
            sl_arm(sd, fwd=0.2 * sit, out=0.2 * sit, bend=0.3 + 0.3 * sit)
            sl_leg(sd, fwd=0.08 + 1.1 * sit, knee=0.2 + 1.3 * sit, out=0.15 * sit)
        sl_root(up=-0.45 * sit)
    elif clip == "Showcase":  # a living pose: points at you with the nozzle, head turned, mouth open, one foot forward
        sl_arm("R", fwd=0.95, out=0.1, bend=0.3, wrist=0.2)
        sl_arm("L", fwd=0.5, out=0.25, bend=1.3)
        sl_head(turn=-0.3, tilt=0.12, nod=0.0)
        sl_jaw(0.4)
        sl_body(lean=0.08, turn=0.12)
        sl_leg("L", fwd=0.35, knee=0.35, out=0.05)
        sl_leg("R", fwd=-0.05, knee=0.15, out=0.05)
        sl_blink(-0.3)
    # follow-through after a throw, a shot, a slam or a hit: head and belly settle
    hit_at = {"Toss": 0.75, "Spray": 0.74, "Stomp": 0.72, "Hit": 0.15, "Roar": 0.5, "Notice": 0.35}.get(clip)
    if hit_at is not None and u > hit_at:
        e = u - hit_at
        kk = math.exp(-5 * e)
        sl_head(nod=0.08 * kk * math.sin(14 * e - 0.8), tilt=0.06 * kk * math.sin(11 * e))
        qrot("Spine", SX, 0.04 * kk * math.sin(12 * e))


GULL = "LeftArm1_LoResClavical" in HAS  # the gull keeps the old Creator Store bird's bone names (shared/BirdRig)
FWD = Vector((0, -1, 0))  # the creature's front, armature space
from mathutils import Quaternion


def qrot(n, axis, ang):
    """turn bone n by ang round an armature-space axis (at rest), on top of what it has"""
    if n not in HAS or abs(ang) < 1e-6:
        return
    b = pb[n]
    ax = (b.bone.matrix_local.to_3x3().inverted() @ axis).normalized()
    b.rotation_euler = (Quaternion(ax, ang) @ b.rotation_euler.to_quaternion()).to_euler("XYZ")


def gull_pose(clip, u):
    """the gull's own clips (realism-7). Fly: one wing beat, f = sin(2 pi u), + = wings down (BirdRig.Pose scrubs it
    from its flap value); the wrist folds and the hand sweeps back on the upstroke, the tips trail the beat, the head
    stays level, the tail steers. Glide: wings held in a shallow V, small balancing tilts, the head looks round."""
    w = 2 * math.pi * u
    UP = Vector((0, 0, 1))
    f = lambda lag: math.sin(w - lag)
    for s, side in ((1, "Left"), (-1, "Right")):  # left wing tip at +X: a turn of -a round the front axis lowers it
        cl, ua, la, hd = ("%sArm1_LoRes%s" % (side, k) for k in ("Clavical", "UpperArm", "LowerArm", "Hand"))
        if clip == "Fly":
            up_stroke = max(0.0, -math.cos(w))  # wings rising
            qrot(cl, FWD, -s * 0.7 * f(0))
            qrot(ua, FWD, -s * 0.15 * f(0.25))
            qrot(la, FWD, s * 0.3 * f(0.5))
            qrot(la, UP, s * 0.45 * up_stroke)  # the wrist folds: the hand sweeps back
            qrot(hd, FWD, s * 0.45 * f(0.9))
            qrot(hd, UP, s * 0.35 * up_stroke)
        else:
            qrot(cl, FWD, s * (0.12 + 0.04 * math.sin(w * 2 + s)))  # a shallow V, balancing
            qrot(la, FWD, -s * 0.06 * math.sin(w * 3 + 1))
            qrot(hd, FWD, -s * (0.08 + 0.05 * math.sin(w * 2 + 2 * s)))
    if clip == "Fly":
        qrot("Body", Vector((1, 0, 0)), 0.04 * f(0.3))
        qrot("Neck", Vector((1, 0, 0)), -0.06 * f(0.3))  # the head stays level against the beat
        qrot("Head", Vector((1, 0, 0)), -0.03 * f(0.6))
        qrot("Tail", Vector((1, 0, 0)), 0.1 * f(1.2))
    else:
        qrot("Body", FWD, 0.06 * math.sin(w))
        qrot("Neck", UP, 0.25 * math.sin(w + 0.5))  # looks round
        qrot("Head", UP, 0.3 * math.sin(w + 1.2))
        qrot("Head", Vector((1, 0, 0)), 0.12 * max(0.0, math.sin(w * 2)))  # glances down at the water
        qrot("Tail", FWD, 0.12 * math.sin(w + 2.0))


FISH = "Fin_L" in HAS and not LEGS and not WINGS and "Lure1" not in HAS and "Fluke" not in HAS  # remake-fin: the bull shark (fin.py)
GLOW = "Lure1" in HAS and "Tail6" in HAS  # remake-glowjaw: the night hunter eel (glowjaw.py)
UPV, SIDEV = Vector((0, 0, 1)), Vector((1, 0, 0))
FCHAIN = [("Head", 0.05, 1), ("Chest", 0.05, 1), ("Spine", 0.07, 1), ("Tail1", 0.13, -1), ("Tail2", 0.22, -1), ("Tail3", 0.34, -1)]


def fish_wave(w, amp, k=0.85, bias=0.0):
    """a travelling swim wave head -> tail: lateral turn of each bone round world up (tail bones point back, so their
    sign is flipped: + = that part of the body swings to +X)."""
    for p, (n, a, sg) in enumerate(FCHAIN):
        qrot(n, UPV, sg * (amp * a * math.sin(w - k * p) + bias * a))


def fish_fins(flap, back=0.0):
    """pectorals: flap > 0 raises both tips; back > 0 sweeps them back along the body (fast swimming)."""
    qrot("Fin_L", FWD, flap)
    qrot("Fin_R", FWD, -flap)
    qrot("Fin_L", UPV, back)
    qrot("Fin_R", UPV, -back)


def fish_root(roll=0.0, rise=0.0, fwd=0.0):
    """Root points up: local Z = the body's front (-Y), so rotation_euler z rolls round the length axis (+ = the left
    flank, +X, rises); location (side, up, forward)."""
    if "Root" in HAS:
        pb["Root"].rotation_euler = (0, 0, roll)
        pb["Root"].location = (0, rise, fwd)


def fish_pitch(n, ang):
    """+ = that end of the bone tips up (front bones point forward, tail bones back)."""
    qrot(n, SIDEV, -ang if n in ("Head", "Chest", "Spine", "Jaw") else ang)


def fish_pose(clip, u):
    """the shark's own clips (Fin.client maps his server moves onto them): Idle = slow cruise, Walk = fast swim, Attack =
    the charge (head back, jaw wide, lunge and snap), Sweep = the tail slap (coil, tail up, whip across), Hit = flinch,
    Phase = the show-off (arches, tail waves, grins), Roar = the tell / "Ta-daa!" (head up, jaw wide, head shake),
    Weak = belly up by the rim (jaw slack, fins paddling; the server rolls his hit box over, so no roll here), Death =
    beaten (dizzy, limp, held; rolled over by the server too), Thrash = tangled in the net (big fast bends, jaw snapping, rolling)."""
    w = 2 * math.pi * u
    if clip == "Idle":
        fish_wave(w * 2, 0.75)
        fish_fins(0.06 * math.sin(w * 2 + 1.0))
        fish_root(roll=0.03 * math.sin(w), rise=0.04 * math.sin(w * 2))
    elif clip == "Walk":
        fish_wave(w, 1.6)
        fish_fins(0.04 * math.sin(w * 2), back=0.18)
        fish_root(roll=0.04 * math.sin(w))
    elif clip == "Attack":
        wind = min(1, u / 0.45)
        strike = max(0, min(1, (u - 0.45) / 0.15))
        rec = max(0, (u - 0.6) / 0.4)
        hold = wind * (1 - strike)
        fish_pitch("Head", 0.22 * hold - 0.08 * strike * (1 - rec))
        fish_pitch("Chest", 0.08 * hold)
        rot("Jaw", x=0.75 * hold + 0.08 * strike * (1 - rec))
        fish_wave(w * 1.5, 1.2 * (1 - rec * 0.6), bias=0.0)
        fish_fins(0.25 * hold, back=0.3 * strike * (1 - rec))
        fish_root(rise=0.1 * hold, fwd=-0.35 * hold + 1.2 * strike * (1 - rec))
    elif clip == "Sweep":
        wind = min(1, u / 0.45)
        strike = max(0, min(1, (u - 0.45) / 0.15))
        rec = max(0, (u - 0.6) / 0.4)
        s = (wind - strike * 2) * (1 - rec)
        for n, a in (("Spine", 0.25), ("Tail1", 0.35), ("Tail2", 0.5), ("Tail3", 0.6)):
            qrot(n, UPV, (-1 if n.startswith("Tail") else 1) * -a * s)  # a C-bend: head and tail to the same side
        fish_pitch("Tail2", 0.35 * wind * (1 - strike))  # tail up out of the water ...
        fish_pitch("Tail3", 0.45 * wind * (1 - strike) - 0.3 * strike * (1 - rec))  # ... and down on the water
        fish_pitch("Head", -0.1 * wind * (1 - rec))
        rot("Jaw", x=0.25 * wind * (1 - rec))
        fish_root(roll=0.25 * s, rise=0.15 * wind * (1 - rec))
    elif clip == "Hit":
        k = math.sin(min(1, u / 0.3) * math.pi) * (1 - u)
        fish_pitch("Head", 0.25 * k)
        qrot("Head", UPV, 0.2 * k)
        rot("Jaw", x=0.4 * k)
        for n, a in (("Tail1", 0.2), ("Tail2", 0.3), ("Tail3", 0.4)):
            qrot(n, UPV, a * k)
        fish_fins(0.4 * k)
        fish_root(roll=0.2 * k)
    elif clip == "Phase":
        a = min(1, u / 0.25) * (1 - max(0, (u - 0.8) / 0.2))
        fish_pitch("Head", 0.3 * a)
        fish_pitch("Chest", 0.1 * a)
        fish_pitch("Tail1", 0.15 * a)
        fish_pitch("Tail2", 0.25 * a)
        rot("Jaw", x=0.5 * a)
        fish_wave(w * 3, 2.2 * a)
        fish_fins(0.35 * a + 0.15 * a * math.sin(w * 6))
        fish_root(rise=0.3 * a)
    elif clip == "Roar":
        a = min(1, u / 0.3) * (1 - max(0, (u - 0.8) / 0.2))
        fish_pitch("Head", 0.28 * a)
        fish_pitch("Chest", 0.08 * a)
        qrot("Head", UPV, 0.1 * math.sin(u * 50) * a)
        rot("Jaw", x=0.8 * a)
        fish_wave(w * 4, 0.8 * a)
        fish_fins(0.3 * a)
    elif clip == "Weak":
        k = min(1, u / 0.15)
        fish_root(roll=0.08 * math.sin(w), rise=0.05 * math.sin(w * 2))  # FinService rolls the hit box belly up
        rot("Jaw", x=0.32 * k + 0.05 * math.sin(w * 3))
        fish_wave(w, 0.5)
        fish_fins(0.25 * math.sin(w * 2))
        fish_pitch("Head", -0.06 * k)
    elif clip == "Death":
        fall = max(0, min(1, u / 0.55))
        e = fall * fall * (3 - 2 * fall)
        fish_root(roll=0.25 * math.sin(fall * math.pi * 2) * (1 - fall))  # FinService rolls the hit box belly up
        rot("Jaw", x=0.38 * e)
        fish_wave(w * 2, 0.6 * (1 - e) + 0.15)
        fish_fins(-0.35 * e)
        fish_pitch("Head", -0.08 * e)
        fish_pitch("Tail3", -0.12 * e)
    elif clip == "Thrash":
        fish_wave(w * 2, 3.0, k=0.5)
        rot("Jaw", x=0.3 + 0.3 * abs(math.sin(w * 3)))
        fish_fins(0.5 * math.sin(w * 4))
        fish_root(roll=0.35 * math.sin(w * 2 + 0.6), rise=0.1 * math.sin(w * 4))
        qrot("Head", UPV, 0.15 * math.sin(w * 2))
    elif clip == "Showcase":
        fish_wave(1.0, 1.6)
        fish_pitch("Head", 0.06)
        rot("Jaw", x=0.3)
        fish_fins(0.12)
        fish_root(roll=0.08)


# a/dolphins: the bottlenose dolphin (dolphin.py): Root (up), Spine > Chest > Head > Jaw / Blowhole / Eye_L / Eye_R,
# Tail1 > Tail2 > Tail3 > Fluke, Fin_L / Fin_R. Dolphins swim with an UP-AND-DOWN wave driven from the tail (not a
# fish's side-to-side): the flukes beat most, the peduncle bends, the head bobs a little against the beat. The Eye bones
# are never keyed (write_rbxmx leaves them out), so SurfaceLife turns the eyes to look at the player.
# SurfaceLife moves the whole dolphin along its path (and along the leap arc); these clips shape the body.
DOLPHIN = "Fluke" in HAS and "Blowhole" in HAS
DCHAIN = [("Head", 0.035), ("Chest", 0.03), ("Spine", 0.045), ("Tail1", 0.09), ("Tail2", 0.15), ("Tail3", 0.22), ("Fluke", 0.36)]
DFRONT = ("Head", "Chest", "Spine", "Jaw", "Blowhole")


def d_pitch(n, ang):
    """+ = that end of the bone tips up (front bones point forward, tail bones back)."""
    qrot(n, SIDEV, -ang if n in DFRONT else ang)


def d_wave(w, amp, k=0.75):
    """the dolphin's swim: a travelling vertical wave head -> flukes (+ at a bone = that part rises). The head moves a
    little against the tail, so the body pivots near the flippers."""
    for p, (n, a) in enumerate(DCHAIN):
        sg = -1 if n in DFRONT else 1
        d_pitch(n, sg * amp * a * math.sin(w - k * p))


def d_bend(amp):
    """a C-bend sideways for a turn: + = turns to its left (+X): head and tail swing to the same side."""
    for n, a in (("Head", 0.12), ("Chest", 0.1), ("Spine", 0.08), ("Tail1", 0.1), ("Tail2", 0.12), ("Tail3", 0.1), ("Fluke", 0.06)):
        qrot(n, UPV, a * amp if n in DFRONT else -a * amp)  # tail bones point back: the sign flips


def d_arc(amp):
    """the whole body curved along an arc (+ = both ends down: the leap's shape over the top)."""
    for n, a in (("Head", 0.18), ("Chest", 0.12), ("Spine", 0.07), ("Tail1", 0.09), ("Tail2", 0.15), ("Tail3", 0.18), ("Fluke", 0.15)):
        d_pitch(n, -a * amp)


def d_fins(out=0.0, back=0.0, scull=0.0):
    """flippers: out > 0 lifts the tips away from the body (spread), back > 0 sweeps them back flat (fast), scull =
    a small twist (steering, sculling)."""
    qrot("Fin_L", FWD, out)
    qrot("Fin_R", FWD, -out)
    qrot("Fin_L", UPV, back)
    qrot("Fin_R", UPV, -back)
    qrot("Fin_L", SIDEV, scull)
    qrot("Fin_R", SIDEV, scull)


def d_root(roll=0.0, pitch=0.0, rise=0.0, fwd=0.0):
    """Root: local Z = the body's front, so euler z rolls round the length (+ = the left flank rises); pitch + = nose up."""
    if "Root" in HAS:
        pb["Root"].rotation_euler = (0, 0, roll)
        pb["Root"].location = (0, rise, fwd)
        qrot("Root", SIDEV, pitch)


def ease(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def dolphin_pose(clip, u):
    w = 2 * math.pi * u
    if clip == "Idle":  # a slow glide just under the surface: an easy beat now and then, flippers trimming
        d_wave(w, 0.55)
        d_fins(out=0.06 + 0.04 * math.sin(w + 0.7), back=0.08, scull=0.08 * math.sin(w * 2))
        d_root(roll=0.03 * math.sin(w), rise=0.03 * math.sin(w + 1.6))
        rot("Jaw", x=0.02 + 0.02 * max(0.0, math.sin(w * 2)))
    elif clip == "Swim":  # cruising: one full fluke beat per loop
        d_wave(w, 1.0)
        d_fins(out=0.03, back=0.2, scull=0.05 * math.sin(w))
        d_root(rise=0.05 * math.sin(w + 2.4))
    elif clip == "FastSwim":  # porpoising speed: big strong beats, flippers tucked flat
        d_wave(w, 1.55, k=0.85)
        d_fins(out=-0.06, back=0.42)
        d_root(rise=0.08 * math.sin(w + 2.4), roll=0.02 * math.sin(w))
    elif clip in ("TurnL", "TurnR"):  # leans into the turn: rolls toward it, the body curved, still beating
        s = 1 if clip == "TurnL" else -1
        d_bend(s * 1.0)
        d_wave(w, 0.8)
        d_root(roll=-s * 0.35)
        qrot("Fin_L" if s > 0 else "Fin_R", SIDEV, 0.25)  # the inside flipper brakes
        d_fins(out=0.1, back=0.12)
    elif clip == "Leap":  # SurfaceLife flies it along the arc: kick out, tuck, stretch at the top, nose down in
        kick = ease(u / 0.18) * (1 - ease((u - 0.18) / 0.12))  # the last hard downbeat as it leaves the water
        d_pitch("Fluke", -0.55 * kick + 0.3 * ease((u - 0.3) / 0.2))
        d_pitch("Tail3", -0.3 * kick)
        d_pitch("Tail2", -0.15 * kick)
        tuck = ease(u / 0.12) * (1 - ease((u - 0.2) / 0.15))  # head up, tail down as it breaks out
        d_pitch("Head", 0.12 * tuck)
        d_pitch("Chest", 0.05 * tuck)
        stretch = ease((u - 0.25) / 0.2) * (1 - ease((u - 0.55) / 0.15))  # long and straight over the top
        arc = 0.6 * stretch + 1.3 * ease((u - 0.55) / 0.3)  # then curls over: nose down, flukes up behind
        d_arc(arc)
        d_pitch("Fluke", 0.35 * ease((u - 0.7) / 0.2))
        d_fins(out=-0.08, back=0.45 * ease(u / 0.2))
        rot("Jaw", x=0.06 * stretch)
    elif clip == "Breathe":  # rolls up to the surface: head and blowhole up, a puff, a slow dip back down
        up = ease(u / 0.25) * (1 - ease((u - 0.6) / 0.35))
        d_pitch("Head", 0.1 * up)
        d_pitch("Chest", 0.06 * up)
        d_pitch("Tail2", -0.06 * up)
        d_pitch("Fluke", -0.1 * up)
        op = ease((u - 0.2) / 0.08) * (1 - ease((u - 0.42) / 0.12))  # the blowhole opens (puff at ~0.3), shuts
        rot("Blowhole", x=0.45 * op)
        d_wave(w, 0.45)
        d_fins(out=0.08, back=0.1, scull=0.1 * math.sin(w * 2))
        d_root(pitch=0.12 * up - 0.1 * ease((u - 0.6) / 0.3) * (1 - ease((u - 0.9) / 0.1)), rise=0.12 * up)
    elif clip == "Spin":  # a spinning jump: SurfaceLife flies the arc, the clip spins it once round its length
        r = ease((u - 0.15) / 0.65)
        d_root(roll=2 * math.pi * r)
        sp = math.sin(min(1.0, max(0.0, (u - 0.1) / 0.8)) * math.pi)
        d_fins(out=0.5 * sp, back=0.1)  # flippers out like a skater's arms
        d_arc(0.5 * sp)
        d_pitch("Fluke", 0.25 * sp * math.sin(w * 3))
        rot("Jaw", x=0.12 * sp)
    elif clip == "TailSlap":  # head down at the surface, flukes lifted high and slapped flat on the water, twice
        down = ease(u / 0.15) * (1 - ease((u - 0.85) / 0.15))
        d_pitch("Head", -0.12 * down)
        d_pitch("Chest", -0.08 * down)
        d_root(pitch=-0.22 * down, rise=-0.1 * down)
        for c0 in (0.2, 0.55):  # lift ... slap (slaps at u = 0.4 and 0.75)
            lift = ease((u - c0) / 0.15) * (1 - ease((u - c0 - 0.17) / 0.04))
            slap = ease((u - c0 - 0.17) / 0.04) * (1 - ease((u - c0 - 0.21) / 0.12))
            for n, a in (("Spine", 0.1), ("Tail1", 0.25), ("Tail2", 0.4), ("Tail3", 0.5), ("Fluke", 0.4)):
                d_pitch(n, a * lift - a * 0.6 * slap)
        d_fins(out=0.15 * down, scull=0.15 * math.sin(w * 3))
    elif clip == "Curious":  # hangs at the surface looking at you: head tilts, little nods, a smile, sculling flippers
        d_wave(w, 0.3)
        qrot("Head", FWD, 0.18 * math.sin(w))  # the tilt
        d_pitch("Head", 0.08 + 0.05 * math.sin(w * 2 + 0.5))
        qrot("Head", UPV, 0.1 * math.sin(w + 1.2))
        rot("Jaw", x=0.08 + 0.06 * max(0.0, math.sin(w * 3)))
        d_fins(out=0.12, scull=0.25 * math.sin(w * 2))
        d_root(pitch=0.12, roll=0.05 * math.sin(w + 0.5), rise=0.04 * math.sin(w * 2))
    elif clip == "Chatter":  # quick head bobs with the jaw clapping (the sound comes later, from the sound builder)
        a = ease(u / 0.12) * (1 - ease((u - 0.85) / 0.15))
        d_pitch("Head", (0.06 + 0.08 * math.sin(w * 6)) * a)
        d_pitch("Chest", 0.03 * math.sin(w * 6 - 0.6) * a)
        rot("Jaw", x=(0.1 + 0.12 * max(0.0, math.sin(w * 12))) * a)
        d_fins(out=0.15 * a, scull=0.3 * math.sin(w * 6) * a)
        d_wave(w, 0.3)
        d_root(pitch=0.15 * a)
    elif clip == "Showcase":
        d_wave(1.2, 1.2)
        d_bend(0.4)
        qrot("Head", FWD, 0.12)
        rot("Jaw", x=0.08)
        d_fins(out=0.12, back=0.1)
        d_root(roll=0.1)


# remake-glowjaw: the night hunter (glowjaw.py): Root (up, at the neck), Neck > Head > Jaw / Eye_L / Eye_R / Lure1 >
# Lure2, Fin_L / Fin_R, Tail1..Tail6 (back). NightHunter.client moves, rears, rolls (Stagger) and knocks the whole look
# back itself, so these clips only bend the body, open the jaw, turn the head and eyes and swing the lure; no root roll.
ECHAIN = [("Head", 0.04, 1), ("Neck", 0.06, 1), ("Tail1", 0.09, -1), ("Tail2", 0.13, -1), ("Tail3", 0.17, -1),
          ("Tail4", 0.21, -1), ("Tail5", 0.25, -1), ("Tail6", 0.3, -1)]


def e_wave(w, amp, k=0.75):
    """the travelling eel wave, head -> tail (+ = that part swings to +X)"""
    for p, (n, a, sg) in enumerate(ECHAIN):
        qrot(n, UPV, sg * amp * a * math.sin(w - k * p))


def e_pitch(n, ang):
    """+ = that end tips up (Neck / Head / Jaw point forward, tail bones back)"""
    qrot(n, SIDEV, -ang if n in ("Head", "Neck", "Jaw") else ang)


def e_lure(bob=0.0, dangle=0.0, side=0.0):
    """bob / dangle > 0 tip the lure forward and down over the mouth; side swings it to +X"""
    qrot("Lure1", SIDEV, 0.5 * bob + 0.35 * dangle)
    qrot("Lure2", SIDEV, bob + 0.75 * dangle)
    qrot("Lure1", Vector((0, -1, 0)), -0.4 * side)
    qrot("Lure2", Vector((0, -1, 0)), -0.6 * side)


def e_eyes(turn=0.0, roll=0.0):
    """turn > 0: both eyes look forward-left; roll > 0: they look up"""
    qrot("Eye_L", UPV, turn)
    qrot("Eye_R", UPV, turn)
    qrot("Eye_L", Vector((0, -1, 0)), roll)
    qrot("Eye_R", Vector((0, -1, 0)), -roll)


def e_fins(flap):
    qrot("Fin_L", Vector((0, -1, 0)), flap)
    qrot("Fin_R", Vector((0, -1, 0)), -flap)


def eel_pose(clip, u):
    """Idle = hovering, slow wave, lure bobbing, eyes searching; Walk = the hunt swim; Tell = the lure turns red: head
    drawn back, jaw opening wide over the dark mouth, lure dangled in front, a tremble; Attack = the bite (the jaw
    still wide, then the lunge and the snap shut); Sweep = the tail splash (tail up and slapped down); Taunt = circling
    you, the lure teasing side to side, head turned toward you; Hit = flinch; Roar = rears and thrashes (a new stage);
    Weak = stunned (the client rolls it on its side): slack jaw, slow wave; Death = goes limp and sinks."""
    w = 2 * math.pi * u
    if clip == "Idle":
        e_wave(w, 0.9)
        e_lure(bob=0.12 * math.sin(w * 2), side=0.1 * math.sin(w))
        e_eyes(turn=0.25 * math.sin(w + 0.7), roll=0.12 * math.sin(w * 2 + 1.1))
        e_fins(0.15 * math.sin(w * 3))
        qrot("Head", UPV, 0.08 * math.sin(w + 1.6))
    elif clip == "Walk":
        e_wave(w, 1.5)
        e_lure(bob=0.2 * math.sin(w * 2 + 0.8), dangle=-0.1)
        e_eyes(turn=0.12 * math.sin(w))
        e_fins(0.25 * math.sin(w * 2))
    elif clip == "Tell":
        a = smooth3(u / 0.35)
        tr = 0.03 * math.sin(u * 70)
        e_wave(w * 2, 0.6 * (1 - 0.5 * a))
        e_pitch("Neck", 0.12 * a)
        e_pitch("Head", 0.18 * a + tr)
        rot("Jaw", x=0.95 * a + 0.05 * math.sin(u * 40))
        e_lure(dangle=0.55 * a, side=0.12 * math.sin(u * 30) * a)
        e_eyes(turn=0.2 * a, roll=-0.12 * a)
        e_fins(0.4 * a)
        e_pitch("Tail1", -0.08 * a)
        e_pitch("Tail2", -0.1 * a)
    elif clip == "Attack":
        hold = 1 - smooth3((u - 0.12) / 0.12)
        strike = smooth3((u - 0.12) / 0.12) * (1 - smooth3((u - 0.4) / 0.6))
        e_pitch("Neck", 0.12 * hold - 0.12 * strike)
        e_pitch("Head", 0.18 * hold - 0.1 * strike)
        rot("Jaw", x=0.95 * hold - 0.02 * strike)
        e_lure(dangle=0.55 * hold - 0.3 * strike)
        e_wave(w * 1.5, 1.4 * strike + 0.4)
        e_fins(0.4 * hold - 0.3 * strike)
        e_eyes(roll=-0.15 * strike)
    elif clip == "Sweep":
        wind = smooth3(u / 0.45)
        strike = smooth3((u - 0.45) / 0.15)
        rec = smooth3((u - 0.6) / 0.4)
        k = (wind - 1.6 * strike) * (1 - rec)
        for n, a in (("Tail3", 0.25), ("Tail4", 0.35), ("Tail5", 0.45), ("Tail6", 0.5)):
            e_pitch(n, a * k)  # tail up out of the water, then slapped down
        for n, a in (("Tail1", 0.15), ("Tail2", 0.2)):
            qrot(n, UPV, -a * (wind - strike) * (1 - rec))
        e_pitch("Head", -0.08 * wind * (1 - rec))
        rot("Jaw", x=0.3 * wind * (1 - rec))
        e_lure(bob=0.3 * strike * (1 - rec))
    elif clip == "Taunt":
        e_wave(w, 1.0)
        e_lure(side=0.6 * math.sin(w * 2), bob=0.15 * abs(math.sin(w * 2)))
        qrot("Neck", UPV, 0.18)
        qrot("Head", UPV, 0.22 + 0.06 * math.sin(w * 2))
        e_eyes(turn=0.35)
        rot("Jaw", x=0.25 + 0.1 * math.sin(w * 2))
    elif clip == "Hit":
        k = math.sin(min(1, u / 0.3) * math.pi) * (1 - u)
        e_pitch("Head", 0.3 * k)
        e_pitch("Neck", 0.15 * k)
        qrot("Head", UPV, 0.25 * k)
        rot("Jaw", x=0.45 * k)
        for i, n in enumerate(("Tail2", "Tail3", "Tail4", "Tail5")):
            qrot(n, UPV, 0.15 * (i + 1) * k)
        e_lure(bob=-0.4 * k, side=0.3 * k)
        e_eyes(roll=0.2 * k)
        e_fins(0.5 * k)
    elif clip == "Roar":
        a = smooth3(u / 0.25) * (1 - smooth3((u - 0.8) / 0.2))
        e_pitch("Neck", 0.25 * a)
        e_pitch("Head", 0.3 * a)
        qrot("Head", UPV, 0.12 * math.sin(u * 45) * a)
        rot("Jaw", x=1.05 * a)
        e_wave(w * 4, 2.0 * a)
        e_lure(bob=-0.3 * a + 0.2 * math.sin(u * 50) * a, side=0.3 * math.sin(u * 37) * a)
        e_eyes(roll=0.2 * a)
        e_fins(0.5 * a)
    elif clip == "Weak":
        k = smooth3(u / 0.15)
        rot("Jaw", x=0.4 * k + 0.05 * math.sin(w * 3))
        e_wave(w, 0.45)
        e_pitch("Head", -0.08 * k)
        e_lure(dangle=0.7 * k + 0.08 * math.sin(w * 2), side=0.25 * math.sin(w))
        e_eyes(turn=0.4 * math.sin(w * 2), roll=0.3 * math.sin(w * 3))  # dizzy: the eyes roll
        e_fins(0.2 * math.sin(w * 2))
    elif clip == "Death":
        e = smooth3(u / 0.6)
        rot("Jaw", x=0.45 * e)
        e_wave(w * 2, 0.8 * (1 - e) + 0.1)
        e_pitch("Head", -0.12 * e)
        for n in ("Tail3", "Tail4", "Tail5", "Tail6"):
            e_pitch(n, -0.08 * e)
        e_lure(dangle=0.9 * e)
        e_fins(-0.3 * e)
    elif clip == "Showcase":
        e_wave(1.2, 1.4)
        e_pitch("Head", 0.08)
        qrot("Head", UPV, 0.18)
        rot("Jaw", x=0.45)
        e_lure(dangle=0.25, side=0.1)
        e_eyes(turn=0.3)
        e_fins(0.2)


# remake-neon: the moon jelly (neon.py): Head = the bell, Rim_0..7 = the bell margin, Tent<k>_1..3 = tentacles (k * 45
# deg round the rim, k = 6 at the front, -Y), Neck = the manubrium, Jaw / Lip_L / Lip_B / Lip_R = the four mouth lips,
# Oral<i>_1..3 = the oral arms under each lip. Neon.client adds the sign-beat squeeze on the Rim bones on top of these.
JELLY = "Rim_0" in HAS and "Neck" in HAS
LIPS_TH = {"Jaw": -math.pi / 2, "Lip_L": 0.0, "Lip_B": math.pi / 2, "Lip_R": math.pi}
LIP_ORDER = ["Jaw", "Lip_L", "Lip_B", "Lip_R"]
XV = Vector((1, 0, 0))


def j_flare(n, th, a):
    """+a swings a radial bone outward (a hanging tentacle or arm lifts out, a rim bone opens the bell)"""
    qrot(n, Vector((-math.sin(th), math.cos(th), 0)), -a)


def j_swirl(n, th, a):
    """sideways swing round the radial axis (tentacles drifting round the bell)"""
    qrot(n, Vector((math.cos(th), math.sin(th), 0)), a)


def j_pulse(p):
    """p > 0 squeezes the bell (rim in), p < 0 opens it; the tentacle roots follow a little"""
    for k in range(8):
        j_flare("Rim_%d" % k, k * math.pi / 4, -0.3 * p)


def j_tents(fn):
    """fn(k, j, th) -> (flare, swirl) for every tentacle bone"""
    for k in range(8):
        th = k * math.pi / 4
        for j in (1, 2, 3):
            f, sw = fn(k, j, th)
            j_flare("Tent%d_%d" % (k, j), th, f)
            j_swirl("Tent%d_%d" % (k, j), th, sw)


def j_orals(fn):
    for i, ln in enumerate(LIP_ORDER):
        th = LIPS_TH[ln]
        for j in (1, 2, 3):
            f, sw = fn(i, j, th)
            j_flare("Oral%d_%d" % (i + 1, j), th, f)
            j_swirl("Oral%d_%d" % (i + 1, j), th, sw)


def j_mouth(a, front=0.0):
    """opens the four lips by a (the front lip, the Jaw, by a + front)"""
    for ln in LIP_ORDER:
        j_flare(ln, LIPS_TH[ln], a + (front if ln == "Jaw" else 0.0))


def j_swim(w, amp):
    """one squeeze per cycle: a fast squeeze then a slow relax, the tentacles trailing behind it in a wave"""
    ph = (w / (2 * math.pi)) % 1.0
    p = amp * (math.sin(ph / 0.3 * math.pi / 2) if ph < 0.3 else math.cos((ph - 0.3) / 0.7 * math.pi / 2) ** 2)
    j_pulse(p)
    j_tents(lambda k, j, th: (-0.12 * amp * math.sin(w - 0.9 * j - 0.6) + 0.05 * amp, 0.05 * math.sin(w + k * 0.8 - j * 0.7)))
    return p


def jelly_pose(clip, u):
    """the jelly's own clips (Neon.client maps NeonService's attacks onto them): Idle = drifting, breathing, looking
    round; Walk = swimming (strong squeezes); Attack = the zap (tips back to aim, front arms and tentacles reach out, the
    mouth opens, then they lash forward); Sweep = the pulse ring (inflates, tentacles lift, one huge squeeze); Hit =
    flinch; Phase = angry (shakes and flutters, mouth wide); Roar = wakes (tips back, mouth wide open, arms spread);
    Weak = stunned (curled up, tentacles curled in, mouth slack); Death = calm again (relaxes, trails away); Suck = the
    pull (mouth gaping, arms spread, fast flutter)."""
    w = 2 * math.pi * u
    if clip == "Idle":
        j_swim(w * 2, 0.25)
        rot_q = 0.07 * math.sin(w + 1.3)
        qrot("Head", XV, rot_q)  # looks round: the bell tips and turns
        qrot("Head", Vector((0, 1, 0)), 0.06 * math.sin(w + 2.4))
        qrot("Head", UPV, 0.12 * math.sin(w))
        qrot("Neck", XV, -0.5 * rot_q)
        j_mouth(0.08 + 0.06 * max(0.0, math.sin(w * 2)))  # breathing through a mouth that is never quite shut
        j_orals(lambda i, j, th: (0.06 * math.sin(w + i * 1.6 - j * 0.8), 0.1 * math.sin(w * 2 + i - j * 0.9)))
        j_tents(lambda k, j, th: (0.0, 0.06 * math.sin(w * 2 + k * 0.9 - j * 0.8)))
    elif clip == "Walk":
        p = j_swim(w, 0.65)
        j_mouth(0.1 + 0.08 * p)
        j_orals(lambda i, j, th: (-0.05 + 0.08 * math.sin(w - 0.8 * j - 1.0), 0.06 * math.sin(w + i)))
        qrot("Head", XV, 0.04 * math.sin(w))
        if "Root" in HAS:
            pb["Root"].location = (0, 0.25 * math.sin(w - 1.2), 0)
    elif clip == "Attack":
        wind = smooth3(u / 0.5)
        strike = smooth3((u - 0.5) / 0.12)
        rec = smooth3((u - 0.68) / 0.32)
        hold = wind * (1 - rec)
        qrot("Head", XV, -0.3 * hold + 0.12 * strike * (1 - rec))  # tips back: the mouth and arms aim forward
        j_pulse(-0.25 * wind * (1 - strike) + 1.0 * strike * (1 - rec))
        j_mouth(0.15 + 0.4 * hold, front=0.25 * hold)
        front = lambda th: max(0.0, -math.sin(th))  # 1 at the front (-Y), 0 at the sides and back
        j_orals(lambda i, j, th: (front(th) * (0.55 * wind + 0.6 * strike) * (1 - rec) * (1 if j == 1 else 0.6) + 0.1 * hold,
                                  0.08 * math.sin(w * 3 + i)))
        j_tents(lambda k, j, th: (front(th) ** 2 * (0.4 * wind + 0.7 * strike) * (1 - rec) * (1 if j == 1 else 0.5)
                                  - 0.15 * strike * (1 - rec) * (1 - front(th)), 0.05 * math.sin(w * 4 + k - j)))
    elif clip == "Sweep":
        wind = smooth3(u / 0.45)
        strike = smooth3((u - 0.45) / 0.1)
        rec = smooth3((u - 0.6) / 0.4)
        j_pulse(-0.35 * wind * (1 - strike) + 1.3 * strike * (1 - rec))
        j_tents(lambda k, j, th: ((0.55 * wind * (1 - strike) - 0.35 * strike * (1 - rec)) * (1 if j == 1 else 0.5)
                                  + 0.2 * rec * math.sin(10 * (u - 0.6) - j) * (1 - rec), 0.0))
        j_orals(lambda i, j, th: (0.35 * wind * (1 - strike) - 0.2 * strike * (1 - rec), 0.0))
        j_mouth(0.1 + 0.3 * wind * (1 - rec))
        qrot("Head", UPV, 0.25 * strike * (1 - rec))
    elif clip == "Hit":
        k = math.sin(min(1, u / 0.35) * math.pi) * (1 - u * 0.4)
        j_pulse(0.8 * k)
        qrot("Head", XV, 0.18 * k)
        qrot("Head", Vector((0, 1, 0)), -0.12 * k)
        j_mouth(0.3 * k)
        j_tents(lambda kk, j, th: (-0.3 * k * (1 if j == 1 else 0.6), 0.1 * k * math.sin(kk)))
        j_orals(lambda i, j, th: (-0.2 * k, 0.1 * k))
    elif clip == "Phase":
        a = math.sin(min(1, u / 0.25) * math.pi / 2) * (1 - smooth3((u - 0.8) / 0.2))
        j_pulse(0.45 * a * math.sin(w * 10) + 0.2 * a)
        qrot("Head", UPV, 0.3 * a * math.sin(w * 6))
        qrot("Head", XV, -0.15 * a + 0.08 * a * math.sin(w * 8))
        j_mouth(0.55 * a, front=0.2 * a)
        j_orals(lambda i, j, th: (0.5 * a + 0.15 * a * math.sin(w * 8 + i), 0.15 * a * math.sin(w * 6 - j)))
        j_tents(lambda k, j, th: (0.35 * a * (1 if j == 1 else 0.6) + 0.12 * a * math.sin(w * 8 - j + k), 0.08 * a * math.sin(w * 5 + k)))
    elif clip == "Roar":
        a = math.sin(min(1, u / 0.3) * math.pi / 2) * (1 - smooth3((u - 0.72) / 0.28))
        qrot("Head", XV, -0.35 * a)  # tips back to show the mouth
        j_pulse(-0.3 * a + 0.12 * a * math.sin(w * 9))
        j_mouth(0.95 * a, front=0.2 * a)
        j_orals(lambda i, j, th: (0.75 * a * (1 if j == 1 else 0.5) + 0.08 * a * math.sin(w * 7 + i), 0.0))
        j_tents(lambda k, j, th: (0.45 * a * (1 if j == 1 else 0.5) + 0.06 * a * math.sin(w * 6 - j + k), 0.0))
        qrot("Head", UPV, 0.1 * a * math.sin(w * 5))
    elif clip == "Weak":
        tr = 0.04 * math.sin(w * 6)
        j_pulse(0.7 + tr)
        qrot("Head", XV, 0.2 + 0.05 * math.sin(w))  # droops: the crown tips toward you (the pink top)
        qrot("Head", UPV, 0.08 * math.sin(w))
        j_mouth(0.25 + 0.05 * math.sin(w * 2))
        j_tents(lambda k, j, th: (-0.35 * j + 0.05 * math.sin(w + k), 0.06 * math.sin(w + k - j)))  # curled in
        j_orals(lambda i, j, th: (-0.3 * j + 0.05 * math.sin(w * 2 + i), 0.05 * math.sin(w + i)))
    elif clip == "Death":
        e = smooth3(u / 0.6)
        j_pulse(-0.12 * e + 0.3 * (1 - e) * math.sin(w * 4))
        j_mouth(0.1 * (1 - e))
        j_tents(lambda k, j, th: (-0.12 * e, 0.05 * math.sin(w * 2 + k - j) * (1 - e * 0.5)))
        j_orals(lambda i, j, th: (-0.08 * e, 0.0))
        qrot("Head", XV, 0.15 * e)  # tips forward: swimming away calm
        if "Root" in HAS:
            pb["Root"].location = (0, 0.6 * e, 0)
    elif clip == "Suck":
        j_pulse(-0.3 + 0.15 * math.sin(w * 3))
        j_mouth(1.0 + 0.08 * math.sin(w * 3), front=0.1)
        j_orals(lambda i, j, th: ((0.8 if j == 1 else 0.3) + 0.12 * math.sin(w * 2 - j + i), 0.0))
        j_tents(lambda k, j, th: (0.3 * (1 if j == 1 else 0.4) + 0.08 * math.sin(w * 3 - j), 0.05 * math.sin(w + k)))
        qrot("Head", XV, -0.2)
    elif clip == "Showcase":
        j_pulse(0.2)
        qrot("Head", XV, -0.12)
        qrot("Head", UPV, 0.2)
        j_mouth(0.35, front=0.15)
        j_orals(lambda i, j, th: (0.2 + 0.25 * math.sin(i * 1.7 + j), 0.2 * math.sin(i * 2.3 - j)))
        j_tents(lambda k, j, th: (0.1 * math.sin(k * 1.3 + j), 0.15 * math.sin(k * 0.9 - j * 0.8)))


CHEST = "Lid" in HAS and "Eye_L" in HAS  # remake-bigLid: the pay-chest mimic (biglid.py). Big Lid.client sets the Lid
# bone itself from the server's moves (it overrides whatever a clip keys on it), so the clips move the rest: the legs,
# the eyes on their stalks, the tongue (Tongue1 also slides forward out of the mouth: its location is keyed) and a
# small breathing rise. No body roll (the client rolls and tilts the whole chest).
WY, WZ = Vector((0, 1, 0)), Vector((0, 0, 1))


def c_leg(n, lift=0.0, swing=0.0, knee=0.0):
    """lift = foot up / out, swing = foot forward, knee = the lower leg bends in (foot under)"""
    sx = 1 if ("_FL_" in n + "_" or "_BL_" in n + "_") else -1
    if n.endswith("Upper"):
        qrot(n, WY, -sx * lift)
        qrot(n, WZ, -sx * swing)
    else:
        qrot(n, WY, sx * knee)


def c_legs(fn):
    for n in LEGS:
        k = n.split("_")[1]
        lift, swing, knee = fn(k)
        c_leg(n, lift, swing, knee)


# Checked in the previews: the Lid and eye bones (exactly along -Y) open / look up with +X, the tongue bones (rising a
# little) tip their ends DOWN with +X (Blender's roll-0 frame flips near -Y), so c_tongue turns by -curl.
def c_eyes(x=0.0, z=0.0, cross=0.0):
    rot("Eye_L", x=x, z=z + cross)
    rot("Eye_R", x=x, z=z - cross)


def c_lid(up):
    rot("Lid", x=up)


def c_tongue(out=0.0, curl=(0.0, 0.0, 0.0), side=(0.0, 0.0, 0.0)):
    if "Tongue1" in HAS:
        pb["Tongue1"].location = (0, out, 0)
    for i in range(3):
        rot("Tongue%d" % (i + 1), x=-curl[i], z=side[i])


def c_root(up):
    if "Root" in HAS:
        pb["Root"].location = (0, up, 0)


def chest_pose(clip, u):
    w = 2 * math.pi * u
    if clip == "Idle":
        c_root(0.03 * math.sin(2 * w))
        c_eyes(x=0.12 * math.sin(2 * w + 1.0), z=0.45 * math.sin(w + 0.5))
        c_tongue(0.15 + 0.1 * math.sin(w), (0.05 * math.sin(2 * w), 0.08 * math.sin(2 * w - 0.8), 0.14 * math.sin(2 * w - 1.6)),
                 (0.0, 0.08 * math.sin(w), 0.14 * math.sin(w - 0.7)))
        tap = max(0.0, math.sin(min(1.0, max(0.0, (u - 0.55) / 0.2)) * math.pi))  # a front foot taps, impatient
        c_legs(lambda k: (0.3 * tap if k == "FL" else 0.02 * math.sin(w + len(k)), 0.0, -0.3 * tap if k == "FL" else 0.0))
    elif clip == "Walk":
        c_root(0.12 * abs(math.sin(2 * w)))
        c_legs(lambda k: (0.4 * max(0.0, math.sin(w + (0 if k in ("FL", "BR") else math.pi))),
                          0.32 * math.cos(w + (0 if k in ("FL", "BR") else math.pi)),
                          -0.25 * max(0.0, math.sin(w + (0 if k in ("FL", "BR") else math.pi)))))
        c_eyes(x=0.06 * math.sin(2 * w), z=0.1 * math.sin(w))
        c_tongue(0.2, (0.1 * math.sin(2 * w), 0.15 * math.sin(2 * w - 1), 0.2 * math.sin(2 * w - 2)))
    elif clip in ("Attack", "Sweep"):
        wind = min(1.0, u / 0.45)
        strike = max(0.0, min(1.0, (u - 0.45) / 0.15))
        rec = max(0.0, (u - 0.6) / 0.4)
        if clip == "Attack":  # crouch, then spring at the target
            a = (wind - strike * 1.6) * (1 - rec)
            c_root(-0.35 * a)
            c_legs(lambda k: (0.3 * a, (0.15 if k[0] == "B" else -0.1) * a, -0.3 * a))
            c_eyes(x=-0.25 * wind * (1 - rec))
            c_tongue(0.1, (0.35 * wind * (1 - strike), 0.3 * wind * (1 - strike), 0.3 * wind * (1 - strike)))
        else:  # the tongue lash: out, wind to one side, whip across
            s = (wind - strike * 2) * (1 - rec)
            out = 2.4 * min(1.0, u / 0.3) * (1 - rec)
            c_tongue(out, (0.6 * min(1.0, u / 0.3) * (1 - rec), -0.1, -0.3), (0.8 * s, 0.35 * s, 0.3 * s))
            c_eyes(z=0.35 * s)
            c_legs(lambda k: (0.12 * wind * (1 - rec), 0.0, 0.0))
    elif clip == "Hit":
        k = math.sin(min(1.0, u / 0.3) * math.pi) * (1 - u)
        c_root(0.15 * k)
        c_eyes(x=0.35 * k, cross=0.2 * k)
        c_tongue(0.0, (0.45 * k, 0.2 * k, 0.1 * k))
        c_legs(lambda kk: (0.25 * k, 0.0, -0.2 * k))
    elif clip in ("Roar", "Phase"):
        a = min(1.0, u / 0.25) * (1 - max(0.0, (u - 0.8) / 0.2))
        big = 1.3 if clip == "Phase" else 1.0
        c_lid(1.1 * a)  # (the client sets the lid in game; this is for the renders)
        c_root(big * 0.25 * a * abs(math.sin(u * 18)))
        c_tongue(1.8 * a * big, (0.6 * a, 0.25 * a * math.sin(u * 30), -0.3 * a),
                 (0.0, 0.5 * a * math.sin(u * 40), 0.6 * a * math.sin(u * 40 - 1)))
        c_eyes(x=0.25 * a, z=0.2 * a * math.sin(u * 50))
        c_legs(lambda k: (0.35 * a * max(0.0, math.sin(u * 24 + (0 if k in ("FL", "BR") else math.pi))), 0.0, -0.2 * a))
    elif clip == "Weak":  # out of breath, tongue hanging over the front, eyes going round
        pant = math.sin(4 * w)
        c_root(-0.15 + 0.04 * pant)
        c_tongue(2.9 + 0.08 * pant, (0.68, 0.05 * pant, -1.35 + 0.08 * pant), (0.0, 0.06 * math.sin(w), 0.1 * math.sin(w)))
        c_eyes(x=0.25 * math.sin(2 * w), z=0.25 * math.cos(2 * w), cross=0.15)
        c_legs(lambda k: (0.15 + 0.03 * math.sin(u * 60 + len(k)), 0.0, -0.1))
    elif clip == "Death":  # legs give way, it sinks, tongue lolls out, eyes droop
        st = min(1.0, u / 0.4)
        fall = smooth3((u - 0.3) / 0.45)
        c_lid(0.7 * fall)
        c_root(-0.75 * fall)
        c_legs(lambda k: (0.55 * fall + 0.1 * math.sin(st * 12) * (1 - fall), 0.0, 0.25 * fall))
        c_tongue(2.4 * fall, (0.6 * fall, 0.05 * fall, -1.3 * fall), (0.0, 0.2 * fall, 0.2 * fall))
        c_eyes(x=-0.45 * fall, cross=0.3 * fall)
    elif clip == "Sleep":  # "just a chest": sunk onto the deck, legs folded down under it, eyes shut away
        c_root(-0.85 + 0.01 * math.sin(w))
        c_legs(lambda k: (-0.95, 0.15 if k[0] == "F" else -0.15, 1.1))  # tucked down under the deck line
        c_tongue(0.0)
        c_lid(-0.34)
    elif clip == "Showcase":
        c_lid(0.75)
        c_tongue(2.0, (0.6, -0.1, -0.9), (0.0, 0.2, 0.25))
        c_eyes(x=-0.1, z=0.35)
        c_legs(lambda k: (0.35, -0.2, -0.35) if k == "FL" else (0.0, 0.0, 0.0))


# ---------------------------------------------------------------------------------------------- big-yellow
# Big Yellow (bigyellow.py): the school-bus hermit crab. Armature-space turns (qrot). Door (front door, hinge on its
# front edge): SZ+ swings it open; BackDoor (rear emergency door): SZ- swings it open; StopArm: SZ- folds the STOP sign
# out; Belly: pushed out of the back doorway by its location; legs point out sideways (s_legs like Shellback's); the
# claw's upper bone points out of the door (-X): SY+ raises it, SZ+ swings it forward, SZ- pulls it back into the bus.
# No body roll: BigYellowService turns the bus (Spin) and moves it (Charge).
BUS = "StopArm" in HAS and "BackDoor" in HAS


def b_door(a):
    qrot("Door", SZ, 1.55 * a)


def b_back(a):
    qrot("BackDoor", SZ, -1.5 * a)


def b_stop(a):
    qrot("StopArm", SZ, -1.57 * a)


def b_belly(out):
    if "Belly" in HAS:
        pb["Belly"].location = (0, 0.75 * out, 0)


def b_claw(raise_=0.0, fwd=0.0, wrist=0.0, open_=0.0):
    qrot("Claw_R_Upper", SY, raise_)
    qrot("Claw_R_Upper", SZ, fwd)
    qrot("Claw_R_Hand", SX, -wrist)
    qrot("Claw_R_Pincer", SX, -open_)


def b_eyes(turn=0.0, tilt=0.0, cross=0.0):
    for side in ("L", "R"):
        L = 1 if side == "L" else -1
        qrot("EyeStalk_" + side, SZ, turn - cross * L)
        qrot("EyeStalk_" + side, SX, tilt)


def b_mouth(open_=0.0, chew=0.0):
    qrot("Mouth_L", SZ, 1.1 * open_)
    qrot("Mouth_R", SZ, -1.1 * open_)
    qrot("Mouth", SX, 0.3 * chew)


def b_ant(a=0.0, b=0.0):
    qrot("Antenna_L", SZ, a)
    qrot("Antenna_R", SZ, -a)
    qrot("Antenna_L", SX, b)
    qrot("Antenna_R", SX, b)


def b_tucked(k):
    """everything pulled in: claw back inside, door shut, legs folded under, eyes laid down, the bus sits low"""
    b_claw(raise_=-0.1 * k, fwd=-2.1 * k)
    s_legs(lambda sd, i: (0.55 * k, (0.25 if i == 1 else -0.25 if i == 3 else 0.0) * k, 1.25 * k))
    b_eyes(tilt=1.15 * k)
    b_ant(-0.35 * k, 0.5 * k)
    s_root(-0.95 * k)


def bus_pose(clip, u):
    w = 2 * math.pi * u
    sm = smooth3
    tri = lambda side, i: 0.0 if (side + str(i)) in ("L1", "R2", "L3") else math.pi
    if clip == "Idle":  # door open, claw hanging out and clicking, eyes look round, mouth plates fanning
        b_door(1.0)
        b_claw(raise_=0.06 * math.sin(w), fwd=0.08 * math.sin(w + 0.5), wrist=0.05 * math.sin(2 * w),
               open_=0.35 * max(0.0, math.sin(2 * w + 1.0)) ** 2)
        b_eyes(turn=0.4 * math.sin(w + 0.4), tilt=0.12 * math.sin(2 * w + 1.1), cross=0.15 * math.sin(3 * w))
        b_mouth(open_=0.2 + 0.18 * math.sin(4 * w) ** 2, chew=math.sin(6 * w))
        b_ant(0.3 * math.sin(2 * w + 0.3), 0.18 * math.sin(5 * w))
        s_legs(lambda sd, i: (0.05 * math.sin(w + i + (0 if sd == "L" else 1.5)), 0.0, 0.0))
        s_root(0.03 * math.sin(2 * w))
        b_belly(0.03 * math.sin(2 * w))
    elif clip in ("Walk", "Charge"):  # the crab scuttle under the bus (Charge: fast, big steps, claw held forward)
        big = clip == "Charge"
        amp = 1.45 if big else 1.0
        def lf(sd, i):
            ph = 2 * w + tri(sd, i)
            return 0.3 * amp * max(0.0, math.sin(ph)), 0.28 * amp * math.cos(ph), 0.2 * amp * max(0.0, math.sin(ph))
        s_legs(lf)
        s_root(0.06 * amp * abs(math.sin(4 * w)) - 0.02)
        b_door(1.0)
        b_claw(raise_=(0.2 if big else 0.05) + 0.05 * math.sin(2 * w), fwd=(0.35 if big else 0.1), wrist=0.15 if big else 0.0,
               open_=0.15)
        b_eyes(turn=0.08 * math.sin(w), tilt=(0.25 if big else 0.05) + 0.05 * math.sin(4 * w))
        b_mouth(open_=0.3 + 0.15 * math.sin(4 * w), chew=math.sin(8 * w))
        b_ant(0.2 * math.sin(2 * w) - (0.3 if big else 0.0), 0.12 * math.sin(4 * w) - (0.3 if big else 0.0))
    elif clip == "Attack":  # Claw Grab: the door folds open, the claw winds back, reaches out forward and snaps shut
        wind = sm(u / 0.45)
        strike = sm((u - 0.45) / 0.12)
        rec = sm((u - 0.7) / 0.3)
        back = wind * (1 - strike) * (1 - rec)
        out = strike * (1 - rec)
        b_door(1.0 + 0.2 * wind * (1 - rec))
        b_claw(raise_=0.35 * back + 0.1 * out, fwd=-0.45 * back + 0.75 * out, wrist=0.3 * back - 0.25 * out,
               open_=0.9 * back + 0.9 * (1 - strike) * wind - 0.1 * out)
        b_eyes(turn=-0.25 * back, tilt=0.3 * out - 0.1 * back, cross=0.2 * back)
        b_mouth(open_=0.4 + 0.5 * back + 0.3 * out, chew=0.4 * math.sin(10 * w))
        b_ant(-0.3 * back, -0.25 * back)
        s_legs(lambda sd, i: (0.1 * back * (1 if sd == "R" else -0.4) - 0.06 * out, 0.0, -0.08 * out))
        s_root(0.04 * back - 0.05 * out)
    elif clip == "Spin":  # Stop-Sign Spin: the STOP arm flips out, legs scuttle round, claw swung wide
        a = sm(u / 0.15) * (1 - sm((u - 0.85) / 0.15))
        b_stop(a)
        b_door(1.0)
        def lf(sd, i):
            ph = 3 * w + tri(sd, i)
            return 0.35 * max(0.0, math.sin(ph)) * a, 0.3 * math.cos(ph) * a * (1 if sd == "L" else -1), 0.2 * a
        s_legs(lf)
        b_claw(raise_=0.3 * a, fwd=-0.35 * a, open_=0.6 * a)
        b_eyes(turn=0.5 * a * math.sin(w * 2), tilt=-0.2 * a, cross=-0.2 * a)
        b_mouth(open_=0.5 * a + 0.2, chew=math.sin(10 * w))
        b_ant(0.6 * a, 0.3 * a)
    elif clip == "Hide":  # Doors Shut: the claw whips in, the door slams, everything tucks under and the bus drops
        k = sm(u / 0.45)
        b_tucked(k)
        b_door(1.0 - sm((u - 0.3) / 0.15))
        b_mouth(open_=0.5 * (1 - k))
    elif clip == "Sleep":  # parked: tucked in, doors shut, eyes laid down, slow breath, a little snore in the mouth
        b_tucked(1.0)
        s_root(-0.95 + 0.04 * math.sin(w))
        b_eyes(turn=0.06 * math.sin(w), tilt=0.04 * math.sin(w))
        b_mouth(open_=0.08 + 0.1 * max(0.0, math.sin(w)), chew=0.0)
        b_belly(0.02 * math.sin(w))
    elif clip == "Hit":  # flinch: eyes duck, claw jerks back, the bus dips
        k = math.sin(sm(u / 0.3) * math.pi) * (1 - u)
        b_door(1.0)
        b_claw(raise_=-0.2 * k, fwd=-0.4 * k, open_=0.3 * k)
        b_eyes(tilt=0.6 * k, cross=0.2 * k)
        b_mouth(open_=0.1 + 0.5 * sm((u - 0.3) / 0.3) * (1 - u))
        b_ant(-0.4 * k, -0.3 * k)
        s_legs(lambda sd, i: (-0.08 * k, 0.0, 0.12 * k))
        s_root(-0.12 * k)
        b_belly(0.3 * k)
    elif clip == "Weak":  # out of breath after a charge: the back door swings open and the soft belly puffs out
        k = 1.0  # a seamless loop: the 0.15 s fade into it swings the door open
        pant = math.sin(w * 4)
        b_back(k)
        b_belly(k * (0.8 + 0.2 * pant))
        b_door(1.0)
        b_claw(raise_=-0.35 * k, fwd=0.1 * k, wrist=-0.2 * k, open_=0.3 + 0.08 * pant)
        b_eyes(tilt=0.55 * k + 0.08 * math.sin(w * 3), turn=0.3 * math.sin(w), cross=-0.15 * k)
        b_mouth(open_=0.7 + 0.2 * pant, chew=0.3 * math.sin(w * 8))
        b_ant(0.1 * math.sin(w * 3), 0.45 * k)
        s_legs(lambda sd, i: (-0.12 * k, 0.04 * math.sin(w * 2 + i), -0.12 * k))
        s_root(-0.25 * k + 0.04 * pant)
    elif clip in ("Roar", "Phase"):  # the angry honk: eyes straight up, claw high and wide open shaking, mouth gaping
        a = sm(u / 0.25) * (1 - sm((u - 0.8) / 0.2))
        sh = math.sin(u * (70 if clip == "Phase" else 50)) * a
        b_door(1.0)
        b_claw(raise_=0.7 * a + 0.05 * sh, fwd=0.2 * a, wrist=0.35 * a, open_=0.9 * a * (0.6 + 0.4 * max(0.0, math.sin(u * 24))))
        b_eyes(tilt=-0.55 * a + 0.05 * sh, cross=-0.25 * a, turn=0.05 * sh)
        b_mouth(open_=0.3 + 0.7 * a, chew=0.6 * math.sin(u * 30))
        b_ant(0.6 * a, 0.4 * a + 0.1 * sh)
        b_stop(0.5 * a * max(0.0, math.sin(u * 18)) if clip == "Phase" else 0.0)
        s_legs(lambda sd, i: (0.18 * a + 0.03 * sh, 0.0, 0.05 * a))
        s_root(0.12 * a)
    elif clip == "Death":  # dizzy: eyes droop and wobble, claw flops down, legs splay and give way, a sad slump
        st = sm(u / 0.3)
        give = sm((u - 0.35) / 0.4)
        b_door(1.0)
        b_back(0.6 * give)
        b_belly(0.5 * give)
        b_claw(raise_=-0.4 * give - 0.1 * st, fwd=0.15 * give, wrist=-0.3 * give, open_=0.5 * st * (1 - give) + 0.25 * give)
        b_eyes(tilt=0.85 * give + 0.2 * st * math.sin(u * 20) * (1 - give), turn=0.4 * math.sin(u * 9) * (1 - give * 0.5),
               cross=0.3 * give)
        b_mouth(open_=0.6 * st + 0.2 * give, chew=0.0)
        b_ant(-0.5 * give, 0.7 * give)
        s_legs(lambda sd, i: (-0.25 * give, 0.06 * math.sin(u * 30) * (1 - give), -0.3 * give))
        s_root(-0.55 * give)
    elif clip == "Showcase":  # a living pose: claw up and open out of the door, STOP sign out, eyes turned
        b_door(1.1)
        b_stop(1.0)
        b_claw(raise_=0.55, fwd=0.35, wrist=0.3, open_=0.85)
        b_eyes(turn=0.3, tilt=-0.15, cross=0.2)
        b_mouth(open_=0.85, chew=0.5)
        b_ant(0.35, 0.2)
        s_legs(lambda sd, i: (0.35, -0.25, 0.25) if (sd, i) == ("R", 1) else (0.0, 0.0, 0.0))
        s_root(0.05)
    # follow-through: antennae and eye stalks lag and settle after a strike / hit
    hit_at = {"Attack": 0.57, "Hit": 0.15, "Phase": 0.5, "Roar": 0.5}.get(clip)
    if hit_at is not None and u > hit_at:
        e = u - hit_at
        k = math.exp(-5 * e)
        b_ant(0.35 * k * math.sin(16 * e), 0.2 * k * math.sin(13 * e))
        b_eyes(tilt=0.15 * k * math.sin(14 * e - 0.6), turn=0.1 * k * math.sin(11 * e))


# ---------------------------------------------------------------------------------------------- old-toot
# Old Toot (oldtoot.py): the tugboat mimic. Armature-space turns (qrot): TX = the boat's side axis (+ tips a bone's top
# forward / its front down), TY = its length axis, TZ = up. The bow is his upper jaw on the Jaw bone (opens up with
# -TX), the wheelhouse is his head (Head), his eyes and steel eyelids sit in its front windows (Eye_L/R, Lid_L/R: + TX
# brings the lid down over the eye), the smokestack bends on Stack, the side tyres swing on their ropes (Tyre_L1..R4)
# and the tongue lies in the lower bow (Tongue1 slides out by its location). OldTootService moves the whole boat (glide,
# ram charge, the Wake Ring spin, the sink), so the clips never roll or turn the body: only a small pitch / heave.
TOOT = "Stack" in HAS and "Tyre_L1" in HAS and "Jaw" in HAS
TX, TY, TZ = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
TYRES = sorted(n for n in names if n.startswith("Tyre_"))


def t_jaw(o):
    qrot("Jaw", TX, -o)


def t_head(nod=0.0, turn=0.0, tilt=0.0):
    qrot("Head", TX, nod)
    qrot("Head", TZ, turn)
    qrot("Head", TY, tilt)


def t_eyes(turn=0.0, pitch=0.0, cross=0.0):
    for n, s in (("Eye_L", 1), ("Eye_R", -1)):
        qrot(n, TZ, turn - s * cross)
        qrot(n, TX, pitch)


def t_lids(b, b_r=None):
    """0 = his usual sleepy half-lid (as built), 1 = shut, negative = eyes wide"""
    qrot("Lid_L", TX, 2.1 * b)
    qrot("Lid_R", TX, 2.1 * (b if b_r is None else b_r))


def t_stack(lean=0.0, side=0.0):
    qrot("Stack", TX, lean)  # + leans forward
    qrot("Stack", TY, side)


def t_body(pitch=0.0):  # + = bow down
    qrot("Body", TX, pitch)


def t_root(up=0.0):
    if "Root" in HAS:
        pb["Root"].location = (0, up, 0)


def t_tyres(fn):
    for n in TYRES:
        s = 1 if "_L" in n else -1
        i = int(n[-1])
        out, fore = fn(s, i)
        qrot(n, TY, -s * out)  # out = swings away from the hull
        qrot(n, TX, fore)  # + = swings back (toward the stern)


def t_tongue(out=0.0, curl=(0.0, 0.0, 0.0)):
    if "Tongue1" in HAS:
        pb["Tongue1"].location = (0, out, 0)
    for i in range(3):
        qrot("Tongue%d" % (i + 1), TX, curl[i])


def toot_pose(clip, u):
    w = 2 * math.pi * u
    ft = 0.0  # follow-through start (u), None = none
    hit_at = None
    if clip == "Idle":  # dozing afloat: bob, a slow rock, breathing through a slightly open bow, looks round, blinks
        t_root(0.06 * math.sin(2 * w))
        t_body(0.015 * math.sin(w + 0.6))
        t_jaw(0.05 + 0.04 * max(0.0, math.sin(2 * w)))
        t_head(nod=0.03 * math.sin(2 * w + 0.4), turn=0.08 * math.sin(w + 1.3), tilt=0.04 * math.sin(w + 2.2))
        t_eyes(turn=0.38 * math.sin(w + 0.5), pitch=0.08 * math.sin(2 * w))
        blink = math.sin(math.pi * min(1.0, max(0.0, (u - 0.62) / 0.08))) if 0.62 < u < 0.7 else 0.0
        t_lids(0.15 * math.sin(2 * w) ** 2 + blink)
        t_stack(lean=-0.03 * math.sin(2 * w), side=0.02 * math.sin(w))
        t_tyres(lambda s, i: (0.04 * math.sin(w + i), 0.06 * math.sin(w + i * 0.7 + s)))
        t_tongue(0.05 * math.sin(w), (0.04 * math.sin(2 * w), 0.06 * math.sin(2 * w - 0.8), 0.08 * math.sin(2 * w - 1.6)))
    elif clip == "Honk":  # puffs up (bow up, stack and head lean back, squints, lips shut), then TOOOT: bow wide open
        wind = smooth3(u / 0.45)
        env = smooth3((u - 0.46) / 0.06) * (1 - smooth3((u - 0.8) / 0.18))
        pre = wind * (1 - env)
        sh = math.sin(u * 90) * env
        t_root(0.14 * pre + 0.05 * env)
        t_body(-0.06 * pre + 0.04 * env)
        t_jaw(-0.05 * pre + 0.6 * env + 0.03 * sh)
        t_head(nod=-0.12 * pre + 0.1 * env, tilt=0.03 * sh)
        t_lids(0.4 * pre - 0.25 * env)
        t_eyes(pitch=-0.1 * pre, cross=0.08 * env)
        t_stack(lean=-0.18 * pre + 0.12 * env + 0.05 * sh, side=0.03 * sh)
        t_tyres(lambda s, i: (0.12 * pre + 0.2 * env, 0.25 * env + 0.05 * sh))
        t_tongue(0.6 * env, (-0.2 * env, 0.15 * env * math.sin(u * 60), 0.3 * env * math.sin(u * 60 - 1)))
        hit_at = 0.8
    elif clip == "Toss":  # leans back, eyes up at the target, the stack winds back and flicks a tyre out
        wind = smooth3(u / 0.45)
        strike = smooth3((u - 0.45) / 0.1)
        rec = smooth3((u - 0.6) / 0.4)
        a = wind * (1 - strike)
        f = strike * (1 - rec)
        t_root(0.06 * a)
        t_body(-0.04 * a + 0.05 * f)
        t_stack(lean=-0.4 * a + 0.35 * f)
        t_head(nod=-0.1 * a + 0.08 * f, turn=0.06 * a)
        t_eyes(pitch=-0.3 * a, turn=0.1 * a)
        t_lids(0.25 * a - 0.2 * f)
        t_jaw(0.12 * a + 0.35 * f)
        t_tyres(lambda s, i: (0.15 * a + 0.35 * f, -0.1 * a + 0.2 * f))
        t_tongue(0.2 * f, (0.0, 0.1 * f, 0.2 * f))
        hit_at = 0.55
    elif clip == "Ram":  # nose down, angry squint, teeth showing; the bonk: bow snaps open, eyes shut, bounce back
        wind = smooth3(u / 0.4)
        imp = smooth3((u - 0.42) / 0.06)
        rec = smooth3((u - 0.55) / 0.45)
        a = wind * (1 - imp)
        k = imp * (1 - rec)
        t_root(-0.1 * a + 0.12 * k)
        t_body(0.07 * a + 0.08 * k - 0.1 * imp * math.exp(-6 * max(0.0, u - 0.48)) * math.sin(18 * max(0.0, u - 0.48)))
        t_jaw(0.18 * a + 0.45 * k)
        t_head(nod=0.12 * a - 0.15 * k)
        t_lids(0.45 * a + 0.9 * k)
        t_eyes(pitch=0.15 * a, cross=0.12 * a)
        t_stack(lean=0.08 * a - 0.25 * k)
        t_tyres(lambda s, i: (0.05 * a + 0.2 * k, 0.15 * a - 0.5 * k))
        t_tongue(0.0, (0.1 * a, 0.2 * k, 0.3 * k))
        hit_at = 0.5
    elif clip == "WakeRing":  # he spins (the server turns him): heaves down, tyres fly out, dizzy eyes, then the splash
        wind = smooth3(u / 0.5)
        strike = smooth3((u - 0.5) / 0.1)
        rec = smooth3((u - 0.62) / 0.38)
        spin = wind * (1 - rec)
        t_root(-0.15 * wind * (1 - strike) + 0.22 * strike * (1 - rec))
        t_body(-0.03 * spin)
        t_jaw(0.25 * spin + 0.25 * strike * (1 - rec))
        t_head(tilt=0.1 * math.sin(u * 20) * spin, nod=-0.05 * spin)
        t_eyes(turn=0.4 * math.sin(u * 25) * spin, pitch=0.2 * math.cos(u * 25) * spin)
        t_lids(-0.2 * spin)
        t_stack(lean=-0.12 * spin, side=0.06 * math.sin(u * 20) * spin)
        t_tyres(lambda s, i: (0.6 * spin + 0.08 * math.sin(u * 30 + i), 0.1 * math.sin(u * 20 + i) * spin))
        t_tongue(0.3 * spin, (0.0, 0.2 * spin, 0.3 * spin))
        hit_at = 0.62
    elif clip == "Hit":  # "Ow! My stack!": eyes squeezed shut, head jerks back, bow pops open, stack wobbles
        k = math.sin(min(1.0, u / 0.3) * math.pi) * (1 - u)
        t_body(-0.04 * k)
        t_head(nod=-0.16 * k, tilt=0.08 * k)
        t_jaw(0.35 * k)
        t_lids(1.0 * min(1.0, k * 1.3))
        t_stack(lean=-0.15 * k, side=0.1 * k)
        t_tyres(lambda s, i: (0.15 * k, 0.1 * k))
        hit_at = 0.15
    elif clip == "Weak":  # out of puff: stack drooping, head sagging, heavy lids, eyes rolling, bow hanging open, panting
        pant = math.sin(4 * w)
        t_root(-0.1 + 0.03 * pant)
        t_body(0.02 + 0.01 * pant)
        t_stack(lean=-0.28 + 0.02 * math.sin(w), side=0.18 + 0.03 * math.sin(2 * w))
        t_head(nod=0.12 + 0.03 * math.sin(w), tilt=0.06 * math.sin(w), turn=0.05 * math.sin(2 * w))
        t_lids(0.5 + 0.08 * math.sin(2 * w))
        t_eyes(turn=0.3 * math.cos(2 * w), pitch=0.25 * math.sin(2 * w), cross=0.1)
        t_jaw(0.32 + 0.06 * pant)
        t_tongue(0.5 + 0.05 * pant, (-0.25, 0.3 + 0.05 * pant, 0.5))
        t_tyres(lambda s, i: (0.02 * math.sin(w + i), 0.04 * math.sin(w + i)))
    elif clip == "Roar":  # "OLD TOOT!": bow wide, head up and shaking, stack rattling, eyes wide, tyres jumping
        a = smooth3(u / 0.25) * (1 - smooth3((u - 0.8) / 0.2))
        sh = math.sin(u * 70) * a
        t_root(0.15 * a)
        t_body(-0.07 * a)
        t_jaw(0.68 * a + 0.03 * sh)
        t_head(nod=-0.18 * a, tilt=0.04 * sh)
        t_lids(-0.25 * a)
        t_eyes(pitch=-0.1 * a, turn=0.08 * sh)
        t_stack(lean=-0.1 * a + 0.07 * sh, side=0.04 * sh)
        t_tyres(lambda s, i: (0.25 * a * abs(math.sin(u * 30 + i)), 0.1 * sh))
        t_tongue(0.5 * a, (-0.15 * a, 0.2 * a * math.sin(u * 40), 0.3 * a * math.sin(u * 40 - 1)))
        hit_at = 0.8
    elif clip == "Death":  # a sad little toot, then he dozes off: lids close, head and stack droop, bow slack
        toot = math.sin(math.pi * min(1.0, u / 0.3))
        fall = smooth3((u - 0.3) / 0.5)
        t_jaw(0.25 * toot * (1 - fall) + 0.08 * fall)
        t_lids(0.3 * toot + 1.0 * fall)
        t_head(nod=0.18 * fall, tilt=0.1 * fall)
        t_stack(lean=-0.3 * fall, side=0.15 * fall)
        t_body(-0.05 * fall)
        t_root(-0.08 * fall)
        t_eyes(pitch=0.2 * fall)
        t_tyres(lambda s, i: (0.0, 0.1 * fall))
        t_tongue(0.15 * fall, (0.0, 0.1 * fall, 0.2 * fall))
    elif clip == "Showcase":
        t_jaw(0.42)
        t_head(nod=-0.04, turn=0.14, tilt=0.06)
        t_eyes(turn=0.3, pitch=0.05)
        t_lids(0.1)
        t_stack(lean=-0.08, side=0.04)
        t_tyres(lambda s, i: (0.08 + 0.05 * math.sin(i * 1.7), 0.08 * math.sin(i * 2.3 + s)))
        t_tongue(0.3, (-0.1, 0.15, 0.25))
    # follow-through: the tyres, stack and head lag and settle after the big moment
    if hit_at is not None and u > hit_at:
        e = u - hit_at
        k = math.exp(-5 * e)
        t_tyres(lambda s, i: (0.12 * k * math.sin(14 * e - i * 0.7), 0.15 * k * math.sin(12 * e - i)))
        t_stack(lean=0.08 * k * math.sin(16 * e))
        t_head(nod=0.05 * k * math.sin(14 * e - 0.8))


def smooth3(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3 - 2 * x)


def life(clip, u):
    """v2 (boss, 2026-12-13: "less stiff ... mouths and jaws ... head animations"): layered on every clip. Breathing
    (chest + a slow root rise), a mouth that is never fully shut while it breathes, the head looking round and tilting,
    and follow-through: after a strike, hit or fall the tail, neck, wings and fins lag and settle in a decaying swing."""
    w = 2 * math.pi * u
    loop = clip in ("Idle", "Walk", "Weak")
    br = math.sin(w * (2 if clip == "Idle" else 1))  # whole cycles so the loops stay seamless
    if loop:
        rot("Chest", x=0.025 * br)
        rot("Spine", x=-0.015 * br)
        rot("Jaw", x=0.07 + 0.05 * max(0.0, br))  # breathing through a slightly open mouth (talking for bipeds)
        if ARMS and clip == "Idle" and not IGGY:
            rot("Jaw", x=0.08 * max(0.0, math.sin(w * 7)) * (1 if math.sin(w) > 0.3 else 0))
    if clip == "Idle":  # looks round: turn, tilt and a glance back the other way
        rot("Neck", z=0.12 * math.sin(w + 1.3))
        rot("Head", z=0.18 * math.sin(w + 2.0), y=0.12 * math.sin(w * 2 + 0.4))
    if clip == "Walk":
        rot("Head", z=-0.04 * math.sin(w * 2), x=0.03 * math.sin(w * 4))  # the head stays steady against the gait
    # follow-through after the moment of impact
    hit_at = {"Attack": 0.55, "Sweep": 0.55, "Hit": 0.15, "Roar": 0.5, "Phase": 0.5, "Death": 0.7}.get(clip)
    if hit_at is not None and u > hit_at:
        e = u - hit_at
        k = math.exp(-5 * e)
        for i, n in enumerate(TAILS):
            rot(n, z=0.22 * k * math.sin(16 * e - i * 0.9) * (1 + 0.25 * i))
        rot("Neck", x=0.08 * k * math.sin(14 * e))
        rot("Head", x=0.1 * k * math.sin(14 * e - 0.8), y=0.06 * k * math.sin(11 * e))
        for n in WINGS:
            rot(n, x=0.14 * k * math.sin(12 * e - 0.6))
        for n in names:
            if n.startswith("Fin_") or n.startswith("Ear_"):
                rot(n, x=0.25 * k * math.sin(18 * e - 1.0))
    if clip in ("Attack", "Roar", "Phase", "Hit"):  # the inside of the mouth always shows on the big moments
        rot("Jaw", x=0.12)


def showcase(u):
    """a living pose for the showcase render: weight on one side, spine, neck and tail curved, head turned and tilted,
    one front foot lifted, mouth a little open."""
    rot("Spine", z=0.12, x=-0.04)
    rot("Chest", z=0.08)
    rot("Neck", z=0.22, x=-0.12)
    rot("Head", z=0.18, y=0.14, x=0.05)
    rot("Jaw", x=0.28)
    for i, n in enumerate(TAILS):
        rot(n, z=0.18 + 0.05 * i)
    for n in LEGS:
        if n.startswith("Leg_FL") and n.endswith("Upper"):
            rot(n, x=0.35)
        elif n.startswith("Leg_FL") and n.endswith("Lower"):
            rot(n, x=-0.45)
    for n in ARMS:
        if "_R_" in n and n.endswith("Upper"):
            rot(n, x=-0.35, z=-0.15)
        elif "_R_" in n and n.endswith("Lower"):
            rot(n, x=-0.5)
    for n in WINGS:
        rot(n, x=0.2)
    if "Root" in HAS:
        pb["Root"].rotation_euler = (0, 0.05, 0.03)


def pose(clip, t, T):
    """sets the pose for clip at time t (seconds) of length T."""
    clear()
    if GULL:
        gull_pose(clip if clip in ("Fly", "Glide") else "Glide", t / T)
        return
    if IGGY:
        iggy_pose(clip, t / T)
        return
    if TOOT:
        toot_pose(clip, t / T)
        return
    if SAL:
        sal_pose(clip, t / T)
        return
    if BUS:
        bus_pose(clip, t / T)
        return
    if SHELLBACK:
        shellback_pose(clip, t / T)
        return
    if CLAWS:
        crab_pose(clip, t / T)
        return
    if JELLY:
        jelly_pose(clip, t / T)
        return
    if CHEST:
        chest_pose(clip, t / T)
        if clip not in ("Showcase", "Sleep"):
            life(clip, t / T)
        return
    if GLOW:
        eel_pose(clip, t / T)
        if clip not in ("Showcase", "Death"):
            life(clip, t / T)
        return
    if DOLPHIN:
        dolphin_pose(clip, t / T)
        return
    if FISH:
        fish_pose(clip, t / T)
        if clip != "Showcase":
            life(clip, t / T)
        return
    if clip == "Showcase":
        showcase(t / T)
        return
    pose_core(clip, t, T)
    life(clip, t / T)


def pose_core(clip, t, T):
    u = t / T
    w = 2 * math.pi * u
    side = lambda n: 1 if ("L" in n.split("_")[1][:2] if "_" in n else False) else -1
    if clip == "Idle":
        rot("Chest", x=0.03 * math.sin(w * 2))
        rot("Spine", x=-0.02 * math.sin(w * 2))
        rot("Neck", x=0.04 * math.sin(w * 2 + 0.5), z=0.25 * math.sin(w))
        rot("Head", z=0.2 * math.sin(w + 0.8), x=0.05 * math.sin(w * 3))
        rot("Jaw", x=0.06 * max(0, math.sin(w * 2)))
        rot("Shell", x=0.04 * math.sin(w * 2))
        for i, n in enumerate(TAILS):
            rot(n, z=0.12 * (1 + i * 0.3) * math.sin(w - i * 0.6))
        for n in WINGS:
            rot(n, x=0.03 * math.sin(w * 2))
        for n in ARMS:  # arms hang and sway; a hand twitches now and then
            if n.endswith("Upper"):
                rot(n, x=0.05 * math.sin(w + (0 if "_L_" in n else 1.5)))
            elif n.endswith("Hand"):
                rot(n, x=0.15 * max(0, math.sin(w * 3 + (0 if "_L_" in n else 2))) ** 4)
    elif clip == "Walk":
        for n in LEGS:
            ph = w * 2 + leg_phase(n)
            if n.endswith("Upper"):
                rot(n, x=0.45 * math.sin(ph))
            elif n.endswith("Lower"):
                rot(n, x=-0.35 * max(0, math.sin(ph + 0.8)))
            else:
                rot(n, x=0.25 * math.sin(ph + 1.6))
        for n in WINGS:
            rot(n, x=0.15 * math.sin(w * 2))
        for n in ARMS:  # arms swing against the legs
            ph = w * 2 + (math.pi if "_L_" in n else 0.0)
            if n.endswith("Upper"):
                rot(n, x=0.35 * math.sin(ph))
            elif n.endswith("Lower"):
                rot(n, x=-0.2 - 0.15 * max(0, math.sin(ph)))
        rot("Spine", z=0.08 * math.sin(w * 2))
        rot("Chest", z=-0.06 * math.sin(w * 2))
        rot("Neck", z=-0.05 * math.sin(w * 2))
        for i, n in enumerate(TAILS):
            rot(n, z=0.18 * math.sin(w * 2 - i * 0.7))
        arm.pose.bones["Root"].location = (0, 0.08 * abs(math.sin(w * 2)), 0) if "Root" in HAS else (0, 0, 0)
    elif clip in ("Attack", "Sweep", "Roar", "Phase"):
        # 0..0.45 wind-up, 0.45..0.6 strike, 0.6..1 recover
        wind = min(1, u / 0.45)
        strike = max(0, min(1, (u - 0.45) / 0.15))
        rec = max(0, (u - 0.6) / 0.4)
        a = (wind - strike * 1.6) * (1 - rec) if clip == "Attack" else wind * (1 - rec)
        if clip == "Attack":  # rear the head back, crouch, then lunge and snap
            rot("Neck", x=0.35 * a)
            rot("Head", x=0.25 * a)
            rot("Jaw", x=0.6 * wind * (1 - strike) * (1 - rec) + 0.1 * strike * (1 - rec))
            rot("Chest", x=0.12 * a)
            for n in LEGS:
                if n.endswith("Upper"):
                    rot(n, x=0.25 * a * (1 if "F" in n.split("_")[1] else -1))
            for n in ARMS:  # bipeds: the right arm raises the ray tool and aims (wind-up), then the recoil
                if "_R_" in n:
                    if n.endswith("Upper"):
                        rot(n, x=-1.4 * wind * (1 - rec))
                    elif n.endswith("Lower"):
                        rot(n, x=-0.2 * wind * (1 - rec) + 0.3 * strike * (1 - rec))
            if "Root" in HAS:
                pb["Root"].location = (0, -0.25 * wind * (1 - rec), 0.6 * strike * (1 - rec)) if not ARMS else (0, 0, -0.05 * strike * (1 - rec))
        elif clip == "Sweep":  # coil the tail / wings to one side, then whip across
            s = (wind - strike * 2) * (1 - rec)
            for i, n in enumerate(TAILS):
                rot(n, z=0.35 * s * (1 + 0.2 * i))
            rot("Spine", z=0.15 * s)
            for n in WINGS:
                rot(n, z=0.5 * s * (1 if "_L_" in n else -1))
        elif clip == "Roar":  # head up, jaw wide, a shake
            rot("Neck", x=-0.4 * a)
            rot("Head", x=-0.3 * a, z=0.08 * math.sin(u * 60) * a)
            rot("Jaw", x=0.9 * a)
            rot("Shell", x=-0.3 * a)
            for n in WINGS:
                rot(n, x=0.5 * a)
        else:  # Phase: rears up on the back legs, wings wide, shakes
            rot("Spine", x=-0.35 * a)
            rot("Chest", x=-0.2 * a)
            rot("Neck", x=-0.3 * a)
            rot("Jaw", x=0.7 * a)
            for n in LEGS:
                if "F" in n.split("_")[1] and n.endswith("Upper"):
                    rot(n, x=-0.6 * a)
            for n in WINGS:
                rot(n, x=0.6 * a * (1 + 0.15 * math.sin(u * 50)))
            for i, n in enumerate(TAILS):
                rot(n, z=0.2 * math.sin(u * 40 - i) * a)
            if "Root" in HAS:
                pb["Root"].location = (0, 0.5 * a, 0)
    elif clip == "Hit":
        k = math.sin(min(1, u / 0.3) * math.pi) * (1 - u)
        rot("Neck", x=-0.3 * k, z=0.2 * k)
        rot("Head", x=-0.2 * k)
        rot("Chest", x=-0.12 * k)
        rot("Jaw", x=0.3 * k)
        for i, n in enumerate(TAILS):
            rot(n, z=0.3 * k * math.sin(i))
        for n in ARMS:
            if n.endswith("Upper"):
                rot(n, x=-0.4 * k, z=0.3 * k * (1 if "_L_" in n else -1))
    elif clip == "Weak":  # stunned: head low, jaw slack, legs splayed, a slow tremble; the weak spot shows
        k = min(1, u / 0.15)
        tr = 0.03 * math.sin(u * 40)
        rot("Neck", x=0.45 * k + tr)
        rot("Head", x=0.3 * k)
        rot("Jaw", x=0.35 * k)
        rot("Shell", x=-0.6 * k)  # Big Mardi's paper head tips up off the real one
        rot("Chest", x=0.15 * k)
        for n in LEGS:
            if n.endswith("Upper"):
                rot(n, z=0.3 * k * (1 if "L" in n.split("_")[1] else -1))
        for n in WINGS:
            rot(n, x=-0.3 * k, z=0.2 * k * (1 if "_L_" in n else -1))
        for n in TAILS:
            rot(n, x=0.1 * k + tr)
        if "Root" in HAS:
            pb["Root"].location = (0, -0.45 * k, 0)
    elif clip == "Death":  # staggers, sags and rolls onto its side
        st = min(1, u / 0.4)
        fall = max(0, min(1, (u - 0.35) / 0.4))
        rot("Neck", x=0.5 * fall, z=0.2 * math.sin(st * 6) * (1 - fall))
        rot("Head", x=0.3 * fall)
        rot("Jaw", x=0.4 * fall)
        for n in LEGS:
            if n.endswith("Upper"):
                rot(n, x=0.4 * fall * (1 if "F" in n.split("_")[1] else -1))
        for n in WINGS:
            rot(n, x=-0.4 * fall)
        for i, n in enumerate(TAILS):
            rot(n, z=0.25 * fall)
        for n in ARMS:
            if n.endswith("Upper"):
                rot(n, z=0.6 * fall * (1 if "_L_" in n else -1))
        if "Root" in HAS:
            pb["Root"].rotation_euler = (0, 0, 1.35 * fall)  # local Z = the body's length: rolls onto its side
            pb["Root"].location = (0, -0.3 * fall, 0)


CLIPS = {"Idle": (3.0, True), "Walk": (1.2, True), "Attack": (1.4, False), "Sweep": (1.2, False), "Hit": (0.5, False),
         "Phase": (2.0, False), "Roar": (1.6, False), "Weak": (3.0, True), "Death": (2.4, False)}
if JELLY:
    CLIPS["Suck"] = (1.0, True)
if CHEST:
    CLIPS["Sleep"] = (2.0, True)
if IGGY:
    CLIPS.update({"Tongue": (1.4, False), "Shake": (1.6, False), "Puff": (2.0, True), "Taunt": (1.6, False)})
if SAL:  # remake-sal: HoodBossService moves (Toss / Spray / Stomp) and moods (Taunt / Brow / Roar), no walking
    CLIPS = {"Idle": (3.0, True), "Busy": (4.0, True), "Notice": (1.6, False), "Toss": (2.2, False), "Spray": (2.2, False),
             "Stomp": (2.0, False), "Taunt": (1.6, False), "Brow": (1.6, False), "Roar": (1.6, False), "Phase": (2.4, False),
             "Hit": (0.5, False), "Weak": (3.0, True), "Death": (2.4, False)}
if BUS:
    CLIPS.update({"Charge": (0.6, True), "Spin": (1.2, False), "Hide": (1.0, False), "Sleep": (2.0, True)})
if SHELLBACK:
    CLIPS["Taunt"] = (1.6, False)
    CLIPS["Wave"] = (1.4, False)
if GLOW:  # remake-glowjaw: NightHunter.client states (Hunt / Circle / Tell / bite / Splash / Roar / Stagger / hit)
    CLIPS = {"Idle": (3.0, True), "Walk": (1.2, True), "Tell": (1.0, True), "Attack": (0.9, False), "Sweep": (1.2, False),
             "Taunt": (1.6, True), "Hit": (0.5, False), "Roar": (1.6, False), "Weak": (3.0, True), "Death": (2.4, False)}
if TOOT:  # remake-toot: OldTootService moves (Honk / Toss / Ram / Ring) and moods (Roar / Taunt / Stagger), no walking
    CLIPS = {"Idle": (3.0, True), "Honk": (1.6, False), "Toss": (1.2, False), "Ram": (1.2, False),
             "WakeRing": (1.6, False), "Hit": (0.5, False), "Weak": (3.0, True), "Roar": (1.6, False), "Death": (2.4, False)}
if FISH:
    CLIPS["Walk"] = (1.0, True)
    CLIPS["Thrash"] = (0.8, True)
if DOLPHIN:  # a/dolphins: SurfaceLife plays these (scenery); Leap / Spin lengths match Config.SURFACE_LIFE.DolphinLeap
    CLIPS = {"Idle": (3.0, True), "Swim": (1.2, True), "FastSwim": (0.7, True), "TurnL": (1.2, True), "TurnR": (1.2, True),
             "Leap": (1.6, False), "Breathe": (2.0, False), "Spin": (1.6, False), "TailSlap": (1.6, False),
             "Curious": (3.0, True), "Chatter": (1.2, False)}
if GULL:
    CLIPS = {"Fly": (1.0, True), "Glide": (4.0, True), "Roar": (1.6, False)}  # Roar: only for the showcase render
os.makedirs(OUT, exist_ok=True)
arm.animation_data_create()
made = {}
for clip, (T, loop) in CLIPS.items():
    act = bpy.data.actions.new(NAME + "_" + clip)
    arm.animation_data.action = act
    n = int(T * FPS)
    step = 2
    for f in range(0, n + 1, step):
        pose(clip, f / FPS, T)
        key_all(f + 1)
    act.use_fake_user = True
    made[clip] = (act, n + 1)
def prio(clip):
    """Animation priority token: Idle 0, Movement 1, Action 2, Action2 3. The dolphin: swims = Movement, turns = Action
    (blended over the swim by weight), one-shots = Action2."""
    if DOLPHIN:
        return 0 if clip in ("Idle", "Curious") else 1 if clip in ("Swim", "FastSwim") else 2 if clip in ("TurnL", "TurnR") else 3
    return 2 if clip not in ("Idle", "Walk") else (0 if clip == "Idle" else 1)


def write_rbxmx(clip, act, n, loop, root_part):
    """A Roblox KeyframeSequence (.rbxmx) for one clip: Keyframes every 2 frames; Pose tree = the mesh part, then the
    bones in their parent order. Pose CFrame = the bone's local pose (Blender matrix_basis: the same local axes the FBX
    import gives the Roblox Bone, so it is Bone.Transform as is)."""
    arm.animation_data.action = act
    kids = {}
    for bb in arm.data.bones:
        kids.setdefault(bb.parent.name if bb.parent else None, []).append(bb.name)
    out = ['<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">',
           '<Item class="KeyframeSequence" referent="RBX0"><Properties><string name="Name">%s_%s</string>'
           '<bool name="Loop">%s</bool><token name="Priority">%d</token></Properties>' % (NAME, clip, "true" if loop else "false", prio(clip))]
    ref = [1]

    def pose(name, f, depth):
        if DOLPHIN and name in ("Eye_L", "Eye_R"):  # left to SurfaceLife (the eyes look at you)
            return ""
        m = pb[name].matrix_basis if name in HAS else None
        if m is not None:
            loc, rm = m.to_translation(), m.to_3x3()
            # the Roblox Bone's local Z axis is the Blender bone's -Z (the FBX import mirrors Blender -Y front into
            # Roblox -Z front; checked in Studio 2026-12-13: Jaw/Head WorldCFrame). Conjugate by S = diag(1, 1, -1) so
            # a Blender "open the jaw" stays an open jaw in Roblox (before this, X and Y turns played backwards: jaws
            # closed into the head, nods and looks reversed).
            loc = Vector((loc.x, loc.y, -loc.z))
            rm = rm.copy()
            for i, j in ((0, 2), (1, 2), (2, 0), (2, 1)):
                rm[i][j] = -rm[i][j]
        else:
            loc, rm = Vector((0, 0, 0)), None
        ref[0] += 1
        cf = '<CoordinateFrame name="CFrame"><X>%.5f</X><Y>%.5f</Y><Z>%.5f</Z>' % (loc.x, loc.y, loc.z)
        if rm is None:
            cf += "<R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22>"
        else:
            for i in range(3):
                for j in range(3):
                    cf += "<R%d%d>%.5f</R%d%d>" % (i, j, rm[i][j], i, j)
        cf += "</CoordinateFrame>"
        s2 = ['<Item class="Pose" referent="RBX%d"><Properties><string name="Name">%s</string>%s<float name="Weight">1</float>'
              '<token name="EasingStyle">0</token><token name="EasingDirection">0</token></Properties>' % (ref[0], name, cf)]
        for k in kids.get(name, []):
            s2.append(pose(k, f, depth + 1))
        s2.append("</Item>")
        return "".join(s2)

    for f in range(1, n + 1, 2):
        sc.frame_set(f)
        ref[0] += 1
        out.append('<Item class="Keyframe" referent="RBX%d"><Properties><string name="Name">Keyframe</string><float name="Time">%.4f</float></Properties>' % (ref[0], (f - 1) / FPS))
        # the mesh part holds the root bones
        ref[0] += 1
        out.append('<Item class="Pose" referent="RBX%d"><Properties><string name="Name">%s</string><CoordinateFrame name="CFrame"><X>0</X><Y>0</Y><Z>0</Z>'
                   '<R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>'
                   '<float name="Weight">0</float><token name="EasingStyle">0</token><token name="EasingDirection">0</token></Properties>' % (ref[0], root_part))
        for r in kids.get(None, []):
            out.append(pose(r, f, 1))
        out.append("</Item></Item>")
    out.append("</Item></roblox>")
    path = os.path.join(OUT, "%s_Anim_%s.rbxmx" % (NAME, clip))
    open(path, "w", encoding="utf-8").write("".join(out))
    print("RBXMX", clip, path)


if MODE == "rbxmx":
    part_name = argv[3] if len(argv) > 3 else NAME
    for clip, (act, n) in made.items():
        write_rbxmx(clip, act, n, CLIPS[clip][1], part_name)
    sys.exit(0)
if MODE == "showcase":  # v2 renders: <name>_pose.png (living pose) and <name>_mouth.png (open-mouth close-up)
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import rlib
    act = bpy.data.actions.new(NAME + "_Showcase")
    arm.animation_data.action = act
    pose("Showcase", 0, 1)
    key_all(1)
    sc.frame_set(1)
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in mesh for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    rlib.preview(os.path.join(OUT, "%s_pose.png" % NAME.lower()), tuple((lo + hi) / 2), max(hi - lo) * 1.35,
                 direction=(-0.55, -0.8, 0.25), size=900)
    act2, n2 = made["Roar"]
    arm.animation_data.action = act2
    sc.frame_set(int(n2 * 0.42))
    bpy.context.view_layer.update()
    hb = (arm.pose.bones.get("Jaw") or arm.pose.bones.get(ACTUAL.get("Jaw", "Head")) or arm.pose.bones.get("Head")
          or arm.pose.bones.get("Claw_R_Pincer") or arm.pose.bones[0])  # the crab: a close-up of its claw
    c = arm.matrix_world @ hb.head
    size = max(hi - lo)
    if CHEST:  # the jaw bone's head is the hinge at the back: aim at the open mouth instead
        c = arm.matrix_world @ Vector((0, -1.6, 7.2))
    if BUS:  # the crab's face under the front bumper: mouth plates open over the dark mouth, eye stalks above
        c = arm.matrix_world @ pb["Mouth"].head
        rlib.preview(os.path.join(OUT, "%s_mouth.png" % NAME.lower()), tuple(c + Vector((0, -0.5, 1.0))), 9.0,
                     direction=(-0.35, -0.92, 0.12), size=900)
        sys.exit(0)
    if SAL:  # his face from the front, a little to the side: the jaw dropped over the dark mouth
        c = arm.matrix_world @ Vector((0, -0.3, 3.5))
        rlib.preview(os.path.join(OUT, "%s_mouth.png" % NAME.lower()), tuple(c), 1.3, direction=(-0.3, -0.92, 0.15), size=900)
        sys.exit(0)
    if TOOT:  # the bow lifted over the dark mouth, from the front and a little to the side and above
        c = arm.matrix_world @ Vector((0, -5.9, 3.0))
        rlib.preview(os.path.join(OUT, "%s_mouth.png" % NAME.lower()), tuple(c), 11.0, direction=(-0.35, -0.85, 0.4), size=900)
        sys.exit(0)
    if GLOW:  # the wide jaw dropped over the dark mouth, from the front and a little to the side
        c = arm.matrix_world @ Vector((0, -9.2, 1.75))
        rlib.preview(os.path.join(OUT, "%s_mouth.png" % NAME.lower()), tuple(c), 7.5, direction=(-0.5, -0.85, 0.12), size=900)
        sys.exit(0)
    if SHELLBACK:  # the mouth plates swung open over the dark mouth, from the front and a little below
        c = arm.matrix_world @ pb["Mouth"].head
        rlib.preview(os.path.join(OUT, "%s_mouth.png" % NAME.lower()), tuple(c + Vector((0, -0.02, 0.05))), size * 0.32,
                     direction=(-0.3, -0.92, 0.05), size=900)
        sys.exit(0)
    rlib.preview(os.path.join(OUT, "%s_mouth.png" % NAME.lower()), tuple(c + Vector((0, -0.04 * size, 0.02 * size))),
                 size * (0.42 if FISH else 0.5 if JELLY else 0.55), direction=(-0.45, -0.86, -0.1) if FISH else (-0.25, -0.8, 0.55) if CHEST else (-0.2, -0.62, -0.76) if JELLY else (-0.3, -0.92, 0.25), size=900)
    sys.exit(0)
if MODE == "preview":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import rlib
    shots = (("Fly", 0.0), ("Fly", 0.25), ("Fly", 0.5), ("Fly", 0.75), ("Glide", 0.3)) if GULL else \
        (("Tell", 0.6), ("Sweep", 0.4), ("Taunt", 0.25), ("Roar", 0.4), ("Walk", 0.25)) if GLOW else \
        (("Honk", 0.6), ("Ram", 0.5), ("Weak", 0.5), ("WakeRing", 0.45), ("Death", 1.0)) if TOOT else \
        (("Swim", 0.25), ("Swim", 0.75), ("Leap", 0.12), ("Leap", 0.45), ("Leap", 0.85), ("TailSlap", 0.36), ("TurnL", 0.3), ("Spin", 0.45), ("Curious", 0.25)) if DOLPHIN else \
        (("Attack", 0.4), ("Weak", 0.5), ("Death", 1.0), ("Phase", 0.5))
    for clip, fr in shots:
        act, n = made[clip]
        arm.animation_data.action = act
        sc.frame_set(int(n * fr))
        pts = [o.matrix_world @ Vector(c) for o in mesh for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        rlib.preview(os.path.join(OUT, "%s_anim_%s%s.png" % (NAME.lower(), clip.lower(), "_%02d" % int(fr * 100) if (GULL or DOLPHIN) else "")),
                     tuple((lo + hi) / 2), max(hi - lo) * (1.6 if GULL else 2.6))
    sys.exit(0)
for clip, (act, n) in made.items():
    arm.animation_data.action = act
    sc.frame_start, sc.frame_end = 1, n
    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh:
        o.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    path = os.path.join(OUT, "%s_Anim_%s.fbx" % (NAME, clip))
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"ARMATURE", "MESH"}, global_scale=1.0,
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", axis_forward="Z", axis_up="Y",
                             add_leaf_bones=False, primary_bone_axis="Y", secondary_bone_axis="X",
                             use_armature_deform_only=False, bake_anim=True, bake_anim_use_all_actions=False,
                             bake_anim_use_nla_strips=False, bake_anim_force_startend_keying=True, bake_anim_step=1.0,
                             mesh_smooth_type="OFF", use_triangles=True, path_mode="STRIP", embed_textures=False)
    print("ANIM", clip, n, "frames ->", path)
print("ANIMS DONE", NAME, len(made))
