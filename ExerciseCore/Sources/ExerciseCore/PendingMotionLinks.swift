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
  /// The phone confirms a motion file only when this is true (Larry, 2026-12-04): its id is on one of this device's
  /// rows in the saved workouts.json, or in the saved motion-links.json. Read from disk, so a relaunch that lost the
  /// link finds none.
  public static func savesMotion(_ id: String, root: URL) -> Bool {
    PendingMotionLinks.load(root: root).links[id] != nil
      || load(root: root).workouts.contains { $0.device == nil && $0.ownedMotionIDs.contains(id) }
  }

  /// Puts each waiting link on its workout, when it is this device's own and here; those leave `pending`, as do
  /// links whose motion one of this device's workouts already owns (a trim may have moved it). Returns those motion
  /// ids, in order. A link whose workout is missing, or is another device's, waits.
  @discardableResult
  public mutating func apply(_ pending: inout PendingMotionLinks) -> [String] {
    var applied: [String] = []
    for (motion, owner) in pending.links.sorted(by: { $0.key < $1.key }) {
      if !workouts.contains(where: { $0.device == nil && $0.ownedMotionIDs.contains(motion) }) {
        guard let i = workouts.firstIndex(where: { $0.id == owner && $0.device == nil }) else { continue }
        workouts[i].retainMotion([motion])
      }
      pending.links[motion] = nil
      applied.append(motion)
    }
    return applied
  }
}
