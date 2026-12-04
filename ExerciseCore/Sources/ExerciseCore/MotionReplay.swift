// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 101 (ea-wmh): what the replay tool (`motionreps`) prints for a motion file: each set with its reps, or the
//  filtered signal as CSV for tuning against video. Kept here, not in the tool, so it is host-tested.

import Foundation

public enum MotionReplay {
  /// One line a set, after the source and how much of the file was damaged. Throws when the file cannot be read.
  public static func report(
    _ data: Data, sets: [ClosedRange<Double>]?, thresholds: WristRepCounter.Thresholds = .init()
  ) throws -> String {
    let contents = try MotionLog.read(data)
    let report = WristRepCounter.count(contents, sets: sets, thresholds: thresholds)
    let start = contents.header.workoutStart
    var lines = [
      "source: " + (report.source.map { $0 == .deviceMotion ? "device motion" : "acceleration only" } ?? "none"),
      "damaged records: \(contents.damaged)" + (contents.truncated ? ", last record cut short" : ""),
      "sets: \(report.sets.count)" + (sets == nil ? " (from rests)" : " (from set times)"),
    ]
    for (i, set) in report.sets.enumerated() {
      let span = String(format: "%.1f-%.1f s", set.start - start, set.end - start)
      let count =
        set.reps.map { reps in
          "reps \(reps)  period " + String(format: "%.2f s", set.period ?? 0)
        } ?? "no count"
      lines.append(
        "set \(i + 1)  \(span)  \(count)  confidence \(set.confidence)" + (set.hadGap ? "  gap" : ""))
    }
    return lines.joined(separator: "\n")
  }

  /// The band-passed signal reps are counted from: seconds from the workout's start, then the watch's x, y and z in
  /// g (device motion), or the one value (acceleration only). Each set is counted along its own dominant axis.
  public static func signal(_ data: Data, thresholds: WristRepCounter.Thresholds = .init()) throws -> String {
    let contents = try MotionLog.read(data)
    let signal = WristRepCounter.signal(contents, thresholds: thresholds)
    var lines = [signal.channels.count == 3 ? "seconds,x,y,z" : "seconds,value"]
    for i in 0..<signal.count where signal.present[i] {
      let values = signal.channels.map { String(format: "%.4f", $0[i]) }
      lines.append(
        ([String(format: "%.2f", signal.time(i) - contents.header.workoutStart)] + values).joined(separator: ","))
    }
    return lines.joined(separator: "\n")
  }

  /// Set times as the phone's sets give them: `[{"start": seconds since 1970, "end": ...}]`.
  public static func sets(fromJSON data: Data) throws -> [ClosedRange<Double>] {
    struct Span: Decodable {
      var start: Double
      var end: Double
    }
    return try JSONDecoder().decode([Span].self, from: data).filter { $0.end > $0.start }.map { $0.start...$0.end }
  }
}
