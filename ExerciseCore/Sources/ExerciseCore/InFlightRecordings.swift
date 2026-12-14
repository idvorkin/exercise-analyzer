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

  /// Marks a recording's folder as holding the only copies of its segments, so the app never deletes it: a launch
  /// never clears it, and adopts it only while its set is not saved; deleting its set moves it to the kept folder.
  /// Written when the folder is made (ea-w1p), so no mark has to be written later on a full phone, and taken away
  /// (`release`) once the set is saved and its segments are safe elsewhere (`segmentsSafe`).
  public static func keepFailedMarker(in folder: URL) -> URL {
    folder.appendingPathComponent("keep-failed")
  }

  public static func holdsOnlyCopies(_ folder: URL) -> Bool {
    FileManager.default.fileExists(atPath: keepFailedMarker(in: folder).path)
  }

  /// Makes the folder a new recording is written into, marked as holding the only copies. Throws when either cannot
  /// be written: the recording then goes to the temporary folder, as before story 104.
  public static func begin(id: String, documents: URL) throws -> URL {
    let fm = FileManager.default
    let folder = folder(documents: documents, id: id)
    try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    do {
      try Data().write(to: keepFailedMarker(in: folder))
    } catch {
      try? fm.removeItem(at: folder)
      throw error
    }
    return folder
  }

  /// The set is saved and its segments are safe elsewhere: the folder is an ordinary one again, which a launch
  /// clears once its set is in Workouts and a delete removes. Removing a file needs no new space.
  public static func release(_ folder: URL) {
    try? FileManager.default.removeItem(at: keepFailedMarker(in: folder))
  }

  /// Whether a saved set leaves its recording's segments safe without its folder: one segment (the set holds its
  /// copy), a clip joined from all of them, or a complete copy in the kept folder.
  public static func segmentsSafe(count: Int, joined: Bool, keptComplete: Bool) -> Bool {
    count <= 1 || joined || keptComplete
  }

  /// True for a file inside a recording's folder (or its deleted name): it goes only by the folder's own rules,
  /// never by a player deleting the clip it shows.
  public static func contains(_ url: URL, documents: URL) -> Bool {
    url.resolvingSymlinksInPath().path.hasPrefix(root(documents: documents).resolvingSymlinksInPath().path + "/")
  }

  /// ea-35g: what a launch makes of a cut-off recording's segments, given which of them play. A kill before a
  /// segment's first fragment leaves a file with bytes and no playable frame; such a segment is never the clip.
  public enum RecoveryPlan: Equatable, Sendable {
    /// No segment plays: no set is made and nothing is deleted.
    case unplayable
    /// One segment plays: the set is saved from it.
    case single(URL)
    /// These segments play, in order: joined into the set's clip.
    case join([URL])

    /// The clip when a join fails: the last segment that plays.
    public var fallback: URL? {
      switch self {
      case .unplayable: nil
      case .single(let url): url
      case .join(let urls): urls.last
      }
    }

    /// True when a clip made by this plan holds every one of `segments` (so the folder's segments are safe in it).
    public func coversAll(of segments: [URL]) -> Bool {
      switch self {
      case .unplayable: false
      case .single(let url): segments == [url]
      case .join(let urls): urls == segments
      }
    }
  }

  /// The segments that play, in recording order, as a plan.
  public static func recoveryPlan(segments: [URL], playable: Set<URL>) -> RecoveryPlan {
    let playing = segments.filter(playable.contains)
    switch playing.count {
    case 0: return .unplayable
    case 1: return .single(playing[0])
    default: return .join(playing)
    }
  }

  private static let deletedSuffix = ".deleted"

  /// ea-nvv: `Documents/recordings-in-flight/<set id>.deleted/`, the name a deleted set's folder takes before the
  /// deletion is written to the list. A rename needs no new space, so it holds on a full phone; a launch never adopts
  /// a folder under it: it clears it, or, when it holds the only copies, moves it to the kept folder.
  public static func deletedFolder(documents: URL, id: String) -> URL {
    root(documents: documents).appendingPathComponent(id + deletedSuffix, isDirectory: true)
  }

  /// ea-nvv: written into a deleted set's folder when it could not be renamed `<id>.deleted`; a launch treats a folder
  /// carrying it as it treats a renamed one while its set is not saved.
  public static func deletedMarker(in folder: URL) -> URL {
    folder.appendingPathComponent("deleted")
  }

  /// The lifter deleted the set: its in-flight folder leaves recovery now, before the deletion is written to the
  /// list, so neither a kill after that write nor a failure here brings the set back (ea-nvv). The folder is renamed
  /// `<id>.deleted` first (or, when the rename fails, marked with a `deleted` file), then removed, or, when it holds
  /// the only copies of its segments, moved into `recordings-kept/<id>/` where nothing in the app deletes it and no
  /// launch adopts it. Nil when it is done (or there was no folder); otherwise what went wrong, with the folder left
  /// behind under its deleted name or mark for the next launch, or neither when the rename and the mark both failed.
  @discardableResult
  public static func retire(deleted id: String, documents: URL) -> String? {
    let fm = FileManager.default
    var folder = folder(documents: documents, id: id)
    guard fm.fileExists(atPath: folder.path) else { return nil }
    var unmarked: String?
    do {
      let renamed = deletedFolder(documents: documents, id: id)
      try fm.moveItem(at: folder, to: renamed)
      folder = renamed
    } catch {
      if !fm.createFile(atPath: deletedMarker(in: folder).path, contents: Data()) {
        unmarked = "the folder could not be renamed (\(error)) nor marked deleted, so the next launch may adopt it"
      }
    }
    do {
      if holdsOnlyCopies(folder) {
        try archive(folder, id: id, documents: documents)
      } else {
        try fm.removeItem(at: folder)
      }
      return nil
    } catch {
      return unmarked.map { "\(error); \($0)" } ?? "\(error)"
    }
  }

  /// Moves a deleted set's folder of only copies (under its deleted name, or else its own) into
  /// `recordings-kept/<id>/in-flight/`.
  public static func archive(id: String, documents: URL) throws {
    let renamed = deletedFolder(documents: documents, id: id)
    let source =
      FileManager.default.fileExists(atPath: renamed.path) ? renamed : folder(documents: documents, id: id)
    try archive(source, id: id, documents: documents)
  }

  private static func archive(_ source: URL, id: String, documents: URL) throws {
    let fm = FileManager.default
    let kept = KeptSegments.folder(documents: documents, id: id)
    var dest = kept.appendingPathComponent("in-flight", isDirectory: true)
    var n = 2
    while fm.fileExists(atPath: dest.path) {
      dest = kept.appendingPathComponent("in-flight-\(n)", isDirectory: true)
      n += 1
    }
    try fm.createDirectory(at: kept, withIntermediateDirectories: true)
    try fm.moveItem(at: source, to: dest)
  }

  /// A recording whose set was never saved: its non-empty segments, in recording order.
  public struct Orphan: Equatable, Sendable {
    public let id: String
    public let folder: URL
    public let segments: [URL]
  }

  /// What a launch does: adopt the orphans, clear the rest, and move to the kept folder the only copies of a
  /// deleted set's segments that its deletion could not move (`archive`, by set id).
  public struct Scan: Equatable, Sendable {
    public var adopt: [Orphan]
    public var clear: [URL]
    public var archive: [String] = []
  }

  /// `saved`: the ids of the sets in Workouts now. A saved set wins over a deleted mark (a set brought back by sync).
  public static func scan(documents: URL, saved: Set<String>) -> Scan {
    let fm = FileManager.default
    let root = root(documents: documents)
    var scan = Scan(adopt: [], clear: [])
    let names = ((try? fm.contentsOfDirectory(atPath: root.path)) ?? []).filter { !$0.hasPrefix(".") }.sorted()
    for name in names {
      let renamed = name.hasSuffix(deletedSuffix)
      let id = renamed ? String(name.dropLast(deletedSuffix.count)) : name
      let folder = root.appendingPathComponent(name, isDirectory: true)
      let onlyCopies = holdsOnlyCopies(folder)
      guard !saved.contains(id) else {
        if !onlyCopies { scan.clear.append(folder) }
        continue
      }
      // Its set was deleted and the deletion could not take the folder away (ea-nvv): never adopted.
      if renamed || fm.fileExists(atPath: deletedMarker(in: folder).path) {
        if onlyCopies { scan.archive.append(id) } else { scan.clear.append(folder) }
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
        scan.clear.append(folder)
      } else {
        scan.adopt.append(Orphan(id: id, folder: folder, segments: segments))
      }
    }
    return scan
  }
}
