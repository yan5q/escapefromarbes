"""Generates the pixel-art UI kit: a 5x7 bitmap font (BMFont .fnt + .png,
outlined, with Czech diacritics) and the HUD / menu / loading sprites.

Run with any Python that has Pillow:  python tools/gen_pixel_ui.py
Everything is drawn at native pixel size; Godot scales it by whole numbers
with nearest filtering.
"""
import os
import random
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ui", "pixel")
os.makedirs(OUT, exist_ok=True)

# --- Font -----------------------------------------------------------------
# 7 cap rows; "," ";" use an 8th (descender) row. Two rows above for accents.
G = {
    "A": ".###.|#...#|#...#|#####|#...#|#...#|#...#",
    "B": "####.|#...#|#...#|####.|#...#|#...#|####.",
    "C": ".###.|#...#|#....|#....|#....|#...#|.###.",
    "D": "####.|#...#|#...#|#...#|#...#|#...#|####.",
    "E": "#####|#....|#....|####.|#....|#....|#####",
    "F": "#####|#....|#....|####.|#....|#....|#....",
    "G": ".###.|#...#|#....|#.###|#...#|#...#|.####",
    "H": "#...#|#...#|#...#|#####|#...#|#...#|#...#",
    "I": "###|.#.|.#.|.#.|.#.|.#.|###",
    "J": "..###|...#.|...#.|...#.|#..#.|#..#.|.##..",
    "K": "#...#|#..#.|#.#..|##...|#.#..|#..#.|#...#",
    "L": "#....|#....|#....|#....|#....|#....|#####",
    "M": "#...#|##.##|#.#.#|#.#.#|#...#|#...#|#...#",
    "N": "#...#|##..#|#.#.#|#..##|#...#|#...#|#...#",
    "O": ".###.|#...#|#...#|#...#|#...#|#...#|.###.",
    "P": "####.|#...#|#...#|####.|#....|#....|#....",
    "Q": ".###.|#...#|#...#|#...#|#.#.#|#..#.|.##.#",
    "R": "####.|#...#|#...#|####.|#.#..|#..#.|#...#",
    "S": ".####|#....|#....|.###.|....#|....#|####.",
    "T": "#####|..#..|..#..|..#..|..#..|..#..|..#..",
    "U": "#...#|#...#|#...#|#...#|#...#|#...#|.###.",
    "V": "#...#|#...#|#...#|#...#|#...#|.#.#.|..#..",
    "W": "#...#|#...#|#...#|#.#.#|#.#.#|##.##|#...#",
    "X": "#...#|#...#|.#.#.|..#..|.#.#.|#...#|#...#",
    "Y": "#...#|#...#|.#.#.|..#..|..#..|..#..|..#..",
    "Z": "#####|....#|...#.|..#..|.#...|#....|#####",
    "0": ".###.|#...#|#..##|#.#.#|##..#|#...#|.###.",
    "1": ".#.|##.|.#.|.#.|.#.|.#.|###",
    "2": ".###.|#...#|....#|...#.|..#..|.#...|#####",
    "3": "####.|....#|....#|.###.|....#|....#|####.",
    "4": "...#.|..##.|.#.#.|#..#.|#####|...#.|...#.",
    "5": "#####|#....|####.|....#|....#|#...#|.###.",
    "6": ".###.|#....|#....|####.|#...#|#...#|.###.",
    "7": "#####|....#|...#.|..#..|..#..|..#..|..#..",
    "8": ".###.|#...#|#...#|.###.|#...#|#...#|.###.",
    "9": ".###.|#...#|#...#|.####|....#|....#|.###.",
    ".": ".|.|.|.|.|.|#",
    ",": ".|.|.|.|.|.|#|#",
    ":": ".|.|#|.|.|#|.",
    ";": ".|.|#|.|.|#|#|#",
    "!": "#|#|#|#|#|.|#",
    "?": ".###.|#...#|....#|...#.|..#..|.....|..#..",
    "'": "#|#|.|.|.|.|.",
    "\"": "#.#|#.#|...|...|...|...|...",
    "-": "...|...|...|###|...|...|...",
    "\u2013": "...|...|...|###|...|...|...",
    "\u2014": ".....|.....|.....|#####|.....|.....|.....",
    "/": "....#|...#.|...#.|..#..|.#...|.#...|#....",
    "(": ".#|#.|#.|#.|#.|#.|.#",
    ")": "#.|.#|.#|.#|.#|.#|#.",
    "[": "##|#.|#.|#.|#.|#.|##",
    "]": "##|.#|.#|.#|.#|.#|##",
    "%": "##..#|##..#|...#.|..#..|.#...|#..##|#..##",
    "+": ".....|..#..|..#..|#####|..#..|..#..|.....",
    "=": "....|....|####|....|####|....|....",
    "\u00b7": ".|.|.|#|.|.|.",
    ">": "...|#..|.#.|..#|.#.|#..|...",
    "<": "...|..#|.#.|#..|.#.|..#|...",
    "\u203a": "...|#..|.#.|..#|.#.|#..|...",
    "_": ".....|.....|.....|.....|.....|.....|#####",
    "#": ".....|.#.#.|#####|.#.#.|#####|.#.#.|.....",
    "&": ".##..|#..#.|#.#..|.#...|#.#.#|#..#.|.##.#",
    "*": ".....|#.#.#|.###.|#####|.###.|#.#.#|.....",
    "\u2026": ".....|.....|.....|.....|.....|.....|#.#.#",
    "\u25ba": "#...|##..|###.|####|###.|##..|#...",
    "\u2190": ".....|..#..|.#...|#####|.#...|..#..|.....",
    "\u2192": ".....|..#..|...#.|#####|...#.|..#..|.....",
    "@": ".###.|#...#|#.###|#.#.#|#.###|#....|.###.",
    "\u00b0": "##|##|..|..|..|..|..",
}
ACUTE = ["..#", ".#."]
CARON = ["#.#", ".#."]
RING = ["##", "##"]
ACC = {
    "\u00c1": ("A", ACUTE), "\u00c9": ("E", ACUTE), "\u00cd": ("I", ACUTE),
    "\u00d3": ("O", ACUTE), "\u00da": ("U", ACUTE), "\u00dd": ("Y", ACUTE),
    "\u010c": ("C", CARON), "\u010e": ("D", CARON), "\u011a": ("E", CARON),
    "\u0147": ("N", CARON), "\u0158": ("R", CARON), "\u0160": ("S", CARON),
    "\u0164": ("T", CARON), "\u017d": ("Z", CARON), "\u016e": ("U", RING),
}


