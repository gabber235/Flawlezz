// Throwaway spike. Links the owner's recordings (audio/real/rNN.wav, order in RECORD.md) to case ids
// as audio/real/<case>.real.wav. End of speech comes from stt/vad.py (a fixed -35 dB threshold found
// no silence in the room recordings, so the VAD uses the clip's own noise floor).
const order = ["simple-times", "correct-operand", "area-units", "distance", "stutter-divide", "big-minus", "years", "musing", "nl-times", "nl-percent"];
for (const [i, id] of order.entries()) {
  const src = `audio/real/r${String(i + 1).padStart(2, "0")}.wav`, dst = `audio/real/${id}.real.wav`;
  if (!(await Bun.file(dst).exists())) await Bun.$`cp ${src} ${dst}`;
}
