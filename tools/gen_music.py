#!/usr/bin/env python3
"""Bake the menu theme: a 64 s seamless dark-ambient loop in D minor.

Drone (D1 + A1 saws through a slowly breathing low-pass), slow pads
Dm - Bb - Gm - A (16 s each), sparse cold music-box notes with a long echo,
and a little tape hiss. Every LFO period divides 64 s and every tail wraps
around, so the loop has no seam. Pure Python, no deps.

    python3 tools/gen_music.py   ->  assets/audio/music/arbes_theme.wav
"""
import math, random, struct, wave, os

SR = 32000
LEN = 64.0
N = int(SR * LEN)
TAU = 2 * math.pi
rnd = random.Random(447)

def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)

def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)

out = [0.0] * N

# --- drone -------------------------------------------------------------------
d1, a1 = hz(26), hz(33)
ph1 = ph2 = 0.0
lp = 0.0
for i in range(N):
    t = i / SR
    ph1 = (ph1 + d1 / SR) % 1.0
    ph2 = (ph2 + a1 * 1.002 / SR) % 1.0
    saw = (2 * ph1 - 1) + 0.6 * (2 * ph2 - 1)
    cut = 0.012 + 0.010 * (0.5 + 0.5 * math.sin(TAU * t / 32.0))  # breathes over 32 s
    lp += (saw - lp) * cut
    out[i] += lp * 0.55

# --- pads --------------------------------------------------------------------
CHORDS = [[50, 53, 57, 62], [46, 50, 53, 58], [43, 46, 50, 55], [45, 49, 52, 57]]  # Dm Bb Gm A
SEG = 16.0
for k, chord in enumerate(CHORDS):
    start = k * SEG
    dur = SEG + 6.0                       # overlaps into the next chord
    n0, n = int(start * SR), int(dur * SR)
    for note in chord:
        for det in (0.997, 1.003):
            f = hz(note) * det
            ph = rnd.random()
            for j in range(n):
                tt = j / SR
                ph = (ph + f / SR) % 1.0
                tri = 4 * abs(ph - 0.5) - 1
                env = smooth(0.0, 5.0, tt) * (1.0 - smooth(SEG - 2.0, dur, tt))
                out[(n0 + j) % N] += tri * env * 0.045

# --- music box notes + echo -------------------------------------------------
SCALE = [74, 77, 79, 81, 84, 86, 89]          # D minor-ish, upper register
box = [0.0] * N
t = 3.0
while t < LEN - 0.5:
    note = rnd.choice(SCALE)
    f = hz(note)
    n0 = int(t * SR)
    for j in range(int(3.0 * SR)):
        tt = j / SR
        v = (math.sin(TAU * f * tt) + 0.25 * math.sin(TAU * 2 * f * tt) + 0.08 * math.sin(TAU * 3.01 * f * tt))
        box[(n0 + j) % N] += v * math.exp(-tt * 2.6) * min(tt / 0.003, 1.0) * 0.12
    t += rnd.choice([1.5, 2.25, 3.0, 3.0, 4.5, 6.0])
delay = int(0.75 * SR)
for _ in range(2):                            # two passes so the tail wraps cleanly
    for i in range(N):
        box[i] += box[(i - delay) % N] * 0.42
for i in range(N):
    out[i] += box[i] * 0.7

# --- hiss --------------------------------------------------------------------
h = 0.0
for i in range(N):
    h += (rnd.uniform(-1, 1) - h) * 0.25
    out[i] += h * 0.012

peak = max(abs(x) for x in out) or 1.0
data = b"".join(struct.pack("<h", int(math.tanh(x / peak * 1.1) * 0.8 * 32767)) for x in out)
path = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "music", "arbes_theme.wav")
with wave.open(path, "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(data)
print("wrote", os.path.normpath(path), f"{len(data) / 1e6:.1f} MB")
