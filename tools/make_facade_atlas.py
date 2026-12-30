"""Pixel-art facade atlas for SSPŠ and the back wings (shaders/facade_px.gdshader).

The windows, sills, cornices, rustication and pilasters live in the texture,
not in the geometry: a facade is a flat wall with one cell per bay and storey.
Cells are 256 x 320 px; each is drawn in metres over its own bay size, about
64 px per metre. Glass is alpha 0: the shader paints it dark or, now and then,
lit.
    python tools/make_facade_atlas.py  ->  assets/textures/exterior/facade_atlas.png
"""
import math
import os
import random

from PIL import Image, ImageDraw

CW, CH = 256, 320
COLS, ROWS = 4, 4
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   "assets", "textures", "exterior", "facade_atlas.png")


def c8(r, g, b):
    return (int(r * 255), int(g * 255), int(b * 255))


YELLOW = c8(0.86, 0.75, 0.54)
OCHRE = c8(0.74, 0.6, 0.39)
CREAM = c8(0.93, 0.88, 0.74)
MANSARD = c8(0.47, 0.17, 0.17)
WHITE = c8(0.9, 0.9, 0.88)
WOOD = c8(0.24, 0.13, 0.09)
COURT = c8(0.8, 0.73, 0.6)
COURT_LIGHT = c8(0.87, 0.81, 0.69)
PLASTER = c8(0.67, 0.66, 0.64)
TRIM = c8(0.62, 0.6, 0.56)
GLASS = (0, 0, 0, 0)


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3])


