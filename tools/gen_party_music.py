#!/usr/bin/env python3
"""Bake Mario's party music: a 124 BPM house loop, 16 bars, seamless.

Four-on-the-floor kick, off-beat open hats, claps on 2 and 4, a pumping
off-beat bass and organ chord stabs over Am - F - C - G. Everything that rings
past the end wraps round to the start, so it loops without a seam. Mono,
22.05 kHz, pure Python, no deps.

    python3 tools/gen_party_music.py  ->  assets/audio/music/mario_party.wav
"""
import math, random, struct, wave, os

SR = 22050
BPM = 124.0
BEAT = 60.0 / BPM
BARS = 16
LEN = BARS * 4 * BEAT
N = int(SR * LEN)
TAU = 2 * math.pi
rnd = random.Random(124)
out = [0.0] * N


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def add(start, samples):
    s0 = int(start * SR)
    for k, v in enumerate(samples):
        out[(s0 + k) % N] += v


def kick():
    n = int(0.32 * SR)
    ph = 0.0
    res = []
    for k in range(n):
        t = k / SR
        f = 45.0 + 95.0 * math.exp(-t * 28.0)
        ph += f / SR
        res.append(math.sin(TAU * ph) * math.exp(-t * 9.0) * 0.95)
    return res


def noise_hit(length, decay, hp=True, gain=0.3):
    n = int(length * SR)
    res, prev = [], 0.0
    for k in range(n):
        w = rnd.uniform(-1, 1)
        v = w - prev if hp else w   # crude high-pass: first difference
        prev = w
        res.append(v * math.exp(-k / SR * decay) * gain)
    return res


def clap():
    res = [0.0] * int(0.2 * SR)
    for off in (0.0, 0.011, 0.022):   # three quick slaps
        for k, v in enumerate(noise_hit(0.17, 26.0, hp=False, gain=0.22)):
            i = k + int(off * SR)
            if i < len(res):
                res[i] += v
    return res


def bass_note(midi, length):
    n = int(length * SR)
    f = hz(midi)
    ph, lp, res = 0.0, 0.0, []
    for k in range(n):
        t = k / SR
        ph = (ph + f / SR) % 1.0
        saw = 2 * ph - 1
        lp += (saw - lp) * (0.05 + 0.12 * math.exp(-t * 18.0))
        env = min(1.0, t * 400) * math.exp(-t * 5.0)
        res.append(lp * env * 0.55)
    return res


def stab(notes, length):
    n = int(length * SR)
    phs = [0.0] * (len(notes) * 2)
    lp, res = 0.0, []
    for k in range(n):
        t = k / SR
        v = 0.0
        for j, m in enumerate(notes):
            for d, det in enumerate((1.0, 1.006)):
                i = j * 2 + d
                phs[i] = (phs[i] + hz(m) * det / SR) % 1.0
                v += (1.0 if phs[i] < 0.5 else -1.0) * 0.5 + (2 * phs[i] - 1) * 0.5
        v /= len(notes) * 2
        lp += (v - lp) * (0.08 + 0.25 * math.exp(-t * 14.0))
        env = min(1.0, t * 300) * math.exp(-t * 7.5)
        res.append(lp * env * 0.42)
    return res


# Am - F - C - G, one bar each, round and round.
CHORDS = [([57, 60, 64], 33), ([57, 60, 65], 29), ([55, 60, 64], 36), ([55, 59, 62], 31)]
K = kick()
STAB_RHYTHM = [0.0, 0.75, 1.5, 2.5, 3.25]          # in beats: a syncopated house stab

for bar in range(BARS):
    t0 = bar * 4 * BEAT
    chord, root = CHORDS[bar % 4]
    intro = bar < 2        # first two bars: just drums and bass, then the stabs come in
    for b in range(4):
        tb = t0 + b * BEAT
        add(tb, K)
        add(tb + BEAT * 0.5, noise_hit(0.14, 30.0, gain=0.16))        # open hat
        add(tb + BEAT * 0.25, noise_hit(0.03, 120.0, gain=0.07))      # closed ticks
        add(tb + BEAT * 0.75, noise_hit(0.03, 120.0, gain=0.07))
        if b in (1, 3):
            add(tb, clap())
        add(tb + BEAT * 0.5, bass_note(root, BEAT * 0.45))            # off-beat bass
    if not intro:
        for s in STAB_RHYTHM:
            add(t0 + s * BEAT, stab(chord, BEAT * 0.6))

# Sidechain-ish pump on everything but the kick would need separate busses;
# a soft clip keeps the sum in range and gives it some glue.
peak = max(abs(v) for v in out) or 1.0
data = b"".join(struct.pack("<h", int(math.tanh(v / peak * 1.3) * 0.85 * 32767)) for v in out)

path = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "music", "mario_party.wav")
with wave.open(path, "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(data)
print("wrote", os.path.normpath(path), "%.1f s" % LEN)
