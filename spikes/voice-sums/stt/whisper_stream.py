# Throwaway spike. Whisper has no native streaming, so this re-decodes the growing buffer
# every STEP seconds of audio (default 0.5) (the usual "streaming whisper" trick) at real time pace and logs
# each partial. Same JSON lines shape as the Apple harness.
# Usage: python whisper_stream.py <hf-model> <lang> <file.wav>...
# A model starting with "parakeet:" runs parakeet-mlx offline decoding on the growing buffer instead
# (its native streaming API falls behind real time on this machine, see bench_compute.py).
import json, os, sys, time
import numpy as np, soundfile as sf, mlx_whisper

repo, lang = sys.argv[1], sys.argv[2]
def log(o): print(json.dumps(o), flush=True)
if repo.startswith("parakeet:"):
    import mlx.core as mx
    from parakeet_mlx import from_pretrained
    from parakeet_mlx.audio import get_logmel
    pk = from_pretrained(repo.split(":", 1)[1])
    def run(a): return pk.generate(get_logmel(mx.array(a), pk.preprocessor_config))[0].text.strip()
else:
    def run(a): return mlx_whisper.transcribe(a, path_or_hf_repo=repo, language=lang, temperature=0.0, condition_on_previous_text=False)["text"].strip()

run(sf.read(sys.argv[3], dtype="float32")[0])  # warm up

for path in sys.argv[3:]:
    audio, sr = sf.read(path, dtype="float32")
    step = int(sr * float(os.environ.get("STEP", "0.5")))  # re-decode interval in seconds
    t0 = time.perf_counter(); last = None
    ends = list(range(step, len(audio), step)) + [len(audio)]
    for end in ends:
        ahead = end / sr - (time.perf_counter() - t0)  # wait until this much audio has "arrived"
        if ahead > 0: time.sleep(ahead)
        fed = end / sr
        text = run(audio[:end])
        final = end == len(audio)
        if text != last or final:
            log({"file": path, "wall": time.perf_counter() - t0, "fed": fed, "final": final, "text": text}); last = text
    log({"file": path, "event": "done", "audioDone": len(audio) / sr, "finishedAt": time.perf_counter() - t0})
