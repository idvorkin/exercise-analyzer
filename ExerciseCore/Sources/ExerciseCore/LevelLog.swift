// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  The machine changes of a workout, for the marks on its heart-rate chart (story 097, #420). The phone sends each
//  change to the Cockpit as a `level` event (085) and keeps none: this keeps them, live from the wrist's messages,
//  then saved beside the workout's heart rate (`levels.json` in its folder) when it ends.

import Foundation

/// One change of the machine's setting, at the time the wrist made it, with the label its mark shows.
public struct LevelChange: Codable, Equatable, Sendable {
  /// Seconds since 1970: the wrist's `machineAt`, else when the phone heard it.
  public var at: Double
  public var machine: WorkoutEvent.Machine
  /// What changed, as the mark reads it: "8" (intensity), "↗3" (incline), "8 ↗3" (both), or the machine's name.
  public var label: String

  public init(at: Double, machine: WorkoutEvent.Machine, label: String) {
    self.at = at
    self.machine = machine
    self.label = label
  }

  /// The mark's label for `machine` after `previous` (nil: the first setting heard); nil when nothing a mark
  /// shows changed (only a machine name with no number, the first time).
  public static func label(_ machine: WorkoutEvent.Machine, after previous: WorkoutEvent.Machine?) -> String? {
    if let previous, previous.name != machine.name { return machine.name }
    var parts: [String] = []
    if let intensity = machine.intensity, intensity != previous?.intensity { parts.append(number(intensity)) }
    if let incline = machine.incline, incline != previous?.incline { parts.append("↗" + number(incline)) }
    return parts.isEmpty ? nil : parts.joined(separator: " ")
  }

  private static func number(_ value: Double) -> String {
    value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
  }
}

public struct LevelLog: Codable, Equatable, Sendable {
  public static let fileName = "levels.json"
  /// A change this close before the end is a stray turn of the Crown while stopping (#420: a 21 two seconds
  /// before End): it gets no mark.
  public static let strayWindow: TimeInterval = 5

  /// The wrist's start of the workout the changes belong to (`WorkoutWire.startedAt`); nil before the first.
  public private(set) var startedAt: Double?
  public private(set) var changes: [LevelChange] = []
  /// The setting as last heard, so a message repeating it is no change.
  private var current: WorkoutEvent.Machine?

  public init() {}

  /// A log built from changes read elsewhere (#425, the Cockpit's `level` events for a workout saved before 097).
  public init(startedAt: Double?, changes: [LevelChange]) {
    self.startedAt = startedAt
    self.changes = changes.sorted { $0.at < $1.at }
    current = self.changes.last?.machine
  }

  /// Keeps the wire's machine when it changed; true when a change was kept. A wire from another workout starts
  /// the log again; a discarded workout keeps nothing; a message without a machine (an older watch) changes
  /// nothing.
  public mutating func record(_ wire: WorkoutWire, at now: Date) -> Bool {
    if startedAt != wire.startedAt {
      startedAt = wire.startedAt
      changes = []
      current = nil
    }
    if wire.discarded {
      let had = !changes.isEmpty
      changes = []
      return had
    }
    guard let machine = wire.machine, machine != current else { return false }
    defer { current = machine }
    guard let label = LevelChange.label(machine, after: current) else { return false }
    let at = wire.machineAt ?? now.timeIntervalSince1970
    changes.append(LevelChange(at: at, machine: machine, label: label))
    changes.sort { $0.at < $1.at }
    return true
  }

  /// The changes to mark for a workout ending at `end` (nil while it runs): those inside it, less any in the last
  /// `strayWindow` before the end.
  public func marks(endingAt end: Date?) -> [LevelChange] {
    Self.marks(changes, from: startedAt, endingAt: end)
  }

  static func marks(_ changes: [LevelChange], from start: Double?, endingAt end: Date?) -> [LevelChange] {
    changes.filter { change in
      if let start, change.at < start - 1 { return false }
      guard let end else { return true }
      return change.at < end.timeIntervalSince1970 - strayWindow
    }
  }

  // MARK: Saved with the workout

  public func save(to folder: URL) throws {
    guard !changes.isEmpty else { return }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try JSONEncoder().encode(self).write(to: folder.appendingPathComponent(Self.fileName), options: .atomic)
  }

  /// The log saved in a workout's folder; nil when there is none (no changes, or a workout saved before 097).
  public static func load(from folder: URL) -> LevelLog? {
    guard let data = try? Data(contentsOf: folder.appendingPathComponent(fileName)) else { return nil }
    return try? JSONDecoder().decode(LevelLog.self, from: data)
  }

  /// The changes inside `start...end` only, as a trimmed or split workout keeps them.
  public func sliced(from start: Date, to end: Date) -> LevelLog {
    var copy = self
    copy.changes = changes.filter { $0.at >= start.timeIntervalSince1970 && $0.at <= end.timeIntervalSince1970 }
    return copy
  }
}
