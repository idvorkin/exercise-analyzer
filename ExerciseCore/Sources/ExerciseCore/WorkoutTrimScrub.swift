// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Trim end's scrubber (story 078, #431): the end is picked as time from the workout's start, a minute a step,
//  and said that way ("Ends 48 min in"), not as a clock time to work out in your head.

import Foundation

public enum WorkoutTrimScrub {
  /// The scrubber's whole minutes from start: one minute in, to the last whole minute the workout ran.
  /// Nil under two minutes, where there is nothing to trim (story 078 needs a minute in and Save a minute off).
  public static func minutes(duration: TimeInterval) -> ClosedRange<Int>? {
    let last = Int((duration / 60).rounded(.down))
    return last >= 2 ? 1...last : nil
  }

  /// Where an end sits on the scrubber: the nearest whole minute from start, held to the range.
  public static func minute(of end: Date, start: Date, in range: ClosedRange<Int>) -> Int {
    let minute = Int((end.timeIntervalSince(start) / 60).rounded())
    return min(max(minute, range.lowerBound), range.upperBound)
  }

  /// The end a scrubber position stands for.
  public static func end(minute: Int, start: Date) -> Date { start.addingTimeInterval(TimeInterval(minute) * 60) }

  /// Time from start in the workout chart's words: "48 min", and "1 h 12 min" past an hour (#431).
  public static func elapsed(minutes: Int) -> String {
    ElapsedAxis.label(TimeInterval(minutes) * 60, fine: false)
  }
}
