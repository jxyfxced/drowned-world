# Sheet A: survival, items, tools, actions (A-AI 2026-12-13). Each function returns the parts of one icon.
from iconlib import part, el, rr, poly, ln, arc, tx, star, gear

RED = (236, 62, 72)
ORANGE = (255, 146, 40)
YELLOW = (255, 214, 60)
GOLD = (255, 196, 46)
GREEN = (96, 210, 90)
BLUE = (70, 160, 245)
CYAN = (110, 220, 245)
WOOD = (206, 138, 72)
DWOOD = (150, 92, 48)
STEEL = (190, 200, 214)
WHITE = (248, 246, 240)
SKIN = (255, 204, 150)
CREAM = (250, 236, 206)
PURPLE = (160, 100, 230)
DARK = (60, 52, 70)


def heart(c=RED):
    return [part([el(36, 40, 18), el(64, 40, 18), poly([(19.5, 46), (80.5, 46), (50, 82)])], c),
            part(el(33, 34, 5, 3.5, -30), WHITE, flat=True, ink=False)]


def Health():
    return heart()


def Food():
    return [part([ln([(60, 60), (78, 78)], 9)], CREAM),
            part([el(80, 84, 6.5), el(85, 76, 6.5)], CREAM),
            part(el(43, 43, 25, 21, -40), (214, 120, 52)),
            part(el(36, 36, 7, 4, -40), (240, 170, 110), flat=True, ink=False)]


def Water():
    return [part([el(50, 60, 23), poly([(29, 52), (71, 52), (50, 13)])], BLUE),
            part(el(41, 56, 5, 8, 20), (200, 235, 255), flat=True, ink=False)]


def Fire():
    return [part([el(50, 64, 23), poly([(27.5, 62), (33, 32), (43, 44), (50, 12), (60, 36), (69, 26), (72.5, 62)])], ORANGE),
            part([el(50, 69, 12.5), poly([(37.5, 68), (47, 44), (52, 54), (56, 46), (62.5, 68)])], YELLOW, w=1.5)]


def Ember():
    return [part(rr(14, 56, 82, 70, 7, 14), (70, 58, 64)),
            part(rr(18, 56, 86, 70, 7, -16), (88, 74, 80)),
            part([el(26, 52, 5), el(76, 52, 5)], ORANGE, w=1.5),
            part([el(50, 66, 4, 3), el(36, 70, 3, 2)], (255, 120, 40), flat=True, ink=False),
            part([el(50, 40, 3.5), el(56, 28, 2.5)], (170, 160, 170), flat=True)]


def Plank():
    return [part(rr(16, 46, 84, 64, 4, 18), DWOOD),
            part(rr(16, 32, 84, 50, 4, -14), WOOD),
            part([ln([(26, 43), (50, 37)], 1.6), ln([(56, 41), (74, 36)], 1.6)], DWOOD, flat=True, ink=False),
            part([el(64, 46, 2.5, 2)], DWOOD, flat=True, ink=False)]


def Plastic():
    return [part(rr(34, 34, 66, 86, 9), (160, 224, 245)),
            part(rr(42, 22, 58, 37, 3), (160, 224, 245)),
            part(rr(40, 13, 60, 24, 3), (60, 120, 230)),
            part(rr(34, 52, 66, 66), WHITE, flat=True),
            part(el(50, 59, 6, 4), RED, flat=True, ink=False)]


def Scrap():
    return [part(gear(50, 50, 34, 26, 9), STEEL, cut=el(50, 50, 11)),
            part(el(50, 50, 14), (120, 130, 145), cut=el(50, 50, 9), flat=True)]


def Rope():
    return [part(el(50, 52, 32, 26), (226, 184, 112), cut=el(50, 52, 22, 17)),
            part(el(50, 52, 18, 14), (226, 184, 112), cut=el(50, 52, 9, 7)),
            part(ln([(76, 66), (86, 82)], 7), (226, 184, 112)),
            part([ln([(30, 40), (34, 36)], 1.5), ln([(64, 30), (70, 34)], 1.5), ln([(68, 70), (74, 66)], 1.5)], (170, 120, 60), flat=True, ink=False)]


