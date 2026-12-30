"""Draws the Prague skyline round the horizon -> skyline.png, a strip with alpha
that shaders/night_sky.gdshader lays over the stars.

360 degrees wide, BOT..TOP degrees of elevation tall. Landmarks stand in their
true direction from Arbesovo namesti (same projection as gen_osm_city.py),
slightly taller than life so they clear the houses. Drawn at SS times the size
and scaled down, which is what keeps the lattices and spires fine.

    python3 tools/make_skyline.py
"""
import math
import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "textures", "exterior", "skyline.png")
W, SS, TOP, BOT = 8192, 3, 20.0, -6.0
P = W * SS / 360.0                    # drawing pixels per degree
CW, CH = W * SS, int((TOP - BOT) * P / SS) * SS
rng = random.Random(1840)
LAT0, LON0, ANG = 50.0762, 14.4050, math.radians(-22.2)

img = Image.new("RGBA", (CW, CH), (40, 32, 36, 0))
d = ImageDraw.Draw(img)


def bearing(lat, lon):
    dx, dy = (lon - LON0) * 111320 * math.cos(math.radians(LAT0)), (lat - LAT0) * 110540
    x = -(dx * math.cos(ANG) + dy * math.sin(ANG))
    z = -dx * math.sin(ANG) + dy * math.cos(ANG)
    return math.degrees(math.atan2(x, -z)) % 360


def mul(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c)


class Pen:
    """Local coordinates (x right, y up) at a bearing and elevation, `k` degrees a unit."""

    def __init__(self, at, el, k):
        self.at, self.el, self.k = at, el, k

    def xy(self, x, y):
        return (self.at + x * self.k) * P, (TOP - self.el - y * self.k) * P

    def poly(self, pts, c):
        q = [self.xy(*p) for p in pts]
        for off in (-CW, 0, CW):
            if max(x for x, _ in q) + off >= 0 and min(x for x, _ in q) + off <= CW:
                d.polygon([(x + off, y) for x, y in q], fill=c)

    def rect(self, x0, y0, x1, y1, c):
        self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], c)

    def line(self, pts, c, w=1.0):
        q = [self.xy(*p) for p in pts]
        for off in (-CW, 0, CW):
            if max(x for x, _ in q) + off >= 0 and min(x for x, _ in q) + off <= CW:
                d.line([(x + off, y) for x, y in q], fill=c, width=max(1, round(w * SS)))

    def spire(self, x, y, w, h, c):
        """Pointed roof, lit from the left."""
        self.poly([(x - w / 2, y), (x, y + h), (x + w / 2, y)], c)
        self.poly([(x, y), (x, y + h), (x + w / 2, y)], mul(c, 0.7))

    def tower(self, x, y0, y1, w, c):
        self.rect(x - w / 2, y0, x + w / 2, y1, c)
        self.rect(x + w * 0.15, y0, x + w / 2, y1, mul(c, 0.72))

    def windows(self, x0, y0, x1, y1, dx, dy, w, h, dark, lit, share):
        y = y0
        while y + h <= y1:
            x = x0
            while x + w <= x1:
                on = rng.random() < share
                self.rect(x, y, x + w, y + h, rng.choice(lit) if on else dark)
                x += dx
            y += dy


WARM = [(255, 205, 125), (255, 190, 105), (250, 220, 160), (170, 195, 235)]
SLATE, TILE, COPPER = (66, 62, 70), (142, 68, 46), (128, 176, 150)
FLOOD, CREAM, DARK = (236, 184, 118), (158, 122, 82), (44, 32, 28)


