# Sheet B: raft pieces, food, boats, creatures, effects, people (A-AI 2026-12-13).
import math
from iconlib import part, el, rr, poly, ln, arc, tx, star, gear
from icons_a import (RED, ORANGE, YELLOW, GOLD, GREEN, BLUE, CYAN, WOOD, DWOOD, STEEL, WHITE, SKIN, CREAM, PURPLE,
                     DARK, heart, _dk)

LEAF = (80, 196, 90)
PINK = (255, 150, 170)


def Floor():
    return [part(rr(16, 16, 84, 84, 8), WOOD),
            part([ln([(16, 39), (84, 39)], 2.2), ln([(16, 61), (84, 61)], 2.2)], DWOOD, flat=True, ink=False),
            part([el(24, 27, 2), el(76, 27, 2), el(24, 73, 2), el(76, 73, 2), el(24, 50, 2), el(76, 50, 2)], STEEL, flat=True, ink=False)]


def Brick():
    c = (220, 100, 70)
    b = []
    for row, y in enumerate((18, 42, 66)):
        off = 0 if row % 2 == 0 else -17
        for x in range(4):
            x0 = 14 + off + x * 34
            if x0 < 82 and x0 + 32 > 18:
                b.append(rr(max(x0, 14), y, min(x0 + 32, 86), y + 22, 3))
    return [part(b, c)]


def Lantern():
    return [part(arc(50, 22, 10, 10, 180, 360, 4), DARK),
            part(rr(30, 22, 70, 30, 3), DARK),
            part(rr(32, 30, 68, 74, 6), (255, 220, 90)),
            part(el(50, 52, 9, 12), (255, 250, 210), flat=True, ink=False),
            part([rr(30, 30, 36, 74, 1), rr(64, 30, 70, 74, 1)], DARK, flat=True),
            part(rr(26, 74, 74, 84, 3), DARK)]


def Barrier():
    return [part([rr(24, 52, 32, 88, 2), rr(68, 52, 76, 88, 2)], STEEL),
            part(rr(12, 26, 88, 54, 5), WHITE),
            part([poly([(20, 26), (32, 26), (22, 54), (12, 54)]), poly([(44, 26), (56, 26), (46, 54), (34, 54)]), poly([(68, 26), (80, 26), (70, 54), (58, 54)])], ORANGE, flat=True, ink=False)]


def Tower():
    return [part([ln([(30, 86), (40, 46)], 5), ln([(70, 86), (60, 46)], 5), ln([(34, 70), (66, 70)], 4)], DWOOD),
            part(rr(30, 34, 70, 50, 3), WOOD),
            part(poly([(24, 36), (50, 14), (76, 36)]), RED)]


def Shield():
    return [part(poly([(18, 18), (82, 18), (80, 56), (50, 88), (20, 56)]), BLUE),
            part(poly([(44, 18), (56, 18), (56, 82), (50, 88), (44, 82)]), WHITE, flat=True, ink=False),
            part(poly([(18, 18), (82, 18), (80, 56), (50, 88), (20, 56)]), STEEL, cut=poly([(24, 24), (76, 24), (74, 54), (50, 80), (26, 54)]), flat=True)]


def Door():
    return [part(rr(24, 12, 76, 88, 6), WOOD),
            part([rr(32, 20, 68, 46, 3), rr(32, 52, 68, 80, 3)], (226, 160, 96), flat=True),
            part(el(64, 52, 4), GOLD)]


def Ladder():
    return [part([rr(26, 12, 34, 88, 3), rr(66, 12, 74, 88, 3)], WOOD),
            part([rr(30, y, 70, y + 6, 2) for y in (22, 40, 58, 76)], (226, 160, 96))]


def Flag():
    return [part(rr(22, 10, 29, 90, 3), STEEL),
            part(poly([(29, 14), (52, 20), (66, 14), (84, 18), (84, 50), (66, 46), (52, 52), (29, 46)]), RED),
            part(el(25.5, 10, 5), GOLD)]


def Palm():
    return [part(ln([(48, 88), (52, 64), (52, 40)], 9), DWOOD),
            part([el(34, 32, 22, 8, -20), el(66, 32, 22, 8, 20)], LEAF),
            part([el(36, 44, 18, 6, -45), el(64, 44, 18, 6, 45)], (60, 170, 80)),
            part([el(46, 42, 5), el(56, 42, 5)], (150, 100, 50))]


