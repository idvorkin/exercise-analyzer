// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 098 (ea-w8o): the file a whole workout's wrist motion is kept in. A header, then records appended one at a
//  time, each with its own length and checksum, so an app that stops mid-write loses at most the last record, and a
//  watch that stops suddenly at most about the last 5 seconds.
//  Values are integers, stored as differences and then compressed; nothing here reads a sensor.

import Foundation

/// What a record's samples are. The raw value is written to the file: never reuse one.
public enum MotionStream: UInt8, CaseIterable, Codable, Sendable {
  /// Acceleration with gravity, in thousandths of a g.
  case accelerometer = 1
  /// User acceleration (thousandths of a g), rotation rate (thousandths of a rad/s), attitude quaternion x y z w
  /// (1/30000). Gravity follows from the attitude.
  case deviceMotion = 2

  public var columns: Int { self == .accelerometer ? 3 : 10 }
}

/// Samples of one stream: times in microseconds of wall clock, and `columns` values a sample.
public struct MotionBatch: Equatable, Sendable {
  public var stream: MotionStream
  public var times: [Int64]
  public var values: [Int32]

  public init(stream: MotionStream, times: [Int64], values: [Int32]) {
    self.stream = stream
    self.times = times
    self.values = values
  }
}

/// A stretch with no samples, and why: the sensor stopped, storage ran low, the app restarted.
public struct MotionGap: Codable, Equatable, Sendable {
  public var startMicros: Int64
  public var endMicros: Int64
  public var reason: String
  /// The stream with no samples; nil means all sensors.
  public var stream: MotionStream?

  public init(startMicros: Int64, endMicros: Int64, reason: String, stream: MotionStream? = nil) {
    self.startMicros = startMicros
    self.endMicros = endMicros
    self.reason = reason
    self.stream = stream
  }
}

/// What the file says of itself: whose workout it is and how it was asked for.
public struct MotionLogHeader: Codable, Equatable, Sendable {
  /// The id the watch gave the workout (`WorkoutMotionID`): what ties a file to its workout.
  public var workoutID: String
  /// The workout's start on the wrist, seconds since 1970: for reading, never for matching.
  public var workoutStart: Double
  public var accelerometerHz: Int
  public var deviceMotionHz: Int
  /// "batched" or "standard": which of Apple's two sensor services gave the samples.
  public var source: String

  public init(workoutID: String, workoutStart: Double, accelerometerHz: Int, deviceMotionHz: Int, source: String) {
    self.workoutID = workoutID
    self.workoutStart = workoutStart
    self.accelerometerHz = accelerometerHz
    self.deviceMotionHz = deviceMotionHz
    self.source = source
  }
}

public enum MotionLogError: Error, Equatable {
  case notAMotionLog
  case unsupportedVersion(UInt8)
  case badHeader
  case badBatch
}

/// Everything readable in a file, and whether any of it was damaged.
public struct MotionLogContents: Equatable, Sendable {
  public var header: MotionLogHeader
  public var batches: [MotionBatch] = []
  public var gaps: [MotionGap] = []
  /// Records whose checksum or contents did not read back; the records after them were still read.
  public var damaged = 0
  /// The file ends inside a record: the watch stopped while writing it.
  public var truncated = false
}

public enum MotionLog {
  public static let version: UInt8 = 1
  static let magic: [UInt8] = Array("EAMO".utf8)
  static let gapKind: UInt8 = 0xF0
  /// kind, codec, payload length, checksum.
  static let recordHead = 10
  /// One record is about a second of samples: a length past this is damage, not data.
  static let maxPayload = 1 << 22

  // MARK: - Writing