def ridge(centre, width, height, c, lamps):
    """Wooded hill: overlapping tree crowns, a few path lamps between them."""
    pen = Pen(centre, 0, 1)
    prof = lambda t: height * (math.cos(t * math.pi) * 0.5 + 0.5) ** 0.8
    n = int(width * 5)
    pen.poly([(-width / 2, BOT)] + [(width * (i / n - 0.5), prof(i / n * 2 - 1) - 0.12) for i in range(n + 1)] + [(width / 2, BOT)], mul(c, 0.8))
    for row in range(9):
        for i in range(int(width * 6)):
            t = rng.uniform(-1, 1)
            y = prof(t) * (1 - row / 9.0) - rng.uniform(0.0, 0.25)
            r = rng.uniform(0.07, 0.16)
            x = width * t / 2
            tone = mul(c, rng.uniform(0.8, 1.08))
            pen.poly([(x + r * rng.uniform(0.75, 1.1) * math.cos(a), y + r * rng.uniform(0.75, 1.15) * math.sin(a))
                      for a in [math.tau * k / 8 for k in range(8)]], tone)
    for _ in range(lamps):
        t = rng.uniform(-0.75, 0.75)
        y = prof(t) * rng.uniform(0.35, 0.9)
        pen.rect(width * t / 2, y, width * t / 2 + 0.05, y + 0.07, (255, 200, 120))


