import AVFoundation
import CoreML
import FluidAudio
import Foundation
import os

/// A problem described for the learner.
struct VoiceError: LocalizedError {
  let message: String
  var errorDescription: String? { message }

  init(_ message: String) { self.message = message }
}

private let log = Logger(subsystem: "com.flawlezz.learner", category: "voice")

/// Fluid Speech Pro on this Mac's Neural Engine. It recognizes the spoken language by itself.
///
/// The model loads once and stays loaded between turns, because macOS may need up to a minute to
/// compile it. Recognition keeps the sound in memory and sends it nowhere. Safe to use from any thread.
final class FluidSpeech: @unchecked Sendable {
  static let shared = FluidSpeech()

  /// FluidAudio refuses to recognize less than a second.
  private static let shortestSampleCount = SpeechInput.sampleRate
  /// Each update recognizes the unfinished part of the turn again, so this limits the work.
  private static let updateInterval = Duration.milliseconds(400)

  private struct Loading {
    let id: Int
    let task: Task<AsrManager, Error>
    var isFinished = false
  }

  private let modelDirectory: @Sendable () async throws -> URL
  private let lock = NSLock()
  private var loading: Loading?
  private var abandoned: Task<AsrManager, Error>?
  private var lastID = 0

  /// `modelDirectory` returns the folder with the complete model, installing it when needed.
  init(
    modelDirectory: @escaping @Sendable () async throws -> URL = {
      try await FluidModelStore.directory()
    }
  ) {
    self.modelDirectory = modelDirectory
  }

  /// Loads the model, downloading it first when needed. Calls share one load. A failed load is
  /// forgotten, so the next call tries again.
  func load() -> Task<AsrManager, Error> {
    load(from: modelDirectory)
  }

