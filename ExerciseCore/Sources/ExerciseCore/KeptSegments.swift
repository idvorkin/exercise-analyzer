// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 020 (ea-c0b): a paused or rotated set is recorded as several segment files in the temp directory, which
//  iOS may purge. When they cannot be joined into one clip, a copy of each is kept here, in order, so none is lost.
//  Nothing in the app removes this folder; what to do with it (adopt it as a set, offer it to Photos) is a later
//  decision.

import Foundation

public enum KeptSegments {
  /// `Documents/recordings-kept/<set id>/`.
  public static func folder(documents: URL, id: String) -> URL {
    documents.appendingPathComponent("recordings-kept", isDirectory: true)
      .appendingPathComponent(id, isDirectory: true)
  }

  /// True when `recordings-kept/<id>/` already holds a kept segment.
  public static func holdsSegments(documents: URL, id: String) -> Bool {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: folder(documents: documents, id: id).path)) ?? []
    return names.contains { $0.hasPrefix("segment-") }
  }

  /// Copies each segment, in order, into `folder` as `segment-<n>.<ext>` (a clone on APFS, so cheap), never over a
  /// file already there. The originals stay where they are. Throws on the first one that cannot be copied; the ones
  /// copied before it stay.
  @discardableResult
  public static func keep(_ segments: [URL], in folder: URL) throws -> [URL] {
    let fm = FileManager.default
    try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    var next = 1
    return try segments.map { segment in
      let ext = segment.pathExtension.isEmpty ? "mov" : segment.pathExtension
      var dest = folder.appendingPathComponent("segment-\(next).\(ext)")
      while fm.fileExists(atPath: dest.path) {
        next += 1
        dest = folder.appendingPathComponent("segment-\(next).\(ext)")
      }
      next += 1
      try fm.copyItem(at: segment, to: dest)
      return dest
    }
  }
}
