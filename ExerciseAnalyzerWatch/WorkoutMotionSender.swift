// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-w8o): sends finished workout motion files to the phone, and lets go of one only when the phone's
//  receipt names exactly the bytes held here.

import ExerciseCore
import Foundation
import WatchConnectivity

@MainActor
enum WorkoutMotionSender {
  /// A file not confirmed after this long is sent again.
  private static let retryAfter: TimeInterval = 3600
  private static let sentKey = "workoutMotionSentAt"

  /// Queues every file not on its way and not sent, at this size, in the last hour. How many. Never called while a
  /// workout runs or may still be recovered: an unfinished file must not go.
  static func sendWaiting(now: Date = Date()) -> Int {
    let session = WCSession.default
    guard session.activationState == .activated else { return 0 }
    let root = WorkoutMotionRecorder.folder
    let underway = Set(session.outstandingFileTransfers.map { $0.file.fileURL.lastPathComponent })
    let names = WorkoutMotionStore.names(root: root)
    var marks = sentMarks.filter { names.contains($0.key) }
    var count = 0
    for name in names where !underway.contains(name) {
      let url = root.appendingPathComponent(name)
      let size = Double((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
      if let mark = marks[name], mark["size"] == size, let at = mark["at"], now.timeIntervalSince1970 - at < retryAfter
      {
        continue
      }
      session.transferFile(url, metadata: [WorkoutMotionReceipt.transferKey: name])
      marks[name] = ["at": now.timeIntervalSince1970, "size": size]
      count += 1
    }
    sentMarks = marks
    return count
  }

  /// The transfer failed: the next look sends the file again.
  static func failed(name: String) {
    sentMarks[name] = nil
  }

  private static var sentMarks: [String: [String: Double]] {
    get { UserDefaults.standard.dictionary(forKey: sentKey) as? [String: [String: Double]] ?? [:] }
    set { UserDefaults.standard.set(newValue, forKey: sentKey) }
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