  /// Loads the model in the background if it is already on this Mac. Never downloads. A failure
  /// stays silent: the next `load()` verifies and repairs the model.
  func warmUp() {
    guard #available(macOS 15.0, *), FluidModelStore.installedDirectory != nil else {
      return
    }
    // Keep speculative verification separate so a tap during startup can
    // still repair an outdated installation on its first attempt.
    Task.detached(priority: .utility) {
      guard let verified = try? await FluidModelStore.verifiedDirectory() else { return }
      _ = self.load { verified }
    }
  }

  private func load(
    from directory: @escaping @Sendable () async throws -> URL
  ) -> Task<AsrManager, Error> {
    lock.withLock {
      if let loading { return loading.task }
      lastID += 1
      let id = lastID
      let previous = abandoned
      abandoned = nil
      let task = Task.detached(priority: .userInitiated) {
        // Two downloads must not write the same files.
        _ = await previous?.result
        do {
          let manager = try await Self.loadModel(from: directory)
          self.finishLoading(id, succeeded: true)
          return manager
        } catch {
          self.finishLoading(id, succeeded: false)
          throw error
        }
      }
      loading = Loading(id: id, task: task)
      return task
    }
  }

  /// Stops a load that is still running. A loaded model stays loaded.
  func cancelLoading() {
    lock.withLock {
      guard let current = loading, !current.isFinished else { return }
      current.task.cancel()
      abandoned = current.task
      loading = nil
    }
  }

  private func finishLoading(_ id: Int, succeeded: Bool) {
    lock.withLock {
      guard loading?.id == id else { return }
      if succeeded { loading?.isFinished = true } else { loading = nil }
    }
  }

  private static func loadModel(
    from locate: @Sendable () async throws -> URL
  ) async throws -> AsrManager {
    guard #available(macOS 15.0, *) else {
      throw VoiceError("Dictation needs macOS 15 or later. You can keep typing.")
    }
    let activity = beginActivity("Preparing speech recognition")
    defer { ProcessInfo.processInfo.endActivity(activity) }

    let directory: URL
    do {
      directory = try await locate()
    } catch {
      try Task.checkCancellation()
      log.error("Speech model unavailable: \(String(describing: error), privacy: .public)")
      let explained = (error as? LocalizedError)?.errorDescription
      throw VoiceError(
        explained
          ?? "Speech recognition could not be prepared. \(error.localizedDescription)"
      )
    }
    do {
      try Task.checkCancellation()
      let configuration = MLModelConfiguration()
      // The Neural Engine keeps recognition fast while other work fills the CPU.
      configuration.computeUnits = .cpuAndNeuralEngine
      let models = try await AsrModels.load(
        from: directory, configuration: configuration, version: .fluidParakeetPro)
      let manager = AsrManager()
      try await manager.initialize(models: models)
      return manager
    } catch {
      try Task.checkCancellation()
      log.error("Speech model did not load: \(String(describing: error), privacy: .public)")
      throw VoiceError("Speech recognition could not load. Try again.")
    }
  }

  /// Recognizes one turn. Each element is the text of the whole turn so far.
  ///
  /// The stream ends after the final text, once `input` is closed and all of its audio has been
  /// recognized. Silence never ends it. Cancelling the consumer stops the work.
  func transcribe(_ input: SpeechInput) -> AsyncThrowingStream<String, Error> {
    let model = load()
    return AsyncThrowingStream { continuation in
      let work = Task.detached(priority: .userInitiated) {
        // App Nap would slow the last words when the learner leaves the app.
        let activity = Self.beginActivity("Recognizing speech")
        defer { ProcessInfo.processInfo.endActivity(activity) }
        do {
          let manager = try await model.value
          try await Self.recognize(input, with: manager) { continuation.yield($0) }
          continuation.finish()
        } catch {
          if !(error is VoiceError || error is CancellationError) {
            log.error("Recognition failed: \(String(describing: error), privacy: .public)")
          }
          continuation.finish(
            throwing: error is VoiceError
              ? error : VoiceError("Speech recognition stopped. Try again."))
        }
      }
      continuation.onTermination = { reason in
        if case .cancelled = reason { work.cancel() }
      }
    }
  }

  private static func recognize(
    _ input: SpeechInput, with manager: AsrManager, report: (String) -> Void
  ) async throws {
    let session = try await manager.makeIncrementalSession()
    var sampleCount = 0
    var hasNewAudio = false
    var lastUpdate: ContinuousClock.Instant?
    var reported = ""

    func appendNewAudio() async throws {
      let samples = input.takeSamples()
      guard !samples.isEmpty else { return }
      try await session.append(samples)
      sampleCount += samples.count
      hasNewAudio = true
    }
    func reportIfChanged(_ result: ASRResult) {
      let text = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
      guard text != reported else { return }
      reported = text
      report(text)
    }

    for await _ in input.arrivals {
      try await appendNewAudio()
      let isDue = lastUpdate.map { $0.duration(to: .now) >= updateInterval } ?? true
      guard hasNewAudio, isDue, sampleCount >= shortestSampleCount else { continue }
      reportIfChanged(try await session.preview())
      hasNewAudio = false
      lastUpdate = .now
    }
    try Task.checkCancellation()
    if input.failed { throw VoiceError("The microphone's sound could not be read. Try again.") }

    try await appendNewAudio()
    guard sampleCount > 0 else { return }
    if sampleCount < shortestSampleCount {
      // A short answer such as "yes" still counts. Silence fills it up to the minimum.
      try await session.append(Array(repeating: 0, count: shortestSampleCount - sampleCount))
    }
    reportIfChanged(try await session.finish())
  }

  private static func beginActivity(_ reason: String) -> NSObjectProtocol {
    ProcessInfo.processInfo.beginActivity(
      options: .userInitiatedAllowingIdleSystemSleep, reason: reason)
  }
}

/// The audio of one turn on its way to recognition, as 16 kHz mono samples.
///
/// Buffers may change format during the turn, for example when a headset is connected. Samples
/// are held in memory only until `FluidSpeech` takes them. Safe to use from any thread.
final class SpeechInput: @unchecked Sendable {
  static let sampleRate = 16_000

  /// Signals new audio. Ends when the input is closed.
  let arrivals: AsyncStream<Void>

  private let arrived: AsyncStream<Void>.Continuation
  private let lock = NSLock()
  private var converter: AVAudioConverter?
  private var samples: [Float] = []
  private var isClosed = false
  private var hasFailed = false
  private let records: Bool
  private var recorded: [Int16] = []

  /// With `records` the sound of the whole turn is kept too, until this is released.
  init(records: Bool = false) {
    self.records = records
    (arrivals, arrived) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
  }

  /// Whether audio arrived that could not be converted. The input is closed then.
  var failed: Bool { lock.withLock { hasFailed } }

