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

if len(sys.argv) == 1:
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

# --- Set 2 (2026-12-10): what works on the niche hits: one hero + one threat, a story moment, 2-3 huge words.
def bang(im, x, y, h, fill=(255, 60, 50)):
    # big comic "!" drawn as a shape (no emoji font needed)
    d = ImageDraw.Draw(im)
    w = h * 0.32
    d.rounded_rectangle((x - w / 2 - 10, y - 10, x + w / 2 + 10, y + h * 0.68 + 10), radius=24, fill=(24, 22, 40))
    d.rounded_rectangle((x - w / 2, y, x + w / 2, y + h * 0.68), radius=18, fill=fill)
    d.ellipse((x - w / 2 - 10, y + h * 0.76 - 10, x + w / 2 + 10, y + h + 10), fill=(24, 22, 40))
    d.ellipse((x - w / 2, y + h * 0.76, x + w / 2, y + h), fill=fill)

if len(sys.argv) > 1 and sys.argv[1] == 'set2':
    n = base('mcp-Roblox_Studio-blob-1796887548312-xvhpbs.jpg', 0.5)
    text(n, "DON'T FALL", 140, W // 2, 30, WHITE, stroke=14)
    text(n, 'ASLEEP!', 190, W // 2, 170, CYAN, stroke=16)
    text(n, 'Z z z', 90, 600, 740, WHITE, stroke=10, rot=12)
    n.save(OUT + 'thumb-4-asleep.jpg', quality=92)

    s = base('mcp-Roblox_Studio-blob-1796887617885-66yvw4.jpg', 0.5)
    text(s, "DON'T GET", 130, 60, 40, WHITE, anchor='lt', stroke=13)
    text(s, 'CAUGHT!', 185, 60, 175, (255, 90, 70), anchor='lt', stroke=16)
    bang(s, 1270, 230, 230)
    s.save(OUT + 'thumb-5-caught.jpg', quality=92)

    f = base('mcp-Roblox_Studio-blob-1796887687449-8cjtfg.jpg', 0.5)
    text(f, 'SAIL THE', 130, 1480, 25, WHITE, stroke=13)
    text(f, 'FLOOD!', 190, 1480, 150, YELLOW, stroke=16)
    f.save(OUT + 'thumb-6-sail.jpg', quality=92)
    print('set2 ok')
