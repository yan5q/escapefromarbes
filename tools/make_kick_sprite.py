#!/usr/bin/env python3
"""First-person sprite of your own leg kicking: jeans and a sneaker, sole to the door.

90x90 px, saved 4x like the held items (tools/make_held_sprites.py).
    python3 tools/make_kick_sprite.py
"""
import random
from math import hypot
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets/ui/inventory/kick_leg.png"
N = 90
INK = (18, 15, 13, 255)
JEANS = [(92, 112, 150), (70, 88, 124), (54, 68, 100), (40, 50, 76), (30, 37, 58)]
SHOE = [(70, 70, 74), (52, 52, 56), (38, 38, 42), (26, 26, 30)]
SOLE = [(226, 222, 210), (196, 192, 180), (150, 146, 138)]


def rod(img, a, b, wide, cols, wide_b=None, grain=0.0, rnd=None):
    """A lit rod from a to b: `cols` run across it from the light side to the dark one."""
    wide_b = wide if wide_b is None else wide_b
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = hypot(dx, dy)
    px = img.load()
    for y in range(N):
        for x in range(N):
            t = ((x - a[0]) * dx + (y - a[1]) * dy) / length ** 2
            s = ((x - a[0]) * dy - (y - a[1]) * dx) / length
            half = (wide + (wide_b - wide) * t) / 2
            if 0 <= t <= 1 and abs(s) <= half:
                k = (s + half) / (2 * half)
                if rnd is not None:
                    k += rnd.uniform(-grain, grain)
                px[x, y] = cols[max(0, min(int(k * len(cols)), len(cols) - 1))] + (255,)


def blob(img, box, cols, light=(0.3, 0.3)):
    """A shaded ellipse: lighter towards `light` (0..1 in the box)."""
    px = img.load()
    x0, y0, x1, y1 = box
    cx, cy, rx, ry = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2
    for y in range(int(y0), int(y1) + 1):
        for x in range(int(x0), int(x1) + 1):
            u, v = (x - cx) / rx, (y - cy) / ry
            if u * u + v * v <= 1:
                lx, ly = x0 + light[0] * (x1 - x0), y0 + light[1] * (y1 - y0)
                d = hypot((x - lx) / (2 * rx), (y - ly) / (2 * ry))
                px[x, y] = cols[min(int(d * len(cols) * 1.3), len(cols) - 1)] + (255,)


def outline(img):
    out = img.copy()
    src, dst = img.load(), out.load()
    for y in range(N):
        for x in range(N):
            if not src[x, y][3] and any(0 <= x + i < N and 0 <= y + j < N and src[x + i, y + j][3]
                                        for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                dst[x, y] = INK
    return out


def main():
    rnd = random.Random(4)
    img = Image.new("RGBA", (N, N))
    # The leg: from under the bottom edge, thigh wide, up and in to the ankle.
    rod(img, (62, 96), (46, 40), 40, JEANS, 22, grain=0.08, rnd=rnd)
    # A seam and a fold across the shin.
    d = ImageDraw.Draw(img)
    d.line([(71, 92), (55, 46)], fill=JEANS[3] + (255,))
    d.line([(47, 62), (62, 66)], fill=JEANS[3] + (255,))
    d.line([(49, 54), (58, 57)], fill=JEANS[1] + (255,))
    # Hem over the top of the shoe.
    rod(img, (41, 44), (55, 38), 8, [JEANS[2], JEANS[3], JEANS[4]])
    # The sneaker from above, toe away from you: the white sole sticks out round the
    # dark upper, laces up the middle, a red heel tab at the ankle.
    rod(img, (47, 44), (37, 8), 25, SOLE, 23)
    blob(img, (25, 1, 49, 19), SOLE, (0.3, 0.3))
    rod(img, (47, 42), (38, 10), 20, SHOE, 19)
    blob(img, (28, 3, 46, 17), SHOE, (0.3, 0.3))
    rod(img, (45, 35), (41, 18), 7, [(96, 96, 100), (74, 74, 78)])
    for i in range(5):
        y = 20 + i * 3.6
        x = 41 + (y - 18) * 4 / 17
        d.line([(x - 4, y + 1), (x + 4, y - 1)], fill=(214, 210, 200, 255))
    rod(img, (48, 46), (47, 41), 7, [(186, 50, 44), (140, 30, 28)])
    out = outline(img)
    out.resize((N * 4, N * 4), Image.NEAREST).save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
