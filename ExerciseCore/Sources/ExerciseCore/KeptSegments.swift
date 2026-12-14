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

  /// ea-w1p: written into the kept folder after the last segment of a `keep` is copied. A folder without it holds a
  /// copy cut off part way (a kill, a segment that would not copy), which is not a kept copy of the recording.
  public static func completeMarker(in folder: URL) -> URL {
    folder.appendingPathComponent("complete")
  }

  /// True when `recordings-kept/<id>/` holds a complete copy of a recording's segments.
  public static func holdsSegments(documents: URL, id: String) -> Bool {
    FileManager.default.fileExists(atPath: completeMarker(in: folder(documents: documents, id: id)).path)
  }

  /// Copies each segment, in order, into `folder` as `segment-<n>.<ext>` (a clone on APFS, so cheap), never over a
  /// file already there, then writes the `complete` file. The originals stay where they are. Throws on the first one
  /// that cannot be copied (the ones copied before it stay, and no `complete` is written), or when `complete` cannot
  /// be written.
  @discardableResult
  public static func keep(_ segments: [URL], in folder: URL) throws -> [URL] {
    let fm = FileManager.default
    try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    var next = 1
    let kept = try segments.map { segment in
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
    try Data("\(kept.count)\n".utf8).write(to: completeMarker(in: folder), options: .atomic)
    return kept
  }
}
