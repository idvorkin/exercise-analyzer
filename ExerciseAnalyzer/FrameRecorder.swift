// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Records camera frames to an H.264 .mov with their capture timestamps; `VideoFile` joins segments, scans
//  keyframes, trims a clip, and saves it to or deletes it from the Photos library.

import AVFoundation
import ExerciseCore
import Photos

final class FrameRecorder: @unchecked Sendable {
  let url: URL
  private let queue = DispatchQueue(label: "swing.recorder")
  private var writer: AVAssetWriter?
  private var input: AVAssetWriterInput?
  private var sessionStarted = false
  /// Called off the main thread when the writer cannot start, fails, or finishes without completing.
  var onError: ((String) -> Void)?
  private var failureReported = false

  /// `url`: where the segment is written, the set's in-flight folder (story 104); a temp file without one.
  init(url: URL? = nil) {
    self.url =
      url
      ?? FileManager.default.temporaryDirectory.appendingPathComponent("swing-recording-\(UUID().uuidString).mov")
  }

  /// Drops appended frames until resumed: a pause must not start the new segment's session mid-pause (#67).
  /// Both directions go through the queue, so a suspend can never overtake an earlier append or be overtaken by
  /// a later resume — no flag is ever read off the capture queue.
  func setSuspended(_ suspended: Bool) {
    queue.async { [self] in self.suspended = suspended }
  }

  private var suspended = false

  /// Appends a frame. Safe to call from the capture queue; the first frame sizes the encoder and starts the
  /// session at its timestamp, so file time == capture time minus the first frame's time.
  func append(_ sampleBuffer: CMSampleBuffer) {
    queue.async { [self] in
      guard !suspended else { return }
      guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
      if writer == nil {
        do {
          let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
          // Fragmented movie: a recording cut short (phone locked, app backgrounded) stays playable.
          writer.movieFragmentInterval = CMTime(seconds: 2, preferredTimescale: 600)
          let input = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
              AVVideoCodecKey: AVVideoCodecType.h264,
              AVVideoWidthKey: CVPixelBufferGetWidth(pixelBuffer),
              AVVideoHeightKey: CVPixelBufferGetHeight(pixelBuffer),
            ])
          input.expectsMediaDataInRealTime = true
          writer.add(input)
          guard writer.startWriting() else {
            onError?("start failed: \(String(describing: writer.error))")
            return
          }
          self.writer = writer
          self.input = input
        } catch {
          onError?("init failed: \(error)")
          return
        }
      }
      guard let writer, let input else { return }
      guard writer.status == .writing else {
        if !failureReported {
          failureReported = true
          onError?("writer status \(writer.status.rawValue): \(String(describing: writer.error))")
        }
        return
      }
      let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
      if !sessionStarted {
        writer.startSession(atSourceTime: time)
        sessionStarted = true
      }
      if input.isReadyForMoreMediaData {
        input.append(sampleBuffer)
      }
    }
  }

  /// The file on disk if frames were ever written. Because the movie is fragmented, this is playable up to the
  /// last fragment even when the writer failed part way (phone locked, app backgrounded).
  var partialURL: URL? {
    queue.sync { sessionStarted && FileManager.default.fileExists(atPath: url.path) ? url : nil }
  }

  /// Finishes the file and returns its URL, or nil if nothing was written.
  func finish() async -> URL? {
    await withCheckedContinuation { continuation in
      queue.async { [self] in
        guard let writer, sessionStarted, writer.status == .writing else {
          // A recorder that never got a frame is a pause's suspended one, not a failure (#77); a set that ends
          // with no file at all is logged by its caller.
          if sessionStarted {
            onError?(
              "finish with nothing to write: started \(sessionStarted), status \(writer?.status.rawValue ?? -1), \(String(describing: writer?.error))"
            )
          }
          continuation.resume(returning: nil)
          return
        }
        input?.markAsFinished()
        writer.finishWriting {
          if writer.status != .completed { self.onError?("finish failed: \(String(describing: writer.error))") }
          continuation.resume(returning: writer.status == .completed ? self.url : nil)
        }
      }
    }
  }
}

enum VideoFile {
  enum VideoFileError: Error {
    case exportFailed(String)
    case photosDenied
  }

  /// Longest lead-in a passthrough cut may add ahead of the requested start.
  static let maxKeyframeLead = 2.0

  struct Trimmed {
    let url: URL
    /// Where the clip actually starts in the source: the requested start moved back to the previous keyframe.
    let start: Double
    let passthrough: Bool
  }