def castle(at):
    """Hradcany, traced by eye from the south: x, y in units of a 540-wide view."""
    ridge(at, 24, 3.2, (54, 46, 48), 10)
    c = Pen(at - 5.0, 2.75, 10.0 / 540)
    gold = FLOOD
    # The cathedral: nave with its steep roof, buttresses and pinnacles.
    c.rect(128, 40, 345, 92, mul(gold, 0.78))
    c.poly([(130, 90), (136, 117), (176, 117), (176, 90)], SLATE)
    c.poly([(236, 92), (243, 122), (329, 122), (338, 92)], SLATE)
    for x in range(140, 336, 6):
        c.line([(x, 92), (x - 1, 120)], mul(SLATE, 0.8), 0.4)
    c.poly([(330, 60), (330, 122), (346, 92), (368, 72), (368, 60)], mul(gold, 0.62))
    for x in list(range(134, 172, 8)) + list(range(222, 370, 9)):
        top = 92 if x < 340 else 92 - (x - 340) * 0.6
        c.tower(x, 60, top, 3, mul(gold, 1.05))
        c.spire(x, top, 4, 12, mul(gold, 0.9))
        c.rect(x + 3.2, 64, x + 5.8, 82, DARK if rng.random() < 0.6 else (225, 165, 90))
    # West pair: stepped gothic towers, crocketed spires.
    for x in (120, 139):
        c.tower(x, 60, 140, 15, gold)
        for y in (74, 96, 118):
            c.rect(x - 4, y, x - 1.2, y + 15, DARK)
            c.rect(x + 1.2, y, x + 4, y + 15, DARK)
            c.line([(x - 8, y - 3), (x + 8, y - 3)], mul(gold, 1.25), 0.5)
        for k in (-7, 7):
            c.spire(x + k, 138, 4, 16, mul(gold, 0.9))
        c.spire(x, 140, 13, 45, (214, 170, 120))
        for y in (148, 156, 164):
            c.line([(x - 6 + (y - 140) * 0.13, y), (x + 6 - (y - 140) * 0.13, y)], mul(gold, 0.7), 0.4)
    # The great tower with its gallery and copper helmet.
    c.tower(193, 40, 143, 41, mul(gold, 1.08))
    for y in (66, 92, 118):
        for x in (181, 191, 201):
            c.rect(x, y, x + 5, y + 18, DARK)
            c.poly([(x, y + 18), (x + 2.5, y + 22), (x + 5, y + 18)], DARK)
        c.line([(172, y - 5), (214, y - 5)], mul(gold, 1.3), 0.6)
    c.rect(170, 143, 216, 148, mul(gold, 1.35))
    for x in (174, 212):
        c.tower(x, 146, 155, 7, COPPER)
        c.spire(x, 155, 8, 14, COPPER)
    for y0, y1, w0, w1 in ((148, 160, 34, 30), (160, 168, 34, 18), (168, 180, 16, 16), (180, 186, 20, 10), (186, 199, 9, 8), (199, 204, 12, 5), (204, 218, 2.4, 1)):
        c.poly([(193 - w0 / 2, y0), (193 - w1 / 2, y1), (193 + w1 / 2, y1), (193 + w0 / 2, y0)], COPPER)
        c.poly([(196, y0), (196, y1), (193 + w1 / 2, y1), (193 + w0 / 2, y0)], mul(COPPER, 0.7))
    for x in (184, 192, 200):
        c.rect(x, 150, x + 3, 157, (240, 190, 110))
    c.tower(237, 120, 145, 8, COPPER)
    c.spire(237, 145, 9, 38, COPPER)
    # Palaces along the ridge.
    for x0, x1, base, wall, roof, col, tile in ((0, 200, 0, 58, 75, CREAM, SLATE), (196, 303, 2, 57, 72, mul(CREAM, 0.95), TILE),
                                                 (276, 422, 12, 50, 78, mul(CREAM, 1.08), TILE), (418, 494, 8, 53, 74, mul(CREAM, 1.12), TILE),
                                                 (496, 545, -8, 38, 53, mul(CREAM, 0.9), COPPER)):
        c.rect(x0, base - 14, x1, wall, col)
        c.poly([(x0 - 2, wall), (x0 + 7, roof), (x1 - 7, roof), (x1 + 2, wall)], tile)
        for x in range(int(x0) + 4, int(x1) - 4, 5):
            c.line([(x, wall + 1), (x + 0.5, roof - 1)], mul(tile, 0.82), 0.4)
        c.line([(x0, wall), (x1, wall)], mul(col, 1.3), 0.6)
        c.line([(x0, (base + wall) / 2), (x1, (base + wall) / 2)], mul(col, 0.8), 0.4)
        c.windows(x0 + 4, base, x1 - 3, wall - 3, 8, 14, 3.4, 7.5, DARK, WARM, 0.22)
        for x in range(int(x0) + 14, int(x1) - 10, 31):
            c.rect(x, roof - 2, x + 3, roof + 6, mul(tile, 0.75))
    # A church under the hill, green dome and lantern.
    c.tower(93, -30, 50, 25, mul(CREAM, 1.05))
    c.tower(93, 50, 54, 29, mul(CREAM, 1.3))
    for y in (0, 26):
        c.rect(84, y, 88, y + 15, DARK)
        c.rect(95, y, 99, y + 15, (235, 180, 100))
    c.poly([(80, 54), (83, 68), (89, 75), (97, 75), (103, 68), (106, 54)], COPPER)
    c.tower(93, 75, 88, 8, mul(CREAM, 1.1))
    c.spire(93, 88, 10, 14, COPPER)
    trees = Pen(at, 0, 1)
    for _ in range(420):       # crowns in front of the walls
        x, r = rng.uniform(-6.4, 6.4), rng.uniform(0.07, 0.17)
        y = 2.72 + rng.uniform(-0.9, 0.12)
        trees.poly([(x + r * rng.uniform(0.7, 1.1) * math.cos(math.tau * k / 8), y + r * rng.uniform(0.8, 1.3) * math.sin(math.tau * k / 8))
                    for k in range(8)], mul((46, 42, 44), rng.uniform(0.7, 1.2)))


