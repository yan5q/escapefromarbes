"""Bake PS1-style head textures for the low-poly NPC heads.

Output: assets/characters/looks/<id>_head.png (256x128)
  left  128x128 = front, planar projection of the photo (face)
  right 128x128 = sides/back, cylindrical (skin, ears, hair)

Head units ("D"): 1 D = eye line -> chin. Eye centre is (0, 0).
Front square covers x in [-1.3, 1.3], y in [-1.6, 1.0]  (y up).
Must match scripts/character_look.gd (FRONT_* / profile constants).

Needs Pillow:  python3 -m venv .venv && .venv/bin/pip install pillow
Run from the project root:  .venv/bin/python tools/make_head_textures.py
"""
import math
import os
import random
from PIL import Image, ImageEnhance, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PHOTOS = os.path.join(ROOT, "assets/characters/photos")
OUT = os.path.join(ROOT, "assets/characters/looks")
FRONT_X = 1.3
FRONT_TOP = 1.0
FRONT_BOTTOM = -1.6
N = 128

CHARACTERS = {
    "petr": {
        "photo": "petr_front.png",
        "eyes": [(495, 385), (605, 388)],
        "chin_y": 572,
        "hair": (78, 56, 40),
        "hair_side_y": 0.1,    # hairline height on the sides (under the cap)
        "hair_back_y": -0.55,  # hairline at the nape
        "neck_from": -1.1,
    },
    "patrik": {
        "photo": "patrik_front.png",
        "eyes": [(424, 475), (735, 490)],
        "chin_y": 1040,
        "brightness": 0.92,
        "jaw": (-0.07, 0.56, 0.8),   # centre x, half width, depth: beyond it is hair and shadow
        "wb": (0.97, 0.97, 1.05),   # warm stage light
        "color": 0.95,
        "hair": (112, 80, 46),
        "hair_side_y": -0.25,
        "hair_back_y": -1.0,
        "neck_from": -1.08,
    },
    "mario": {
        "photo": "mario_front.png",
        "eyes": [(1300, 1695), (1505, 1696)],
        "chin_y": 2062,
        "hair": (58, 42, 30),
        "hair_side_y": 0.05,
        "hair_back_y": -0.75,
        "neck_from": -1.1,
        "brightness": 1.95,
        "wb": (0.96, 1.1, 1.42),   # backlit night shot under sodium lamps: cool it down
        "color": 0.8,
    },
    "mr_t": {
        "photo": "mr_t_front.png",
        "head_oval": (0.66, 1.12, -0.17),   # red backdrop round him: keep the head only
        "wb": (0.96, 1.0, 0.95),   # less pink
        "brightness": 0.96,
        "color": 1.2,
        "eyes": [(102, 196), (190, 197)],
        "chin_y": 352,
        "hair": (40, 32, 28),
        "hair_side_y": 0.2,
        "hair_back_y": -0.55,
        "neck_from": -1.1,
    },
    "honza": {
        "photo": "honza_front.png",
        "eyes": [(510, 652), (915, 594)],
        "chin_y": 1425,
        "head_oval": (0.6, 1.2, -0.1),
        "jaw": (-0.12, 0.47, 0.82),
        "skin": (198, 138, 116),   # the cheeks are half rim light
        "wb": (0.9, 1.02, 1.02),
        "color": 0.95,
        "hair": (104, 80, 48),
        "hair_side_y": 0.05,
        "hair_back_y": -0.7,
        "neck_from": -1.06,
    },
    "martin": {   # from his photo (paint_martin was the stand-in)
        "photo": "martin_front.png",
        "eyes": [(130, 143), (226, 141)],
        "chin_y": 305,
        "jaw": (-0.08, 0.46, 0.8),   # his shirt collar sits close under the jaw
        "color": 0.95,
        "skin": (214, 162, 144),
        "hair": (104, 68, 46),
        "hair_side_y": 0.12,
        "hair_back_y": -0.62,
        "neck_from": -1.12,
    },
    "it_admin": {   # Pickle, from his photo (paint_pickle was the stand-in)
        "photo": "pickle_front.png",
        "eyes": [(365, 487), (600, 482)],
        "chin_y": 905,
        "jaw": (0.0, 0.7, 0.8),   # long hair and a beard round the face
        "color": 0.95,
        "hair": (46, 38, 34),
        "hair_side_y": 0.1,
        "hair_back_y": -0.6,
        "neck_from": -1.14,
    },
    "sablik": {   # from his photo (paint_sablik was the stand-in)
        "photo": "sablik_front.png",
        "eyes": [(82, 165), (172, 162)],
        "chin_y": 318,
        "head_oval": (0.68, 1.12, -0.15),   # black backdrop round him
        "jaw": (0.0, 0.6, 0.8),
        "brightness": 0.85,   # hard studio light
        "color": 0.95,
        "skin": (206, 160, 140),
        "hair": (138, 138, 136),
        "hair_side_y": 0.1,
        "hair_back_y": -0.6,
        "neck_from": -1.12,
    },
}


