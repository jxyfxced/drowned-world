# The press-photo grade for the Dock story board stills (a/story-board-2): a slightly warm, high-contrast news photo
# with film grain and a soft vignette. Colour is kept low so the Hollow's blue-green glow still reads.
#   python tools/storyboard_grade.py <in.png> <out.png> [saturation=0.55] [seed]
import sys
import numpy as np
from PIL import Image, ImageFilter

src, dst = sys.argv[1], sys.argv[2]
sat = float(sys.argv[3]) if len(sys.argv) > 3 else 0.55
seed = int(sys.argv[4]) if len(sys.argv) > 4 else 7
im = np.asarray(Image.open(src).convert("RGB")).astype(np.float32) / 255.0
lum = im @ np.array([0.299, 0.587, 0.114], np.float32)
im = lum[..., None] + (im - lum[..., None]) * sat  # pull colour down
im = im * np.array([1.04, 1.0, 0.9], np.float32)  # warm paper tone
im = np.clip(im, 0, 1)
im = im * im * (3 - 2 * im) * 0.6 + im * 0.4  # S-curve: punchier contrast
h, w = lum.shape
yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
r = np.sqrt(((xx - w / 2) / (w / 2)) ** 2 + ((yy - h / 2) / (h / 2)) ** 2)
im = im * (1 - 0.32 * np.clip(r - 0.55, 0, 1) ** 1.5)[..., None]  # vignette
rng = np.random.default_rng(seed)
g = rng.normal(0, 1, (h, w)).astype(np.float32)
g = np.asarray(Image.fromarray(((g * 0.25 + 0.5).clip(0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6))).astype(np.float32) / 255 - 0.5
lum2 = im.mean(2, keepdims=True)
im = im + g[..., None] * (0.09 * (1 - np.abs(lum2 - 0.45) * 1.2))  # grain, strongest in the mid-tones
im = np.clip(im, 0, 1)
out = Image.fromarray((im * 255).astype(np.uint8))
out = out.filter(ImageFilter.UnsharpMask(radius=1.2, percent=60, threshold=2))
out.save(dst)
print("graded", dst)