def glyph_rows(ch):
    """10 rows (2 accent, 7 cap, 1 descender) of '#'/'.' strings."""
    acc = None
    if ch in ACC:
        ch, acc = ACC[ch]
    rows = G[ch].split("|")
    w = len(rows[0])
    rows = rows + ["." * w] * (8 - len(rows))
    top = ["." * w, "." * w]
    if acc:
        aw = len(acc[0])
        pad = (w - aw) // 2
        top = ["." * pad + r + "." * (w - aw - pad) for r in acc]
    return top + rows


def glyph_mask(ch):
    rows = glyph_rows(ch)
    return [[c == "#" for c in r] for r in rows]


CHARS = list(G.keys()) + list(ACC.keys())
LOWER = {c.lower(): c for c in CHARS if c.lower() != c}


def build_font():
    cells = []
    for ch in CHARS:
        m = glyph_mask(ch)
        w, h = len(m[0]), len(m)
        im = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
        px = im.load()
        # 1 px dark outline (8-neighbourhood) under white glyph.
        for y in range(h):
            for x in range(w):
                if m[y][x]:
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            px[x + 1 + dx, y + 1 + dy] = (10, 9, 12, 255)
        for y in range(h):
            for x in range(w):
                if m[y][x]:
                    px[x + 1, y + 1] = (255, 255, 255, 255)
        cells.append((ch, im, w))
    # Pack into rows.
    W = 256
    x = y = 0
    row_h = 0
    places = []
    for ch, im, w in cells:
        if x + im.width > W:
            x = 0
            y += row_h + 1
            row_h = 0
        places.append((ch, x, y, im, w))
        x += im.width + 1
        row_h = max(row_h, im.height)
    H = y + row_h + 1
    H = 1 << (H - 1).bit_length()
    sheet = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    lines = []
    def char_line(code, x, y, im, w):
        return ("char id=%d x=%d y=%d width=%d height=%d xoffset=-1 yoffset=-1 "
                "xadvance=%d page=0 chnl=15" % (code, x, y, im.width, im.height, w + 1))
    for ch, x, y, im, w in places:
        sheet.paste(im, (x, y))
        lines.append(char_line(ord(ch), x, y, im, w))
        lo = ch.lower()
        if lo != ch:
            lines.append(char_line(ord(lo), x, y, im, w))
    lines.append("char id=32 x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance=4 page=0 chnl=15")
    lines.append("char id=160 x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance=4 page=0 chnl=15")
    sheet.save(os.path.join(OUT, "arbes_pixel.png"))
    hdr = [
        'info face="ArbesPixel" size=10 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
        "common lineHeight=12 base=9 scaleW=%d scaleH=%d pages=1 packed=0" % (W, H),
        'page id=0 file="arbes_pixel.png"',
        "chars count=%d" % len(lines),
    ]
    with open(os.path.join(OUT, "arbes_pixel.fnt"), "w", encoding="utf-8") as f:
        f.write("\n".join(hdr + lines) + "\n")