def unit_of_px(px, py):
    x = -FRONT_X + (px + 0.5) / N * (2 * FRONT_X)
    y = FRONT_TOP - (py + 0.5) / N * (FRONT_TOP - FRONT_BOTTOM)
    return x, y


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def shade(c, k):
    return tuple(max(0, min(255, int(round(v * k)))) for v in c)


def front_from_photo(cfg):
    im = Image.open(os.path.join(PHOTOS, cfg["photo"])).convert("RGB")
    (x0, y0), (x1, y1) = cfg["eyes"]
    ex, ey = (x0 + x1) / 2, (y0 + y1) / 2
    tilt = math.degrees(math.atan2(y1 - y0, x1 - x0))
    # Level the eyes, rotating about the eye centre.
    im = im.rotate(tilt, resample=Image.BICUBIC, center=(ex, ey))
    D = cfg["chin_y"] - ey
    box = (ex - FRONT_X * D, ey - FRONT_TOP * D, ex + FRONT_X * D, ey - FRONT_BOTTOM * D)
    face = im.crop(tuple(int(round(v)) for v in box))
    face = face.filter(ImageFilter.GaussianBlur(face.width / 200))
    face = face.resize((N, N), Image.BOX)
    # Coloured backdrop beside the head (and black past the photo's edge):
    # everything outside an oval round the head is painted over further down.
    backdrop = set()
    if cfg.get("head_oval"):
        rx, ry, cy = cfg["head_oval"]
        for py in range(N):
            for qx in range(N):
                x, y = unit_of_px(qx, py)
                if (x / rx) ** 2 + ((y - cy) / ry) ** 2 > 1.0:
                    backdrop.add((qx, py))
    if "wb" in cfg:
        r, g, b = face.split()
        wr, wg, wb = cfg["wb"]
        face = Image.merge("RGB", (r.point(lambda v: min(255, int(v * wr))),
                                   g.point(lambda v: min(255, int(v * wg))),
                                   b.point(lambda v: min(255, int(v * wb)))))
    face = ImageEnhance.Brightness(face).enhance(cfg.get("brightness", 1.0))
    face = ImageEnhance.Contrast(face).enhance(1.15)
    face = ImageEnhance.Color(face).enhance(cfg.get("color", 1.1))
    # Skin sample: both cheeks, just under the eyes.
    px = face.load()
    samples = []
    for sx in (-0.42, 0.42):
        for sy in (-0.3, -0.4):
            u = int((sx + FRONT_X) / (2 * FRONT_X) * N)
            v = int((FRONT_TOP - sy) / (FRONT_TOP - FRONT_BOTTOM) * N)
            samples.append(px[u, v])
    # 2nd-brightest sample: skips the shadow side and the specular hotspot.
    skin = sorted(samples, key=lambda c: sum(c))[-2]
    if "skin" in cfg:   # the cheeks catch the backdrop or a rim light: say it outright
        skin = tuple(cfg["skin"])
    for qx, py in backdrop:
        _, y = unit_of_px(qx, py)
        px[qx, py] = shade(cfg["hair"], 1.0) if y > cfg["hair_side_y"] - 0.15 else shade(skin, 0.82)
    # Neck: photo below the chin is collar / hoodie — repaint as shaded skin.
    for py in range(N):
        for qx in range(N):
            x, y = unit_of_px(qx, py)
            if y < cfg["neck_from"]:
                t = min(1.0, (cfg["neck_from"] - y) / 0.15)
                px[qx, py] = mix(px[qx, py], shade(skin, 0.9), t)
            if "jaw" in cfg and y < 0.1:
                cx, rx, ry = cfg["jaw"]
                r = math.hypot((x - cx) / rx, min(0.0, y + 0.2) / ry)
                px[qx, py] = mix(px[qx, py], shade(skin, 0.9), max(0.0, min(1.0, (r - 0.95) / 0.12)))
            # The neck ring's UVs run past the bottom edge and wrap to the top
            # rows; those sit under the hair anyway, so make them neck-coloured.
            if y > 0.9:
                px[qx, py] = shade(skin, 0.9)
    return face, skin