def petrin(at):
    """The lookout tower, metres: 60 tall, octagonal, two galleries."""
    ridge(at, 38, 5.6, (48, 50, 54), 30)
    t = Pen(at, 5.35, 3.9 / 62)
    steel, lit, dim = (206, 166, 112), (255, 214, 146), (92, 74, 60)
    half = lambda y: 1.7 + 8.6 * max(0.0, 1 - y / 56.0) ** 2.1
    # Base pavilion with arches.
    t.rect(-11.5, -2, 11.5, 2.2, (128, 102, 72))
    t.line([(-12, 2.4), (12, 2.4)], lit, 0.8)
    for x in range(-9, 11, 4):
        t.rect(x - 1.1, -2, x + 1.1, 1.0, (250, 200, 120) if x in (-1, 3) else (44, 36, 34))
    t.rect(-1.1, 2, 1.1, 54, mul(dim, 0.8))                   # stair shaft
    for i in range(27):
        t.line([(-1.1, 3 + i * 1.9), (1.1, 4.4 + i * 1.9)], dim, 0.35)
    levels = [2.4, 6.5, 10.5, 14.5, 18.5, 22.5, 26, 29.5, 33, 36.5, 40, 43.5, 47, 50.5]
    for f, col, w in ((0.42, dim, 0.4), (1.0, steel, 0.5)):   # far and near faces
        for a, b in zip(levels, levels[1:]):
            wa, wb = half(a) * f, half(b) * f
            t.line([(-wa, a), (wb, b)], col, w * 0.7)
            t.line([(wa, a), (-wb, b)], col, w * 0.7)
            t.line([(-wb, b), (wb, b)], col, w * 0.7)
            if f == 1.0:
                for s in (-1, 1):
                    t.line([(s * wa, a), (s * wb * 0.42, b)], col, 0.35)
                    t.line([(s * wa * 0.42, a), (s * wb, b)], col, 0.35)
        for s in (-1, 1):
            t.line([(s * half(y) * f, y) for y in range(2, 53)], lit if f == 1.0 and s < 0 else col, w * 1.7)
    for y, w, h in ((20.5, 7.0, 2.0), (52.0, 3.3, 3.4)):      # galleries
        t.poly([(-w * 0.8, y - 1.4), (-w, y), (w, y), (w * 0.8, y - 1.4)], mul(steel, 0.6))
        t.rect(-w, y, w, y + h, mul(steel, 0.8))
        t.line([(-w, y + h), (w, y + h)], lit, 0.7)
        t.line([(-w, y), (w, y)], lit, 0.6)
        x = -w + 0.6
        while x < w - 0.4:
            t.rect(x, y + 0.5, x + 0.55, y + h - 0.4, (255, 214, 140) if y > 40 else DARK)
            x += 1.15
    t.poly([(-3, 55.4), (-1.2, 58), (1.2, 58), (3, 55.4)], steel)
    t.line([(0, 58), (0, 65)], steel, 0.8)
    t.rect(-0.6, 64.4, 0.6, 65.6, (255, 60, 45))


def zizkov(at):
    ridge(at, 26, 1.9, (54, 45, 48), 6)
    t = Pen(at, 1.5, 4.3 / 216)
    c = (150, 138, 146)
    for x, top in ((-11, 134), (11, 134), (0, 160)):
        t.tower(x, 0, top, 6.4, c)
    for y in (66, 84, 100, 118):
        for x0, x1 in ((-19, -4), (4, 19), (-8, 8)):
            t.rect(x0, y - (3 if x0 == -8 else 0), x1, y + 9, mul(c, 1.12 if x0 == -8 else 0.85))
            t.line([(x0, y + 5), (x1, y + 5)], (255, 214, 150), 0.6)
    t.tower(0, 160, 190, 3.6, mul(c, 0.9))
    t.line([(0, 190), (0, 216)], c, 0.7)
    for x, y in ((0, 216), (0, 190), (-11, 136), (11, 136)):
        t.rect(x - 1.8, y - 1.8, x + 1.8, y + 1.8, (255, 55, 40))


def gothic_pair(at, el, k, stone, cap, gap, hill):
    """Two tall church towers with a gable between."""
    if hill:
        ridge(at, 22, hill, (54, 46, 49), 8)
    c = Pen(at, el, k)
    c.rect(-gap, 0, gap, 24, mul(stone, 0.75))
    c.poly([(-gap, 24), (0, 40), (gap, 24)], mul(stone, 0.85))
    c.poly([(-2.6, 24), (0, 30), (2.6, 24)], (240, 190, 110))
    for s in (-1, 1):
        x = s * gap
        c.tower(x, -40, 44, 8.5, stone)
        for y in (6, 20, 33):
            c.rect(x - 2.5, y, x - 0.5, y + 8, DARK)
            c.rect(x + 0.5, y, x + 2.5, y + 8, DARK)
            c.line([(x - 4.5, y - 2), (x + 4.5, y - 2)], mul(stone, 1.25), 0.5)
        for q in (-4, 4):
            c.spire(x + q, 44, 2.4, 8, stone)
        c.spire(x, 44, 8, 27, cap)
        c.line([(x, 70), (x, 75)], mul(cap, 1.3), 0.4)


