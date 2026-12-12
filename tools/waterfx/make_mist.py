# Fine boat spray mist: a soft, thin haze full of tiny droplets (not a smoke blob). 2x2 flipbook, 256px frames.
import sys, numpy as np
from PIL import Image, ImageFilter
out = sys.argv[1]
N = 256
def frame(seed):
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:N, 0:N] / N - 0.5
    # an uneven puff: a few soft lobes
    a = np.zeros((N, N))
    for _ in range(5):
        cx, cy = r.normal(0, 0.09, 2); s = r.uniform(0.10, 0.18)
        a += np.exp(-((x - cx) ** 2 + (y - cy) ** 2) / (2 * s * s))
    a = a / a.max()
    haze = Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(6))
    haze = np.asarray(haze) / 255.0 * 0.35  # thin: you see through it
    # tiny droplets inside the haze
    dots = np.zeros((N, N))
    for _ in range(260):
        px, py = r.normal(0, 0.16, 2)
        if abs(px) > 0.46 or abs(py) > 0.46: continue
        ix, iy = int((px + 0.5) * N), int((py + 0.5) * N)
        rad = r.uniform(0.8, 2.2)
        d2 = (np.arange(N)[None, :] - ix) ** 2 + (np.arange(N)[:, None] - iy) ** 2
        dots = np.maximum(dots, np.clip(1.2 - np.sqrt(d2) / rad, 0, 1) * r.uniform(0.5, 1))
    edge = np.clip(1 - np.sqrt(x * x + y * y) / 0.48, 0, 1) ** 0.7
    alpha = np.clip(haze + dots * 0.9 * (a ** 0.5), 0, 1) * edge
    rgb = np.ones((N, N, 3)) * np.array([0.93, 0.97, 1.0])
    return np.dstack([rgb, alpha])
sheet = np.zeros((N * 2, N * 2, 4))
for i in range(4):
    sheet[(i // 2) * N:(i // 2 + 1) * N, (i % 2) * N:(i % 2 + 1) * N] = frame(100 + i)
Image.fromarray((sheet * 255).astype(np.uint8), "RGBA").save(out + "/mist.png")
bg = Image.new("RGBA", (N * 2, N * 2), (38, 110, 150, 255)); bg.alpha_composite(Image.open(out + "/mist.png")); bg.save(out + "/mist_bg.png")
print("ok")
