"""The drums under the chase: a seamless 4-bar loop, assets/audio/horror/chase.ogg.
Low toms running at 150 bpm, a rising hiss into every bar, one struck, choked
cluster of strings per two bars. Needs numpy + ffmpeg."""
import os
import subprocess

import numpy as np

SR, BEAT = 44100, 60 / 150
N = int(SR * BEAT * 16)
rng = np.random.default_rng(4)
mix = np.zeros(N)


def put(at, s):
    mix[(np.arange(len(s)) + int(at * SR)) % N] += s


def tom(hz, amp, length=0.45):
    t = np.arange(int(SR * length)) / SR
    body = np.sin(2 * np.pi * (hz * t + hz * 0.05 * (1 - np.exp(-t * 30)))) * np.exp(-t * 9)
    skin = np.convolve(rng.normal(0, 1, len(t)), np.ones(12) / 12, "same") * np.exp(-t * 60)
    return amp * np.tanh(1.6 * (body + 0.6 * skin))


for bar in range(4):
    for i, (hz, amp) in enumerate([(52, 1.0), (80, .3), (80, .4), (52, .8), (80, .35), (62, .7), (96, .4), (96, .55)]):
        put((bar * 4 + i / 2) * BEAT, tom(hz, amp))
    if bar == 3:
        for i in range(8):
            put((14 + i / 4) * BEAT, tom(110 - i * 6, .3 + i * .06, .3))
    t = np.arange(int(SR * BEAT * 2)) / (SR * BEAT * 2)
    put((bar * 4 + 2) * BEAT, np.diff(rng.normal(0, 1, len(t) + 1)) * t ** 4 * 0.14)
for bar in (0, 2):
    t = np.arange(int(SR * BEAT * 7)) / SR
    s = sum(np.sin(2 * np.pi * h * f * t + rng.uniform(0, 6)) / h ** 1.4 for f in (311, 329.6, 349, 466, 494) for h in range(1, 7))
    put(bar * 4 * BEAT, s * 0.045 * (0.35 + 0.65 * np.exp(-t * 5)) * np.minimum(1, t * 200) * (1 - t / t[-1]) ** 1.5)
mix = np.tanh(mix * 0.9)
out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/audio/horror/chase.ogg")
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "vorbis", "-strict", "-2", "-ac", "2", "-q:a", "6", out],
               input=(mix / np.abs(mix).max() * 0.85 * 32767).astype("<i2").tobytes(), check=True)