def fish(c, belly, stripe=None):
    out = [part(poly([(66, 50), (88, 32), (84, 50), (88, 68)]), _dk(c)),
           part(poly([(40, 36), (54, 24), (58, 38)]), _dk(c)),
           part(el(46, 50, 30, 18), c),
           part(el(46, 58, 20, 7), belly, flat=True, ink=False)]
    if stripe:
        out.append(part(ln([(50, 36), (50, 64)], 4), stripe, flat=True, ink=False))
    out += [part(el(29, 46, 6), WHITE, flat=True), part(el(28, 46, 3), DARK, flat=True, ink=False)]
    return out


def _dk(c):
    return tuple(int(v * 0.78) for v in c)


def Fish():
    return fish(BLUE, (190, 230, 255))


def FishRed():
    return fish((248, 110, 70), (255, 210, 160), (255, 230, 120))


def Eel():
    c = (80, 196, 150)
    return [part(ln([(14, 70), (22, 60), (32, 58), (42, 66), (52, 70), (62, 62), (68, 50)], 12), c),
            part(poly([(30, 52), (40, 50), (36, 58)]), (60, 160, 120), w=1.5),
            part(el(72, 40, 13, 11, -40), c),
            part(el(76, 36, 3.5), WHITE, flat=True), part(el(77, 36, 1.8), DARK, flat=True, ink=False),
            part(ln([(64, 48), (70, 50)], 1.6), DARK, flat=True, ink=False)]


def Bag():
    return [part(arc(50, 30, 12, 12, 180, 360, 5), DWOOD),
            part(rr(24, 28, 76, 86, 14), (214, 104, 60)),
            part(rr(24, 28, 76, 50, 14), (186, 82, 48)),
            part(rr(36, 60, 64, 80, 6), (236, 140, 90)),
            part(rr(46, 44, 54, 54, 2), GOLD, flat=True)]


def Hammer():
    return [part(rr(44, 34, 56, 88, 5, 30), WOOD),
            part(rr(22, 18, 70, 38, 5, 30), STEEL),
            part(rr(22, 18, 34, 38, 3, 30), (150, 160, 175), flat=True, ink=False)]


def Wrench():
    return [part(ln([(28, 76), (60, 44)], 13), STEEL),
            part(el(66, 36, 17), STEEL, cut=[rr(62, 14, 76, 38, 2, 45)]),
            part(el(28, 76, 4), (120, 130, 145), flat=True, ink=False)]


def Book():
    return [part(rr(22, 18, 80, 84, 6), (228, 74, 74)),
            part(rr(70, 22, 80, 80, 2), WHITE, flat=True),
            part(rr(22, 18, 32, 84, 3), (180, 48, 56)),
            part(poly([(56, 18), (66, 18), (66, 44), (61, 38), (56, 44)]), GOLD, w=1.5),
            part(star(46, 56, 9, 4), GOLD, w=1.5)]


def Letter():
    return [part(rr(16, 28, 84, 76, 6), CREAM),
            part(ln([(19, 32), (50, 56), (81, 32)], 2.5), (190, 170, 140), flat=True, ink=False),
            part(el(50, 55, 8), RED)]


def Crew():
    return [part([el(64, 34, 11)], SKIN), part(rr(46, 48, 82, 84, 14), BLUE),
            part([el(38, 42, 13)], SKIN), part(rr(16, 58, 60, 88, 16), ORANGE)]


def Map():
    return [part(poly([(14, 28), (38, 20), (62, 28), (86, 20), (86, 76), (62, 84), (38, 76), (14, 84)]), (244, 222, 168)),
            part([poly([(38, 20), (62, 28), (62, 84), (38, 76)])], (226, 200, 140), flat=True),
            part([ln([(24, 70), (34, 60)], 2.5), ln([(42, 54), (50, 46)], 2.5), ln([(58, 42), (64, 40)], 2.5)], (200, 60, 60), flat=True, ink=False),
            part([ln([(68, 32), (78, 42)], 4), ln([(78, 32), (68, 42)], 4)], RED, w=1.2)]


