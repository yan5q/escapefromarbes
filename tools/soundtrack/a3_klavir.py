"""A3 - Klavír: A2's bed, but the piano leads. The drone buzzes like the original saw
(soft-clipped), the music box is high piano notes with the long echo, strings far back.

D minor, 58 BPM, 32 bars (2:12), loops.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paprika import HighPass, Saturate, Song
from arbes_dna import build, harmony
from piano_arbes import play

s = Song(bpm=58, key="D", scale="minor", bars=32, title="a3_klavir")
s.harmony(harmony(32))
build(s, 0, 32, seed=447, dark=1.2, pad=0.55, grit=3.0, box=1.0, box_inst="grand_piano",
      box_shift=-12, box_gaps=(3.0, 4.5, 6.0, 6.0, 9.0))
play(s, 0, 2)
s.perform(seed=1)
s.master.fx(HighPass(25), Saturate(1.8))
s.master.vol = 1.3