  public static func headerBytes(_ header: MotionLogHeader) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys  // the same header is always the same bytes
    let json = try encoder.encode(header)
    var out = Data(magic)
    out.append(version)
    append(UInt32(json.count), to: &out)
    out.append(json)
    append(crc32(json), to: &out)
    return out
  }

  public static func record(_ batch: MotionBatch) throws -> Data {
    let columns = batch.stream.columns
    guard !batch.times.isEmpty, batch.values.count == batch.times.count * columns else {
      throw MotionLogError.badBatch
    }
    var raw = Data()
    varint(UInt64(batch.times.count), to: &raw)
    var last: Int64 = 0
    var lastStep: Int64 = 0
    for time in batch.times {
      let step = time &- last
      signed(step &- lastStep, to: &raw)
      (last, lastStep) = (time, step)
    }
    // Column by column: neighbours in time are close, neighbours in a row are not.
    for column in 0..<columns {
      var previous: Int64 = 0
      for i in 0..<batch.times.count {
        let value = Int64(batch.values[i * columns + column])
        signed(value - previous, to: &raw)
        previous = value
      }
    }
    return try framed(kind: batch.stream.rawValue, raw: raw)
  }

  public static func record(_ gap: MotionGap) throws -> Data {
    try framed(kind: gapKind, raw: JSONEncoder().encode(gap))
  }

  private static func framed(kind: UInt8, raw: Data) throws -> Data {
    let (codec, payload) = packed(raw)
    guard payload.count <= maxPayload else { throw MotionLogError.badBatch }
    var out = Data([kind, codec])
    append(UInt32(payload.count), to: &out)
    append(crc32(payload, after: crc32([kind, codec])), to: &out)
    out.append(payload)
    return out
  }

  /// Compressed where Apple's library is there and it helps; a reader is told which.
  private static func packed(_ raw: Data) -> (UInt8, Data) {
    #if canImport(Darwin)
      if let small = try? (raw as NSData).compressed(using: .lzfse) as Data, small.count < raw.count {
        return (1, small)
      }
    #endif
    return (0, raw)
  }

  private static func unpacked(codec: UInt8, _ payload: Data) -> Data? {
    switch codec {
    case 0: return payload
    case 1:
      #if canImport(Darwin)
        return try? (payload as NSData).decompressed(using: .lzfse) as Data
      #else
        return nil
      #endif
    default: return nil
    }
  }

  // MARK: - Reading

  public static func read(_ data: Data) throws -> MotionLogContents {
    var batches: [MotionBatch] = []
    var gaps: [MotionGap] = []
    var damaged = 0
    let walked = try walk(data) { kind, codec, payload in
      guard let payload, let raw = unpacked(codec: codec, payload) else {
        damaged += 1
        return
      }
      if kind == gapKind, let gap = try? JSONDecoder().decode(MotionGap.self, from: raw) {
        gaps.append(gap)
      } else if let stream = MotionStream(rawValue: kind), let batch = batch(stream, [UInt8](raw)) {
        batches.append(batch)
      } else {
        damaged += 1
      }
    }
    if walked.tail == .damaged { damaged += 1 }
    return MotionLogContents(
      header: walked.header, batches: batches, gaps: gaps, damaged: damaged, truncated: walked.tail == .halfWritten)
  }

  /// The header, where the whole records end, what follows them, and each stream's last sample time. Only the last
  /// batch of each stream is decoded. A bad checksum anywhere makes the tail `.damaged`: the file must not be changed.
  static func resume(_ data: Data) throws -> (walk: Walk, lastMicros: [MotionStream: Int64]) {
    var latest: [MotionStream: (codec: UInt8, payload: Data)] = [:]
    var damaged = false
    var walked = try walk(data) { kind, codec, payload in
      guard let payload else {
        damaged = true
        return
      }
      if let stream = MotionStream(rawValue: kind) { latest[stream] = (codec, payload) }
    }
    if damaged { walked.tail = .damaged }
    var lastMicros: [MotionStream: Int64] = [:]
    for (stream, record) in latest {
      guard let raw = unpacked(codec: record.codec, record.payload) else { continue }
      lastMicros[stream] = batch(stream, [UInt8](raw))?.times.last
    }
    return (walked, lastMicros)
  }

  /// What follows the last whole record.
  enum Tail {
    case none
    /// One record the app stopped while writing: it can be cut.
    case halfWritten
    /// Damage with possibly good records after it: it must not be cut.
    case damaged
  }

  struct Walk {
    var header: MotionLogHeader
    var end: Int
    var tail: Tail
  }

  /// Visits each whole record in turn; a nil payload is one whose checksum is wrong.
  private static func walk(_ data: Data, _ visit: (UInt8, UInt8, Data?) -> Void) throws -> Walk {
    let data = data.startIndex == 0 ? data : Data(data)
    let start = [UInt8](data.prefix(9))
    guard start.count >= 5, Array(start[0..<4]) == magic else { throw MotionLogError.notAMotionLog }
    guard start[4] == version else { throw MotionLogError.unsupportedVersion(start[4]) }
    guard let length = uint32(start, 5), length <= maxPayload, 9 + Int(length) + 4 <= data.count else {
      throw MotionLogError.badHeader
    }
    var at = 9 + Int(length) + 4
    let json = data[9..<at - 4]
    guard uint32([UInt8](data[at - 4..<at]), 0) == crc32(json),
      let header = try? JSONDecoder().decode(MotionLogHeader.self, from: json)
    else { throw MotionLogError.badHeader }

    // A record that failed its checksum may have the wrong length, so what follows it is not trusted to be a tail.
    var aligned = true
    while at < data.count {
      let head = [UInt8](data[at..<min(at + recordHead, data.count)])
      guard head.count == recordHead, let size = uint32(head, 2), let sum = uint32(head, 6), size <= maxPayload,
        at + recordHead + Int(size) <= data.count
      else {
        return Walk(header: header, end: at, tail: aligned && isHalfWritten(data[at...]) ? .halfWritten : .damaged)
      }
      let payload = data[at + recordHead..<at + recordHead + Int(size)]
      aligned = sum == crc32(payload, after: crc32(head[0..<2]))
      visit(head[0], head[1], aligned ? payload : nil)
      at += recordHead + Int(size)
    }
    return Walk(header: header, end: at, tail: .none)
  }

  /// Whether a tail shorter than its stated length can only be one unfinished record: its head is possible, and no
  /// whole record, with its stated length or another, can be found in it.
  private static func isHalfWritten(_ tail: Data) -> Bool {
    let head = [UInt8](tail.prefix(recordHead))
    guard isKind(head[0]), head.count < 2 || head[1] <= 1, uint32(head, 2) ?? 0 <= maxPayload else { return false }
    guard let sum = uint32(head, 6) else { return true }
    let bytes = [UInt8](tail)
    var running = crc32(bytes[0..<2])
    for byte in bytes[recordHead...] {
      running = crc32(CollectionOfOne(byte), after: running)
      if running == sum { return false }
    }
    for at in bytes.indices where at > 0 && at + recordHead < bytes.count {
      guard isKind(bytes[at]), bytes[at + 1] <= 1, let size = uint32(bytes, at + 2), size > 0, size <= maxPayload,
        let sum = uint32(bytes, at + 6)
      else { continue }
      let payload = at + recordHead
      let end = payload + Int(size)
      if end <= bytes.count, crc32(bytes[payload..<end], after: crc32(bytes[at..<at + 2])) == sum { return false }
    }
    return true
  }

  private static func isKind(_ byte: UInt8) -> Bool { byte == gapKind || MotionStream(rawValue: byte) != nil }

  private static func batch(_ stream: MotionStream, _ raw: [UInt8]) -> MotionBatch? {
    var at = 0
    // Every sample takes at least a byte a column and one for its time: a larger count is not believed.
    let most = UInt64(raw.count / (stream.columns + 1))
    guard let wide = readVarint(raw, &at), wide > 0, wide <= most else { return nil }
    let count = Int(wide)
    var times = [Int64](repeating: 0, count: count)
    var last: Int64 = 0
    var step: Int64 = 0
    for i in 0..<count {
      guard let change = readSigned(raw, &at) else { return nil }
      step = step &+ change
      last = last &+ step
      times[i] = last
    }
    var values = [Int32](repeating: 0, count: count * stream.columns)
    for column in 0..<stream.columns {
      var previous: Int64 = 0
      for i in 0..<count {
        guard let change = readSigned(raw, &at) else { return nil }
        previous = previous &+ change
        guard let value = Int32(exactly: previous) else { return nil }
        values[i * stream.columns + column] = value
      }
    }
    return at == raw.count ? MotionBatch(stream: stream, times: times, values: values) : nil
  }

  // MARK: - Bytes

  private static func append(_ value: UInt32, to out: inout Data) {
    for shift in stride(from: 0, to: 32, by: 8) { out.append(UInt8(truncatingIfNeeded: value >> UInt32(shift))) }
  }

  static func uint32(_ bytes: [UInt8], _ at: Int) -> UInt32? {
    guard at + 4 <= bytes.count else { return nil }
    return (0..<4).reduce(0) { $0 | UInt32(bytes[at + $1]) << UInt32(8 * $1) }
  }

  private static func varint(_ value: UInt64, to out: inout Data) {
    var rest = value
    while rest >= 0x80 {
      out.append(UInt8(truncatingIfNeeded: rest) | 0x80)
      rest >>= 7
    }
    out.append(UInt8(rest))
  }

  private static func signed(_ value: Int64, to out: inout Data) {
    varint(UInt64(bitPattern: (value << 1) ^ (value >> 63)), to: &out)
  }

  private static func readVarint(_ bytes: [UInt8], _ at: inout Int) -> UInt64? {
    var value: UInt64 = 0
    for shift in stride(from: UInt64(0), to: 64, by: 7) {
      guard at < bytes.count else { return nil }
      let byte = bytes[at]
      at += 1
      value |= UInt64(byte & 0x7F) << shift
      if byte & 0x80 == 0 { return value }
    }
    return nil
  }

  private static func readSigned(_ bytes: [UInt8], _ at: inout Int) -> Int64? {
    readVarint(bytes, &at).map { Int64(bitPattern: $0 >> 1) ^ -Int64(bitPattern: $0 & 1) }
  }

  /// The standard CRC-32 (zlib's, polynomial 0xEDB88320).
  static func crc32<Bytes: Sequence>(_ bytes: Bytes, after start: UInt32 = 0) -> UInt32 where Bytes.Element == UInt8 {
    ~bytes.reduce(~start) { sum, byte in crcTable[Int((sum ^ UInt32(byte)) & 0xFF)] ^ (sum >> 8) }
  }

  private static let crcTable: [UInt32] = (0..<256).map { start in
    (0..<8).reduce(UInt32(start)) { value, _ in value & 1 == 1 ? 0xEDB8_8320 ^ (value >> 1) : value >> 1 }
  }
}
