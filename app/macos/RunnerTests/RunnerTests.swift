import AVFoundation
import FlutterMacOS
import Testing

@testable import Flawlezz

/// Recognition itself needs the model. SpeechPipeline runs that on sound files.
struct SpeechInputTests {
  private func tone(rate: Double, channels: AVAudioChannelCount, seconds: Double) throws
    -> AVAudioPCMBuffer
  {
    let format = try #require(
      AVAudioFormat(standardFormatWithSampleRate: rate, channels: channels))
    let count = AVAudioFrameCount(rate * seconds)
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count))
    buffer.frameLength = count
    let data = try #require(buffer.floatChannelData)
    // Only the last channel has sound, as with a microphone on an audio interface.
    for frame in 0..<Int(count) {
      data[Int(channels) - 1][frame] = Float(sin(2 * .pi * 440 * Double(frame) / rate)) * 0.5
    }
    return buffer
  }

  private func loudness(_ samples: [Float]) -> Float {
    (samples.reduce(0) { $0 + $1 * $1 } / Float(samples.count)).squareRoot()
  }

  @Test(arguments: [(48_000.0, 2), (44_100.0, 1), (16_000.0, 1), (8_000.0, 1)])
  func convertsTheWholeTurnToSpeechSamples(rate: Double, channels: Int) throws {
    let input = SpeechInput()
    for _ in 0..<10 {
      input.append(try tone(rate: rate, channels: AVAudioChannelCount(channels), seconds: 0.1))
    }
    input.close()
    let samples = input.takeSamples()
    #expect(abs(samples.count - SpeechInput.sampleRate) < 50)
    #expect(abs(loudness(samples) - 0.3536 / Float(channels)) < 0.02)
    #expect(!input.failed)
  }

  @Test(arguments: [
    (AVAudioCommonFormat.pcmFormatFloat32, true), (.pcmFormatInt16, true),
    (.pcmFormatInt16, false), (.pcmFormatInt32, true), (.pcmFormatInt32, false),
  ])
  func averagesTheChannelsOfEverySampleLayout(
    sample: AVAudioCommonFormat, interleaved: Bool
  ) throws {
    let format = try #require(
      AVAudioFormat(
        commonFormat: sample, sampleRate: 16_000, channels: 2, interleaved: interleaved))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 16_000))
    let source = try tone(rate: 16_000, channels: 2, seconds: 1)
    try #require(AVAudioConverter(from: source.format, to: format)).convert(to: buffer, from: source)

    let input = SpeechInput()
    input.append(buffer)
    input.close()
    let samples = input.takeSamples()
    #expect(!input.failed)
    #expect(abs(samples.count - SpeechInput.sampleRate) < 50)
    #expect(abs(loudness(samples) - 0.3536 / 2) < 0.01)
  }

  @Test func aNewMicrophoneFormatContinuesTheSameTurn() throws {
    let input = SpeechInput()
    input.append(try tone(rate: 48_000, channels: 2, seconds: 0.5))
    input.append(try tone(rate: 24_000, channels: 1, seconds: 0.5))
    input.close()
    #expect(abs(input.takeSamples().count - SpeechInput.sampleRate) < 50)
  }

  @Test func closingKeepsEarlierAudioAndRefusesLaterAudio() async throws {
    let input = SpeechInput()
    input.append(try tone(rate: 16_000, channels: 1, seconds: 0.25))
    input.close()
    input.append(try tone(rate: 16_000, channels: 1, seconds: 0.25))
    for await _ in input.arrivals {}
    #expect(abs(input.takeSamples().count - 4_000) < 50)
  }
}

struct SpokenLanguageTests {
  private let voices: Set = ["en-US", "en-GB", "nl-NL", "nl-BE", "fr-FR", "zh-CN", "zh-TW"]

