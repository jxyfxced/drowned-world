# Builds the icon sprite sheets (1024x1024, 8x8 cells of 128 px) and prints the Luau cell map.
# Run: python art/icons/make_icons.py <outdir> [a|b|all]
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image
from iconlib import render
import icons_a, icons_b

out = sys.argv[1]
which = sys.argv[2] if len(sys.argv) > 2 else "all"
os.makedirs(out, exist_ok=True)
lua = []
for tag, mod in (("A", icons_a), ("B", icons_b)):
    if which not in ("all", tag.lower()):
        continue
    sheet = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    for i, fn in enumerate(mod.ICONS):
        x, y = (i % 8) * 128, (i // 8) * 128
        sheet.alpha_composite(render(fn()), (x, y))
        lua.append(f'\t{fn.__name__} = {{ "{tag}", {x}, {y} }},')
    sheet.save(os.path.join(out, f"icons_{tag.lower()}.png"))
    prev = Image.new("RGBA", (1024, 1024), (70, 120, 170, 255))
    prev.alpha_composite(sheet)
    prev.convert("RGB").save(os.path.join(out, f"preview_{tag.lower()}.jpg"), quality=88)
print("\n".join(lua))
