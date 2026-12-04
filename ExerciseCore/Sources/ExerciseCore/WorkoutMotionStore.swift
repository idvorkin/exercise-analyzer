// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-w8o): the phone's folder of workout motion files, and the receipt that lets the watch let go of its
//  copy. A workout's files are named by the id the watch gave it, never by a time. A receipt names the exact bytes the
//  phone holds.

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

/// The running workout's motion id on the watch: made once at Start, kept through an app restart, dropped at the end.
/// Nothing about it is a time, so a start time that reads back differently changes nothing.
public struct WorkoutMotionID: Sendable {
  public static func make() -> String { UUID().uuidString.lowercased().replacingOccurrences(of: "-", with: "") }

  public static func isID(_ id: String) -> Bool {
    id.count == 32 && id.allSatisfy { $0.isASCII && $0.isHexDigit && !$0.isUppercase }
  }

  public static func fileName(_ id: String) -> String { "workout-\(id).eamotion" }

  /// The id for a workout taken up after a restart: the one kept at its start, or a new one if none was.
  public static func recovered(kept: String?) -> String { kept.flatMap { isID($0) ? $0 : nil } ?? make() }
}

/// What a session's end does with motion on the watch (099, ea-s4c): a workout that recorded closes its file and
/// sends, one the cap stopped sends the held files so the backlog can drain, and a call, a Live session or a workout
/// with motion off leaves them alone.
public enum WorkoutMotionEnd: Equatable, Sendable {
  case closeAndSend
  case sendHeld
  case nothing

  public enum Session: Sendable { case workout, light }

  public static func action(recorded: Bool, capped: Bool, session: Session) -> WorkoutMotionEnd {
    guard session == .workout else { return .nothing }
    if recorded { return .closeAndSend }
    return capped ? .sendHeld : .nothing
  }
}

public enum WorkoutMotionStore {
  public enum Refused: Error, Equatable {
    case badName
  }

  public struct Taken: Equatable, Sendable {
    public var receipt: WorkoutMotionReceipt
    /// The file could not be read whole. It is kept as it came.
    public var damaged: Bool
    /// Whether saved ownership or a recorded deletion makes the file eligible for a receipt.
    public var confirm: Bool
  }

  /// Unconfirmed motion the watch may hold before a new workout records none (Larry, 2026-12-03).
  public static let heldCap = 500_000_000

  /// Resuming a recording already on the watch (a valid kept id with a file of its own) may go on at any size;
  /// anything else, a kept id whose file was never written included, needs the held files below the cap (ea-s4c).
  public static func mayStart(kept: String?, root: URL) -> Bool { admits(kept: kept, root: root, cap: heldCap) }

  // Another limit is for tests only: a Release build has no way to pass one (ea-s4c).
  #if DEBUG
    static func mayStart(kept: String?, root: URL, cap: Int) -> Bool { admits(kept: kept, root: root, cap: cap) }
  #endif

  private static func admits(kept: String?, root: URL, cap: Int) -> Bool {
    if let kept, WorkoutMotionID.isID(kept), names(root: root).contains(where: { id(of: $0) == kept }) { return true }
    return totalBytes(root: root) < cap
  }

  private static let suffix = ".eamotion"
  private static let lock = NSLock()

  /// "workout-<id>", or "workout-<id>-<mark>": a second file after a damaged one, or a copy that differed.
  public static func isName(_ name: String) -> Bool { id(of: name) != nil }

  static func id(of name: String) -> String? {
    guard name.hasPrefix("workout-"), name.hasSuffix(suffix) else { return nil }
    let parts = name.dropFirst("workout-".count).dropLast(suffix.count)
      .split(separator: "-", omittingEmptySubsequences: false)
    guard (1...3).contains(parts.count), WorkoutMotionID.isID(String(parts[0])) else { return nil }
    let marks = parts.dropFirst()
    guard
      marks.allSatisfy({ !$0.isEmpty && $0.count <= 12 && $0.allSatisfy { $0.isASCII && $0.isLetter || $0.isNumber } })
    else { return nil }
    return String(parts[0])
  }

  /// Takes a received file in, once, and keeps every byte it is given: a damaged file as it came, and a file that
  /// differs from the one held beside it under its own name. A longer file that begins with the one held replaces it.
  /// A deleted workout's file is confirmed without being kept, so the watch lets go of it. A file no saved link
  /// owns (`isSaved` false) is kept but not confirmed. Both checks are the caller's to give: no default lets a
  /// receipt skip them (ea-nm6).
  public static func take(
    _ file: URL, name: String, root: URL, isDeleted: (String) -> Bool, isSaved: (String) -> Bool
  ) throws -> Taken {
    guard let id = id(of: name) else { throw Refused.badName }
    let data = try Data(contentsOf: file)
    let receipt = WorkoutMotionReceipt(name: name, data: data)
    let damaged = isDamaged(data, id: id)
    return try lock.withLock {
      if isDeleted(id) { return Taken(receipt: receipt, damaged: damaged, confirm: true) }
      let confirm = isSaved(id)

      var dest = root.appendingPathComponent(name)
      if let held = try? Data(contentsOf: dest) {
        if held.starts(with: data) { return Taken(receipt: receipt, damaged: damaged, confirm: confirm) }
        if !data.starts(with: held) {
          let mark = String(receipt.checksum, radix: 16)
          dest = root.appendingPathComponent(String(name.dropLast(suffix.count)) + "-c\(mark)" + suffix)
        }
      }
      try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
      try data.write(to: dest, options: .atomic)
      // What is confirmed is what is on disk, read back.
      return Taken(
        receipt: WorkoutMotionReceipt(name: name, data: try Data(contentsOf: dest)), damaged: damaged,
        confirm: confirm)
    }
  }

  /// Not a motion file, another workout's, cut short, or with a part that does not read back.
  static func isDamaged(_ data: Data, id: String) -> Bool {
    guard let read = try? MotionLog.read(data) else { return true }
    return read.damaged > 0 || read.truncated || read.header.workoutID != id
  }

  /// Deletes the motion of the workout with this id, and no other's. True when there was any.
  @discardableResult
  public static func remove(id: String, root: URL, markDeleted: (String) -> Void = { _ in }) throws -> Bool {
    try lock.withLock {
      markDeleted(id)
      let own = names(root: root).filter { Self.id(of: $0) == id }
      for name in own { try FileManager.default.removeItem(at: root.appendingPathComponent(name)) }
      return !own.isEmpty
    }
  }

  /// At launch (ea-d1m): removes the files of every motion the deletion record names that a failed delete left
  /// behind. `removed` names the motion whose every file went; `left` the motion with a file that still cannot be
  /// removed, which waits for the next launch.
  @discardableResult
  public static func removeDeleted(root: URL, isDeleted: (String) -> Bool) -> (removed: [String], left: [String]) {
    lock.withLock {
      var tried: Set<String> = []
      var left: Set<String> = []
      for name in names(root: root) {
        guard let id = id(of: name), isDeleted(id) else { continue }
        tried.insert(id)
        if (try? FileManager.default.removeItem(at: root.appendingPathComponent(name))) == nil { left.insert(id) }
      }
      return (tried.subtracting(left).sorted(), left.sorted())
    }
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
