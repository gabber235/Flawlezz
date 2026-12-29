import AVFoundation
import Cocoa
import FlutterMacOS
import NaturalLanguage

/// Dictation and read aloud for Dart over the `flawlezz/voice` method channel.
///
/// `prepare` loads speech recognition without using the microphone. `start` does so too when needed.
/// `cancel` ends listening or reading aloud, or gives up on `prepare` when neither is going on.
/// Languages are recognized automatically, both when listening and when reading aloud.
///
/// Every accepted `start` or `speak` ends with one `ended` callback for its id. A failure while
/// running sends `error` first. With `record`, the sound of the turn comes as one `recording` after
/// the last `transcript`. A call that returns a `FlutterError` never began and sends neither.
/// Starting to listen stops playback, so the microphone does not pick up the tutor.
final class VoiceChannel {
  private static let activationTimeout: TimeInterval = 2
  /// How long speakers and headphones go on with what they already received.
  private static let playbackTail: TimeInterval = 0.2

  /// A `start` call that is waiting for the model, permission, or the app to return to the front.
  private final class PendingStart {
    let id: Int
    let records: Bool
    let result: FlutterResult
    var activationObserver: NSObjectProtocol?

    init(id: Int, records: Bool, result: @escaping FlutterResult) {
      self.id = id
      self.records = records
      self.result = result
    }

    deinit { stopWaitingForActivation() }

    func stopWaitingForActivation() {
      if let activationObserver { NotificationCenter.default.removeObserver(activationObserver) }
      activationObserver = nil
    }
  }

  private struct ActiveDictation {
    let id: Int
    let dictation: Dictation
    var stopResults: [FlutterResult] = []
  }

  private let speech: FluidSpeech
  private let channel: FlutterMethodChannel
  private let synthesizer = AVSpeechSynthesizer()
  private let synthesizerDelegate = SynthesizerDelegate()
  private var pendingStart: PendingStart?
  private var pendingPreparations: [Int: FlutterResult] = [:]
  private var lastPreparation = 0
  private var active: ActiveDictation?
  private var playback: (id: Int, utterance: AVSpeechUtterance)?
  /// `ended` callbacks that Dart has not handled yet.
  private var unhandledEnds = 0
  private var terminationObserver: NSObjectProtocol?
  private var progressObserver: NSObjectProtocol?
  /// When the reading voice was last interrupted.
  private var playbackStopped: DispatchTime?

