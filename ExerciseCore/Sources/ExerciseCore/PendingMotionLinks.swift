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

/// Motion ids whose owner link neither workouts.json nor motion-links.json saved: held only in memory. The phone
/// keeps their files but does not confirm them until a save holds the link (Larry, 2026-12-03).
public final class UnsavedMotionLinks: @unchecked Sendable {
  private let lock = NSLock()
  private var ids: Set<String> = []

  public init() {}

  public func hold(_ id: String) { lock.withLock { _ = ids.insert(id) } }

  /// A save of workouts.json holds every link in memory.
  public func releaseAll() { lock.withLock { ids.removeAll() } }

  public func contains(_ id: String) -> Bool { lock.withLock { ids.contains(id) } }
}

extension WorkoutIndex {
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
