// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-8ct): motion links the phone could not save in its workout list, kept in a small file of their own
//  and put back at the next launch, so the workout that owns the motion still deletes it.

import Foundation

/// Motion id → the id of the workout that owns it, for links not yet saved in workouts.json.
public struct PendingMotionLinks: Codable, Equatable, Sendable {
  public static let fileName = "motion-links.json"
  public var links: [String: String]

  public init(links: [String: String] = [:]) { self.links = links }

  public mutating func add(motion: String, owner: String) { links[motion] = owner }

  /// Empty when the file is missing or unreadable.
  public static func load(root: URL) -> PendingMotionLinks {
    guard let data = try? Data(contentsOf: root.appendingPathComponent(fileName)),
      let links = try? JSONDecoder().decode(PendingMotionLinks.self, from: data)
    else { return PendingMotionLinks() }
    return links
  }

  /// Writes the file, or removes it when nothing waits.
  public func save(root: URL) throws {
    let url = root.appendingPathComponent(Self.fileName)
    if links.isEmpty {
      if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
      return
    }
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    try encoder.encode(self).write(to: url, options: .atomic)
  }
}

extension WorkoutIndex {
  /// Checks disk so in-memory ownership alone cannot make a file eligible for a receipt. It only reads: a damaged
  /// list is set aside once, at launch (`load`), never by a receipt's check (ea-nm6).
  public static func savesMotion(_ id: String, root: URL) -> Bool {
    PendingMotionLinks.load(root: root).links[id] != nil
      || readableRows(root: root).contains { $0.device == nil && $0.ownedMotionIDs.contains(id) }
  }

  /// True when nothing on disk names this motion's owner yet, so a failed save must keep the link apart, however
  /// sure memory is (ea-nm6).
  public static func mustKeepApart(_ id: String, root: URL) -> Bool { !savesMotion(id, root: root) }

  /// The rows of the list on disk this build can read, with no side effect on a damaged file.
  static func readableRows(root: URL) -> [StoredWorkout] {
    struct LossyFile: Decodable { var workouts: [Lossy<StoredWorkout>] }
    guard let data = try? Data(contentsOf: root.appendingPathComponent(fileName)),
      let file = try? JSONDecoder().decode(LossyFile.self, from: data)
    else { return [] }
    return file.workouts.compactMap(\.value)
  }

  /// Puts each waiting link on its workout, when it is this device's own and here; those leave `pending`, as do
  /// links whose motion one of this device's workouts already owns (a trim may have moved it). Returns those motion
  /// ids, in order. A link whose workout is missing, or is another device's, waits.
  @discardableResult
  public mutating func apply(_ pending: inout PendingMotionLinks) -> [String] {
    let recovery = recover(&pending)
    return (Array(recovery.attached.keys) + recovery.alreadyOwned).sorted()
  }

  /// Launch recovery (ea-ozd): each kept link put back on its workout, dropped because a workout of this device's
  /// already owns its motion, or left waiting for a missing workout. Only a link put back needs the list written.
  /// A link to a motion the deletion record names (`isDeleted`) is dropped first and never put back (ea-d1m).
  public mutating func recover(
    _ pending: inout PendingMotionLinks, isDeleted: (String) -> Bool = { _ in false }
  ) -> MotionLinkRecovery {
    var recovery = MotionLinkRecovery()
    for (motion, owner) in pending.links.sorted(by: { $0.key < $1.key }) {
      if isDeleted(motion) {
        recovery.deleted.append(motion)
      } else if workouts.contains(where: { $0.device == nil && $0.ownedMotionIDs.contains(motion) }) {
        recovery.alreadyOwned.append(motion)
      } else if let i = workouts.firstIndex(where: { $0.id == owner && $0.device == nil }) {
        workouts[i].retainMotion([motion])
        recovery.attached[motion] = owner
      } else {
        recovery.waiting[motion] = owner
        continue
      }
      pending.links[motion] = nil
    }
    return recovery
  }
}

/// What launch recovery did with the kept motion links (099, ea-ozd), each counted once.
public struct MotionLinkRecovery: Equatable, Sendable {
  /// Put back on their workout: motion id → workout id.
  public var attached: [String: String] = [:]
  /// Dropped: a workout of this device's already owned the motion on disk.
  public var alreadyOwned: [String] = []
  /// Their workout is not in the list, or is another device's.
  public var waiting: [String: String] = [:]
  /// Their workout is in the list, but the list could not be saved: kept apart for the next launch.
  public var unsaved: [String: String] = [:]
  /// Dropped: the motion was deleted, though the kept-links file still named it (ea-d1m).
  public var deleted: [String] = []

  public init() {}

  /// Only a link put back changes the list.
  public var needsListWrite: Bool { !attached.isEmpty }
  /// The kept-links file changes when a link leaves it.
  public var needsLinksWrite: Bool { !attached.isEmpty || !alreadyOwned.isEmpty || !deleted.isEmpty }

  /// The list could not be saved: the links put back are kept apart again, as not saved; the already-owned stay
  /// dropped, since the list on disk names their owner.
  public mutating func listSaveFailed(keeping pending: inout PendingMotionLinks) {
    for (motion, owner) in attached { pending.links[motion] = owner }
    unsaved.merge(attached) { $1 }
    attached = [:]
  }
}