  @Test(arguments: [
    ("De bal valt recht naar beneden, omdat niets hem tegenhoudt.", "nl"),
    ("What happens to the ball when the train brakes?", "en-GB"),
    ("Pourquoi la balle tombe-t-elle tout droit ?", "fr"),
    ("球为什么会往下掉？", "zh-CN"),
  ])
  func followsTheTextAndTheLearnersRegion(text: String, expected: String) {
    #expect(SpokenLanguage.tag(for: text, among: voices, preferred: ["en-GB"]) == expected)
  }

  @Test func textWithoutWordsUsesTheLearnersLanguage() {
    #expect(SpokenLanguage.tag(for: "42", among: voices, preferred: ["nl-NL"]) == "nl-NL")
  }

  @Test(arguments: [
    (["en-NL"], "en"),
    (["fy-NL", "nl-NL"], "nl-NL"),
    (["zh-Hant-NL"], "zh-TW"),
    (["fy-NL"], "en"),
  ])
  func aLearnersRegionWithoutAVoiceKeepsTheLanguage(preferred: [String], expected: String) {
    #expect(SpokenLanguage.tag(for: "42", among: voices, preferred: preferred) == expected)
  }
}

@MainActor
struct VoiceChannelTests {
  private let dart = FakeDart()
  private let voice: VoiceChannel

  init() {
    // The model never arrives, so preparing goes on until it is cancelled.
    let speech = FluidSpeech {
      try await Task.sleep(for: .seconds(600))
      throw CancellationError()
    }
    voice = VoiceChannel(messenger: dart, speech: speech)
  }

  @Test func cancelWithoutASessionGivesUpOnPreparing() {
    let preparing = dart.call("prepare")
    #expect(preparing.errorCode == nil)
    _ = dart.call("cancel")
    #expect(preparing.errorCode == "cancelled")
  }

  @Test func stoppingReadAloudLeavesPreparingAlone() {
    let preparing = dart.call("prepare")
    // Without words, reading ends at once and makes no sound. Dart has not heard that yet.
    _ = dart.call("speak", ["id": 1, "text": " "])
    #expect(dart.received == ["ended"])
    _ = dart.call("cancel")
    #expect(!preparing.isAnswered)

    dart.handleReceived()
    _ = dart.call("cancel")
    #expect(preparing.errorCode == "cancelled")
  }

  @Test func cancellingAStartLeavesPreparingAlone() {
    let preparing = dart.call("prepare")
    let starting = dart.call("start", ["id": 1])
    _ = dart.call("cancel")
    #expect(starting.isAnswered)
    #expect(dart.received == ["ended"])
    #expect(!preparing.isAnswered)
  }
}

/// The Dart side of the voice channel.
private final class FakeDart: NSObject, FlutterBinaryMessenger {
  final class Answer {
    var isAnswered = false
    var errorCode: String?
  }

  private let codec = FlutterStandardMethodCodec.sharedInstance()
  private var handler: FlutterBinaryMessageHandler?
  private var replies: [FlutterBinaryReply] = []
  private(set) var received: [String] = []

  func call(_ method: String, _ arguments: [String: Any]? = nil) -> Answer {
    let answer = Answer()
    let call = FlutterMethodCall(methodName: method, arguments: arguments)
    handler?(codec.encode(call)) { [codec] envelope in
      answer.isAnswered = true
      answer.errorCode = envelope.flatMap { codec.decodeEnvelope($0) as? FlutterError }?.code
    }
    return answer
  }

  /// Answers the messages from Swift, as Dart does once it has handled them.
  func handleReceived() {
    replies.forEach { $0(codec.encodeSuccessEnvelope(nil)) }
    replies = []
  }

  func send(onChannel channel: String, message: Data?) {
    send(onChannel: channel, message: message, binaryReply: nil)
  }

  func send(onChannel channel: String, message: Data?, binaryReply callback: FlutterBinaryReply?) {
    if let message { received.append(codec.decodeMethodCall(message).method) }
    if let callback { replies.append(callback) }
  }

  func setMessageHandlerOnChannel(
    _ channel: String, binaryMessageHandler handler: FlutterBinaryMessageHandler?
  ) -> FlutterBinaryMessengerConnection {
    self.handler = handler
    return 1
  }

  func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) { handler = nil }
}
