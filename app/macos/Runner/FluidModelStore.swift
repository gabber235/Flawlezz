import CryptoKit
import Foundation

/// The Fluid Speech Pro model on this Mac.
enum FluidModelStore {
  /// Whether this Mac can run the model. Its 8 bit encoder needs the Core ML of macOS 15.
  static var isSupported: Bool {
    if #available(macOS 15, *) { return true }
    return false
  }

  /// The folder with the complete, verified model.
  ///
  /// Verifies every file on each call, which reads 650 MB from disk, so call it once per model
  /// load. Downloads what is missing or damaged first. Concurrent calls take turns, so files are
  /// downloaded once. Cancelling the caller stops its download. After a cancellation or failure,
  /// the next call continues with what already arrived.
  static func directory() async throws -> URL {
    guard isSupported else { throw FluidModelError.requiresNewerMacOS }
    return try await installer.install()
  }

  /// The folder with the complete, verified model, without ever downloading. Throws
  /// `FluidModelError.notInstalled` when a file is missing, damaged or from another revision.
  /// Reads every file, like `directory()`.
  static func verifiedDirectory() async throws -> URL {
    guard isSupported else { throw FluidModelError.requiresNewerMacOS }
    return try await installer.verify()
  }

  /// The model folder if an earlier installation finished. Never downloads or verifies.
  static var installedDirectory: URL? {
    FileManager.default.fileExists(atPath: destination.path) ? destination : nil
  }

  // Inside the app's sandbox container.
  private static let destination = URL.applicationSupportDirectory
    .appending(path: "Flawlezz/voice/fluid-speech-pro-coreml", directoryHint: .isDirectory)

  private static let installer = ModelInstaller(
    manifest: .fluidSpeechPro,
    destination: destination,
    fetch: ModelDownload.bytes,
    progress: { fraction in
      NotificationCenter.default.post(name: downloadProgressed, object: fraction)
    })

  /// Posted from any thread while files download. The object is the part of the model that is
  /// here, as a `Double` from 0 to 1.
  static let downloadProgressed = Notification.Name("FluidModelStore.downloadProgressed")
}

enum FluidModelError: LocalizedError {
  case requiresNewerMacOS
  case notInstalled
  case downloadFailed(file: String, underlying: Error)
  case unexpectedResponse(status: Int)
  case damagedDownload(file: String)
  case notEnoughSpace(bytes: Int)

  var errorDescription: String? {
    switch self {
    case .requiresNewerMacOS:
      "Multilingual dictation needs macOS 15 or newer."
    case .notInstalled:
      "The speech model is missing or incomplete. Start dictation again to download it."
    case .downloadFailed(_, let underlying):
      "The speech model could not be downloaded: \(underlying.localizedDescription) "
        + "Try again to continue the download."
    case .unexpectedResponse(let status):
      "The download server answered with status \(status)."
    case .damagedDownload(let file):
      "A speech model file arrived damaged (\(file)). Try again to download it."
    case .notEnoughSpace(let bytes):
      "Free up \(Int64(bytes).formatted(.byteCount(style: .file))) on your Mac, then try again."
    }
  }
}

