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
    let digits = name.dropFirst("workout-".count).dropLast(".eamotion".count)
    return !digits.isEmpty && digits.count <= 16 && digits.allSatisfy { $0.isASCII && $0.isNumber }
  }

  /// Takes a received file in, once: the same bytes again change nothing and are confirmed again.
  public static func take(_ file: URL, name: String, root: URL) throws -> WorkoutMotionReceipt {
    guard isName(name) else { throw Refused.badName }
    let data = try Data(contentsOf: file)
    let read = try MotionLog.read(data)
    guard read.damaged == 0, !read.truncated, MotionLog.fileName(workoutStart: read.header.workoutStart) == name else {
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

  /// Deletes the motion file of the workout that started at `workoutStart`, and only that one. True when there was one.
  @discardableResult
  public static func remove(workoutStart: Double, root: URL) throws -> Bool {
    let url = root.appendingPathComponent(MotionLog.fileName(workoutStart: workoutStart))
    guard FileManager.default.fileExists(atPath: url.path) else { return false }
    try FileManager.default.removeItem(at: url)
    return true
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