  func append(_ buffer: AVAudioPCMBuffer) {
    lock.withLock {
      guard !isClosed, buffer.frameLength > 0 else { return }
      do {
        let mono = try Self.mono(buffer)
        if converter?.inputFormat != mono.format {
          try drainConverter()
          converter = try Self.makeConverter(from: mono.format)
        }
        try convert(mono)
        arrived.yield()
      } catch {
        log.error("Audio conversion failed: \(String(describing: error), privacy: .public)")
        hasFailed = true
        isClosed = true
        arrived.finish()
      }
    }
  }

  /// Ends the turn. Audio that was already appended is still recognized.
  func close() {
    lock.withLock {
      guard !isClosed else { return }
      isClosed = true
      do { try drainConverter() } catch { hasFailed = true }
      arrived.finish()
    }
  }

  /// The whole turn, or nil when it was not kept or is too long to send.
  var recording: [Int16]? {
    lock.withLock {
      records && !recorded.isEmpty && recorded.count < Recording.longest ? recorded : nil
    }
  }

  func takeSamples() -> [Float] {
    lock.withLock {
      defer { samples = [] }
      return samples
    }
  }

  private static func makeConverter(from format: AVAudioFormat) throws -> AVAudioConverter {
    guard
      let speech = AVAudioFormat(
        standardFormatWithSampleRate: Double(sampleRate), channels: 1),
      let converter = AVAudioConverter(from: format, to: speech)
    else { throw VoiceError("Unsupported sound format.") }
    converter.sampleRateConverterQuality = AVAudioQuality.max.rawValue
    return converter
  }

  /// Averages the channels, since any of them can carry the microphone.
  private static func mono(_ buffer: AVAudioPCMBuffer) throws -> AVAudioPCMBuffer {
    guard
      let format = AVAudioFormat(
        standardFormatWithSampleRate: buffer.format.sampleRate, channels: 1),
      let mono = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: buffer.frameLength),
      let output = mono.floatChannelData?[0]
    else { throw VoiceError("Unsupported sound format.") }
    mono.frameLength = buffer.frameLength
    if let channels = buffer.floatChannelData {
      average(channels, of: buffer, into: output) { $0 }
    } else if let channels = buffer.int16ChannelData {
      average(channels, of: buffer, into: output) { Float($0) / 32_768 }
    } else if let channels = buffer.int32ChannelData {
      average(channels, of: buffer, into: output) { Float($0) / 2_147_483_648 }
    } else {
      throw VoiceError("Unsupported sound format.")
    }
    return mono
  }

  /// Interleaved buffers work too: AVFoundation then offsets each channel's pointer by one sample
  /// and sets `stride` to the number of channels.
  private static func average<Sample>(
    _ channels: UnsafePointer<UnsafeMutablePointer<Sample>>, of buffer: AVAudioPCMBuffer,
    into output: UnsafeMutablePointer<Float>, level: (Sample) -> Float
  ) {
    let count = Int(buffer.format.channelCount)
    let stride = buffer.stride
    for frame in 0..<Int(buffer.frameLength) {
      var sum: Float = 0
      for channel in 0..<count { sum += level(channels[channel][frame * stride]) }
      output[frame] = sum / Float(count)
    }
  }

  /// Takes the last samples that the sample rate converter still holds.
  private func drainConverter() throws {
    guard converter != nil else { return }
    try convert(nil)
    converter = nil
  }

  /// Converts `buffer`, or finishes the conversion when it is nil.
  private func convert(_ buffer: AVAudioPCMBuffer?) throws {
    guard let converter else { return }
    var next = buffer
    while true {
      guard let output = AVAudioPCMBuffer(pcmFormat: converter.outputFormat, frameCapacity: 4096)
      else { throw VoiceError("Out of memory.") }
      var problem: NSError?
      let status = converter.convert(to: output, error: &problem) { _, inputStatus in
        if let ready = next {
          next = nil
          inputStatus.pointee = .haveData
          return ready
        }
        inputStatus.pointee = buffer == nil ? .endOfStream : .noDataNow
        return nil
      }
      if let channel = output.floatChannelData?[0] {
        let sound = UnsafeBufferPointer(start: channel, count: Int(output.frameLength))
        samples.append(contentsOf: sound)
        if records, recorded.count < Recording.longest {
          recorded.append(contentsOf: sound.map { Int16(max(-1, min(1, $0)) * 32_767) })
        }
      }
      switch status {
      case .haveData: continue
      case .inputRanDry, .endOfStream: return
      case .error: throw problem ?? VoiceError("Audio conversion failed.")
      @unknown default: return
      }
    }
  }
}
