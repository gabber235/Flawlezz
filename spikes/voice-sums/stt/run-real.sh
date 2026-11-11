#!/bin/sh
# Throwaway spike. STT on the owner's real recordings, one engine at a time, real time pace.
cd "$(dirname "$0")/.."
PY=stt/.venv/bin/python
EN=$(fd -e wav . audio/real | rg '\.real\.wav$' | rg -v '/nl-' | sort)
NL=$(fd -e wav . audio/real | rg '/nl-.*\.real\.wav$' | sort)
step() { echo "$(date +%T) $1 load:$(uptime | sed 's/.*averages*: *//')" >> results/stt-load.log; }
step real-apple-en;       ./stt/apple en-US $EN > results/stt-real-apple-en.jsonl
step real-apple-dict-en;  MODULE=dictation ./stt/apple en-US $EN > results/stt-real-apple-dict-en.jsonl
step real-apple-dict-nl;  MODULE=dictation ./stt/apple nl-NL $NL > results/stt-real-apple-dict-nl.jsonl
step real-parakeet-win-v3-en; $PY stt/whisper_stream.py parakeet:mlx-community/parakeet-tdt-0.6b-v3 en $EN > results/stt-real-parakeet-win-v3-en.jsonl 2>> results/stt-errors.log
step real-parakeet-win-v3-nl; $PY stt/whisper_stream.py parakeet:mlx-community/parakeet-tdt-0.6b-v3 nl $NL > results/stt-real-parakeet-win-v3-nl.jsonl 2>> results/stt-errors.log
step real-parakeet-win025-v3-en; STEP=0.25 $PY stt/whisper_stream.py parakeet:mlx-community/parakeet-tdt-0.6b-v3 en $EN > results/stt-real-parakeet-win025-v3-en.jsonl 2>> results/stt-errors.log
step real-done
