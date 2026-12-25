"""Bare winter tree sprites (two variants side by side, 256x512 each) for the
crossed-quad 'billboard' trees (school yard, Arbesovo náměstí, loading walk).
Mature city lindens/planes: thick trunk, heavy limbs, a dense crown of twigs.
Drawn at half res and upscaled nearest. Writes
assets/textures/exterior/tree_sprites.png"""
import math
import random
from PIL import Image, ImageDraw

W, H = 128, 256
OUT = "assets/textures/exterior/tree_sprites.png"

BARK = (46, 38, 33, 255)
BARK_HI = (74, 63, 54, 255)
TWIG = (40, 34, 31, 255)
SNOW = (214, 222, 235, 255)


def limb(dr, rng, x, y, ang, length, width, depth, ends):
    x2 = x + math.cos(ang) * length
    y2 = y - math.sin(ang) * length
    # Keep the crown inside the sprite.
    x2 = min(max(x2, 3), W - 4)
    y2 = max(y2, 4)
    dr.line([(x, y), (x2, y2)], fill=BARK if width >= 2 else TWIG, width=max(1, round(width)))
    if width >= 4:
        dr.line([(x - width * 0.35, y), (x2 - width * 0.35, y2)], fill=BARK_HI, width=1)
    if depth == 0 or length < 2.5:
        ends.append((x2, y2, ang))
        return
    n = 3 if depth > 2 else rng.choice([2, 3])
    for i in range(n):
        a = ang + (i - (n - 1) / 2) * rng.uniform(0.35, 0.6) + rng.uniform(-0.2, 0.2)
        a = 0.75 * a + 0.25 * (math.pi / 2)
        limb(dr, rng, x2, y2, a, length * rng.uniform(0.68, 0.8), width * 0.62, depth - 1, ends)


def tree(seed, trunk_h, spread, limb_len):
    rng = random.Random(seed)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    x0, y0 = W / 2, H - 1
    top = y0 - trunk_h
    # Thick, slightly flared trunk.
    for i in range(int(trunk_h)):
        t = i / trunk_h
        w = 13 - 4 * t + (3 if i < 6 else 0) * (1 - i / 6)
        y = y0 - i
        dr.line([(x0 - w / 2, y), (x0 + w / 2, y)], fill=BARK)
        dr.point((x0 - w / 2 + 2, y), fill=BARK_HI)
    ends = []
    k = 6
    for i in range(k):
        ang = math.pi / 2 + (i - (k - 1) / 2) * spread + rng.uniform(-0.12, 0.12)
        # Central limbs reach higher, outer ones start lower and go out:
        # an oval crown instead of a flat umbrella.
        c = 1.0 - abs(i - (k - 1) / 2) / ((k - 1) / 2)
        limb(dr, rng, x0 + (i - (k - 1) / 2) * 1.5, top + 4 + (1 - c) * 18, ang,
             limb_len * (0.8 + 0.45 * c) * rng.uniform(0.9, 1.1), 7, 5, ends)
    # Dense twig mass at the ends: a fuzzy crown silhouette.
    for (x, y, a) in ends:
        for j in range(2):
            b = a + rng.uniform(-1.0, 1.0)
            L = rng.uniform(2.5, 6.0)
            dr.line([(x, y), (x + math.cos(b) * L, y - math.sin(b) * L)], fill=TWIG, width=1)
    # A dusting of snow on top of limbs.
    for (x, y, a) in ends[::4]:
        dr.point((x, y - 1), fill=SNOW)
    return im.resize((W * 2, H * 2), Image.NEAREST)


sheet = Image.new("RGBA", (W * 4, H * 2), (0, 0, 0, 0))
sheet.paste(tree(7, 72, 0.3, 31), (0, 0))
sheet.paste(tree(23, 64, 0.33, 29), (W * 2, 0))
sheet.save(OUT)
print("wrote", OUT, sheet.size)
