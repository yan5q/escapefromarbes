"""C3 - Rozbitý klavír: the same piano, but on a tape that's dying: heavy wow, the piano
itself driven into distortion, the drone buzzing hard. Second round the strings come up
a semitone wrong underneath.

D minor, 56 BPM, 32 bars (2:17).
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paprika import Hall, HighPass, LowPass, Saturate, Song, Tape
from arbes_dna import build, harmony
from piano_arbes import play

s = Song(bpm=56, key="D", scale="minor", bars=32, title="c3_rozbity")
s.harmony(harmony(32))
build(s, 0, 32, seed=66, pad=0.0, dark=1.3, grit=5.0, box=0.5, hiss=0.0)
play(s, 0, 2, fx=[Saturate(3.5), Tape(wow=1.4, flutter=0.6, drive=2.5, hiss=0.35, seed=4),
                  LowPass(2000), Hall("cathedral", mix=0.4)])
rub = s.track("celli.sus", role="hlubina", name="rub", vol=0.7, chromatic=True)
for b, (lo, hi) in zip(range(16, 32, 4), (("D3", "Eb3"), ("Bb2", "B2"), ("G2", "Ab2"), ("A2", "Bb2"))):
    rub.note(lo, at=b * 4, dur=17, vel=66)
    rub.note(hi, at=b * 4 + 1, dur=16, vel=58)
rub.automate("dyn", [(16, 0.1), (19, 0.8), (20, 0.3), (23, 0.9), (24, 0.3), (27, 0.9), (28, 0.3), (31, 1.0), (32, 0.1)], "s")
rub.fx(LowPass(700, poles=4), Hall("cathedral", mix=0.35))
s.perform(seed=6)
s.master.fx(HighPass(25), Saturate(2.0))
s.master.vol = 0.55
