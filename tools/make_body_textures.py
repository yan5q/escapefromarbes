"""Paint the PS1-style clothing atlases for the NPC bodies (no photos involved).

Every texel knows where on the T-posed body it sits (tools/dump_bodies.gd), so
folds run across seams and prints, lapels and cuffs are placed in metres:
+x = the character's left, +z = front, y up. Rects must match scripts/psx_body.gd.

Usage: python3 tools/make_body_textures.py <dump dir> [<pack textures dir>]
Output: assets/characters/looks/<id>_body.png and hair_strands.png; with the pack
directory also <id>_pack.png for the bodies from tools/make_bodies.gd, which
borrow the light and shade of the pack's own cloth.
Needs Pillow + numpy. Skin colour is read from the neck of <id>_head.png.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/characters/looks")
N = 512
RECTS = {   # in 256ths of the atlas
    "front": (0, 0, 96, 128), "back": (96, 0, 96, 128), "sleeve": (192, 0, 64, 128),
    "leg_l": (0, 128, 64, 128), "leg_r": (64, 128, 64, 128), "shoe": (128, 128, 64, 64),
    "collar": (128, 192, 64, 64), "skin": (192, 128, 64, 64), "watch": (192, 192, 16, 16),
    "hand": (208, 192, 48, 64),
}

FONT = {  # 3x5
    "A": "25755", "B": "65656", "C": "34443", "D": "65556", "E": "74647", "F": "74644", "H": "55755",
    "I": "72227", "K": "55655", "O": "75557", "R": "65655", "S": "34216", "T": "72222", "U": "55557",
    "W": "55775", "'": "22000", " ": "00000",
}


def positions(path):
    """Per-texel body position, NaN where no triangle uses the texel."""
    data = np.array(json.load(open(path)), np.float32)
    tri = data.reshape(-1, 3, 6 if "_pack" in path else 5)
    pos = np.full((N, N, 3), np.nan, np.float32)
    part = np.full((N, N), -1)
    for t in tri:
        uv = t[:, 3:5] % 1.0 * N
        lo = np.maximum(np.floor(uv.min(0)) - 1, 0).astype(int)
        hi = np.minimum(np.ceil(uv.max(0)) + 1, N - 1).astype(int)
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1) + 0.5, np.arange(lo[1], hi[1] + 1) + 0.5)
        (ax, ay), (bx, by), (cx, cy) = uv
        det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(det) < 1e-6:
            continue
        w0 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / det
        w1 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / det
        w = np.stack([w0, w1, 1 - w0 - w1], -1)
        # A texel of margin, so nearest sampling at a seam never hits the background.
        inside = (w > -0.12).all(-1)
        block = pos[lo[1]:hi[1] + 1, lo[0]:hi[0] + 1]
        fill = inside & (np.isnan(block[..., 0]) | (w > 0).all(-1))
        block[fill] = (w @ t[:, :3])[fill]
        part[lo[1]:hi[1] + 1, lo[0]:hi[0] + 1][fill] = t[0, -1]
    return pos, part


def noise3(p, freq, seed):
    """Smooth value noise at body positions p, freq in cells per metre along x, y, z."""
    lattice = np.random.default_rng(seed).uniform(-1, 1, (32, 32, 32)).astype(np.float32)
    q = p * np.array(freq, np.float32) + 100.0
    i = np.floor(q).astype(int)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0
    for c in np.ndindex(2, 2, 2):
        w = np.prod(np.where(np.array(c) == 1, f, 1 - f), -1)
        out = out + w * lattice[tuple(((i + c) % 32)[..., a] for a in range(3))]
    return out


def bump(v, at, width):
    return np.exp(-((v - at) / width) ** 2)


class Body:
    def __init__(self, cid, seed, dumps, pack=None):
        self.cid = cid
        self.kit = "_pack" if pack else "_body"
        p, part = positions(os.path.join(dumps, cid + ("_pack" if pack else "") + ".json"))
        self.used = ~np.isnan(p[..., 0])
        p = np.nan_to_num(p, nan=-9.0)
        self.x, self.y, self.z = np.moveaxis(p, -1, 0)
        self.ax = np.abs(self.x)
        self.on = {}
        self.end = {"petr": 0.565, "patrik": 0.37, "mario": 0.31, "mr_t": 0.55, "honza": 0.31, "martin": 0.55, "sablik": 0.55, "it_admin": 0.5}[cid]    # sleeve length
        for name, (x, y, w, h) in RECTS.items():
            m = np.zeros((N, N), bool)
            m[y * 2:(y + h) * 2, x * 2:(x + w) * 2] = True
            self.on[name] = m & self.used
        if pack:
            self.regions(part, pack)
        self.torso = self.on["front"] | self.on["back"]
        self.legs = self.on["leg_l"] | self.on["leg_r"]
        self.rgb = np.zeros((N, N, 3), np.float32)
        self.skin = np.array(Image.open(os.path.join(OUT, cid + "_head.png")).convert("RGB").getpixel((192, 122)), np.float32)
        self.light = self.folds(p, seed)
        if pack:
            self.light = np.where(self.keep, np.clip(0.3 * self.light + self.shade, -1, 1), self.light)
        self.grain = np.random.default_rng(seed).uniform(-1, 1, (N, N)).astype(np.float32)

    def regions(self, part, pack):
        """Sort the pack's texels into the same areas our own atlas has."""
        source, hem = PACK[self.cid]
        im = Image.open(os.path.join(pack, source + ".png")).convert("RGB")
        r, g, b = np.moveaxis(np.asarray(im, np.float32), -1, 0)
        lum = 0.3 * r + 0.59 * g + 0.11 * b
        limb, body = (part == 1) | (part == 2), (part == 0) | (part == 3)

        def solid(mask):
            """Majority vote with the neighbours: no speckles."""
            for _ in range(3):
                near = sum(np.roll(mask, (i, j), (0, 1)) * 1 for i in (-1, 0, 1) for j in (-1, 0, 1))
                all_ = sum(np.roll(self.used, (i, j), (0, 1)) * 1 for i in (-1, 0, 1) for j in (-1, 0, 1))
                mask = (near * 2 > all_) & self.used
            return mask

        bare = (r > b * 1.25) & (lum > 70)
        # Sleeves end where skin takes over for good, walking out along the arm.
        bins = np.arange(0.2, 0.7, 0.01)
        share = [bare[limb & (np.abs(self.ax - x) < 0.01)].mean() for x in bins]
        cut = next(x for i, x in enumerate(bins) if min(share[i:i + 6]) > 0.6)
        skin = limb & (self.ax > cut)
        skin |= solid(bare & body & (self.y > (1.485 if self.cid == "mr_t" else 1.4)) & (self.ax < 0.11))                 # neck
        cloth = self.y > hem
        if self.cid == "mario":
            skin |= body & (self.y < 0.588)
            cloth = (self.y > 0.95) | solid((self.y > 0.75) & (b > r))
        elif self.cid == "mr_t":
            cloth = (self.y > 0.95) | solid((self.y > 0.7) & (b > r * 1.25))
        torso = body & cloth & ~skin
        end = self.ax[limb & ~skin & self.used]
        self.end = float(np.percentile(end, 97))
        none = np.zeros((N, N), bool)
        shoe = part == 4
        z = self.z[shoe]
        self.z = np.where(shoe, np.interp(self.z, [z.min(), z.max()], [-0.02, 0.28]), self.z)
        legs = body & ~torso & ~skin
        collar = torso & (self.y > 1.44) & (lum > 95) & (self.cid in ("patrik", "mr_t"))
        self.on = {"front": torso & (self.z > 0.045), "back": torso & (self.z <= 0.045), "sleeve": limb & ~skin,
                   "leg_l": legs & (self.x > 0), "leg_r": legs & (self.x <= 0), "shoe": shoe, "collar": collar,
                   "skin": skin & (part != 2), "hand": skin & (part == 2),
                   "watch": skin & (np.abs(self.x - 0.592) < 0.011) if self.cid in ("patrik", "mario") else none}

        def blur(a):
            k = np.exp(-(np.arange(-24, 25) / 9.0) ** 2 / 2)
            for axis in (0, 1):
                a = np.apply_along_axis(np.convolve, axis, a, k / k.sum(), "same")
            return a

        soft = blur(lum * self.used) / np.maximum(blur(self.used * 1.0), 1e-3)
        self.shade = 1.9 * ((lum + 18) / (soft + 18) - 1)   # +18: or near-black denim turns to camouflage
        # Where the pack's cloth is patterned (plaid, stripes, shirt front) use our own folds.
        self.keep = ~((self.cid == "patrik") & (torso | limb)) & ~((self.cid == "mr_t") & self.on["front"] & (self.ax < 0.09))

    def folds(self, p, seed):
        """Light and shade of draped cloth, about -1..1: a height map lit from above."""
        arm = self.on["sleeve"]
        up = np.where(arm[..., None], np.sign(self.x)[..., None] * np.array([-1.0, 0, 0]), np.array([0, 1.0, 0]))

        def height(q):
            x, y = np.abs(q[..., 0]), q[..., 1]
            along, across = (np.where(arm, 1.0, 0), np.where(arm, 0, 1.0))
            # Long soft drapes, following the fall of the cloth.
            drape = np.where(arm, noise3(q, (6, 22, 22), seed), noise3(q, (17, 5, 17), seed))
            # Bunching where the body bends: tighter, slanted wrinkles.
            slant = q + np.stack([0 * y, q[..., 0] * 0.5, 0 * y], -1) * across[..., None] + np.stack([q[..., 2] * 0.7, 0 * y, 0 * y], -1) * along[..., None]
            tight = np.where(arm, noise3(slant, (46, 9, 9), seed + 1), noise3(slant, (9, 46, 9), seed + 1))
            joint = np.where(arm, bump(x, 0.334, 0.06) + 0.7 * bump(x, 0.55, 0.05) + 0.6 * bump(x, 0.17, 0.05),
                             np.where(self.legs, bump(y, 0.53, 0.09) + 0.9 * bump(y, 0.12, 0.06) + 0.7 * bump(y, 0.86, 0.07),
                                      0.7 * bump(y, 1.0, 0.09) + 0.6 * bump(x, 0.15, 0.04) * bump(y, 1.3, 0.1)))
            return 0.55 * drape + 0.42 * np.clip(joint, 0, 1) * (1 - np.abs(tight) * 2)

        d = 0.007
        return np.clip((height(p) - height(p + up * d)) * 1.7 + 0.25 * noise3(p, (7, 7, 7), seed + 2), -1, 1)

    def cloth(self, mask, color, depth=0.3, sheen=0.0, grain=0.05):
        """`sheen` adds light on the crests: that is what makes folds show on black."""
        k = 1 + depth * self.light + grain * self.grain
        c = np.array(color, np.float32) * k[..., None] + sheen * np.clip(self.light + 0.15, 0, 1)[..., None]
        self.rgb = np.where(mask[..., None], c, self.rgb)

    def flat(self, mask, color):
        self.rgb = np.where(mask[..., None], np.array(color, np.float32) * (1 + 0.04 * self.grain[..., None]), self.rgb)

    def dim(self, mask, k):
        self.rgb = np.where(mask[..., None], self.rgb * k, self.rgb)

    def bare(self):
        """Hands, arms, legs: skin with soft shading, darker between the fingers."""
        m = self.on["skin"] | self.on["hand"]
        k = 1 + 0.06 * self.light + 0.02 * self.grain
        k = k - 0.1 * bump(self.y, 0.5, 0.04) * self.on["skin"] + 0.06 * bump(self.ax, 0.69, 0.012)
        self.rgb = np.where(m[..., None], self.skin * k[..., None], self.rgb)

    def occlusion(self, hem):
        """Baked contact shadows: armpits, crotch, under the hem and the collar."""
        k = 1 - 0.3 * self.torso * bump(self.ax, 0.19, 0.03) * bump(self.y, 1.3, 0.1)
        k = k - 0.35 * self.legs * bump(self.ax, 0.0, 0.05) * (self.y > 0.55)
        k = k - 0.4 * self.legs * bump(self.y, hem - 0.01, 0.035)
        k = k - 0.25 * self.torso * bump(self.y, 1.49, 0.02)
        self.rgb *= k[..., None]

    def shoes(self, upper, sole, laces):
        on = self.on["shoe"]
        self.cloth(on, upper, 0.12, 10)
        off = np.abs(self.ax - 0.121)
        self.flat(on & (self.z > 0.045) & (self.z < 0.135) & (off < 0.02) & (self.z % 0.018 < 0.006) & (self.y > 0.06), laces)
        self.dim(on & (np.abs(self.z - 0.19) < 0.004) & (self.y > 0.02), 0.6)
        self.flat(on & (self.y < 0.02), sole)

    def seams(self):
        """Outer trouser seam and pocket openings."""
        self.dim(self.legs & (np.abs(self.z - 0.05) < 0.003) & (self.ax > 0.1), 0.55)
        self.dim(self.legs & (self.z > 0.05) & (np.abs(self.ax - 0.155 + (self.y - 0.8) * 0.5) < 0.003) & (self.y > 0.76), 0.5)

    def stamp(self, img, x0, y0, w, h, where):
        """Project an RGBA picture onto the front, x0/y0 = its top left corner."""
        a = np.asarray(img, np.float32)
        u = np.floor((self.x - x0) / w * img.width).astype(int)
        v = np.floor((y0 - self.y) / h * img.height).astype(int)
        ok = where & (u >= 0) & (u < img.width) & (v >= 0) & (v < img.height)
        px = a[np.clip(v, 0, img.height - 1), np.clip(u, 0, img.width - 1)]
        k = 1 + 0.15 * self.light[..., None]
        self.rgb = np.where((ok & (px[..., 3] > 0))[..., None], px[..., :3] * k, self.rgb)

    def save(self):
        out = np.where(self.used[..., None], np.clip(self.rgb, 0, 255), 0).astype(np.uint8)
        Image.fromarray(out & 0xF8).save(os.path.join(OUT, self.cid + self.kit + ".png"))