def Crown():
    return [part(poly([(16, 34), (32, 52), (50, 24), (68, 52), (84, 34), (78, 76), (22, 76)]), GOLD),
            part(rr(22, 66, 78, 78, 3), (240, 170, 30)),
            part(el(50, 50, 5), RED, flat=True), part(el(33, 62, 4), BLUE, flat=True), part(el(67, 62, 4), GREEN, flat=True),
            part([el(16, 33, 4), el(50, 22, 4), el(84, 33, 4)], GOLD)]


def Gamepad():
    return [part([rr(20, 34, 80, 66, 16), el(30, 64, 12), el(70, 64, 12)], (232, 232, 244)),
            part([rr(27, 45, 41, 51, 1.5), rr(31, 41, 37, 55, 1.5)], DARK, flat=True, ink=False),
            part(el(64, 44, 4), RED, flat=True), part(el(72, 52, 4), GREEN, flat=True), part(el(60, 54, 4), BLUE, flat=True)]


def Medal():
    return [part(poly([(32, 14), (46, 14), (56, 46), (44, 50)]), BLUE),
            part(poly([(68, 14), (54, 14), (44, 46), (56, 50)]), RED),
            part(el(50, 64, 21), GOLD),
            part(star(50, 64, 12, 5), (255, 236, 140), flat=True)]


def Calendar():
    return [part(rr(18, 22, 82, 84, 8), WHITE),
            part(rr(18, 22, 82, 42, 8), RED),
            part([rr(32, 14, 38, 30, 3), rr(62, 14, 68, 30, 3)], STEEL),
            part([rr(28, 50, 40, 60, 2), rr(44, 50, 56, 60, 2), rr(60, 50, 72, 60, 2), rr(28, 66, 40, 76, 2), rr(44, 66, 56, 76, 2)], (200, 200, 214), flat=True, ink=False),
            part(rr(60, 66, 72, 76, 2), ORANGE, flat=True, ink=False)]


def Scroll():
    return [part(rr(24, 22, 76, 80, 2), (246, 228, 182)),
            part(rr(18, 14, 82, 26, 6), (214, 180, 120)),
            part(rr(18, 76, 82, 88, 6), (214, 180, 120)),
            part([ln([(32, 40), (68, 40)], 2.5), ln([(32, 50), (68, 50)], 2.5), ln([(32, 60), (58, 60)], 2.5)], (170, 140, 100), flat=True, ink=False)]


def Headphones():
    return [part(arc(50, 54, 30, 32, 190, 350, 7), DARK),
            part(rr(16, 50, 34, 82, 8), RED), part(rr(66, 50, 84, 82, 8), RED)]


def Axe():
    return [part(rr(44, 20, 54, 90, 5, 28), WOOD),
            part(poly([(40, 22), (58, 14), (70, 8), (82, 20), (84, 36), (78, 50), (66, 44), (48, 38)]), (200, 210, 222)),
            part(poly([(70, 8), (82, 20), (84, 36), (78, 50), (77, 30)]), (244, 248, 252), flat=True, ink=False)]


def Knife():
    return [part(rr(44, 56, 56, 90, 5, 30), WOOD),
            part(poly([(56, 12), (66, 16), (54, 62), (42, 58)]), STEEL),
            part(ln([(58, 18), (50, 52)], 2), WHITE, flat=True, ink=False)]


def Rod():
    return [part(ln([(76, 18), (82, 66)], 1.4), DARK, flat=True, ink=False),
            part(ln([(22, 86), (76, 18)], 6), RED),
            part(el(36, 70, 8), STEEL),
            part([el(82, 70, 7)], WHITE), part(rr(75, 70, 89, 77, 3), RED, flat=True, ink=False)]


