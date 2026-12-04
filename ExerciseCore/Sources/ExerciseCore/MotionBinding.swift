// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-zib): a motion file no message linked names its workout by the start its header records. The phone
//  binds the id to that workout once, narrowly (Larry, 2026-12-04: a one-time match, not identity by time); from
//  then on the motion goes by its id. What still matches nothing shows as unlinked after 3 days, with Discard.

import Foundation

/// What binding a file's motion id to a workout came to, with the ids for the log.
public enum MotionBinding: Equatable, Sendable {
  /// One of this device's workouts already owns it.
  case owned(workout: String)
  /// It is now this workout's.
  case bound(workout: String)
  /// No workout of this device's with no motion started close enough; `considered` started close enough but have
  /// other motion.
  case unmatched(considered: [String])
  /// More than one could be it, so none is.
  case ambiguous(workouts: [String])

  /// For the log: "owned", "bound", "unmatched" or "ambiguous".
  public var kind: String {
    switch self {
    case .owned: "owned"
    case .bound: "bound"
    case .unmatched: "unmatched"
    case .ambiguous: "ambiguous"
    }
  }

  /// The workout ids it names.
  public var workouts: [String] {
    switch self {
    case .owned(let id), .bound(let id): [id]
    case .unmatched(let ids), .ambiguous(let ids): ids
    }
  }
}

extension WorkoutIndex {
  /// How close a workout's start must be to the file's: the file's start is the watch's, the same value the row
  /// was saved with, so only rounding separates them.
  public static let bindWindow: TimeInterval = 1

  /// Binds `motionID` to the one workout of this device's, with no motion of its own, that started within
  /// `bindWindow` of `start` (seconds since 1970, from the file's header). Another device's workout, or one that
  /// already has motion, is never taken.
  public mutating func bindMotion(_ motionID: String, start: Double) -> MotionBinding {
    if let owner = workouts.first(where: { $0.device == nil && $0.ownedMotionIDs.contains(motionID) }) {
      return .owned(workout: owner.id)
    }
    let near = workouts.indices.filter {
      workouts[$0].device == nil && abs(workouts[$0].start.timeIntervalSince1970 - start) < Self.bindWindow
    }
    let free = near.filter { workouts[$0].ownedMotionIDs.isEmpty }
    switch free.count {
    case 1:
      workouts[free[0]].motionID = motionID
      return .bound(workout: workouts[free[0]].id)
    case 0:
      return .unmatched(considered: near.map { workouts[$0].id }.sorted())
    default:
      return .ambiguous(workouts: free.map { workouts[$0].id }.sorted())
    }
  }
}

/// A motion file on the phone that no workout owns.
public struct UnlinkedMotion: Equatable, Sendable, Identifiable {
  public var name: String
  public var motionID: String
  public var bytes: Int
  /// When the file last changed on the phone.
  public var since: Date
  /// The workout's start its header records; nil when the header cannot be read or names another workout.
  public var workoutStart: Double?
  public var id: String { name }

  public init(name: String, motionID: String, bytes: Int, since: Date, workoutStart: Double?) {
    self.name = name
    self.motionID = motionID
    self.bytes = bytes
    self.since = since
    self.workoutStart = workoutStart
  }
}

extension WorkoutMotionStore {
  /// The motion id a file's name carries; nil for a name that is not a motion file's.
  public static func motionID(of name: String) -> String? { id(of: name) }

  /// How long a file may wait for its workout before Settings lists it as unlinked.
  public static let unlinkedAfter: TimeInterval = 3 * 86_400

  /// The motion files here that no workout owns (`isOwned`) and that were not deleted, unchanged for
  /// `unlinkedAfter`, oldest first.
  public static func unlinked(
    root: URL, now: Date = Date(), isOwned: (String) -> Bool, isDeleted: (String) -> Bool
  ) -> [UnlinkedMotion] {
    names(root: root).compactMap { name -> UnlinkedMotion? in
      guard let motionID = id(of: name), !isOwned(motionID), !isDeleted(motionID) else { return nil }
      let url = root.appendingPathComponent(name)
      let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
      guard let since = values?.contentModificationDate, now.timeIntervalSince(since) >= unlinkedAfter else {
        return nil
      }
      return UnlinkedMotion(
        name: name, motionID: motionID, bytes: values?.fileSize ?? 0, since: since,
        workoutStart: header(of: url).flatMap { $0.workoutID == motionID ? $0.workoutStart : nil })
    }
    .sorted { $0.since < $1.since }
  }

  /// The header of a motion file, without reading its records.
  public static func header(of url: URL) -> MotionLogHeader? {
    guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
    defer { try? handle.close() }
    guard let head = try? handle.read(upToCount: 9), head.count == 9,
      String(decoding: head.prefix(4), as: UTF8.self) == "EAMO",
      let length = MotionLog.uint32([UInt8](head), 5), length <= MotionLog.maxPayload,
      let json = try? handle.read(upToCount: Int(length)), json.count == Int(length),
      let header = try? JSONDecoder().decode(MotionLogHeader.self, from: json)
    else { return nil }
    return header
  }
}
