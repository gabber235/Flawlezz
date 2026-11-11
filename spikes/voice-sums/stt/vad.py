# Throwaway spike. End of speech per clip from the audio itself: 20 ms frames, noise floor = 10th
# percentile frame level, speech = frames above floor + 15 dB; end = last speech frame.
# Usage: python stt/vad.py <file.wav>...   prints JSON { file: speechEndSeconds }
import json, sys, numpy as np, soundfile as sf
out = {}
for f in sys.argv[1:]:
    a, sr = sf.read(f, dtype="float32"); n = int(sr * 0.02)
    fr = a[: len(a) // n * n].reshape(-1, n)
    db = 20 * np.log10(np.sqrt((fr ** 2).mean(1)) + 1e-9)
    floor = np.percentile(db, 10)
    idx = np.where(db > floor + 15)[0]
    out[f] = round(float((idx[-1] + 1) * 0.02), 3) if len(idx) else len(a) / sr
print(json.dumps(out, indent=1))