def Net():
    lines = [ln([(26, 30), (70, 74)], 2), ln([(36, 20), (80, 64)], 2), ln([(20, 44), (56, 80)], 2),
             ln([(74, 26), (30, 70)], 2), ln([(80, 40), (44, 76)], 2), ln([(60, 18), (20, 58)], 2)]
    return [part(el(50, 50, 32), (120, 200, 230), alpha=120, ink=False, flat=True),
            part(lines, (245, 245, 245), cut=None, flat=True, ink=False),
            part(el(50, 50, 33), (60, 150, 210), cut=el(50, 50, 29)),
            part([el(50, 17, 6), el(81, 40, 6), el(70, 77, 6), el(30, 77, 6), el(19, 40, 6)], ORANGE)]


def Trident():
    return [part(rr(46, 36, 54, 90, 3), (230, 170, 40)),
            part([poly([(30, 16), (36, 30), (34, 46), (66, 46), (64, 30), (70, 16), (60, 34), (60, 38), (40, 38), (40, 34)])], GOLD),
            part(poly([(44, 38), (50, 10), (56, 38)]), GOLD)]


def Sword():
    return [part(poly([(30, 70), (70, 18), (80, 16), (78, 26), (40, 76)]), (210, 220, 236)),
            part(rr(18, 62, 52, 70, 4, 45), GOLD),
            part(rr(18, 72, 34, 82, 4, 45), DWOOD),
            part(el(18, 86, 5), GOLD)]


def Hand():
    return [part([rr(28, 44, 72, 86, 14)], SKIN),
            part([rr(28, 20, 38, 56, 5), rr(40, 14, 50, 54, 5), rr(52, 16, 62, 54, 5), rr(64, 24, 74, 58, 5)], SKIN),
            part(rr(12, 50, 34, 62, 6, 40), SKIN)]


def Fist():
    return [part(rr(24, 36, 76, 82, 14), SKIN),
            part([el(32, 38, 8), el(46, 34, 8), el(60, 34, 8), el(72, 40, 7)], SKIN),
            part(rr(22, 52, 54, 64, 6, -10), SKIN)]


def Run():
    c = ORANGE
    return [part([ln([(46, 40), (40, 64)], 10)], c),
            part([ln([(40, 64), (54, 72), (52, 88)], 8), ln([(40, 64), (28, 76), (16, 74)], 8)], BLUE),
            part([ln([(46, 44), (62, 50), (72, 42)], 7), ln([(46, 44), (34, 50), (26, 42)], 7)], c),
            part(el(54, 24, 10), SKIN)]


def Gull():
    return [part(poly([(46, 44), (70, 18), (76, 22), (64, 52)]), (190, 200, 214)),
            part(el(50, 58, 26, 15, -10), WHITE),
            part(el(26, 50, 11), WHITE),
            part(poly([(14, 50), (4, 54), (14, 56)]), ORANGE, w=1.5),
            part(poly([(72, 58), (90, 52), (86, 66)]), (190, 200, 214)),
            part(el(25, 47, 2.5), DARK, flat=True, ink=False)]


def Mask():
    return [part(ln([(78, 48), (80, 20)], 6), YELLOW),
            part(rr(16, 38, 76, 70, 14), (40, 120, 200)),
            part([rr(22, 43, 44, 65, 9), rr(48, 43, 70, 65, 9)], CYAN),
            part([el(28, 50, 3, 5)], WHITE, flat=True, ink=False)]


def Dash():
    return [part(arc(46, 34, 30, 10, 200, 360, 6), (230, 244, 255)),
            part(arc(52, 54, 32, 10, 180, 340, 6), (190, 228, 255)),
            part(arc(42, 72, 24, 9, 200, 360, 6), (230, 244, 255))]


def ArrowUp(c=GREEN):
    return [part(poly([(50, 12), (84, 48), (64, 48), (64, 88), (36, 88), (36, 48), (16, 48)]), c)]


def ArrowDown():
    return [part(poly([(50, 88), (84, 52), (64, 52), (64, 12), (36, 12), (36, 52), (16, 52)]), ORANGE)]


