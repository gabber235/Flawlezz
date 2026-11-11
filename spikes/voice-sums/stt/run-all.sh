#!/bin/sh
# Throwaway spike. Runs every STT engine over the clips at real time pace, one engine at a
# time (never in parallel, for fair latency). Logs the load average before each engine.
set -e
cd "$(dirname "$0")/.."
PY=stt/.venv/bin/python
EN=$(fd -e wav . audio | rg -v xander | sort)
NL=$(fd xander.wav audio | sort)
step() { echo "$(date +%T) $1 load:$(uptime | sed 's/.*averages*: *//')" >> results/stt-load.log; }
: > results/stt-load.log
step apple-en;        ./stt/apple en-US $EN > results/stt-apple-en.jsonl
step apple-dict-en;   MODULE=dictation ./stt/apple en-US $EN > results/stt-apple-dict-en.jsonl
step apple-dict-nl;   MODULE=dictation ./stt/apple nl-NL $NL > results/stt-apple-dict-nl.jsonl
step parakeet-v2-en;  $PY stt/parakeet_stream.py mlx-community/parakeet-tdt-0.6b-v2 $EN > results/stt-parakeet-v2-en.jsonl
step parakeet-v3-en;  $PY stt/parakeet_stream.py mlx-community/parakeet-tdt-0.6b-v3 $EN > results/stt-parakeet-v3-en.jsonl
step parakeet-v3-nl;  $PY stt/parakeet_stream.py mlx-community/parakeet-tdt-0.6b-v3 $NL > results/stt-parakeet-v3-nl.jsonl
step whisper-turbo-en; $PY stt/whisper_stream.py mlx-community/whisper-large-v3-turbo en $EN > results/stt-whisper-turbo-en.jsonl
step whisper-turbo-nl; $PY stt/whisper_stream.py mlx-community/whisper-large-v3-turbo nl $NL > results/stt-whisper-turbo-nl.jsonl
step whisper-small-en; $PY stt/whisper_stream.py mlx-community/whisper-small-mlx en $EN > results/stt-whisper-small-en.jsonl
step done
