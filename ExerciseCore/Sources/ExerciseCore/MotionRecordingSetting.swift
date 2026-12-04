// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Stories 098 and 100 (ea-bgl). Igor, 2026-12-04 (via Larry): "Let's do auto record assuming it gets to my phone.
//  And the watch doesn't run out of space." Every workout records motion unless the phone's Settings switched it
//  off; the switch rides in the WatchStatus the phone already sends, and the watch remembers the last it heard.

import Foundation

public enum MotionRecordingSetting {
  /// The phone's Settings switch ("Record watch motion"), on at first.
  public static let phoneKey = "recordWatchMotion"
  /// What the watch last heard from the phone. A new key: the old watch switch ("recordWorkoutMotion") was off
  /// by default, and that stored "off" must not turn automatic recording off.
  public static let watchKey = "workoutMotionAuto"

  /// The phone's switch: on unless turned off.
  public static func phoneSwitch(_ defaults: UserDefaults) -> Bool {
    defaults.object(forKey: phoneKey) as? Bool ?? true
  }

  /// On the watch: record unless the phone last said off. A watch that never heard from the phone records.
  public static func isOn(_ defaults: UserDefaults) -> Bool {
    defaults.object(forKey: watchKey) as? Bool ?? true
  }

  /// On the watch: keeps what the phone said; a status from an older phone, which says nothing, changes nothing.
  public static func take(_ status: WatchStatus, into defaults: UserDefaults) {
    guard let on = status.recordMotion else { return }
    defaults.set(on, forKey: watchKey)
  }
}