def Umbrella():
    return [part(rr(48, 40, 53, 88, 2), STEEL),
            part(poly([(12, 48), (30, 28), (50, 20), (70, 28), (88, 48)]), WHITE),
            part([poly([(12, 48), (30, 28), (38, 24), (30, 48)]), poly([(50, 20), (62, 24), (70, 48), (50, 48)])], RED, flat=True, ink=False),
            part(arc(50, 48, 38, 6, 0, 180, 3), RED, ink=False, flat=True)]


def Sprout():
    return [part(ln([(50, 62), (50, 40)], 4), (60, 160, 70)),
            part([el(36, 36, 14, 8, -25), el(64, 34, 14, 8, 25)], LEAF),
            part(poly([(24, 58), (76, 58), (68, 88), (32, 88)]), (214, 110, 60)),
            part(rr(20, 54, 80, 64, 3), (230, 130, 80))]


def Tomato():
    return [part(el(50, 56, 32, 28), RED),
            part(star(50, 30, 14, 5, 5), LEAF),
            part(el(38, 46, 6, 4, -30), (255, 170, 170), flat=True, ink=False)]


def Coconut():
    return [part(el(50, 52, 32), (140, 90, 56)),
            part([el(40, 40, 4), el(54, 36, 4), el(48, 50, 4)], (70, 44, 30), flat=True, ink=False),
            part([ln([(30, 66), (36, 70)], 1.5), ln([(60, 72), (68, 66)], 1.5)], (100, 64, 40), flat=True, ink=False)]


def Can():
    return [part([rr(26, 18, 74, 84, 4), el(50, 18, 24, 6), el(50, 84, 24, 6)], STEEL),
            part(rr(26, 34, 74, 68, 0), ORANGE, flat=True),
            part(el(50, 51, 10, 8), (120, 70, 40), flat=True, ink=False),
            part(el(50, 18, 24, 6), (220, 226, 236), flat=True)]


def Cookie():
    return [part(el(50, 50, 34), (224, 170, 100)),
            part([el(38, 38, 5), el(60, 34, 4), el(64, 56, 5), el(42, 62, 4), el(52, 48, 3.5)], (110, 64, 40), flat=True, ink=False)]


def Stew():
    return [part([arc(40, 22, 4, 6, 90, 270, 2.5), arc(56, 18, 4, 6, 90, 270, 2.5)], WHITE, ink=False, flat=True),
            part(poly([(14, 46), (86, 46), (78, 70), (64, 82), (36, 82), (22, 70)]), BLUE),
            part(el(50, 46, 36, 10), ORANGE),
            part([el(40, 45, 5, 3), el(60, 47, 4, 2.5)], (255, 200, 120), flat=True, ink=False)]


def Cup():
    return [part(ln([(56, 20), (64, 6)], 4), (255, 120, 150)),
            part(poly([(26, 30), (74, 30), (66, 88), (34, 88)]), RED),
            part(poly([(30, 50), (70, 50), (68, 66), (32, 66)]), WHITE, flat=True, ink=False),
            part(rr(22, 22, 78, 32, 4), WHITE)]


def Seat():
    return [part([rr(28, 56, 34, 88, 2), rr(66, 56, 72, 88, 2)], DWOOD),
            part(rr(24, 50, 76, 60, 3), WOOD),
            part(rr(24, 14, 34, 60, 3), WOOD),
            part([rr(30, 22, 34, 50, 1)], DWOOD, flat=True, ink=False)]


def JetSki():
    return [part(ln([(56, 40), (66, 28)], 4), DARK),
            part(poly([(12, 56), (40, 46), (70, 44), (88, 54), (80, 70), (18, 70)]), (60, 140, 240)),
            part(rr(34, 40, 62, 50, 5), DARK),
            part(poly([(66, 46), (88, 54), (80, 62), (66, 58)]), YELLOW, flat=True, ink=False),
            part(arc(50, 80, 36, 6, 200, 340, 4), (120, 200, 250), ink=False, flat=True)]


def Airboat():
    return [part(el(66, 40, 20), STEEL, cut=el(66, 40, 16)),
            part([ln([(66, 26), (66, 54)], 4), ln([(52, 40), (80, 40)], 4)], DARK, flat=True),
            part(poly([(10, 62), (88, 62), (82, 76), (16, 76)]), (80, 170, 110)),
            part(rr(20, 50, 40, 62, 3), (230, 230, 240))]