/// Puts the files of a manifest in `destination`. The folder appears there only once every file
/// is verified; until then the files collect in a `.partial` folder beside it.
actor ModelInstaller {
  /// Returns the bytes of `url` in `range`, exactly as many as asked for.
  typealias Fetch = @Sendable (_ url: URL, _ range: Range<Int>) async throws -> Data

  /// Bounds memory use, and how much an interrupted download repeats.
  private static let segment = 16 << 20

  private let manifest: ModelManifest
  private let destination: URL
  private let staging: URL
  private let fetch: Fetch
  private let progress: @Sendable (Double) -> Void
  /// The latest operation. Each waits for the one before it, so only one touches the files.
  private var latest: Task<Void, Error>?

  /// `progress` hears which part of the model is here, from 0 to 1, while files download.
  init(
    manifest: ModelManifest, destination: URL, fetch: @escaping Fetch,
    progress: @escaping @Sendable (Double) -> Void = { _ in }
  ) {
    self.manifest = manifest
    self.destination = destination
    staging = destination.appendingPathExtension("partial")
    self.fetch = fetch
    self.progress = progress
  }

  func install() async throws -> URL {
    try await inTurn { try await self.placeVerifiedFiles() }
    return destination
  }

  /// Returns `destination` if every file in it is intact. Never fetches or changes anything.
  func verify() async throws -> URL {
    try await inTurn {
      guard try self.isInstalled() else { throw FluidModelError.notInstalled }
    }
    return destination
  }

  /// Runs `operation` once earlier ones have ended. Cancelling the caller cancels only its own.
  private func inTurn(_ operation: @escaping @Sendable () async throws -> Void) async throws {
    let previous = latest
    let task = Task {
      _ = await previous?.result
      try Task.checkCancellation()
      try await operation()
    }
    latest = task
    try await withTaskCancellationHandler {
      try await task.value
    } onCancel: {
      task.cancel()
    }
  }

  private nonisolated func isInstalled() throws -> Bool {
    try manifest.files.allSatisfy { try Self.isIntact($0, in: destination) }
  }

  private nonisolated func placeVerifiedFiles() async throws {
    if try isInstalled() { return }

    let disk = FileManager.default
    try disk.createDirectory(at: staging, withIntermediateDirectories: true)
    let total = manifest.files.reduce(0) { $0 + $1.size }
    var ready = 0
    for file in manifest.files {
      defer { ready += file.size }
      if try Self.isIntact(file, in: staging) { continue }
      let staged = staging.appending(path: file.path)
      try disk.createDirectory(
        at: staged.deletingLastPathComponent(), withIntermediateDirectories: true)
      if try Self.isIntact(file, in: destination) {
        if disk.fileExists(atPath: staged.path) { try disk.removeItem(at: staged) }
        try disk.copyItem(at: destination.appending(path: file.path), to: staged)
      } else {
        let before = ready
        try checkSpace(for: total - before - (Self.size(of: staged) ?? 0))
        try await download(file, to: staged) { [progress] received in
          progress(Double(before + received) / Double(total))
        }
      }
    }

    // The model can be downloaded again, so it does not belong in backups.
    var folder = staging
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try folder.setResourceValues(values)
    try Task.checkCancellation()

    if disk.fileExists(atPath: destination.path) {
      _ = try disk.replaceItemAt(destination, withItemAt: staging)
    } else {
      try disk.moveItem(at: staging, to: destination)
    }
  }

  private nonisolated func checkSpace(for bytes: Int) throws {
    let key = URLResourceKey.volumeAvailableCapacityForImportantUsageKey
    // Some volumes do not know. Then writing fails when they are full.
    guard let free = try staging.resourceValues(forKeys: [key])
      .volumeAvailableCapacityForImportantUsage, free > 0
    else { return }
    if free < Int64(bytes) { throw FluidModelError.notEnoughSpace(bytes: bytes) }
  }

  /// Continues after the bytes an earlier attempt left in `staged`.
  private nonisolated func download(
    _ file: ModelManifest.File, to staged: URL, report: (Int) -> Void
  ) async throws {
    let disk = FileManager.default
    var received = try Self.size(of: staged) ?? 0
    if received == 0 || received >= file.size {
      try Data().write(to: staged)
      received = 0
    }
    let output = try FileHandle(forWritingTo: staged)
    defer { try? output.close() }
    try output.seekToEnd()

    let url = manifest.source.appending(path: file.path)
    while received < file.size {
      report(received)
      try Task.checkCancellation()
      let range = received..<min(received + Self.segment, file.size)
      let bytes: Data
      do {
        bytes = try await fetch(url, range)
      } catch {
        // A cancelled request fails with its own error.
        try Task.checkCancellation()
        throw FluidModelError.downloadFailed(file: file.path, underlying: error)
      }
      try output.write(contentsOf: bytes)
      received += bytes.count
    }

    guard try Self.isIntact(file, in: staging) else {
      try disk.removeItem(at: staged)
      throw FluidModelError.damagedDownload(file: file.path)
    }
  }

  private static func isIntact(_ file: ModelManifest.File, in folder: URL) throws -> Bool {
    let url = folder.appending(path: file.path)
    guard try size(of: url) == file.size else { return false }
    let input = try FileHandle(forReadingFrom: url)
    defer { try? input.close() }
    var hash = SHA256()
    // The pool frees each chunk before the next is read.
    while try autoreleasepool(invoking: {
      try Task.checkCancellation()
      guard let chunk = try input.read(upToCount: 4 << 20), !chunk.isEmpty else { return false }
      hash.update(data: chunk)
      return true
    }) {}
    return hash.finalize().map { String(format: "%02x", $0) }.joined() == file.sha256
  }

  /// Nil when there is no file at `url`.
  private static func size(of url: URL) throws -> Int? {
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    return try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int
  }
}

/// Reads byte ranges of public files over HTTPS.
enum ModelDownload {
  private static let attempts = 3

  private static let session: URLSession = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.urlCache = nil
    return URLSession(configuration: configuration)
  }()

  /// Repeats a request after a dropped connection or a busy server, since a full download takes
  /// minutes and dozens of requests.
  @Sendable static func bytes(of url: URL, in range: Range<Int>) async throws -> Data {
    var attempt = 1
    while true {
      do {
        return try await request(url, range)
      } catch where attempt < attempts && isTemporary(error) {
        try await Task.sleep(for: .seconds(attempt))
        attempt += 1
      }
    }
  }

  private static func request(_ url: URL, _ range: Range<Int>) async throws -> Data {
    var request = URLRequest(url: url)
    request.setValue("bytes=\(range.lowerBound)-\(range.upperBound - 1)", forHTTPHeaderField: "Range")
    let (data, response) = try await session.data(for: request)
    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard status == 206 else { throw FluidModelError.unexpectedResponse(status: status) }
    guard data.count == range.count else { throw URLError(.networkConnectionLost) }
    return data
  }

  private static func isTemporary(_ error: Error) -> Bool {
    switch error {
    case FluidModelError.unexpectedResponse(let status): status == 429 || status >= 500
    case let error as URLError:
      [.timedOut, .networkConnectionLost, .cannotConnectToHost, .dnsLookupFailed].contains(error.code)
    default: false
    }
  }
}
