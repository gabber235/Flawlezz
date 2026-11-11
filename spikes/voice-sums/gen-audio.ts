// Throwaway spike. Renders every case with macOS `say` into 16 kHz mono wav.
// English cases get two voices (US, UK), Dutch cases one.
import { cases } from "./cases";
const voices = { en: ["Samantha", "Daniel"], nl: ["Xander"] } as const;
await Bun.$`mkdir -p audio`;
const index: { file: string; id: string; voice: string; seconds: number }[] = [];
for (const c of cases)
  for (const v of voices[c.lang]) {
    const base = `audio/${c.id}.${v.toLowerCase()}`;
    await Bun.$`say -v ${v} -o ${base}.aiff ${c.say}`.quiet();
    await Bun.$`ffmpeg -y -loglevel error -i ${base}.aiff -ar 16000 -ac 1 ${base}.wav`;
    await Bun.$`trash ${base}.aiff`.quiet();
    const seconds = Number((await Bun.$`ffprobe -v error -show_entries format=duration -of csv=p=0 ${base}.wav`.text()).trim());
    index.push({ file: `${base}.wav`, id: c.id, voice: v, seconds });
  }
await Bun.write("audio/index.json", JSON.stringify(index, null, 2));
console.log(index.length, "clips,", index.reduce((s, x) => s + x.seconds, 0).toFixed(1), "s total");
