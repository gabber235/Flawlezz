#!/bin/sh
# Throwaway spike. Runs extract.ts for every online model on one transcript source and prints one line each.
# Usage: OPENROUTER_API_KEY=... ./run-extract.sh [source]
SRC=${1:-ref}
for m in anthropic/claude-haiku-5.5 google/gemini-2.5-flash-lite google/gemini-3.1-flash-lite openai/gpt-oss-20b deepseek/deepseek-v4.1-flash mistralai/ministral-8b-2512 qwen/qwen3-30b-a3b-instruct-2507 openai/gpt-5-nano; do
  bun extract.ts openrouter:$m $SRC 2>&1 | tail -1 | bun -e 'const s=JSON.parse(await Bun.stdin.text()); console.log(s.model.replace("openrouter:","").padEnd(36), `${s.pass}/${s.total} (strict ${s.strictPass})`, "wrongStay", s.wrongStay, "p50", s.p50, "p90", s.p90, "in", s.tokIn, "out", s.tokOut, "$/call", s.costPerCall?.toFixed(6))'
done
