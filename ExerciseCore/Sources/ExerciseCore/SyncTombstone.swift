// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 070, step 4 (ea-6jm): a set's or workout's delete marker in the iCloud container (`deleted.json`,
//  `workouts/<id>.deleted.json`) is read before the mirror writes the row over it. The later change wins, by the
//  rule SyncMerge applies on the read side; a marker that cannot be read yet is left for the read pass.

import Foundation

public enum SyncTombstone {
  /// What a marker says about the row about to be written.
  public enum Before: Equatable, Sendable {
    /// No marker: write the row.
    case none
    /// The row was changed after the delete: remove the marker, write the row.
    case rowWins
    /// The delete is the later change: write nothing, remove nothing.
    case deleteStands(Date)
    /// There is a marker this pass cannot read (not downloaded, damaged, busy): write nothing, remove nothing.
    case unread
  }

  /// `rowWins` is the row's own rule against a delete at the given time: a set's `outlives(deletedAt:)`, a
  /// workout's `changedAt > deletedAt`. `read` is the container's coordinated read.
  public static func check(
    _ url: URL, rowWins: (Date) -> Bool, read: (URL) throws -> Data = { try Data(contentsOf: $0) }
  ) -> Before {
    let fm = FileManager.default
    if fm.fileExists(atPath: placeholder(url).path) { return .unread }
    guard fm.fileExists(atPath: url.path) else { return .none }
    guard let data = try? read(url), let at = deletedAt(data) else { return .unread }
    return rowWins(at) ? .rowWins : .deleteStands(at)
  }

  /// When a marker says the item went; nil for one that does not decode.
  public static func deletedAt(_ data: Data) -> Date? {
    guard let stone = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let seconds = (stone["deletedAt"] as? NSNumber)?.doubleValue
    else { return nil }
    return Date(timeIntervalSince1970: seconds)
  }

  /// Where iCloud keeps a file it has not brought down yet: `.<name>.icloud` in the same folder.
  public static func placeholder(_ url: URL) -> URL {
    url.deletingLastPathComponent().appendingPathComponent(".\(url.lastPathComponent).icloud")
  }
}