def text_width(s):
    w = 0
    for ch in s:
        if ch == " ":
            w += 4
            continue
        c = ch.upper() if ch.upper() in G or ch.upper() in ACC else ch
        if c not in G and c not in ACC:
            continue
        w += len(glyph_mask(c)[0]) + 1
    return max(w - 1, 0)


def draw_text(im, x, y, s, col, outline=None):
    """Draws pixel text with its cap top at y (accents go above)."""
    px = im.load()
    for ch in s:
        if ch == " ":
            x += 4
            continue
        c = ch.upper()
        if c not in G and c not in ACC:
            continue
        m = glyph_mask(c)
        for gy, row in enumerate(m):
            for gx, on in enumerate(row):
                if on:
                    X, Y = x + gx, y + gy - 2
                    if outline:
                        for dy in (-1, 0, 1):
                            for dx in (-1, 0, 1):
                                if 0 <= X + dx < im.width and 0 <= Y + dy < im.height and px[X + dx, Y + dy][3] == 0:
                                    px[X + dx, Y + dy] = outline
                    if 0 <= X < im.width and 0 <= Y < im.height:
                        px[X, Y] = col
        x += len(m[0]) + 1
    return x


# --- Sprites ----------------------------------------------------------------
INK = (10, 9, 12, 255)


def save_x(im, name, k):
    """Saves a nine-slice / HUD sprite pre-scaled by k (Godot can't scale borders)."""
    im.resize((im.width * k, im.height * k), Image.NEAREST).save(os.path.join(OUT, name))