  init(messenger: FlutterBinaryMessenger, speech: FluidSpeech = .shared) {
    self.speech = speech
    channel = FlutterMethodChannel(name: "flawlezz/voice", binaryMessenger: messenger)
    synthesizerDelegate.onEnd = { [weak self] utterance in self?.playbackEnded(utterance) }
    synthesizer.delegate = synthesizerDelegate
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(FlutterMethodNotImplemented) }
      self.handle(call, result)
    }
    terminationObserver = NotificationCenter.default.addObserver(
      forName: NSApplication.willTerminateNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.cancel() }
    progressObserver = NotificationCenter.default.addObserver(
      forName: FluidModelStore.downloadProgressed, object: nil, queue: .main
    ) { [weak self] note in
      if let fraction = note.object as? Double { self?.send("progress", ["fraction": fraction]) }
    }
  }

  deinit {
    if let terminationObserver { NotificationCenter.default.removeObserver(terminationObserver) }
    if let progressObserver { NotificationCenter.default.removeObserver(progressObserver) }
    active?.dictation.cancel()
    synthesizer.stopSpeaking(at: .immediate)
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any]
    switch call.method {
    case "prepare":
      prepare(result)
    case "start":
      guard let id = arguments?["id"] as? Int else { return result(Self.invalidArguments) }
      start(id: id, records: arguments?["record"] as? Bool ?? false, result)
    case "stop":
      stop(result)
    case "speak":
      guard let id = arguments?["id"] as? Int, let text = arguments?["text"] as? String else {
        return result(Self.invalidArguments)
      }
      speak(id: id, text: text, result)
    case "cancel":
      cancel()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: Dictation

  private func prepare(_ result: @escaping FlutterResult) {
    lastPreparation += 1
    let preparation = lastPreparation
    pendingPreparations[preparation] = result
    whenModelLoads { [weak self] error in
      guard let result = self?.pendingPreparations.removeValue(forKey: preparation) else { return }
      result(error.map { Self.error("voice_unavailable", $0.message) })
    }
  }

  private func whenModelLoads(_ completion: @escaping (VoiceError?) -> Void) {
    let loading = speech.load()
    Task { @MainActor in
      do {
        _ = try await loading.value
        completion(nil)
      } catch {
        completion(error as? VoiceError ?? VoiceError("Speech recognition did not load. Try again."))
      }
    }
  }

  private func start(id: Int, records: Bool, _ result: @escaping FlutterResult) {
    stopPlayback()
    cancelPendingStart()
    active?.dictation.finishNow()

    let pending = PendingStart(id: id, records: records, result: result)
    pendingStart = pending
    whenModelLoads { [weak self] error in
      guard let self, self.pendingStart === pending else { return }
      if let error { return self.fail(pending, error.message) }
      // Loading can take a while the first time, so the learner may be elsewhere by now.
      self.whenActive(pending) { self.requestMicrophone(pending) }
    }
  }

  private func requestMicrophone(_ pending: PendingStart) {
    AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
      DispatchQueue.main.async {
        guard let self, self.pendingStart === pending else { return }
        guard granted else {
          return self.fail(
            pending,
            "Allow Flawlezz in System Settings > Privacy & Security > Microphone, then try again.")
        }
        self.whenActive(pending) { self.whenQuiet(pending) { self.beginDictation(pending) } }
      }
    }
  }

  /// A permission prompt takes focus from the app, which can return just after the answer. If the
  /// learner went to another app instead, the microphone stays off.
  private func whenActive(_ pending: PendingStart, then proceed: @escaping () -> Void) {
    guard !NSApp.isActive else { return proceed() }
    let timeout = DispatchWorkItem { [weak self, weak pending] in
      guard let self, let pending, self.pendingStart === pending else { return }
      self.fail(pending, "Flawlezz was not in front, so the microphone stayed off. Try again.")
    }
    pending.activationObserver = NotificationCenter.default.addObserver(
      forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
    ) { [weak self, weak pending] _ in
      timeout.cancel()
      guard let self, let pending, self.pendingStart === pending else { return }
      pending.stopWaitingForActivation()
      proceed()
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.activationTimeout, execute: timeout)
  }

  /// Keeps the end of an interrupted reply out of the learner's answer.
  private func whenQuiet(_ pending: PendingStart, then proceed: @escaping () -> Void) {
    guard let playbackStopped, playbackStopped + Self.playbackTail > .now() else {
      return proceed()
    }
    let quiet = playbackStopped + Self.playbackTail
    DispatchQueue.main.asyncAfter(deadline: quiet) { [weak self, weak pending] in
      guard let self, let pending, self.pendingStart === pending else { return }
      // The learner can have turned to another app in the meantime.
      self.whenActive(pending, then: proceed)
    }
  }

  private func beginDictation(_ pending: PendingStart) {
    let id = pending.id
    let dictation = Dictation(
      speech: speech, records: pending.records,
      onTranscript: { [weak self] text in self?.send("transcript", ["id": id, "text": text]) },
      onRecording: { [weak self] sound in
        self?.send(
          "recording",
          ["id": id, "bytes": FlutterStandardTypedData(bytes: sound), "type": Recording.type])
      },
      onEnd: { [weak self] error in self?.dictationEnded(id: id, error) })
    do {
      try dictation.start()
    } catch {
      return fail(pending, error.localizedDescription)
    }
    pendingStart = nil
    active = ActiveDictation(id: id, dictation: dictation)
    pending.result(nil)
  }

  private func dictationEnded(id: Int, _ error: VoiceError?) {
    let stopResults = active?.stopResults ?? []
    active = nil
    if let error { send("error", ["id": id, "message": error.message]) }
    sendEnded(id)
    stopResults.forEach { $0(nil) }
  }

  /// Completes after the last words and `ended` have been sent.
  private func stop(_ result: @escaping FlutterResult) {
    stopPlayback()
    cancelPendingStart()
    guard active != nil else { return result(nil) }
    active?.stopResults.append(result)
    active?.dictation.stop(asked: true)
  }

  /// Ends listening or reading aloud. Only when neither is going on does this give up on
  /// `prepare`, which may continue in the background of both.
  private func cancel() {
    // Dart may have sent this before it heard that listening or reading ended by itself.
    let endsSession =
      playback != nil || pendingStart != nil || active != nil || unhandledEnds > 0
    stopPlayback()
    cancelPendingStart()
    if let active {
      active.dictation.cancel()
      dictationEnded(id: active.id, nil)
    }
    if !endsSession { abandonPreparations() }
  }

  private func abandonPreparations() {
    guard !pendingPreparations.isEmpty else { return }
    let preparations = pendingPreparations.values
    pendingPreparations = [:]
    speech.cancelLoading()
    preparations.forEach { $0(Self.error("cancelled", "Preparing speech recognition was cancelled.")) }
  }

  private func cancelPendingStart() {
    guard let pending = pendingStart else { return }
    pendingStart = nil
    pending.stopWaitingForActivation()
    pending.result(nil)
    sendEnded(pending.id)
  }

  private func fail(_ pending: PendingStart, _ message: String) {
    pendingStart = nil
    pending.stopWaitingForActivation()
    pending.result(Self.error("voice_unavailable", message))
  }

  // MARK: Playback

  private func speak(id: Int, text: String, _ result: FlutterResult) {
    // This includes a stopped dictation that is still recognizing its last words.
    guard pendingStart == nil, active == nil else {
      return result(Self.error("listening", "Wait until dictation has finished before using read aloud."))
    }
    stopPlayback()
    guard let voice = SpokenLanguage.voice(for: text) else {
      return result(
        Self.error(
          "voice_unavailable",
          "No voice is installed on this Mac. Add one in System Settings > Accessibility."))
    }
    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = voice
    playback = (id, utterance)
    result(nil)
    if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      playbackEnded(utterance)
    } else {
      synthesizer.speak(utterance)
    }
  }

  private func stopPlayback() {
    guard let utterance = playback?.utterance else { return }
    synthesizer.stopSpeaking(at: .immediate)
    playbackStopped = .now()
    playbackEnded(utterance)
  }

  private func playbackEnded(_ utterance: AVSpeechUtterance) {
    guard let playback, playback.utterance === utterance else { return }
    self.playback = nil
    sendEnded(playback.id)
  }

  // MARK: Messages

  private func send(_ method: String, _ arguments: [String: Any]) {
    channel.invokeMethod(method, arguments: arguments)
  }

  private func sendEnded(_ id: Int) {
    unhandledEnds += 1
    channel.invokeMethod("ended", arguments: ["id": id]) { [weak self] _ in
      self?.unhandledEnds -= 1
    }
  }

  private static var invalidArguments: FlutterError {
    error("invalid_arguments", "Voice could not start. Restart Flawlezz and try again.")
  }

  private static func error(_ code: String, _ message: String) -> FlutterError {
    FlutterError(code: code, message: message, details: nil)
  }
}

