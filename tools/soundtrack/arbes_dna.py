"""The original Escape from Arbes theme (tools/gen_music.py), played by recorded instruments.

Its DNA: D minor; a drone on D and A right at the bottom, breathing through a slow
low-pass; pads Dm - Bb - Gm - A, one chord per 16 s, swelling in and out; sparse cold
music-box notes from the top of D minor with a long dark echo; tape hiss over all of it.

build(s, bar0, bars, ...) lays that down from `bar0` for `bars` bars. At 60 BPM one chord
is 4 bars (16 s) and one round of the four is 16 bars (64 s), just like the original.
"""
import random

from paprika import Delay, Hall, HighPass, LowPass, Saturate, Tape

CHORDS = ("Dm", "Bb", "Gm", "A")
PAD = {  # low, dark voicings: the pad never climbs above A4
    "Dm": ("D3", "A3", "F4"), "Bb": ("D3", "Bb3", "F4"),
    "Gm": ("D3", "Bb3", "G4"), "A": ("E3", "C#4", "A4"),
}
ROOT = {"Dm": "D2", "Bb": "Bb1", "Gm": "G1", "A": "A1"}
BOX = ("D6", "F6", "G6", "A6", "C7", "D7", "F7")   # the original's music box, as glockenspiel


def harmony(bars):
    return " | ".join(CHORDS[(b // 4) % 4] for b in range(bars))


def build(s, bar0=0, bars=32, seed=447, drone=1.0, pad=1.0, box=1.0, box_from=0,
          box_gaps=(1.5, 2.25, 3.0, 3.0, 4.5, 6.0), chord_bars=4, hiss=0.2, dark=1.0, grit=0.0,
          box_inst="glockenspiel", box_shift=0):
    """The bed. Levels are multipliers (0 = leave that layer out). `dark` < 1 opens the
    filters a little, > 1 closes them."""
    rnd = random.Random(seed)
    end = bar0 + bars
    tracks = {}

    if drone:
        # Organ pedal on D and A, fresh breath every 8 bars, overlapping so it never stops.
        org = s.track("pipe_organ_pedal.tiche", name="drone", vol=0.9 * drone * (0.18 if grit else 1.0), chromatic=True)
        for b in range(bar0, end, 8):
            org.note("D2", at=b * 4, dur=34, vel=70)
            org.note("A2", at=b * 4 + 2, dur=32, vel=50)
        # grit: the original's saw drone, soft-clipped hard (tanh), then the breathing filter.
        chain = [HighPass(28)] + ([Saturate(grit)] if grit else []) + [LowPass(260 / dark * (1.6 if grit else 1.0), poles=4, name="lowpass")]
        org.fx(*chain)
        # The breathing filter: opens and shuts every 8 bars (32 s), like the original LFO.
        pts = []
        for b in range(bar0, end + 1, 4):
            pts.append((b, (380 if (b - bar0) % 8 == 4 else 170) / dark * (1.6 if grit else 1.0)))
        org.automate("lowpass.cutoff", pts, "s")
        # Under it, the piano's lowest D, struck once a chord and left to ring.
        low = s.track("grand_piano", name="drone_piano", vol=0.9 * drone, chromatic=True)
        for b in range(bar0, end, chord_bars * 2):
            low.note("D1", at=b * 4, dur=chord_bars * 8, vel=64)
            low.note("A1", at=b * 4 + 0.02, dur=chord_bars * 8, vel=40)
        low.pedal(bars=(bar0, end), every=chord_bars * 2)
        low.fx(LowPass(180 / dark, poles=4), Hall("cathedral", mix=0.3))
        tracks["drone"] = org

    if pad:
        vla = s.track("violas", role="pad", name="pad_violas", vol=0.55 * pad, chromatic=True)
        vc = s.track("celli", role="hlubina", name="pad_celli", vol=0.6 * pad, chromatic=True)
        dyn = []
        for k, b in enumerate(range(bar0, end, chord_bars)):
            ch = CHORDS[k % 4]
            lo, mid, hi = PAD[ch]
            for n in (mid, hi):
                vla.note(n, at=b * 4, dur=chord_bars * 4 + 1.5, vel=72)
            vc.note(lo, at=b * 4, dur=chord_bars * 4 + 1.5, vel=74)
            dyn += [(b, 0.15), (b + chord_bars * 0.45, 1.0), (b + chord_bars - 0.3, 0.55)]
        dyn.append((end, 0.15))
        for t in (vla, vc):
            t.automate("dyn", dyn, "s")
        vla.fx(LowPass(900 / dark, poles=4), Hall("hall", mix=0.35))
        vc.fx(LowPass(600 / dark, poles=4), Hall("hall", mix=0.3))
        tracks["pad"] = vla

    if box:
        gl = s.track(box_inst, name="musicbox", vol=4.5 * box, pan=-0.15, chromatic=True)
        t = (max(bar0, box_from)) * 4 + 3.0
        while t < end * 4 - 1.0:
            gl.note(rnd.choice(BOX), at=t, dur=3.0, vel=rnd.randint(38, 58))
            t += rnd.choice(box_gaps)
        if box_shift:
            gl.transpose(box_shift)
        gl.fx(LowPass(3800 / dark, poles=2), Delay(3 / 16, fb=0.42, mix=0.38, tone=2200),
              Hall("cathedral", mix=0.35))
        tracks["box"] = gl

    if hiss:
        s.master.fx(Tape(wow=0.25, flutter=0.15, drive=1.2, hiss=hiss, seed=seed))
    return tracks
