# Throwaway spike. Raw compute per streaming update, no real time pacing, to separate engine
# speed from machine load. Prints median ms per update and the load average.
import os, sys, time, statistics as st
import mlx.core as mx, soundfile as sf
from parakeet_mlx import from_pretrained
import mlx_whisper
clip = "audio/queue-delay.daniel.wav"
a, sr = sf.read(clip, dtype="float32")
print("load", os.getloadavg(), "clip", round(len(a) / sr, 2), "s")
for repo in ["mlx-community/parakeet-tdt-0.6b-v2"]:
    m = from_pretrained(repo)
    for ctx in [(256, 256), (64, 64), (32, 16)]:
        for rep in range(2):
            ts = []
            with m.transcribe_stream(context_size=ctx) as s:
                step = int(sr * 0.25)
                for i in range(0, len(a) - step, step):
                    t = time.perf_counter(); s.add_audio(mx.array(a[i:i + step])); _ = s.result.text; ts.append(time.perf_counter() - t)
            if rep: print(repo.split("/")[1], ctx, "ms/0.25s chunk p50", round(st.median(ts) * 1000), "max", round(max(ts) * 1000), "|", s.result.text)
    t = time.perf_counter(); r = m.transcribe(clip); print("  offline whole clip ms", round((time.perf_counter() - t) * 1000), r.text)
for repo in ["mlx-community/whisper-large-v3-turbo", "mlx-community/whisper-small-mlx"]:
    mlx_whisper.transcribe(a, path_or_hf_repo=repo, language="en")
    ts = []
    for _ in range(3):
        t = time.perf_counter(); txt = mlx_whisper.transcribe(a, path_or_hf_repo=repo, language="en", temperature=0.0)["text"]; ts.append(time.perf_counter() - t)
    print(repo.split("/")[1], "ms per decode of whole clip p50", round(st.median(ts) * 1000), "|", txt.strip())
print("load", os.getloadavg())
