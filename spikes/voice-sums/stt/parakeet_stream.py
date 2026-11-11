# Throwaway spike. Streams wav files into parakeet-mlx at real time pace (250 ms chunks; 100 ms chunks crash the encoder)
# and logs the partial text after every chunk. Same JSON lines shape as the Apple harness.
# Usage: python parakeet_stream.py <hf-model> <file.wav>...
import json, sys, time
import mlx.core as mx, numpy as np, soundfile as sf
from parakeet_mlx import from_pretrained

model = from_pretrained(sys.argv[1])
def log(o): print(json.dumps(o), flush=True)

warm, _ = sf.read(sys.argv[2], dtype="float32")
with model.transcribe_stream(context_size=(256, 256)) as s:  # warm up kernels
    s.add_audio(mx.array(warm))

for path in sys.argv[2:]:
    audio, sr = sf.read(path, dtype="float32")
    assert sr == model.preprocessor_config.sample_rate, sr
    step = int(sr * 0.25)
    starts = list(range(0, len(audio), step))
    if len(starts) > 1 and len(audio) - starts[-1] < step: starts.pop()  # merge a short tail into the last chunk
    t0 = time.perf_counter(); fed = 0.0; last = None
    with model.transcribe_stream(context_size=(256, 256)) as s:
        for k, i in enumerate(starts):
            chunk = audio[i:starts[k + 1]] if k + 1 < len(starts) else audio[i:]
            s.add_audio(mx.array(chunk)); fed += len(chunk) / sr
            text = s.result.text
            if text != last:
                log({"file": path, "wall": time.perf_counter() - t0, "fed": fed, "final": False, "text": text}); last = text
            ahead = fed - (time.perf_counter() - t0)
            if ahead > 0: time.sleep(ahead)
        audio_done = time.perf_counter() - t0
        r = s.result
        words = [{"w": t.text, "s": t.start, "e": t.end} for sent in r.sentences for t in sent.tokens]
        log({"file": path, "wall": time.perf_counter() - t0, "fed": fed, "final": True, "text": r.text, "words": words})
        log({"file": path, "event": "done", "audioDone": audio_done, "finishedAt": time.perf_counter() - t0})