def paint_mr_t(cfg):
    """An invented face, painted from soft blobs of light and shadow (no photo)."""
    skin, hair, beard = cfg["skin"], cfg["hair"], cfg["side_beard"]
    rnd = random.Random(7)
    face = Image.new("RGB", (N, N), skin)
    px = face.load()

    def blob(x, y, cx, cy, rx, ry):
        return math.exp(-((x - cx) / rx) ** 2 - ((y - cy) / ry) ** 2)

    for py in range(N):
        for qx in range(N):
            x, y = unit_of_px(qx, py)
            ax = abs(x)
            k = 1.0 - 0.35 * max(0.0, ax - 0.35)
            k += 0.10 * blob(x, y, 0, 0.42, 0.35, 0.16) + 0.12 * blob(ax, y, 0.42, -0.24, 0.13, 0.09)
            k += 0.14 * blob(x, y, -0.02, -0.25, 0.05, 0.24)          # ridge of the nose
            k -= 0.34 * blob(ax, y, 0.27, 0.07, 0.17, 0.09)            # eye sockets
            k -= 0.16 * blob(ax, y, 0.27, -0.15, 0.13, 0.04)           # bags
            k -= 0.22 * blob(x, y, 0.13, -0.3, 0.05, 0.22)             # shadow side of the nose
            k -= 0.30 * blob(x, y, 0, -0.51, 0.16, 0.035)
            k -= 0.18 * blob(x, y, 0, 0.2, 0.025, 0.08)                # frown line
            c = shade(skin, k + rnd.uniform(-0.03, 0.03))
            # Beard: solid on the jaw, thinning out over the cheeks.
            edge = -0.66 + 0.75 * max(0.0, ax - 0.22)
            full = max(0.0, min(1.0, (edge - y) / 0.16 + 0.5))
            full = max(full, min(1.0, 1.5 * blob(ax, y, 0.12, -0.6, 0.17, 0.05)))
            c = mix(c, shade(beard, rnd.uniform(0.8, 1.25)), 0.92 * full)
            # Mouth: dark line, lower lip.
            if ax < 0.2:
                c = mix(c, (146, 88, 76), min(1.0, 1.2 * blob(x, y, 0, -0.755, 0.15, 0.04)))
                if abs(y + 0.705 + 0.05 * ax) < 0.014:
                    c = (52, 28, 26)
            # Eyes: heavy lid, off-white, dark iris with a glint.
            lid = 0.055 - 1.6 * (ax - 0.27) ** 2
            if 0.16 < ax < 0.39 and -0.04 + 1.2 * (ax - 0.27) ** 2 < y < lid:
                c = (190, 180, 168)
                if abs(ax - 0.27) < 0.05:
                    c = (36, 24, 20)
                if abs(x - (0.255 if x > 0 else -0.285)) < 0.012 and y > 0.012:
                    c = (222, 218, 210)
            elif 0.15 < ax < 0.4 and lid <= y < lid + 0.022:
                c = (44, 28, 24)
            # Heavy, low brows.
            by = 0.17 + 0.14 * (ax - 0.1) - 0.5 * max(0.0, ax - 0.34)
            if 0.09 < ax < 0.47 and abs(y - by) < 0.045 - 0.05 * max(0.0, ax - 0.3):
                c = shade((34, 27, 25), rnd.uniform(0.8, 1.3))
            if y > 0.66 or (ax > 0.58 and y > 0.1):
                c = shade(hair, rnd.uniform(0.8, 1.2))
            if y < -1.12:
                c = shade(skin, 0.8)
            px[qx, py] = c
    return face, skin