def GasCan():
    return [part(ln([(66, 26), (80, 12)], 6), (60, 60, 70)),
            part(rr(20, 24, 76, 86, 8), RED),
            part(rr(26, 16, 50, 26, 4), DARK),
            part([ln([(30, 40), (66, 74)], 3), ln([(66, 40), (30, 74)], 3)], (200, 40, 50), flat=True, ink=False)]


def Helicopter():
    return [part(ln([(12, 24), (88, 24)], 4), DARK),
            part(rr(47, 24, 53, 34, 1), DARK),
            part(ln([(56, 56), (88, 48)], 6), (240, 130, 50)),
            part(el(42, 54, 26, 18), (240, 130, 50)),
            part(el(34, 50, 10, 9), (170, 230, 255), flat=True),
            part([ln([(24, 80), (62, 80)], 4), ln([(32, 72), (30, 80)], 3), ln([(54, 72), (56, 80)], 3)], DARK)]


def AirTank():
    return [part(rr(44, 10, 56, 22, 2), DARK),
            part(rr(32, 20, 68, 88, 16), YELLOW),
            part(rr(32, 40, 68, 48, 0), DARK, flat=True, ink=False),
            part(el(78, 18, 6), STEEL)]


def Crab():
    c = (245, 100, 60)
    legs = [ln([(30, 64), (16, 76)], 4), ln([(34, 68), (24, 84)], 4), ln([(70, 64), (84, 76)], 4), ln([(66, 68), (76, 84)], 4)]
    return [part(legs, c),
            part([ln([(34, 52), (24, 34)], 5), ln([(66, 52), (76, 34)], 5)], c),
            part([el(22, 28, 10, 9), el(78, 28, 10, 9)], c, cut=[poly([(22, 18), (26, 28), (34, 18)]), poly([(78, 18), (74, 28), (66, 18)])]),
            part(el(50, 60, 26, 17), c),
            part([el(42, 44, 4.5), el(58, 44, 4.5)], WHITE), part([el(42, 44, 2), el(58, 44, 2)], DARK, flat=True, ink=False)]


def Lizard():
    c = (110, 200, 80)
    return [part(ln([(60, 62), (76, 70), (88, 84)], 7), c),
            part([ln([(36, 62), (28, 78)], 5), ln([(56, 64), (62, 80)], 5), ln([(34, 52), (24, 44)], 5)], c),
            part(el(48, 56, 20, 11, 10), c),
            part(el(24, 44, 13, 10, -15), c),
            part(el(20, 40, 3), WHITE, flat=True), part(el(19.5, 40, 1.6), DARK, flat=True, ink=False),
            part([el(46, 52, 2.5), el(56, 56, 2.5)], (70, 150, 60), flat=True, ink=False)]


def Shark():
    g = (130, 150, 175)
    return [part(poly([(70, 50), (90, 30), (86, 50), (90, 70)]), _dk(g)),
            part(poly([(40, 36), (52, 12), (58, 38)]), _dk(g)),
            part(el(46, 52, 34, 16), g),
            part(el(40, 60, 24, 6), WHITE, flat=True, ink=False),
            part([ln([(30, 46), (30, 54)], 1.4), ln([(34, 46), (34, 54)], 1.4)], DARK, flat=True, ink=False),
            part(el(22, 47, 2.5), DARK, flat=True, ink=False)]


def Bulb():
    return [part([el(50, 40, 24), poly([(38, 54), (62, 54), (58, 68), (42, 68)])], (255, 230, 90)),
            part(rr(40, 66, 60, 84, 4), STEEL),
            part([ln([(41, 72), (59, 72)], 1.5), ln([(41, 78), (59, 78)], 1.5)], (130, 140, 150), flat=True, ink=False),
            part(el(42, 34, 5, 7, 20), WHITE, flat=True, ink=False)]


def StopSign():
    pts = [(50 + 34 * math.cos(math.radians(22.5 + 45 * i)), 44 + 34 * math.sin(math.radians(22.5 + 45 * i))) for i in range(8)]
    return [part(rr(46, 60, 54, 92, 2), STEEL),
            part(poly(pts), RED),
            part(rr(28, 38, 72, 50, 3), WHITE, flat=True, ink=False)]


def Feather():
    return [part(el(52, 46, 14, 34, 35), (255, 110, 60)),
            part(el(52, 46, 7, 26, 35), (255, 190, 80), flat=True, ink=False),
            part(ln([(28, 84), (70, 22)], 3), CREAM, flat=True)]


