"""Bake seamless splat-layer textures for shaders/ps1_snap.gdshader.

  snow_ground.png  packed snow (splatted onto up-facing exterior surfaces)
  brick.png        old brick under plaster (patches on facades)
  cobbles.png      Prague "cat's head" cobblestones (courtyard ground)
  splat_mask.png   tileable low-frequency mask noise for all splat blending

All tiles are periodic (built in the frequency domain or on a wrapped grid),
small and meant for nearest filtering, matching the PS1/PS2 texture look.
Run from the project root:  <venv>/bin/python tools/make_splat_textures.py
"""
import os
import random
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/textures/splat")


def periodic_noise(size, falloff, seed):
    """Tileable fractal noise in 0..1: random spectrum with 1/f^falloff amplitude."""
    rng = np.random.default_rng(seed)
    fx = np.fft.fftfreq(size)[:, None]
    fy = np.fft.fftfreq(size)[None, :]
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    spec = (rng.normal(size=(size, size)) + 1j * rng.normal(size=(size, size))) / f ** falloff
    spec[0, 0] = 0
    n = np.real(np.fft.ifft2(spec))
    n -= n.min()
    return n / n.max()


def save(arr, name):
    img = Image.fromarray(np.clip(arr * 255.0, 0, 255).astype(np.uint8))
    img.save(os.path.join(OUT, name))
    print("wrote", name, img.size)


def snow(size=128):
    n = periodic_noise(size, 1.6, 11)
    fine = periodic_noise(size, 0.6, 12)
    v = 0.84 + 0.1 * n + 0.04 * fine
    rgb = np.stack([v * 0.93, v * 0.96, v * 1.0], -1)
    # Sparse sparkles.
    rng = np.random.default_rng(13)
    sp = rng.random((size, size)) > 0.994
    rgb[sp] = 1.0
    save(rgb, "snow_ground.png")


def brick(size=128):
    # 4 courses x 2 bricks per tile, running bond; mortar lines 2px.
    rows, cols = 8, 4
    bh, bw = size // rows, size // cols
    rng = random.Random(5)
    rgb = np.zeros((size, size, 3), np.float32)
    grain = periodic_noise(size, 0.9, 21)
    for r in range(rows):
        off = (bw // 2) if r % 2 else 0
        for c in range(cols + 1):
            base = np.array([0.46, 0.22, 0.15]) * rng.uniform(0.78, 1.12)
            base[1] *= rng.uniform(0.9, 1.15)
            x0 = c * bw - off
            for y in range(r * bh, (r + 1) * bh):
                for x in range(x0, x0 + bw):
                    rgb[y, x % size] = base
    rgb *= (0.82 + 0.3 * grain)[..., None]
    mortar = np.array([0.62, 0.6, 0.55])
    for r in range(rows):
        y = r * bh
        rgb[y:y + 2, :] = mortar
        off = (bw // 2) if r % 2 else 0
        for c in range(cols + 1):
            x = (c * bw - off) % size
            rgb[y:y + bh, x:x + 2] = mortar
    save(rgb, "brick.png")


def cobbles(size=128):
    # Jittered grid of rounded stones (Worley-ish), wrapped so the tile repeats.
    rng = np.random.default_rng(31)
    g = 8
    cell = size / g
    pts = []
    for j in range(g):
        for i in range(g):
            pts.append(((i + 0.5 + rng.uniform(-0.3, 0.3)) * cell,
                        (j + 0.5 + rng.uniform(-0.3, 0.3)) * cell,
                        rng.uniform(0.7, 1.15)))
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    d1 = np.full((size, size), 1e9, np.float32)
    d2 = np.full((size, size), 1e9, np.float32)
    shade = np.zeros((size, size), np.float32)
    for (px, py, s) in pts:
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                d = np.hypot(xx - (px + ox), yy - (py + oy))
                closer = d < d1
                d2 = np.where(closer, d1, np.minimum(d2, d))
                shade = np.where(closer, s, shade)
                d1 = np.where(closer, d, d1)
    edge = np.clip((d2 - d1) / (cell * 0.22), 0, 1)
    dome = np.clip(1.0 - d1 / (cell * 0.75), 0, 1)
    v = (0.2 + 0.2 * dome) * shade * (0.35 + 0.65 * edge)
    v *= 0.9 + 0.2 * periodic_noise(size, 1.0, 32)
    rgb = np.stack([v * 1.0, v * 0.98, v * 0.95], -1)
    save(rgb, "cobbles.png")


def mask(size=256):
    save(np.repeat(periodic_noise(size, 1.9, 41)[..., None], 3, -1), "splat_mask.png")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    snow()
    brick()
    cobbles()
    mask()
