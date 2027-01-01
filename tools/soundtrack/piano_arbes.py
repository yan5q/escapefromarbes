"""The dark piano part over the Arbes theme: Dm - Bb - Gm - A, a chord per 4 bars.

Round 1 says it low and sparse; round 2 climbs and almost sings, then falls back.
"""
from paprika import Hall, LowPass

MEL1 = ("_:4 | A3:3 F3:1 | E3:2 D3:2 | _:4 | "
        "_:4 | D4:3 Bb3:1 | A3:2 F3:2 | _:4 | "
        "_:4 | Bb3:3 A3:1 | G3:2 D3:2 | _:4 | "
        "_:4 | C#4:3 E4:1 | A3:4 | _:4")
MEL2 = ("D4:2 E4:1 F4:1 | A4:3 F4:1 | E4:2 D4:2 | A3:4 | "
        "Bb3:2 D4:1 F4:1 | Bb4:3 A4:1 | F4:2 D4:2 | _:4 | "
        "G4:2 A4:1 Bb4:1 | D5:3 Bb4:1 | A4:2 G4:2 | D4:4 | "
        "E4:2 C#4:1 E4:1 | A4:4 | G4:2 E4:2 | C#4:4")
LEFT = {"Dm": "(D1 D2)", "Bb": "(Bb0 Bb1)", "Gm": "(G0 G1)", "A": "(A0 A1)"}
MID = {"Dm": ("A2", "F3"), "Bb": ("F2", "D3"), "Gm": ("D2", "Bb2"), "A": ("E2", "C#3")}


def play(s, bar0=0, rounds=2, vol=1.0, fx=None, vel=1.0, middle=True):
    mel = s.track("grand_piano", role="melodie", name="p_melody", vol=2.6 * vol)
    left = s.track("grand_piano", role="bas", name="p_left", vol=1.6 * vol)
    mid = s.track("grand_piano", role="stred", name="p_middle", vol=1.3 * vol)
    for r in range(rounds):
        b0 = bar0 + r * 16
        mel.notes(MEL1 if r % 2 == 0 else MEL2, bar=b0, vel=int((60 if r % 2 == 0 else 70) * vel))
        for k, ch in enumerate(("Dm", "Bb", "Gm", "A")):
            b = b0 + k * 4
            left.notes(f"{LEFT[ch]}:4 | _:4 | {LEFT[ch]}:4 | _:4", bar=b, vel=int(74 * vel))
            if middle:
                lo, hi = MID[ch]
                for j in range(4):
                    mid.notes(f"{lo}:2 {hi}:2", bar=b + j, vel=int((40 if r % 2 == 0 else 50) * vel))
    for t in (mel, left, mid):
        t.pedal(bars=(bar0, bar0 + rounds * 16), every=2)
        t.fx(*(fx or [LowPass(2600), Hall("cathedral", mix=0.35)]))
    return mel, left, mid