def Tag():
    return [part(ln([(24, 18), (38, 32)], 2.5), DARK, flat=True, ink=False),
            part(poly([(38, 26), (84, 50), (70, 84), (24, 60)]), (190, 120, 240), cut=el(40, 36, 4)),
            part([ln([(42, 52), (66, 64)], 3), ln([(38, 62), (60, 72)], 3)], (240, 220, 255), flat=True, ink=False)]


def Valve():
    return [part(el(50, 50, 34), RED, cut=el(50, 50, 26)),
            part([ln([(50, 20), (50, 80)], 6), ln([(20, 50), (80, 50)], 6)], RED),
            part(el(50, 50, 9), STEEL)]


def Shell():
    pts = [(50, 86)] + [(50 + 36 * math.cos(math.radians(a)), 56 + 40 * math.sin(math.radians(a))) for a in range(200, 341, 10)]
    ribs = [ln([(50, 84), (50 + 30 * math.cos(math.radians(a)), 56 + 34 * math.sin(math.radians(a)))], 2) for a in (215, 240, 270, 300, 325)]
    return [part(poly(pts), PINK), part(ribs, (230, 110, 140), flat=True, ink=False),
            part(rr(40, 80, 60, 90, 3), PINK)]


def Trash():
    return [part(poly([(24, 32), (76, 32), (70, 88), (30, 88)]), (130, 150, 160)),
            part([ln([(40, 42), (42, 78)], 3), ln([(60, 42), (58, 78)], 3)], (100, 115, 125), flat=True, ink=False),
            part(rr(18, 22, 82, 32, 3), (150, 170, 180)),
            part(rr(42, 14, 58, 22, 3), (150, 170, 180))]


def Radar():
    return [part([arc(64, 30, 10, 10, -80, 10, 3), arc(64, 30, 18, 18, -80, 10, 3)], GREEN, flat=True),
            part(ln([(46, 60), (40, 86)], 6), STEEL),
            part(rr(24, 82, 60, 90, 3), DARK),
            part(poly([(14, 40), (56, 74), (60, 60), (40, 30)]), WHITE),
            part(ln([(38, 56), (58, 38)], 3), DARK)]


def Boom():
    return [part(star(50, 50, 40, 22, 9, -90), ORANGE), part(star(50, 50, 24, 12, 7, -70), YELLOW, w=1.5)]


def Sparkle():
    return [part(star(42, 54, 30, 9, 4), (255, 236, 110)), part(star(72, 26, 14, 4, 4), WHITE), part(star(76, 74, 9, 3, 4), (255, 236, 110))]


def Bolt():
    return [part(poly([(58, 10), (24, 54), (46, 54), (38, 90), (76, 42), (54, 42), (64, 10)]), YELLOW)]


def Wave():
    def band(y, c, w):
        return part(ln([(12 + i * 4, y + 7 * math.sin(i * 0.55)) for i in range(20)], w), c)
    return [band(30, (150, 215, 255), 9), band(50, (90, 180, 250), 10), band(70, (50, 130, 230), 11)]


def Splash():
    d = lambda cx, cy, s, a: [el(cx, cy, s), poly([(cx - s * 0.9, cy - s * 0.4), (cx + s * 0.9, cy - s * 0.4), (cx, cy - s * 2.2)], a, (cx, cy))]
    return [part(d(30, 56, 12, -30), BLUE), part(d(70, 56, 12, 30), BLUE), part(d(50, 66, 16, 0), (90, 180, 250)),
            part(el(45, 64, 3, 5), (210, 240, 255), flat=True, ink=False)]


def Bubble():
    return [part(el(42, 56, 24), (170, 230, 250), alpha=230), part(el(72, 30, 12), (170, 230, 250), alpha=230),
            part(el(70, 72, 8), (170, 230, 250), alpha=230),
            part([el(34, 48, 5, 7, 30), el(68, 26, 3, 4, 30)], WHITE, flat=True, ink=False)]


def Snow():
    arms = []
    for i in range(3):
        a = math.radians(90 + 60 * i)
        arms.append(ln([(50 - 34 * math.cos(a), 50 - 34 * math.sin(a)), (50 + 34 * math.cos(a), 50 + 34 * math.sin(a))], 6))
    return [part(arms, (200, 236, 255)), part(el(50, 50, 7), WHITE)]


