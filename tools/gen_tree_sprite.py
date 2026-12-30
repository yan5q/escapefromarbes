"""Winter tree sprites (eight kinds side by side, 256x512 each; order and sizes
as in OsmCity.TREES) for the
crossed-quad 'billboard' trees (school yard, Arbesovo náměstí, loading walk).
City lindens, a poplar, a birch, a spruce, a pine, a willow and a staked sapling.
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


def canvas():
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def trunk(dr, top, w0, w1, col=BARK, hi=BARK_HI, lean=0.0):
    for y in range(int(top), H):
        t = (H - 1 - y) / (H - top)
        w = w0 + (w1 - w0) * t
        x = W / 2 + lean * t
        dr.line([(x - w / 2, y), (x + w / 2, y)], fill=col)
        dr.point((x - w / 2 + 1, y), fill=hi)


def done(im):
    return im.resize((W * 2, H * 2), Image.NEAREST)


def poplar(seed):
    """Lombardy poplar: a narrow broom, every branch going up."""
    rng = random.Random(seed)
    im, dr = canvas()
    trunk(dr, 20, 10, 1)
    for i in range(150):
        y = rng.uniform(26, H - 34)
        s = rng.choice([-1, 1])
        size = 20 * math.sin(math.pi * min(1.0, (H - 20 - y) / (H - 30))) ** 0.6 + 4
        x, a = W / 2, math.pi / 2 - s * rng.uniform(0.18, 0.42)
        for k in range(5):
            x2, y2 = x + math.cos(a) * size * 0.55, y - math.sin(a) * size * 0.55
            dr.line([(x, y), (x2, y2)], fill=BARK if k < 1 else TWIG, width=2 if k < 1 else 1)
            x, y, a = x2, y2, a + (math.pi / 2 - a) * 0.3 + rng.uniform(-0.12, 0.12)
    return done(im)


def hanging(seed, bark, hi, top, strands, reach, drop, marks):
    """Birch or willow: arching limbs with thin twigs hanging off them."""
    rng = random.Random(seed)
    im, dr = canvas()
    for i in range(strands):
        s = 1 if i % 2 else -1
        y = rng.uniform(top, top + 65)
        x, a = W / 2, math.pi / 2 - s * rng.uniform(0.25, 0.9)
        n_steps = rng.randint(4, 9)      # short limbs too, or the crown is a box
        for k in range(n_steps):
            step = reach * rng.uniform(0.09, 0.14)
            x2, y2 = min(max(x + math.cos(a) * step, 3), W - 4), max(y - math.sin(a) * step, 4)
            dr.line([(x, y), (x2, y2)], fill=bark if k < 3 else TWIG, width=3 if k < 2 else (2 if k < 4 else 1))
            x, y, a = x2, y2, a - s * rng.uniform(0.05, 0.22)
            if k > 1:
                for j in range(1 if marks else 2):
                    n, xx, yy = int(rng.uniform(0.4, 1.0) * drop), x + rng.uniform(-3, 3), y
                    for m in range(0, n, 4):
                        nx = min(max(xx + rng.uniform(-0.8, 0.8), 1), W - 2)
                        dr.line([(xx, yy), (nx, min(yy + 4, H - 22))], fill=TWIG)
                        xx, yy = nx, min(yy + 4, H - 22)
    trunk(dr, top + 20, 9, 3, bark, hi)
    if marks:
        for i in range(26):
            y = rng.uniform(top + 30, H - 3)
            x = W / 2 + rng.uniform(-3, 1)
            dr.line([(x, y), (x + rng.uniform(1, 4), y)], fill=BARK, width=rng.choice([1, 1, 2]))
    return done(im)


def spruce(seed):
    """Snow on every bough, dark underneath."""
    rng = random.Random(seed)
    im, dr = canvas()
    trunk(dr, 12, 7, 1)
    y = 10
    while y < H - 16:
        half = 3 + (y - 8) * 0.235 * rng.uniform(0.86, 1.06)
        for s in (-1, 1):
            for k in range(int(half)):
                t = k / half
                yy = y + t * half * 0.42
                deep = (1 - t) * 7 + rng.uniform(2, 5)
                dr.line([(W / 2 + s * k, yy), (W / 2 + s * k, yy + deep)], fill=rng.choice([(20, 32, 25, 255), (27, 41, 31, 255), (15, 25, 20, 255)]))
                if rng.random() < 0.62:
                    dr.point((W / 2 + s * k, yy), fill=SNOW)
        y += 7 + y * 0.018
    return done(im)


def pine(seed):
    """Scots pine: a bare reddish trunk with flat dark clouds on top."""
    rng = random.Random(seed)
    im, dr = canvas()
    trunk(dr, 45, 9, 4, (78, 48, 34, 255), (110, 70, 48, 255), 5)
    for cx, cy, r in [(-26, 74, 23), (30, 62, 24), (-8, 44, 27), (18, 32, 20), (-32, 104, 15), (36, 96, 17)]:
        dr.line([(W / 2 + 3, cy + 28), (W / 2 + cx, cy)], fill=(70, 44, 32, 255), width=3)
        for i in range(int(r * 34)):
            a, q = rng.uniform(0, math.tau), math.sqrt(rng.random())
            x, y = W / 2 + cx + math.cos(a) * q * r, cy + math.sin(a) * q * r * 0.45
            col = SNOW if y < cy - r * 0.25 and rng.random() < 0.3 else rng.choice([(22, 34, 26, 255), (29, 43, 31, 255), (16, 26, 21, 255)])
            dr.line([(x, y), (x + rng.uniform(-3, 3), y - rng.uniform(0, 3))], fill=col)
    return done(im)


def sapling(seed):
    """Planted last year: thin, tied to two stakes."""
    rng = random.Random(seed)
    im, dr = canvas()
    ends = []
    for i in range(5):
        limb(dr, rng, W / 2, 120 - i * 9, math.pi / 2 + (i - 2) * 0.34, 30, 3, 3, ends)
    trunk(dr, 82, 5, 3)
    for s in (-1, 1):
        dr.rectangle([W / 2 + s * 15 - 1, 160, W / 2 + s * 15 + 1, H], fill=(96, 78, 56, 255))
    dr.line([(W / 2 - 15, 170), (W / 2 + 15, 170)], fill=(120, 104, 80, 255), width=2)
    return done(im)


KINDS = [tree(7, 72, 0.3, 31), tree(23, 64, 0.33, 29), poplar(3),
         hanging(11, (104, 101, 95, 255), (132, 129, 122, 255), 58, 34, 47, 34, True),
         spruce(5), pine(9), hanging(17, BARK, BARK_HI, 74, 34, 58, 82, False), sapling(2)]
sheet = Image.new("RGBA", (W * 2 * len(KINDS), H * 2), (0, 0, 0, 0))
for i, k in enumerate(KINDS):
    sheet.paste(k, (i * W * 2, 0))
sheet.save(OUT)
print("wrote", OUT, sheet.size)
