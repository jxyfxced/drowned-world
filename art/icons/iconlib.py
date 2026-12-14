# Sticker-icon drawing kit for the game's own UI icons (A-AI 2026-12-13, a/game-icons).
# One style for every icon: bright flat fills, a toon shadow band bottom-right, a glint band top-left, a dark ink
# line round every part, a thicker ink outline round the whole icon and a soft drop shadow. Drawn at 512 px a cell,
# shrunk to 128 px. Units: 0..100 across a cell.
import math
import numpy as np
from scipy.ndimage import distance_transform_edt
from PIL import Image, ImageDraw, ImageFilter, ImageChops, ImageFont

S = 512
U = S / 100.0
INK = (30, 24, 36)
FONT = "C:/Windows/Fonts/ariblk.ttf"


def P(x, y):
    return (x * U, y * U)


def rot(pts, ang, cx, cy):
    a = math.radians(ang)
    ca, sa = math.cos(a), math.sin(a)
    return [(cx + (x - cx) * ca - (y - cy) * sa, cy + (x - cx) * sa + (y - cy) * ca) for x, y in pts]


def el(cx, cy, rx, ry=None, ang=0, n=56):
    ry = rx if ry is None else ry
    pts = [(cx + rx * math.cos(2 * math.pi * i / n), cy + ry * math.sin(2 * math.pi * i / n)) for i in range(n)]
    return ("poly", rot(pts, ang, cx, cy) if ang else pts)


def rr(x0, y0, x1, y1, r=0, ang=0):
    r = min(r, (x1 - x0) / 2, (y1 - y0) / 2)
    pts = []
    if r <= 0:
        pts = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    else:
        for (cx, cy, a0) in ((x1 - r, y0 + r, -90), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180)):
            for i in range(9):
                a = math.radians(a0 + 90 * i / 8)
                pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    if ang:
        pts = rot(pts, ang, (x0 + x1) / 2, (y0 + y1) / 2)
    return ("poly", pts)


def poly(pts, ang=0, c=None):
    if ang:
        cx = c[0] if c else sum(p[0] for p in pts) / len(pts)
        cy = c[1] if c else sum(p[1] for p in pts) / len(pts)
        pts = rot(pts, ang, cx, cy)
    return ("poly", list(pts))


def ln(pts, w):
    return ("line", list(pts), w)


def arc(cx, cy, rx, ry, a0, a1, w, n=40):
    pts = [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
    return ("line", pts, w)


def tx(ch, cx, cy, size):
    return ("text", ch, cx, cy, size)


def star(cx, cy, ro, ri, n=5, ang=-90):
    pts = []
    for i in range(2 * n):
        r = ro if i % 2 == 0 else ri
        a = math.radians(ang + 180 * i / n)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return ("poly", pts)


def gear(cx, cy, ro, ri, teeth=8):
    pts = []
    for i in range(teeth * 4):
        a = 2 * math.pi * i / (teeth * 4)
        r = ro if (i % 4) in (0, 1) else ri
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return ("poly", pts)


def _mask(shapes):
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    for sh in shapes:
        if sh[0] == "poly":
            d.polygon([P(x, y) for x, y in sh[1]], fill=255)
        elif sh[0] == "line":
            pts = [P(x, y) for x, y in sh[1]]
            w = sh[2] * U
            d.line(pts, fill=255, width=int(w), joint="curve")
            for p in (pts[0], pts[-1]):
                d.ellipse([p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2], fill=255)
        elif sh[0] == "text":
            _, ch, cx, cy, size = sh
            f = ImageFont.truetype(FONT, int(size * U))
            d.text(P(cx, cy), ch, font=f, fill=255, anchor="mm")
    return m


def _shift(m, dx, dy):
    return ImageChops.offset(m, int(dx * U), int(dy * U))


def _dilate(m, units):
    # exact round dilation: distance to the shape, soft 1 px edge
    a = np.asarray(m, dtype=np.float32) / 255.0
    d = distance_transform_edt(a < 0.5)
    out = np.clip(units * U + 0.5 - d, 0.0, 1.0)
    out = np.maximum(out, a)
    return Image.fromarray((out * 255).astype(np.uint8), "L")


def _mix(c, t, k):
    return tuple(int(c[i] + (t[i] - c[i]) * k) for i in range(3))


def part(shapes, c, cut=None, flat=False, ink=True, w=2.0, alpha=255):
    if not isinstance(shapes, list):
        shapes = [shapes]
    if cut is not None and not isinstance(cut, list):
        cut = [cut]
    return dict(s=shapes, c=c, cut=cut, flat=flat, ink=ink, w=w, a=alpha)


def render(parts, out=128):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    for p in parts:
        m = _mask(p["s"])
        if p["cut"]:
            m = ImageChops.subtract(m, _mask(p["cut"]))
        if p["ink"]:
            st = _dilate(m, p["w"])
            img.paste(Image.new("RGBA", (S, S), INK + (255,)), (0, 0), st)
        base = p["c"]
        if p["a"] < 255:
            m = m.point(lambda v: v * p["a"] // 255)
        img.paste(Image.new("RGBA", (S, S), base + (255,)), (0, 0), m)
        if not p["flat"]:
            sh = ImageChops.subtract(m, _shift(m, -4.5, -4.5))
            img.paste(Image.new("RGBA", (S, S), _mix(base, (20, 10, 40), 0.30) + (255,)), (0, 0), sh)
            hi = ImageChops.subtract(m, _shift(m, 2.6, 2.6)).point(lambda v: v * 150 // 255)
            img.paste(Image.new("RGBA", (S, S), _mix(base, (255, 255, 255), 0.55) + (255,)), (0, 0), hi)
    a = img.split()[3]
    outer = _dilate(a, 3.0)
    shadow = _shift(outer, 0, 3.0).filter(ImageFilter.GaussianBlur(2.0 * U)).point(lambda v: v * 95 // 255)
    final = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    final.paste(Image.new("RGBA", (S, S), (10, 8, 20, 255)), (0, 0), shadow)
    final.paste(Image.new("RGBA", (S, S), INK + (255,)), (0, 0), outer)
    final.alpha_composite(img)
    return final.resize((out, out), Image.LANCZOS)
