import sys
from PIL import Image, ImageDraw, ImageFont, ImageEnhance, ImageFilter
R = 'C:/Users/glory/.claude/projects/C--drowned-world/26f20398-043d-4f86-9020-2cbd42bdaf4f/tool-results/'
OUT = 'C:/drowned-world-hl/docs/thumbnails/'
BLACK = 'C:/Windows/Fonts/seguibl.ttf'
W, H = 1920, 1080

def base(name, shift=0.5):
    im = Image.open(R + name).convert('RGB')
    s = max(W / im.width, H / im.height)
    im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    top = int((im.height - H) * shift)
    left = (im.width - W) // 2
    im = im.crop((left, top, left + W, top + H))
    im = ImageEnhance.Color(im).enhance(1.18)
    im = ImageEnhance.Contrast(im).enhance(1.06)
    # soft vignette
    mask = Image.new('L', (W, H), 0)
    d = ImageDraw.Draw(mask)
    d.ellipse((-300, -250, W + 300, H + 250), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(180))
    dark = Image.new('RGB', (W, H), (10, 15, 40))
    return Image.composite(im, Image.blend(im, dark, 0.45), mask)

def text(im, msg, size, cx, y, fill, anchor='mt', stroke=14, rot=0):
    layer = Image.new('RGBA', im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    f = ImageFont.truetype(BLACK, size)
    # drop shadow
    d.text((cx + 8, y + 10), msg, font=f, fill=(0, 0, 0, 150), anchor=anchor, stroke_width=stroke, stroke_fill=(0, 0, 0, 150))
    d.text((cx, y), msg, font=f, fill=fill, anchor=anchor, stroke_width=stroke, stroke_fill=(24, 22, 40))
    if rot:
        layer = layer.rotate(rot, resample=Image.BICUBIC, center=(cx, y))
    im.paste(layer, (0, 0), layer)

YELLOW = (255, 214, 60)
ORANGE = (255, 150, 50)
WHITE = (255, 255, 255)
CYAN = (120, 230, 255)

a = base('mcp-Roblox_Studio-blob-1796884996716-abdmh7.jpg', 0.4)
text(a, 'SURVIVE', 150, W // 2, 40, YELLOW, rot=0)
text(a, '100 DAYS!', 200, W // 2, 185, ORANGE)
a.save(OUT + 'thumb-1-raft.jpg', quality=92)

b = base('mcp-Roblox_Studio-blob-1796885007453-2kho6u.jpg', 0.45)
text(b, 'BEAT THE', 130, 1500, 70, WHITE, stroke=13)
text(b, 'BOSS!', 230, 1500, 195, (255, 90, 70), stroke=16)
text(b, 'SURVIVE 100 DAYS', 70, 1500, 450, YELLOW, stroke=10)
b.save(OUT + 'thumb-2-boss.jpg', quality=92)

c = base('mcp-Roblox_Studio-blob-1796885016799-p7y4j1.jpg', 0.4)
text(c, 'SURVIVE', 140, W // 2, 45, WHITE)
text(c, 'THE NIGHT!', 190, W // 2, 180, CYAN)
c.save(OUT + 'thumb-3-night.jpg', quality=92)
print('ok')
