// Throwaway spike. Records the real voice clips from RECORD.md with the built in mic.
// Run: bun record.ts   (from spikes/voice-sums). Enter starts, Enter stops, next line follows.
// Saves 16 kHz mono wav files into audio/real/. Re-running skips clips that already exist
// (delete one to redo it).
const lines = (await Bun.file(`${import.meta.dir}/RECORD.md`).text())
  .split("\n").map((l) => l.match(/^\| `(r\d+)\.m4a` \| (.+) \|$/)).filter(Boolean) as RegExpMatchArray[];
const dir = `${import.meta.dir}/audio/real`;
await Bun.$`mkdir -p ${dir}`;
import { createInterface } from "node:readline";
const rl = createInterface({ input: process.stdin, output: process.stdout });
const enter = () => new Promise<void>((r) => rl.question("", () => r()));
console.log(`\n${lines.length} clips. Speak naturally, as if thinking out loud. Ctrl+C quits.\n`);
for (const [, name, text] of lines) {
  const out = `${dir}/${name}.wav`;
  if (await Bun.file(out).exists()) { console.log(`${name} already recorded, skipping`); continue; }
  console.log(`\n${name}:  "${text}"\n  press Enter, then read it`);
  await enter();
  const rec = Bun.spawn(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "avfoundation", "-i", ":MacBook Pro Microphone", "-ar", "16000", "-ac", "1", out], { stdin: "pipe" });
  console.log("  recording... press Enter when done");
  await enter();
  rec.stdin.write("q"); rec.stdin.end();
  await rec.exited;
  console.log(`  saved ${name}.wav`);
}
console.log("\nAll done. Thank you!");
rl.close();
