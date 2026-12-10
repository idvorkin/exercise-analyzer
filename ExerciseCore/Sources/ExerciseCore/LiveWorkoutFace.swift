// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  What the running workout says outside its page (ea-6zv; Igor, on the elliptical: "When I'm elliptical do not set
//  reps"): the lock screen's Live Activity and the Dynamic Island (064), the phone's Now bar (058) and the wrist's
//  Set by hand (059). A strength hour is the lifter, WORKOUT until its first set and REST after, and its sets and
//  reps; a cardio workout (an elliptical, a run, any type but strength) is its own figure and name over the workout
//  clock, never REST, and says no "0 sets". A set recorded during cardio still counts where it shows (080, #356).

import Foundation

extension WorkoutKind {
  /// Sets belong to it: the gym hour of strength only. Any other type is cardio, with no set to add (#356, ea-6zv).
  public var takesSets: Bool { self == .strength }

  /// `kind` as the wire and the stored row carry it, nil being strength.
  public static func takesSets(_ kind: WorkoutKind?) -> Bool { (kind ?? .strength).takesSets }
}

/// The running workout's glanceable face, by its type.
public struct LiveWorkoutFace: Equatable, Sendable {
  public let kind: WorkoutKind

  /// From the wire's or the activity's type; nil, or a raw value this build does not know, is strength.
  public init(kind: WorkoutKind?) { self.kind = kind ?? .strength }
  public init(raw: String?) { self.init(kind: raw.flatMap(WorkoutKind.init(rawValue:))) }

  public var takesSets: Bool { kind.takesSets }

  /// The SF Symbol: the lifter for strength, the type's figure for cardio.
  public var symbol: String { kind.symbol }

  /// "Workout", "Rest" once a set has ended, or the cardio's name ("Elliptical"), never "Rest".
  public func title(lastEndedAt: Date?) -> String {
    guard takesSets else { return kind.name }
    return lastEndedAt == nil ? "Workout" : "Rest"
  }

  /// Whether the large clock is the rest since the last set (strength after its first set) or the workout's own.
  public func resting(lastEndedAt: Date?) -> Bool { takesSets && lastEndedAt != nil }

  /// Where the large clock counts from: the last set's end while resting, else the workout's start.
  public func mainClockStart(workoutStart: Date, lastEndedAt: Date?) -> Date {
    resting(lastEndedAt: lastEndedAt) ? lastEndedAt ?? workoutStart : workoutStart
  }

  /// "6 sets · 47 reps", or nil for cardio with no set.
  public func tally(sets: Int, reps: Int) -> String? {
    guard takesSets || sets > 0 else { return nil }
    return "\(sets) set\(sets == 1 ? "" : "s") · \(reps) reps"
  }

  /// The Now bar's "6 sets", or nil for cardio with no set.
  public func setsLine(_ sets: Int) -> String? {
    guard takesSets || sets > 0 else { return nil }
    return "\(sets) set\(sets == 1 ? "" : "s")"
  }

  /// What VoiceOver reads for the Now bar.
  public func accessibilityLabel(sets: Int, heartRate: Int?) -> String {
    let heart = "heart rate \(heartRate.map(String.init) ?? "unknown")"
    guard let line = setsLine(sets) else { return "\(kind.name) on the watch, \(heart)" }
    return "\(title(lastEndedAt: nil)) on the watch, \(line), \(heart)"
  }
}
