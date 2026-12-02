// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  The marks for a workout saved before 097 (#425): the phone kept no level history then, but every change the
//  wrist made went to the Cockpit as a `level` event (085). A saved workout with no `levels.json` asks the Cockpit
//  once for the events around it, keeps the machine settings inside its span as `levels.json`, and marks them.
//  Offline, or with no Cockpit, there are no marks and nothing is said: the page looks as it did before.

import Foundation

public enum LevelBackfill {
  /// How far before the workout's start the Cockpit is asked from. `since` filters by when the Cockpit received an
  /// event, which is at or after the wrist made it, so this only has to cover the workout's own start.
  static let lookBack: TimeInterval = 10 * 60
  /// Settings this far before the workout's start still count: the wrist's start and Health's can differ a little.
  static let startSlack: TimeInterval = 120

  /// `GET /workout?since=<start − 10 min>`, behind the same boundary as the phone's posts (its Origin).
  public static func request(cockpit: URL, start: Date) -> URLRequest {
    var parts = URLComponents(url: cockpit.appendingPathComponent("workout"), resolvingAgainstBaseURL: false)
    parts?.queryItems = [URLQueryItem(name: "since", value: WorkoutEventWire.iso(start.addingTimeInterval(-lookBack)))]
    var request = URLRequest(url: parts?.url ?? cockpit)
    request.httpMethod = "GET"
    request.timeoutInterval = 15
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    request.setValue(WorkoutEventWire.origin(of: cockpit), forHTTPHeaderField: "Origin")
    return request
  }

  /// The level log for `start...end` from a `GET /workout` answer: every machine setting the Cockpit holds inside
  /// the span (`started`, `tick` and `level` all carry one), labelled as the phone labels them live, so one change
  /// is one mark. Nil when the answer is not a 200 with events, or the span holds no change worth a mark.
  public static func log(status: Int?, body: Data?, start: Date, end: Date) -> LevelLog? {
    guard status == 200, let body,
      let root = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
      let events = root["events"] as? [[String: Any]]
    else { return nil }
    let from = start.timeIntervalSince1970 - startSlack
    let to = end.timeIntervalSince1970
    let settings: [(at: Double, machine: WorkoutEvent.Machine)] = events.compactMap { event in
      guard let at = (event["at"] as? String).flatMap(parseISO)?.timeIntervalSince1970, at >= from, at <= to,
        at >= start.timeIntervalSince1970 || sameWorkout(event, start: start),
        let raw = event["machine"] as? [String: Any], let name = raw["name"] as? String, !name.isEmpty
      else { return nil }
      return (
        at, WorkoutEvent.Machine(name: name, incline: number(raw["incline"]), intensity: number(raw["intensity"]))
      )
    }
    .sorted { $0.at < $1.at }
    var current: WorkoutEvent.Machine?
    var changes: [LevelChange] = []
    for setting in settings where setting.machine != current {
      if let label = LevelChange.label(setting.machine, after: current) {
        changes.append(LevelChange(at: setting.at, machine: setting.machine, label: label))
      }
      current = setting.machine
    }
    return changes.isEmpty ? nil : LevelLog(startedAt: from, changes: changes)
  }

  /// Whether an event before the start belongs to this workout: its wrist start (`started_at`) is within the slack of
  /// the part's, so a workout that ended just before this one began lends it no setting. No `started_at`: it may.
  private static func sameWorkout(_ event: [String: Any], start: Date) -> Bool {
    guard let startedAt = (event["started_at"] as? String).flatMap(parseISO) else { return true }
    return abs(startedAt.timeIntervalSince(start)) <= startSlack
  }

  /// A JSON number as a Double (an Int on Linux's Foundation, an NSNumber on Darwin's); null is nil.
  private static func number(_ value: Any?) -> Double? {
    (value as? Double) ?? (value as? Int).map(Double.init)
  }

  private static func parseISO(_ text: String) -> Date? {
    let plain = ISO8601DateFormatter()
    plain.formatOptions = [.withInternetDateTime]
    if let date = plain.date(from: text) { return date }
    let fractional = ISO8601DateFormatter()
    fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return fractional.date(from: text)
  }
}
