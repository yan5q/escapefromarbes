"""Paint the flesh of the creature that chases you (scripts/creature.gd, `torn`).

256x256, four strips of 64 px, each repeating downwards: flayed muscle with open
wounds, gut, bloody bone, raw meat. Plus a normal map, so the torch crawls over it.

Usage: python3 tools/gen_gore_texture.py      (needs Pillow + numpy)
"""
import os

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/textures/creature")
W, H = 64, 256
rng = np.random.default_rng(66)
Y, X = np.mgrid[0:H, 0:W].astype(np.float32)


def noise(cx, cy):
    """Smooth -1..1 noise, cells cx by cy px, repeating in y (cy must divide 256)."""
    g = rng.uniform(-1, 1, (H // cy, W // cx + 2))
    x, y = X / cx, Y / cy
    i, j = x.astype(int), y.astype(int)
    f, g_ = x - i, y - j
    f, g_ = f * f * (3 - 2 * f), g_ * g_ * (3 - 2 * g_)
    a = lambda dj, di: g[(j + dj) % g.shape[0], i + di]
    return (a(0, 0) * (1 - f) + a(0, 1) * f) * (1 - g_) + (a(1, 0) * (1 - f) + a(1, 1) * f) * g_


def cells(n, squash=1.0):
    """Distance to the nearest and second nearest of n seeds, and which one."""
    px, py = rng.uniform(-4, W + 4, n), rng.uniform(0, H, n)
    wx, wy = X + 3 * noise(8, 8), Y + 3 * noise(8, 8)
    dy = np.abs(wy[..., None] - py)
    d = np.hypot(wx[..., None] - px, np.minimum(dy, H - dy) * squash)
    o = np.sort(d, -1)
    return o[..., 0], o[..., 1], d.argmin(-1)


def ramp(t, *stops):
    t = np.clip(t, 0, 1) * (len(stops) - 1)
    return np.stack([np.interp(t, range(len(stops)), [s[c] for s in stops]) for c in range(3)], -1)


def over(rgb, col, a):
    a = np.clip(a, 0, 1)[..., None]
    return rgb * (1 - a) + np.array(col, np.float32) * a


def wound(rgb, h, x, y, rx, ry):
    """Skin pulled apart: pale swollen rim, red walls, black inside, wet glints."""
    dy = np.abs(Y - y)
    r = np.hypot((X - x) / rx, np.minimum(dy, H - dy) / ry) + 0.22 * noise(4, 4)
    rgb = over(rgb, (214, 128, 110), 1 - np.abs(r - 1.25) / 0.25)
    rgb = over(rgb, (150, 16, 14), (1.15 - r) * 6)
    rgb = over(rgb, (18, 3, 4), (0.62 - r) * 5)
    rgb = over(rgb, (226, 130, 116), (noise(4, 4) > 0.55) & (r < 0.95) & (r > 0.35))
    return rgb, h + np.where(r < 1, -1.2 * (1 - r), 0.5 * np.exp(-((r - 1.25) / 0.25) ** 2))


def runs(rgb, amount):
    """Blood running down over everything."""
    n = noise(4, 64) + 0.5 * noise(8, 32)
    return over(rgb, (88, 4, 6), (n - 0.75 + amount) * 2.5)


def muscle():
    fibre = noise(2, 32) + 0.6 * noise(4, 64) + 0.4 * noise(2, 16)
    big = noise(16, 32)
    rgb = ramp(0.5 + 0.3 * fibre + 0.25 * big, (26, 4, 6), (92, 12, 12), (150, 34, 26), (206, 96, 74), (232, 176, 146))
    h = 0.35 * fibre + 0.4 * big
    a, b, _ = cells(30, 0.35)       # sinew between the bundles
    rgb = over(rgb, (224, 188, 160), (1.6 - (b - a)) * 0.6 * (noise(8, 16) > -0.1))
    skin = noise(16, 32) + 0.5 * noise(4, 8)      # rags of skin still on
    rgb = over(rgb, (164, 128, 104), (skin - 0.45) * 5)
    rgb = over(rgb, (40, 6, 8), 1 - np.abs(skin - 0.42) / 0.07)
    h += 0.6 * (skin > 0.45)
    for w in [(18, 30, 9, 15), (46, 78, 7, 20), (22, 128, 12, 9), (44, 176, 9, 13), (14, 220, 6, 17)]:
        rgb, h = wound(rgb, h, *w)
    return runs(rgb, 0.1), h


def gut():
    a, b, i = cells(46, 1.6)
    edge = b - a
    t = np.clip(edge / 9, 0, 1) + 0.12 * noise(4, 4) + rng.uniform(-0.12, 0.12, 46)[i]
    rgb = ramp(t, (34, 3, 8), (132, 26, 28), (196, 92, 82), (226, 146, 126), (238, 188, 166))
    rgb = over(rgb, (120, 116, 70), (noise(16, 32) - 0.35) * 0.9)       # gone off
    v, w, _ = cells(26)
    rgb = over(rgb, (92, 20, 52), (0.9 - (w - v)) * 0.8)                # veins
    return runs(rgb, 0.0), np.sqrt(np.clip(edge / 9, 0, 1)) * 1.6


def bone():
    t = 0.62 + 0.2 * noise(8, 32) + 0.16 * noise(2, 16) + 0.1 * noise(4, 4)
    rgb = ramp(t, (44, 24, 16), (120, 84, 56), (186, 158, 118), (222, 206, 168))
    a, b, _ = cells(16, 0.5)
    crack = b - a
    rgb = over(rgb, (30, 10, 8), 1.3 - crack)
    rgb = over(rgb, (120, 14, 12), (noise(16, 32) + 0.6 * noise(4, 8) - 0.2) * 2.2)      # meat left on it
    return runs(rgb, 0.25), 0.3 * t + 0.4 * np.clip(crack, 0, 1.5)


def meat():
    a, b, i = cells(120)
    edge = b - a
    clot = noise(16, 32) + 0.5 * noise(8, 8)
    t = np.clip(edge / 5, 0, 1) * 0.8 + 0.2 * noise(2, 2) + rng.uniform(-0.15, 0.15, 120)[i]
    rgb = ramp(t, (20, 2, 4), (110, 12, 14), (184, 52, 44), (228, 122, 104))
    rgb = over(rgb, (14, 2, 3), (clot - 0.25) * 3)
    rgb = over(rgb, (232, 206, 164), (noise(8, 32) - 0.55) * 4)         # fat
    return runs(rgb, 0.05), np.clip(edge / 5, 0, 1) - 0.8 * (clot > 0.3)


def main():
    os.makedirs(OUT, exist_ok=True)
    rgb, height = zip(*(f() for f in (muscle, gut, bone, meat)))
    rgb = np.concatenate(rgb, 1) + rng.normal(0, 5, (H, 4 * W, 1))
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8) & 0xF8).save(os.path.join(OUT, "gore.png"))
    n = []
    for h in height:
        dx = np.gradient(h, axis=1)
        dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
        v = np.stack([-dx * 1.6, dy * 1.6, np.ones_like(h)], -1)
        n.append(v / np.linalg.norm(v, axis=-1, keepdims=True))
    n = np.concatenate(n, 1)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(os.path.join(OUT, "gore_normal.png"))


if __name__ == "__main__":
    main()