def paint_martin(cfg):
    """Martin, painted by hand like Mr. T: narrow face, a fringe, a wide grin (no photo)."""
    skin, hair = cfg["skin"], cfg["hair"]
    rnd = random.Random(11)
    face = Image.new("RGB", (N, N), skin)
    px = face.load()

    def blob(x, y, cx, cy, rx, ry):
        return math.exp(-((x - cx) / rx) ** 2 - ((y - cy) / ry) ** 2)

    for py in range(N):
        for qx in range(N):
            x, y = unit_of_px(qx, py)
            ax = abs(x)
            k = 1.02 - 0.3 * max(0.0, ax - 0.38)
            k += 0.12 * blob(ax, y, 0.36, -0.3, 0.13, 0.1)              # cheeks pushed up by the grin
            k += 0.13 * blob(x, y, -0.02, -0.25, 0.045, 0.24)           # nose
            k -= 0.2 * blob(ax, y, 0.26, 0.06, 0.15, 0.07)              # eye sockets
            k -= 0.14 * blob(ax, y, 0.26, -0.11, 0.12, 0.03)
            k -= 0.18 * blob(x, y, 0.11, -0.32, 0.045, 0.16)
            k -= 0.3 * blob(ax, y, 0.055, -0.47, 0.03, 0.02)            # nostrils
            k -= 0.24 * blob(ax, y, 0.33 - 0.25 * (y + 0.6), -0.58, 0.03, 0.14)      # smile lines
            k -= 0.16 * blob(x, y, 0, -0.9, 0.12, 0.025)
            c = shade(skin, k + rnd.uniform(-0.02, 0.02))
            c = mix(c, (204, 112, 98), 0.35 * blob(ax, y, 0.38, -0.32, 0.12, 0.09))
            # The grin: lips curling up at the corners, a row of teeth between them.
            top, low = -0.56 + 0.7 * ax * ax, -0.77 + 1.75 * ax * ax
            if ax < 0.34 and low - 0.035 < y < top + 0.03:
                c = shade((176, 92, 84), 0.95 + rnd.uniform(-0.04, 0.04))
                if ax < 0.31 and low < y < top:
                    c = (232, 226, 212) if y > low + 0.03 else (92, 40, 40)
                    if y > low + 0.03 and abs((ax * 18) % 1.0 - 0.5) > 0.44:
                        c = (204, 196, 182)
            # Narrowed, smiling eyes.
            lid = 0.045 - 1.7 * (ax - 0.26) ** 2
            if 0.14 < ax < 0.38 and -0.03 + 1.0 * (ax - 0.26) ** 2 < y < lid:
                c = (214, 206, 196)
                if abs(ax - 0.26) < 0.045:
                    c = (74, 62, 52)
                if abs(ax - 0.26) < 0.018:
                    c = (24, 20, 20)
                if abs(x - (0.245 if x > 0 else -0.275)) < 0.012 and y > 0.01:
                    c = (236, 232, 226)
            elif 0.13 < ax < 0.39 and lid <= y < lid + 0.02:
                c = (70, 46, 38)
            by = 0.16 + 0.1 * (ax - 0.1) - 0.7 * max(0.0, ax - 0.3)
            if 0.09 < ax < 0.46 and abs(y - by) < 0.036:
                c = shade((88, 62, 46), rnd.uniform(0.8, 1.25))
            # The fringe hangs in uneven locks.
            if y > 0.36 + 0.09 * math.sin(x * 9.0 + 0.8) + 0.05 * math.sin(x * 27.0) - 0.3 * ax + 0.1 * x:
                c = shade(hair, rnd.uniform(0.75, 1.3))
            if y < cfg["neck_from"]:
                c = shade(skin, 0.82)
            px[qx, py] = c
    return face, skin