  /// Cuts `start...end` out of the clip without re-encoding (issue #13). The start is moved back to the sync
  /// sample at or before it: a passthrough cut mid-GOP keeps the pre-roll samples and AVPlayer then begins at the
  /// next keyframe, up to a second late, while AVAssetReader starts at the cut, so the pose track and playback
  /// disagree. From a keyframe both start at zero. Falls back to an HEVC re-encode if the passthrough export is
  /// refused. `progress` is called on an arbitrary thread roughly twice a second with the export's 0...1 progress.
  static func trim(
    _ url: URL, start: Double, end: Double, progress: (@Sendable (Double) -> Void)? = nil
  ) async throws -> Trimmed {
    let asset = AVURLAsset(url: url)
    let keyframe = try? await syncSampleAtOrBefore(asset: asset, seconds: start)
    // Camera clips have a keyframe about every second, so the lossless cut starts at most a second early. Clips
    // with sparse keyframes (some transcodes have one every 8 s) are re-encoded from the exact start instead.
    // The range starts at the keyframe's *decode* time: with B-frames it decodes before it is presented, and the
    // exporter keeps a sample only if its decode time is inside the range. Cutting from the presentation time
    // drops the keyframe and the clip then plays from the next one, seconds late on sparse-keyframe clips.
    let passthroughKeyframe = keyframe.flatMap { start - $0.decode <= maxKeyframeLead ? $0 : nil }
    let usePassthrough = passthroughKeyframe != nil
    let alignedStart = passthroughKeyframe.map { max(0, $0.decode) } ?? start
    let range = CMTimeRange(
      start: CMTime(seconds: alignedStart, preferredTimescale: 600),
      end: CMTime(seconds: end, preferredTimescale: 600))
    if usePassthrough, let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetPassthrough) {
      let output = tempURL()
      export.outputURL = output
      export.outputFileType = .mov
      export.timeRange = range
      await export.export()
      if export.status == .completed { return Trimmed(url: output, start: alignedStart, passthrough: true) }
    }
    // Re-encode: the HEVC preset keeps HDR clips HDR; the video composition forces every frame through the
    // compositor so an H.264 track is not passed through untouched.
    guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHEVCHighestQuality)
    else { throw VideoFileError.exportFailed("no export session") }
    export.videoComposition = try await AVMutableVideoComposition.videoComposition(withPropertiesOf: asset)
    let output = tempURL()
    export.outputURL = output
    export.outputFileType = .mov
    export.timeRange = range
    let poller = Task {
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(500))
        if Task.isCancelled { break }
        progress?(Double(export.progress))
      }
    }
    await export.export()
    poller.cancel()
    guard export.status == .completed else {
      throw VideoFileError.exportFailed(export.error?.localizedDescription ?? "unknown")
    }
    return Trimmed(url: output, start: alignedStart, passthrough: false)
  }

  /// Whether every segment shows the same display size (natural size under its preferred transform): only
  /// then can they be joined without re-encoding. A rotation across a pause still takes the re-encoding stitch.
  static func sameDisplaySize(_ urls: [URL]) async -> Bool {
    var size: CGSize?
    for url in urls {
      let asset = AVURLAsset(url: url)
      guard let track = try? await asset.loadTracks(withMediaType: .video).first,
        let natural = try? await track.load(.naturalSize),
        let transform = try? await track.load(.preferredTransform)
      else { return false }
      let display = natural.applying(transform)
      let displaySize = CGSize(width: abs(display.width), height: abs(display.height))
      if let size, size != displaySize { return false }
      size = displaySize
    }
    return size != nil
  }

  /// Joins same-orientation segments without re-encoding: one composition track, each segment's full range in
  /// turn, a passthrough export, the first segment's preferred transform kept on the track. A plain pause
  /// mid-set joins this way (seconds, no quality loss); rotating across it still takes `stitch` (#67). Sound
  /// comes along when a segment has it: a trim of an imported clip into runs (#83) must not go silent.
  static func join(_ urls: [URL], progress: (@Sendable (Double) -> Void)? = nil) async throws -> URL {
    let composition = AVMutableComposition()
    guard let track = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
    else { throw VideoFileError.exportFailed("no composition track") }
    var audio: AVMutableCompositionTrack?
    var cursor = CMTime.zero
    var keptTransform: CGAffineTransform?
    for url in urls {
      let asset = AVURLAsset(url: url)
      guard let source = try await asset.loadTracks(withMediaType: .video).first else { continue }
      let duration = try await asset.load(.duration)
      if keptTransform == nil { keptTransform = try await source.load(.preferredTransform) }
      let range = CMTimeRange(start: .zero, duration: duration)
      try track.insertTimeRange(range, of: source, at: cursor)
      if let sound = try await asset.loadTracks(withMediaType: .audio).first {
        if audio == nil {
          audio = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
        }
        // The sound can start a little after the picture or end before it: inserting past its ends throws, and
        // its own start keeps it in sync with the picture.
        let heard = range.intersection(try await sound.load(.timeRange))
        try audio?.insertTimeRange(heard, of: sound, at: CMTimeAdd(cursor, heard.start))
      }
      cursor = CMTimeAdd(cursor, duration)
    }
    guard cursor != .zero else { throw VideoFileError.exportFailed("no video in segments") }
    track.preferredTransform = keptTransform ?? .identity
    guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough)
    else { throw VideoFileError.exportFailed("no export session") }
    let output = tempURL()
    export.outputURL = output
    export.outputFileType = .mov
    let poller = Task {
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(500))
        if Task.isCancelled { break }
        progress?(Double(export.progress))
      }
    }
    await export.export()
    poller.cancel()
    guard export.status == .completed else {
      throw VideoFileError.exportFailed(export.error?.localizedDescription ?? "unknown")
    }
    return output
  }

  /// Joins recordings made in different orientations into one clip: each segment is scaled to fit the first
  /// segment's display size (letterboxed when the shapes differ) and the result is re-encoded (issue #22).
  static func stitch(_ urls: [URL], progress: (@Sendable (Double) -> Void)? = nil) async throws -> URL {
    let composition = AVMutableComposition()
    guard let track = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
    else { throw VideoFileError.exportFailed("no composition track") }
    var instructions: [AVMutableVideoCompositionInstruction] = []
    var renderSize = CGSize.zero
    var cursor = CMTime.zero
    for url in urls {
      let asset = AVURLAsset(url: url)
      guard let source = try await asset.loadTracks(withMediaType: .video).first else { continue }
      let duration = try await asset.load(.duration)
      let natural = try await source.load(.naturalSize)
      let transform = try await source.load(.preferredTransform)
      let display = natural.applying(transform)
      let displaySize = CGSize(width: abs(display.width), height: abs(display.height))
      if renderSize == .zero { renderSize = displaySize }
      try track.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: source, at: cursor)
      // Fit this segment's displayed picture into the render size, centred.
      let scale = min(renderSize.width / displaySize.width, renderSize.height / displaySize.height)
      let fitted = CGSize(width: displaySize.width * scale, height: displaySize.height * scale)
      let offset = CGPoint(x: (renderSize.width - fitted.width) / 2, y: (renderSize.height - fitted.height) / 2)
      // preferredTransform maps natural → display coordinates (possibly with a negative origin); normalise it so the
      // displayed picture starts at (0, 0), then scale and centre.
      let displayRect = CGRect(origin: .zero, size: natural).applying(transform)
      let normalised = transform.concatenating(CGAffineTransform(translationX: -displayRect.minX, y: -displayRect.minY))
      let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
      layer.setTransform(
        normalised.concatenating(CGAffineTransform(scaleX: scale, y: scale))
          .concatenating(CGAffineTransform(translationX: offset.x, y: offset.y)), at: cursor)
      let instruction = AVMutableVideoCompositionInstruction()
      instruction.timeRange = CMTimeRange(start: cursor, duration: duration)
      instruction.layerInstructions = [layer]
      instructions.append(instruction)
      cursor = CMTimeAdd(cursor, duration)
    }
    guard renderSize != .zero else { throw VideoFileError.exportFailed("no video in segments") }
    let videoComposition = AVMutableVideoComposition()
    videoComposition.renderSize = renderSize
    videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
    videoComposition.instructions = instructions
    guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHEVCHighestQuality)
    else { throw VideoFileError.exportFailed("no export session") }
    let output = tempURL()
    export.outputURL = output
    export.outputFileType = .mov
    export.videoComposition = videoComposition
    let poller = Task {
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(500))
        if Task.isCancelled { break }
        progress?(Double(export.progress))
      }
    }
    await export.export()
    poller.cancel()
    guard export.status == .completed else {
      throw VideoFileError.exportFailed(export.error?.localizedDescription ?? "unknown")
    }
    return output
  }

  private static func tempURL() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent(
      "swing-trimmed-\(Int(Date().timeIntervalSince1970 * 1000)).mov")
  }

  /// The last video keyframe at or before `seconds`: its presentation time and its decode time (earlier when the
  /// stream has B-frames). Reads compressed samples only (no decode), a fraction of a second even for a long clip.
  static func syncSampleAtOrBefore(
    asset: AVAsset, seconds: Double
  ) async throws -> (presentation: Double, decode: Double) {
    guard let track = try await asset.loadTracks(withMediaType: .video).first else { return (seconds, seconds) }
    return try await Task.detached(priority: .userInitiated) {
      let reader = try AVAssetReader(asset: asset)
      let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
      output.alwaysCopiesSampleData = false
      reader.add(output)
      reader.timeRange = CMTimeRange(start: .zero, end: CMTime(seconds: seconds + 0.001, preferredTimescale: 600))
      guard reader.startReading() else {
        throw VideoFileError.exportFailed("sample scan: \(String(describing: reader.error))")
      }
      var last = (presentation: 0.0, decode: 0.0)
      while let sample = output.copyNextSampleBuffer() {
        let pts = CMSampleBufferGetPresentationTimeStamp(sample).seconds
        let dtsTime = CMSampleBufferGetDecodeTimeStamp(sample)
        let dts = dtsTime.isValid ? dtsTime.seconds : pts
        // A time-ranged read ends with empty placeholder samples (invalid PTS, then one at the range end)
        // that carry the sync flag; only real samples count.
        guard pts.isFinite, CMSampleBufferGetTotalSampleSize(sample) > 0 else { continue }
        var sync = true
        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false)
          as? [[CFString: Any]],
          let first = attachments.first, let notSync = first[kCMSampleAttachmentKey_NotSync] as? Bool, notSync
        {
          sync = false
        }
        if sync, pts <= seconds, pts > last.presentation { last = (pts, min(dts, pts)) }
      }
      return last
    }.value
  }

  /// Deletes an asset from Photos (iOS shows its own confirmation; the asset lands in Recently Deleted). A
  /// declined confirmation is an answer, `.declined`, not an error (the 2026-10-26 review's F2); anything else
  /// Photos refuses throws.
  @discardableResult
  static func deleteFromPhotos(identifier: String) async throws -> PhotosDeleteOutcome {
    let assets = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil)
    guard assets.count > 0 else { return .notThere }
    do {
      try await PHPhotoLibrary.shared().performChanges {
        PHAssetChangeRequest.deleteAssets(assets)
      }
      return .deleted
    } catch let error as PHPhotosError where error.code == .userCancelled {
      return .declined
    }
  }

  /// The album the app's clips go into (Igor, 2026-10-08), made when first needed and remembered by identifier,
  /// so a renamed album is still the one. Nil without full read access: albums cannot be found under add-only or
  /// limited access, and making one per save would litter the library.
  static let albumName = "Exercise Analyzer"
  private static let albumIDKey = "photosAlbumID"

  /// Saves the clip to Photos, in the app's album, and returns the new asset's local identifier.
  static func saveToPhotos(_ url: URL) async throws -> String? {
    let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
    guard status == .authorized || status == .limited else { throw VideoFileError.photosDenied }
    let album = try await album()
    var identifier: String?
    try await PHPhotoLibrary.shared().performChanges {
      let request = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
      identifier = request?.placeholderForCreatedAsset?.localIdentifier
      if let album, let placeholder = request?.placeholderForCreatedAsset,
        let change = PHAssetCollectionChangeRequest(for: album)
      {
        change.addAssets([placeholder] as NSArray)
      }
    }
    return identifier
  }

  private static func album() async throws -> PHAssetCollection? {
    let read = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    guard read == .authorized else { return nil }
    if let id = UserDefaults.standard.string(forKey: albumIDKey),
      let remembered = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [id], options: nil).firstObject
    {
      return remembered
    }
    let options = PHFetchOptions()
    options.predicate = NSPredicate(format: "title = %@", albumName)
    if let found = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: options)
      .firstObject
    {
      UserDefaults.standard.set(found.localIdentifier, forKey: albumIDKey)
      return found
    }
    var placeholder: PHObjectPlaceholder?
    try await PHPhotoLibrary.shared().performChanges {
      placeholder =
        PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: albumName)
        .placeholderForCreatedAssetCollection
    }
    guard let id = placeholder?.localIdentifier,
      let created = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [id], options: nil).firstObject
    else { return nil }
    UserDefaults.standard.set(created.localIdentifier, forKey: albumIDKey)
    return created
  }
}

/// The session's current recorder, read by the capture queue on every frame and swapped by the main actor.
final class RecorderSlot: @unchecked Sendable {
  private let lock = NSLock()
  private var recorder: FrameRecorder?

  var value: FrameRecorder? {
    get { lock.withLock { recorder } }
    set { lock.withLock { recorder = newValue } }
  }
}
