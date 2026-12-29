import AVFoundation
import Cocoa
import os

/// One turn at the microphone, recognized on this Mac. Use it from the main thread.
///
/// Audio stays in memory. A dictation that `records` hands over its sound at the end, for the tutor
/// to hear; the learner decides whether that is sent. Listening continues through silence until `stop()`, `cancel()` or a
/// failure. The microphone also turns off when the app is no longer in front, or when the Mac
/// locks or sleeps.
final class Dictation {
  private static let log = Logger(subsystem: "com.flawlezz.learner", category: "voice")
  private static let flushTimeout: TimeInterval = 15
  /// People press the button on their last syllable, and the microphone hands over sound a
  /// moment after it was made.
  private static let lastSyllable: TimeInterval = 0.25

  private enum State { case idle, listening, flushing, ended }

  private let speech: FluidSpeech
  private let onTranscript: (String) -> Void
  private let onRecording: (Data) -> Void
  private let onEnd: (VoiceError?) -> Void
  private let input: SpeechInput

  private var state = State.idle
  private var engine: AVAudioEngine?
  private var engineObserver: NSObjectProtocol?
  private var interruptionObservers: [(center: NotificationCenter, token: NSObjectProtocol)] = []
  private var transcription: Task<Void, Never>?
  private var flushDeadline: DispatchWorkItem?
  /// Why the microphone stopped by itself, told once the words before that are recognized.
  private var failure: VoiceError?

  /// `onTranscript` receives the complete text so far. `onRecording` receives the sound after the
  /// last transcript, when `records` is on and it could be made. `onEnd` runs once, after the last
  /// transcript, unless the dictation is cancelled or `start()` throws.
  init(
    speech: FluidSpeech, records: Bool = false, onTranscript: @escaping (String) -> Void,
    onRecording: @escaping (Data) -> Void = { _ in },
    onEnd: @escaping (VoiceError?) -> Void
  ) {
    self.speech = speech
    input = SpeechInput(records: records)
    self.onTranscript = onTranscript
    self.onRecording = onRecording
    self.onEnd = onEnd
  }

  deinit { release() }

  func start() throws {
    precondition(state == .idle)
    state = .listening
    do {
      try startEngine()
    } catch {
      cancel()
      throw error
    }
    observeInterruptions()
    let texts = speech.transcribe(input)
    transcription = Task { @MainActor [weak self] in
      do {
        for try await text in texts {
          guard let self, !Task.isCancelled else { return }
          self.onTranscript(text)
        }
        guard !Task.isCancelled else { return }
        await self?.handOverRecording()
        guard !Task.isCancelled else { return }
        self?.end(self?.failure)
      } catch {
        guard !Task.isCancelled else { return }
        self?.end(error as? VoiceError ?? VoiceError("Speech recognition stopped. Try again."))
      }
    }
  }

  /// The words say the same, so a recording that fails is only left out.
  @MainActor
  private func handOverRecording() async {
    guard failure == nil, let samples = input.recording else { return }
    let sound = await Task.detached(priority: .userInitiated) {
      Result { try Recording.encode(samples) }
    }.value
    guard state == .flushing, !Task.isCancelled else { return }
    switch sound {
    case .success(let data): onRecording(data)
    case .failure(let error):
      Self.log.error("Recording failed: \(String(describing: error), privacy: .public)")
    }
  }

  /// Turns the microphone off, then ends once the remaining words are recognized. Someone who
  /// `asked` for it is heard out first.
  func stop(asked: Bool = false) {
    guard state == .listening else { return }
    state = .flushing
    if asked {
      DispatchQueue.main.asyncAfter(deadline: .now() + Self.lastSyllable) { [weak self] in
        self?.closeMicrophone()
      }
    } else {
      closeMicrophone()
    }
    let deadline = DispatchWorkItem { [weak self] in
      self?.end(VoiceError("The last words took too long to recognize. Check the text."))
    }
    flushDeadline = deadline
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.flushTimeout, execute: deadline)
  }

  private func closeMicrophone() {
    guard state == .flushing else { return }
    stopEngine()
    input.close()
  }

  /// Ends now with the words recognized so far.
  func finishNow() { end() }

  /// Releases everything without further callbacks.
  func cancel() {
    state = .ended
    release()
  }

  private func end(_ error: VoiceError? = nil) {
    guard state == .listening || state == .flushing else { return }
    state = .ended
    release()
    onEnd(error)
  }

  private func release() {
    flushDeadline?.cancel()
    flushDeadline = nil
    stopEngine()
    input.close()
    transcription?.cancel()
    transcription = nil
    interruptionObservers.forEach { $0.center.removeObserver($0.token) }
    interruptionObservers = []
  }

  // MARK: Microphone

  private func startEngine() throws {
    let engine = AVAudioEngine()
    let microphone = engine.inputNode
    let format = microphone.outputFormat(forBus: 0)
    guard format.sampleRate > 0, format.channelCount > 0 else {
      throw VoiceError("No microphone was found. Connect one and try again.")
    }
    microphone.installTap(onBus: 0, bufferSize: 1024, format: nil) { [input] buffer, _ in
      input.append(buffer)
    }
    self.engine = engine
    engineObserver = NotificationCenter.default.addObserver(
      forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
    ) { [weak self, weak engine] _ in
      // The engine must not be released inside its own notification.
      DispatchQueue.main.async {
        guard let self, let engine, engine === self.engine else { return }
        self.audioDeviceChanged()
      }
    }
    engine.prepare()
    do {
      try engine.start()
    } catch {
      Self.log.error("Microphone failed to start: \(error.localizedDescription, privacy: .public)")
      throw VoiceError("The microphone could not start. Check your sound input and try again.")
    }
  }

  private func stopEngine() {
    if let engineObserver { NotificationCenter.default.removeObserver(engineObserver) }
    engineObserver = nil
    engine?.inputNode.removeTap(onBus: 0)
    engine?.stop()
    engine = nil
  }

  /// Continues the same turn on the new device.
  private func audioDeviceChanged() {
    guard state == .listening, engine?.isRunning == false else { return }
    stopEngine()
    do {
      try startEngine()
    } catch {
      Self.log.error("Sound input was lost while listening")
      // The words before the change still count, but nobody meant to end here.
      failure = VoiceError(
        "Microphone disconnected. Your words are still in the answer field. Nothing was sent.")
      stop()
    }
  }

  private func observeInterruptions() {
    let workspace = NSWorkspace.shared.notificationCenter
    let interruptions: [(NotificationCenter, Notification.Name)] = [
      (.default, NSApplication.didResignActiveNotification),
      (workspace, NSWorkspace.willSleepNotification),
      (workspace, NSWorkspace.screensDidSleepNotification),
      (workspace, NSWorkspace.sessionDidResignActiveNotification),
      // macOS has no public constant for the lock screen.
      (DistributedNotificationCenter.default(), Notification.Name("com.apple.screenIsLocked")),
    ]
    interruptionObservers = interruptions.map { center, name in
      let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        self?.stop()
      }
      return (center, token)
    }
  }
}
