// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-w8o): the phone's folder of workout motion files, and the receipt that lets the watch let go of its
//  copy. A file is taken only when it is whole; a receipt names the exact bytes the phone holds.

import Foundation

/// "The phone has these exact bytes", sent to the watch as user info.
public struct WorkoutMotionReceipt: Equatable, Sendable {
  public static let key = "workout_motion_receipt"
  /// The `transferFile` metadata key that marks a workout motion file, its value the file's name.
  public static let transferKey = "workout_motion"

  public var name: String
  public var bytes: Int
  public var checksum: UInt32

  public init(name: String, data: Data) {
    self.name = name
    bytes = data.count
    checksum = MotionLog.crc32(data)
  }

  public var userInfo: [String: Any] {
    [Self.key: name, "bytes": bytes, "checksum": Int(checksum)]
  }

  public init?(userInfo: [String: Any]) {
    guard let name = userInfo[Self.key] as? String, let bytes = userInfo["bytes"] as? Int,
      let sum = userInfo["checksum"] as? Int, let checksum = UInt32(exactly: sum)
    else { return nil }
    self.name = name
    self.bytes = bytes
    self.checksum = checksum
  }

  /// The watch's copy may go only when the phone holds these same bytes.
  public func covers(_ data: Data, name: String) -> Bool {
    self == WorkoutMotionReceipt(name: name, data: data)
  }
}

public enum WorkoutMotionStore {
  public enum Refused: Error, Equatable {
    case badName
    case damaged
    /// The phone already holds a longer file for this workout: the shorter one does not replace it.
    case older
  }

  public static func isName(_ name: String) -> Bool {
    guard name.hasPrefix("workout-"), name.hasSuffix(".eamotion") else { return false }
    // "workout-<ms>", and "-2" and so on when an earlier file was damaged and left alone.
    let parts = name.dropFirst("workout-".count).dropLast(".eamotion".count)
      .split(separator: "-", omittingEmptySubsequences: false)
    return (1...2).contains(parts.count)
      && parts.allSatisfy { !$0.isEmpty && $0.count <= 16 && $0.allSatisfy { $0.isASCII && $0.isNumber } }
  }

  /// Is this one of the files of the workout that started at `workoutStart`?
  static func belongs(_ name: String, to workoutStart: Double) -> Bool {
    let stem = MotionLog.fileName(workoutStart: workoutStart).dropLast(".eamotion".count)
    return isName(name) && (name.hasPrefix(stem + ".") || name.hasPrefix(stem + "-"))
  }

  /// Workouts deleted or discarded on this phone, by their start, so a file still on its way is not taken in. Only an
  /// actual delete is listed: a workout the phone has not heard of yet is not one.
  public struct Deleted: Equatable, Sendable {
    public static let keep = 200
    public private(set) var starts: [Double]

    public init(starts: [Double] = []) { self.starts = starts }

    public mutating func add(_ start: Double) {
      starts = Array((starts.filter { abs($0 - start) >= 0.0005 } + [start]).suffix(Self.keep))
    }

    public func covers(_ name: String) -> Bool { starts.contains { WorkoutMotionStore.belongs(name, to: $0) } }
  }

  /// Takes a received file in, once: the same bytes again change nothing and are confirmed again. A deleted workout's
  /// file is confirmed without being kept, so the watch lets go of it.
  public static func take(
    _ file: URL, name: String, root: URL, deleted: Deleted = Deleted()
  ) throws -> WorkoutMotionReceipt {
    guard isName(name) else { throw Refused.badName }
    let data = try Data(contentsOf: file)
    if deleted.covers(name) { return WorkoutMotionReceipt(name: name, data: data) }
    let read = try MotionLog.read(data)
    guard read.damaged == 0, !read.truncated, belongs(name, to: read.header.workoutStart) else {
      throw Refused.damaged
    }
    let dest = root.appendingPathComponent(name)
    let fm = FileManager.default
    if let held = try? Data(contentsOf: dest) {
      if held == data { return WorkoutMotionReceipt(name: name, data: data) }
      guard data.count > held.count else { throw Refused.older }
    }
    try fm.createDirectory(at: root, withIntermediateDirectories: true)
    try data.write(to: dest, options: .atomic)
    // What is confirmed is what is on disk, read back.
    return WorkoutMotionReceipt(name: name, data: try Data(contentsOf: dest))
  }

  /// Deletes the motion of the workout that started at `workoutStart`, and no other's. True when there was any.
  @discardableResult
  public static func remove(workoutStart: Double, root: URL) throws -> Bool {
    let own = names(root: root).filter { belongs($0, to: workoutStart) }
    for name in own { try FileManager.default.removeItem(at: root.appendingPathComponent(name)) }
    return !own.isEmpty
  }

  public static func names(root: URL) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []).filter(isName).sorted()
  }

  public static func totalBytes(root: URL) -> Int {
    names(root: root).reduce(0) { total, name in
      let values = try? root.appendingPathComponent(name).resourceValues(forKeys: [.fileSizeKey])
      return total + (values?.fileSize ?? 0)
    }
  }
}