class Cell:
    def __init__(self, img, col, row, wm, hm, seed):
        self.img = img
        self.ox, self.oy = col * CW, row * CH
        self.wm, self.hm = wm, hm
        self.d = ImageDraw.Draw(img)
        self.rng = random.Random(seed)

    def px(self, xm, ym):
        """Metres (x right, y up from the cell's bottom) to atlas pixels."""
        return (self.ox + xm / self.wm * CW, self.oy + CH - ym / self.hm * CH)

    def rect(self, x0, x1, y0, y1, col):
        a = self.px(x0, y1)
        b = self.px(x1, y0)
        self.d.rectangle([round(a[0]), round(a[1]), round(b[0]) - 1, round(b[1]) - 1], fill=col)

    def poly(self, pts, col):
        self.d.polygon([tuple(round(v) for v in self.px(x, y)) for x, y in pts], fill=col)

    def fill(self, col):
        self.rect(0, self.wm, 0, self.hm, col)

    def ledge(self, x0, x1, y0, y1, col):
        """A projecting band: lit top edge, shadow cast under it."""
        self.rect(x0, x1, y0 - 0.06, y0, shade(col, 0.55))
        self.rect(x0, x1, y0, y1, col)
        self.rect(x0, x1, y1 - 0.03, y1, shade(col, 1.12))

    def window(self, cx, y0, w, h, arched, frame, bars=False):
        a, b = cx - w / 2, cx + w / 2
        g = 0.2
        spring = y0 + h - w / 2
        if arched:
            self.rect(a - g, b + g, y0, spring, frame)
            self.d.pieslice(self._arc_box(cx, spring, w / 2 + g), 180, 360, fill=frame)
            self.rect(a, b, y0, spring, WHITE)
            self.d.pieslice(self._arc_box(cx, spring, w / 2), 180, 360, fill=WHITE)
        else:
            self.rect(a - g, b + g, y0, y0 + h + g, frame)
            self.rect(a, b, y0, y0 + h, WHITE)
        # Deep reveal: shadow along the top and left inside the frame.
        bar = y0 + h * 0.62
        top = y0 + h - 0.08
        for s in (-1, 1):
            x0 = min(cx + s * 0.05, cx + s * (w / 2 - 0.08))
            x1 = max(cx + s * 0.05, cx + s * (w / 2 - 0.08))
            self.rect(x0, x1, y0 + 0.08, bar - 0.04, GLASS)
            if arched:
                self.rect(x0, x1, bar + 0.04, spring, GLASS)
                r = w / 2 - 0.08
                box = self._arc_box(cx, spring, r)
                self.d.pieslice(box, 270 if s > 0 else 180, 360 if s > 0 else 270, fill=GLASS)
                # mullion and transom back over the glass
                self.rect(cx - 0.05, cx + 0.05, spring, spring + r, WHITE)
            else:
                self.rect(x0, x1, bar + 0.04, top, GLASS)
        if bars:
            for k in range(6):
                bx = a + w * k / 5
                self.rect(bx - 0.025, bx + 0.025, y0, y0 + h, (20, 20, 22, 255))
        # Sill with its shadow.
        self.ledge(a - 0.28, b + 0.28, y0 - 0.16, y0, frame)

    def _arc_box(self, cx, cy, r):
        p0 = self.px(cx - r, cy + r)
        p1 = self.px(cx + r, cy - r)
        return [round(p0[0]), round(p0[1]), round(p1[0]), round(p1[1])]

    def grime(self, amount=1.0):
        """Noise, damp at the foot, a few drips; then a coarse palette."""
        px = self.img.load()
        for y in range(CH):
            fy = y / CH
            for x in range(CW):
                r, g, b, a = px[self.ox + x, self.oy + y]
                if a == 0:
                    continue
                k = 1.0 + self.rng.uniform(-0.045, 0.045) * amount
                k -= 0.08 * max(0.0, fy - 0.82) / 0.18 * amount
                px[self.ox + x, self.oy + y] = (
                    min(255, int(r * k)) & 0xF8, min(255, int(g * k)) & 0xF8, min(255, int(b * k)) & 0xF8, 255)
        for _ in range(int(5 * amount)):
            x = self.rng.randrange(CW)
            y0 = self.rng.randrange(CH // 2)
            for y in range(y0, min(CH, y0 + self.rng.randint(20, 80))):
                r, g, b, a = px[self.ox + x, self.oy + y]
                if a:
                    px[self.ox + x, self.oy + y] = (int(r * 0.9) & 0xF8, int(g * 0.9) & 0xF8, int(b * 0.9) & 0xF8, 255)


def rustication(c, col, top):
    c.rect(0, c.wm, 0, 0.7, shade(col, 0.72))
    y = 0.75
    while y < top:
        c.rect(0, c.wm, y, y + 0.42, shade(col, 1.08))
        c.rect(0, c.wm, y - 0.04, y, shade(col, 0.7))
        y += 0.5


def wedges(c, cx, cy):
    for k in range(5):
        ang = math.pi * (0.18 + 0.16 * k)
        dx, dy = math.cos(ang), math.sin(ang)
        sx, sy = -dy * 0.13, dx * 0.13
        o = (cx, cy)
        pts = [(o[0] + dx * 0.95 - sx, o[1] + dy * 0.95 - sy), (o[0] + dx * 1.5 - sx * 1.5, o[1] + dy * 1.5 - sy * 1.5),
               (o[0] + dx * 1.5 + sx * 1.5, o[1] + dy * 1.5 + sy * 1.5), (o[0] + dx * 0.95 + sx, o[1] + dy * 0.95 + sy)]
        c.poly(pts, shade(OCHRE, 1.25 if k == 2 else 1.15))


def seams(c):
    c.fill(MANSARD)
    x = 0.3
    while x < c.wm:
        c.rect(x, x + 0.06, 0, c.hm, shade(MANSARD, 1.25))
        c.rect(x + 0.06, x + 0.1, 0, c.hm, shade(MANSARD, 0.8))
        x += 0.7


def pilasters(c, col):
    for x0, x1 in ((0, 0.22), (c.wm - 0.22, c.wm)):
        c.rect(x0, x1, 0, c.hm, col)
    c.rect(0.22, 0.25, 0, c.hm, shade(col, 0.6))
    c.rect(c.wm - 0.25, c.wm - 0.22, 0, c.hm, shade(col, 0.6))


def main():
    img = Image.new("RGBA", (CW * COLS, CH * ROWS), (0, 0, 0, 255))
    cells = []

    def cell(col, row, wm, hm):
        c = Cell(img, col, row, wm, hm, col * 31 + row * 7)
        cells.append(c)
        return c

    # Row 0: the SSPŠ street front.
    c = cell(0, 0, 4.6, 4.7)        # ground floor, arched window
    c.fill(OCHRE)
    rustication(c, OCHRE, 4.5)
    wedges(c, 2.3, 1.45 + 2.3 - 0.725)
    c.window(2.3, 1.45, 1.45, 2.3, True, CREAM)
    c = cell(1, 0, 4.6, 4.3)        # 1st floor
    c.fill(YELLOW)
    c.rect(1.58, 3.02, 0.32, 0.8, shade(CREAM, 0.92))
    c.window(2.3, 1.05, 1.45, 2.2, False, CREAM)
    c.ledge(1.25, 3.35, 3.7, 3.88, CREAM)
    c = cell(2, 0, 4.6, 4.2)        # 2nd floor
    c.fill(YELLOW)
    c.rect(1.58, 3.02, 0.0, 0.5, shade(CREAM, 0.92))
    c.d.ellipse(c._arc_box(2.3, 0.22, 0.2), fill=CREAM)
    c.window(2.3, 0.8, 1.45, 2.2, False, CREAM)
    for x in (1.1, 3.26):
        c.rect(x, x + 0.22, 3.6, 4.05, CREAM)
        c.rect(x, x + 0.22, 3.55, 3.6, shade(CREAM, 0.6))
    c = cell(3, 0, 4.6, 3.9)        # mansard dormer
    seams(c)
    c.window(2.3, 0.75, 1.5, 2.5, True, CREAM)

    # Row 1: door, the middle block, its attic.
    c = cell(0, 1, 4.6, 4.7)
    c.fill(OCHRE)
    rustication(c, OCHRE, 4.5)
    w = 2.5
    c.rect(2.3 - w / 2 - 0.35, 2.3 + w / 2 + 0.35, 0, 2.5, CREAM)
    c.d.pieslice(c._arc_box(2.3, 2.5, w / 2 + 0.35), 180, 360, fill=CREAM)
    c.rect(2.3 - w / 2, 2.3 + w / 2, 0, 2.5, WOOD)
    c.d.pieslice(c._arc_box(2.3, 2.5, w / 2), 180, 360, fill=shade(WOOD, 0.8))
    for s in (-1, 1):
        for py in (0.35, 1.45):
            px = 2.3 + s * w * 0.25
            c.rect(px - w * 0.17, px + w * 0.17, py, py + 0.9, shade(WOOD, 1.35))
            c.rect(px - w * 0.17, px + w * 0.17, py + 0.86, py + 0.9, shade(WOOD, 0.6))
    c.rect(2.28, 2.32, 0.05, 2.5, shade(WOOD, 0.5))
    c.rect(2.3 - w / 2, 2.3 + w / 2, 2.45, 2.6, shade(WOOD, 1.4))
    c = cell(1, 1, 4.6, 4.3)        # middle block, 1st floor: pilasters, curved cornice
    c.fill(YELLOW)
    pilasters(c, CREAM)
    c.rect(1.58, 3.02, 0.32, 0.8, shade(CREAM, 0.92))
    c.window(2.3, 1.05, 1.45, 2.2, False, CREAM)
    c.d.pieslice(c._arc_box(2.3, 3.75, 1.05), 180, 360, fill=CREAM)
    c.rect(1.25, 3.35, 3.69, 3.75, shade(CREAM, 0.55))
    c = cell(2, 1, 4.6, 4.2)
    c.fill(YELLOW)
    pilasters(c, CREAM)
    c.rect(1.58, 3.02, 0.0, 0.5, shade(CREAM, 0.92))
    c.d.ellipse(c._arc_box(2.3, 0.22, 0.2), fill=CREAM)
    c.window(2.3, 0.8, 1.45, 2.2, False, CREAM)
    c = cell(3, 1, 4.6, 3.9)        # middle block attic
    c.fill(YELLOW)
    c.window(2.3, 1.0, 1.35, 2.1, False, CREAM)

    # Row 2: the wing.
    for col, blind in ((0, False), (1, True)):
        c = cell(col, 2, 3.0, 4.65)
        c.fill(OCHRE)
        c.rect(0, c.wm, 0, 0.7, shade(OCHRE, 0.72))
        for x0, x1 in ((0, 0.18), (c.wm - 0.18, c.wm)):
            c.rect(x0, x1, 0.7, 4.3, shade(OCHRE, 0.88))
        c.ledge(0, c.wm, 4.1, 4.4, shade(OCHRE, 1.18))
        if blind:
            c.rect(0.78, 2.22, 1.5, 3.7, shade(OCHRE, 1.25))
            c.rect(0.9, 2.1, 1.62, 3.58, shade(OCHRE, 0.96))
        else:
            c.window(1.5, 1.5, 1.2, 2.2, False, CREAM)
    c = cell(2, 2, 3.0, 4.4)        # wing, blind panel upstairs
    c.fill(YELLOW)
    c.rect(0.78, 2.22, 0.95, 3.15, shade(YELLOW, 1.15))
    c.rect(0.9, 2.1, 1.07, 3.03, shade(YELLOW, 0.96))
    c = cell(3, 2, 4.6, 3.9)        # mansard, no dormer
    seams(c)

    # Row 3: back wings, the court side, the wing's upper floors.
    for col, bars in ((0, False), (1, True)):
        c = cell(col, 3, 2.5, 3.7)
        c.fill(PLASTER)
        for _ in range(5):
            x = c.rng.uniform(0, 2.0)
            y = c.rng.uniform(0.2, 3.0)
            c.rect(x, x + c.rng.uniform(0.4, 1.2), y, y + c.rng.uniform(0.3, 0.9), shade(PLASTER, c.rng.uniform(0.86, 0.96)))
        c.window(1.25, 1.15, 1.1, 1.75, False, TRIM, bars=bars)
    c = cell(2, 3, 2.9, 4.37)       # SSPŠ court side
    c.fill(COURT)
    for x0, x1 in ((0, 0.24), (c.wm - 0.24, c.wm)):
        c.rect(x0, x1, 0, c.hm, COURT_LIGHT)
    c.rect(0.85, 2.05, 0.15, 0.85, shade(COURT, 0.93))
    c.window(1.45, 1.2, 1.3, 2.15, False, COURT_LIGHT)
    c = cell(3, 3, 3.0, 4.4)        # wing, upper floors
    c.fill(YELLOW)
    c.window(1.5, 0.95, 1.2, 2.2, False, CREAM)

    for c in cells:
        c.grime()
    img.save(OUT)
    print("wrote", OUT, img.size)


if __name__ == "__main__":
    main()
