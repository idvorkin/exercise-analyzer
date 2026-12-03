// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 098 (ea-w8o): writes one workout's motion file, a record at a time. Not thread-safe: the recorder calls it
//  on one queue. It never deletes a file.

import Foundation

public final class MotionLogWriter {
  public enum State: Equatable, Sendable {
    case writing
    /// Free space fell below the floor: nothing more is written.
    case lowStorage
    case failed(String)
    case closed
  }

  /// Motion stops well before the watch is full.
  public static let freeFloor: Int64 = 500_000_000
  /// A pause between batches longer than this is written down as a gap.
  public static let gapMicros: Int64 = 1_500_000
  /// How much recording, by sample time, a sudden stop of the watch may lose.
  public static let syncMicros: Int64 = 5_000_000

  /// The file being written: the one asked for, or the part that continues it.
  public let url: URL
  public private(set) var state: State = .writing
  public private(set) var bytes: Int
  public private(set) var samples: [MotionStream: Int] = [:]
  public private(set) var gaps = 0
  private let handle: FileHandle
  private let freeBytes: () -> Int64?
  private var lastMicros: [MotionStream: Int64] = [:]
  private var syncedMicros: Int64?

  /// A new file, or the same workout's file taken up again after a restart: a half-written last record is cut off,
  /// and the time since each stream's last sample becomes a gap. A file with any damage is left as it is and the
  /// workout goes on in the next part beside it. A file that is another workout's, or that the system cannot read, is refused.
  public init(
    url: URL, header: MotionLogHeader, freeBytes: @escaping () -> Int64?, nowMicros: Int64
  ) throws {
    self.freeBytes = freeBytes
    let fm = FileManager.default
    try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    var header = header
    var target = url
    var part = 1
    var whole: Int?
    var old: [MotionStream: Int64] = [:]
    while whole == nil, fm.fileExists(atPath: target.path) {
      let data = try Data(contentsOf: target, options: .mappedIfSafe)
      let walk: MotionLog.Walk
      let last: [MotionStream: Int64]
      do {
        (walk, last) = try MotionLog.resume(data)
      } catch is MotionLogError {
        // The header is damaged.
        part += 1
        target = MotionLog.part(part, of: url)
        continue
      }
      guard walk.header.workoutID == header.workoutID else { throw MotionLogError.badHeader }
      header.workoutStart = walk.header.workoutStart
      old.merge(last, uniquingKeysWith: max)
      if walk.tail == .damaged {
        part += 1
        target = MotionLog.part(part, of: url)
      } else {
        whole = walk.end
      }
    }
    self.url = target
    let head = try MotionLog.headerBytes(header)
    if whole == nil { try head.write(to: target, options: .atomic) }
    handle = try FileHandle(forUpdating: target)
    if let whole { try handle.truncate(atOffset: UInt64(whole)) }
    try handle.seekToEnd()
    bytes = whole ?? head.count
    try handle.synchronize()

    let start = Int64((header.workoutStart * 1_000_000).rounded())
    if header.accelerometerHz > 0 { lastMicros[.accelerometer] = start }
    if header.deviceMotionHz > 0 { lastMicros[.deviceMotion] = start }
    lastMicros.merge(old) { $1 }
    if whole != nil || part > 1 { markRestart(from: old.values.max() ?? start, to: nowMicros) }
  }

  private func markRestart(from stopped: Int64, to now: Int64) {
    for stream in MotionStream.allCases {
      guard let last = lastMicros[stream] else { continue }
      markPause(stream, until: stopped)
      lastMicros[stream] = max(last, stopped, now)
    }
    if now > stopped { append(MotionGap(startMicros: stopped, endMicros: now, reason: "restarted")) }
  }

  private func markPause(_ stream: MotionStream, until time: Int64) {
    guard let before = lastMicros[stream], time - before > Self.gapMicros else { return }
    append(MotionGap(startMicros: before, endMicros: time, reason: "no_samples", stream: stream))
  }

  public func append(_ batch: MotionBatch) {
    guard state == .writing, let first = batch.times.first, let last = batch.times.last else { return }
    markPause(batch.stream, until: first)
    if let free = freeBytes(), free < Self.freeFloor {
      append(MotionGap(startMicros: first, endMicros: first, reason: "low_storage"))
      if state == .writing { state = .lowStorage }
      return
    }
    do {
      write(try MotionLog.record(batch))
    } catch {
      state = .failed("\(error)")
    }
    guard state == .writing else { return }
    lastMicros[batch.stream] = last
    samples[batch.stream, default: 0] += batch.times.count
    let synced = syncedMicros ?? first
    syncedMicros = synced
    if last - synced >= Self.syncMicros {
      syncedMicros = last
      sync()
    }
  }

  public func append(_ gap: MotionGap) {
    guard state == .writing, let record = try? MotionLog.record(gap) else { return }
    write(record)
    if state == .writing { gaps += 1 }
  }

  public func close() {
    guard state != .closed else { return }
    sync()
    try? handle.close()
    if case .failed = state { return }
    state = .closed
  }

  private func sync() {
    do {
      try handle.synchronize()
    } catch {
      state = .failed("\(error)")
    }
  }

  private func write(_ record: Data) {
    guard state == .writing else { return }
    do {
      try handle.write(contentsOf: record)
      bytes += record.count
    } catch {
      state = .failed("\(error)")
    }
  }
}

extension MotionLog {
  /// `workout-<id>.eamotion` continues in `workout-<id>-2.eamotion`, then `-3` and so on.
  static func part(_ number: Int, of url: URL) -> URL {
    let name = url.deletingPathExtension().lastPathComponent
    return url.deletingLastPathComponent().appendingPathComponent("\(name)-\(number).\(url.pathExtension)")
  }
}
