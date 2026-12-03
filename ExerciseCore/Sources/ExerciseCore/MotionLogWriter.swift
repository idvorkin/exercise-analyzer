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

  public let url: URL
  public private(set) var state: State = .writing
  public private(set) var bytes: Int
  public private(set) var samples: [MotionStream: Int] = [:]
  public private(set) var gaps = 0
  private let handle: FileHandle
  private let freeBytes: () -> Int64?
  private var lastMicros: [MotionStream: Int64] = [:]

  /// A new file, or the same workout's file taken up again after a restart: a half-written last record is cut off,
  /// and the time since the last sample becomes a gap. A file that is another workout's, or unreadable, is refused.
  public init(
    url: URL, header: MotionLogHeader, freeBytes: @escaping () -> Int64?, nowMicros: Int64
  ) throws {
    self.url = url
    self.freeBytes = freeBytes
    let fm = FileManager.default
    try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    if fm.fileExists(atPath: url.path) {
      let data = try Data(contentsOf: url)
      let old = try MotionLog.read(data)
      guard abs(old.header.workoutStart - header.workoutStart) < 2 else { throw MotionLogError.badHeader }
      let whole = MotionLog.wholeLength(data)
      handle = try FileHandle(forUpdating: url)
      try handle.truncate(atOffset: UInt64(whole))
      try handle.seekToEnd()
      bytes = whole
      if let last = old.batches.compactMap(\.times.last).max(), nowMicros > last {
        append(MotionGap(startMicros: last, endMicros: nowMicros, reason: "restarted"))
      }
    } else {
      let head = try MotionLog.headerBytes(header)
      try head.write(to: url)
      handle = try FileHandle(forUpdating: url)
      try handle.seekToEnd()
      bytes = head.count
    }
  }

  public func append(_ batch: MotionBatch) {
    guard state == .writing, let first = batch.times.first, let last = batch.times.last else { return }
    if let free = freeBytes(), free < Self.freeFloor {
      append(MotionGap(startMicros: first, endMicros: first, reason: "low_storage"))
      if state == .writing { state = .lowStorage }
      return
    }
    if let before = lastMicros[batch.stream], first - before > Self.gapMicros {
      append(MotionGap(startMicros: before, endMicros: first, reason: "no_samples"))
    }
    do {
      write(try MotionLog.record(batch))
    } catch {
      state = .failed("\(error)")
    }
    guard state == .writing else { return }
    lastMicros[batch.stream] = last
    samples[batch.stream, default: 0] += batch.times.count
  }

  public func append(_ gap: MotionGap) {
    guard state == .writing, let record = try? MotionLog.record(gap) else { return }
    write(record)
    if state == .writing { gaps += 1 }
  }

  public func close() {
    guard state != .closed else { return }
    try? handle.synchronize()
    try? handle.close()
    state = .closed
  }

  private func write(_ record: Data) {
    do {
      try handle.write(contentsOf: record)
      bytes += record.count
    } catch {
      state = .failed("\(error)")
    }
  }
}

extension MotionLog {
  public static func fileName(workoutStart: Double) -> String {
    "workout-\(Int((workoutStart * 1000).rounded())).eamotion"
  }

  /// How much of `data` is a header and whole records: where a writer may go on.
  static func wholeLength(_ data: Data) -> Int {
    let bytes = [UInt8](data)
    guard let head = uint32(bytes, 5) else { return 0 }
    var at = 9 + Int(head) + 4
    while let size = uint32(bytes, at + 2), size <= maxPayload, at + recordHead + Int(size) <= bytes.count {
      at += recordHead + Int(size)
    }
    return at
  }
}