def paint_sablik(cfg):
    """Sablik, painted from nothing (no photo): gaunt, sunken eyes behind round wire
    glasses, a grey beard and a grin that goes on too far."""
    skin = cfg["skin"]
    rnd = random.Random(23)
    face = Image.new("RGB", (N, N), skin)
    px = face.load()

    def blob(x, y, cx, cy, rx, ry):
        return math.exp(-((x - cx) / rx) ** 2 - ((y - cy) / ry) ** 2)

    for py in range(N):
        for qx in range(N):
            x, y = unit_of_px(qx, py)
            ax = abs(x)
            k = 1.0 - 0.35 * max(0.0, ax - 0.34)
            k += 0.12 * blob(x, y, 0.0, -0.2, 0.045, 0.24)              # nose
            k += 0.1 * blob(ax, y, 0.4, -0.2, 0.12, 0.07)               # cheekbones
            k -= 0.3 * blob(ax, y, 0.44, -0.46, 0.09, 0.16)             # hollow cheeks
            k -= 0.42 * blob(ax, y, 0.26, 0.0, 0.17, 0.12)              # sunken eyes
            k -= 0.3 * blob(ax, y, 0.055, -0.44, 0.03, 0.02)
            for fold in (0.36, 0.47, 0.58):                             # a lined forehead
                k -= 0.13 * blob(y, 0, fold + 0.02 * math.sin(x * 7), 0, 0.016, 1) * (ax < 0.42)
            for r in (0.0, 0.05):                                       # folds round the grin
                k -= 0.2 * blob(ax, y, 0.43 + r - 0.2 * (y + 0.55), -0.45, 0.018, 0.16)
            c = shade(skin, k + rnd.uniform(-0.03, 0.03))
            # Grey beard, from the ears down and round the mouth.
            if y < -0.52 + 0.55 * max(0.0, ax - 0.3) ** 0.8 and y > cfg["neck_from"] + 0.05:
                c = mix(c, shade((132, 130, 126), rnd.uniform(0.6, 1.2)), 0.8)
            # Lips pulled back off long yellow teeth.
            top, low = -0.6 + 0.85 * ax * ax, -0.79 + 1.7 * ax * ax
            if ax < 0.45 and low - 0.03 < y < top + 0.03:
                c = shade((128, 62, 58), 0.95 + rnd.uniform(-0.05, 0.05))
                if ax < 0.43 and low < y < top:
                    c = shade((176, 156, 96), rnd.uniform(0.92, 1.05))
                    if abs((ax * 13) % 1.0 - 0.5) > 0.42 or abs(y - (top + low) / 2) < 0.011:
                        c = (70, 44, 34)
            # Eyes wide open: white all round a pinprick.
            e = math.hypot((ax - 0.26) / 0.1, y / 0.07)
            if e < 1:
                c = (190, 182, 166)
                if e > 0.82:
                    c = (120, 66, 58)
                d = math.hypot(ax - 0.26, y)
                if d < 0.034:
                    c = (92, 110, 112)
                if d < 0.016:
                    c = (10, 10, 12)
            by = 0.19 + 0.16 * (ax - 0.12)
            if 0.1 < ax < 0.43 and abs(y - by) < 0.03:
                c = shade((150, 148, 144), rnd.uniform(0.65, 1.25))
            # Round wire glasses.
            if abs(math.hypot(ax - 0.265, y + 0.015) - 0.18) < 0.014 or (ax < 0.09 and abs(y - 0.03) < 0.013) or (ax > 0.44 and abs(y - 0.03) < 0.013):
                c = (44, 42, 42)
            if y > 0.72 - 0.3 * ax + 0.03 * math.sin(x * 31.0):
                c = shade(cfg["hair"], rnd.uniform(0.7, 1.25))
            if y < cfg["neck_from"]:
                c = shade(skin, 0.8)
            px[qx, py] = c
    return face, skin


def paint_pickle(cfg):
    """Pickle from IT, made up (no photo): round red cheeks, a short brown beard, small eyes, mid-shout."""
    skin = cfg["skin"]
    rnd = random.Random(5)
    face = Image.new("RGB", (N, N), skin)
    px = face.load()

    def blob(x, y, cx, cy, rx, ry):
        return math.exp(-((x - cx) / rx) ** 2 - ((y - cy) / ry) ** 2)

    for py in range(N):
        for qx in range(N):
            x, y = unit_of_px(qx, py)
            ax = abs(x)
            k = 1.03 - 0.22 * max(0.0, ax - 0.45)
            k += 0.12 * blob(ax, y, 0.4, -0.3, 0.18, 0.15) + 0.13 * blob(x, y, 0, -0.32, 0.09, 0.1)
            k -= 0.16 * blob(ax, y, 0.26, 0.05, 0.14, 0.08) + 0.3 * blob(ax, y, 0.05, -0.42, 0.03, 0.02)
            c = shade(skin, k + rnd.uniform(-0.02, 0.02))
            c = mix(c, (196, 84, 70), 0.5 * blob(ax, y, 0.42, -0.3, 0.16, 0.13))
            beard = -0.94 < y < -0.5 + 0.7 * max(0.0, ax - 0.4)      # the chins below it are bare
            if beard or (ax < 0.24 and -0.52 < y < -0.47):
                c = shade(cfg["hair"], rnd.uniform(0.7, 1.35))
            mouth = math.hypot(x / 0.17, (y + 0.67) / 0.1)
            if mouth < 1:
                c = (52, 18, 18) if mouth < 0.82 else (150, 70, 62)
                if y > -0.62 and ax < 0.11 and mouth < 0.82:
                    c = (222, 214, 192)
            e = math.hypot((ax - 0.26) / 0.075, y / 0.042)
            if e < 1:
                c = (214, 206, 196) if math.hypot(ax - 0.26, y) > 0.03 else (58, 74, 48)
            by = 0.17 - 0.22 * (ax - 0.26)
            if 0.13 < ax < 0.4 and abs(y - by) < 0.034:
                c = shade(cfg["hair"], rnd.uniform(0.7, 1.2))
            if y > 0.52 - 0.25 * ax + 0.05 * math.sin(x * 23.0):
                c = shade(cfg["hair"], rnd.uniform(0.7, 1.3))
            if y < cfg["neck_from"]:
                c = shade(skin, 0.82)
            px[qx, py] = c
    return face, skin


