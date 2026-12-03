// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 098 (ea-w8o): does the overlap check pass? The normal sensor must keep its rate beside the fast ones, or a
//  set's own recording (076) would suffer; the fast ones must keep theirs beside it.

import Foundation

/// What each sensor delivered, in samples a second, in the check's four turns.
public struct MotionOverlapVerdict: Equatable, Sendable {
  public struct Turn: Equatable, Sendable {
    public var normal: Double
    public var accelerometer: Double
    public var deviceMotion: Double
    public var failed: Bool

    public init(normal: Double = 0, accelerometer: Double = 0, deviceMotion: Double = 0, failed: Bool = false) {
      self.normal = normal
      self.accelerometer = accelerometer
      self.deviceMotion = deviceMotion
      self.failed = failed
    }
  }

  /// Within this share of the rate asked for: the first and last second of a turn can be short.
  public static let share = 0.85

  public var pass: Bool
  public var reason: String

  /// "Done: pass", or "Done: fail" with the reason.
  public var line: String { pass ? "Done: pass" : "Done: fail (\(reason))" }

  public static func of(
    normal: Turn, fast: Turn, both: Turn, again: Turn, normalHz: Double, accelerometerHz: Double, motionHz: Double
  ) -> MotionOverlapVerdict {
    func fail(_ reason: String) -> MotionOverlapVerdict { MotionOverlapVerdict(pass: false, reason: reason) }
    guard accelerometerHz > 0 || motionHz > 0 else { return fail("no fast sensors") }
    guard ![normal, fast, both, again].contains(where: \.failed) else { return fail("sensor error") }
    func steady(_ rate: Double, _ asked: Double) -> Bool { asked <= 0 || rate >= asked * share }
    guard steady(normal.normal, normalHz) else { return fail("normal slow alone") }
    guard steady(both.normal, normalHz) else { return fail("normal slowed by fast") }
    guard steady(again.normal, normalHz) else { return fail("normal slow after") }
    guard steady(fast.accelerometer, accelerometerHz), steady(fast.deviceMotion, motionHz) else {
      return fail("fast slow alone")
    }
    guard steady(both.accelerometer, accelerometerHz), steady(both.deviceMotion, motionHz) else {
      return fail("fast slowed by normal")
    }
    return MotionOverlapVerdict(pass: true, reason: "")
  }
}