def Coins():
    out = []
    for i, y in enumerate((76, 66, 56)):
        out.append(part(rr(22, y - 6, 62, y + 6, 6), GOLD))
    out.append(part(el(66, 46, 18), GOLD))
    out.append(part(el(66, 46, 11), (240, 170, 30), flat=True))
    out.append(part(star(66, 46, 7, 3), (255, 236, 140), flat=True, ink=False))
    return out


def Diamond():
    return [part(poly([(28, 22), (72, 22), (88, 42), (50, 88), (12, 42)]), (90, 210, 250)),
            part(poly([(12, 42), (88, 42), (50, 88)]), (60, 170, 235), flat=True),
            part(poly([(36, 42), (50, 22), (64, 42)]), (190, 240, 255), flat=True, ink=False),
            part(poly([(36, 42), (64, 42), (50, 88)]), (110, 210, 250), flat=True, ink=False)]


def Star():
    return [part(star(50, 52, 38, 17), GOLD), part(el(42, 40, 4, 3, -30), WHITE, flat=True, ink=False)]


def Gift():
    return [part(rr(18, 42, 82, 86, 6), RED),
            part(rr(14, 32, 86, 46, 4), (250, 90, 96)),
            part(rr(44, 32, 56, 86, 0), YELLOW, flat=True),
            part([el(40, 26, 10, 7, 20), el(60, 26, 10, 7, -20)], YELLOW, cut=[el(40, 26, 4, 2.5, 20), el(60, 26, 4, 2.5, -20)])]


def Crate():
    return [part(rr(16, 22, 84, 86, 4), WOOD),
            part([rr(16, 22, 84, 32, 2), rr(16, 76, 84, 86, 2)], DWOOD),
            part(ln([(22, 72), (78, 36)], 7), DWOOD),
            part([el(22, 27, 2), el(78, 27, 2), el(22, 81, 2), el(78, 81, 2)], STEEL, flat=True, ink=False)]


def Medkit():
    return [part(arc(50, 30, 12, 10, 180, 360, 5), DARK),
            part(rr(16, 28, 84, 84, 10), RED),
            part([rr(44, 40, 56, 74, 3), rr(33, 51, 67, 63, 3)], WHITE, flat=True)]


def Lock(open_=False):
    sh = arc(50 + (10 if open_ else 0), 40 - (8 if open_ else 0), 15, 17, 180, 360 if not open_ else 330, 7)
    return [part(sh, STEEL),
            part(rr(24, 42, 76, 86, 8), GOLD),
            part([el(50, 58, 6), poly([(46, 60), (54, 60), (56, 74), (44, 74)])], DARK, flat=True, ink=False)]


def Unlock():
    return Lock(True)


def Check():
    return [part(ln([(20, 52), (40, 72), (80, 26)], 15), GREEN)]


def Cross():
    return [part([ln([(24, 24), (76, 76)], 15), ln([(76, 24), (24, 76)], 15)], RED)]


def Plus():
    return [part([rr(40, 14, 60, 86, 6), rr(14, 40, 86, 60, 6)], GREEN)]


def Question():
    return [part(tx("?", 50, 52, 80), (110, 190, 255))]


def Exclaim():
    return [part([rr(40, 12, 60, 64, 8), el(50, 80, 10)], YELLOW)]


def Warning():
    return [part(poly([(50, 12), (90, 84), (10, 84)]), YELLOW),
            part([rr(46, 34, 54, 64, 3), el(50, 73, 4.5)], DARK, flat=True, ink=False)]


def Skull():
    return [part([el(50, 42, 30, 28), rr(32, 56, 68, 82, 8)], WHITE),
            part([el(38, 46, 8, 9), el(62, 46, 8, 9), poly([(50, 56), (45, 66), (55, 66)])], DARK, flat=True, ink=False),
            part([rr(40, 72, 43, 82), rr(48.5, 72, 51.5, 82), rr(57, 72, 60, 82)], DARK, flat=True, ink=False)]


def Moon():
    return [part(el(50, 50, 34), (255, 232, 130), cut=el(66, 40, 28)),
            part(el(32, 58, 4), (240, 200, 90), flat=True, ink=False)]


