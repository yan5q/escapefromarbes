"""Pixel-art tiles for the street props (shaders/street_props.gdshader).

Grey and seamless: the shader multiplies them onto the props' vertex colours,
sampled in world space with nearest filtering, like the house's own textures.
  px_plaster.png  2 m of weathered render: blotches, grime runs, cracks
  px_setts.png    1.6 m of Prague mosaic paving: small setts, dark joints
    python tools/make_street_textures.py
"""
import math
import os
import random

from PIL import Image

N = 128
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "textures", "exterior")
LEVELS = 14


def wrap_noise(rng, cells):
    """Smooth value noise that tiles over N x N."""
    g = [[rng.random() for _ in range(cells)] for _ in range(cells)]
    out = [[0.0] * N for _ in range(N)]
    for y in range(N):
        fy = y / N * cells
        y0 = int(fy)
        ty = fy - y0
        ty = ty * ty * (3 - 2 * ty)
        for x in range(N):
            fx = x / N * cells
            x0 = int(fx)
            tx = fx - x0
            tx = tx * tx * (3 - 2 * tx)
            a = g[y0 % cells][x0 % cells]
            b = g[y0 % cells][(x0 + 1) % cells]
            c = g[(y0 + 1) % cells][x0 % cells]
            d = g[(y0 + 1) % cells][(x0 + 1) % cells]
            out[y][x] = (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty
    return out


def quant(v):
    v = max(0.0, min(1.0, v))
    return int(round(v * (LEVELS - 1))) * 255 // (LEVELS - 1)


def plaster():
    rng = random.Random(31)
    big = wrap_noise(rng, 4)
    mid = wrap_noise(rng, 8)
    fine = wrap_noise(rng, 32)
    val = [[0.52 + (big[y][x] - 0.5) * 0.22 + (mid[y][x] - 0.5) * 0.14 + (fine[y][x] - 0.5) * 0.1
            for x in range(N)] for y in range(N)]
    # Grime running down from ledges: a few darker vertical streaks.
    for _ in range(9):
        x = rng.randrange(N)
        w = rng.randint(1, 3)
        top = rng.randrange(N)
        length = rng.randint(20, 70)
        for k in range(length):
            for dx in range(w):
                y = (top + k) % N
                val[y][(x + dx) % N] -= 0.09 * (1 - k / length)
    # Speckles and chips.
    for _ in range(260):
        x, y = rng.randrange(N), rng.randrange(N)
        val[y][x] += rng.choice((-0.12, -0.08, 0.07))
    # Hairline cracks.
    for _ in range(4):
        x, y = rng.uniform(0, N), rng.uniform(0, N)
        ang = rng.uniform(0, math.tau)
        for _ in range(rng.randint(14, 34)):
            val[int(y) % N][int(x) % N] -= 0.16
            ang += rng.uniform(-0.6, 0.6)
            x += math.cos(ang)
            y += math.sin(ang)
    img = Image.new("RGB", (N, N))
    px = img.load()
    for y in range(N):
        for x in range(N):
            q = quant(val[y][x])
            px[x, y] = (q, q, min(255, q + 3))
    img.save(os.path.join(OUT, "px_plaster.png"))


def setts():
    """Mosaic paving: rows of small stones, joints between, a few sunk or missing."""
    rng = random.Random(77)
    img = Image.new("RGB", (N, N))
    px = img.load()
    joint = 0.24
    val = [[joint] * N for _ in range(N)]
    rows = 16                    # 8 px stones, ~10 cm each over 1.6 m
    h = N // rows
    for r in range(rows):
        x = rng.randint(0, 6)
        y0 = r * h
        while x < N + 8:
            w = rng.randint(6, 10)
            shade = rng.uniform(0.42, 0.72)
            if rng.random() < 0.04:
                shade = 0.3      # a sunk / dirty one
            for yy in range(y0 + 1, y0 + h):
                for xx in range(x + 1, x + w):
                    # Rounded corners and a lit top edge.
                    edge = (yy == y0 + 1) or (xx == x + 1)
                    corner = (yy in (y0 + 1, y0 + h - 1)) and (xx in (x + 1, x + w - 1))
                    if corner:
                        continue
                    v = shade + (0.06 if edge else 0.0) + rng.uniform(-0.03, 0.03)
                    val[yy % N][xx % N] = v
            x += w
    # Snow and grit caught in the joints here and there.
    for _ in range(120):
        x, y = rng.randrange(N), rng.randrange(N)
        if val[y][x] == joint:
            val[y][x] = rng.choice((0.8, 0.85, 0.35))
    for y in range(N):
        for x in range(N):
            q = quant(val[y][x])
            px[x, y] = (q, q, min(255, q + 4))
    img.save(os.path.join(OUT, "px_setts.png"))


def fences():
    """Railings and fences as cut-outs: rows 64 px (1 m) high, 256 px (4 m)
    wide, tiling sideways. Alpha 0 is see-through (alpha scissor)."""
    from PIL import ImageDraw
    img = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def band(row, y_m, h_m, col):
        y0 = row * 64 + 64 - round((y_m + h_m) * 64)
        d.rectangle([0, y0, 255, y0 + max(1, round(h_m * 64)) - 1], fill=col)

    def bar(row, x, w, y0_m, y1_m, col):
        d.rectangle([x, row * 64 + 64 - round(y1_m * 64), x + w - 1, row * 64 + 63 - round(y0_m * 64)], fill=col)

    # 0: park railing, black iron, bars with spear tips every 0.5 m.
    iron = (22, 24, 24, 255)
    for x in range(8, 256, 32):
        bar(0, x, 2, 0.0, 0.9, iron)
        d.polygon([(x - 2, 64 - round(0.9 * 64)), (x + 3, 64 - round(0.9 * 64)), (x + 0, 64 - 64)], fill=iron)
    band(0, 0.35, 0.04, iron)
    band(0, 0.8, 0.05, iron)
    # 1: grey picket fence, pickets 0.11 m every 0.24 m (cut to 256 px: 16 px step).
    grey = (108, 110, 112, 255)
    for x in range(0, 256, 16):
        bar(1, x + 4, 7, 0.0, 0.94, grey)
        d.polygon([(x + 4, 64 + 64 - round(0.94 * 64)), (x + 10, 64 + 64 - round(0.94 * 64)), (x + 7, 64 + 0)], fill=grey)
        bar(1, x + 4, 1, 0.0, 0.94, (80, 82, 84, 255))
    band(1, 0.25, 0.07, (86, 88, 90, 255))
    band(1, 0.8, 0.07, (86, 88, 90, 255))
    # 2: low green garden rail, thin bars every 0.29 m (~18 px: 14 per tile).
    green = (18, 36, 24, 255)
    for k in range(14):
        bar(2, round(k * 256 / 14) + 4, 2, 0.0, 0.8, green)
    band(2, 0.25, 0.04, green)
    band(2, 0.75, 0.05, green)
    # 3: galvanised kerb railing, two tubes and posts every 1.27 m.
    steel = (115, 118, 120, 255)
    for x in (0, 81, 162, 243):
        bar(3, x, 4, 0.0, 1.05, steel)
    band(3, 0.5, 0.05, steel)
    band(3, 1.0, 0.05, steel)
    img.save(os.path.join(OUT, "px_fences.png"))


if __name__ == "__main__":
    plaster()
    setts()
    fences()
    print("wrote px_plaster.png, px_setts.png, px_fences.png to", OUT)
