"""Paints the Prague skyline round the horizon of the night sky.

night_starfield.png -> night_prague.png, an equirectangular panorama
(u = compass direction in game space, middle row = horizon). Landmarks stand
in their true direction from Arbesovo namesti (same projection as
gen_osm_city.py), a little taller than life so they clear the houses.

    python3 tools/make_skyline.py
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "assets", "textures", "exterior")
W, H = 4096, 2048
PX = W / 360.0                       # pixels per degree
rng = random.Random(1840)

# Direction of the game's axes against the map: see gen_osm_city.py.
LAT0, LON0, ANG = 50.0762, 14.4050, math.radians(-22.2)


def u_of(lat, lon):
    dx, dy = (lon - LON0) * 111320 * math.cos(math.radians(LAT0)), (lat - LAT0) * 110540
    x = -(dx * math.cos(ANG) + dy * math.sin(ANG))
    z = -dx * math.sin(ANG) + dy * math.cos(ANG)
    return (math.degrees(math.atan2(x, -z)) % 360) * PX


def y_of(deg):
    return H / 2 - deg * PX


sky = Image.open(os.path.join(TEX, "night_starfield.png")).convert("RGB").resize((W, H), Image.NEAREST)
a = np.asarray(sky).astype(float)
# City light on the haze: sodium orange low down, gone by ~25 degrees.
el = (H / 2 - np.arange(H)) / PX
glow = np.where(el >= 0, np.exp(-np.maximum(el, 0) / 7.5), 1.0)[:, None, None]
a = a * (1 - 0.6 * glow) + glow * np.array([112, 74, 56])
sky = Image.fromarray(a.clip(0, 255).astype("uint8"))
d = ImageDraw.Draw(sky)


def poly(pts, col):
    """Polygon that wraps round the seam."""
    for off in (-W, 0, W):
        d.polygon([(x + off, y) for x, y in pts], fill=col)


def rect(x0, y0, x1, y1, col):
    x0, x1, y0, y1 = min(x0, x1), max(x0, x1), min(y0, y1), max(y0, y1)
    for off in (-W, 0, W):
        d.rectangle([x0 + off, y0, x1 + off, y1], fill=col)


def windows(x0, y0, x1, y1, share, dim):
    y = y0 + 4
    while y < y1 - 3:
        x = x0 + 3
        while x < x1 - 3:
            if rng.random() < share:
                w = rng.choice([(225, 165, 85), (235, 195, 125), (225, 165, 85), (120, 150, 200)])
                rect(x, y, x + 1, y + 2, tuple(int(c * dim) for c in w))
            x += 5
        y += 7


def hill(centre, width, height, col, lights=0):
    """A wooded ridge."""
    top = []
    for i in range(int(width) + 1):
        t = i / width * 2 - 1
        e = height * (math.cos(t * math.pi) * 0.5 + 0.5) ** 0.8
        top.append((centre - width / 2 + i, y_of(e) + rng.randint(-3, 1)))
    poly(top + [(centre + width / 2, y_of(-1)), (centre - width / 2, y_of(-1))], col)
    for _ in range(lights):
        i = rng.randint(int(width * 0.2), int(width * 0.8))
        x, y = top[i]
        y += rng.randint(8, 50)
        rect(x, y, x + 1, y + 1, (190, 140, 75))


def roofs(lo, hi, wall, roof, share, dim, spires):
    x = 0
    while x < W:
        w = rng.randint(26, 70)
        e = rng.uniform(lo, hi)
        y = y_of(e)
        r = rng.randint(7, 14)
        rect(x, y, x + w, y_of(-7), wall)
        poly([(x - 1, y), (x + rng.randint(3, 9), y - r), (x + w - rng.randint(3, 9), y - r), (x + w + 1, y)], roof)
        for _ in range(rng.randint(0, 3)):
            cx = x + rng.randint(6, max(7, w - 8))
            rect(cx, y - r - rng.randint(3, 6), cx + 2, y - r + 2, roof)
        if rng.random() < spires:       # a corner turret
            cx = x + rng.choice([5, w - 5])
            rect(cx - 4, y - r - 3, cx + 4, y, roof)
            poly([(cx - 5, y - r - 3), (cx, y - r - 20), (cx + 5, y - r - 3)], roof)
        windows(x, y, x + w, y_of(-6), share, dim)
        x += w + (rng.randint(4, 12) if rng.random() < 0.12 else 0)


FAR, STONE = (54, 42, 45), (112, 84, 58)
petrin, castle = u_of(50.0835, 14.3951), u_of(50.0909, 14.4005)
hill(petrin, 640, 7.2, (33, 34, 38), 26)
hill(castle, 420, 3.6, FAR, 8)
# The Castle: a long floodlit front, St Vitus behind it.
y = y_of(3.6)
rect(castle - 95, y - 14, castle + 95, y + 12, STONE)
poly([(castle - 97, y - 14), (castle - 92, y - 21), (castle + 92, y - 21), (castle + 97, y - 14)], (44, 36, 36))
windows(castle - 95, y - 13, castle + 95, y + 12, 0.35, 0.8)
rect(castle - 26, y - 38, castle + 34, y - 18, (70, 55, 42))
poly([(castle - 26, y - 38), (castle - 18, y - 47), (castle + 34, y - 47), (castle + 36, y - 38)], (46, 40, 38))
rect(castle + 2, y - 62, castle + 13, y - 20, (92, 71, 50))
poly([(castle, y - 62), (castle + 7, y - 88), (castle + 15, y - 62)], (52, 62, 56))
for k in (-30, -20):
    rect(castle + k - 3, y - 52, castle + k + 3, y - 18, (84, 65, 47))
    poly([(castle + k - 4, y - 52), (castle + k, y - 78), (castle + k + 4, y - 52)], (48, 40, 38))
# Zizkov tower: three tubes, pods, red lights.
x = u_of(50.0811, 14.4511)
hill(x, 500, 2.4, FAR, 6)
for k, top in ((-6, 6.2), (0, 7.4), (6, 6.2)):
    rect(x + k - 1, y_of(top), x + k + 1, y_of(1), (66, 60, 68))
for e in (3.0, 4.2, 5.4):
    rect(x - 9, y_of(e) - 3, x + 9, y_of(e) + 2, (78, 70, 78))
    windows(x - 9, y_of(e) - 6, x + 9, y_of(e) + 5, 0.5, 0.8)
rect(x, y_of(8.6), x, y_of(7.4), (66, 60, 68))
for e in (8.6, 6.3, 5.0):
    rect(x - 1, y_of(e) - 1, x + 1, y_of(e) + 1, (235, 40, 30))
# Vysehrad: twin open spires on the rock.
x = u_of(50.0645, 14.4178)
hill(x, 460, 2.6, FAR, 6)
for k in (-9, 9):
    rect(x + k - 4, y_of(4.6), x + k + 4, y_of(2), (70, 55, 44))
    poly([(x + k - 5, y_of(4.6)), (x + k, y_of(6.4)), (x + k + 5, y_of(4.6))], (44, 37, 38))
roofs(0.8, 2.4, (48, 38, 42), (68, 44, 42), 0.06, 0.75, 0.06)
# Petrin tower stands in front of all that: a lattice leg pair, two decks.
x, foot, top = petrin, y_of(6.6), y_of(12.6)
for s in (-1, 1):
    pts = [(x + s * 17, foot), (x + s * 8, foot - 24), (x + s * 4, foot - 44), (x + s * 2, top)]
    for off in (-W, 0, W):
        d.line([(px + off, py) for px, py in pts], fill=(96, 74, 52), width=2)
for i in range(11):
    t = i / 11
    yy = foot + (top - foot) * t
    w = 17 * (1 - t) ** 1.7 + 2
    for off in (-W, 0, W):
        d.line([(x - w + off, yy), (x + w * 0.8 + off, yy - 6)], fill=(82, 63, 46), width=1)
for t, w in ((0.36, 9), (0.86, 5)):
    yy = foot + (top - foot) * t
    rect(x - w, yy - 3, x + w, yy + 1, (150, 112, 66))
rect(x, top - 9, x, top, (90, 70, 52))
rect(x - 1, top - 10, x + 1, top - 8, (235, 40, 30))
# St Wenceslas in Smichov, close by: two tall towers with green caps.
x = u_of(50.0716, 14.4045)
for k in (-13, 13):
    rect(x + k - 7, y_of(6.4), x + k + 7, y_of(0), (52, 43, 40))
    rect(x + k - 2, y_of(5.7), x + k + 2, y_of(4.9), (20, 18, 22))
    poly([(x + k - 8, y_of(6.4)), (x + k, y_of(8.6)), (x + k + 8, y_of(6.4))], (34, 48, 44))
rect(x - 7, y_of(4.4), x + 7, y_of(0), (48, 40, 38))
roofs(-0.4, 1.3, (29, 26, 34), (50, 32, 33), 0.1, 1.0, 0.05)
# Below the rooftops: nothing to see.
b = np.asarray(sky).astype(float)
b *= 1 + 0.45 * glow[:, :, :]          # the tape look eats dark tones
b *= np.where(el < -1.5, np.clip(1 - (-1.5 - el) / 4.0, 0, 1), 1.0)[:, None, None]
Image.fromarray(b.clip(0, 255).astype("uint8")).save(os.path.join(TEX, "night_prague.png"), optimize=True)
