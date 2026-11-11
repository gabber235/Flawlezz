// Apple's on device speech recognition and the microphone permission, as plain C functions
// for the Rust shell (shell/src/voice/apple.rs).
//
// The shell captures audio itself (16 kHz mono f32) and feeds it here, so both recognizers
// share one capture path. Calls block the calling Rust thread on a semaphore while Swift
// concurrency does the work; they are never called from the Swift cooperative pool.

import AVFoundation
import Foundation
import Speech

/// Receives the whole turn's text (kind 0) or a problem for the learner (kind 1).
public typealias SpeechReport = @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>?, Int32) -> Void

/// Runs an async body to completion from a plain thread.
private func blocking<T>(_ body: @escaping () async -> T) -> T {
  let done = DispatchSemaphore(value: 0)
  var result: T?
  Task.detached {
    result = await body()
    done.signal()
  }
  done.wait()
  return result!
}

/// True when this Mac has SpeechAnalyzer (macOS 26 and later) and its transcriber can run.
@_cdecl("flawlezz_apple_speech_available")
public func flawlezzAppleSpeechAvailable() -> Bool {
  if #available(macOS 26.0, *) {
    return SpeechTranscriber.isAvailable
  }
  return false
}

/// Asks for the microphone the first time; returns whether the app may use it.
@_cdecl("flawlezz_microphone_allowed")
public func flawlezzMicrophoneAllowed() -> Bool {
  switch AVCaptureDevice.authorizationStatus(for: .audio) {
  case .authorized:
    return true
  case .notDetermined:
    return blocking { await AVCaptureDevice.requestAccess(for: .audio) }
  default:
    return false
  }
}

@available(macOS 26.0, *)
private final class Session {
  let context: UnsafeMutableRawPointer?
  let report: SpeechReport
  var input: AsyncStream<AnalyzerInput>.Continuation?
  var analyzer: SpeechAnalyzer?
  var collector: Task<Void, Never>?
  var converter: AVAudioConverter?
  var format: AVAudioFormat?
  let sourceFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
  let lock = NSLock()
  var finals = ""
  var volatile = ""

  init(context: UnsafeMutableRawPointer?, report: SpeechReport) {
    self.context = context
    self.report = report
  }

  func send(_ text: String, kind: Int32) {
    text.withCString { report(context, $0, kind) }
  }

