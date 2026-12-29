import AVFoundation

/// What the learner said in one turn, small enough to send along with their answer.
enum Recording {
  static let type = "audio/mp4"
  /// The tutor's model takes 20 minutes.
  static let longest = 15 * 60 * sampleRate
  private static let sampleRate = 16_000

  /// Speech as AAC, about a quarter of a megabyte for each minute.
  ///
  /// The encoder only writes files, so the sound is on disk for that moment.
  static func encode(_ samples: [Int16]) throws -> Data {
    let file = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString).appendingPathExtension("m4a")
    defer { try? FileManager.default.removeItem(at: file) }
    try write(samples, to: file)
    return try Data(contentsOf: file)
  }

  /// The file is complete once this returns, because that closes it.
  private static func write(_ samples: [Int16], to file: URL) throws {
    let output = try AVAudioFile(
      forWriting: file,
      settings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVSampleRateKey: sampleRate,
        AVNumberOfChannelsKey: 1,
        AVEncoderBitRateKey: 32_000,
      ],
      commonFormat: .pcmFormatInt16, interleaved: true)
    let size = 16_384
    for start in stride(from: 0, to: samples.count, by: size) {
      let part = samples[start..<min(start + size, samples.count)]
      guard
        let buffer = AVAudioPCMBuffer(
          pcmFormat: output.processingFormat, frameCapacity: AVAudioFrameCount(part.count)),
        let channel = buffer.int16ChannelData?[0]
      else { throw CocoaError(.fileWriteUnknown) }
      buffer.frameLength = AVAudioFrameCount(part.count)
      part.withUnsafeBufferPointer { channel.update(from: $0.baseAddress!, count: part.count) }
      try output.write(from: buffer)
    }
  }
}
