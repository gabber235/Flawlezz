import AVFoundation
import Foundation

/// Stands in for the app's model download.
enum FluidModelStore {
  static func directory() async throws -> URL {
    URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
  }

  static var installedDirectory: URL? { nil }
  static func verifiedDirectory() async throws -> URL { try await directory() }
}

/// Feeds a file at speaking speed in small buffers, as the microphone would.
func play(_ url: URL, into input: SpeechInput) async throws {
  let file = try AVAudioFile(forReading: url)
  let format = file.processingFormat
  let clock = ContinuousClock()
  let start = clock.now
  while file.framePosition < file.length {
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1024)!
    try file.read(into: buffer, frameCount: 1024)
    let end = Double(file.framePosition) / format.sampleRate
    try await clock.sleep(until: start + .seconds(end))
    input.append(buffer)
  }
}

guard CommandLine.arguments.count > 2 else {
  print("Usage: SpeechPipeline MODEL_FOLDER SOUND_FILE...")
  exit(2)
}

let clock = ContinuousClock()
do {
  let loading = clock.now
  _ = try await FluidSpeech.shared.load().value
  print("Model ready after \(loading.duration(to: clock.now))")

  for path in CommandLine.arguments.dropFirst(2) {
    print("\n\(path)")
    let input = SpeechInput()
    let texts = FluidSpeech.shared.transcribe(input)
    let start = clock.now
    let speaking = Task {
      defer { input.close() }
      try await play(URL(fileURLWithPath: path), into: input)
      return clock.now
    }
    var final = ""
    for try await text in texts {
      final = text
      print("  \(start.duration(to: clock.now))  \(text)")
    }
    let stopped = try await speaking.value
    print("FINAL \(final)")
    print("Finished \(stopped.duration(to: clock.now)) after stop")
  }
} catch {
  print("Failed: \(error.localizedDescription)")
  exit(1)
}
