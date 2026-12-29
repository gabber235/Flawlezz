import CryptoKit
import Foundation
import os
import Testing

@testable import Flawlezz

/// Serves files from memory and records what was asked for.
private actor Server {
  var files: [String: Data]
  var failing = false
  var stalling = false
  private(set) var requests: [(file: String, range: Range<Int>)] = []

  init(_ files: [String: Data]) { self.files = files }

  func fail(_ failing: Bool) { self.failing = failing }
  func stall(_ stalling: Bool) { self.stalling = stalling }
  func serve(_ data: Data, as name: String) { files[name] = data }

  func bytes(_ url: URL, _ range: Range<Int>) async throws -> Data {
    let name = url.lastPathComponent
    requests.append((name, range))
    if stalling { try await Task.sleep(for: .seconds(60)) }
    if failing { throw URLError(.notConnectedToInternet) }
    return files[name]!.subdata(in: range)
  }
}

final class ModelInstallerTests {
  private let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  private var destination: URL { root.appending(path: "model") }
  private var partial: URL { root.appending(path: "model.partial") }
  private let weights = Data((0..<1000).map { UInt8($0 % 251) })
  private let words = Data("words".utf8)
  private let server: Server
  private let manifest: ModelManifest
  private let installer: ModelInstaller

  init() {
    let server = Server(["weights.bin": weights, "words.json": words])
    self.server = server
    func file(_ path: String, _ data: Data) -> ModelManifest.File {
      let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
      return .init(path: path, size: data.count, sha256: hash)
    }
    manifest = ModelManifest(
      source: URL(string: "https://example.com/model")!,
      files: [file("Encoder.mlmodelc/weights.bin", weights), file("words.json", words)])
    installer = ModelInstaller(
      manifest: manifest,
      destination: root.appending(path: "model"),
      fetch: { try await server.bytes($0, $1) })
  }

  deinit { try? FileManager.default.removeItem(at: root) }

  private func write(_ data: Data, to url: URL) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url)
  }

  private func expectInstalled() throws {
    #expect(try Data(contentsOf: destination.appending(path: "Encoder.mlmodelc/weights.bin")) == weights)
    #expect(try Data(contentsOf: destination.appending(path: "words.json")) == words)
    #expect(!FileManager.default.fileExists(atPath: partial.path))
  }

  @Test func aDownloadTellsHowFarItIs() async throws {
    let heard = OSAllocatedUnfairLock(initialState: [Double]())
    let server = server
    let telling = ModelInstaller(
      manifest: manifest, destination: destination,
      fetch: { try await server.bytes($0, $1) },
      progress: { fraction in heard.withLock { $0.append(fraction) } })
    _ = try await telling.install()
    let fractions = heard.withLock { $0 }
    #expect(fractions.count == 2)
    #expect(fractions == fractions.sorted())
    #expect(fractions.allSatisfy { (0...1).contains($0) })
  }

  @Test func aFreshInstallDownloadsEveryFileOnceForConcurrentCallers() async throws {
    async let first = installer.install()
    async let second = installer.install()
    #expect(try await [first, second] == [destination, destination])
    try expectInstalled()
    #expect(await server.requests.map(\.file) == ["weights.bin", "words.json"])
  }

  @Test func aCompleteLocalModelNeedsNoNetwork() async throws {
    try write(weights, to: destination.appending(path: "Encoder.mlmodelc/weights.bin"))
    try write(words, to: destination.appending(path: "words.json"))
    _ = try await installer.install()
    #expect(await server.requests.isEmpty)
  }

  @Test func aDamagedFileIsReplacedAndTheGoodOneIsKept() async throws {
    var damaged = weights
    damaged[500] ^= 1
    try write(damaged, to: destination.appending(path: "Encoder.mlmodelc/weights.bin"))
    try write(words, to: destination.appending(path: "words.json"))
    _ = try await installer.install()
    try expectInstalled()
    #expect(await server.requests.map(\.file) == ["weights.bin"])
  }

  @Test func anInterruptedDownloadContinuesWhereItStopped() async throws {
    try write(weights.prefix(400), to: partial.appending(path: "Encoder.mlmodelc/weights.bin"))
    await server.fail(true)
    await #expect(throws: FluidModelError.self) { try await self.installer.install() }
    #expect(!FileManager.default.fileExists(atPath: destination.path))

    await server.fail(false)
    _ = try await installer.install()
    try expectInstalled()
    #expect(await server.requests.map(\.range) == [400..<1000, 400..<1000, 0..<5])
  }

  @Test(.timeLimit(.minutes(1)))
  func cancellingStopsTheDownloadAndARetryContinuesIt() async throws {
    try write(weights.prefix(400), to: partial.appending(path: "Encoder.mlmodelc/weights.bin"))
    await server.stall(true)
    let abandoned = Task { try await self.installer.install() }
    while await server.requests.isEmpty { try await Task.sleep(for: .milliseconds(5)) }

    let start = ContinuousClock.now
    abandoned.cancel()
    await server.stall(false)
    _ = try await installer.install()
    #expect(ContinuousClock.now - start < .seconds(10))
    await #expect(throws: CancellationError.self) { try await abandoned.value }
    try expectInstalled()
    #expect(await server.requests.map(\.range) == [400..<1000, 400..<1000, 0..<5])
  }

  @Test func verifyingAcceptsOnlyAnIntactModelAndNeverDownloads() async throws {
    await #expect(throws: FluidModelError.self) { try await self.installer.verify() }

    let installed = destination.appending(path: "Encoder.mlmodelc/weights.bin")
    try write(Data(count: 1000), to: installed)
    try write(words, to: destination.appending(path: "words.json"))
    await #expect(throws: FluidModelError.self) { try await self.installer.verify() }

    try write(weights, to: installed)
    #expect(try await installer.verify() == destination)
    #expect(await server.requests.isEmpty)
  }

  @Test func aDownloadWithTheWrongContentIsNeverInstalled() async throws {
    await server.serve(Data(count: 1000), as: "weights.bin")
    await #expect(throws: FluidModelError.self) { try await self.installer.install() }
    #expect(!FileManager.default.fileExists(atPath: destination.path))

    await server.serve(weights, as: "weights.bin")
    _ = try await installer.install()
    try expectInstalled()
  }
}
