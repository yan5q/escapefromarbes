#!/usr/bin/env python3
"""First-person sprites for the screwdriver, the paper clip, the switch, the can and the vacuum.

The hand is the one from item_cutter_held.png with the cutter taken out; the
item is drawn between its fingers and its palm, 90x90 px, saved 4x like the rest.
    python3 tools/make_held_sprites.py
"""
from math import hypot
from pathlib import Path
from PIL import Image, ImageDraw

DIR = Path(__file__).resolve().parent.parent / "assets/ui/inventory"
N = 90
INK = (18, 15, 13, 255)
CUTTER = [(0, 10), (30, 10), (33, 28), (31, 31), (28, 31), (25, 32), (22, 35), (24, 41), (15, 42), (0, 24)]
HOLE = [(31, 32), (36, 31), (40, 32), (42, 39), (37, 39), (34, 36)]     # between thumb and finger
FINGERS = [(15, 41), (25, 41), (32, 51), (41, 63), (41, 70), (20, 70), (15, 52)]


def mask(poly):
    m = Image.new("L", (N, N))
    ImageDraw.Draw(m).polygon(poly, fill=255)
    return m


def layers():
    src = Image.open(DIR / "item_cutter_held.png").convert("RGBA").resize((N, N), Image.NEAREST)
    clear = Image.new("RGBA", (N, N))
    palm = src.copy()
    for poly in (CUTTER, HOLE, FINGERS):
        palm.paste(clear, (0, 0), mask(poly))
    px = palm.load()
    for y in range(60, 69):        # the orange end of the cutter under the palm
        for x in range(38, 50):
            r, g, b, a = px[x, y]
            if a and r > 200 and b < 105:
                px[x, y] = (150, 88, 66, 255)
    fingers = Image.composite(src, clear, mask(FINGERS))
    return fingers, palm


def bar(img, a, b, wide, cols, wide_b=None):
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
                px[x, y] = cols[min(int((s + half) / (2 * half) * len(cols)), len(cols) - 1)] + (255,)


def outline(img):
    out = img.copy()
    src, dst = img.load(), out.load()
    for y in range(N):
        for x in range(N):
            if not src[x, y][3] and any(0 <= x + i < N and 0 <= y + j < N and src[x + i, y + j][3]
                                        for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                dst[x, y] = INK
    return out


STEEL = [(206, 200, 184), (160, 155, 145), (104, 100, 96)]
YELLOW = [(238, 200, 84), (222, 172, 44), (176, 124, 28), (118, 78, 20)]
RUBBER = [(72, 68, 64), (46, 43, 41), (30, 27, 26), (22, 19, 18)]
GREEN = [(66, 116, 62), (92, 158, 84), (58, 128, 62), (40, 98, 50), (28, 72, 40), (20, 50, 30)]


def screwdriver(img):
    bar(img, (18, 27), (3, 13), 3.2, STEEL)
    bar(img, (5, 15), (1, 11), 3.2, STEEL, 5.5)
    bar(img, (44, 52), (19, 28), 11, YELLOW)
    bar(img, (21, 30), (17, 26), 8, YELLOW, 5)
    for t in (0.18, 0.42, 0.62):
        x, y = 21 + 23 * t, 30 + 22 * t
        bar(img, (x + 1.9, y + 1.8), (x, y), 11.6, RUBBER)


def clip(img):
    d = ImageDraw.Draw(img)
    wire = [(3, 9), (24, 30), (33, 34), (35, 30), (27, 21), (22, 20), (21, 24), (31, 36)]
    d.line(wire, fill=STEEL[1] + (255,), width=3, joint="curve")
    d.line([(x, y - 1) for x, y in wire], fill=STEEL[0] + (255,), width=1)


def switch(img):
    d = ImageDraw.Draw(img)
    d.polygon([(2, 22), (12, 8), (52, 26), (43, 42)], fill=(108, 126, 154, 255))
    d.polygon([(2, 22), (43, 42), (43, 56), (2, 35)], fill=(60, 74, 100, 255))
    for i in range(6):
        x, y = 5 + i * 6.2, 27 + i * 3.05
        d.polygon([(x, y + 1), (x + 4, y + 3), (x + 4, y + 7), (x, y + 5)], fill=(22, 21, 22, 255))
        d.point((x + 1, y - 1), fill=(96, 230, 120, 255))


def can(img):
    lid = [(214, 208, 192), (180, 175, 164), (132, 128, 122), (92, 88, 86)]
    bar(img, (31, 66), (17, 11), 29, GREEN)
    bar(img, (17, 11), (15.6, 5.5), 28, lid, 23)
    bar(img, (15.6, 5.5), (15, 3.4), 25, lid)
    d = ImageDraw.Draw(img)
    d.polygon([(18, 17), (10, 33), (17, 32), (13, 47), (26, 28), (19, 29), (24, 17)], fill=(234, 202, 78, 255))
    d.line([(18, 17), (10, 33)], fill=(250, 226, 128, 255))


def vacuum(img):
    d = ImageDraw.Draw(img)
    # Canister below, hose from it into the fist, wand up out of it.
    d.rounded_rectangle((2, 66, 34, 87), 4, fill=(214, 164, 42, 255))
    d.rectangle((4, 67, 32, 69), fill=(240, 202, 90, 255))
    d.rectangle((2, 80, 34, 87), fill=(158, 112, 28, 255))
    d.rectangle((2, 73, 11, 80), fill=(60, 58, 58, 255))
    for x in (9, 27):
        d.ellipse((x - 5, 80, x + 5, 89), fill=(28, 26, 26, 255))
        d.ellipse((x - 1, 84, x + 1, 86), fill=(110, 106, 102, 255))
    hose = [(30, 68), (36, 60), (43, 62), (47, 68), (44, 76), (37, 77), (32, 74)]
    d.line(hose, fill=(34, 32, 32, 255), width=6, joint="curve")
    d.line([(x - 1, y - 1) for x, y in hose], fill=(78, 74, 72, 255), width=1)
    bar(img, (44, 58), (19, 27), 8, RUBBER)
    bar(img, (21, 30), (5, 11), 5, STEEL)
    bar(img, (0, 14), (13, 4), 7, [(120, 116, 112), (76, 73, 72), (46, 44, 44)])


def main():
    fingers, palm = layers()
    for name, draw, in_front in (("screwdriver", screwdriver, True), ("clip", clip, True), ("switch", switch, True), ("energy", can, False), ("vacuum", vacuum, True)):
        item = Image.new("RGBA", (N, N))
        draw(item)
        item = outline(item)
        out = Image.new("RGBA", (N, N))
        for layer in ((item, fingers, palm) if in_front else (fingers, item, palm)):
            out.alpha_composite(layer)
        out.resize((N * 4, N * 4), Image.NEAREST).save(DIR / f"item_{name}_held.png")


if __name__ == "__main__":
    main()
