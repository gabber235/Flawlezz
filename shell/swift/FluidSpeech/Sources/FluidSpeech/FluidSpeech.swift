// Fluid Speech Pro through FluidAudio on the Neural Engine, as plain C functions for the Rust
// shell (shell/src/voice/fluid.rs).
//
// The shell captures audio itself (16 kHz mono f32) and feeds it here. Calls block the calling
// Rust thread on a semaphore while Swift concurrency does the work; they are never called from
// the Swift cooperative pool. Text and problems come back as strings Swift allocates with strdup
// and the shell frees with flawlezz_fluid_free.

import CoreML
import FluidAudio
import Foundation

/// Runs an async throwing body to completion from a plain thread.
private func blocking<T>(_ body: @escaping () async throws -> T) -> Result<T, Error> {
  let done = DispatchSemaphore(value: 0)
  var result: Result<T, Error>?
  Task.detached {
    do {
      result = .success(try await body())
    } catch {
      result = .failure(error)
    }
    done.signal()
  }
  done.wait()
  return result!
}

/// Hands a problem to the shell through its out parameter.
private func tell(_ problem: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?, _ text: String) {
  problem?.pointee = strdup(text)
}

/// FluidAudio refuses less than a second of audio, both for a preview and at the end.
private let shortest = 16_000

private final class Model {
  let manager: AsrManager
  init(manager: AsrManager) { self.manager = manager }
}

private final class Session {
  let session: ParakeetIncrementalSession
  var accepted = 0
  init(session: ParakeetIncrementalSession) { self.session = session }
}

/// True when this Mac can run the model: its 8 bit encoder needs the Core ML of macOS 15.
@_cdecl("flawlezz_fluid_available")
public func flawlezzFluidAvailable() -> Bool {
  if #available(macOS 15.0, *) {
    return true
  }
  return false
}

/// Loads the model folder onto the Neural Engine. The first load on a Mac compiles the model for
/// the Neural Engine, which takes about a minute; later loads take a fraction of a second.
/// Returns a model handle, or null with a problem.
@_cdecl("flawlezz_fluid_load")
public func flawlezzFluidLoad(_ folder: UnsafePointer<CChar>, _ problem: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?) -> UnsafeMutableRawPointer? {
  let directory = URL(fileURLWithPath: String(cString: folder), isDirectory: true)
  let loaded = blocking { () -> AsrManager in
    let configuration = MLModelConfiguration()
    // The Neural Engine keeps recognition off the CPU, which builds can fill completely.
    configuration.computeUnits = .cpuAndNeuralEngine
    let models = try await AsrModels.load(from: directory, configuration: configuration, version: .fluidParakeetPro)
    let manager = AsrManager()
    try await manager.initialize(models: models)
    return manager
  }
  switch loaded {
  case .success(let manager):
    return Unmanaged.passRetained(Model(manager: manager)).toOpaque()
  case .failure(let error):
    tell(problem, "\(error)")
    return nil
  }
}

@_cdecl("flawlezz_fluid_unload")
public func flawlezzFluidUnload(_ model: UnsafeMutableRawPointer) {
  Unmanaged<Model>.fromOpaque(model).release()
}

/// Starts a turn on a loaded model. Returns a session handle, or null with a problem.
@_cdecl("flawlezz_fluid_open")
public func flawlezzFluidOpen(_ model: UnsafeMutableRawPointer, _ problem: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?) -> UnsafeMutableRawPointer? {
  let manager = Unmanaged<Model>.fromOpaque(model).takeUnretainedValue().manager
  switch blocking({ try await manager.makeIncrementalSession() }) {
  case .success(let session):
    return Unmanaged.passRetained(Session(session: session)).toOpaque()
  case .failure(let error):
    tell(problem, "\(error)")
    return nil
  }
}

/// Adds the samples captured since the last call. Returns false with a problem.
@_cdecl("flawlezz_fluid_append")
public func flawlezzFluidAppend(_ handle: UnsafeMutableRawPointer, _ samples: UnsafePointer<Float>, _ count: Int, _ problem: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?) -> Bool {
  guard count > 0 else { return true }
  let session = Unmanaged<Session>.fromOpaque(handle).takeUnretainedValue()
  let copied = Array(UnsafeBufferPointer(start: samples, count: count))
  if case .failure(let error) = blocking({ try await session.session.append(copied) }) {
    tell(problem, "\(error)")
    return false
  }
  session.accepted += count
  return true
}

/// The whole turn's text so far, or null: with a problem when recognition failed, without one
/// when there is under a second of audio yet.
@_cdecl("flawlezz_fluid_preview")
public func flawlezzFluidPreview(_ handle: UnsafeMutableRawPointer, _ problem: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?) -> UnsafeMutablePointer<CChar>? {
  let session = Unmanaged<Session>.fromOpaque(handle).takeUnretainedValue()
  guard session.accepted >= shortest else { return nil }
  switch blocking({ try await session.session.preview() }) {
  case .success(let result):
    return strdup(result.text)
  case .failure(let error):
    tell(problem, "\(error)")
    return nil
  }
}

/// The turn's final text, or null as for a preview. The session can only be closed afterwards.
@_cdecl("flawlezz_fluid_finish")
public func flawlezzFluidFinish(_ handle: UnsafeMutableRawPointer, _ problem: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?) -> UnsafeMutablePointer<CChar>? {
  let session = Unmanaged<Session>.fromOpaque(handle).takeUnretainedValue()
  guard session.accepted >= shortest else { return nil }
  switch blocking({ try await session.session.finish() }) {
  case .success(let result):
    return strdup(result.text)
  case .failure(let error):
    tell(problem, "\(error)")
    return nil
  }
}

@_cdecl("flawlezz_fluid_close")
public func flawlezzFluidClose(_ handle: UnsafeMutableRawPointer) {
  Unmanaged<Session>.fromOpaque(handle).release()
}

/// Frees a string this library returned.
@_cdecl("flawlezz_fluid_free")
public func flawlezzFluidFree(_ text: UnsafeMutablePointer<CChar>?) {
  free(text)
}
