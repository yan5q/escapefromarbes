"""A2 - Arbes: the original theme, played for real. Organ drone, string pads that breathe
in and out, the music box with its long echo, tape hiss; in the second round a low piano
says the only tune there is, and never finishes it.

D minor, 60 BPM, 32 bars (2:08), loops like the original (64 s rounds).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paprika import Hall, HighPass, LowPass, Song
from arbes_dna import build, harmony

s = Song(bpm=60, key="D", scale="minor", bars=32, title="a2_arbes")
s.harmony(harmony(32))
build(s, 0, 32, seed=447, dark=1.15)

pno = s.track("grand_piano", role="stred", name="tune", vol=4.5)
pno.notes("A3:4 | F3:2 E3:2 | D3:4 | _:4 | "
          "Bb3:4 | A3:2 F3:2 | D3:4 | _:4 | "
          "G3:4 | Bb3:2 A3:2 | G3:4 | _:4 | "
          "C#4:4 | E4:2 C#4:2 | A3:4 | _:4", bar=16, vel=62)
pno.pedal(bars=(16, 32), every=2)
pno.fx(LowPass(1400, poles=2), Hall("cathedral", mix=0.4))

s.perform(seed=1)
s.master.fx(HighPass(25))
s.master.vol = 2.2