def text(d, x, y, s, col):
    for ch in s:
        for r, bits in enumerate(FONT[ch]):
            for b in range(3):
                if int(bits) & (4 >> b):
                    d.point((x + b, y + r), fill=col)
        x += 4


def petr(b):
    navy = (30, 32, 44)
    b.cloth(b.torso | b.on["sleeve"] | b.on["collar"], navy, 0.4, 30)
    b.dim(b.on["sleeve"] & (b.ax > b.end - 0.035) & (b.ax % 0.006 < 0.003), 0.6)            # ribbed cuffs, hem
    b.dim(b.torso & (b.y < 0.89) & ((b.ax % 0.012) < 0.005), 0.7)
    edge = 0.05 + (1.49 - b.y) * 0.035
    front = b.on["front"]
    b.cloth(front & (b.ax < edge), (17, 17, 20), 0.35, 12)                          # black tee
    b.dim(front & (b.ax < edge) & (b.ax > edge - 0.014), 0.5)
    b.flat(front & (np.abs(b.ax - edge) < 0.0035), (84, 90, 112))                   # zip
    b.dim(front & (np.abs(b.ax - 0.125 - (b.y - 1.02) * 0.25) < 0.004) & (np.abs(b.y - 1.02) < 0.065), 0.35)
    b.cloth(b.legs, (25, 25, 29), 0.35, 20)
    b.seams()
    b.shoes((28, 28, 32), (208, 208, 202), (150, 150, 150))
    logo = Image.new("RGBA", (22, 14))
    d = ImageDraw.Draw(logo)
    for i, h in enumerate((5, 9, 13)):   # three slanted bars
        x = 4 + i * 7
        d.polygon([(x, 13), (x + 3, 13), (x + 3 - h // 3, 13 - h), (x - h // 3, 13 - h)], fill=(226, 226, 222, 255))
    b.stamp(logo, -0.031, 1.335, 0.062, 0.042, front)
    return 0.86


def patrik(b):
    navy, white = (30, 35, 60), (214, 214, 219)
    front = b.on["front"]
    b.cloth(b.torso | b.on["sleeve"] | b.on["collar"], white, 0.16)
    armhole = 0.142 + 0.03 * np.clip((1.3 - b.y) / 0.12, 0, 9)
    b.cloth(b.torso & (b.ax < armhole), navy, 0.3, 18)
    b.dim(b.torso & (np.abs(b.ax - armhole) < 0.004) & (b.y > 1.2), 0.5)
    depth = b.y - 1.17
    b.cloth(front & (b.ax < depth * 0.25), white, 0.12)                             # deep V
    b.flat(front & (np.abs(b.ax - depth * 0.25) < 0.003) & (depth > -0.003), (12, 14, 26))
    b.rgb = np.where((front & (b.ax < (b.y - 1.36) * 0.3))[..., None], b.skin * 0.95, b.rgb)   # open collar
    b.dim(front & (b.ax < 0.002) & (b.y > 1.17) & (b.y < 1.36), 0.75)
    cord = np.abs(b.ax - (b.y - 1.1) * 0.17)                                        # lanyard
    strap = front & (b.y > 1.1) & (cord < 0.008)
    b.flat(strap, (238, 238, 234))
    step = np.floor(b.y / 0.011).astype(int) % 6
    for i, col in enumerate([(186, 52, 42), (42, 72, 160), (40, 40, 48)]):
        b.flat(strap & (step == i * 2) & (cord < 0.004), col)
    b.flat(front & (b.ax < 0.008) & (np.abs(b.y - 1.088) < 0.014), (150, 152, 158))
    b.dim(front & (b.ax < 0.002) & (b.y < 1.074), 0.35)
    for y in (0.93, 1.0, 1.05):
        b.flat(front & (np.hypot(b.x - 0.008, b.y - y) < 0.006), (9, 10, 18))
    b.dim(front & (np.abs(b.y - 0.985 - (b.ax - 0.1) * 0.15) < 0.004) & (np.abs(b.ax - 0.1) < 0.035), 0.4)
    roll = b.on["sleeve"] & (b.ax > b.end - 0.055)                                          # rolled-up sleeve
    b.flat(roll, (228, 228, 232))
    b.dim(b.on["sleeve"] & ((np.abs(b.ax - b.end + 0.055) < 0.003) | (np.abs(b.ax - b.end + 0.025 - b.z * 0.1) < 0.002)), 0.62)
    b.cloth(b.legs, (27, 29, 44), 0.35, 18)
    b.seams()
    b.shoes((46, 33, 27), (22, 18, 16), (24, 18, 15))
    b.flat(b.on["watch"], (18, 18, 20))                                             # bracelet
    return 0.89


def mario(b):
    front = b.on["front"]
    b.cloth(b.torso | b.on["sleeve"], (22, 22, 25), 0.4, 26)
    neck = np.hypot(b.ax / 0.078, (1.5 - b.y) / np.where(front, 0.058, 0.022))
    if b.kit == "_pack":
        neck = np.full((N, N), 9.0)   # this body has its own neckline
    b.rgb = np.where((b.torso & (neck < 1))[..., None], b.skin * 0.95, b.rgb)
    b.dim(b.torso & (np.abs(neck - 1.03) < 0.05), 0.5)
    b.dim(b.on["sleeve"] & (np.abs(b.ax - b.end + 0.013) < 0.002), 0.5)
    b.cloth(b.legs, (24, 24, 27), 0.4, 26)
    b.seams()
    b.dim(b.legs & (np.abs(b.y - 0.55) < 0.002), 0.5)
    # Slides: bare foot, one wide band, thick sole.
    shoe = b.on["shoe"]
    b.rgb = np.where(shoe[..., None], b.skin * (1 + 0.05 * b.light[..., None]), b.rgb)
    b.dim(shoe & (b.z > 0.215) & (np.abs((b.ax - 0.121 + 0.0055) % 0.011 - 0.0055) < 0.0015), 0.65)   # toes
    b.flat(shoe & (b.z > 0.1) & (b.z < 0.195), (186, 184, 182))
    b.dim(shoe & ((np.abs(b.z - 0.1) < 0.004) | (np.abs(b.z - 0.195) < 0.004)), 0.7)
    b.flat(shoe & (b.y < 0.024), (150, 148, 146))
    b.flat(b.on["watch"], (200, 202, 206))
    b.dim(b.on["watch"] & (b.ax % 0.007 < 0.002), 0.6)

    white = (228, 228, 224, 255)
    chest = Image.new("RGBA", (46, 46))
    d = ImageDraw.Draw(chest)
    text(d, 1, 0, "THAT'S WHAT", white)
    text(d, 7, 7, "SHE SAID", white)
    d.rectangle([20, 15, 25, 22], fill=(176, 134, 108, 255))   # little man in a suit, arms crossed
    d.rectangle([19, 14, 26, 16], fill=(40, 28, 22, 255))
    d.polygon([(11, 45), (13, 27), (20, 23), (25, 23), (32, 27), (34, 45)], fill=(66, 60, 70, 255))
    d.polygon([(20, 23), (25, 23), (23, 31)], fill=(214, 214, 214, 255))
    d.line([(23, 25), (23, 31)], fill=(24, 24, 30, 255))
    d.line([(13, 37), (32, 34)], fill=(102, 94, 106, 255), width=3)
    d.rectangle([28, 33, 31, 36], fill=(176, 134, 108, 255))
    b.stamp(chest, -0.115, 1.385, 0.23, 0.23, front)
    leg = Image.new("RGBA", (24, 19))
    d = ImageDraw.Draw(leg)
    for i, line in enumerate(("BACK", "TO THE", "FUTURE")):
        text(d, 4 if i == 0 else 0, i * 7, line, (208, 208, 204, 255))
    if b.kit == "_pack":
        b.stamp(leg, 0.04, 0.755, 0.14, 0.115, b.legs & (b.z > 0.075))
        return PACK["mario"][1]
    # Pasted at exactly 2x: too small to survive being projected.
    print_ = np.asarray(leg.resize((48, 38), Image.NEAREST), np.float32)
    x, y = 34, 256 + 86
    spot = b.rgb[y:y + 38, x:x + 48]
    spot[:] = np.where(print_[..., 3:] > 0, print_[..., :3], spot)
    return 0.86


def mr_t(b):
    return suit(b, (29, 29, 33), (42, 42, 48), (23, 23, 27), (27, 27, 31))


def martin(b):
    return suit(b, (34, 58, 118), (44, 72, 138), (118, 121, 126), (32, 54, 110), 0.27)      # jacket open wide over the waistcoat


def it_admin(b):
    """Pickle: a blue hoodie with crumbs on it, and jeans."""
    front = b.on["front"]
    top = b.torso | b.on["sleeve"] | b.on["collar"]
    b.cloth(top, (26, 50, 112), 0.45, 26)
    p = np.stack([b.x, b.y, b.z], -1)
    b.dim(b.on["sleeve"] & (b.ax > b.end - 0.04) & (b.ax % 0.006 < 0.003), 0.6)     # ribbed cuffs, hem
    b.dim(b.torso & (b.y < 0.88) & ((b.ax % 0.012) < 0.005), 0.7)
    pocket = front & (b.y > 0.9) & (b.y < 1.05) & (b.ax < 0.15 - (b.y - 0.9) * 0.35)
    b.dim(pocket, 0.88)
    b.dim(front & (np.abs(b.y - 1.05) < 0.003) & (b.ax < 0.1), 0.45)
    b.flat(front & (np.abs(b.ax - 0.035) < 0.003) & (b.y > 1.27) & (b.y < 1.45), (206, 206, 190))   # strings
    b.flat(front & (noise3(p, (120, 120, 120), 33) > 0.72) & (b.y > 1.02) & (b.y < 1.3), (206, 164, 64))   # crisps
    b.cloth(b.legs, (44, 46, 54), 0.4, 22)
    b.seams()
    b.shoes((40, 40, 42), (190, 190, 184), (120, 120, 118))
    return 0.84


def sablik(b):
    return suit(b, (30, 66, 150), (40, 80, 168), (150, 150, 152), (190, 150, 26), 0.3, (142, 142, 146), (150, 150, 152))      # no waistcoat, no tie: white all the way


def suit(b, jacket, lapels, waistcoat, trousers, opening=0.155, tie_col=(178, 20, 34), white=(224, 224, 228)):
    """Three pieces, white shirt, a tie."""
    front = b.on["front"]
    b.cloth(b.torso | b.on["sleeve"], jacket, 0.32, 20)
    edge = (b.y - 1.02) * opening
    lapel = front & (b.ax > edge) & (b.ax < edge + 0.05 * np.clip((b.y - 1.02) / 0.3, 0, 1)) & (b.y > 1.02)
    notch = np.abs(b.y - 1.37 - (b.ax - 0.08) * 0.5) < 0.006
    b.cloth(lapel, lapels, 0.15, 8)
    b.dim(lapel & ((b.ax > edge + 0.05 * np.clip((b.y - 1.02) / 0.3, 0, 1) - 0.004) | (notch & (b.ax > edge + 0.02))), 0.3)
    inside = front & (b.ax < edge)
    b.cloth(inside, waistcoat, 0.2, 10)      # waistcoat
    b.dim(inside & (b.ax > edge - 0.006), 0.4)
    b.dim(inside & (np.abs(b.ax - (b.y - 1.19) * 0.2) < 0.003), 0.4)
    shirt = inside & (b.ax < (b.y - 1.19) * 0.2)
    b.cloth(shirt, white, 0.08)
    knot = b.y > 1.435
    tie = shirt & (b.ax < np.where(knot, 0.013 + (b.y - 1.435) * 0.15, 0.011 + (1.435 - b.y) * 0.07))
    b.cloth(tie, tie_col, 0.25, 14)
    b.dim(tie & (np.abs(b.y - 1.435) < 0.003), 0.5)
    b.cloth(b.on["collar"] & ~tie, white, 0.08)
    b.dim(front & (np.abs(b.x) < 0.002) & (b.y < 1.02), 0.35)
    for y in (0.95, 1.01):
        b.flat(front & (np.hypot(b.x - 0.012, b.y - y) < 0.006), (74, 74, 80))
    for y in (1.08, 1.12, 1.16):
        b.flat(inside & (np.hypot(b.x, b.y - y) < 0.004), (84, 84, 90))
    b.dim(front & (np.abs(b.y - 0.965) < 0.004) & (np.abs(b.ax - 0.125) < 0.035), 0.35)   # pocket flaps
    b.dim(b.on["back"] & (b.ax < 0.002), 0.5)
    b.flat(b.on["sleeve"] & (b.ax > b.end - 0.013), (226, 226, 229))                        # shirt cuffs
    b.cloth(b.legs, trousers, 0.3, 18)
    b.seams()
    b.shoes((22, 20, 20), (12, 11, 11), (12, 11, 11))
    return 0.83


def honza(b):
    front = b.on["front"]
    p = np.stack([b.x, b.y, b.z], -1)
    # Skin: blotches, freckles, darker hair on shins and forearms, red knees and elbows.
    skin = b.on["skin"] | b.on["hand"] | b.on["shoe"]
    tone = 1 + 0.13 * noise3(p, (14, 14, 14), 5) + 0.07 * noise3(p, (60, 60, 60), 6) + 0.05 * b.light
    b.rgb = np.where(skin[..., None], b.skin * tone[..., None], b.rgb)
    b.dim(skin & (noise3(p, (190, 190, 190), 7) > 0.52), 0.8)
    hair = noise3(p, (260, 45, 260), 8) > 0.3
    b.dim(b.on["skin"] & hair & (b.y < 0.47) & (b.y > 0.1), 0.7)
    b.dim(b.on["skin"] & (noise3(p, (45, 260, 260), 9) > 0.42) & (b.ax > 0.36) & (b.y > 1.0), 0.8)
    red = np.maximum(bump(b.y, 0.5, 0.035) * (b.y < 0.7), bump(b.ax, 0.34, 0.03) * (b.y > 1.0))
    b.rgb = np.where(skin[..., None], b.rgb * (1 + red[..., None] * np.array([0.05, -0.16, -0.16])), b.rgb)
    # Old band tee: heather grey, faded print, sweat, a coffee stain, ribbed neck.
    tee = b.torso | b.on["sleeve"]
    b.cloth(tee, (92, 98, 104), 0.5, 10, 0.16)
    b.dim(tee & ((b.y * 330).astype(int) % 2 == 0), 0.94)                             # knit
    b.dim(tee & (noise3(p, (120, 120, 120), 10) > 0.35), 0.9)
    neck = np.hypot(b.ax / 0.078, (1.5 - b.y) / np.where(front, 0.058, 0.022))
    b.cloth(b.torso & (neck < 1.2), (38, 42, 50), 0.2)
    b.rgb = np.where((b.torso & (neck < 1))[..., None], b.skin * 0.9, b.rgb)
    b.dim(b.on["back"] & (np.hypot(b.x / 0.07, (b.y - 1.3) / 0.12) + 0.2 * noise3(p, (30, 30, 30), 11) < 1), 0.78)
    b.dim(tee & (np.hypot((b.ax - 0.17) / 0.05, (b.y - 1.33) / 0.09) < 1), 0.76)
    stain = np.hypot((b.x + 0.06) / 0.03, (b.y - 1.03) / 0.04) + 0.25 * noise3(p, (50, 50, 50), 12)
    b.rgb = np.where((front & (stain < 1))[..., None], b.rgb * np.array([0.9, 0.72, 0.52]), b.rgb)
    b.dim(front & (np.abs(stain - 1) < 0.08), 0.8)
    art = Image.new("RGBA", (46, 40))
    d = ImageDraw.Draw(art)
    text(d, 8, 0, "HOT WATER", (222, 206, 160, 255))
    d.rectangle([14, 11, 31, 14], fill=(206, 208, 206, 255))                         # a shower head
    d.rectangle([21, 7, 24, 11], fill=(206, 208, 206, 255))
    for i in range(5):
        for k in range(3):
            d.line([(14 + i * 4, 18 + k * 5 + i % 2), (14 + i * 4, 20 + k * 5 + i % 2)], fill=(104, 176, 204, 255))
    text(d, 8, 34, "OR DEATH", (196, 66, 54, 255))
    b.stamp(art, -0.105, 1.36, 0.21, 0.19, front & (noise3(p, (90, 90, 90), 13) < 0.66))   # cracked print
    for y in (0.872, 0.88):
        b.dim(b.torso & (np.abs(b.y - y) < 0.0015), 0.6)
    b.dim(b.on["sleeve"] & (np.abs(b.ax - b.end + 0.013) < 0.002), 0.6)
    # Swimming shorts: red, white hearts, side stripe, drawstring.
    b.cloth(b.legs, (138, 26, 34), 0.5, 18, 0.12)
    row = np.floor(b.y / 0.06)
    u = ((b.x + 0.03 * (row % 2)) % 0.06 - 0.03) / 0.015
    v = (b.y % 0.06 - 0.028) / 0.015
    b.flat(b.legs & (u ** 2 + (v - 0.7 * np.sqrt(np.abs(u))) ** 2 < 1), (206, 192, 180))
    b.cloth(b.legs & (np.abs(b.z - 0.05) < 0.014) & (b.ax > 0.1), (206, 192, 180), 0.4)
    b.seams()
    b.dim(b.legs & (np.abs(b.y - 0.525) < 0.002), 0.5)
    b.dim(b.on["shoe"] & (b.z > 0.215) & (np.abs((b.ax - 0.121 + 0.0055) % 0.011 - 0.0055) < 0.0015), 0.55)   # toes
    b.flat(b.on["shoe"] & (b.z > 0.262) & (b.y > 0.012), (214, 176, 160))
    b.dim(b.on["shoe"] & (b.y < 0.02), 0.5)                                         # dirty soles
    # Terry towel: loops, stripes, a wet patch.
    towel = b.on["collar"]
    b.cloth(towel, (46, 104, 116), 0.45, 12, 0.3)
    b.dim(towel & (((b.y * 260).astype(int) + (b.x * 260).astype(int)) % 2 == 0), 0.8)
    for y in (1.16, 1.18, 1.215):
        b.flat(towel & (np.abs(b.y - y) < 0.005), (208, 200, 178))
    b.dim(towel & (noise3(p, (16, 16, 16), 14) > 0.3), 0.75)
    return 0.86


PACK = {   # source texture, height of the top's hem
    "petr": ("Character_Male_37", 0.85), "patrik": ("Character_Male_45", 0.9),
    "mario": ("Character_Male_54", 0.87), "mr_t": ("Character_Male_40", 0.8),
}


def hair_strands():
    rng = np.random.default_rng(9)

    def noise(cw, ch):
        small = rng.uniform(-1, 1, (64 // ch + 1, 64 // cw + 1)).astype(np.float32)
        return np.asarray(Image.fromarray(small).resize((64, 64), Image.BICUBIC))

    v = np.clip(200 + 45 * noise(2, 16) + 30 * noise(6, 24), 0, 255).astype(np.uint8) & 0xF8
    Image.fromarray(np.repeat(v[..., None], 3, 2)).save(os.path.join(OUT, "hair_strands.png"))


def main():
    for i, paint in enumerate((petr, patrik, mario, mr_t, honza, martin, sablik, it_admin)):
        for pack in [None] + (sys.argv[2:3] if paint.__name__ in PACK else []):
            b = Body(paint.__name__, 40 + i * 10, sys.argv[1], pack)
            b.bare()
            b.occlusion(paint(b))
            b.save()
    hair_strands()


if __name__ == "__main__":
    main()
