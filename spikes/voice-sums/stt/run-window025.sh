#!/bin/sh
# Throwaway spike. Windowed Parakeet v3 with a 0.25 s re-decode step on the synthetic English clips.
cd "$(dirname "$0")/.."
EN=$(fd -e wav . audio -d 1 | rg -v xander | sort)
echo "$(date +%T) parakeet-win025-v3-en load:$(uptime | sed 's/.*averages*: *//')" >> results/stt-load.log
STEP=0.25 stt/.venv/bin/python stt/whisper_stream.py parakeet:mlx-community/parakeet-tdt-0.6b-v3 en $EN > results/stt-parakeet-win025-v3-en.jsonl 2>> results/stt-errors.log
echo "$(date +%T) parakeet-win025-v3-en done load:$(uptime | sed 's/.*averages*: *//')" >> results/stt-load.log
