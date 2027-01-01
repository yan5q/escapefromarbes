"""Wrap a render into a seamless loop of exactly `seconds`: the tail past the end is added
onto the start, then the whole thing is normalised (two-pass linear loudnorm) and encoded."""
import json, subprocess, sys
import numpy as np
from scipy.io import wavfile
import imageio_ffmpeg

src, seconds, out = sys.argv[1], float(sys.argv[2]), sys.argv[3]
sr, x = wavfile.read(src)
x = x.astype(np.float32)
if x.dtype.kind == "i" or np.abs(x).max() > 2:
    x /= 32768.0
n = int(round(seconds * sr))
loop = x[:n].copy()
tail = x[n:]
k = 0
while len(tail):
    m = min(len(tail), n)
    loop[:m] += tail[:m]
    tail = tail[m:]
tmp = src + ".loop.wav"
wavfile.write(tmp, sr, loop)
ff = imageio_ffmpeg.get_ffmpeg_exe()
r = subprocess.run([ff, "-hide_banner", "-i", tmp, "-af", "loudnorm=I=-16:TP=-1.5:LRA=20:print_format=json", "-f", "null", "-"],
                   capture_output=True, text=True).stderr
m = json.loads(r[r.rindex("{"):r.rindex("}") + 1])
af = ("loudnorm=I=-16:TP=-1.5:LRA=20:linear=true:measured_I={input_i}:measured_TP={input_tp}:"
      "measured_LRA={input_lra}:measured_thresh={input_thresh}:offset={target_offset}").format(**m)
subprocess.run([ff, "-v", "error", "-y", "-i", tmp, "-af", af, "-ar", "44100", "-c:a", "libvorbis", "-q:a", "5", out], check=True)
print(out, f"{seconds:.2f}s", "in", m["input_i"], "LUFS")