/// Reports on the main thread when an utterance finishes or is cancelled.
private final class SynthesizerDelegate: NSObject, AVSpeechSynthesizerDelegate {
  var onEnd: ((AVSpeechUtterance) -> Void)?

  func speechSynthesizer(_: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    DispatchQueue.main.async { self.onEnd?(utterance) }
  }

  func speechSynthesizer(_: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    DispatchQueue.main.async { self.onEnd?(utterance) }
  }
}

/// Chooses a voice by the language of the text itself.
enum SpokenLanguage {
  /// Prefers the learner's own region, such as British English, and a downloaded higher quality
  /// voice over the system default.
  static func voice(for text: String) -> AVSpeechSynthesisVoice? {
    let voices = AVSpeechSynthesisVoice.speechVoices()
    let language = tag(for: text, among: Set(voices.map(\.language)))
    guard let standard = AVSpeechSynthesisVoice(language: language) ?? voices.first else {
      return nil
    }
    return voices
      .filter { $0.language == standard.language && $0.quality.rawValue > standard.quality.rawValue }
      .max { $0.quality.rawValue < $1.quality.rawValue } ?? standard
  }

  /// The language tag to read `text` in, limited to languages that have a voice. Text without
  /// recognizable words, such as a formula, uses the learner's own language.
  static func tag(
    for text: String, among available: Set<String>,
    preferred: [String] = Locale.preferredLanguages
  ) -> String {
    let languages = Set(available.map(language))
    let recognizer = NLLanguageRecognizer()
    recognizer.languageConstraints = languages.map(NLLanguage.init(rawValue:))
    recognizer.processString(text)
    let spoken =
      recognizer.dominantLanguage?.rawValue
      ?? preferred.map(language).first(where: languages.contains) ?? "en"
    // A bare language such as "en" lets the system choose its default region.
    let region = preferred.first { available.contains($0) && language($0) == spoken }
    if let region { return region }
    switch spoken {
    case "zh-Hans": return "zh-CN"
    case "zh-Hant": return "zh-TW"
    default: return spoken
    }
  }

  /// The name NaturalLanguage uses, which only tells Chinese scripts apart.
  private static func language(_ tag: String) -> String {
    let language = Locale(identifier: tag).language
    let code = language.languageCode?.identifier ?? tag
    guard code == "zh" else { return code }
    let isTraditional =
      language.script == .hanTraditional || ["TW", "HK", "MO"].contains(language.region?.identifier)
    return isTraditional ? "zh-Hant" : "zh-Hans"
  }
}
