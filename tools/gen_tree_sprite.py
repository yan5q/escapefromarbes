"""Bare winter tree sprites (two variants side by side, 256x512 each) for the
crossed-quad 'billboard' trees in the SSPŠ school yard. Pixel-art-ish: drawn
small then upscaled nearest. Writes assets/textures/exterior/tree_sprites.png"""
import math
import random
from PIL import Image, ImageDraw

W, H = 128, 256          # per variant, drawn at half res then x2
OUT = "assets/textures/exterior/tree_sprites.png"

BARK = (52, 42, 36, 255)
BARK_HI = (78, 66, 56, 255)
SNOW = (214, 222, 235, 255)


def branch(dr, rng, x, y, ang, length, width, depth, snow_pts):
    if depth == 0 or length < 3:
        return
    x2 = x + math.cos(ang) * length
    y2 = y - math.sin(ang) * length
    dr.line([(x, y), (x2, y2)], fill=BARK, width=max(1, int(width)))
    if width >= 3:
        dr.line([(x - width * 0.3, y), (x2 - width * 0.3, y2)], fill=BARK_HI, width=1)
    if depth <= 3 and math.sin(ang) < 0.9:
        snow_pts.append((x2, y2 - 1))
    n = rng.choice([2, 2, 3])
    for i in range(n):
        a = ang + rng.uniform(-0.75, 0.75)
        a = 0.5 * a + 0.5 * (math.pi / 2)          # keep growing upward-ish
        branch(dr, rng, x2, y2, a, length * rng.uniform(0.66, 0.78), width * 0.66, depth - 1, snow_pts)


def tree(seed, trunk_h, spread):
    rng = random.Random(seed)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    x0, y0 = W / 2, H - 2
    top = y0 - trunk_h
    dr.line([(x0, y0), (x0 + rng.uniform(-2, 2), top)], fill=BARK, width=6)
    dr.line([(x0 - 2, y0), (x0 - 2, top)], fill=BARK_HI, width=1)
    snow = []
    for i in range(5):
        ang = math.pi / 2 + (i - 2) * spread + rng.uniform(-0.15, 0.15)
        branch(dr, rng, x0, top + rng.uniform(0, 14), ang, rng.uniform(40, 52), 5, 6, snow)
    for (x, y) in snow[::3]:
        dr.point((x, y), fill=SNOW)
        dr.point((x + 1, y), fill=SNOW)
    return im.resize((W * 2, H * 2), Image.NEAREST)


sheet = Image.new("RGBA", (W * 4, H * 2), (0, 0, 0, 0))
sheet.paste(tree(7, 92, 0.34), (0, 0))
sheet.paste(tree(23, 80, 0.4), (W * 2, 0))
sheet.save(OUT)
print("wrote", OUT, sheet.size)
