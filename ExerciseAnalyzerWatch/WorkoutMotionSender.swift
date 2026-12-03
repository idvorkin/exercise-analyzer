// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-w8o): sends finished workout motion files to the phone, and lets go of one only when the phone's
//  receipt names exactly the bytes held here.

import ExerciseCore
import Foundation
import WatchConnectivity

enum WorkoutMotionSender {
  /// A file not confirmed after this long is sent again.
  private static let retryAfter: TimeInterval = 3600
  private static let sentKey = "workoutMotionSentAt"

  /// Queues every file not on its way and not sent in the last hour. How many. A file still being written may go too:
  /// the phone keeps its whole records, its receipt cannot cover the longer file, and the full one replaces it later.
  @discardableResult
  static func sendWaiting(now: Date = Date()) -> Int {
    let session = WCSession.default
    guard session.activationState == .activated else { return 0 }
    let root = WorkoutMotionRecorder.folder
    let underway = Set(session.outstandingFileTransfers.map { $0.file.fileURL.lastPathComponent })
    var sentAt = UserDefaults.standard.dictionary(forKey: sentKey) as? [String: Double] ?? [:]
    let names = WorkoutMotionStore.names(root: root)
    sentAt = sentAt.filter { names.contains($0.key) }
    var count = 0
    for name in names where !underway.contains(name) {
      if let last = sentAt[name], now.timeIntervalSince1970 - last < retryAfter { continue }
      session.transferFile(
        root.appendingPathComponent(name), metadata: [WorkoutMotionReceipt.transferKey: name])
      sentAt[name] = now.timeIntervalSince1970
      count += 1
    }
    UserDefaults.standard.set(sentAt, forKey: sentKey)
    return count
  }

  /// The phone's receipt: the watch's copy goes only when it is the same bytes. True when it went.
  static func confirmed(_ receipt: WorkoutMotionReceipt) throws -> Bool {
    guard WorkoutMotionStore.isName(receipt.name) else { return false }
    let url = WorkoutMotionRecorder.folder.appendingPathComponent(receipt.name)
    guard let data = try? Data(contentsOf: url), receipt.covers(data, name: receipt.name) else { return false }
    try FileManager.default.removeItem(at: url)
    return true
  }
}