def Ufo():
    return [part(el(50, 40, 18, 16), (150, 240, 220)),
            part(el(50, 56, 38, 13), STEEL),
            part([el(28, 58, 4), el(50, 62, 4), el(72, 58, 4)], YELLOW, flat=True),
            part(el(44, 34, 4, 6, 20), WHITE, flat=True, ink=False)]


def Alien():
    return [part([el(50, 46, 30, 32), poly([(30, 62), (70, 62), (50, 88)])], (120, 220, 100)),
            part([el(38, 52, 9, 13, -30), el(62, 52, 9, 13, 30)], DARK, flat=True, ink=False),
            part([el(36, 48, 2.5), el(60, 48, 2.5)], WHITE, flat=True, ink=False)]


def Bell():
    return [part(el(50, 82, 7), GOLD),
            part(poly([(22, 76), (30, 60), (32, 36), (50, 20), (68, 36), (70, 60), (78, 76)]), GOLD),
            part(el(50, 18, 5), GOLD),
            part(el(40, 40, 4, 8, 15), (255, 236, 150), flat=True, ink=False)]


def House():
    return [part(rr(24, 44, 76, 86, 3), CREAM),
            part(poly([(14, 48), (50, 16), (86, 48)]), RED),
            part(rr(42, 60, 58, 86, 2), WOOD),
            part(rr(28, 54, 38, 64, 1), (150, 210, 250))]


def Bus():
    return [part(rr(10, 30, 90, 74, 8), YELLOW),
            part([rr(18, 38, 32, 52, 2), rr(36, 38, 50, 52, 2), rr(54, 38, 68, 52, 2), rr(72, 38, 84, 52, 2)], (150, 210, 250), flat=True),
            part(rr(10, 58, 90, 62, 0), DARK, flat=True, ink=False),
            part([el(28, 76, 8), el(72, 76, 8)], DARK)]


def Lifebuoy():
    ring = el(50, 50, 34)
    hole = el(50, 50, 16)
    return [part(ring, WHITE, cut=hole),
            part([poly([(50, 16), (64, 19), (56, 34), (50, 34)]), poly([(84, 50), (81, 64), (66, 56), (66, 50)]),
                  poly([(50, 84), (36, 81), (44, 66), (50, 66)]), poly([(16, 50), (19, 36), (34, 44), (34, 50)])], RED, flat=True, ink=False)]


def Siren():
    return [part([ln([(16, 30), (24, 36)], 3.5), ln([(84, 30), (76, 36)], 3.5), ln([(50, 10), (50, 18)], 3.5)], YELLOW, flat=True),
            part([el(50, 52, 22), rr(28, 52, 72, 72, 0)], RED),
            part(rr(20, 70, 80, 84, 4), DARK),
            part(el(42, 46, 5, 8, 20), (255, 180, 180), flat=True, ink=False)]


def Party():
    return [part(poly([(14, 88), (36, 40), (62, 66)]), PURPLE),
            part(ln([(26, 64), (44, 78)], 3), YELLOW, flat=True, ink=False),
            part([el(60, 24, 5), el(80, 44, 5)], YELLOW), part([el(74, 18, 4), el(84, 66, 4)], (90, 200, 250)),
            part([rr(46, 30, 54, 38, 1, 30), rr(64, 48, 72, 56, 1, -20)], (255, 110, 150))]


def Trophy():
    return [part([arc(28, 36, 10, 12, 90, 270, 5), arc(72, 36, 10, 12, -90, 90, 5)], GOLD),
            part(poly([(26, 18), (74, 18), (70, 46), (58, 58), (42, 58), (30, 46)]), GOLD),
            part(rr(44, 56, 56, 72, 2), (240, 170, 30)),
            part(rr(30, 72, 70, 86, 4), DWOOD),
            part(star(50, 36, 9, 4), (255, 240, 160), flat=True, ink=False)]


def Swim():
    return [part(ln([(20, 52), (40, 32), (66, 40)], 8), SKIN),
            part(el(70, 44, 10), SKIN),
            part(poly([(8, 62), (22, 54), (36, 62), (50, 54), (64, 62), (78, 54), (92, 62), (92, 86), (8, 86)]), BLUE),
            part(ln([(12, 72), (88, 72)], 2.5), (160, 215, 255), flat=True, ink=False)]


