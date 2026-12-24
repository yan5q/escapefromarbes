"""Bake decal / particle / prop textures used by scripts/set_dressing.gd.

Run from the project root (needs Pillow + numpy):  .venv/bin/python tools/make_fx_textures.py
"""
import math
import os
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEC = os.path.join(ROOT, "assets/textures/decals")
FX = os.path.join(ROOT, "assets/textures/fx")


def noise(size, scale, seed, octaves=4):
    """Value noise: sum of bicubic-upscaled random layers, 0..255 'L' image."""
    rnd = random.Random(seed)
    acc = np.zeros((size, size), dtype=np.float32)
    total = 0.0
    amp = 1.0
    s = scale
    for _ in range(octaves):
        n = max(2, size // s)
        small = Image.new("L", (n, n))
        small.putdata([rnd.randint(0, 255) for _ in range(n * n)])
        acc += np.asarray(small.resize((size, size), Image.BICUBIC), dtype=np.float32) * amp
        total += amp
        amp *= 0.5
        s = max(1, s // 2)
    return Image.fromarray(np.clip(acc / total, 0, 255).astype(np.uint8), "L")


def radial(size, inner=0.0, outer=1.0, power=1.0):
    img = Image.new("L", (size, size))
    px = img.load()
    c = (size - 1) / 2
    for y in range(size):
        for x in range(size):
            r = math.hypot(x - c, y - c) / c
            t = 1.0 - min(1.0, max(0.0, (r - inner) / max(1e-4, outer - inner)))
            px[x, y] = int(255 * (t ** power))
    return img


def threshold(img, lo, hi):
    return img.point(lambda v: int(255 * min(1.0, max(0.0, (v - lo) / max(1, hi - lo)))))


def rgba(color, alpha):
    base = Image.new("RGBA", alpha.size, color + (0,))
    base.putalpha(alpha)
    return base


def stain(seed, size=256):
    n = noise(size, 64, seed)
    mask = ImageChops.multiply(threshold(n, 110, 150), radial(size, 0.25, 1.0, 1.3))
    ring = ImageChops.subtract(threshold(n, 120, 132), threshold(n, 132, 140))
    a = ImageChops.add(mask.point(lambda v: v * 0.55), ring.point(lambda v: v * 0.35))
    a = ImageChops.multiply(a, radial(size, 0.55, 1.0))
    col = (58, 44, 30) if seed % 2 else (40, 38, 34)
    return rgba(col, a.filter(ImageFilter.GaussianBlur(1.2)))


def water_damage(seed, w=256, h=256):
    """Tide-mark streaks running down from the top edge."""
    rnd = random.Random(seed)
    a = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(a)
    for _ in range(14):
        x = rnd.randint(20, w - 20)
        length = rnd.randint(h // 3, h - 10)
        width = rnd.randint(6, 26)
        for y in range(0, length, 2):
            wob = math.sin(y * 0.07 + x) * 3
            fade = 1.0 - y / length
            d.ellipse((x + wob - width / 2, y, x + wob + width / 2, y + 6), fill=int(70 * fade + 20))
    n = noise(w, 32, seed + 3)
    a = ImageChops.multiply(a, threshold(n, 60, 170))
    a = a.filter(ImageFilter.GaussianBlur(2))
    edges = a.filter(ImageFilter.FIND_EDGES).point(lambda v: min(255, v * 4))
    a = ImageChops.add(a, edges.point(lambda v: v // 3))
    side = Image.linear_gradient("L").rotate(90).resize((w, h))
    side = ImageChops.multiply(side, side.transpose(Image.FLIP_LEFT_RIGHT)).point(lambda v: min(255, v * 4))
    a = ImageChops.multiply(a, side)
    return rgba((92, 70, 38), a)


def crack(seed, size=256):
    rnd = random.Random(seed)
    a = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(a)

    def branch(x, y, ang, length, width, depth):
        for _ in range(int(length)):
            nx = x + math.cos(ang) * 3
            ny = y + math.sin(ang) * 3
            d.line((x, y, nx, ny), fill=230, width=max(1, int(width)))
            x, y = nx, ny
            ang += rnd.uniform(-0.45, 0.45)
            width *= 0.985
            if depth < 3 and rnd.random() < 0.05:
                branch(x, y, ang + rnd.choice([-1, 1]) * rnd.uniform(0.5, 1.1), length * 0.4, width * 0.7, depth + 1)
            if not (4 < x < size - 4 and 4 < y < size - 4):
                return

    branch(size * 0.1, size * rnd.uniform(0.3, 0.7), rnd.uniform(-0.3, 0.3), 80, 3.2, 0)
    a = a.filter(ImageFilter.GaussianBlur(0.6))
    return rgba((22, 18, 16), a)


def scuffs(seed, w=512, h=128):
    rnd = random.Random(seed)
    a = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(a)
    for _ in range(60):
        x = rnd.randint(0, w)
        y = rnd.randint(int(h * 0.3), h)
        l = rnd.randint(10, 60)
        d.line((x, y, x + l, y + rnd.randint(-4, 4)), fill=rnd.randint(60, 150), width=rnd.randint(1, 3))
    grad = Image.linear_gradient("L").resize((w, h)).point(lambda v: int(v * 0.5))
    n = noise(w, 32, seed)
    base = ImageChops.multiply(grad, noise(w, 64, seed + 9).resize((w, h)))
    a = ImageChops.lighter(a, base)
    a = ImageChops.multiply(a, threshold(n.resize((w, h)), 40, 160)).filter(ImageFilter.GaussianBlur(0.8))
    return rgba((34, 30, 26), a)


def snow(seed, size=512):
    n = noise(size, 96, seed, 5)
    a = ImageChops.multiply(threshold(n, 95, 150), radial(size, 0.55, 1.0, 1.2))
    fine = noise(size, 8, seed + 1, 2)
    a = ImageChops.multiply(a, threshold(fine, 40, 120))
    img = Image.new("RGBA", (size, size), (232, 238, 248, 0))
    img.putalpha(a.filter(ImageFilter.GaussianBlur(1.0)))
    return img


def paper(seed, w=128, h=180):
    rnd = random.Random(seed)
    img = Image.new("RGB", (w, h), (226, 222, 210))
    d = ImageDraw.Draw(img)
    y = 16
    if rnd.random() < 0.5:
        d.rectangle((12, 12, w - 40, 22), fill=(60, 60, 70))
        y = 32
    while y < h - 14:
        if rnd.random() < 0.15:
            y += 8
            continue
        end = rnd.randint(w // 2, w - 12)
        d.line((12, y, end, y), fill=(120, 118, 120), width=2)
        y += 7
    if rnd.random() < 0.4:
        # Coffee ring.
        cx, cy, r = rnd.randint(30, w - 30), rnd.randint(40, h - 40), rnd.randint(14, 22)
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=(150, 110, 70), width=3)
    n = noise(64, 16, seed).resize((w, h))
    img = Image.composite(img, Image.new("RGB", (w, h), (196, 190, 172)), threshold(n, 40, 200))
    return img


def blob(size=128):
    a = radial(size, 0.0, 1.0, 1.6).point(lambda v: int(v * 0.85))
    return rgba((0, 0, 0), a)


def soft_puff(size=128, seed=5):
    a = ImageChops.multiply(radial(size, 0.0, 1.0, 1.8), threshold(noise(size, 24, seed), 30, 220))
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    img.putalpha(a.filter(ImageFilter.GaussianBlur(2)))
    return img


def dot(size=32):
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    img.putalpha(radial(size, 0.0, 1.0, 2.2))
    return img


def flake(size=32):
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    img.putalpha(radial(size, 0.2, 1.0, 1.4))
    return img


def leaf(size=128):
    """Alpha-cut plant leaf cluster for cross-quad plants."""
    rnd = random.Random(11)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for _ in range(9):
        ang = rnd.uniform(-1.2, 1.2) - math.pi / 2
        l = rnd.uniform(size * 0.35, size * 0.5)
        x0, y0 = size / 2, size - 4
        x1, y1 = x0 + math.cos(ang) * l, y0 + math.sin(ang) * l
        g = rnd.randint(70, 130)
        pts = []
        for t in [i / 10 for i in range(11)]:
            wdt = math.sin(t * math.pi) * size * 0.07
            px = x0 + (x1 - x0) * t
            py = y0 + (y1 - y0) * t
            pts.append((px - math.sin(ang) * wdt, py + math.cos(ang) * wdt))
        for t in [i / 10 for i in range(10, -1, -1)]:
            wdt = math.sin(t * math.pi) * size * 0.07
            px = x0 + (x1 - x0) * t
            py = y0 + (y1 - y0) * t
            pts.append((px + math.sin(ang) * wdt, py - math.cos(ang) * wdt))
        d.polygon(pts, fill=(int(g * 0.4), g, int(g * 0.35), 255))
        d.line((x0, y0, x1, y1), fill=(40, 80, 30, 255), width=1)
    return img


def screen(seed, w=128, h=80):
    """Desktop monitor content: dark IDE / terminal."""
    rnd = random.Random(seed)
    img = Image.new("RGB", (w, h), (14, 18, 26))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, w, 6), fill=(36, 40, 52))
    y = 10
    palette = [(120, 200, 140), (200, 180, 110), (130, 160, 230), (200, 120, 160), (170, 175, 185)]
    while y < h - 4:
        x = 6 + rnd.choice([0, 0, 6, 12])
        while x < w - 10 and rnd.random() < 0.85:
            l = rnd.randint(4, 22)
            d.line((x, y, min(w - 6, x + l), y), fill=rnd.choice(palette), width=1)
            x += l + 4
        y += 4
    return img


def main():
    os.makedirs(DEC, exist_ok=True)
    os.makedirs(FX, exist_ok=True)
    for i in range(3):
        stain(i + 1).save(os.path.join(DEC, f"stain_{i}.png"))
        crack(i + 7).save(os.path.join(DEC, f"crack_{i}.png"))
        paper(i + 3).save(os.path.join(DEC, f"paper_{i}.png"))
        screen(i + 21).save(os.path.join(DEC, f"screen_{i}.png"))
    for i in range(2):
        water_damage(i + 4).save(os.path.join(DEC, f"water_{i}.png"))
        snow(i + 30).save(os.path.join(DEC, f"snow_{i}.png"))
    scuffs(12).save(os.path.join(DEC, "scuffs.png"))
    blob().save(os.path.join(DEC, "blob_shadow.png"))
    soft_puff().save(os.path.join(FX, "puff.png"))
    dot().save(os.path.join(FX, "dot.png"))
    flake().save(os.path.join(FX, "flake.png"))
    leaf().save(os.path.join(FX, "leaf.png"))
    print("ok")


if __name__ == "__main__":
    main()
