# Gator map grade (realism-5 v2; realism-6 numbers for the v2 gator), run after gator.py:  python gator_grade.py <out_dir>
# In game the first maps read as polished bronze: a near-black colour map under a low roughness mirrors the sky.
# Real alligator hide is matte and only the snout/eyes look wet, so: roughness up (keeps the bake's wetter spots
# relatively shinier), colour lifted a little toward olive so the plates and belly read. Writes *_v2.png beside.
import sys, os
import numpy as np
from PIL import Image

out = sys.argv[1]
r = np.asarray(Image.open(os.path.join(out, "Gator_Rough.png")).convert("L")).astype(np.float32) / 255
r2 = np.clip(0.52 + 0.7 * (r - r.mean()), 0.3, 0.95)  # realism-6 v2 gator: baked mean 0.31 -> about 0.52, wet spots below
Image.fromarray((r2 * 255).astype(np.uint8)).convert("RGB").save(os.path.join(out, "Gator_Rough_v2.png"))
c = np.asarray(Image.open(os.path.join(out, "Gator_Color.png")).convert("RGB")).astype(np.float32) / 255
lin = c ** 2.2
lin = lin * np.array([1.18, 1.2, 1.24]) + 0.002  # realism-6: a small neutral lift, stays grey-black (brief: darker hide)
c2 = np.clip(lin, 0, 1) ** (1 / 2.2)
Image.fromarray((c2 * 255).astype(np.uint8)).save(os.path.join(out, "Gator_Color_v2.png"))
print("ok", float(r.mean()), float(r2.mean()), float(c.mean()), float(c2.mean()))
