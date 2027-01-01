# Arbes Music Pack

The menu / intro music, written as [Paprika](https://github.com/Voku199/paprika) songs and
played by recorded instruments (Salamander Grand Piano V3, VSCO 2 Community Edition,
pipe organ). The original theme is still `tools/gen_music.py`.

| Song | File in the game | What it is |
|---|---|---|
| `a2_arbes.py` | `assets/audio/music/arbes_a2.ogg` | the original theme played for real: organ drone, strings, music box |
| `a3_klavir.py` | `assets/audio/music/arbes_a3.ogg` | dark piano over the buzzing drone |
| `c3_rozbity.py` | `assets/audio/music/arbes_c3.ogg` | the same piano on a dying tape: the intro / menu theme |

`arbes_dna.py` is what they share with the original (D minor, Dm–Bb–Gm–A, the drone,
the music box, the hiss); `piano_arbes.py` is the piano part.

```bash
# in a Paprika checkout, with: python -m paprika samples install piano strings percussion mallets organ
python -m paprika render /path/to/tools/soundtrack/c3_rozbity.py -o c3.wav
python tools/soundtrack/loopify.py c3.wav 137.142857 assets/audio/music/arbes_c3.ogg
```

`loopify.py` folds the reverb tail back onto the start so the track loops without a seam
(length = bars × 4 × 60 / BPM), then normalises it to −16 LUFS like the original theme.
