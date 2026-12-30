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
        "eyes": [(215, 248), (277, 256)],
        "chin_y": 333,
        "hair": (112, 78, 46),
        "hair_side_y": -0.25,
        "hair_back_y": -1.0,
        "neck_from": -1.08,
        "brightness": 1.22,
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
            # The neck ring's UVs run past the bottom edge and wrap to the top
            # rows; those sit under the hair anyway, so make them neck-coloured.
            if y > 0.9:
                px[qx, py] = shade(skin, 0.9)
    return face, skin


def paint_mr_t(cfg):
    skin = cfg["skin"]
    hair = cfg["hair"]
    beard = (52, 42, 38)
    rnd = random.Random(7)
    face = Image.new("RGB", (N, N), skin)
    px = face.load()
    for py in range(N):
        for qx in range(N):
            x, y = unit_of_px(qx, py)
            ax = abs(x)
            c = shade(skin, 1.0 - 0.3 * max(0.0, ax - 0.3))
            # Hair: forehead hairline, a little grey at the temples.
            hairline = 0.64 + 0.1 * min(1.0, ax / 0.5)
            if y > hairline or (ax > 0.56 and y > 0.18):
                c = shade(hair, 0.9 + 0.2 * rnd.random())
                if 0.56 < ax < 0.7 and 0.18 < y < 0.45 and rnd.random() < 0.3:
                    c = (118, 114, 110)
            # Eyebrows: thick, slight outward slope.
            if 0.1 < ax < 0.46 and 0.15 + 0.06 * (ax - 0.1) < y < 0.25 + 0.04 * (ax - 0.1):
                c = (32, 26, 24)
            # Eye socket shadow, eyes (dark iris, a sliver of white).
            if 0.12 < ax < 0.42 and -0.13 < y < 0.1:
                c = shade(c, 0.88)
            if 0.16 < ax < 0.38 and -0.05 < y < 0.05:
                c = (214, 206, 196)
                if 0.21 < ax < 0.31:
                    c = (46, 30, 24)
            # Nose: shadow on one side, nostrils, tip highlight.
            if 0.04 < x < 0.12 and -0.5 < y < -0.06:
                c = shade(c, 0.84)
            if -0.06 < x < 0.04 and -0.42 < y < -0.3:
                c = shade(skin, 1.06)
            if 0.05 < ax < 0.14 and -0.55 < y < -0.49:
                c = shade(skin, 0.6)
            # Stubble on the cheeks, groomed beard along the jaw + moustache.
            jaw = -0.62 + 0.55 * max(0.0, ax - 0.35)
            if y < -0.2 and ax > 0.36 and ax < 0.66:
                c = mix(c, beard, 0.35)
            if (y < jaw and ax < 0.64) or (0.17 < ax < 0.66 and y < -0.35 and y < jaw + 0.25):
                c = mix(beard, shade(beard, 1.4), rnd.random() * 0.4)
            if ax < 0.3 and -0.64 < y < -0.55:
                c = mix(beard, shade(beard, 1.3), rnd.random() * 0.3)
            # Mouth.
            if ax < 0.17 and -0.73 < y < -0.66:
                c = (120, 70, 64)
            if y < -1.15:
                c = shade(skin, 0.9)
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
            front, skin = paint_mr_t(cfg)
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
