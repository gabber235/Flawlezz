// swift-tools-version: 6.0
// Fluid Speech Pro on the Neural Engine, as a static library for the Rust shell
// (shell/src/voice/fluid.rs). shell/build.rs builds it.

import PackageDescription

let package = Package(
  name: "FluidSpeech",
  // FluidAudio needs macOS 14, as does the app (MACOSX_DEPLOYMENT_TARGET), so the linker sees no
  // newer objects. The model itself needs macOS 15, which flawlezz_fluid_available checks.
  platforms: [.macOS(.v14)],
  products: [
    .library(name: "FluidSpeech", type: .static, targets: ["FluidSpeech"])
  ],
  dependencies: [
    // The FluidVoice fork: upstream FluidAudio has no Fluid Speech Pro model version. Pinned to the
    // commit measured on the developer's Mac, so an update is a deliberate change.
    .package(url: "https://github.com/altic-dev/FluidAudio.git", revision: "386f7195670b77f2954c7ee143ec63fcb50b6c3b")
  ],
  targets: [
    .target(
      name: "FluidSpeech",
      dependencies: [.product(name: "FluidAudio", package: "FluidAudio")],
      swiftSettings: [.swiftLanguageMode(.v5)]
    )
  ]
)
