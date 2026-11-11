#!/bin/sh
# Throwaway spike. Parakeet with offline decoding of the growing buffer every 0.5 s, at real time pace.
cd "$(dirname "$0")/.."
PY=stt/.venv/bin/python
EN=$(fd -e wav . audio -d 1 | rg -v xander | sort)
NL=$(fd xander.wav audio -d 1 | sort)
echo "$(date +%T) parakeet-win load:$(uptime | sed 's/.*averages*: *//')" >> results/stt-load.log
$PY stt/whisper_stream.py parakeet:mlx-community/parakeet-tdt-0.6b-v2 en $EN > results/stt-parakeet-win-v2-en.jsonl 2>> results/stt-errors.log
$PY stt/whisper_stream.py parakeet:mlx-community/parakeet-tdt-0.6b-v3 en $EN > results/stt-parakeet-win-v3-en.jsonl 2>> results/stt-errors.log
$PY stt/whisper_stream.py parakeet:mlx-community/parakeet-tdt-0.6b-v3 nl $NL > results/stt-parakeet-win-v3-nl.jsonl 2>> results/stt-errors.log
echo "$(date +%T) parakeet-win done load:$(uptime | sed 's/.*averages*: *//')" >> results/stt-load.log
