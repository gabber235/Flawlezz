// swift-tools-version: 6.0
// Runs the app's speech recognition on sound files, without the app or a microphone.
//
//   say -v Xander -o /tmp/dutch.aiff "De bal valt naar beneden."
//   env -i HOME="$HOME" PATH=/usr/bin:/bin:/usr/sbin:/sbin \
//     swift run -c release --package-path app/macos/RunnerTests/SpeechPipeline \
//     SpeechPipeline MODEL_FOLDER /tmp/dutch.aiff
//
// The clean environment avoids the project shell's C++ compiler, which cannot use Xcode's SDK.

import PackageDescription

let package = Package(
  name: "SpeechPipeline",
  platforms: [.macOS(.v14)],
  dependencies: [
    // Keep this the same as the revision the app links.
    .package(
      url: "https://github.com/altic-dev/FluidAudio.git",
      revision: "386f7195670b77f2954c7ee143ec63fcb50b6c3b")
  ],
  targets: [
    // FluidSpeech.swift is a link to the app's own file.
    .executableTarget(
      name: "SpeechPipeline",
      dependencies: [.product(name: "FluidAudio", package: "FluidAudio")],
      swiftSettings: [.swiftLanguageMode(.v5)])
  ]
)