def Sun():
    rays = [poly([(50 + 40 * __import__('math').cos(a), 50 + 40 * __import__('math').sin(a)),
                  (50 + 26 * __import__('math').cos(a - 0.25), 50 + 26 * __import__('math').sin(a - 0.25)),
                  (50 + 26 * __import__('math').cos(a + 0.25), 50 + 26 * __import__('math').sin(a + 0.25))])
            for a in [i * 0.785398 for i in range(8)]]
    return [part(rays, ORANGE), part(el(50, 50, 22), YELLOW)]


def Hourglass():
    return [part(poly([(28, 20), (72, 20), (52, 50), (72, 80), (28, 80), (48, 50)]), (200, 236, 250)),
            part([poly([(36, 30), (64, 30), (50, 46)]), poly([(32, 78), (68, 78), (50, 62)])], YELLOW, flat=True, ink=False),
            part([rr(20, 12, 80, 22, 4), rr(20, 78, 80, 88, 4)], WOOD)]


def Pin():
    return [part([el(50, 38, 24), poly([(30, 50), (70, 50), (50, 88)])], RED),
            part(el(50, 38, 9), WHITE, flat=True)]


def Eyes():
    return [part([el(32, 50, 16, 22), el(68, 50, 16, 22)], WHITE),
            part([el(36, 54, 7, 9), el(72, 54, 7, 9)], DARK, flat=True, ink=False),
            part([el(34, 50, 2.5), el(70, 50, 2.5)], WHITE, flat=True, ink=False)]


def Speedboat():
    return [part(poly([(30, 44), (46, 30), (58, 44)]), (150, 220, 250)),
            part(poly([(10, 46), (88, 46), (76, 70), (22, 70)]), WHITE),
            part(poly([(14, 58), (82, 58), (76, 70), (22, 70)]), RED, flat=True),
            part(arc(50, 80, 36, 6, 200, 340, 4), (120, 200, 250), ink=False, flat=True)]


def Sailboat():
    return [part(rr(48, 14, 53, 70, 2), DWOOD),
            part(poly([(55, 16), (82, 62), (55, 62)]), WHITE),
            part(poly([(46, 24), (46, 62), (22, 62)]), (255, 220, 120)),
            part(poly([(14, 66), (86, 66), (74, 84), (26, 84)]), (214, 104, 60))]


def Anchor():
    c = (70, 110, 170)
    return [part(el(50, 20, 8), c, cut=el(50, 20, 3.5)),
            part([rr(46, 26, 54, 80, 3), rr(34, 32, 66, 40, 3)], c),
            part(arc(50, 56, 28, 26, 20, 160, 7), c),
            part([poly([(16, 62), (30, 58), (26, 72)]), poly([(84, 62), (70, 58), (74, 72)])], c)]


def Radio():
    return [part(ln([(60, 30), (78, 10)], 3), DARK),
            part(rr(14, 30, 86, 82, 10), ORANGE),
            part(el(38, 56, 15), DARK, flat=True),
            part(el(38, 56, 8), (110, 100, 120), flat=True, ink=False),
            part([rr(60, 42, 78, 50, 2), rr(60, 58, 78, 66, 2)], CREAM, flat=True)]


ICONS = [Health, Food, Water, Fire, Ember, Plank, Plastic, Scrap,
         Rope, Fish, FishRed, Eel, Bag, Hammer, Wrench, Book,
         Letter, Crew, Map, Crown, Gamepad, Medal, Calendar, Scroll,
         Headphones, Axe, Knife, Rod, Net, Trident, Sword, Hand,
         Fist, Run, Gull, Mask, Dash, ArrowUp, ArrowDown, Coins,
         Diamond, Star, Gift, Crate, Medkit, Lock, Unlock, Check,
         Cross, Plus, Question, Exclaim, Warning, Skull, Moon, Sun,
         Hourglass, Pin, Eyes, Speedboat, Sailboat, Anchor, Radio]
