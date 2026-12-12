# Realistic water pictures (2026-12-12, after "it uses bad emoji tear drops ... i said a bit realistic").
# Shaded from a height field, not drawn as icons:
#   spray.png     2x2 flipbook: water beads with a short motion streak (splash droplets, boat spray)
#   sheet.png     2x2 flipbook: torn sheets of splashed water with beads breaking off (the splash body)
#   lensdrop.png  a water bead on the camera lens: irregular outline, refraction rim, crisp highlight
#   lenstrail.png the wet streak a running drop leaves behind (faint, uneven, with tiny beads)
# Run: python tools/waterfx/make3.py <out folder>
import sys, math
import numpy as np
from PIL import Image, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
rng = np.random.default_rng(7)


def smooth_noise(n, scale, seed):
    r = np.random.default_rng(seed)
    small = r.random((max(2, n // scale), max(2, n // scale))).astype(np.float32)
    im = Image.fromarray((small * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)
    return np.asarray(im).astype(np.float32) / 255.0


def to_img(rgb, a):
    a = np.clip(a, 0, 1)
    arr = np.dstack([np.clip(rgb, 0, 1), a])
    return Image.fromarray((arr * 255).astype(np.uint8), "RGBA")


def bead(n, cx, cy, rx, ry, seed, wobble=0.08):
    """Height field of a slightly irregular water bead. Returns (h, inside) on an n x n grid."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    dx, dy = (x - cx) / rx, (y - cy) / ry
    ang = np.arctan2(dy, dx)
    r = np.sqrt(dx * dx + dy * dy)
    r0 = 1.0
    rr = np.random.default_rng(seed)
    for k in (2, 3, 5):
        r0 = r0 + wobble / k * np.sin(k * ang + rr.random() * 6.28)
    t = np.clip(r / r0, 0, 1)
    inside = (r < r0).astype(np.float32)
    h = np.sqrt(np.clip(1 - t * t, 0, 1)) * inside
    return h, inside


def shade_bead(h, inside, light=(-0.45, -0.6, 0.65)):
    gy, gx = np.gradient(h)
    nz = np.ones_like(h) * 0.08
    nrm = np.sqrt(gx * gx + gy * gy + nz * nz)
    nx, ny, nz = -gx / nrm, -gy / nrm, nz / nrm
    L = np.array(light) / np.linalg.norm(light)
    spec = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1) ** 28
    edge = np.clip(1 - nz, 0, 1)  # 0 at the top of the bead, 1 at its rim
    return spec, edge, ny


def lens_drop(n=256):
    h, inside = bead(n, n * 0.5, n * 0.52, n * 0.34, n * 0.37, seed=3, wobble=0.10)
    spec, edge, ny = shade_bead(h, inside, light=(-0.5, -0.65, 0.55))
    spec2, _, _ = shade_bead(h, inside, light=(0.35, 0.55, 0.75))
    # a lens drop flips the scene: its bottom shows the bright sky, its top the darker sea; the rim bends light away
    low = np.clip(0.5 + 0.5 * ny, 0, 1) ** 2  # ~1 at the bottom inside
    rgb = np.zeros((n, n, 3), np.float32)
    dark = np.array([0.05, 0.10, 0.14])
    sky = np.array([0.93, 0.97, 1.0])
    mid = np.array([0.55, 0.68, 0.76])
    rimw = np.clip(edge ** 1.6, 0, 1)
    side = np.clip(0.5 + 0.5 * ny, 0, 1)  # 0 = top of the drop, 1 = bottom
    rimcol = dark[None, None, :] * (1 - side[..., None]) + sky[None, None, :] * side[..., None]
    body = mid[None, None, :] * (1 - low[..., None]) + sky[None, None, :] * low[..., None]
    rgb = body * (1 - rimw[..., None]) + rimcol * rimw[..., None]
    s = np.clip(spec, 0, 1)
    s2 = np.clip(spec2 * 0.5, 0, 1)
    rgb = rgb * (1 - s[..., None]) + s[..., None]
    rgb = rgb * (1 - s2[..., None]) + s2[..., None]
    a = inside * (0.22 + 0.78 * rimw + 0.45 * low * (1 - rimw)) + s + s2 * 0.5
    img = to_img(rgb, a)
    # soft contact shadow just outside the lower rim (water on glass darkens what is right under it)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    sh, si = bead(n, n * 0.5, n * 0.55, n * 0.36, n * 0.39, seed=3, wobble=0.10)
    shadow = (si - inside).clip(0, 1) * 0.10
    under = to_img(np.zeros((n, n, 3), np.float32), shadow)
    under.alpha_composite(img)
    return under.filter(ImageFilter.GaussianBlur(0.7)).resize((128, 128), Image.LANCZOS)


def lens_trail(w=64, hgt=512):
    y, x = np.mgrid[0:hgt, 0:w].astype(np.float32)
    # the streak wanders a little and is thinner higher up (older water has dried)
    t = y / hgt
    cx = w * 0.5 + np.sin(t * 9.0 + 1.3) * w * 0.07 + np.sin(t * 23.0) * w * 0.03
    half = w * (0.12 + 0.20 * t)
    d = np.abs(x - cx) / half
    core = np.clip(1 - d, 0, 1)
    rim = np.clip(1 - np.abs(d - 0.85) * 6, 0, 1)
    nz = smooth_noise(hgt, 24, 11)[:, :w] if w <= hgt else 0
    a = (core * 0.22 + rim * 0.55) * (0.35 + 0.65 * t) * (0.7 + 0.6 * nz)
    rgb = np.dstack([np.full_like(a, 0.80), np.full_like(a, 0.90), np.full_like(a, 0.96)])
    rgb[..., :] -= (rim * 0.55)[..., None]
    img = to_img(rgb, a)
    # a few tiny beads left along the streak
    base = img
    for i, ty in enumerate((0.18, 0.37, 0.55, 0.71)):
        bn = 64
        bh, bi = bead(bn, bn / 2, bn / 2, bn * 0.42, bn * 0.46, seed=20 + i, wobble=0.15)
        s, e, ny = shade_bead(bh, bi)
        bgb = np.dstack([0.85 - e * 0.7, 0.92 - e * 0.7, 0.97 - e * 0.7]) * (1 - s[..., None]) + s[..., None]
        ba = bi * (0.12 + 0.6 * e ** 2) + s * 0.9
        b = to_img(bgb, ba)
        size = int(w * (0.22 + 0.12 * (i % 2)))
        b = b.resize((size, size), Image.LANCZOS)
        cxp = int(w * 0.5 + math.sin(ty * 9.0 + 1.3) * w * 0.07) - size // 2
        base.alpha_composite(b, (max(0, cxp), int(ty * hgt)))
    return base.filter(ImageFilter.GaussianBlur(0.5)).resize((32, 256), Image.LANCZOS)


def spray_frame(n, seed, stretch):
    """One droplet in flight: a bead with a short streak behind it (top of the picture = the way it flies)."""
    out = np.zeros((n, n, 4), np.float32)
    cx = n / 2
    head_y = n * 0.30
    r = n * 0.10
    h, inside = bead(n, cx, head_y, r, r * 1.08, seed=seed, wobble=0.10)
    s, e, ny = shade_bead(h, inside, light=(-0.3, -0.7, 0.6))
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    # streak: thin tapering tail below the head
    tail_len = n * stretch
    tt = np.clip((y - head_y) / tail_len, 0, 1)
    tw = r * 0.75 * (1 - tt)
    tail = np.clip(1 - np.abs(x - cx) / np.maximum(tw, 1e-3), 0, 1) * (y > head_y) * (1 - tt) ** 1.5
    rgb = np.dstack([0.88 - e * 0.35, 0.95 - e * 0.30, 1.0 - e * 0.20])
    rgb = rgb * (1 - s[..., None]) + s[..., None]
    a = inside * (0.45 + 0.5 * e ** 1.5) + s
    a = np.maximum(a, tail * 0.7)
    rgb = np.where(inside[..., None] > 0, rgb, np.dstack([np.full_like(a, 0.9), np.full_like(a, 0.96), np.full_like(a, 1.0)]))
    out = to_img(rgb, a)
    return out.filter(ImageFilter.GaussianBlur(n / 256))


def grid(frames, n):
    g = Image.new("RGBA", (n * 2, n * 2), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        g.alpha_composite(f, ((i % 2) * n, (i // 2) * n))
    return g


def sheet_frame(n, seed):
    """A torn sheet of splashed water: a curved crown wall, see-through in the middle, bright crisp rims, beads breaking off the top."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    u = (x - n / 2) / (n * 0.42)
    v = (n * 0.95 - y) / (n * 0.85)  # 0 at the water, 1 at the top
    nz = smooth_noise(n, 10, seed)
    nz2 = smooth_noise(n, 4, seed + 1)
    # crown top edge: jagged with fingers
    top = 0.55 + 0.25 * np.cos(u * 1.4) + 0.22 * (nz2 - 0.5) + 0.10 * np.sin(u * 11 + seed)
    widthv = 0.35 + 0.65 * np.clip(v / 0.6, 0, 1) ** 0.7  # narrow at the water, opening upward
    u = u / widthv
    body = (v > 0) * (v < top) * (np.abs(u) < 1.0)
    dist_top = np.clip((top - v) * 8, 0, 1)
    side = np.clip((1 - np.abs(u)) * 2.2, 0, 1)
    edge = 1 - np.minimum(dist_top, side)
    thin = 0.18 + 0.25 * nz  # the sheet is thin and clear in the middle
    base = np.clip((v - 0.04 * nz2) * 2.2, 0, 1) ** 1.5  # melts into the water, ragged, no straight line
    a = body * (thin + 0.75 * np.minimum(dist_top, 1) * 0 + 0.75 * (1 - dist_top) ** 1.5 * side) * base
    # streak texture running up the sheet
    streak = (np.sin(u * 30 + nz * 6) * 0.5 + 0.5) ** 6
    a = a + body * streak * 0.15 * (1 - edge)
    rgb = np.dstack([0.86 + 0.14 * edge, 0.94 + 0.06 * edge, np.ones_like(edge)])
    img = to_img(rgb, a)
    # beads breaking off the crown
    rr = np.random.default_rng(seed)
    for _ in range(9):
        bx = rr.uniform(0.15, 0.85)
        topv = 0.55 + 0.25 * math.cos((bx * n - n / 2) / (n * 0.42) * 1.4)
        by = n * 0.95 - (topv + rr.uniform(0.04, 0.22)) * n * 0.85
        size = int(n * rr.uniform(0.05, 0.10))
        f = spray_frame(64, int(rr.integers(1000)), stretch=0.3).resize((size, size), Image.LANCZOS)
        img.alpha_composite(f, (int(bx * n - size / 2), max(0, int(by - size / 2))))
    return img.filter(ImageFilter.GaussianBlur(n / 300))


if __name__ == "__main__":
    lens_drop().save(f"{OUT}/lensdrop.png")
    lens_trail().save(f"{OUT}/lenstrail.png")
    n = 128
    grid([spray_frame(n, 1, 0.55), spray_frame(n, 2, 0.35), spray_frame(n, 3, 0.65), spray_frame(n, 4, 0.2)], n).save(f"{OUT}/spray.png")
    n = 256
    grid([sheet_frame(n, s) for s in (5, 6, 7, 8)], n).save(f"{OUT}/sheet.png")
    # preview on a sea-blue and a bright background
    pv = Image.new("RGBA", (900, 300), (38, 110, 150, 255))
    pv.paste(Image.new("RGBA", (450, 300), (170, 200, 215, 255)), (450, 0))
    for ox in (0, 450):
        pv.alpha_composite(Image.open(f"{OUT}/lensdrop.png"), (ox + 20, 20))
        pv.alpha_composite(Image.open(f"{OUT}/lenstrail.png").resize((40, 260)), (ox + 170, 20))
        pv.alpha_composite(Image.open(f"{OUT}/spray.png"), (ox + 230, 20))
        pv.alpha_composite(Image.open(f"{OUT}/sheet.png").resize((180, 180)), (ox + 230, 110) if False else (ox + 20, 150 - 30))
    pv.save(f"{OUT}/preview3.png")
    print("ok")
