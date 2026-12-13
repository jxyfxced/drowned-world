# Gator map grade (realism-5 v2), run after gator.py:  python gator_grade.py <out_dir>
# In game the first maps read as polished bronze: a near-black colour map under a low roughness mirrors the sky.
# Real alligator hide is matte and only the snout/eyes look wet, so: roughness up (keeps the bake's wetter spots
# relatively shinier), colour lifted a little toward olive so the plates and belly read. Writes *_v2.png beside.
import sys, os
import numpy as np
from PIL import Image

out = sys.argv[1]
r = np.asarray(Image.open(os.path.join(out, "Gator_Rough.png")).convert("L")).astype(np.float32) / 255
r2 = np.clip(0.64 + 0.6 * (r - 0.18), 0.48, 0.95)  # baked mean 0.18 -> about 0.64; wetter spots stay a bit below
Image.fromarray((r2 * 255).astype(np.uint8)).convert("RGB").save(os.path.join(out, "Gator_Rough_v2.png"))
c = np.asarray(Image.open(os.path.join(out, "Gator_Color.png")).convert("RGB")).astype(np.float32) / 255
lin = c ** 2.2
lin = lin * np.array([1.3, 1.42, 1.42]) + 0.003  # lift, cooler (the game grade warms; v2 at 1.55/1.6/1.35 read too brown)
c2 = np.clip(lin, 0, 1) ** (1 / 2.2)
Image.fromarray((c2 * 255).astype(np.uint8)).save(os.path.join(out, "Gator_Color_v2.png"))
print("ok", float(r.mean()), float(r2.mean()), float(c.mean()), float(c2.mean()))
