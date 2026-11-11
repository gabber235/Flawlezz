// Throwaway spike. Streams wav files into Apple SpeechAnalyzer (SpeechTranscriber) at
// real time pace and logs every volatile and final result with its wall clock lag.
// Usage: swift stt/apple.swift <locale> <file.wav>...   Output: JSON lines on stdout.
import AVFoundation
import Foundation
import Speech

func log(_ obj: [String: Any]) {
  let d = try! JSONSerialization.data(withJSONObject: obj)
  print(String(data: d, encoding: .utf8)!); fflush(stdout)
}

let args = CommandLine.arguments
let locale = Locale(identifier: args[1])
let files = Array(args.dropFirst(2))

// MODULE=dictation uses DictationTranscriber (the only Apple module with Dutch); default SpeechTranscriber.
let dictation = ProcessInfo.processInfo.environment["MODULE"] == "dictation"
func makeModule() -> any SpeechModule {
  dictation
    ? DictationTranscriber(locale: locale, contentHints: [], transcriptionOptions: [], reportingOptions: [.volatileResults, .frequentFinalization], attributeOptions: [.audioTimeRange])
    : SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [.volatileResults, .fastResults], attributeOptions: [.audioTimeRange])
}
let probe = makeModule()
if let req = try await AssetInventory.assetInstallationRequest(supporting: [probe]) {
  FileHandle.standardError.write("installing speech assets\n".data(using: .utf8)!)
  try await req.downloadAndInstall()
}

for path in files {
  let transcriber = makeModule()
  let analyzer = SpeechAnalyzer(modules: [transcriber])
  let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])!
  let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
  let converter = AVAudioConverter(from: file.processingFormat, to: format)!
  let (stream, cont) = AsyncStream<AnalyzerInput>.makeStream()
  let t0 = Date()
  var fedSec = 0.0
  let collector = Task {
    let results: AsyncThrowingStream<(AttributedString, Bool, CMTimeRange), Error> = {
      if let t = transcriber as? DictationTranscriber { return AsyncThrowingStream { c in Task { do { for try await r in t.results { c.yield((r.text, r.isFinal, r.range)) }; c.finish() } catch { c.finish(throwing: error) } } } }
      let t = transcriber as! SpeechTranscriber
      return AsyncThrowingStream { c in Task { do { for try await r in t.results { c.yield((r.text, r.isFinal, r.range)) }; c.finish() } catch { c.finish(throwing: error) } } }
    }()
    for try await (text, isFinal, range) in results {
      struct R { let text: AttributedString; let isFinal: Bool; let range: CMTimeRange }
      let r = R(text: text, isFinal: isFinal, range: range)
      let wall = Date().timeIntervalSince(t0)
      let end = r.range.end.seconds
      var words: [[String: Any]] = []
      if r.isFinal {
        for run in r.text.runs {
          if let tr = run.audioTimeRange {
            words.append(["w": String(r.text[run.range].characters), "s": tr.start.seconds, "e": tr.end.seconds])
          }
        }
      }
      log(["file": path, "wall": wall, "fed": fedSec, "audioEnd": end.isFinite ? end : -1, "final": r.isFinal, "text": String(r.text.characters), "words": words])
    }
  }
  try await analyzer.start(inputSequence: stream)
  let chunk = AVAudioFrameCount(file.processingFormat.sampleRate * 0.1)  // 100 ms
  while file.framePosition < file.length {
    let inBuf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: chunk)!
    try file.read(into: inBuf, frameCount: chunk)
    let outBuf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(Double(inBuf.frameLength) * format.sampleRate / file.processingFormat.sampleRate) + 32)!
    var done = false
    var err: NSError?
    converter.convert(to: outBuf, error: &err) { _, status in
      if done { status.pointee = .noDataNow; return nil }
      done = true; status.pointee = .haveData; return inBuf
    }
    cont.yield(AnalyzerInput(buffer: outBuf))
    fedSec += Double(inBuf.frameLength) / file.processingFormat.sampleRate
    // keep real time pace: wait until wall clock catches up with fed audio
    let ahead = fedSec - Date().timeIntervalSince(t0)
    if ahead > 0 { try await Task.sleep(nanoseconds: UInt64(ahead * 1e9)) }
  }
  let audioDone = Date().timeIntervalSince(t0)
  cont.finish()
  try await analyzer.finalizeAndFinishThroughEndOfInput()
  _ = try? await collector.value
  log(["file": path, "event": "done", "audioDone": audioDone, "finishedAt": Date().timeIntervalSince(t0)])
}
