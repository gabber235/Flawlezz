// Checks that a turn becomes a recording the tutor's model can open. It needs no app, microphone or
// model, so CI can run it:
//
//   swiftc app/macos/Runner/Recording.swift app/macos/RunnerTests/RecordingCheck/main.swift \
//     -o /tmp/recording-check && /tmp/recording-check

import AVFoundation

let seconds = 20.0
let tone = (0..<Int(seconds * 16_000)).map { Int16(sin(Double($0) * 2 * .pi * 220 / 16_000) * 12_000) }
let sound = try Recording.encode(tone)
precondition(String(decoding: sound[4..<8], as: UTF8.self) == "ftyp", "not an MP4 file")
precondition(sound.count < 120_000, "\(sound.count) bytes is too large for \(seconds) seconds")

let file = FileManager.default.temporaryDirectory.appendingPathComponent("recording-check.m4a")
try sound.write(to: file)
defer { try? FileManager.default.removeItem(at: file) }
let opened = try AVAudioFile(forReading: file)
let length = Double(opened.length) / opened.processingFormat.sampleRate
precondition(abs(length - seconds) < 0.3, "\(length) seconds came back")
let buffer = AVAudioPCMBuffer(
  pcmFormat: opened.processingFormat, frameCapacity: AVAudioFrameCount(opened.length))!
try opened.read(into: buffer)
let loudest = (0..<Int(buffer.frameLength)).map { abs(buffer.floatChannelData![0][$0]) }.max() ?? 0
precondition(loudest > 0.2, "the sound is gone")
print("Recording: \(sound.count) bytes for \(length) seconds, loudest \(loudest)")