def houses(lo, hi, wall, k, share, spires):
    """One row of tenements all the way round."""
    x = 0.0
    while x < 360:
        w = rng.uniform(1.3, 3.2) * k
        el = rng.uniform(lo, hi)
        c = mul(rng.choice([wall, mul(wall, 1.15), mul(wall, 0.85), (wall[0] + 5, wall[1], wall[2] - 4)]), 1)
        tile = mul(rng.choice([TILE, TILE, (112, 64, 50), SLATE]), wall[0] / 125.0)
        h = Pen(x, el, k)
        n = w / k
        rise = rng.uniform(0.42, 0.75)
        h.rect(0, BOT * 3 / k, n, 0, c)
        inset = rng.uniform(0.15, 0.45)
        h.poly([(-0.04, 0), (inset, rise), (n - inset, rise), (n + 0.04, 0)], tile)
        for q in (0.33, 0.66):
            h.line([(inset * q, rise * q), (n - inset * q, rise * q)], mul(tile, 0.8), 0.35)
        h.line([(-0.04, 0), (n + 0.04, 0)], mul(c, 1.5), 0.5)
        for _ in range(rng.randint(1, 4)):                     # chimneys
            q = rng.uniform(0.3, n - 0.4)
            h.rect(q, rise * 0.6, q + 0.09, rise + rng.uniform(0.12, 0.3), mul(tile, 0.75))
        q = 0.45
        while q < n - 0.5:                                     # dormers
            if rng.random() < 0.5:
                h.rect(q, rise * 0.25, q + 0.16, rise * 0.68, mul(c, 1.1))
                h.rect(q + 0.04, rise * 0.32, q + 0.12, rise * 0.6, rng.choice(WARM) if rng.random() < 0.15 else mul(c, 0.4))
            q += 0.42
        if rng.random() < 0.12:                                # aerial
            q = rng.uniform(0.4, n - 0.4)
            h.line([(q, rise), (q, rise + 0.45)], mul(c, 1.2), 0.35)
            h.line([(q - 0.12, rise + 0.38), (q + 0.12, rise + 0.38)], mul(c, 1.2), 0.35)
        h.windows(0.14, -4.2, n - 0.1, -0.12, 0.25, 0.42, 0.115, 0.24, mul(c, 0.55), WARM, share)
        if rng.random() < spires:
            q = rng.choice([0.28, n - 0.28])
            h.tower(q, 0, rise + 0.15, 0.42, mul(c, 1.1))
            h.poly([(q - 0.27, rise + 0.15), (q - 0.2, rise + 0.4), (q, rise + 0.95), (q + 0.2, rise + 0.4), (q + 0.27, rise + 0.15)], mul(COPPER, wall[0] / 210.0))
        x += w + (rng.uniform(0.2, 0.7) if rng.random() < 0.1 else 0)


castle(bearing(50.0909, 14.4005))
zizkov(bearing(50.0811, 14.4511))
gothic_pair(bearing(50.0645, 14.4178), 2.0, 2.9 / 75, FLOOD, (92, 80, 78), 9, 2.3)
houses(1.0, 2.2, (74, 58, 60), 0.62, 0.05, 0.05)
petrin(bearing(50.0835, 14.3951))
houses(0.3, 1.4, (56, 46, 52), 0.8, 0.07, 0.05)
gothic_pair(bearing(50.0716, 14.4045), 0.6, 6.0 / 75, (128, 104, 80), COPPER, 11, 0)
houses(-0.8, 0.4, (42, 37, 45), 1.0, 0.09, 0.04)
img.resize((W, CH // SS), Image.LANCZOS).save(OUT, optimize=True)
print(OUT, W, CH // SS, os.path.getsize(OUT))
