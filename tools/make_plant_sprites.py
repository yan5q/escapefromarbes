"""Pixel-art winter plants for the yards, same style as tree_sprites.png.

Four cells side by side (each square): snowy conifer, snowy evergreen shrub,
bare twiggy bush, dry grass tuft. Drawn small and scaled up with nearest
neighbour so the pixels stay chunky.
    python tools/make_plant_sprites.py
"""
import math
import random
from PIL import Image, ImageDraw

N = 64            # art pixels per cell
SCALE = 4         # final 256 px cells
OUT = "assets/textures/exterior/plant_sprites.png"

NEEDLE = [(30, 44, 36), (24, 36, 30), (38, 52, 42)]
SNOW = [(178, 186, 200), (150, 160, 178), (200, 206, 216)]
BARK = (52, 42, 36)
TWIG = (60, 50, 42)
STRAW = [(112, 100, 72), (92, 82, 60), (128, 116, 86)]


def conifer(d, rng, ox):
    cx = ox + N // 2
    d.rectangle([cx - 2, N - 8, cx + 1, N - 1], fill=BARK)
    tiers = 5
    for t in range(tiers):
        top = 4 + t * 10
        bot = top + 16
        half = 6 + t * 5
        for y in range(top, min(bot, N - 6)):
            w = int(half * (y - top) / (bot - top)) + 1
            for x in range(cx - w, cx + w + 1):
                if abs(x - cx) >= w - 1 and rng.random() < 0.45:
                    continue
                d.point((x, y), fill=rng.choice(NEEDLE))
        # snow on the upper slope of each tier
        for y in range(top + 2, min(bot - 4, N - 6)):
            w = int(half * (y - top) / (bot - top))
            for x in range(cx - w + 1, cx + w):
                if rng.random() < 0.35 and (y - top) < 9:
                    d.point((x, y), fill=rng.choice(SNOW))


def shrub(d, rng, ox):
    cx, cy, r = ox + N // 2, N - 18, 17
    for y in range(cy - r, N):
        for x in range(cx - r - 6, cx + r + 7):
            dx, dy = (x - cx) / (r + 6), (y - cy) / r
            if dy > 0:
                dy *= 0.55
            if dx * dx + dy * dy <= 1.0 - rng.random() * 0.18 and y < N - 1:
                d.point((x, y), fill=rng.choice(NEEDLE))
    for x in range(cx - r - 4, cx + r + 5):
        top = None
        for y in range(cy - r, N):
            if d._image.getpixel((x, y))[3] > 0:
                top = y
                break
        if top is None:
            continue
        depth = rng.randint(2, 5) if abs(x - cx) < r else rng.randint(0, 2)
        for y in range(top, top + depth):
            d.point((x, y), fill=rng.choice(SNOW))


def bare_bush(d, rng, ox):
    def branch(x, y, ang, length, w):
        if length < 2:
            if rng.random() < 0.5:
                d.point((int(x), int(y) - 1), fill=rng.choice(SNOW))
            return
        nx = x + math.cos(ang) * length
        ny = y - math.sin(ang) * length
        d.line([(x, y), (nx, ny)], fill=TWIG if w < 2 else BARK, width=w)
        for _ in range(2):
            branch(nx, ny, ang + rng.uniform(-0.6, 0.6), length * rng.uniform(0.55, 0.75), max(1, w - 1))
    for k in range(6):
        branch(ox + N // 2 + rng.randint(-4, 4), N - 1, math.pi / 2 + rng.uniform(-0.9, 0.9), rng.uniform(10, 15), 2)


def straw(d, rng, ox):
    for _ in range(26):
        x0 = ox + N // 2 + rng.randint(-14, 14)
        h = rng.randint(10, 30)
        lean = rng.uniform(-10, 10)
        d.line([(x0, N - 1), (x0 + lean, N - 1 - h)], fill=rng.choice(STRAW), width=1)
    for _ in range(18):   # snow caught in it
        d.point((ox + N // 2 + rng.randint(-14, 14), N - rng.randint(1, 6)), fill=rng.choice(SNOW))


def main():
    rng = random.Random(7)
    img = Image.new("RGBA", (N * 4, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for i, f in enumerate([conifer, shrub, bare_bush, straw]):
        f(d, rng, i * N)
    img.resize((N * 4 * SCALE, N * SCALE), Image.NEAREST).save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
