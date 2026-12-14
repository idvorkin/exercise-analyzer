// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 104 (ea-bqr): a recording is written, while it happens, into a folder of its own under Documents named
//  for the set it will become, not into the temporary folder iOS may clear. The set's row in the Workouts list is
//  the mark that it was saved: at launch a folder whose set is in the list, or that holds nothing, is cleared;
//  any other is a recording cut off before its set was saved, adopted as a set marked "Recovered".

import Foundation

public enum InFlightRecordings {
  /// `Documents/recordings-in-flight/`.
  public static func root(documents: URL) -> URL {
    documents.appendingPathComponent("recordings-in-flight", isDirectory: true)
  }

  /// `Documents/recordings-in-flight/<set id>/`.
  public static func folder(documents: URL, id: String) -> URL {
    root(documents: documents).appendingPathComponent(id, isDirectory: true)
  }

  /// The recording's n-th segment (from 1): a pause or a turn of the phone starts the next.
  public static func segment(_ n: Int, in folder: URL) -> URL {
    folder.appendingPathComponent("segment-\(n).mov")
  }

  /// Written into a recording's folder when story 020 could not copy its segments to recordings-kept: the folder
  /// then holds the only copies, so the app never deletes it: a launch never clears it, and adopts it only while
  /// its set is not saved.
  public static func keepFailedMarker(in folder: URL) -> URL {
    folder.appendingPathComponent("keep-failed")
  }

  public static func holdsOnlyCopies(_ folder: URL) -> Bool {
    FileManager.default.fileExists(atPath: keepFailedMarker(in: folder).path)
  }

  /// The lifter deleted the set: its in-flight folder, to remove with it, so no launch brings the set back. A folder
  /// holding the only copies of its segments is not removed but moved into `recordings-kept/<id>/`, where nothing
  /// in the app deletes it and no launch adopts it.
  public static func foldersToRemove(forDeleted id: String, documents: URL) -> [URL] {
    let folder = folder(documents: documents, id: id)
    guard holdsOnlyCopies(folder) else { return [folder] }
    let fm = FileManager.default
    let kept = KeptSegments.folder(documents: documents, id: id)
    var dest = kept.appendingPathComponent("in-flight", isDirectory: true)
    var n = 2
    while fm.fileExists(atPath: dest.path) {
      dest = kept.appendingPathComponent("in-flight-\(n)", isDirectory: true)
      n += 1
    }
    try? fm.createDirectory(at: kept, withIntermediateDirectories: true)
    try? fm.moveItem(at: folder, to: dest)
    return []
  }

  /// A recording whose set was never saved: its non-empty segments, in recording order.
  public struct Orphan: Equatable, Sendable {
    public let id: String
    public let folder: URL
    public let segments: [URL]
  }

  /// What a launch does: adopt the orphans, clear the rest.
  public struct Scan: Equatable, Sendable {
    public var adopt: [Orphan]
    public var clear: [URL]
  }

  /// `saved`: the ids of the sets in Workouts now.
  public static func scan(documents: URL, saved: Set<String>) -> Scan {
    let fm = FileManager.default
    let root = root(documents: documents)
    var scan = Scan(adopt: [], clear: [])
    let ids = ((try? fm.contentsOfDirectory(atPath: root.path)) ?? []).filter { !$0.hasPrefix(".") }.sorted()
    for id in ids {
      let folder = folder(documents: documents, id: id)
      let onlyCopies = holdsOnlyCopies(folder)
      guard !saved.contains(id) else {
        if !onlyCopies { scan.clear.append(folder) }
        continue
      }
      let numbered: [(n: Int, url: URL)] = ((try? fm.contentsOfDirectory(atPath: folder.path)) ?? []).compactMap {
        name in
        guard name.hasPrefix("segment-"), name.hasSuffix(".mov"),
          let n = Int(name.dropFirst("segment-".count).dropLast(".mov".count))
        else { return nil }
        let url = folder.appendingPathComponent(name)
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        return size > 0 ? (n, url) : nil
      }
      let segments = numbered.sorted { $0.n < $1.n }.map(\.url)
      if segments.isEmpty {
        if !onlyCopies { scan.clear.append(folder) }
      } else {
        scan.adopt.append(Orphan(id: id, folder: folder, segments: segments))
      }
    }
    return scan
  }
}