def Help():
    return [part(rr(34, 48, 66, 88, 12), ORANGE),
            part(ln([(60, 52), (76, 28), (78, 14)], 7), ORANGE),
            part(el(48, 34, 12), SKIN),
            part([el(78, 14, 6)], SKIN)]


def Point():
    # "tap here": a dot with two rings (no hand: a lone raised finger reads badly)
    return [part(el(50, 50, 36), (255, 236, 140), cut=el(50, 50, 30), flat=True),
            part(el(50, 50, 24), (255, 214, 60), cut=el(50, 50, 18)),
            part(el(50, 50, 11), (255, 255, 255))]


def Talk():
    return [part([rr(12, 18, 88, 70, 18), poly([(26, 62), (40, 64), (22, 86)])], WHITE),
            part([el(32, 44, 5), el(50, 44, 5), el(68, 44, 5)], (90, 110, 140), flat=True, ink=False)]


def Camera():
    return [part([el(32, 28, 11), el(56, 28, 11)], DARK),
            part(rr(14, 40, 66, 78, 8), (70, 80, 100)),
            part(poly([(66, 50), (88, 40), (88, 78), (66, 68)]), (70, 80, 100)),
            part(el(30, 59, 5), RED, flat=True)]


def Sleep():
    return [part(tx("Z", 38, 62, 46), (140, 190, 255)), part(tx("z", 70, 34, 30), (190, 220, 255))]


def Target():
    return [part(el(50, 50, 36), RED), part(el(50, 50, 26), WHITE, flat=True), part(el(50, 50, 16), RED, flat=True),
            part(el(50, 50, 7), WHITE, flat=True)]


def BrokenHeart():
    h = heart()
    crack = poly([(48, 22), (56, 40), (44, 52), (54, 66), (50, 86), (46, 86), (48, 66), (38, 52), (50, 40), (44, 22)])
    return [part(h[0]["s"], RED, cut=crack), h[1]]


def LifeJacket():
    return [part([poly([(18, 30), (40, 18), (46, 30), (46, 86), (22, 86), (16, 60)]), poly([(82, 30), (60, 18), (54, 30), (54, 86), (78, 86), (84, 60)])], ORANGE),
            part([rr(18, 50, 46, 56, 0), rr(54, 50, 82, 56, 0), rr(18, 68, 46, 74, 0), rr(54, 68, 82, 74, 0)], (220, 225, 235), flat=True, ink=False)]


def Nail():
    return [part(ln([(46, 54), (30, 84)], 3), STEEL),
            part(poly([(40, 18), (66, 30), (64, 40), (50, 62), (38, 52), (44, 38)]), RED),
            part(el(58, 24, 12, 7, 26), RED)]


def Toolbox():
    return [part(rr(36, 18, 64, 34, 6), DARK, cut=rr(42, 24, 58, 34, 2)),
            part(rr(12, 32, 88, 84, 8), RED),
            part(rr(12, 46, 88, 52, 0), (190, 40, 50), flat=True, ink=False),
            part(rr(44, 44, 56, 56, 2), STEEL, flat=True)]


def Paw():
    c = (170, 120, 80)
    return [part(el(50, 64, 20, 17), c), part([el(26, 44, 8, 10, -20), el(42, 30, 8, 10, -5), el(58, 30, 8, 10, 5), el(74, 44, 8, 10, 20)], c)]


def Key():
    return [part(el(32, 36, 18), GOLD, cut=el(32, 36, 8)),
            part(ln([(44, 48), (78, 82)], 9), GOLD),
            part([ln([(66, 70), (74, 62)], 7), ln([(56, 60), (62, 54)], 7)], GOLD)]


ICONS = [Floor, Brick, Lantern, Barrier, Tower, Shield, Door, Ladder,
         Flag, Palm, Umbrella, Sprout, Tomato, Coconut, Can, Cookie,
         Stew, Cup, Seat, JetSki, Airboat, GasCan, Helicopter, AirTank,
         Crab, Lizard, Shark, Bulb, StopSign, Feather, Tag, Valve,
         Shell, Trash, Radar, Boom, Sparkle, Bolt, Wave, Splash,
         Bubble, Snow, Ufo, Alien, Bell, House, Bus, Lifebuoy,
         Siren, Party, Trophy, Swim, Help, Point, Talk, Camera,
         Sleep, Target, BrokenHeart, LifeJacket, Nail, Toolbox, Paw, Key]