  /// SpeechTranscriber is the more accurate module; DictationTranscriber covers more languages
  /// (Dutch among them), so it is the fallback for a language SpeechTranscriber lacks.
  static func module(for wanted: Locale) async -> any SpeechModule {
    if let locale = await SpeechTranscriber.supportedLocale(equivalentTo: wanted) {
      return SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [.volatileResults, .fastResults], attributeOptions: [])
    }
    if let locale = await DictationTranscriber.supportedLocale(equivalentTo: wanted) {
      return DictationTranscriber(locale: locale, contentHints: [], transcriptionOptions: [], reportingOptions: [.volatileResults, .frequentFinalization], attributeOptions: [])
    }
    return SpeechTranscriber(locale: Locale(identifier: "en-US"), transcriptionOptions: [], reportingOptions: [.volatileResults, .fastResults], attributeOptions: [])
  }

  /// Prepares the analyzer; returns a problem in words when it cannot.
  func start(locale: Locale) async -> String? {
    let module = await Session.module(for: locale)
    do {
      if let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
        try await request.downloadAndInstall()
      }
    } catch {
      return "Apple speech could not get its language files ready: \(error.localizedDescription)"
    }
    guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [module]) else {
      return "Apple speech found no audio format it can use."
    }
    self.format = format
    if format != sourceFormat {
      converter = AVAudioConverter(from: sourceFormat, to: format)
    }
    let analyzer = SpeechAnalyzer(modules: [module])
    self.analyzer = analyzer
    let (stream, input) = AsyncStream<AnalyzerInput>.makeStream()
    self.input = input
    do {
      try await analyzer.start(inputSequence: stream)
    } catch {
      return "Apple speech could not start: \(error.localizedDescription)"
    }
    // Collecting starts only once the analyzer runs, so a failed start never reports later.
    collector = Task { [self] in
      do {
        if let transcriber = module as? SpeechTranscriber {
          for try await result in transcriber.results { heard(String(result.text.characters), final: result.isFinal) }
        } else if let transcriber = module as? DictationTranscriber {
          for try await result in transcriber.results { heard(String(result.text.characters), final: result.isFinal) }
        }
      } catch {
        send("Apple speech stopped: \(error.localizedDescription)", kind: 1)
      }
    }
    return nil
  }

  func heard(_ text: String, final: Bool) {
    lock.lock()
    if final {
      finals = join(finals, text)
      volatile = ""
    } else {
      volatile = text
    }
    let turn = join(finals, volatile)
    lock.unlock()
    send(turn, kind: 0)
  }

  func join(_ a: String, _ b: String) -> String {
    let left = a.trimmingCharacters(in: .whitespaces)
    let right = b.trimmingCharacters(in: .whitespaces)
    if left.isEmpty { return right }
    if right.isEmpty { return left }
    return left + " " + right
  }

  func feed(_ samples: UnsafePointer<Float>, _ count: Int) {
    guard let input, let format, count > 0 else { return }
    let source = AVAudioPCMBuffer(pcmFormat: sourceFormat, frameCapacity: AVAudioFrameCount(count))!
    source.frameLength = AVAudioFrameCount(count)
    source.floatChannelData![0].update(from: samples, count: count)
    guard let converter else {
      input.yield(AnalyzerInput(buffer: source))
      return
    }
    let capacity = AVAudioFrameCount(Double(count) * format.sampleRate / sourceFormat.sampleRate) + 32
    let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity)!
    var given = false
    var error: NSError?
    converter.convert(to: output, error: &error) { _, status in
      if given {
        status.pointee = .noDataNow
        return nil
      }
      given = true
      status.pointee = .haveData
      return source
    }
    if error == nil && output.frameLength > 0 {
      input.yield(AnalyzerInput(buffer: output))
    }
  }

  func finish() async {
    input?.finish()
    try? await analyzer?.finalizeAndFinishThroughEndOfInput()
    await collector?.value
  }
}

/// Starts a turn. Returns a session handle, or null after reporting a problem (kind 1).
@_cdecl("flawlezz_apple_speech_start")
public func flawlezzAppleSpeechStart(_ locale: UnsafePointer<CChar>?, _ context: UnsafeMutableRawPointer?, _ report: SpeechReport) -> UnsafeMutableRawPointer? {
  guard #available(macOS 26.0, *) else {
    "Apple speech needs macOS 26 or later.".withCString { report(context, $0, 1) }
    return nil
  }
  let identifier = locale.map { String(cString: $0) } ?? ""
  let wanted = identifier.isEmpty ? Locale.current : Locale(identifier: identifier)
  let session = Session(context: context, report: report)
  if let problem = blocking({ await session.start(locale: wanted) }) {
    session.send(problem, kind: 1)
    return nil
  }
  return Unmanaged.passRetained(session).toOpaque()
}

@_cdecl("flawlezz_apple_speech_feed")
public func flawlezzAppleSpeechFeed(_ handle: UnsafeMutableRawPointer, _ samples: UnsafePointer<Float>, _ count: Int) {
  guard #available(macOS 26.0, *) else { return }
  Unmanaged<Session>.fromOpaque(handle).takeUnretainedValue().feed(samples, count)
}

/// Ends the turn: waits for the last words, reports them, then frees the session.
@_cdecl("flawlezz_apple_speech_finish")
public func flawlezzAppleSpeechFinish(_ handle: UnsafeMutableRawPointer) {
  guard #available(macOS 26.0, *) else { return }
  let session = Unmanaged<Session>.fromOpaque(handle).takeRetainedValue()
  blocking { await session.finish() }
}