def disc(size, r_out, ring_col, fill_col, hi_col, lo_col, ring=2):
    """Lucid-Blocks style round slot: dark outline, coloured ring, soft fill."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    c = (size - 1) / 2.0
    for y in range(size):
        for x in range(size):
            d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5
            if d <= r_out:
                if d > r_out - 1.15:
                    px[x, y] = INK
                elif d > r_out - 1.15 - ring:
                    # Lit from the top-left.
                    t = ((x - c) + (y - c)) / (2 * c)
                    px[x, y] = hi_col if t < -0.15 else (lo_col if t > 0.25 else ring_col)
                else:
                    px[x, y] = fill_col
    return im


def build_slots():
    save_x(disc(30, 14.45, (58, 54, 50, 255), (14, 13, 16, 190), (84, 80, 74, 255), (30, 28, 28, 255)),
        "slot.png", 2)
    save_x(disc(30, 14.45, (226, 168, 92, 255), (40, 30, 22, 215), (255, 222, 156, 255), (150, 96, 46, 255)),
        "slot_sel.png", 2)


def panel(path, fill, edge_hi, edge_lo):
    """12x12 nine-slice (margins 4): ink outline with cut corners, bevel, fill."""
    im = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    px = im.load()
    for y in range(12):
        for x in range(12):
            corner = (x in (0, 11)) and (y in (0, 11))
            if corner:
                continue
            if x in (0, 11) or y in (0, 11):
                px[x, y] = INK
            elif y == 1 or x == 1:
                px[x, y] = edge_hi
            elif y == 10 or x == 10:
                px[x, y] = edge_lo
            else:
                px[x, y] = fill
    save_x(im, path, 2)


def build_board():
    """Lobby letter-board: aluminium frame (9-slice, margins 6) + felt groove tile."""
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    alu = [(30, 30, 32, 255), (196, 196, 190, 255), (150, 150, 146, 255),
           (110, 110, 108, 255), (70, 70, 70, 255), (18, 17, 20, 255)]
    for y in range(16):
        for x in range(16):
            ring = min(x, y, 15 - x, 15 - y)
            if ring < 5:
                c = alu[ring]
                # Bottom/right edges darker.
                if (15 - x) == ring or (15 - y) == ring:
                    c = tuple(int(v * 0.72) for v in c[:3]) + (255,)
                px[x, y] = c
            else:
                px[x, y] = (24, 22, 26, 255)
    px[0, 0] = px[15, 0] = px[0, 15] = px[15, 15] = (0, 0, 0, 0)
    save_x(im, "board_frame.png", 3)
    t = Image.new("RGBA", (32, 6), (0, 0, 0, 255))
    tp = t.load()
    rnd = random.Random(4)
    for x in range(32):
        for y in range(6):
            n = rnd.randint(-3, 3)
            if y == 4:
                c = (40 + n, 38 + n, 44 + n)
            elif y == 5:
                c = (9, 8, 11)
            else:
                c = (24 + n, 22 + n, 27 + n)
            tp[x, y] = c + (255,)
    save_x(t, "board_felt.png", 3)


def build_card():
    """Time-clock punch card (docházka), 150x92."""
    W, H = 150, 92
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    paper = (222, 211, 176, 255)
    d.rectangle([0, 0, W - 1, H - 1], fill=paper)
    rnd = random.Random(9)
    px = im.load()
    for _ in range(900):
        x, y = rnd.randrange(W), rnd.randrange(H)
        r, g, b, a = px[x, y]
        k = rnd.choice((-10, -6, 6))
        px[x, y] = (r + k, g + k, b + k, 255)
    # Corner cut + outline.
    for i in range(5):
        for j in range(5 - i):
            px[W - 1 - j, i] = (0, 0, 0, 0)
    red = (168, 54, 44, 255)
    ink = (58, 46, 40, 255)
    blue = (64, 58, 120, 255)
    d.rectangle([4, 4, W - 6, 15], fill=(186, 74, 58, 255))
    draw_text(im, 7, 7, "ARBES S.R.O. \u00b7 DOCH\u00c1ZKA", (250, 236, 210, 255))
    draw_text(im, 6, 20, "JM\u00c9NO:", ink)
    d.line([38, 27, 96, 27], fill=ink)
    draw_text(im, 40, 20, "VY", blue)
    draw_text(im, 100, 20, "12/", ink)
    draw_text(im, 118, 20, "2026", blue)
    # Table.
    top = 32
    cols = [4, 30, 82, W - 6]
    d.rectangle([cols[0], top, cols[-1], H - 5], outline=red)
    for cx in cols[1:-1]:
        d.line([cx, top, cx, H - 5], fill=red)
    d.line([cols[0], top + 10, cols[-1], top + 10], fill=red)
    draw_text(im, 8, top + 2, "DEN", red)
    draw_text(im, 35, top + 2, "P\u0158\u00cdCHOD", red)
    draw_text(im, 88, top + 2, "ODCHOD", red)
    rows = [("21", "07:58", "18:12"), ("22", "08:03", "19:40"), ("23", "07:51", "23:17"), ("24", "", "")]
    for i, (day, a, b) in enumerate(rows):
        y = top + 13 + i * 11
        d.line([cols[0], y + 9, cols[-1], y + 9], fill=(196, 150, 128, 255))
        draw_text(im, 10, y + 1, day, ink)
        if a:
            draw_text(im, 40, y + 1, a, blue)
            draw_text(im, 94, y + 1, b, blue)
    im.save(os.path.join(OUT, "punch_card.png"))
    # Row 24 y (cap top) for the in-game stamp.
    with open(os.path.join(OUT, "punch_card.txt"), "w") as f:
        f.write("stamp_row_y=%d\nstamp_x=40\n" % (top + 13 + 3 * 11 + 1))


def build_clock_machine():
    """Wall time-clock (píchačky) 180x80; card slot along the bottom."""
    import math
    W, H = 180, 80
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, W - 1, H - 1], fill=INK)
    d.rectangle([1, 1, W - 2, H - 2], fill=(92, 84, 70, 255))
    d.rectangle([1, 1, W - 2, 2], fill=(140, 130, 108, 255))
    d.rectangle([1, H - 4, W - 2, H - 2], fill=(52, 46, 38, 255))
    rnd = random.Random(3)
    px = im.load()
    for _ in range(500):
        x, y = rnd.randrange(2, W - 2), rnd.randrange(3, H - 4)
        r, g, b, a = px[x, y]
        k = rnd.choice((-6, 5))
        px[x, y] = (r + k, g + k, b + k, 255)
    for sx, sy in ((5, 5), (W - 6, 5), (5, H - 8), (W - 6, H - 8)):
        d.point([sx, sy], fill=(180, 172, 150, 255))
        d.point([sx + 1, sy + 1], fill=(40, 36, 30, 255))
    cx, cy, r = 38, 34, 25
    d.ellipse([cx - r - 2, cy - r - 2, cx + r + 2, cy + r + 2], fill=INK)
    d.ellipse([cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1], fill=(170, 160, 128, 255))
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(226, 220, 200, 255))
    for k in range(12):
        a = k / 12 * math.tau
        x0, y0 = cx + math.sin(a) * (r - 3), cy - math.cos(a) * (r - 3)
        d.point([round(x0), round(y0)], fill=INK)
        if k % 3 == 0:
            d.point([round(cx + math.sin(a) * (r - 4)), round(cy - math.cos(a) * (r - 4))], fill=INK)
    ah = (4 + 47 / 60) / 12 * math.tau
    am = 47 / 60 * math.tau
    d.line([cx, cy, cx + math.sin(ah) * 12, cy - math.cos(ah) * 12], fill=INK, width=2)
    d.line([cx, cy, cx + math.sin(am) * 19, cy - math.cos(am) * 19], fill=INK, width=1)
    d.point([cx, cy], fill=(180, 40, 30, 255))
    d.rectangle([80, 10, 170, 24], fill=INK)
    d.rectangle([81, 11, 169, 23], fill=(170, 160, 128, 255))
    tw = text_width("CHRONOS")
    draw_text(im, 125 - tw // 2, 14, "CHRONOS", (40, 34, 28, 255))
    d.rectangle([80, 30, 170, 50], fill=INK)
    d.rectangle([81, 31, 169, 49], fill=(20, 26, 20, 255))
    # Red "stamp" lever.
    d.rectangle([150, 54, 166, 60], fill=INK)
    d.rectangle([151, 55, 165, 59], fill=(160, 40, 32, 255))
    # Card slot.
    d.rectangle([10, H - 13, W - 11, H - 7], fill=INK)
    d.rectangle([11, H - 12, W - 12, H - 10], fill=(16, 14, 12, 255))
    im.save(os.path.join(OUT, "time_clock.png"))


def build_tag():
    panel("panel.png", (14, 13, 16, 205), (70, 66, 60, 255), (30, 28, 30, 255))
    panel("panel_warm.png", (34, 26, 20, 225), (226, 168, 92, 255), (120, 78, 40, 255))
    panel("keycap.png", (52, 48, 46, 235), (128, 120, 108, 255), (18, 16, 18, 255))


if __name__ == "__main__":
    build_font()
    build_slots()
    build_tag()
    build_board()
    build_card()
    build_clock_machine()
    print("ok", OUT)


def build_logo():
    """Pixel logo: 'ESCAPE FROM' over a chunky 'ARBES' (font pixels 4x4),
    Arbes' face (from the original logo) as the bust on the left."""
    src = Image.open(os.path.join(ROOT, "assets", "ui", "logo_escape_from_arbes.png")).convert("RGBA")
    face = src.crop((50, 330, 400, 770))
    fh = 46
    fw = round(face.width * fh / face.height)
    face = face.resize((fw, fh), Image.LANCZOS)
    fp = face.load()
    big = 4
    arbes_w = text_width("ARBES") * big
    W = fw + 6 + arbes_w + 4
    H = 12 + 7 * big + 8
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    # Face: two-tone cream / ink.
    for y in range(fh):
        for x in range(fw):
            r, g, b, a = fp[x, y]
            if a > 100:
                px[x, H - fh - 2 + y] = INK if (r + g + b) / 3 < 110 else (226, 218, 196, 255)
            elif a > 30:
                px[x, H - fh - 2 + y] = INK
    x0 = fw + 6
    # "ESCAPE FROM" in red, small.
    draw_text(im, x0, 3, "ESCAPE FROM", (200, 66, 52, 255), outline=INK)
    # ARBES: each font pixel becomes a big x big block with a 1 px ink rim
    # and a lit top edge.
    tmp = Image.new("RGBA", (text_width("ARBES") + 2, 12), (0, 0, 0, 0))
    draw_text(tmp, 1, 2, "ARBES", (255, 255, 255, 255))
    tp = tmp.load()
    y0 = 13
    cream, lit, shade = (236, 228, 206, 255), (255, 250, 236, 255), (176, 164, 138, 255)
    for ty in range(tmp.height):
        for tx in range(tmp.width):
            if tp[tx, ty][3] == 0:
                continue
            for by in range(big):
                for bx in range(big):
                    X, Y = x0 + (tx - 1) * big + bx, y0 + (ty - 2) * big + by
                    if 0 <= X < W and 0 <= Y < H:
                        c = cream
                        if by == 0:
                            c = lit
                        elif by == big - 1:
                            c = shade
                        px[X, Y] = c
    # Ink outline + drop shadow around everything.
    out = Image.new("RGBA", (W + 3, H + 3), (0, 0, 0, 0))
    op = out.load()
    for y in range(H):
        for x in range(W):
            if px[x, y][3] > 0:
                for dx, dy in ((2, 2), (3, 3), (2, 3), (3, 2)):
                    op[x + dx, y + dy] = (0, 0, 0, 150)
    for y in range(H):
        for x in range(W):
            if px[x, y][3] > 0:
                for dx in (0, 1, 2):
                    for dy in (0, 1, 2):
                        if op[x + dx, y + dy][3] < 255:
                            op[x + dx, y + dy] = INK
    for y in range(H):
        for x in range(W):
            if px[x, y][3] > 0:
                op[x + 1, y + 1] = px[x, y]
    out.save(os.path.join(OUT, "logo_pixel.png"))


build_logo()