def paint_back(cfg, skin, front):
    hair = cfg["hair"]
    rnd = random.Random(hash(cfg.get("photo") or "mr_t") & 0xFFFF)
    back = Image.new("RGB", (N, N), skin)
    px = back.load()
    for py in range(N):
        for qx in range(N):
            # u: 0 = back(-180), 0.5 = front, 1 = back(+180)
            ang = ((qx + 0.5) / N) * 360.0 - 180.0
            a = abs(ang)
            _, y = unit_of_px(0, py)
            c = shade(skin, 0.9)
            # Ears around +-90 deg.
            if 74 < a < 104 and -0.5 < y < 0.12:
                c = shade(skin, 0.82)
                if 82 < a < 96 and -0.38 < y < 0.0:
                    c = shade(skin, 0.6)
            t = max(0.0, min(1.0, (a - 90.0) / 60.0))
            t = t * t * (3 - 2 * t)
            hairline = cfg["hair_side_y"] + (cfg["hair_back_y"] - cfg["hair_side_y"]) * t
            if a < 90:
                hairline = cfg["hair_side_y"] + (0.6 - cfg["hair_side_y"]) * max(0.0, (75 - a) / 75)
            if y > hairline:
                k = 0.75 + rnd.random() * 0.45
                c = shade(hair, k)
            beard = cfg.get("side_beard")
            if beard and a < 115 and y < -0.3 + 0.004 * max(0.0, a - 75) and y > -1.05 - 0.003 * a:
                c = mix(beard, shade(beard, 1.4), rnd.random() * 0.4)
            px[qx, py] = c
    return back


def eye_offset(cfg):
    """Half the eye distance, in D units (eye centres sit at (+-x, 0))."""
    if not cfg.get("photo"):
        return 0.26
    (x0, y0), (x1, y1) = cfg["eyes"]
    ex, ey = (x0 + x1) / 2, (y0 + y1) / 2
    d = cfg["chin_y"] - ey
    return math.hypot(x1 - x0, y1 - y0) / 2 / d


def px_of_unit(x, y):
    return ((x + FRONT_X) / (2 * FRONT_X) * N, (FRONT_TOP - y) / (FRONT_TOP - FRONT_BOTTOM) * N)


def close_eyes(atlas, ex):
    """Same atlas with eyelids painted shut (swapped in briefly for blinks)."""
    img = atlas.copy()
    px = img.load()
    hw = max(0.13, ex * 0.42)
    hh = 0.085
    for side in (-1, 1):
        cx = side * ex
        sx, sy = px_of_unit(cx, -0.2)
        lid = shade(px[int(sx), int(sy)], 0.8)
        lash = shade(lid, 0.45)
        for py in range(N):
            for qx in range(N):
                x, y = unit_of_px(qx, py)
                dx = (x - cx) / hw
                dy = y / hh
                if dx * dx + dy * dy <= 1.0:
                    px[qx, py] = lash if -0.035 < y < 0.0 else lid
    return img


def quantize(img, colors=48):
    return img.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")


def main():
    import sys
    only = set(sys.argv[1:])   # e.g. `make_head_textures.py mario` bakes just one
    os.makedirs(OUT, exist_ok=True)
    for cid, cfg in CHARACTERS.items():
        if only and cid not in only:
            continue
        if cfg["photo"]:
            front, skin = front_from_photo(cfg)
        else:
            front, skin = {"martin": paint_martin, "sablik": paint_sablik, "it_admin": paint_pickle}.get(cid, paint_mr_t)(cfg)
        back = paint_back(cfg, skin, front)
        atlas = Image.new("RGB", (N * 2, N))
        atlas.paste(front, (0, 0))
        atlas.paste(back, (N, 0))
        atlas = quantize(atlas)
        path = os.path.join(OUT, f"{cid}_head.png")
        atlas.save(path)
        blink = close_eyes(atlas, eye_offset(cfg))
        blink.save(os.path.join(OUT, f"{cid}_head_blink.png"))
        print(f"{cid}: skin={skin} -> {os.path.relpath(path, ROOT)} (+ blink)")


if __name__ == "__main__":
    main()
